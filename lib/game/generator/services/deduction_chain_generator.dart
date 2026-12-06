import 'dart:math';

import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/generator/services/clue_text_formatter.dart';
import 'package:nexus_mortis/game/puzzles/models/board_rule_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';

/// Generador maestro de cadenas deductivas humanas para Nexus Mortis.
///
/// Construye un Grafo Acíclico Dirigido (DAG) de deducciones adaptado al perfil de dificultad:
/// 1. Anclaje de sospechoso inicial ($S_0$) mediante intersección de restricciones o relación espacial.
/// 2. Encadenamiento causal progresivo ($S_1 \dots S_n$) donde las tarjetas de perfiles medios
///    y superiores dejan múltiples candidatos en aislamiento (`isolatedCount >= 2`) y se
///    resuelven únicamente al propagar las deducciones previas (`contextualCount == 1`).
/// 3. Verificación por ablación para evitar restricciones redundantes dentro de una misma tarjeta.
/// 4. Descarte de la víctima por agotamiento espacial Murdoku y reglas globales no redundantes.
class DeductionChainGenerator {
  const DeductionChainGenerator({
    this.simulator = const HumanDeductionReplay(),
    this.formatter = const ClueTextFormatter(),
  });

  final HumanDeductionReplay simulator;
  final ClueTextFormatter formatter;

