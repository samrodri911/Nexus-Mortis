import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb, visibleForTesting;

import 'package:nexus_mortis/core/utils/runtime_env.dart';
import 'package:nexus_mortis/data/local/mappers/case_data_mapper.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/models/campaign_case_record.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';
import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/level_policy.dart';
import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/generator/models/generation_result.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_structure_signature.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/services/case_identity_factory.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

/// Registro de diagnóstico detallado para un intento fallido de generación.
class GenerationRejectionDiagnostic {
  const GenerationRejectionDiagnostic({
    required this.attempt,
    required this.seed,
    required this.reason,
    this.details,
  });

  final int attempt;
  final int seed;
  final String reason;
  final String? details;

  @override
  String toString() => 'Intento $attempt (seed: $seed): $reason ${details != null ? "[$details]" : ""}';
}

/// Servicio de gestión de la Campaña Continua de Nexus Mortis 100% procedural.
///
/// La campaña no utiliza ningún caso estático o demo; todos los niveles (0..N)
/// son generados proceduralmente, validados bajo doble verificación (Solver + HumanReplay),
/// calibrados según su [LevelPolicy] y persistidos en el repositorio local.
class CaseCampaignService {
  CaseCampaignService({
    required this.campaignCaseRepository,
    PuzzleGenerator? puzzleGenerator,
    CaseIntegrityValidator? validator,
    DifficultyAnalyzer? analyzer,
    HumanDeductionReplay? replay,
    this.identityFactory = const CaseIdentityFactory(),
  })  : _useDefaultPipeline = puzzleGenerator == null &&
            validator == null &&
            analyzer == null &&
            replay == null,
        _puzzleGenerator = puzzleGenerator ?? PuzzleGenerator(),
        _validator = validator ?? CaseIntegrityValidator(),
        _analyzer = analyzer ?? DifficultyAnalyzer(PuzzleSolver()),
        _replay = replay ?? const HumanDeductionReplay();

  final CampaignCaseRepository campaignCaseRepository;
  final bool _useDefaultPipeline;
  final PuzzleGenerator _puzzleGenerator;
  final CaseIntegrityValidator _validator;
  final DifficultyAnalyzer _analyzer;
  final HumanDeductionReplay _replay;
  final CaseIdentityFactory identityFactory;

  List<CaseData>? _cachedCases;
  Future<void>? _activeBatchGeneration;

  /// Retorna la lista ordenada completa de todos los casos generados y persistidos en la campaña.
  Future<List<CaseData>> getAvailableCases() async {
    if (_cachedCases != null) {
      return _cachedCases!;
    }

    final entities = await campaignCaseRepository.getAllCases();

    // Detección automática y saneamiento de datos legacy reales (empezaban en case_004 o tenían lista de globalRules vacía),
    // sin destruir nunca un expediente con caseJson corrupto para no sustituir el caso original del jugador.
    final hasLegacyOrMissingRules = entities.isNotEmpty &&
        (!entities.any((e) => e.caseId == 'case_001') ||
            entities.first.caseIndex != 0 ||
            entities.any(_isLegacyWithoutGlobalRules));

    if (hasLegacyOrMissingRules) {
      await campaignCaseRepository.clear();
      _cachedCases = null;
      await _generateNextBatch(currentTotal: 0);
      return _cachedCases!;
    }

    final proceduralCases = <CaseData>[];
    for (final entity in entities) {
      proceduralCases.add(_reconstructFromEntity(entity));
    }

    _cachedCases = proceduralCases;
    return _cachedCases!;
  }

