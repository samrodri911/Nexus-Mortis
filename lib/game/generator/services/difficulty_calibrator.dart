import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_analysis.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/models/solver_result.dart';

/// Calibra y verifica la dificultad deductiva real de un puzzle generado.
class DifficultyCalibrator {
  const DifficultyCalibrator(this._analyzer);

  final DifficultyAnalyzer _analyzer;

  /// Analiza la dificultad y verifica tanto el [targetDifficulty] como los rangos numéricos
  /// de [minScore] y [maxScore] y los requisitos estructurales del perfil.
  /// Retorna `null` si la calibración no cumple los requisitos.
  DifficultyAnalysis? calibrate(
    CaseData caseData,
    DifficultyLevel? targetDifficulty, {
    int? minScore,
    int? maxScore,
    HumanDeductionReplayResult? simResult,
    SolverResult? solverResult,
  }) {
    final analysis = _analyzer.analyze(
      caseData,
      simResult: simResult,
      solverResult: solverResult,
    );

    if (minScore != null && analysis.difficultyScore < minScore) {
      return null;
    }
    if (maxScore != null && analysis.difficultyScore > maxScore) {
      return null;
    }

    // Si no se especificaron rangos numéricos explícitos pero sí targetDifficulty,
    // validar tanto la etiqueta de nivel como los requisitos de estructura deductiva del perfil.
    if (minScore == null && maxScore == null && targetDifficulty != null) {
      if (!meetsProfileRequirements(analysis, targetDifficulty)) {
        return null;
      }
    }
    return analysis;
  }

  /// Verifica si el [analysis] satisface genuinamente los requisitos lógicos del perfil [target].
  bool meetsProfileRequirements(
    DifficultyAnalysis analysis,
    DifficultyLevel target,
  ) {
    final strats = analysis.requiredStrategies;
    switch (target) {
      case DifficultyLevel.trivial:
      case DifficultyLevel.easy:
        return analysis.level == DifficultyLevel.trivial ||
            analysis.level == DifficultyLevel.easy ||
            analysis.difficultyScore <= 42;

      case DifficultyLevel.medium:
        final hasMediumReasoning = analysis.dependentSuspectCount >= 1 ||
            strats.contains(ReasoningStrategy.constraintIntersection) ||
            strats.contains(ReasoningStrategy.exclusionDeduction) ||
            strats.contains(ReasoningStrategy.suspectRelation);
        return hasMediumReasoning &&
            strats.length >= 2 &&
            analysis.difficultyScore >= 35 &&
            analysis.difficultyScore <= 64;

      case DifficultyLevel.hard:
        final hasHardReasoning = analysis.dependentSuspectCount >= 1 &&
            analysis.causalChainDepth >= 2 &&
            strats.length >= 3 &&
            (strats.contains(ReasoningStrategy.deductionChain) ||
                strats.contains(ReasoningStrategy.suspectRelation) ||
                strats.contains(ReasoningStrategy.exclusionDeduction));
        return hasHardReasoning && analysis.difficultyScore >= 50;

      case DifficultyLevel.expert:
        final hasExpertReasoning = analysis.dependentSuspectCount >= 2 &&
            analysis.causalChainDepth >= 3 &&
            strats.length >= 3 &&
            (strats.contains(ReasoningStrategy.suspectRelation) ||
                strats.contains(ReasoningStrategy.exclusionDeduction)) &&
            strats.contains(ReasoningStrategy.deductionChain);
        return hasExpertReasoning && analysis.difficultyScore >= 58;
    }
  }
}
