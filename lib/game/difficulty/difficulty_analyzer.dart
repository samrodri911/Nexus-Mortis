import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_analysis.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_structure_signature.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/models/solver_result.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

/// Analiza un [CaseData] y determina su puntuación continua y nivel de dificultad objetivo
/// basándose en la complejidad causal y estratégica del razonamiento humano.
class DifficultyAnalyzer {
  const DifficultyAnalyzer(
    this.solver, {
    this.simulator = const HumanDeductionReplay(),
    this.signatureBuilder = const PuzzleStructureSignature(),
  });

  final PuzzleSolver solver;
  final HumanDeductionReplay simulator;
  final PuzzleStructureSignature signatureBuilder;

  /// Ejecuta el análisis sobre [caseData], calculando su [difficultyScore] continuo (15..100),
  /// sus métricas causales y derivando el [DifficultyLevel] correspondiente.
  DifficultyAnalysis analyze(
    CaseData caseData, {
    HumanDeductionReplayResult? simResult,
    SolverResult? solverResult,
  }) {
    final result = solverResult ?? solver.solve(caseData, maxSolutions: 2);

    if (result.isImpossible) {
      throw StateError('El puzzle es imposible (0 soluciones).');
    }

    if (result.isAmbiguous) {
      throw StateError('El puzzle es ambiguo (>1 soluciones).');
    }

    final effectiveSim = simResult ?? simulator.simulate(caseData, caseData.clues);
    final score = calculateScore(caseData, simResult: effectiveSim);
    final level = _calculateLevelFromScore(score);
    final directRatio = _computeDirectClueRatio(caseData, effectiveSim);
    final signature = signatureBuilder.buildSignature(caseData, simResult: effectiveSim);

    return DifficultyAnalysis(
      level: level,
      difficultyScore: score,
      visitedNodes: result.visitedNodes,
      solutionCount: result.solutionCount,
      clueCount: caseData.clues.length,
      suspectCount: caseData.suspects.length,
      causalChainDepth: effectiveSim.causalChainDepth,
      suspectCausalChainDepth: effectiveSim.suspectCausalChainDepth,
      dependentSuspectCount: effectiveSim.dependentSuspectCount,
      directClueRatio: directRatio,
      requiredStrategies: effectiveSim.requiredStrategies,
      structuralSignature: signature,
    );
  }