  bool _isLegacyWithoutGlobalRules(CampaignCaseRecord entity) {
    final rawJson = entity.caseJson;
    if (rawJson == null || rawJson.isEmpty) return true;
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      final rules = decoded['globalRules'];
      return rules is! List || rules.isEmpty;
    } catch (_) {
      // Un JSON corrupto NO es una base legacy: debe preservarse y pasar por reconstrucción fiel o error explícito.
      return false;
    }
  }

  /// Busca un caso por su identificador único (ej: 'case_001', 'case_010').
  Future<CaseData?> getCase(String id) async {
    final allCases = await getAvailableCases();
    for (final c in allCases) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Asegura que exista un lote inicial de al menos 10 casos procedurales (Niveles 0..9)
  /// o genera un nuevo lote de 10 niveles si el jugador se aproxima al final de la lista.
  ///
  /// Si [waitForBackgroundBatch] es `false` y todavía quedan casos sin completar
  /// (`remainingUncompleted > 0`), lanza la generación en segundo plano sin bloquear la UI.
  Future<void> ensureBatchAvailable(
    PlayerProgress progress, {
    bool waitForBackgroundBatch = true,
  }) async {
    final cases = await getAvailableCases();

    // 1. Si no se ha generado el primer lote (0 casos), generarlo inmediatamente (0..9)
    if (cases.isEmpty) {
      await _generateNextBatch(currentTotal: 0);
      return;
    }

    // 2. Proactividad de campaña: Si quedan menos de 4 casos sin completar o se completó el último
    final completedCount = cases.where((c) => progress.completedCases.containsKey(c.id)).length;
    final remainingUncompleted = cases.length - completedCount;
    if (remainingUncompleted < 4 || progress.completedCases.containsKey(cases.last.id)) {
      if (remainingUncompleted > 0 && !waitForBackgroundBatch) {
        // Pre-generación en segundo plano cuando aún existen casos jugables disponibles.
        unawaited(_generateNextBatch(currentTotal: cases.length));
        return;
      }
      await _generateNextBatch(currentTotal: cases.length);
    }
  }

  /// Futura operación de generación en curso si hay un lote pre-generándose en segundo plano.
  Future<void>? get activeBatchGeneration => _activeBatchGeneration;

  /// Devuelve el próximo caso a jugar (el primer caso desbloqueado y no completado).
  Future<CaseData?> getNextCase(PlayerProgress progress) async {
    await ensureBatchAvailable(progress);
    final cases = await getAvailableCases();

    for (int i = 0; i < cases.length; i++) {
      final c = cases[i];
      final isCompleted = progress.completedCases.containsKey(c.id);
      final isUnlocked = i == 0 ||
          c.requiredCaseId == null ||
          progress.completedCases.containsKey(c.requiredCaseId) ||
          (i > 0 && progress.completedCases.containsKey(cases[i - 1].id));

      if (isUnlocked && !isCompleted) {
        return c;
      }
    }

    return null;
  }

  /// Genera y persiste un lote de 10 casos procedurales de forma independiente y transaccional.
  Future<void> _generateNextBatch({required int currentTotal}) {
    final inFlight = _activeBatchGeneration;
    if (inFlight != null) return inFlight;

    final future = _runBatchGeneration(currentTotal: currentTotal).whenComplete(() {
      _activeBatchGeneration = null;
    });
    _activeBatchGeneration = future;
    return future;
  }

  Future<void> _runBatchGeneration({required int currentTotal}) async {
    final random = Random();
    int? lastScore;
    const signatureService = PuzzleStructureSignature();
    final recentSignatures = <String>[];

    if (currentTotal > 0) {
      final existing = await getAvailableCases();
      if (existing.isNotEmpty) {
        final lastCase = existing.last;
        final lastSim = _replay.simulate(lastCase, lastCase.clues);
        lastScore = _analyzer.calculateScore(lastCase, simResult: lastSim);
        final startIdx = max(0, existing.length - 5);
        for (int idx = startIdx; idx < existing.length; idx++) {
          final c = existing[idx];
          final sim = _replay.simulate(c, c.clues);
          recentSignatures.add(signatureService.buildSignature(c, simResult: sim));
        }
      }
    }

    String? lastCaseId = currentTotal > 0 ? (await getAvailableCases()).last.id : null;

    for (int i = 0; i < 10; i++) {
      final levelIndex = currentTotal + i;
      final caseNumber = levelIndex + 1;
      final caseId = 'case_${caseNumber.toString().padLeft(3, '0')}';
      final baseSeed = random.nextInt(9000000) + 1000000;
      final signaturesSnapshot = List<String>.unmodifiable(recentSignatures);

      final GeneratedLevelOutcome generated;
      if (kIsWeb) {
        await Future<void>.delayed(Duration.zero);
        generated = await generateSingleLevelCooperative(
          levelIndex: levelIndex,
          baseSeed: baseSeed,
          lastCaseId: lastCaseId,
          lastScore: lastScore,
          recentSignatures: signaturesSnapshot,
          puzzleGenerator: _useDefaultPipeline ? null : _puzzleGenerator,
          validator: _useDefaultPipeline ? null : _validator,
          analyzer: _useDefaultPipeline ? null : _analyzer,
          replay: _useDefaultPipeline ? null : _replay,
        );
      } else if (_useDefaultPipeline) {
        generated = await runCpuTask(
          () => _generateSingleLevel(
            levelIndex: levelIndex,
            baseSeed: baseSeed,
            lastCaseId: lastCaseId,
            lastScore: lastScore,
            recentSignatures: signaturesSnapshot,
          ),
        );
      } else {
        generated = _generateSingleLevel(
          levelIndex: levelIndex,
          baseSeed: baseSeed,
          lastCaseId: lastCaseId,
          lastScore: lastScore,
          recentSignatures: signaturesSnapshot,
          puzzleGenerator: _puzzleGenerator,
          validator: _validator,
          analyzer: _analyzer,
          replay: _replay,
        );
      }

      final validCase = generated.validCase;
      final winningSeed = generated.winningSeed;
      final winningScore = generated.winningScore;
      final winningSignature = generated.winningSignature;

      if (winningSignature != null && winningSignature.isNotEmpty) {
        recentSignatures.add(winningSignature);
        if (recentSignatures.length > 5) {
          recentSignatures.removeAt(0);
        }
      }

      // Persistir de forma transaccional independiente cada nivel
      final record = CampaignCaseRecord(
        caseId: caseId,
        caseIndex: levelIndex,
        title: validCase.title,
        description: validCase.description,
        difficulty: validCase.difficulty.name,
        difficultyScore: winningScore,
        seed: winningSeed,
        rows: validCase.boardRows,
        columns: validCase.boardColumns,
        suspects: validCase.suspects.length,
        objects: validCase.placedObjects.length,
        caseJson: jsonEncode(CaseDataMapper.toJson(validCase)),
        requiredCaseId: lastCaseId,
      );

      await campaignCaseRepository.saveCases([record]);
      lastCaseId = caseId;
      lastScore = winningScore;
    }

    _cachedCases = null; // Invalidar caché
    await getAvailableCases(); // Recargar casos actualizados
  }

  CaseData _reconstructFromEntity(CampaignCaseRecord entity) {
    final rawJson = entity.caseJson;
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
        return CaseDataMapper.fromJson(decoded);
      } catch (e, st) {
        debugPrint(
          '[CaseCampaignService._reconstructFromEntity] caseJson inválido para ${entity.caseId}: $e\n$st',
        );
      }
    }

    // Si caseJson está dañado, intentar reconstrucción determinista fiel sin sustituir por otro caso.
    final policy = LevelPolicy.forLevel(entity.caseIndex);
    final matchesPolicyDims = policy.rows == entity.rows &&
        policy.columns == entity.columns &&
        policy.suspectCount == entity.suspects &&
        policy.objectCount == entity.objects;

    if (matchesPolicyDims) {
      final config = GeneratorConfig(
        rows: entity.rows,
        columns: entity.columns,
        suspectCount: entity.suspects,
        objectCount: entity.objects,
        targetDifficulty: policy.targetDifficulty,
        minDifficultyScore: policy.minDifficultyScore,
        maxDifficultyScore: policy.maxDifficultyScore,
        randomSeed: entity.seed,
        maxAttempts: 10,
        allowFallback: false,
      );

      final result = _puzzleGenerator.generate(config);
      if (result != null) {
        final caseNumber = entity.caseIndex + 1;
        final expectedTitle =
            'Expediente #${caseNumber.toString().padLeft(2, '0')}: ${result.caseData.title}';
        final exactMatch = result.caseData.boardRows == entity.rows &&
            result.caseData.boardColumns == entity.columns &&
            result.caseData.suspects.length == entity.suspects &&
            result.caseData.placedObjects.length == entity.objects &&
            (entity.title.isEmpty || expectedTitle == entity.title);

        if (exactMatch) {
          final puzzleDiff = PuzzleDifficulty.values.firstWhere(
            (e) => e.name == entity.difficulty,
            orElse: () => PuzzleDifficulty.medium,
          );

          return CaseData(
            id: entity.caseId,
            title: entity.title.isNotEmpty ? entity.title : expectedTitle,
            description: entity.description.isNotEmpty
                ? entity.description
                : result.caseData.description,
            difficulty: puzzleDiff,
            boardRows: result.caseData.boardRows,
            boardColumns: result.caseData.boardColumns,
            zones: result.caseData.zones,
            suspects: result.caseData.suspects,
            victimId: result.caseData.victimId,
            killerId: result.caseData.killerId,
            placedObjects: result.caseData.placedObjects,
            clues: result.caseData.clues,
            globalRules: result.caseData.globalRules,
            solution: result.caseData.solution,
            requiredCaseId: entity.requiredCaseId,
            origin: CaseOrigin.campaign,
            zoneTheme: result.caseData.zoneTheme,
          );
        }
      }
    }

    throw StorageException(
      operation: 'reconstructCase',
      message:
          'El expediente ${entity.caseId} tiene datos dañados y no pudo reconstruirse fielmente.',
    );
  }
}