  /// Intenta construir una cadena deductiva válida para el [caseData] dado.
  ({List<SpatialClueData> clues, List<BoardRuleData> globalRules})? generateChain(
    CaseData caseData, {
    Random? random,
    DifficultyLevel? targetDifficulty,
  }) {
    final rand = random ?? Random();
    final effectiveDifficulty = targetDifficulty ?? _inferDifficultyLevel(caseData.difficulty);
    final suspects = caseData.suspects.where((s) => s.id != caseData.victimId).toList();
    if (suspects.isEmpty) return null;

    final sol = caseData.solution.suspectPositions;
    final zoneMap = <CellPosition, String>{};
    for (final z in caseData.zones) {
      for (final c in z.cells) {
        zoneMap[c] = z.id;
      }
    }

    final objectMap = <String, CellPosition>{
      for (final po in caseData.placedObjects) po.object.id: po.position,
    };
    final blocked = objectMap.values.toSet();
    final allFreeCells = <CellPosition>[
      for (int r = 0; r < caseData.boardRows; r++)
        for (int c = 0; c < caseData.boardColumns; c++)
          if (!blocked.contains(CellPosition(r, c))) CellPosition(r, c),
    ];

    final suspectNames = {for (final s in caseData.suspects) s.id: s.name};
    final objectNames = {for (final po in caseData.placedObjects) po.object.id: po.object.name};
    final zoneNames = {for (final z in caseData.zones) z.id: z.name ?? z.id};

    // Generar todas las restricciones verdaderas y matemáticamente compatibles con Murdoku
    final candidateConstraintsPerSuspect = <String, List<SpatialConstraint>>{};
    for (final s in suspects) {
      candidateConstraintsPerSuspect[s.id] = _findTrueConstraintsForSuspect(
        sPos: sol[s.id]!,
        suspectId: s.id,
        caseData: caseData,
        zoneMap: zoneMap,
      );
    }

    ({List<SpatialClueData> clues, List<BoardRuleData> globalRules})? fallbackWithoutRule;

    for (int attempt = 0; attempt < 8; attempt++) {
      final shuffledSuspects = List.of(suspects)..shuffle(rand);
      final cards = <SpatialClueData>[];
      SpatialClueData? bestAmbiguousLastClue;

      for (int i = 0; i < shuffledSuspects.length; i++) {
        final s = shuffledSuspects[i];
        final isLastSuspect = i == shuffledSuspects.length - 1;
        final priorSuspects = shuffledSuspects.sublist(0, i).map((ps) => ps.id).toSet();

        final availableConstraints = candidateConstraintsPerSuspect[s.id]!.where((c) {
          if (suspectNames.containsKey(c.targetId)) {
            return priorSuspects.contains(c.targetId);
          }
          return true;
        }).toList();

        if (availableConstraints.isEmpty) break;

        // Barajar antes de ordenar con pesos del perfil para garantizar variedad entre intentos
        availableConstraints.shuffle(rand);
        availableConstraints.sort(
          (a, b) => _scoreSingleConstraint(
            b,
            difficulty: effectiveDifficulty,
            chainIndex: i,
            isSuspectTarget: suspectNames.containsKey(b.targetId),
          ).compareTo(
            _scoreSingleConstraint(
              a,
              difficulty: effectiveDifficulty,
              chainIndex: i,
              isSuspectTarget: suspectNames.containsKey(a.targetId),
            ),
          ),
        );

        final pool = availableConstraints.take(16).toList();

        final prevCase = caseData.copyWith(clues: cards, globalRules: const []);
        final prevSim = simulator.simulate(prevCase, cards, includeCausalAnalysis: false);
        final currentDomS = prevSim.finalDomains[s.id]?.toList() ?? allFreeCells;
        final before = currentDomS.length;

        // Pre-calcular dominios aislados y contextuales para cada restricción individual del pool
        final isoDoms = <Set<CellPosition>>[
          for (final c in pool)
            _computeDomainForSingleConstraint(
              constraint: c,
              candidateCells: allFreeCells,
              targetDomains: null,
              allFreeCells: allFreeCells,
              objectMap: objectMap,
              zoneMap: zoneMap,
            ),
        ];
        final ctxDoms = <Set<CellPosition>>[
          for (final c in pool)
            _computeDomainForSingleConstraint(
              constraint: c,
              candidateCells: currentDomS,
              targetDomains: prevSim.finalDomains,
              allFreeCells: allFreeCells,
              objectMap: objectMap,
              zoneMap: zoneMap,
            ),
        ];

        SpatialClueData? bestClueForSuspect;
        double bestCandidateScore = -1e9;
        double bestAmbiguousScore = -1e9;

        // Evaluar tarjetas candidatas (1 o 2 restricciones con verificación de ablación instantánea)
        for (int c1 = 0; c1 < pool.length; c1++) {
          final first = pool[c1];
          final dom1 = isoDoms[c1];
          final ctx1 = ctxDoms[c1];

          for (int c2 = c1; c2 < pool.length; c2++) {
            final List<SpatialConstraint> selectedConstraints;
            Set<CellPosition> isoDomain;
            Set<CellPosition> ctxDomain;

            if (c1 == c2) {
              selectedConstraints = [first];
              isoDomain = dom1;
              ctxDomain = ctx1;
            } else {
              final second = pool[c2];
              // Dos restricciones en una misma tarjeta deben referenciar objetivos distintos
              // para exigir triangulación real entre dos entidades/zonas diferentes.
              if (first.targetId == second.targetId) {
                continue;
              }
              final dom2 = isoDoms[c2];
              isoDomain = dom1.intersection(dom2);

              // Test de ablación estricto: cada restricción debe aportar reducción real en aislamiento
              if (isoDomain.isEmpty ||
                  isoDomain.length >= dom1.length ||
                  isoDomain.length >= dom2.length) {
                continue;
              }
              ctxDomain = ctx1.intersection(ctxDoms[c2]);
              selectedConstraints = [first, second];
            }

            final after = ctxDomain.length;
            if (after <= 0 || after >= before) continue;

            final testClue = SpatialClueData(
              id: 'clue_${s.id}',
              suspectId: s.id,
              text: '',
              constraints: selectedConstraints,
            );

            final candidateScore = _evaluateCardQualityForProfile(
              constraints: selectedConstraints,
              isolatedCount: isoDomain.length,
              contextualAfter: after,
              beforeCount: before,
              chainIndex: i,
              difficulty: effectiveDifficulty,
              suspectIds: suspectNames.keys.toSet(),
              rand: rand,
            );

            if (candidateScore > bestCandidateScore) {
              bestCandidateScore = candidateScore;
              bestClueForSuspect = testClue;
            }

            if (isLastSuspect && after >= 2 && after <= 3 && candidateScore > bestAmbiguousScore) {
              bestAmbiguousScore = candidateScore;
              bestAmbiguousLastClue = testClue;
            }
          }
        }

        if (bestClueForSuspect != null) {
          cards.add(bestClueForSuspect);
        } else {
          break;
        }
      }

      if (cards.length != suspects.length) continue;

      final candidateCardVariants = <List<SpatialClueData>>[cards];
      if (bestAmbiguousLastClue != null && bestAmbiguousLastClue != cards.last) {
        candidateCardVariants.add([
          ...cards.sublist(0, cards.length - 1),
          bestAmbiguousLastClue,
        ]);
      }

      // Tarjeta canónica de la víctima (0 restricciones posicionales directas)
      final victimCard = SpatialClueData(
        id: 'clue_${caseData.victimId}',
        suspectId: caseData.victimId,
        text: ClueTextFormatter.canonicalVictimText,
        constraints: const [],
      );

      final candidateRules = _findTrueGlobalRules(caseData, zoneMap, zoneNames)
        ..shuffle(rand);

      for (final variantCards in candidateCardVariants) {
        final fullClueSet = [...variantCards, victimCard];
        final formattedClues = <SpatialClueData>[];
        for (final card in fullClueSet) {
          final text = formatter.format(
            clue: card,
            suspectNames: suspectNames,
            objectNames: objectNames,
            zoneNames: zoneNames,
            victimId: caseData.victimId,
          );
          formattedClues.add(card.copyWith(text: text));
        }

        // Verificar si el caso necesita realmente la regla global (no redundante)
        final baseSim = simulator.simulate(
          caseData.copyWith(clues: formattedClues, globalRules: const []),
          formattedClues,
        );
        final alreadySolvedWithoutRule = _isValidSimulation(baseSim, caseData);

        if (!alreadySolvedWithoutRule) {
          BoardRuleData? bestUsefulRule;
          int maxUsefulReduction = 0;

          for (final rule in candidateRules) {
            final caseWithRule = caseData.copyWith(clues: formattedClues, globalRules: [rule]);
            final simWithRule = simulator.simulate(caseWithRule, formattedClues);

            if (_isValidSimulation(simWithRule, caseData)) {
              final ruleSteps = simWithRule.trace.where(
                (s) => s.sourceType == DeductionSourceType.globalRule && s.ruleId == rule.id,
              );
              final reduction = ruleSteps.fold<int>(0, (sum, s) => sum + s.reductionAmount);

              if (reduction > 0 && reduction > maxUsefulReduction) {
                maxUsefulReduction = reduction;
                bestUsefulRule = rule;
              }
            }
          }

          if (bestUsefulRule != null) {
            return (clues: formattedClues, globalRules: [bestUsefulRule]);
          }
        } else {
          fallbackWithoutRule ??= (clues: formattedClues, globalRules: const []);
        }
      }
    }

    return fallbackWithoutRule;
  }

