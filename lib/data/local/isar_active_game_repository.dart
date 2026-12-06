import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/mappers/active_game_mapper.dart';
import 'package:nexus_mortis/data/local/models/active_game_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';

/// Implementación de [ActiveGameRepository] que utiliza Isar.
class IsarActiveGameRepository implements ActiveGameRepository {
  IsarActiveGameRepository(this._isar);

  final Isar _isar;

  @override
  Future<ActiveGameState?> loadGame() async {
    final ActiveGameEntity? entity;
    try {
      entity = await _isar.activeGameEntitys.get(0);
    } catch (e, st) {
      debugPrint('[IsarActiveGameRepository.loadGame] $e\n$st');
      throw StorageException(
        operation: 'loadActiveGame',
        message: 'No se pudo leer la partida guardada.',
        cause: e,
        stackTrace: st,
      );
    }

    if (entity == null) {
      return null;
    }

    try {
      return ActiveGameMapper.toDomain(entity);
    } catch (e, st) {
      debugPrint(
        '[IsarActiveGameRepository.loadGame] Snapshot corrupto eliminado: $e\n$st',
      );
      // Recuperación segura ante snapshots JSON corruptos para no bloquear el arranque.
      await clearGame();
      return null;
    }
  }

  @override
  Future<void> saveGame(ActiveGameState state) async {
    try {
      final entity = ActiveGameMapper.toEntity(state);

      await _isar.writeTxn(() async {
        await _isar.activeGameEntitys.put(entity);
      });
    } catch (e, st) {
      debugPrint('[IsarActiveGameRepository.saveGame] $e\n$st');
      throw StorageException(
        operation: 'saveActiveGame',
        message: 'No se pudo guardar la partida activa.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clearGame() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.activeGameEntitys.delete(0);
      });
    } catch (e, st) {
      debugPrint('[IsarActiveGameRepository.clearGame] $e\n$st');
      throw StorageException(
        operation: 'clearActiveGame',
        message: 'No se pudo limpiar la partida activa.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