typedef GeneratedLevelOutcome = ({
  CaseData validCase,
  int winningSeed,
  int winningScore,
  String? winningSignature,
});

/// Ejecuta un único intento determinista de generación y validación estricta de nivel.
GeneratedLevelOutcome? _trySingleLevelAttempt({
  required int attempt,
  required int levelIndex,
  required int caseNumber,
  required String caseId,
  required int baseSeed,
  required String? lastCaseId,
  required int? lastScore,
  required List<String> recentSignatures,
  required LevelPolicy policy,
  required PuzzleGenerator generator,
  required CaseIntegrityValidator integrityValidator,
  required DifficultyAnalyzer difficultyAnalyzer,
  required HumanDeductionReplay humanReplay,
  required List<GenerationRejectionDiagnostic> diagnostics,
  required Map<String, int> rejectionCounts,
}) {
  final currentSeed = baseSeed + attempt * 17;
  // Relajar el filtro de similitud tras 80 intentos para garantizar convergencia dentro de la ventana de score
  final activeSignatures = attempt < 80 ? recentSignatures : const <String>[];
  final attemptConfig = GeneratorConfig(
    rows: policy.rows,
    columns: policy.columns,
    suspectCount: policy.suspectCount,
    objectCount: policy.objectCount,
    targetDifficulty: policy.targetDifficulty,
    minDifficultyScore: policy.minDifficultyScore,
    maxDifficultyScore: policy.maxDifficultyScore,
    randomSeed: currentSeed,
    maxAttempts: 10,
    recentSignatures: activeSignatures,
    maxSimilarityThreshold: 0.78,
    allowFallback: false,
  );

  final GenerationResult result;
  try {
    result = generator.generateOrThrow(attemptConfig);
  } on CaseGenerationException catch (e) {
    if (e.rejectionCounts.isEmpty) {
      rejectionCounts['puzzle_generator_null_result'] =
          (rejectionCounts['puzzle_generator_null_result'] ?? 0) + 1;
    } else {
      for (final entry in e.rejectionCounts.entries) {
        rejectionCounts[entry.key] = (rejectionCounts[entry.key] ?? 0) + entry.value;
      }
    }
    diagnostics.add(GenerationRejectionDiagnostic(
      attempt: attempt + 1,
      seed: currentSeed,
      reason: e.reason.name,
      details: e.rejectionCounts.isNotEmpty ? e.rejectionCounts.toString() : e.message,
    ));
    return null;
  }

  final candidate = CaseData(
    id: caseId,
    title: 'Expediente #${caseNumber.toString().padLeft(2, '0')}: ${result.caseData.title}',
    description: result.caseData.description,
    difficulty: result.caseData.difficulty,
    boardRows: result.caseData.boardRows,
    boardColumns: result.caseData.boardColumns,
    zones: result.caseData.zones,
    suspects: result.caseData.suspects,
    victimId: result.caseData.victimId,
    killerId: result.caseData.killerId,
    placedObjects: result.caseData.placedObjects,
    clues: result.caseData.clues,
    globalRules: result.caseData.globalRules,
    solution: result.caseData.solution,
    requiredCaseId: lastCaseId,
    origin: CaseOrigin.campaign,
    zoneTheme: result.caseData.zoneTheme,
  );

  // 1. Regla obligatoria de campaña: Cada caso generado debe tener exactamente 1 regla global activa
  if (candidate.globalRules.length != 1) {
    rejectionCounts['campaign_case_requires_exact_one_global_rule'] =
        (rejectionCounts['campaign_case_requires_exact_one_global_rule'] ?? 0) + 1;
    diagnostics.add(GenerationRejectionDiagnostic(
      attempt: attempt + 1,
      seed: currentSeed,
      reason: 'campaign_case_requires_exact_one_global_rule',
    ));
    return null;
  }

  // 2. Doble Validación de Integridad (Solver + HumanReplay == GroundTruth)
  final valResult = integrityValidator.validateDetailed(candidate);
  if (!valResult.isValid) {
    final key = 'integrity_validator_rejected: ${valResult.rejectionReason?.name}';
    rejectionCounts[key] = (rejectionCounts[key] ?? 0) + 1;
    diagnostics.add(GenerationRejectionDiagnostic(
      attempt: attempt + 1,
      seed: currentSeed,
      reason: key,
      details: valResult.details,
    ));
    return null;
  }

  // 3. Reutilizar Simulación Humana ya verificada para cálculo de Dificultad Deductiva Real
  final simResult =
      valResult.simulationResult ?? humanReplay.simulate(candidate, candidate.clues);
  final score = difficultyAnalyzer.calculateScore(candidate, simResult: simResult);

  // 4. Verificación estricta de Rango de Política (sin fallbacks fuera de rango)
  if (score < policy.minDifficultyScore || score > policy.maxDifficultyScore) {
    rejectionCounts['difficulty_score_out_of_range'] =
        (rejectionCounts['difficulty_score_out_of_range'] ?? 0) + 1;
    diagnostics.add(GenerationRejectionDiagnostic(
      attempt: attempt + 1,
      seed: currentSeed,
      reason: 'difficulty_score_out_of_range',
      details: 'score: $score, expected: [${policy.minDifficultyScore}..${policy.maxDifficultyScore}]',
    ));
    return null;
  }

  // 5. Verificación estricta de Continuidad con el Nivel Anterior (evitar picos)
  if (lastScore != null && (score - lastScore).abs() > policy.maxDeltaFromPrevious) {
    rejectionCounts['progression_jump_too_large'] =
        (rejectionCounts['progression_jump_too_large'] ?? 0) + 1;
    diagnostics.add(GenerationRejectionDiagnostic(
      attempt: attempt + 1,
      seed: currentSeed,
      reason: 'progression_jump_too_large',
      details: 'delta: ${(score - lastScore).abs()}, maxAllowed: ${policy.maxDeltaFromPrevious}',
    ));
    return null;
  }

  return (
    validCase: candidate,
    winningSeed: currentSeed,
    winningScore: score,
    winningSignature: result.analysis.structuralSignature,
  );
}

