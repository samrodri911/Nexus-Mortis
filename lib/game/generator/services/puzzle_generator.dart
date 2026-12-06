import 'dart:math';

import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_analysis.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/generator/models/generation_result.dart';
import 'package:nexus_mortis/game/generator/models/generation_statistics.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/deduction_chain_generator.dart';
import 'package:nexus_mortis/game/generator/services/difficulty_calibrator.dart';
import 'package:nexus_mortis/game/generator/services/mystery_generator.dart';
import 'package:nexus_mortis/game/generator/services/object_placer.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_quality_evaluator.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_structure_signature.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/generator/services/solution_generator.dart';
import 'package:nexus_mortis/game/generator/services/uniqueness_validator.dart';
import 'package:nexus_mortis/game/generator/services/zone_generator.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/placed_object_data.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

/// Orquestador principal que genera puzzles procedimentales completos con narrativa y pistas.
class PuzzleGenerator {
  PuzzleGenerator({
    PuzzleSolver? solver,
    DifficultyAnalyzer? analyzer,
    this.mysteryGenerator = const MysteryGenerator(),
  }) {
    _solver = solver ?? PuzzleSolver();
    _analyzer = analyzer ?? DifficultyAnalyzer(_solver);
  }

  late final PuzzleSolver _solver;
  late final DifficultyAnalyzer _analyzer;
  final MysteryGenerator mysteryGenerator;

  GenerationResult? generate(GeneratorConfig config) {
    return _generateInternal(config).result;
  }

  /// Genera un puzzle válido o lanza una [CaseGenerationException] clasificada
  /// indicando la causa real del fallo cuando no se logra cumplir [config].
  GenerationResult generateOrThrow(GeneratorConfig config) {
    final outcome = _generateInternal(config);
    if (outcome.result != null) {
      return outcome.result!;
    }
    throw outcome.error!;
  }

