import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';
import 'package:nexus_mortis/game/puzzles/models/board_rule_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';

/// Origen o tipo de operador lógico que produjo la deducción.
enum DeductionSourceType {
  /// Pista individual de una tarjeta de sospechoso.
  suspectClue,

  /// Regla global o meta-condición del escenario (BoardRuleData).
  globalRule,

  /// Invariante Murdoku (exclusión de celda, fila o columna fijada).
  murdoku,

  /// Regla de escena del crimen (relación víctima-asesino y recuento de ocupantes).
  crimeScene,
}

/// Representa un paso formal de deducción en la simulación humana.
class DeductionStep {
  const DeductionStep({
    required this.stepNumber,
    required this.entityId,
    required this.candidateCountBefore,
    required this.candidateCountAfter,
    required this.reason,
    this.sourceType = DeductionSourceType.suspectClue,
    this.ruleId,
    this.explanation,
  });

  final int stepNumber;
  final String entityId;
  final int candidateCountBefore;
  final int candidateCountAfter;
  final String reason;
  final DeductionSourceType sourceType;
  final String? ruleId;
  final String? explanation;

  /// Cantidad absoluta de candidatos eliminados en este paso.
  int get reductionAmount => candidateCountBefore - candidateCountAfter;

  /// Proporción relativa de reducción conseguida en este paso (0.0 .. 1.0).
  double get reductionRatio =>
      candidateCountBefore > 0 ? (candidateCountBefore - candidateCountAfter) / candidateCountBefore : 0.0;

  @override
  String toString() =>
      'Paso $stepNumber [$sourceType${ruleId != null ? ':$ruleId' : ''}]: $entityId ($candidateCountBefore -> $candidateCountAfter, -$reductionAmount) [$reason]';
}

/// Resultado exhaustivo de la simulación deductiva humana.
class HumanDeductionReplayResult {
  const HumanDeductionReplayResult({
    required this.solved,
    required this.domainSizes,
    required this.steps,
    required this.stuck,
    required this.requiresGuessing,
    required this.trace,
    required this.ambiguousEntities,
    this.finalPositions = const {},
    this.killerDeductionUnique = false,
    this.deducedKillerId,
    this.victimSolvedByExhaustion = false,
    this.victimCandidateRooms = 0,
    this.victimCandidateCells = 0,
    this.isolatedDomainSizes = const {},
    this.causalDependencies = const {},
    this.entityCausalDepth = const {},
    this.causalChainDepth = 1,
    this.suspectCausalChainDepth = 1,
    this.dependentSuspectCount = 0,
    this.requiredStrategies = const {},
    this.finalDomains = const {},
  });

  /// Indica si el caso fue resuelto completamente por deducción humana sin branching.
  final bool solved;

  /// Cantidad de celdas candidatas finales para cada sospechoso y la víctima.
  final Map<String, int> domainSizes;

  /// Cantidad de iteraciones de propagación del bucle de punto fijo AC-3.
  final int steps;

  /// Verdadero si el razonamiento se estancó antes de determinar a todas las entidades.
  final bool stuck;

  /// Verdadero si se requirió probar hipótesis / adivinar para avanzar.
  final bool requiresGuessing;

  /// Traza detallada paso a paso de cada reducción de dominio.
  final List<DeductionStep> trace;

  /// Entidades que quedaron con > 1 candidato al finalizar la simulación.
  final List<String> ambiguousEntities;

  /// Posiciones finales resueltas para cada entidad (solo si solved == true).
  final Map<String, CellPosition> finalPositions;

  /// Verdadero si el asesino pudo ser deducido unívocamente en la zona de la víctima.
  final bool killerDeductionUnique;

  /// ID del asesino deducido lógicamente al final.
  final String? deducedKillerId;

  /// Verdadero si la víctima fue deducida por agotamiento espacial sin pistas directas.
  final bool victimSolvedByExhaustion;

  /// Zonas candidatas para la víctima al finalizar la simulación.
  final int victimCandidateRooms;

  /// Celdas candidatas para la víctima al finalizar la simulación.
  final int victimCandidateCells;

  /// Tamaño del dominio intrínseco aislado de cada sospechoso (evaluando solo su tarjeta sin Murdoku de otros).
  final Map<String, int> isolatedDomainSizes;

  /// Grafo causal dirigido: para cada entidad, conjunto de entidades cuyas deducciones fueron necesarias para reducir su dominio aislado.
  final Map<String, Set<String>> causalDependencies;

  /// Nivel de profundidad causal (1..N) de cada entidad en el DAG de deducciones.
  final Map<String, int> entityCausalDepth;