CaseGenerationException _buildExhaustedLevelException({
  required int levelIndex,
  required String caseId,
  required LevelPolicy policy,
  required Map<String, int> rejectionCounts,
  required List<GenerationRejectionDiagnostic> diagnostics,
}) {
  final immutableRejections = Map<String, int>.unmodifiable(rejectionCounts);
  return CaseGenerationException(
    reason: CaseGenerationException.classifyFromRejections(immutableRejections),
    levelIndex: levelIndex,
    caseId: caseId,
    attemptsUsed: 150,
    rejectionCounts: immutableRejections,
    message:
        'No se pudo generar un caso estrictamente dentro de la política '
        '(${policy.rows}x${policy.columns}, ${policy.suspectCount} sospechosos, '
        'score objetivo ${policy.targetDifficultyScore} ±${policy.scoreTolerance}) '
        'tras 150 intentos.\nÚltimos diagnósticos:\n${diagnostics.reversed.take(5).join("\n")}',
  );
}

/// Versión síncrona determinista expuesta para pruebas de equivalencia.
@visibleForTesting
GeneratedLevelOutcome generateSingleLevelSync({
  required int levelIndex,
  required int baseSeed,
  required String? lastCaseId,
  required int? lastScore,
  required List<String> recentSignatures,
  PuzzleGenerator? puzzleGenerator,
  CaseIntegrityValidator? validator,
  DifficultyAnalyzer? analyzer,
  HumanDeductionReplay? replay,
}) =>
    _generateSingleLevel(
      levelIndex: levelIndex,
      baseSeed: baseSeed,
      lastCaseId: lastCaseId,
      lastScore: lastScore,
      recentSignatures: recentSignatures,
      puzzleGenerator: puzzleGenerator,
      validator: validator,
      analyzer: analyzer,
      replay: replay,
    );

