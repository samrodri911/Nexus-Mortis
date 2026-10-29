import 'package:nexus_mortis/game/difficulty/models/difficulty_analysis.dart';
import 'package:nexus_mortis/game/generator/models/generation_statistics.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';

/// Resultado exitoso de la generación de un puzzle.
class GenerationResult {
  const GenerationResult({
    required this.caseData,
    required this.analysis,
    required this.statistics,
    this.isFallback = false,
    this.fallbackReason,
  });

  /// El caso generado, listo para ser jugado o guardado.
  final CaseData caseData;

  /// El análisis de dificultad real del puzzle generado.
  final DifficultyAnalysis analysis;

  /// Métricas de performance, eficiencia y motivos de rechazo de la generación.
  final GenerationStatistics statistics;

  /// Indica si este resultado es un fallback válido porque no se alcanzó el perfil
  /// de dificultad o el umbral de diversidad estructural dentro de `maxAttempts`.
  final bool isFallback;

  /// Razón explícita por la cual se activó el fallback (o `null` si `isFallback == false`).
  final String? fallbackReason;
}
