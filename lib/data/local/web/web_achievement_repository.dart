import 'package:flutter/foundation.dart' show debugPrint;
import 'package:idb_shim/idb.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';

/// Implementación IndexedDB de [AchievementRepository] para Flutter Web.
class WebAchievementRepository implements AchievementRepository {
  WebAchievementRepository(this._db);

  static const String _recordKey = 'default';
  final WebStorageDatabase _db;

  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async {
    final rawMap = await _db.readMap(
      WebStorageDatabase.achievementsStore,
      _recordKey,
      operation: 'loadAchievements',
      errorMessage: 'No se pudieron cargar los logros en el navegador.',
    );
    if (rawMap == null) return {};
    return _decodeMap(rawMap);
  }

  @override
  Future<void> saveAchievement(AchievementProgress progress) async {
    try {
      final db = _db.requireOpen('saveAchievement');
      final txn = db.transaction(WebStorageDatabase.achievementsStore, idbModeReadWrite);
      final store = txn.objectStore(WebStorageDatabase.achievementsStore);
      final raw = await store.getObject(_recordKey);
      final current = raw != null
          ? _decodeMap(WebStorageDatabase.normalizeMap(raw))
          : <String, AchievementProgress>{};
      current[progress.achievementId] = progress;
      await store.put(_encodeMap(current), _recordKey);
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebAchievementRepository.saveAchievement] $e\n$st');
      throw StorageException(
        operation: 'saveAchievement',
        message: 'No se pudo guardar el logro en el navegador.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> saveAll(List<AchievementProgress> progresses) {
    final map = <String, AchievementProgress>{
      for (final p in progresses) p.achievementId: p,
    };
    return _db.putMap(
      WebStorageDatabase.achievementsStore,
      _recordKey,
      _encodeMap(map),
      operation: 'saveAchievements',
      errorMessage: 'No se pudieron guardar los logros en el navegador.',
    );
  }

  @override
  Future<void> clearAchievements() {
    return _db.deleteKey(
      WebStorageDatabase.achievementsStore,
      _recordKey,
      operation: 'clearAchievements',
      errorMessage: 'No se pudieron limpiar los logros en el navegador.',
    );
  }

  static Map<String, AchievementProgress> _decodeMap(Map<String, dynamic> rawMap) {
    final result = <String, AchievementProgress>{};
    for (final entry in rawMap.entries) {
      final item = entry.value;
      if (item is Map) {
        final normalized = WebStorageDatabase.normalizeMap(item);
        final unlockedAtRaw = normalized['unlockedAt'] as String?;
        final progress = AchievementProgress(
          achievementId: normalized['achievementId'] as String? ?? entry.key,
          currentValue: (normalized['currentValue'] as num?)?.toInt() ?? 0,
          isUnlocked: normalized['isUnlocked'] as bool? ?? false,
          unlockedAt: unlockedAtRaw != null ? DateTime.tryParse(unlockedAtRaw) : null,
        );
        result[progress.achievementId] = progress;
      }
    }
    return result;
  }

  static Map<String, dynamic> _encodeMap(Map<String, AchievementProgress> map) {
    return {
      for (final entry in map.entries)
        entry.key: {
          'achievementId': entry.value.achievementId,
          'currentValue': entry.value.currentValue,
          'isUnlocked': entry.value.isUnlocked,
          if (entry.value.unlockedAt != null)
            'unlockedAt': entry.value.unlockedAt!.toIso8601String(),
        },
    };
  }
}