/// Genera y valida un único nivel de campaña (apto para ejecutarse en Isolate secundario).
GeneratedLevelOutcome _generateSingleLevel({
  required int levelIndex,
  required int baseSeed,
  required String? lastCaseId,
  required int? lastScore,
  required List<String> recentSignatures,
  PuzzleGenerator? puzzleGenerator,
  CaseIntegrityValidator? validator,
  DifficultyAnalyzer? analyzer,
  HumanDeductionReplay? replay,
}) {
  final generator = puzzleGenerator ?? PuzzleGenerator();
  final integrityValidator = validator ?? CaseIntegrityValidator();
  final difficultyAnalyzer = analyzer ?? DifficultyAnalyzer(PuzzleSolver());
  final humanReplay = replay ?? const HumanDeductionReplay();

  final caseNumber = levelIndex + 1;
  final caseId = 'case_${caseNumber.toString().padLeft(3, '0')}';
  final policy = LevelPolicy.forLevel(levelIndex);
  final impossibleContinuity = _checkImpossibleContinuityWindow(
    levelIndex: levelIndex,
    caseId: caseId,
    policy: policy,
    lastScore: lastScore,
  );
  if (impossibleContinuity != null) {
    throw impossibleContinuity;
  }

  final diagnostics = <GenerationRejectionDiagnostic>[];
  final rejectionCounts = <String, int>{};

  for (int attempt = 0; attempt < 150; attempt++) {
    final outcome = _trySingleLevelAttempt(
      attempt: attempt,
      levelIndex: levelIndex,
      caseNumber: caseNumber,
      caseId: caseId,
      baseSeed: baseSeed,
      lastCaseId: lastCaseId,
      lastScore: lastScore,
      recentSignatures: recentSignatures,
      policy: policy,
      generator: generator,
      integrityValidator: integrityValidator,
      difficultyAnalyzer: difficultyAnalyzer,
      humanReplay: humanReplay,
      diagnostics: diagnostics,
      rejectionCounts: rejectionCounts,
    );
    if (outcome != null) return outcome;
  }

  throw _buildExhaustedLevelException(
    levelIndex: levelIndex,
    caseId: caseId,
    policy: policy,
    rejectionCounts: rejectionCounts,
    diagnostics: diagnostics,
  );
}

