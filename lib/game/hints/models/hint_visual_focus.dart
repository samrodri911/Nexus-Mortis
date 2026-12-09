import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';

/// Tipo de foco visual contextual asociado a una ayuda en el tablero Flame.
///
/// Modelo puramente de dominio, independiente de Flutter y de Flame.
enum HintFocusKind {
  cell,
  errorCell,
  objectCell,
  zone,
  row,
  column,
  spatialLink,
}

/// Descriptor inmutable del elemento del tablero relacionado con una ayuda.
class HintVisualFocus {
  const HintVisualFocus({
    required this.kind,
    this.cell,
    this.relatedCell,
    this.row,
    this.col,
    this.zoneId,
    this.suspectId,
  });

  final HintFocusKind kind;
  final CellPosition? cell;
  final CellPosition? relatedCell;
  final int? row;
  final int? col;
  final String? zoneId;
  final String? suspectId;
}