  /// Profundidad máxima de la cadena causal en todo el caso (incluyendo víctima).
  final int causalChainDepth;

  /// Profundidad máxima de la cadena causal entre sospechosos (1 = todos independientes, >=2 = cadena real).
  final int suspectCausalChainDepth;

  /// Número de sospechosos (excluyendo a la víctima) cuya tarjeta aislada deja > 1 celda y dependen de otras deducciones.
  final int dependentSuspectCount;

  /// Conjunto de estrategias de razonamiento que contribuyeron genuinamente a la resolución.
  final Set<ReasoningStrategy> requiredStrategies;

  /// Dominios finales de celdas candidatas por entidad al concluir la simulación.
  final Map<String, Set<CellPosition>> finalDomains;
}

/// Simula rigurosamente el razonamiento deductivo humano para resolver el puzzle
/// basándose exclusivamente en restricciones visibles (Murdoku, Zonas, Pistas y Reglas de Tablero),
/// SIN utilizar conocimiento oculto (como el killerId o la solución).
class HumanDeductionReplay {
  const HumanDeductionReplay([this._evaluator = const SpatialClueEvaluator()]);

  final SpatialClueEvaluator _evaluator;

  HumanDeductionReplayResult simulate(
    CaseData data,
    List<SpatialClueData> cluesToUse, {
    bool includeCausalAnalysis = true,
  }) {
    final domains = <String, Set<CellPosition>>{};
    final allCells = <CellPosition>[];
    final trace = <DeductionStep>[];
    int stepCounter = 1;

    final blocked = data.placedObjects.map((o) => o.position).toSet();
    for (int r = 0; r < data.boardRows; r++) {
      for (int c = 0; c < data.boardColumns; c++) {
        final pos = CellPosition(r, c);
        if (!blocked.contains(pos)) {
          allCells.add(pos);
        }
      }
    }

    // Inicializar dominios completos para todos los sospechosos y la víctima
    for (final s in data.suspects) {
      domains[s.id] = Set.from(allCells);
    }

    final zoneMap = <CellPosition, String>{};
    for (final z in data.zones) {
      for (final c in z.cells) {
        zoneMap[c] = z.id;
      }
    }

    final objectMap = <String, CellPosition>{};
    for (final po in data.placedObjects) {
      objectMap[po.object.id] = po.position;
    }

    final zonesWithObjects = <String>{};
    for (final po in data.placedObjects) {
      final zId = zoneMap[po.position];
      if (zId != null) {
        zonesWithObjects.add(zId);
      }
    }

    // =========================================================================
    // 0. PRE-CÁLCULO DE DOMINIOS INTRÍNSECOS AISLADOS Y ESTRATEGIAS GENUINAS
    // =========================================================================
    final unrestrictedDomains = <String, Set<CellPosition>>{
      for (final s in data.suspects) s.id: Set.from(allCells),
    };
    final isolatedDomains = <String, Set<CellPosition>>{
      for (final s in data.suspects) s.id: Set.from(allCells),
    };
    final strategies = <ReasoningStrategy>{};
    final causalDependencies = <String, Set<String>>{
      for (final s in data.suspects) s.id: <String>{},
    };

    if (includeCausalAnalysis) {
      final unblockedAllCells = <CellPosition>[
        for (int r = 0; r < data.boardRows; r++)
          for (int c = 0; c < data.boardColumns; c++) CellPosition(r, c),
      ];
      final unblockedDomains = <String, Set<CellPosition>>{
        for (final s in data.suspects) s.id: Set.from(unblockedAllCells),
      };

      for (final clue in cluesToUse) {
        if (clue.isVictimCard || clue.suspectId == data.victimId) continue;
        final constraints = clue.activeConstraints;
        if (constraints.isEmpty) continue;

        final isoSet = allCells.where((sPos) {
          return constraints.every((c) => _evaluateConstraint(
                sPos: sPos,
                constraint: c,
                domains: unrestrictedDomains,
                objectMap: objectMap,
                zoneMap: zoneMap,
              ));
        }).toSet();
        isolatedDomains[clue.suspectId] = isoSet;

        // Verificar si los muebles colocados recortaron genuinamente los candidatos de esta tarjeta
        final unblockedSet = unblockedAllCells.where((sPos) {
          return constraints.every((c) => _evaluateConstraint(
                sPos: sPos,
                constraint: c,
                domains: unblockedDomains,
                objectMap: objectMap,
                zoneMap: zoneMap,
              ));
        }).toSet();
        if (unblockedSet.length > isoSet.length && isoSet.isNotEmpty && isoSet.length <= 4) {
          strategies.add(ReasoningStrategy.geometricRestriction);
        }

        if (constraints.length == 1 && isoSet.length == 1) {
          strategies.add(ReasoningStrategy.directSpatial);
        }

        if (constraints.length >= 2) {
          // Test de ablación: verificar que cada restricción contribuye realmente a la intersección
          bool allContribute = true;
          bool exclusionContributes = false;
          for (int i = 0; i < constraints.length; i++) {
            final withoutI = [
              for (int j = 0; j < constraints.length; j++)
                if (j != i) constraints[j],
            ];
            final withoutISet = allCells.where((sPos) {
              return withoutI.every((c) => _evaluateConstraint(
                    sPos: sPos,
                    constraint: c,
                    domains: unrestrictedDomains,
                    objectMap: objectMap,
                    zoneMap: zoneMap,
                  ));
            }).toSet();
            if (withoutISet.length <= isoSet.length) {
              allContribute = false;
            } else if (constraints[i].relation.isExclusion) {
              exclusionContributes = true;
            }
          }
          if (allContribute) {
            strategies.add(ReasoningStrategy.constraintIntersection);
          }
          if (exclusionContributes) {
            strategies.add(ReasoningStrategy.exclusionDeduction);
          }
        } else if (constraints.length == 1 &&
            constraints.first.relation.isExclusion &&
            isoSet.length < allCells.length) {
          strategies.add(ReasoningStrategy.exclusionDeduction);
        }

        for (final c in constraints) {
          if (!objectMap.containsKey(c.targetId) &&
              !data.zones.any((z) => z.id == c.targetId) &&
              domains.containsKey(c.targetId)) {
            strategies.add(ReasoningStrategy.suspectRelation);
          }
        }
      }
    }

    final isolatedDomainSizes = <String, int>{
      for (final e in isolatedDomains.entries) e.key: e.value.length,
    };

    bool changed = true;
    int loopCycles = 0;

    while (changed) {
      changed = false;
      loopCycles++;

      if (domains.values.any((d) => d.isEmpty)) {
        return HumanDeductionReplayResult(
          solved: false,
          domainSizes: {for (final e in domains.entries) e.key: e.value.length},
          steps: loopCycles,
          stuck: true,
          requiresGuessing: true,
          trace: trace,
          ambiguousEntities: domains.keys.toList(),
          isolatedDomainSizes: isolatedDomainSizes,
        );
      }

      // =========================================================================
      // 1. REGLA MURDOKU BÁSICA: Si una entidad está fija en (r, c),
      // ninguna otra entidad puede ocupar (r, c), ni la fila r, ni la columna c.
      // =========================================================================
      final lockedEntries = domains.entries.where((e) => e.value.length == 1).toList();
      for (final locked in lockedEntries) {
        if (locked.value.isEmpty) continue;
        final lockedPos = locked.value.first;
        for (final other in domains.keys) {
          if (other == locked.key) continue;
          final domain = domains[other]!;
          final before = domain.length;
          final isoOther = isolatedDomains[other];
          final prunedIntrinsic = isoOther != null &&
              domain.any((p) =>
                  (p.row == lockedPos.row || p.col == lockedPos.col) &&
                  isoOther.contains(p));
          domain.removeWhere((p) => p.row == lockedPos.row || p.col == lockedPos.col);
          if (domain.length < before) {
            changed = true;
            if (prunedIntrinsic && (isoOther.length > 1 || other == data.victimId)) {
              causalDependencies[other]?.add(locked.key);
            }
            trace.add(DeductionStep(
              stepNumber: stepCounter++,
              entityId: other,
              candidateCountBefore: before,
              candidateCountAfter: domain.length,
              reason: 'Exclusión Murdoku por posición fijada de ${locked.key} en (${lockedPos.row}, ${lockedPos.col})',
              sourceType: DeductionSourceType.murdoku,
              explanation: 'Invariante Murdoku: fila y columna exclusivas',
            ));
          }
        }
      }

      // =========================================================================
      // 2. EXCLUSIÓN DE LÍNEAS COMPLETAS: Si TODOS los candidatos de una entidad
      // están en la misma fila r (o columna c), ninguna OTRA entidad puede estar en esa fila r (o col c).
      // =========================================================================
      for (final entry in domains.entries) {
        if (entry.value.isEmpty) continue;
        final uniqueRows = entry.value.map((p) => p.row).toSet();
        if (uniqueRows.length == 1) {
          final fixedRow = uniqueRows.first;
          for (final other in domains.keys) {
            if (other == entry.key) continue;
            final otherDomain = domains[other]!;
            final before = otherDomain.length;
            final isoOther = isolatedDomains[other];
            final prunedIntrinsic = isoOther != null &&
                otherDomain.any((p) => p.row == fixedRow && isoOther.contains(p));
            otherDomain.removeWhere((p) => p.row == fixedRow);
            if (otherDomain.length < before) {
              changed = true;
              if (prunedIntrinsic && (isoOther.length > 1 || other == data.victimId)) {
                causalDependencies[other]?.add(entry.key);
                if (entry.value.length > 1) {
                  strategies.add(ReasoningStrategy.combinatorialGlobal);
                  strategies.add(ReasoningStrategy.geometricRestriction);
                }
              }
              trace.add(DeductionStep(
                stepNumber: stepCounter++,
                entityId: other,
                candidateCountBefore: before,
                candidateCountAfter: otherDomain.length,
                reason: 'Exclusión de fila $fixedRow porque ${entry.key} está forzada en esa fila',
                sourceType: DeductionSourceType.murdoku,
                explanation: 'Alineación forzada en fila $fixedRow',
              ));
            }
          }
        }

        final uniqueCols = entry.value.map((p) => p.col).toSet();
        if (uniqueCols.length == 1) {
          final fixedCol = uniqueCols.first;
          for (final other in domains.keys) {
            if (other == entry.key) continue;
            final otherDomain = domains[other]!;
            final before = otherDomain.length;
            final isoOther = isolatedDomains[other];
            final prunedIntrinsic = isoOther != null &&
                otherDomain.any((p) => p.col == fixedCol && isoOther.contains(p));
            otherDomain.removeWhere((p) => p.col == fixedCol);
            if (otherDomain.length < before) {
              changed = true;
              if (prunedIntrinsic && (isoOther.length > 1 || other == data.victimId)) {
                causalDependencies[other]?.add(entry.key);
                if (entry.value.length > 1) {
                  strategies.add(ReasoningStrategy.combinatorialGlobal);
                  strategies.add(ReasoningStrategy.geometricRestriction);
                }
              }
              trace.add(DeductionStep(
                stepNumber: stepCounter++,
                entityId: other,
                candidateCountBefore: before,
                candidateCountAfter: otherDomain.length,
                reason: 'Exclusión de columna $fixedCol porque ${entry.key} está forzada en esa columna',
                sourceType: DeductionSourceType.murdoku,
                explanation: 'Alineación forzada en columna $fixedCol',
              ));
            }
          }
        }
      }

      // =========================================================================
      // 3. PROPAGACIÓN DE PISTAS (Arc-Consistency AC-3 para Tarjetas Compuestas)
      // =========================================================================
      for (final clue in cluesToUse) {
        if (clue.isVictimCard) continue; // La víctima no tiene pistas posicionales directas

        final subjDomain = domains[clue.suspectId];
        if (subjDomain == null || subjDomain.isEmpty) continue;

        final constraints = clue.activeConstraints;
        if (constraints.isEmpty) continue;

        final beforeSubj = subjDomain.length;

        // Registrar si alguna restricción apunta a otro sospechoso que ya ha sido acotado
        for (final constraint in constraints) {
          if (domains.containsKey(constraint.targetId) &&
              constraint.targetId != clue.suspectId) {
            final targetDom = domains[constraint.targetId]!;
            if (targetDom.length < allCells.length) {
              // Verificar si el acotamiento del objetivo elimina candidatos adicionales del sujeto
              final withCurrentTarget = subjDomain.where((sPos) => _evaluateConstraint(
                    sPos: sPos,
                    constraint: constraint,
                    domains: domains,
                    objectMap: objectMap,
                    zoneMap: zoneMap,
                  ));
              final withFullTarget = subjDomain.where((sPos) => _evaluateConstraint(
                    sPos: sPos,
                    constraint: constraint,
                    domains: unrestrictedDomains,
                    objectMap: objectMap,
                    zoneMap: zoneMap,
                  ));
              if (withCurrentTarget.length < withFullTarget.length) {
                causalDependencies[clue.suspectId]?.add(constraint.targetId);
                strategies.add(ReasoningStrategy.suspectRelation);
              }
            }
          }
        }

        // Cada candidato del sujeto debe satisfacer TODAS las restricciones de la tarjeta (Conjunción)
        subjDomain.retainWhere((sPos) {
          return constraints.every((constraint) {
            return _evaluateConstraint(
              sPos: sPos,
              constraint: constraint,
              domains: domains,
              objectMap: objectMap,
              zoneMap: zoneMap,
            );
          });
        });

        if (subjDomain.length < beforeSubj) {
          changed = true;
          trace.add(DeductionStep(
            stepNumber: stepCounter++,
            entityId: clue.suspectId,
            candidateCountBefore: beforeSubj,
            candidateCountAfter: subjDomain.length,
            reason: 'Tarjeta de Pista: ${clue.text.isNotEmpty ? clue.text : clue.id}',
            sourceType: DeductionSourceType.suspectClue,
            ruleId: clue.id,
            explanation: 'Satisfacción conjunta de restricciones de tarjeta',
          ));
        }

        // Propagación simétrica sobre objetivos que sean sospechosos
        for (final constraint in constraints) {
          if (!objectMap.containsKey(constraint.targetId) &&
              !data.zones.any((z) => z.id == constraint.targetId) &&
              domains.containsKey(constraint.targetId)) {
            final targetDomain = domains[constraint.targetId]!;
            final beforeTarget = targetDomain.length;
            final isoTarget = isolatedDomains[constraint.targetId];
            final beforeIsoOverlap = isoTarget != null
                ? targetDomain.where(isoTarget.contains).length
                : 0;

            targetDomain.retainWhere((tPos) {
              return subjDomain.any((sPos) {
                if (sPos.row == tPos.row || sPos.col == tPos.col) {
                  if (constraint.relation != SpatialRelation.sameRow &&
                      constraint.relation != SpatialRelation.sameColumn) {
                    return false;
                  }
                }
                if (constraint.relation == SpatialRelation.differentZoneFrom) {
                  return zoneMap[sPos] != zoneMap[tPos];
                }
                return _evaluator.evaluate(
                  suspectPosition: sPos,
                  targetPosition: tPos,
                  relation: constraint.relation,
                );
              });
            });

            if (targetDomain.length < beforeTarget) {
              changed = true;
              final afterIsoOverlap = isoTarget != null
                  ? targetDomain.where(isoTarget.contains).length
                  : 0;
              if (afterIsoOverlap < beforeIsoOverlap && (isoTarget?.length ?? 0) > 1) {
                causalDependencies[constraint.targetId]?.add(clue.suspectId);
              }
              strategies.add(ReasoningStrategy.suspectRelation);
              trace.add(DeductionStep(
                stepNumber: stepCounter++,
                entityId: constraint.targetId,
                candidateCountBefore: beforeTarget,
                candidateCountAfter: targetDomain.length,
                reason: 'Propagación simétrica con ${clue.suspectId}',
                sourceType: DeductionSourceType.suspectClue,
                ruleId: clue.id,
                explanation: 'Consistencia de arco con ${clue.suspectId}',
              ));
            }
          }
        }
      }

      // =========================================================================
      // 4. DEDUCCIÓN DE LA ZONA DE LA VÍCTIMA (Regla de Asesinato Legítima):
      // Si una zona ya tiene >= 2 sospechosos fijados, la víctima NO puede estar allí.
      // =========================================================================
      final victimDomain = domains[data.victimId];
      if (victimDomain != null && victimDomain.isNotEmpty) {
        final zoneSuspectCount = <String, int>{};
        for (final entry in domains.entries) {
          if (entry.key == data.victimId) continue;
          if (entry.value.length == 1) {
            final z = zoneMap[entry.value.first];
            if (z != null) {
              zoneSuspectCount[z] = (zoneSuspectCount[z] ?? 0) + 1;
            }
          }
        }

        for (final entry in zoneSuspectCount.entries) {
          if (entry.value >= 2) {
            final before = victimDomain.length;
            victimDomain.removeWhere((p) => zoneMap[p] == entry.key);
            if (victimDomain.length < before) {
              changed = true;
              trace.add(DeductionStep(
                stepNumber: stepCounter++,
                entityId: data.victimId,
                candidateCountBefore: before,
                candidateCountAfter: victimDomain.length,
                reason: 'Regla de Asesinato: Zona ${entry.key} tiene ${entry.value} sospechosos fijados (máximo 1)',
                sourceType: DeductionSourceType.crimeScene,
                explanation: 'Zona saturada con inocentes',
              ));
            }
          }
        }

        // Si una zona tiene 0 sospechosos posibles, la víctima NO puede estar allí (debe haber un asesino con ella).
        final allZonesWithSuspects = <String>{};
        for (final entry in domains.entries) {
          if (entry.key == data.victimId) continue;
          for (final pos in entry.value) {
            final z = zoneMap[pos];
            if (z != null) allZonesWithSuspects.add(z);
          }
        }

        final beforeVictim = victimDomain.length;
        victimDomain.removeWhere((p) => !allZonesWithSuspects.contains(zoneMap[p]));
        if (victimDomain.length < beforeVictim) {
          changed = true;
          trace.add(DeductionStep(
            stepNumber: stepCounter++,
            entityId: data.victimId,
            candidateCountBefore: beforeVictim,
            candidateCountAfter: victimDomain.length,
            reason: 'Regla de Asesinato: La víctima debe estar en una zona con al menos un sospechoso (el asesino)',
            sourceType: DeductionSourceType.crimeScene,
            explanation: 'Ausencia de sospechosos en la habitación',
          ));
        }
      }

      // =========================================================================
      // 5. EVALUACIÓN DE REGLAS GLOBALES DEL ESCENARIO (BoardRuleData)
      // =========================================================================

      for (final rule in data.globalRules) {
        switch (rule.type) {
          case BoardRuleType.maxOnePersonPerRoomExceptCrime:
            final victimCandidateZones = victimDomain != null
                ? victimDomain.map((p) => zoneMap[p]).where((z) => z != null).toSet()
                : <String>{};

            final lockedSuspectsByZone = <String, List<String>>{};
            for (final entry in domains.entries) {
              if (entry.key == data.victimId) continue;
              if (entry.value.length == 1) {
                final z = zoneMap[entry.value.first];
                if (z != null) {
                  lockedSuspectsByZone.putIfAbsent(z, () => []).add(entry.key);
                }
              }
            }

            for (final entry in lockedSuspectsByZone.entries) {
              final zId = entry.key;
              final fixedSuspect = entry.value.first;

              // Si la zona NO puede ser la escena del crimen (la víctima ya no puede estar aquí),
              // ningún otro sospechoso puede estar en esta zona (máximo 1 persona por estancia).
              final cannotBeCrime = !victimCandidateZones.contains(zId);
              if (cannotBeCrime) {
                for (final other in domains.keys) {
                  if (other == data.victimId || other == fixedSuspect) continue;
                  final otherDomain = domains[other]!;
                  final beforeOther = otherDomain.length;
                  otherDomain.removeWhere((p) => zoneMap[p] == zId);
                  if (otherDomain.length < beforeOther) {
                    changed = true;
                    trace.add(DeductionStep(
                      stepNumber: stepCounter++,
                      entityId: other,
                      candidateCountBefore: beforeOther,
                      candidateCountAfter: otherDomain.length,
                      reason: 'Regla Global Ocupación: ${rule.text}',
                      sourceType: DeductionSourceType.globalRule,
                      ruleId: rule.id,
                      explanation: 'Zona $zId no es escena del crimen y ya está ocupada por $fixedSuspect',
                    ));
                  }
                }
              }
            }
            break;

          case BoardRuleType.noEmptyRooms:
            // Si una zona no tiene candidatos de sospechosos, la víctima debe estar allí (con el asesino)
            final allSuspectZones = <String>{};
            for (final entry in domains.entries) {
              if (entry.key == data.victimId) continue;
              for (final p in entry.value) {
                final z = zoneMap[p];
                if (z != null) allSuspectZones.add(z);
              }
            }
            final emptyZones = data.zones.map((z) => z.id).where((zId) => !allSuspectZones.contains(zId)).toSet();
            if (emptyZones.isNotEmpty && victimDomain != null && victimDomain.isNotEmpty) {
              final before = victimDomain.length;
              victimDomain.retainWhere((p) => emptyZones.contains(zoneMap[p]));
              if (victimDomain.length < before) {
                changed = true;
                trace.add(DeductionStep(
                  stepNumber: stepCounter++,
                  entityId: data.victimId,
                  candidateCountBefore: before,
                  candidateCountAfter: victimDomain.length,
                  reason: 'Regla Global: ${rule.text}',
                  sourceType: DeductionSourceType.globalRule,
                  ruleId: rule.id,
                  explanation: 'La estancia no puede quedar vacía',
                ));
              }
            }
            break;

          case BoardRuleType.singleOccupantZone:
            final targetZone = rule.targetId;
            if (targetZone != null) {
              // 1. La víctima NO puede estar en una habitación de ocupante único (la escena del crimen tiene 2 ocupantes)
              if (victimDomain != null && victimDomain.isNotEmpty) {
                final beforeVictim = victimDomain.length;
                victimDomain.removeWhere((p) => zoneMap[p] == targetZone);
                if (victimDomain.length < beforeVictim) {
                  changed = true;
                  trace.add(DeductionStep(
                    stepNumber: stepCounter++,
                    entityId: data.victimId,
                    candidateCountBefore: beforeVictim,
                    candidateCountAfter: victimDomain.length,
                    reason: 'Regla Global (Zona de Ocupante Único): ${rule.text}',
                    sourceType: DeductionSourceType.globalRule,
                    ruleId: rule.id,
                    explanation: 'La víctima no puede estar en $targetZone porque la escena del crimen requiere 2 personas',
                  ));
                }
              }

              // 2. Si un sospechoso ya está fijo en esa zona, los demás sospechosos son expulsados de esa zona
              for (final entry in domains.entries) {
                if (entry.key == data.victimId) continue;
                if (entry.value.length == 1 && zoneMap[entry.value.first] == targetZone) {
                  final lockedSuspect = entry.key;
                  for (final other in domains.keys) {
                    if (other == data.victimId || other == lockedSuspect) continue;
                    final otherDomain = domains[other]!;
                    final beforeOther = otherDomain.length;
                    otherDomain.removeWhere((p) => zoneMap[p] == targetZone);
                    if (otherDomain.length < beforeOther) {
                      changed = true;
                      trace.add(DeductionStep(
                        stepNumber: stepCounter++,
                        entityId: other,
                        candidateCountBefore: beforeOther,
                        candidateCountAfter: otherDomain.length,
                        reason: 'Regla Global (Ocupante Único en $targetZone): ${rule.text}',
                        sourceType: DeductionSourceType.globalRule,
                        ruleId: rule.id,
                        explanation: '$lockedSuspect ya ocupa $targetZone de forma exclusiva',
                      ));
                    }
                  }
                  break;
                }
              }
            }
            break;

          case BoardRuleType.crimeSceneHasObject:
            if (victimDomain != null && victimDomain.isNotEmpty) {
              final before = victimDomain.length;
              victimDomain.removeWhere((p) => !zonesWithObjects.contains(zoneMap[p]));
              if (victimDomain.length < before) {
                changed = true;
                trace.add(DeductionStep(
                  stepNumber: stepCounter++,
                  entityId: data.victimId,
                  candidateCountBefore: before,
                  candidateCountAfter: victimDomain.length,
                  reason: 'Regla Global Escenario: ${rule.text}',
                  sourceType: DeductionSourceType.globalRule,
                  ruleId: rule.id,
                  explanation: 'Exclusión de estancias sin mobiliario para la víctima',
                ));
              }
            }
            break;

          case BoardRuleType.crimeSceneHasNoObject:
            if (victimDomain != null && victimDomain.isNotEmpty) {
              final before = victimDomain.length;
              victimDomain.removeWhere((p) => zonesWithObjects.contains(zoneMap[p]));
              if (victimDomain.length < before) {
                changed = true;
                trace.add(DeductionStep(
                  stepNumber: stepCounter++,
                  entityId: data.victimId,
                  candidateCountBefore: before,
                  candidateCountAfter: victimDomain.length,
                  reason: 'Regla Global Escenario: ${rule.text}',
                  sourceType: DeductionSourceType.globalRule,
                  ruleId: rule.id,
                  explanation: 'Exclusión de estancias con mobiliario para la víctima',
                ));
              }
            }
            break;
        }
      }
    }

    // =========================================================================
    // EVALUACIÓN FINAL DE DETERMINACIÓN EXACTA (CERO GRADOS DE LIBERTAD)
    // =========================================================================
    final domainSizes = {for (final e in domains.entries) e.key: e.value.length};
    final ambiguous = domains.entries.where((e) => e.value.length != 1).map((e) => e.key).toList();
    final isEveryEntityDetermined = ambiguous.isEmpty && domainSizes.values.every((v) => v == 1);

    final finalPositions = <String, CellPosition>{};
    if (isEveryEntityDetermined) {
      for (final e in domains.entries) {
        finalPositions[e.key] = e.value.first;
      }
    }

    bool killerUnique = false;
    String? deducedKiller;

    // Deducción del asesino: Una vez resuelto el tablero, se examina la zona de la víctima
    if (isEveryEntityDetermined && finalPositions.containsKey(data.victimId)) {
      final victimPos = finalPositions[data.victimId]!;
      final victimZone = zoneMap[victimPos];

      final suspectsInVictimZone = finalPositions.entries
          .where((e) => e.key != data.victimId && zoneMap[e.value] == victimZone)
          .map((e) => e.key)
          .toList();

      if (suspectsInVictimZone.length == 1) {
        killerUnique = true;
        deducedKiller = suspectsInVictimZone.first;
      }
    }

    int vRooms = 0;
    int vCells = 0;
    final finalVictimDomain = domains[data.victimId];
    if (finalVictimDomain != null) {
      vCells = finalVictimDomain.length;
      final uniqueZones = finalVictimDomain.map((p) => zoneMap[p]).where((z) => z != null).toSet();
      vRooms = uniqueZones.length;
    }

    final victimClues = cluesToUse.where((c) => c.suspectId == data.victimId && !c.isVictimCard);
    final victimSolvedByExhaustion = isEveryEntityDetermined && victimClues.isEmpty;

    if (trace.any((s) =>
        s.sourceType == DeductionSourceType.globalRule ||
        s.sourceType == DeductionSourceType.crimeScene)) {
      strategies.add(ReasoningStrategy.combinatorialGlobal);
    }

    // Cálculo formal de profundidad en el DAG Causal de Dependencias
    final entityCausalDepth = <String, int>{};
    int computeDepth(String id, Set<String> visiting) {
      if (entityCausalDepth.containsKey(id)) return entityCausalDepth[id]!;
      if (visiting.contains(id)) return 1;
      final deps = causalDependencies[id] ?? const <String>{};
      if (deps.isEmpty) {
        entityCausalDepth[id] = 1;
        return 1;
      }
      visiting.add(id);
      int maxParent = 0;
      for (final parent in deps) {
        final d = computeDepth(parent, visiting);
        if (d > maxParent) maxParent = d;
      }
      visiting.remove(id);
      final depth = 1 + maxParent;
      entityCausalDepth[id] = depth;
      return depth;
    }

    int maxTotalDepth = 1;
    int maxSuspectDepth = 1;
    int depSuspectCount = 0;

    for (final s in data.suspects) {
      final d = computeDepth(s.id, <String>{});
      if (d > maxTotalDepth) maxTotalDepth = d;
      if (s.id != data.victimId) {
        if (d > maxSuspectDepth) maxSuspectDepth = d;
        if ((isolatedDomainSizes[s.id] ?? 1) > 1) {
          depSuspectCount++;
        }
      }
    }

    if (depSuspectCount >= 1 && maxSuspectDepth >= 2) {
      strategies.add(ReasoningStrategy.deductionChain);
    }

    final nonDirectStrategies = strategies
        .where((s) =>
            s != ReasoningStrategy.directSpatial &&
            s != ReasoningStrategy.mixedStrategy)
        .length;
    if (nonDirectStrategies >= 3 && maxSuspectDepth >= 2) {
      strategies.add(ReasoningStrategy.mixedStrategy);
    }

    return HumanDeductionReplayResult(
      solved: isEveryEntityDetermined && killerUnique,
      domainSizes: domainSizes,
      steps: loopCycles,
      stuck: !isEveryEntityDetermined || !killerUnique,
      requiresGuessing: !isEveryEntityDetermined,
      trace: trace,
      ambiguousEntities: ambiguous,
      finalPositions: finalPositions,
      killerDeductionUnique: killerUnique,
      deducedKillerId: deducedKiller,
      victimSolvedByExhaustion: victimSolvedByExhaustion,
      victimCandidateRooms: vRooms,
      victimCandidateCells: vCells,
      isolatedDomainSizes: isolatedDomainSizes,
      causalDependencies: causalDependencies,
      entityCausalDepth: entityCausalDepth,
      causalChainDepth: maxTotalDepth,
      suspectCausalChainDepth: maxSuspectDepth,
      dependentSuspectCount: depSuspectCount,
      requiredStrategies: strategies,
      finalDomains: domains,
    );
  }

