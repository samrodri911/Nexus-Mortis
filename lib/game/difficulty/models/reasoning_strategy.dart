/// Catálogo de estrategias de razonamiento lógico humano empleadas para resolver un caso.
///
/// A diferencia de [ClueType] o [SpatialRelation] (que describen qué dice textualmente
/// una pista), [ReasoningStrategy] clasifica qué operación mental y deductiva
/// necesita aplicar el jugador para determinar las posiciones.
enum ReasoningStrategy {
  /// Tipo 1: Deducción espacial directa (una única relación frente a un objeto o estancia fija).
  directSpatial,

  /// Tipo 2: Intersección de restricciones (conjunción de 2+ condiciones donde ninguna basta sola).
  constraintIntersection,

  /// Tipo 3: Deducción por exclusión (descarte mediante negaciones: notInZone, notAdjacentTo, different*).
  exclusionDeduction,

  /// Tipo 4: Relaciones entre sospechosos (dependencia posicional directa o simétrica entre dos personas).
  suspectRelation,

  /// Tipo 5: Cadenas de deducción (un sospechoso requiere resolver antes otro sospechoso vía DAG causal).
  deductionChain,

  /// Tipo 6: Restricciones geométricas del tablero (bloqueo de celdas candidatas por muebles o topología).
  geometricRestriction,

  /// Tipo 7: Deducción combinatoria y restricciones globales (líneas forzadas Murdoku, saturación y reglas globales).
  combinatorialGlobal,

  /// Tipo 8: Caso mixto (combinación interdependiente de múltiples familias estratégicas en cadena).
  mixedStrategy,
}