  ({GenerationResult? result, CaseGenerationException? error}) _generateInternal(
    GeneratorConfig config,
  ) {
    final stopwatch = Stopwatch()..start();

    if (config.rows <= 0 || config.columns <= 0) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message:
              'Dimensiones de tablero inválidas (${config.rows}x${config.columns}).',
        ),
      );
    }
    if (config.suspectCount < 2) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message:
              'Se requieren al menos 2 sospechosos (recibido: ${config.suspectCount}).',
        ),
      );
    }
    if (config.suspectCount > config.rows || config.suspectCount > config.columns) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message:
              'suspectCount (${config.suspectCount}) excede las dimensiones Murdoku (${config.rows}x${config.columns}).',
        ),
      );
    }
    if (config.suspectCount + config.objectCount > config.rows * config.columns) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message:
              'La suma de sospechosos y objetos (${config.suspectCount + config.objectCount}) excede las celdas (${config.rows * config.columns}).',
        ),
      );
    }
    if (config.maxAttempts <= 0) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message: 'maxAttempts debe ser mayor que 0 (recibido: ${config.maxAttempts}).',
        ),
      );
    }
    if (config.minDifficultyScore != null &&
        config.maxDifficultyScore != null &&
        config.minDifficultyScore! > config.maxDifficultyScore!) {
      return (
        result: null,
        error: CaseGenerationException(
          reason: CaseGenerationFailureReason.invalidConfiguration,
          message:
              'Rango de dificultad invertido: min (${config.minDifficultyScore}) > max (${config.maxDifficultyScore}).',
        ),
      );
    }

    final rand = config.randomSeed != null ? Random(config.randomSeed) : Random();

    final objectPlacer = ObjectPlacer(rand);
    final solutionGenerator = SolutionGenerator(rand);
    const deductionChainGenerator = DeductionChainGenerator();
    final uniquenessValidator = UniquenessValidator(_solver);
    final difficultyCalibrator = DifficultyCalibrator(_analyzer);
    const simulator = HumanDeductionReplay();
    const evaluator = PuzzleQualityEvaluator(simulator);
    const signatureService = PuzzleStructureSignature();

    int solverCalls = 0;
    int visitedNodes = 0;
    final rejectionCounts = <String, int>{};

    ({CaseData caseData, DifficultyAnalysis analysis, String reason, int priority})? bestFallback;
    DifficultyLevel? adaptiveChainDifficulty = config.targetDifficulty;

    for (int attempt = 0; attempt < config.maxAttempts; attempt++) {
      final caseIdPrefix = config.randomSeed != null
          ? 'case_${config.randomSeed}_$attempt'
          : 'case_${DateTime.now().millisecondsSinceEpoch}_$attempt';

      final nonVictimCount = max(1, config.suspectCount - 1);
      final selectedSuspects = objectPlacer.selectSuspects(nonVictimCount);
      const victim = SuspectData(id: 'victim', name: 'Víctima');
      final suspects = [...selectedSuspects, victim];
      final objects = objectPlacer.selectObjects(config.objectCount);

      const victimId = 'victim';
      final killerCandidates = selectedSuspects.map((s) => s.id).toList()..shuffle(rand);
      final killerId = killerCandidates.first;

      // Zonas
      final targetZones = (config.rows * config.columns / 4).clamp(2, 5).toInt();
      final rawZones = ZoneGenerator.generateZones(config.rows, config.columns, targetZones, rand);

      // Generar contexto y nombres temáticos
      final mysterySeed = (config.randomSeed != null && attempt == 0)
          ? config.randomSeed!
          : rand.nextInt(0x7FFFFFFF);
      final mystery = mysteryGenerator.generate(
        mysterySeed,
        rawZones.length,
      );

      final zones = <ZoneData>[];
      for (int zIdx = 0; zIdx < rawZones.length; zIdx++) {
        final rz = rawZones[zIdx];
        final name = zIdx < mystery.zoneNames.length ? mystery.zoneNames[zIdx] : rz.name;
        zones.add(ZoneData(id: rz.id, name: name, cells: rz.cells));
      }

      late final ({dynamic solution, dynamic objectPositions}) solutionResult;
      try {
        solutionResult = solutionGenerator.generateSolution(
          rows: config.rows,
          columns: config.columns,
          suspects: suspects,
          objects: objects,
          zones: zones,
          victimId: victimId,
          killerId: killerId,
        );
      } catch (_) {
        rejectionCounts['solution_failed'] = (rejectionCounts['solution_failed'] ?? 0) + 1;
        continue;
      }

      final solution = solutionResult.solution;
      final objectPositions = solutionResult.objectPositions;

      final placedObjects = objects.map((obj) {
        return PlacedObjectData(
          object: obj,
          position: objectPositions[obj.id]!,
        );
      }).toList();

      var tempCase = CaseData(
        id: caseIdPrefix,
        title: mystery.title,
        description: mystery.description,
        difficulty: _mapDifficulty(config.targetDifficulty ?? DifficultyLevel.medium),
        boardRows: config.rows,
        boardColumns: config.columns,
        zones: zones,
        suspects: suspects,
        victimId: victimId,
        killerId: killerId,
        placedObjects: placedObjects,
        clues: const [],
        globalRules: const [],
        solution: solution,
        zoneTheme: mystery.theme,
      );

      // =======================================================================
      // CONSTRUCCIÓN DE CADENA DEDUCTIVA HUMANA (1 PERSONAJE = 1 TARJETA)
      // =======================================================================
      final chainResult = deductionChainGenerator.generateChain(
        tempCase,
        random: rand,
        targetDifficulty: adaptiveChainDifficulty ?? config.targetDifficulty,
      );
      if (chainResult == null) {
        rejectionCounts['chain_failed'] = (rejectionCounts['chain_failed'] ?? 0) + 1;
        continue;
      }

      tempCase = tempCase.copyWith(
        clues: chainResult.clues,
        globalRules: chainResult.globalRules,
      );

      // Ejecutar simulación deductiva una sola vez y reutilizarla en evaluación, análisis y calibración
      final simResult = simulator.simulate(tempCase, chainResult.clues);

      // Validar calidad deductiva y cero grados de libertad
      if (!evaluator.isAcceptable(
        tempCase,
        chainResult.clues,
        simResult: simResult,
      )) {
        rejectionCounts['quality_rejected'] = (rejectionCounts['quality_rejected'] ?? 0) + 1;
        continue;
      }

      // Validar unicidad matemática con el solver una sola vez
      final solverResult = uniquenessValidator.validateResult(tempCase);
      solverCalls++;
      if (solverResult == null) {
        rejectionCounts['non_unique'] = (rejectionCounts['non_unique'] ?? 0) + 1;
        continue;
      }
      visitedNodes += solverResult.visitedNodes;

      final realAnalysis = _analyzer.analyze(
        tempCase,
        simResult: simResult,
        solverResult: solverResult,
      );

      // Clasificación honesta: siempre etiquetar el caso según su dificultad real medida.
      tempCase = tempCase.copyWith(
        difficulty: _mapDifficulty(realAnalysis.level),
        zoneTheme: tempCase.zoneTheme,
      );

      final calibratedAnalysis = difficultyCalibrator.calibrate(
        tempCase,
        config.targetDifficulty,
        minScore: config.minDifficultyScore,
        maxScore: config.maxDifficultyScore,
        simResult: simResult,
        solverResult: solverResult,
      );

      if (calibratedAnalysis == null) {
        rejectionCounts['difficulty_mismatch'] =
            (rejectionCounts['difficulty_mismatch'] ?? 0) + 1;

        // Ajuste adaptativo del perfil de cadena cuando se solicitan cotas numéricas de score
        if (config.maxDifficultyScore != null &&
            realAnalysis.difficultyScore > config.maxDifficultyScore!) {
          adaptiveChainDifficulty = _stepDownDifficulty(
            adaptiveChainDifficulty ?? config.targetDifficulty ?? DifficultyLevel.medium,
          );
        } else if (config.minDifficultyScore != null &&
            realAnalysis.difficultyScore < config.minDifficultyScore!) {
          adaptiveChainDifficulty = _stepUpDifficulty(
            adaptiveChainDifficulty ?? config.targetDifficulty ?? DifficultyLevel.medium,
          );
        }

        final withinNumericBounds =
            (config.minDifficultyScore == null ||
                realAnalysis.difficultyScore >= config.minDifficultyScore!) &&
            (config.maxDifficultyScore == null ||
                realAnalysis.difficultyScore <= config.maxDifficultyScore!);

        if (config.allowFallback &&
            withinNumericBounds &&
            (bestFallback == null || bestFallback.priority < 1)) {
          bestFallback = (
            caseData: tempCase,
            analysis: realAnalysis,
            reason:
                'difficulty_mismatch: requested ${config.targetDifficulty?.name}, '
                'got ${realAnalysis.level.name} (score ${realAnalysis.difficultyScore})',
            priority: 1,
          );
        }
        continue;
      }

      // Verificación de diversidad estructural frente a firmas recientes
      if (config.recentSignatures.isNotEmpty) {
        double maxSim = 0.0;
        for (final prevSig in config.recentSignatures) {
          final sim = signatureService.computeSimilarity(
            calibratedAnalysis.structuralSignature,
            prevSig,
          );
          if (sim > maxSim) maxSim = sim;
        }
        if (maxSim > config.maxSimilarityThreshold) {
          rejectionCounts['similarity_too_high'] =
              (rejectionCounts['similarity_too_high'] ?? 0) + 1;
          if (config.allowFallback &&
              (bestFallback == null || bestFallback.priority < 2)) {
            bestFallback = (
              caseData: tempCase,
              analysis: calibratedAnalysis,
              reason:
                  'similarity_too_high: ${maxSim.toStringAsFixed(2)} > ${config.maxSimilarityThreshold}',
              priority: 2,
            );
          }
          continue;
        }
      }

      stopwatch.stop();

      return (
        result: GenerationResult(
          caseData: tempCase,
          analysis: calibratedAnalysis,
          isFallback: false,
          statistics: GenerationStatistics(
            attemptsUsed: attempt + 1,
            generationDurationMs: stopwatch.elapsedMilliseconds,
            solverCalls: solverCalls,
            visitedNodes: visitedNodes,
            generatedClues: tempCase.clues.length,
            remainingClues: tempCase.clues.length,
            rejectionCounts: Map.unmodifiable(rejectionCounts),
          ),
        ),
        error: null,
      );
    }

    if (config.allowFallback && bestFallback != null) {
      stopwatch.stop();
      return (
        result: GenerationResult(
          caseData: bestFallback.caseData,
          analysis: bestFallback.analysis,
          isFallback: true,
          fallbackReason: bestFallback.reason,
          statistics: GenerationStatistics(
            attemptsUsed: config.maxAttempts,
            generationDurationMs: stopwatch.elapsedMilliseconds,
            solverCalls: solverCalls,
            visitedNodes: visitedNodes,
            generatedClues: bestFallback.caseData.clues.length,
            remainingClues: bestFallback.caseData.clues.length,
            rejectionCounts: Map.unmodifiable(rejectionCounts),
          ),
        ),
        error: null,
      );
    }

    stopwatch.stop();
    final immutableRejections = Map<String, int>.unmodifiable(rejectionCounts);
    return (
      result: null,
      error: CaseGenerationException(
        reason: CaseGenerationException.classifyFromRejections(
          immutableRejections,
        ),
        message:
            'No se pudo generar un caso válido dentro del rango configurado tras ${config.maxAttempts} intentos.',
        attemptsUsed: config.maxAttempts,
        rejectionCounts: immutableRejections,
      ),
    );
  }

  PuzzleDifficulty _mapDifficulty(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.trivial:
      case DifficultyLevel.easy:
        return PuzzleDifficulty.easy;
      case DifficultyLevel.medium:
        return PuzzleDifficulty.medium;
      case DifficultyLevel.hard:
      case DifficultyLevel.expert:
        return PuzzleDifficulty.hard;
    }
  }

  DifficultyLevel _stepDownDifficulty(DifficultyLevel current) {
    switch (current) {
      case DifficultyLevel.expert:
        return DifficultyLevel.hard;
      case DifficultyLevel.hard:
        return DifficultyLevel.medium;
      case DifficultyLevel.medium:
      case DifficultyLevel.easy:
      case DifficultyLevel.trivial:
        return DifficultyLevel.easy;
    }
  }

  DifficultyLevel _stepUpDifficulty(DifficultyLevel current) {
    switch (current) {
      case DifficultyLevel.trivial:
      case DifficultyLevel.easy:
        return DifficultyLevel.medium;
      case DifficultyLevel.medium:
        return DifficultyLevel.hard;
      case DifficultyLevel.hard:
      case DifficultyLevel.expert:
        return DifficultyLevel.expert;
    }
  }
}
