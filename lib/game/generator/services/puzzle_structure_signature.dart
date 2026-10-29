import 'dart:math';

import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';

/// Construye firmas estructurales canónicas e invariantes a nombres, muebles,
/// coordenadas y orden de pistas para medir la similitud lógica entre puzzles.
class PuzzleStructureSignature {
  const PuzzleStructureSignature([
    this._simulator = const HumanDeductionReplay(),
  ]);

  final HumanDeductionReplay _simulator;

  /// Umbral calibrado a partir del cual dos casos se consideran estructuralmente repetitivos.
  static const double defaultSimilarityThreshold = 0.75;

  /// Genera la firma estructural normalizada de [caseData].
  ///
  /// La firma es invariante frente a:
  /// - Cambios de IDs o nombres de sospechosos, muebles y habitaciones.
  /// - Reordenamiento de la lista `caseData.clues`.
  /// - Traslaciones de coordenadas que preserven el grafo causal y las relaciones.
  String buildSignature(
    CaseData caseData, {
    HumanDeductionReplayResult? simResult,
  }) {
    final sim = simResult ?? _simulator.simulate(caseData, caseData.clues);

    final objectIds = caseData.placedObjects.map((o) => o.object.id).toSet();
    final zoneIds = caseData.zones.map((z) => z.id).toSet();
    final suspectIds = caseData.suspects.map((s) => s.id).toSet();

    final cardDescriptors = <String>[];
    final atomTokens = <String>[];

    for (final clue in caseData.clues) {
      if (clue.isVictimCard || clue.suspectId == caseData.victimId) continue;

      final depth = sim.entityCausalDepth[clue.suspectId] ?? 1;
      final isoSize = sim.isolatedDomainSizes[clue.suspectId] ?? 1;
      final isoBucket = isoSize <= 1 ? 'I1' : (isoSize <= 3 ? 'I2' : 'I3');

      final constraintTokens = <String>[];
      for (final c in clue.activeConstraints) {
        final String targetKind;
        if (zoneIds.contains(c.targetId)) {
          targetKind = 'Z';
        } else if (objectIds.contains(c.targetId)) {
          targetKind = 'O';
        } else if (suspectIds.contains(c.targetId)) {
          final targetDepth = sim.entityCausalDepth[c.targetId] ?? 1;
          targetKind = 'S$targetDepth';
        } else {
          targetKind = 'U';
        }
        final token = '${c.relation.name}:$targetKind';
        constraintTokens.add(token);
        atomTokens.add(token);
      }
      constraintTokens.sort();

      cardDescriptors.add('D$depth:$isoBucket:[${constraintTokens.join("+")}]');
    }

    cardDescriptors.sort();
    atomTokens.sort();

    final rules = caseData.globalRules.map((r) => r.type.name).toList()..sort();
    final strategies = sim.requiredStrategies.map((s) => s.name).toList()..sort();

    return [
      'CD=${sim.suspectCausalChainDepth}',
      'DEP=${sim.dependentSuspectCount}',
      'CARDS=${cardDescriptors.join(",")}',
      'ATOMS=${atomTokens.join(",")}',
      'STRAT=${strategies.join(",")}',
      'RULES=${rules.join(",")}',
    ].join('|');
  }

  /// Calcula la similitud estructural entre dos firmas en el rango `[0.0, 1.0]`.
  ///
  /// Retorna `1.0` para puzzles lógicamente isomorfos (aunque tengan distintos
  /// sospechosos, muebles, coordenadas u orden de pistas) y valores bajos (`< 0.50`)
  /// para puzzles que emplean estrategias y estructuras causales distintas.
  double computeSimilarity(String sigA, String sigB) {
    if (sigA.isEmpty || sigB.isEmpty) return 0.0;
    if (sigA == sigB) return 1.0;

    final mapA = _parseSections(sigA);
    final mapB = _parseSections(sigB);

    final cardsA = _splitList(mapA['CARDS']);
    final cardsB = _splitList(mapB['CARDS']);
    final atomsA = _splitList(mapA['ATOMS']);
    final atomsB = _splitList(mapB['ATOMS']);
    final stratA = _splitList(mapA['STRAT']).toSet();
    final stratB = _splitList(mapB['STRAT']).toSet();
    final rulesA = _splitList(mapA['RULES']).toSet();
    final rulesB = _splitList(mapB['RULES']).toSet();

    final cdA = int.tryParse(mapA['CD'] ?? '1') ?? 1;
    final cdB = int.tryParse(mapB['CD'] ?? '1') ?? 1;
    final depA = int.tryParse(mapA['DEP'] ?? '0') ?? 0;
    final depB = int.tryParse(mapB['DEP'] ?? '0') ?? 0;

    // 1. Similitud de tarjetas completas y operadores atómicos (50%)
    final exactCardSim = _multisetJaccard(cardsA, cardsB);
    final atomSim = _multisetJaccard(atomsA, atomsB);
    final cluePatternSim = exactCardSim * 0.65 + atomSim * 0.35;

    // 2. Similitud de estrategias de razonamiento activas (25%)
    final strategySim = _setJaccard(stratA, stratB);

    // 3. Similitud de profundidad causal y dependencias (15%)
    final cdDiff = (cdA - cdB).abs();
    final depDiff = (depA - depB).abs();
    final causalSim = (1.0 - (cdDiff * 0.35 + depDiff * 0.20)).clamp(0.0, 1.0);

    // 4. Similitud de regla global de clausura (10%)
    final ruleSim = _setJaccard(rulesA, rulesB);

    return (cluePatternSim * 0.50 +
            strategySim * 0.25 +
            causalSim * 0.15 +
            ruleSim * 0.10)
        .clamp(0.0, 1.0);
  }

  Map<String, String> _parseSections(String sig) {
    final res = <String, String>{};
    for (final part in sig.split('|')) {
      final idx = part.indexOf('=');
      if (idx > 0) {
        res[part.substring(0, idx)] = part.substring(idx + 1);
      }
    }
    return res;
  }

  List<String> _splitList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    return raw.split(',').where((s) => s.isNotEmpty).toList();
  }

  double _setJaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty && b.isEmpty) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    final inter = a.intersection(b).length;
    final union = a.union(b).length;
    return inter / union;
  }

  double _multisetJaccard(List<String> a, List<String> b) {
    if (a.isEmpty && b.isEmpty) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;

    final countsA = <String, int>{};
    for (final x in a) {
      countsA[x] = (countsA[x] ?? 0) + 1;
    }
    final countsB = <String, int>{};
    for (final x in b) {
      countsB[x] = (countsB[x] ?? 0) + 1;
    }

    final allKeys = {...countsA.keys, ...countsB.keys};
    int minSum = 0;
    int maxSum = 0;
    for (final k in allKeys) {
      final ca = countsA[k] ?? 0;
      final cb = countsB[k] ?? 0;
      minSum += min(ca, cb);
      maxSum += max(ca, cb);
    }
    return maxSum == 0 ? 1.0 : minSum / maxSum;
  }
}