  /// Calcula el dominio de celdas candidatas para una restricción individual,
  /// ya sea en aislamiento (`targetDomains == null`) o en el contexto deductivo actual.
  Set<CellPosition> _computeDomainForSingleConstraint({
    required SpatialConstraint constraint,
    required List<CellPosition> candidateCells,
    required Map<String, Set<CellPosition>>? targetDomains,
    required List<CellPosition> allFreeCells,
    required Map<String, CellPosition> objectMap,
    required Map<CellPosition, String> zoneMap,
  }) {
    const evaluator = SpatialClueEvaluator();
    return candidateCells.where((sPos) {
      if (constraint.relation == SpatialRelation.inZone) {
        return zoneMap[sPos] == constraint.targetId;
      }
      if (constraint.relation == SpatialRelation.notInZone) {
        return zoneMap[sPos] != constraint.targetId;
      }

      final isObject = objectMap.containsKey(constraint.targetId);
      final Iterable<CellPosition> targetCandidates;
      if (isObject) {
        targetCandidates = <CellPosition>[objectMap[constraint.targetId]!];
      } else if (targetDomains != null && targetDomains.containsKey(constraint.targetId)) {
        targetCandidates = targetDomains[constraint.targetId]!;
      } else {
        targetCandidates = allFreeCells;
      }

      return targetCandidates.any((tPos) {
        if (!isObject && (sPos.row == tPos.row || sPos.col == tPos.col)) {
          return false;
        }
        if (constraint.relation == SpatialRelation.differentZoneFrom) {
          return zoneMap[sPos] != zoneMap[tPos];
        }
        return evaluator.evaluate(
          suspectPosition: sPos,
          targetPosition: tPos,
          relation: constraint.relation,
        );
      });
    }).toSet();
  }

