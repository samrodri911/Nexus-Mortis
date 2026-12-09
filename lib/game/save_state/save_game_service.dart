import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';

/// Orquesta la persistencia de la partida en curso.
class SaveGameService {
  SaveGameService(this._repository);

  final ActiveGameRepository _repository;

  /// Exporta el estado lógico actual del tablero junto con métricas de sesión y lo guarda en disco.
  Future<ActiveGameState> saveCurrentGame(
    String caseId,
    BoardController controller, {
    int mistakes = 0,
    int hintsUsed = 0,
    int elapsedSeconds = 0,
    List<String> reviewedClueIds = const [],
    List<String> purchasedHints = const [],
    String? sessionStatusName,
  }) async {
    final boardState = controller.exportGameState(caseId);
    final state = boardState.copyWith(
      mistakes: mistakes,
      hintsUsed: hintsUsed,
      elapsedSeconds: elapsedSeconds,
      reviewedClueIds: reviewedClueIds,
      purchasedHints: purchasedHints,
      sessionStatusName: sessionStatusName,
    );
    await _repository.saveGame(state);
    return state;
  }

  /// Persiste un [ActiveGameState] ya construido sin alterar marcas de tablero.
  Future<void> saveSnapshot(ActiveGameState state) async {
    await _repository.saveGame(state);
  }

  /// Carga la partida guardada (si existe).
  Future<ActiveGameState?> loadGame() async {
    return await _repository.loadGame();
  }

  /// Limpia la partida activa (se invoca al ganar o al abandonar el caso).
  Future<void> clearGame() async {
    await _repository.clearGame();
  }
}
