import 'package:nexus_mortis/game/player/models/player_assignment.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';

/// Representa una foto del estado completo del tablero del jugador
/// en un momento dado.
///
/// Este modelo aísla al tablero visual (Flame) de los sistemas
/// lógicos (Validación, Progreso, Hints).
class PlayerBoardState {
  const PlayerBoardState({
    required this.assignments,
    required this.eliminatedCells,
    this.confirmedPositions = const {},
    this.autoEliminatedCells = const {},
  });

  /// Estado de candidatos de cada sospechoso.
  final List<PlayerAssignment> assignments;

  /// Posiciones que el jugador ha marcado explícitamente con una X.
  final Set<CellPosition> eliminatedCells;

  /// Posiciones explícitamente confirmadas (selladas) por sospechoso.
  /// Nunca incluye hipótesis o candidatos sin confirmar.
  final Map<String, CellPosition> confirmedPositions;

  /// Celdas descartadas automáticamente por [autoEliminationSources], mapeando
  /// cada celda al conjunto de sospechosos confirmados que originaron el bloqueo.
  final Map<CellPosition, Set<String>> autoEliminatedCells;
}
