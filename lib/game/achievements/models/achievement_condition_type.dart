/// Tipos declarativos de condiciones para evaluar logros.
enum AchievementConditionType {
  /// Requiere haber resuelto un número mínimo de puzzles totales.
  puzzlesSolved,

  /// Requiere haber acumulado una cantidad mínima de estrellas totales.
  starsEarned,

  /// Requiere resolver un caso obteniendo 3 estrellas.
  threeStarsCase,

  /// Requiere resolver un caso sin usar pistas.
  noHintsUsed,

  /// Requiere completar todos los casos del volumen de campaña procedural.
  campaignComplete,

  /// Requiere resolver un caso sin cometer ningún error.
  noMistakes,

  /// Requiere haber resuelto un número mínimo de casos procedimentales.
  proceduralSolved,
}
