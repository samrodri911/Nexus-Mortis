import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nexus_mortis/data/local/mappers/active_game_json_codec.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';

/// Implementación IndexedDB de [ActiveGameRepository] para Flutter Web.
class WebActiveGameRepository implements ActiveGameRepository {
  WebActiveGameRepository(this._db);

  static const String _recordKey = 'default';
  final WebStorageDatabase _db;

  @override
  Future<ActiveGameState?> loadGame() async {
    try {
      final map = await _db.readMap(
        WebStorageDatabase.activeGameStore,
        _recordKey,
        operation: 'loadGame',
        errorMessage: 'No se pudo leer la partida guardada en el navegador.',
      );
      if (map == null) return null;
      return ActiveGameJsonCodec.fromJson(map);
    } on StorageCorruptDataException catch (e, st) {
      debugPrint('[WebActiveGameRepository.loadGame] Raíz corrupta eliminada: $e\n$st');
      await _clearCorruptSafely();
      return null;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebActiveGameRepository.loadGame] Snapshot corrupto eliminado: $e\n$st');
      await _clearCorruptSafely();
      return null;
    }
  }

  Future<void> _clearCorruptSafely() async {
    try {
      await clearGame();
    } catch (clearErr, clearSt) {
      debugPrint(
        '[WebActiveGameRepository.loadGame] Error limpiando snapshot corrupto: $clearErr\n$clearSt',
      );
    }
  }

  @override
  Future<void> saveGame(ActiveGameState state) {
    try {
      final payload = ActiveGameJsonCodec.toJson(state);
      return _db.putMap(
        WebStorageDatabase.activeGameStore,
        _recordKey,
        payload,
        operation: 'saveGame',
        errorMessage: 'No se pudo guardar la partida en el navegador.',
      );
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebActiveGameRepository.saveGame] $e\n$st');
      throw StorageException(
        operation: 'saveGame',
        message: 'No se pudo serializar o guardar la partida activa.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clearGame() {
    return _db.deleteKey(
      WebStorageDatabase.activeGameStore,
      _recordKey,
      operation: 'clearGame',
      errorMessage: 'No se pudo limpiar la partida guardada en el navegador.',
    );
  }
}
