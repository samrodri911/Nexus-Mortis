import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/mappers/player_progress_mapper.dart';
import 'package:nexus_mortis/data/local/models/player_progress_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';

/// Implementación de [ProgressRepository] que utiliza Isar para persistencia.
class IsarProgressRepository implements ProgressRepository {
  IsarProgressRepository(this._isar);

  final Isar _isar;

  @override
  Future<PlayerProgress> loadProgress() async {
    final PlayerProgressEntity? entity;
    try {
      entity = await _isar.playerProgressEntitys.get(0);
    } catch (e, st) {
      debugPrint('[IsarProgressRepository.loadProgress] $e\n$st');
      throw StorageException(
        operation: 'loadProgress',
        message: 'No se pudo cargar el progreso del jugador.',
        cause: e,
        stackTrace: st,
      );
    }

    if (entity == null) {
      return PlayerProgress.empty();
    }

    final sanitized = PlayerProgressMapper.toDomainSanitized(entity);
    if (sanitized.hadCorruption) {
      debugPrint(
        '[IsarProgressRepository.loadProgress] Entradas inválidas saneadas conservando datos recuperables.',
      );
      try {
        await saveProgress(sanitized.progress);
      } catch (rewriteErr, rewriteSt) {
        debugPrint(
          '[IsarProgressRepository.loadProgress] No se pudo persistir el saneamiento: $rewriteErr\n$rewriteSt',
        );
      }
    }
    return sanitized.progress;
  }

  @override
  Future<void> saveProgress(PlayerProgress progress) async {
    try {
      final entity = PlayerProgressMapper.toEntity(progress);

      await _isar.writeTxn(() async {
        await _isar.playerProgressEntitys.put(entity);
      });
    } catch (e, st) {
      debugPrint('[IsarProgressRepository.saveProgress] $e\n$st');
      throw StorageException(
        operation: 'saveProgress',
        message: 'No se pudo guardar el progreso del jugador.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clearProgress() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.playerProgressEntitys.delete(0);
      });
    } catch (e, st) {
      debugPrint('[IsarProgressRepository.clearProgress] $e\n$st');
      throw StorageException(
        operation: 'clearProgress',
        message: 'No se pudo limpiar el progreso del jugador.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
