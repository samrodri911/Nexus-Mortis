import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';

/// Implementación IndexedDB de [ProgressRepository] para Flutter Web.
class WebProgressRepository implements ProgressRepository {
  WebProgressRepository(this._db);

  static const String _recordKey = 'default';
  final WebStorageDatabase _db;

  @override
  Future<PlayerProgress> loadProgress() async {
    final Map<String, dynamic>? map;
    try {
      map = await _db.readMap(
        WebStorageDatabase.progressStore,
        _recordKey,
        operation: 'loadProgress',
        errorMessage: 'No se pudo cargar el progreso guardado en el navegador.',
      );
    } on StorageCorruptDataException catch (e, st) {
      debugPrint(
        '[WebProgressRepository.loadProgress] Raíz corrupta eliminada: $e\n$st',
      );
      try {
        await clearProgress();
      } catch (clearErr, clearSt) {
        debugPrint(
          '[WebProgressRepository.loadProgress] No se pudo limpiar registro corrupto: $clearErr\n$clearSt',
        );
      }
      return PlayerProgress.empty();
    }

    if (map == null) return PlayerProgress.empty();

    final sanitized = PlayerProgress.fromJsonSanitized(map);
    if (sanitized.hadCorruption) {
      debugPrint(
        '[WebProgressRepository.loadProgress] Campos o casos corruptos saneados conservando datos válidos.',
      );
      try {
        await saveProgress(sanitized.progress);
      } catch (rewriteErr, rewriteSt) {
        debugPrint(
          '[WebProgressRepository.loadProgress] No se pudo persistir el saneamiento: $rewriteErr\n$rewriteSt',
        );
      }
    }
    return sanitized.progress;
  }

  @override
  Future<void> saveProgress(PlayerProgress progress) {
    return _db.putMap(
      WebStorageDatabase.progressStore,
      _recordKey,
      progress.toJson(),
      operation: 'saveProgress',
      errorMessage: 'No se pudo guardar tu progreso en el navegador.',
    );
  }

  @override
  Future<void> clearProgress() {
    return _db.deleteKey(
      WebStorageDatabase.progressStore,
      _recordKey,
      operation: 'clearProgress',
      errorMessage: 'No se pudo reiniciar el progreso en el navegador.',
    );
  }
}