  bool _evaluateConstraint({
    required CellPosition sPos,
    required SpatialConstraint constraint,
    required Map<String, Set<CellPosition>> domains,
    required Map<String, CellPosition> objectMap,
    required Map<CellPosition, String> zoneMap,
  }) {
    if (constraint.relation == SpatialRelation.inZone) {
      return zoneMap[sPos] == constraint.targetId;
    }
    if (constraint.relation == SpatialRelation.notInZone) {
      return zoneMap[sPos] != constraint.targetId;
    }

    Set<CellPosition> targetDomain;
    final isTargetObject = objectMap.containsKey(constraint.targetId);
    if (isTargetObject) {
      targetDomain = {objectMap[constraint.targetId]!};
    } else {
      targetDomain = domains[constraint.targetId] ?? {};
    }

    if (targetDomain.isEmpty) return false;

    return targetDomain.any((tPos) {
      if (!isTargetObject && (sPos.row == tPos.row || sPos.col == tPos.col)) {
        if (constraint.relation != SpatialRelation.sameRow &&
            constraint.relation != SpatialRelation.sameColumn) {
          return false;
        }
      }
      if (constraint.relation == SpatialRelation.differentZoneFrom) {
        return zoneMap[sPos] != zoneMap[tPos];
      }
      return _evaluator.evaluate(
        suspectPosition: sPos,
        targetPosition: tPos,
        relation: constraint.relation,
      );
    });
  }
}