  /// Puntúa la calidad de una tarjeta candidata según el perfil de dificultad objetivo
  /// y su posición `chainIndex` en la secuencia de sospechosos.
  double _evaluateCardQualityForProfile({
    required List<SpatialConstraint> constraints,
    required int isolatedCount,
    required int contextualAfter,
    required int beforeCount,
    required int chainIndex,
    required DifficultyLevel difficulty,
    required Set<String> suspectIds,
    required Random rand,
  }) {
    double score = 0.0;

    // 1. Garantizar que el sospechoso quede determinado contextualmente (contextualAfter == 1)
    // siempre que exista una tarjeta que lo determine, preservando la propagación de la cadena.
    if (contextualAfter == 1) {
      score += 1000.0;
    } else if (contextualAfter == 2) {
      score += 200.0;
    } else {
      score += (beforeCount - contextualAfter) * 2.0;
    }

    final hasImmediate = constraints.any((c) => c.relation.isImmediatePinpoint);
    final hasExclusion = constraints.any((c) => c.relation.isExclusion);
    final hasSuspectTarget = constraints.any((c) => suspectIds.contains(c.targetId));
    final hasAdjacent = constraints.any(
      (c) =>
          c.relation == SpatialRelation.adjacentTo ||
          c.relation == SpatialRelation.diagonallyAdjacentTo,
    );
    final hasRelativeCardinal = constraints.any(
      (c) =>
          c.relation == SpatialRelation.leftOf ||
          c.relation == SpatialRelation.rightOf ||
          c.relation == SpatialRelation.above ||
          c.relation == SpatialRelation.below ||
          c.relation == SpatialRelation.northRowOf ||
          c.relation == SpatialRelation.southRowOf ||
          c.relation == SpatialRelation.westColOf ||
          c.relation == SpatialRelation.eastColOf,
    );
    final isDependentOnChain = isolatedCount > 1 && contextualAfter == 1;

    switch (difficulty) {
      case DifficultyLevel.trivial:
      case DifficultyLevel.easy:
        // En Fácil: favorecer pistas directas o intersecciones sencillas
        if (isolatedCount == 1 && contextualAfter == 1) score += 25.0;
        if (hasImmediate && chainIndex == 0) score += 12.0;
        if (constraints.length == 2 && !hasExclusion) score += 10.0;
        if (isDependentOnChain && chainIndex >= 1) score += 8.0;
        break;

      case DifficultyLevel.medium:
        // En Medio: favorecer intersección de 2 restricciones, adyacencias y al menos 1 dependencia
        if (constraints.length == 2) score += 18.0;
        if (isDependentOnChain && chainIndex >= 1) score += 26.0;
        if (hasAdjacent || hasRelativeCardinal) score += 12.0;
        if (hasExclusion) score += 10.0;
        if (hasSuspectTarget) score += 14.0;
        if (hasImmediate && constraints.length == 1) score -= 18.0;
        break;

      case DifficultyLevel.hard:
      case DifficultyLevel.expert:
        // En Difícil y Experto: exigir cadenas causales reales (isolatedCount >= 2 -> contextualAfter == 1),
        // relaciones entre sospechosos, exclusiones y cero anclajes triviales.
        if (isDependentOnChain && chainIndex >= 1) {
          score += 38.0;
        } else if (chainIndex >= 1 && isolatedCount == 1) {
          score -= 15.0;
        }
        if (hasSuspectTarget) score += 24.0;
        if (hasExclusion) score += 16.0;
        if (hasAdjacent || hasRelativeCardinal) score += 14.0;
        if (constraints.length == 2) score += 15.0;
        if (hasImmediate) score -= 28.0;
        break;
    }

    // Pequeño jitter determinista (con la semilla `rand`) para desempatar candidatos equivalentes
    score += rand.nextDouble() * 2.5;
    return score;
  }

  int _scoreSingleConstraint(
    SpatialConstraint c, {
    required DifficultyLevel difficulty,
    required int chainIndex,
    required bool isSuspectTarget,
  }) {
    final isEasy = difficulty == DifficultyLevel.easy || difficulty == DifficultyLevel.trivial;
    final isHardOrExpert = difficulty == DifficultyLevel.hard || difficulty == DifficultyLevel.expert;

    if (isSuspectTarget) {
      return isEasy ? 6 : (isHardOrExpert ? 14 : 11);
    }

    switch (c.relation) {
      case SpatialRelation.immediatelyNorthOf:
      case SpatialRelation.immediatelySouthOf:
      case SpatialRelation.immediatelyEastOf:
      case SpatialRelation.immediatelyWestOf:
        return isEasy ? 10 : (isHardOrExpert ? 2 : 5);
      case SpatialRelation.adjacentTo:
      case SpatialRelation.diagonallyAdjacentTo:
        return 9;
      case SpatialRelation.inZone:
        return 8;
      case SpatialRelation.leftOf:
      case SpatialRelation.rightOf:
      case SpatialRelation.above:
      case SpatialRelation.below:
      case SpatialRelation.northRowOf:
      case SpatialRelation.southRowOf:
      case SpatialRelation.westColOf:
      case SpatialRelation.eastColOf:
        return isEasy ? 6 : 9;
      case SpatialRelation.sameRow:
      case SpatialRelation.sameColumn:
        return 7;
      case SpatialRelation.notInZone:
      case SpatialRelation.notAdjacentTo:
      case SpatialRelation.differentRow:
      case SpatialRelation.differentColumn:
      case SpatialRelation.differentZoneFrom:
        return isEasy ? 4 : (chainIndex >= 1 ? 8 : 6);
    }
  }

