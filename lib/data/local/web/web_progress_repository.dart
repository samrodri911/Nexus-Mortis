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
    final map = await _db.readMap(
      WebStorageDatabase.progressStore,
      _recordKey,
      operation: 'loadProgress',
      errorMessage: 'No se pudo cargar el progreso guardado en el navegador.',
    );
    if (map == null) return PlayerProgress.empty();
    return PlayerProgress.fromJson(map);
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
