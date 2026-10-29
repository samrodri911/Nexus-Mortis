import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';

/// Resultado del análisis de dificultad de un puzzle.
///
/// Incluye tanto la clasificación final como las métricas causales y de estrategias
/// que permitieron calcularla, para facilitar depuración y ajuste de umbrales.
class DifficultyAnalysis {
  const DifficultyAnalysis({
    required this.level,
    required this.visitedNodes,
    required this.solutionCount,
    required this.clueCount,
    required this.suspectCount,
    this.difficultyScore = 0,
    this.causalChainDepth = 1,
    this.suspectCausalChainDepth = 1,
    this.dependentSuspectCount = 0,
    this.directClueRatio = 0.0,
    this.requiredStrategies = const {},
    this.structuralSignature = '',
  });

  /// Clasificación de dificultad calculada.
  final DifficultyLevel level;

  /// Puntuación continua de dificultad (0 a 100).
  final int difficultyScore;

  /// Número de nodos explorados por el solver (proxy de unicidad CSP).
  final int visitedNodes;

  /// Número de soluciones encontradas (1 = válido, 0 = imposible, >1 = ambiguo).
  final int solutionCount;

  /// Número de pistas del caso.
  final int clueCount;

  /// Número de sospechosos del caso.
  final int suspectCount;

  /// Profundidad máxima en el Grafo Causal de Dependencias (DAG) incluyendo víctima.
  final int causalChainDepth;

  /// Profundidad máxima en el DAG causal entre los sospechosos (1 = independientes, >=2 = cadena).
  final int suspectCausalChainDepth;

  /// Cantidad de sospechosos cuya posición no puede determinarse leyendo su pista en aislamiento.
  final int dependentSuspectCount;

  /// Proporción de tarjetas de sospechosos que determinan directamente 1 celda con 1 restricción (0.0 .. 1.0).
  final double directClueRatio;

  /// Estrategias de razonamiento genuinamente empleadas durante la resolución.
  final Set<ReasoningStrategy> requiredStrategies;

  /// Firma estructural normalizada del caso para comparación de diversidad.
  final String structuralSignature;

  @override
  String toString() {
    return 'DifficultyAnalysis('
        'level: ${level.name}, '
        'score: $difficultyScore, '
        'causalDepth: $causalChainDepth (suspects: $suspectCausalChainDepth), '
        'dependentSuspects: $dependentSuspectCount, '
        'strategies: ${requiredStrategies.map((s) => s.name).join("+")}, '
        'nodes: $visitedNodes, '
        'solutions: $solutionCount'
        ')';
  }
}
