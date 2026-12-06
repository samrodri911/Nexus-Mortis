/// Causas clasificadas por las que puede fallar la generación procedimental de un caso.
enum CaseGenerationFailureReason {
  /// Parámetros estructurales o cotas de dificultad inválidos.
  invalidConfiguration,

  /// No se pudo construir una disposición solución válida para tablero, zonas y objetos.
  solutionPlacementFailed,

  /// No se pudo construir la cadena deductiva humana para las entidades del caso.
  deductionChainFailed,

  /// El caso generado no superó el replay deductivo humano o la validación de integridad.
  replayUnsolvableOrLowQuality,

  /// El solver CSP encontró 0 o múltiples soluciones matemáticas.
  nonUniqueSolution,

  /// Ningún candidato válido cayó dentro de la dificultad o ventana de score solicitada.
  difficultyOutOfRange,

  /// Los candidatos válidos excedieron el salto máximo de dificultad respecto al nivel previo.
  progressionJumpTooLarge,

  /// Todos los candidatos válidos superaron el umbral máximo de similitud estructural.
  insufficientDiversity,

  /// El candidato incumplió el requisito de regla global activa en campaña.
  globalRuleRequirementFailed,

  /// Se agotaron los intentos configurados sin obtener un candidato válido.
  attemptsExhausted,
}

/// Excepción explícita y clasificada cuando el generador procedimental no logra
/// producir un caso que cumpla estrictamente la configuración o política solicitada.
class CaseGenerationException implements Exception {
  const CaseGenerationException({
    required this.reason,
    required this.message,
    this.attemptsUsed = 0,
    this.rejectionCounts = const {},
    this.levelIndex,
    this.caseId,
  });

  final CaseGenerationFailureReason reason;
  final String message;
  final int attemptsUsed;
  final Map<String, int> rejectionCounts;
  final int? levelIndex;
  final String? caseId;

  /// Clasifica la causa principal a partir de los contadores de rechazo acumulados.
  static CaseGenerationFailureReason classifyFromRejections(
    Map<String, int> rejectionCounts,
  ) {
    if (rejectionCounts.isEmpty) {
      return CaseGenerationFailureReason.attemptsExhausted;
    }

    String? topKey;
    int topCount = -1;
    for (final entry in rejectionCounts.entries) {
      if (entry.value > topCount) {
        topKey = entry.key;
        topCount = entry.value;
      }
    }

    if (topKey == null) {
      return CaseGenerationFailureReason.attemptsExhausted;
    }

    if (topKey == 'solution_failed') {
      return CaseGenerationFailureReason.solutionPlacementFailed;
    }
    if (topKey == 'chain_failed') {
      return CaseGenerationFailureReason.deductionChainFailed;
    }
    if (topKey == 'quality_rejected' ||
        topKey.startsWith('integrity_validator_rejected')) {
      return CaseGenerationFailureReason.replayUnsolvableOrLowQuality;
    }
    if (topKey == 'non_unique') {
      return CaseGenerationFailureReason.nonUniqueSolution;
    }
    if (topKey == 'difficulty_mismatch' ||
        topKey == 'difficulty_score_out_of_range') {
      return CaseGenerationFailureReason.difficultyOutOfRange;
    }
    if (topKey == 'progression_jump_too_large') {
      return CaseGenerationFailureReason.progressionJumpTooLarge;
    }
    if (topKey == 'similarity_too_high') {
      return CaseGenerationFailureReason.insufficientDiversity;
    }
    if (topKey == 'campaign_case_requires_exact_one_global_rule') {
      return CaseGenerationFailureReason.globalRuleRequirementFailed;
    }

    return CaseGenerationFailureReason.attemptsExhausted;
  }

  @override
  String toString() {
    final buffer = StringBuffer('CaseGenerationException(${reason.name}');
    if (levelIndex != null) buffer.write(', level: $levelIndex');
    if (caseId != null) buffer.write(', caseId: $caseId');
    buffer.write(', attempts: $attemptsUsed');
    if (rejectionCounts.isNotEmpty) {
      buffer.write(', rejections: $rejectionCounts');
    }
    buffer.write('): $message');
    return buffer.toString();
  }
}