  DifficultyLevel _inferDifficultyLevel(PuzzleDifficulty diff) {
    switch (diff) {
      case PuzzleDifficulty.easy:
        return DifficultyLevel.easy;
      case PuzzleDifficulty.medium:
        return DifficultyLevel.medium;
      case PuzzleDifficulty.hard:
        return DifficultyLevel.hard;
    }
  }

  List<BoardRuleData> _findTrueGlobalRules(
    CaseData caseData,
    Map<CellPosition, String> zoneMap,
    Map<String, String> zoneNames,
  ) {
    final rules = <BoardRuleData>[];
    final sol = caseData.solution.suspectPositions;
    final victimPos = sol[caseData.victimId]!;
    final crimeZone = zoneMap[victimPos]!;

    final occupantsPerZone = <String, int>{};
    for (final pos in sol.values) {
      final z = zoneMap[pos];
      if (z != null) {
        occupantsPerZone[z] = (occupantsPerZone[z] ?? 0) + 1;
      }
    }

    // 1. maxOnePersonPerRoomExceptCrime
    final allNonCrimeHaveAtMostOne =
        occupantsPerZone.entries.where((e) => e.key != crimeZone).every((e) => e.value <= 1);
    final crimeHasExactlyTwo = (occupantsPerZone[crimeZone] ?? 0) == 2;
    if (allNonCrimeHaveAtMostOne && crimeHasExactlyTwo) {
      rules.add(const BoardRuleData(
        id: 'rule_room_occupancy',
        type: BoardRuleType.maxOnePersonPerRoomExceptCrime,
        text:
            'Cada habitación ocupada albergaba exactamente a una persona, salvo la escena del crimen, donde se encontraban dos.',
      ));
    }

    // 2. noEmptyRooms
    final allZonesOccupied = caseData.zones.every((z) => (occupantsPerZone[z.id] ?? 0) >= 1);
    if (allZonesOccupied) {
      rules.add(const BoardRuleData(
        id: 'rule_no_empty_rooms',
        type: BoardRuleType.noEmptyRooms,
        text:
            'Ninguna habitación del recinto quedó desierta durante el suceso; todas tenían al menos un ocupante.',
      ));
    }

    // 3. singleOccupantZone
    for (final z in caseData.zones) {
      if (z.id != crimeZone && (occupantsPerZone[z.id] ?? 0) == 1) {
        final zName = zoneNames[z.id] ?? z.id;
        rules.add(BoardRuleData(
          id: 'rule_single_occupant_${z.id}',
          type: BoardRuleType.singleOccupantZone,
          text:
              'La estancia «$zName» albergaba a una única persona durante la noche.',
          targetId: z.id,
        ));
      }
    }

    // 4. crimeSceneHasObject / crimeSceneHasNoObject
    final zonesWithObjects =
        caseData.placedObjects.map((po) => zoneMap[po.position]).where((z) => z != null).toSet();
    if (zonesWithObjects.contains(crimeZone)) {
      rules.add(const BoardRuleData(
        id: 'rule_crime_has_object',
        type: BoardRuleType.crimeSceneHasObject,
        text: 'La escena del crimen tuvo lugar en una habitación provista de mobiliario.',
      ));
    } else {
      rules.add(const BoardRuleData(
        id: 'rule_crime_has_no_object',
        type: BoardRuleType.crimeSceneHasNoObject,
        text:
            'La escena del crimen era una estancia despejada, completamente desprovista de muebles.',
      ));
    }

    return rules;
  }

