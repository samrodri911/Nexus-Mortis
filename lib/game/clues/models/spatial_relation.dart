/// Tipos de relaciones espaciales y lógicas entre entidades en el tablero.
enum SpatialRelation {
  // Adyacencia ortogonal (Von Neumann)
  adjacentTo,
  notAdjacentTo,

  // Relaciones cardinales relativas (misma fila o misma columna)
  leftOf,
  rightOf,
  above,
  below,

  // Pertenencia a Zonas
  inZone,
  notInZone,

  // Co-localización en filas y columnas
  sameRow,
  sameColumn,
  differentRow,
  differentColumn,

  // Relaciones direccionales inmediatas (distancia ortogonal = 1)
  immediatelyNorthOf,
  immediatelySouthOf,
  immediatelyEastOf,
  immediatelyWestOf,

  // Relaciones inter-entidad compatibles con la invariante Murdoku (filas y columnas distintas)
  /// En diagonal inmediata (|r1 - r2| == 1 && |c1 - c2| == 1).
  diagonallyAdjacentTo,

  /// En una habitación/estancia distinta a la de la entidad objetivo (zone(A) != zone(B)).
  differentZoneFrom,

  /// En una fila estrictamente más al norte (r1 < r2), sin exigir misma columna.
  northRowOf,

  /// En una fila estrictamente más al sur (r1 > r2), sin exigir misma columna.
  southRowOf,

  /// En una columna estrictamente más al oeste (c1 < c2), sin exigir misma fila.
  westColOf,

  /// En una columna estrictamente más al este (c1 > c2), sin exigir misma fila.
  eastColOf;

  /// Indica si esta relación es una exclusión negativa.
  bool get isExclusion {
    switch (this) {
      case SpatialRelation.notAdjacentTo:
      case SpatialRelation.notInZone:
      case SpatialRelation.differentRow:
      case SpatialRelation.differentColumn:
      case SpatialRelation.differentZoneFrom:
        return true;
      default:
        return false;
    }
  }

  /// Indica si esta relación define una coordenada inmediata única respecto a un objeto fijo.
  bool get isImmediatePinpoint {
    switch (this) {
      case SpatialRelation.immediatelyNorthOf:
      case SpatialRelation.immediatelySouthOf:
      case SpatialRelation.immediatelyEastOf:
      case SpatialRelation.immediatelyWestOf:
        return true;
      default:
        return false;
    }
  }

  /// Verifica formalmente si esta relación es matemáticamente compatible y no tautológica
  /// bajo las reglas Murdoku (1 persona por fila y 1 por columna) para el tipo de objetivo dado.
  bool isCompatibleWithTarget({
    required bool isObject,
    required bool isZone,
    required bool isSuspect,
  }) {
    if (isZone) {
      return this == SpatialRelation.inZone || this == SpatialRelation.notInZone;
    }
    if (isObject) {
      return this != SpatialRelation.inZone && this != SpatialRelation.notInZone;
    }
    if (isSuspect) {
      // Bajo Murdoku (r1 != r2 && c1 != c2):
      // - adjacentTo, sameRow, sameColumn, immediately*Of, leftOf, rightOf, above, below
      //   exigen compartir fila o columna -> matemáticamente imposibles entre sospechosos.
      // - notAdjacentTo, differentRow, differentColumn son siempre verdaderas cuando
      //   r1 != r2 && c1 != c2 -> tautológicas (aportan 0 información adicional a Murdoku).
      switch (this) {
        case SpatialRelation.diagonallyAdjacentTo:
        case SpatialRelation.differentZoneFrom:
        case SpatialRelation.northRowOf:
        case SpatialRelation.southRowOf:
        case SpatialRelation.westColOf:
        case SpatialRelation.eastColOf:
          return true;
        default:
          return false;
      }
    }
    return false;
  }
}