  /// Calcula una puntuación continua de dificultad (15..100) donde la
  /// **complejidad deductiva causal y estratégica** gobierna la clasificación.
  ///
  /// Garantiza que un tablero grande cuyas pistas son todas directas e independientes
  /// nunca se clasifique como difícil ni experto.
  int calculateScore(CaseData caseData, {HumanDeductionReplayResult? simResult}) {
    final effectiveSim = simResult ?? simulator.simulate(caseData, caseData.clues);
    final directRatio = _computeDirectClueRatio(caseData, effectiveSim);

    // 1. Complejidad Estructural Moderada (máx ~20 puntos)
    final totalCells = caseData.boardRows * caseData.boardColumns;
    final boardScore = ((totalCells - 16) * 0.35).clamp(0.0, 7.0);
    final suspectScore = ((caseData.suspects.length - 3) * 2.5).clamp(0.0, 9.0);
    final objectScore = ((caseData.placedObjects.length - 2) * 1.2).clamp(0.0, 3.6);
    final zoneScore = ((caseData.zones.length - 3) * 0.6).clamp(0.0, 1.8);
    final structuralScore = boardScore + suspectScore + objectScore + zoneScore;

    // 2. Complejidad Causal y de Cadena Deductiva (máx ~18 puntos)
    final suspectChainBonus =
        ((effectiveSim.suspectCausalChainDepth - 1) * 2.5).clamp(0.0, 9.0);
    final dependentBonus =
        (effectiveSim.dependentSuspectCount * 1.75).clamp(0.0, 9.0);
    final chainScore = suspectChainBonus + dependentBonus;

    // 3. Diversidad de Estrategias Genuinas Requeridas (máx ~10 puntos)
    double strategyScore = 0;
    final strats = effectiveSim.requiredStrategies;
    if (strats.contains(ReasoningStrategy.constraintIntersection)) strategyScore += 1.2;
    if (strats.contains(ReasoningStrategy.exclusionDeduction)) strategyScore += 1.6;
    if (strats.contains(ReasoningStrategy.suspectRelation)) strategyScore += 2.0;
    if (strats.contains(ReasoningStrategy.deductionChain)) strategyScore += 1.2;
    if (strats.contains(ReasoningStrategy.geometricRestriction)) strategyScore += 1.0;
    if (strats.contains(ReasoningStrategy.combinatorialGlobal)) strategyScore += 1.0;
    if (strats.contains(ReasoningStrategy.mixedStrategy)) strategyScore += 1.2;
    final normalizedStrategyScore = strategyScore.clamp(0.0, 10.0);

    // 4. Complejidad Intrínseca de Operadores Espaciales (máx ~14 puntos)
    double clueScore = 0;
    final suspectIds = caseData.suspects.map((s) => s.id).toSet();
    for (final clue in caseData.clues) {
      if (clue.isVictimCard) continue;
      for (final constraint in clue.activeConstraints) {
        switch (constraint.relation) {
          case SpatialRelation.immediatelyNorthOf:
          case SpatialRelation.immediatelySouthOf:
          case SpatialRelation.immediatelyEastOf:
          case SpatialRelation.immediatelyWestOf:
            clueScore += 0.5;
            break;
          case SpatialRelation.inZone:
            clueScore += 0.9;
            break;
          case SpatialRelation.sameRow:
          case SpatialRelation.sameColumn:
            clueScore += 1.2;
            break;
          case SpatialRelation.adjacentTo:
          case SpatialRelation.diagonallyAdjacentTo:
            clueScore += 1.5;
            break;
          case SpatialRelation.above:
          case SpatialRelation.below:
          case SpatialRelation.leftOf:
          case SpatialRelation.rightOf:
          case SpatialRelation.northRowOf:
          case SpatialRelation.southRowOf:
          case SpatialRelation.westColOf:
          case SpatialRelation.eastColOf:
            clueScore += 1.7;
            break;
          case SpatialRelation.notAdjacentTo:
          case SpatialRelation.differentRow:
          case SpatialRelation.differentColumn:
          case SpatialRelation.notInZone:
          case SpatialRelation.differentZoneFrom:
            clueScore += 2.0;
            break;
        }

        // Bono por relación inter-sospechoso genuina
        if (suspectIds.contains(constraint.targetId) && constraint.targetId != caseData.victimId) {
          clueScore += 1.1;
        }
      }
    }
    final normalizedClueScore = clueScore.clamp(0.0, 17.0);

    // 5. Dificultad de Clausura de Víctima y Meta-Reglas Globales (máx ~7.5 puntos)
    double victimClosureScore = 0;
    if (effectiveSim.victimSolvedByExhaustion) {
      victimClosureScore += 2.5;
    }

    double globalRuleScore = 0;
    final globalSteps = effectiveSim.trace.where((s) => s.sourceType == DeductionSourceType.globalRule).toList();
    for (final gStep in globalSteps) {
      if (gStep.candidateCountBefore <= 3 && gStep.candidateCountAfter == 1) {
        globalRuleScore += 2.5;
      } else if (gStep.candidateCountAfter == 1) {
        globalRuleScore += 1.8;
      } else {
        globalRuleScore += 1.2;
      }
      if (gStep.stepNumber > 4) {
        globalRuleScore += 0.6;
      }
    }
    if (globalSteps.isEmpty && caseData.globalRules.isNotEmpty) {
      globalRuleScore += caseData.globalRules.length * 1.8;
    }
    final normalizedGlobalScore = globalRuleScore.clamp(0.0, 5.0);

    // 6. Esfuerzo de Reducción de Dominios en la Traza (máx ~5 puntos)
    double domainReductionEffort = 0;
    for (final step in effectiveSim.trace) {
      if (step.reductionAmount >= 3) {
        domainReductionEffort += 0.8;
      } else if (step.reductionAmount >= 2) {
        domainReductionEffort += 0.6;
      } else if (step.reductionRatio >= 0.5) {
        domainReductionEffort += 0.4;
      }
    }
    final normalizedDomainScore = domainReductionEffort.clamp(0.0, 6.5);

    const baseScore = 9.0;
    final rawTotal = baseScore +
        structuralScore +
        chainScore +
        normalizedStrategyScore +
        normalizedClueScore +
        victimClosureScore +
        normalizedGlobalScore +
        normalizedDomainScore;

    // Regla anti-inflación por tamaño: Si ningún sospechoso depende de otra deducción
    // (dependentSuspectCount == 0) y todas las pistas de sospechosos son anclajes directos
    // (directRatio >= 0.99), limitar siempre a nivel Fácil (<= 32) sin importar el tamaño del tablero.
    if (effectiveSim.dependentSuspectCount == 0 &&
        effectiveSim.suspectCausalChainDepth <= 1 &&
        !strats.contains(ReasoningStrategy.suspectRelation) &&
        directRatio >= 0.99) {
      return rawTotal.round().clamp(15, 32);
    }

    return rawTotal.round().clamp(15, 100);
  }

  double _computeDirectClueRatio(CaseData caseData, HumanDeductionReplayResult sim) {
    final suspectClues = caseData.clues
        .where((c) => !c.isVictimCard && c.suspectId != caseData.victimId)
        .toList();
    if (suspectClues.isEmpty) return 0.0;

    int directPinpoints = 0;
    for (final clue in suspectClues) {
      final isoSize = sim.isolatedDomainSizes[clue.suspectId] ?? 99;
      final hasImmediate = clue.activeConstraints.any((c) => c.relation.isImmediatePinpoint);
      if (isoSize == 1 && (clue.activeConstraints.length == 1 || hasImmediate)) {
        directPinpoints++;
      }
    }
    return directPinpoints / suspectClues.length;
  }

  /// Fuente única de verdad para clasificar un score continuo en [DifficultyLevel].
  static DifficultyLevel levelForScore(int score) {
    if (score <= 36) {
      return DifficultyLevel.easy;
    } else if (score <= 57) {
      return DifficultyLevel.medium;
    } else if (score <= 74) {
      return DifficultyLevel.hard;
    } else {
      return DifficultyLevel.expert;
    }
  }

  DifficultyLevel _calculateLevelFromScore(int score) => levelForScore(score);
}