  bool _isValidSimulation(HumanDeductionReplayResult simResult, CaseData caseData) {
    if (!simResult.solved ||
        simResult.stuck ||
        simResult.requiresGuessing ||
        !simResult.killerDeductionUnique ||
        simResult.deducedKillerId != caseData.killerId ||
        !simResult.victimSolvedByExhaustion ||
        simResult.victimCandidateCells != 1 ||
        simResult.victimCandidateRooms != 1 ||
        !simResult.domainSizes.values.every((c) => c == 1)) {
      return false;
    }

    for (final s in caseData.suspects) {
      if (simResult.finalPositions[s.id] != caseData.solution.suspectPositions[s.id]) {
        return false;
      }
    }
    return true;
  }

  List<SpatialConstraint> _findTrueConstraintsForSuspect({
    required CellPosition sPos,
    required String suspectId,
    required CaseData caseData,
    required Map<CellPosition, String> zoneMap,
  }) {
    final list = <SpatialConstraint>[];
    final sol = caseData.solution.suspectPositions;
    const evaluator = SpatialClueEvaluator();

    // 1. Zonas (inZone y notInZone verificadas mediante matriz de compatibilidad)
    final sZone = zoneMap[sPos];
    for (final z in caseData.zones) {
      if (z.id == sZone) {
        list.add(SpatialConstraint(
          relation: SpatialRelation.inZone,
          targetId: z.id,
          type: ClueType.zone,
        ));
      } else {
        list.add(SpatialConstraint(
          relation: SpatialRelation.notInZone,
          targetId: z.id,
          type: ClueType.zone,
        ));
      }
    }

    // 2. Relaciones con Objetos (usando la matriz de compatibilidad Murdoku)
    for (final relation in SpatialRelation.values) {
      if (!relation.isCompatibleWithTarget(isObject: true, isZone: false, isSuspect: false)) {
        continue;
      }

      for (final po in caseData.placedObjects) {
        final oPos = po.position;
        final oId = po.object.id;
        final bool holds;
        if (relation == SpatialRelation.differentZoneFrom) {
          holds = zoneMap[sPos] != zoneMap[oPos];
        } else {
          holds = evaluator.evaluate(
            suspectPosition: sPos,
            targetPosition: oPos,
            relation: relation,
          );
        }
        if (holds) {
          list.add(SpatialConstraint(
            relation: relation,
            targetId: oId,
            type: _getTypeForRelation(relation),
          ));
        }
      }
    }

    // 3. Relaciones con Otros Sospechosos (filtradas estrictamente por compatibilidad Murdoku:
    // excluye relaciones imposibles y relaciones tautológicas como differentRow/Col/notAdjacentTo)
    for (final relation in SpatialRelation.values) {
      if (!relation.isCompatibleWithTarget(isObject: false, isZone: false, isSuspect: true)) {
        continue;
      }

      for (final other in caseData.suspects) {
        if (other.id == suspectId || other.id == caseData.victimId) continue;
        final oPos = sol[other.id]!;
        final oId = other.id;
        final bool holds;
        if (relation == SpatialRelation.differentZoneFrom) {
          holds = zoneMap[sPos] != zoneMap[oPos];
        } else {
          holds = evaluator.evaluate(
            suspectPosition: sPos,
            targetPosition: oPos,
            relation: relation,
          );
        }
        if (holds) {
          list.add(SpatialConstraint(
            relation: relation,
            targetId: oId,
            type: _getTypeForRelation(relation),
          ));
        }
      }
    }

    return list;
  }

  ClueType _getTypeForRelation(SpatialRelation r) {
    switch (r) {
      case SpatialRelation.adjacentTo:
      case SpatialRelation.notAdjacentTo:
      case SpatialRelation.diagonallyAdjacentTo:
        return ClueType.adjacency;
      case SpatialRelation.sameRow:
      case SpatialRelation.sameColumn:
      case SpatialRelation.differentRow:
      case SpatialRelation.differentColumn:
        return ClueType.coLocation;
      case SpatialRelation.above:
      case SpatialRelation.below:
      case SpatialRelation.leftOf:
      case SpatialRelation.rightOf:
      case SpatialRelation.immediatelyNorthOf:
      case SpatialRelation.immediatelySouthOf:
      case SpatialRelation.immediatelyEastOf:
      case SpatialRelation.immediatelyWestOf:
      case SpatialRelation.northRowOf:
      case SpatialRelation.southRowOf:
      case SpatialRelation.westColOf:
      case SpatialRelation.eastColOf:
        return ClueType.cardinal;
      case SpatialRelation.inZone:
      case SpatialRelation.notInZone:
      case SpatialRelation.differentZoneFrom:
        return ClueType.zone;
    }
  }
}