/// Genera y valida un único nivel cediendo el event loop de forma cooperativa
/// cuando se supera [yieldBudgetMs], manteniendo determinismo idéntico a [_generateSingleLevel].
@visibleForTesting
Future<GeneratedLevelOutcome> generateSingleLevelCooperative({
  required int levelIndex,
  required int baseSeed,
  required String? lastCaseId,
  required int? lastScore,
  required List<String> recentSignatures,
  PuzzleGenerator? puzzleGenerator,
  CaseIntegrityValidator? validator,
  DifficultyAnalyzer? analyzer,
  HumanDeductionReplay? replay,
  int yieldBudgetMs = 12,
}) async {
  final generator = puzzleGenerator ?? PuzzleGenerator();
  final integrityValidator = validator ?? CaseIntegrityValidator();
  final difficultyAnalyzer = analyzer ?? DifficultyAnalyzer(PuzzleSolver());
  final humanReplay = replay ?? const HumanDeductionReplay();

  final caseNumber = levelIndex + 1;
  final caseId = 'case_${caseNumber.toString().padLeft(3, '0')}';
  final policy = LevelPolicy.forLevel(levelIndex);
  final impossibleContinuity = _checkImpossibleContinuityWindow(
    levelIndex: levelIndex,
    caseId: caseId,
    policy: policy,
    lastScore: lastScore,
  );
  if (impossibleContinuity != null) {
    throw impossibleContinuity;
  }

  final diagnostics = <GenerationRejectionDiagnostic>[];
  final rejectionCounts = <String, int>{};
  final sliceStopwatch = Stopwatch()..start();

  for (int attempt = 0; attempt < 150; attempt++) {
    final outcome = _trySingleLevelAttempt(
      attempt: attempt,
      levelIndex: levelIndex,
      caseNumber: caseNumber,
      caseId: caseId,
      baseSeed: baseSeed,
      lastCaseId: lastCaseId,
      lastScore: lastScore,
      recentSignatures: recentSignatures,
      policy: policy,
      generator: generator,
      integrityValidator: integrityValidator,
      difficultyAnalyzer: difficultyAnalyzer,
      humanReplay: humanReplay,
      diagnostics: diagnostics,
      rejectionCounts: rejectionCounts,
    );
    if (outcome != null) return outcome;

    if (sliceStopwatch.elapsedMilliseconds >= yieldBudgetMs) {
      await Future<void>.delayed(Duration.zero);
      sliceStopwatch
        ..reset()
        ..start();
    }
  }

  throw _buildExhaustedLevelException(
    levelIndex: levelIndex,
    caseId: caseId,
    policy: policy,
    rejectionCounts: rejectionCounts,
    diagnostics: diagnostics,
  );
}

CaseGenerationException? _checkImpossibleContinuityWindow({
  required int levelIndex,
  required String caseId,
  required LevelPolicy policy,
  required int? lastScore,
}) {
  if (lastScore == null) return null;
  final minAllowed = policy.minDifficultyScore > (lastScore - policy.maxDeltaFromPrevious)
      ? policy.minDifficultyScore
      : (lastScore - policy.maxDeltaFromPrevious);
  final maxAllowed = policy.maxDifficultyScore < (lastScore + policy.maxDeltaFromPrevious)
      ? policy.maxDifficultyScore
      : (lastScore + policy.maxDeltaFromPrevious);
  if (minAllowed <= maxAllowed) return null;

  return CaseGenerationException(
    reason: CaseGenerationFailureReason.progressionJumpTooLarge,
    levelIndex: levelIndex,
    caseId: caseId,
    attemptsUsed: 0,
    rejectionCounts: const {'progression_jump_too_large': 1},
    message:
        'Ventana de dificultad imposible para $caseId: rango de política '
        '[${policy.minDifficultyScore}..${policy.maxDifficultyScore}] sin '
        'intersección con continuidad [lastScore=$lastScore ±${policy.maxDeltaFromPrevious}].',
  );
}
