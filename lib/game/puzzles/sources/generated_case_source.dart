import 'dart:async';

import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/generator/models/generation_result.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/puzzles/models/case_source.dart';
import 'package:nexus_mortis/game/puzzles/models/generated_case_metadata.dart';
import 'package:nexus_mortis/game/puzzles/services/case_identity_factory.dart';

/// Fuente de casos generados procedimentalmente.
/// Aísla la complejidad del PuzzleGenerator del resto del motor.
class GeneratedCaseSource implements CaseSource {
  GeneratedCaseSource({
    PuzzleGenerator? puzzleGenerator,
  }) : _puzzleGenerator = puzzleGenerator ?? PuzzleGenerator();

  final PuzzleGenerator _puzzleGenerator;

  /// Genera un nuevo caso al vuelo.
  CaseData generateNew(GeneratorConfig config, CaseIdentityFactory identityFactory) {
    final baseSeed = config.randomSeed ?? DateTime.now().millisecondsSinceEpoch;
    int currentSeed = baseSeed;
    GenerationResult? result;
    CaseGenerationException? lastError;

    // Intentar generar con la semilla provista o iterar semillas consecutivas si fue aleatoria
    for (int attempt = 0; attempt < 5; attempt++) {
      final attemptConfig = GeneratorConfig(
        rows: config.rows,
        columns: config.columns,
        suspectCount: config.suspectCount,
        objectCount: config.objectCount,
        targetDifficulty: config.targetDifficulty,
        minDifficultyScore: config.minDifficultyScore,
        maxDifficultyScore: config.maxDifficultyScore,
        minClues: config.minClues,
        maxClues: config.maxClues,
        maxAttempts: config.maxAttempts,
        recentSignatures: config.recentSignatures,
        maxSimilarityThreshold: config.maxSimilarityThreshold,
        allowFallback: config.allowFallback,
        randomSeed: currentSeed,
      );

      try {
        result = _puzzleGenerator.generateOrThrow(attemptConfig);
        break;
      } on CaseGenerationException catch (e) {
        lastError = e;
        if (config.randomSeed != null) break; // Si se especificó una semilla fija, no cambiarla
        currentSeed++;
      }
    }

    if (result == null) {
      throw lastError ??
          const CaseGenerationException(
            reason: CaseGenerationFailureReason.attemptsExhausted,
            message: 'No se pudo generar un puzzle con la configuración provista.',
          );
    }

    final id = identityFactory.createProceduralId(currentSeed);
    return _copyWithIdentity(result.caseData, id, CaseOrigin.procedural);
  }

  /// Reconstruye un caso procedimental de manera determinista utilizando su metadata.
  FutureOr<CaseData?> reconstructCase(String id, GeneratedCaseMetadata metadata) {
    final config = GeneratorConfig(
      rows: metadata.rows,
      columns: metadata.columns,
      suspectCount: metadata.suspects,
      objectCount: metadata.objects,
      targetDifficulty: metadata.difficulty,
      randomSeed: metadata.seed,
      allowFallback: false,
    );

    final result = _puzzleGenerator.generate(config);
    if (result == null) return null;

    return _copyWithIdentity(result.caseData, id, CaseOrigin.procedural);
  }

  @override
  FutureOr<CaseData?> getCase(String id) {
    // La fuente generada requiere metadata explícita para reconstruir.
    // Esta implementación base sin metadata retorna nulo.
    return null;
  }

  CaseData _copyWithIdentity(CaseData data, String newId, CaseOrigin origin) {
    return CaseData(
      id: newId,
      title: data.title,
      description: data.description,
      difficulty: data.difficulty,
      boardRows: data.boardRows,
      boardColumns: data.boardColumns,
      zones: data.zones,
      suspects: data.suspects,
      victimId: data.victimId,
      killerId: data.killerId,
      placedObjects: data.placedObjects,
      clues: data.clues,
      globalRules: data.globalRules,
      solution: data.solution,
      requiredCaseId: data.requiredCaseId,
      origin: origin,
      zoneTheme: data.zoneTheme,
    );
  }
}
