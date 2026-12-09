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
    final Map<String, dynamic>? rawMap;
    try {
      rawMap = await _db.readMap(
        WebStorageDatabase.achievementsStore,
        _recordKey,
        operation: 'loadAchievements',
        errorMessage: 'No se pudieron cargar los logros en el navegador.',
      );
    } on StorageCorruptDataException catch (e, st) {
      debugPrint(
        '[WebAchievementRepository.loadAchievements] Raíz corrupta eliminada: $e\n$st',
      );
      try {
        await clearAchievements();
      } catch (clearErr, clearSt) {
        debugPrint(
          '[WebAchievementRepository.loadAchievements] No se pudo limpiar registro corrupto: $clearErr\n$clearSt',
        );
      }
      return {};
    }

    if (rawMap == null) return {};

    final decoded = _decodeMapSanitized(rawMap);
    if (decoded.hadCorruption) {
      debugPrint(
        '[WebAchievementRepository.loadAchievements] Logros inválidos descartados conservando entradas válidas.',
      );
      try {
        await _db.putMap(
          WebStorageDatabase.achievementsStore,
          _recordKey,
          _encodeMap(decoded.items),
          operation: 'sanitizeAchievements',
          errorMessage: 'No se pudieron sanear los logros en el navegador.',
        );
      } catch (rewriteErr, rewriteSt) {
        debugPrint(
          '[WebAchievementRepository.loadAchievements] No se pudo persistir el saneamiento: $rewriteErr\n$rewriteSt',
        );
      }
    }
    return decoded.items;
  }

  @override
  Future<void> saveAchievement(AchievementProgress progress) async {
    await saveAll([progress]);
  }

  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {
    if (progresses.isEmpty) return;

    try {
      final db = _db.requireOpen('saveAchievements');
      final txn = db.transaction(
        WebStorageDatabase.achievementsStore,
        idbModeReadWrite,
      );
      final store = txn.objectStore(WebStorageDatabase.achievementsStore);
      final raw = await store.getObject(_recordKey);
      final current = <String, AchievementProgress>{};
      if (raw is Map) {
        current.addAll(
          _decodeMapSanitized(WebStorageDatabase.normalizeMap(raw)).items,
        );
      }
      for (final p in progresses) {
        current[p.achievementId] = p;
      }
      await store.put(_encodeMap(current), _recordKey);
      await txn.completed;
    } on StorageException {
      rethrow;
    } catch (e, st) {
      debugPrint('[WebAchievementRepository.saveAll] $e\n$st');
      throw StorageException(
        operation: 'saveAchievements',
        message: 'No se pudieron guardar los logros en el navegador.',
        cause: e,
        stackTrace: st,
      );
    }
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

  static ({Map<String, AchievementProgress> items, bool hadCorruption})
      _decodeMapSanitized(Map<String, dynamic> rawMap) {
    final result = <String, AchievementProgress>{};
    var hadCorruption = false;

    for (final entry in rawMap.entries) {
      final item = entry.value;
      if (item is! Map) {
        hadCorruption = true;
        continue;
      }

      final normalized = WebStorageDatabase.normalizeMap(item);
      final rawId = normalized['achievementId'];
      final id = (rawId is String && rawId.trim().isNotEmpty)
          ? rawId
          : entry.key;
      if (id.trim().isEmpty) {
        hadCorruption = true;
        continue;
      }

      final rawVal = normalized['currentValue'];
      final int currentValue;
      if (rawVal == null) {
        currentValue = 0;
      } else if (rawVal is num && rawVal.isFinite && rawVal.toInt() >= 0) {
        currentValue = rawVal.toInt();
      } else {
        hadCorruption = true;
        continue;
      }

      final rawUnlocked = normalized['isUnlocked'];
      final bool isUnlocked;
      if (rawUnlocked == null) {
        isUnlocked = false;
      } else if (rawUnlocked is bool) {
        isUnlocked = rawUnlocked;
      } else {
        hadCorruption = true;
        continue;
      }

      final rawUnlockedAt = normalized['unlockedAt'];
      DateTime? unlockedAt;
      if (rawUnlockedAt is String) {
        unlockedAt = DateTime.tryParse(rawUnlockedAt);
        if (unlockedAt == null) hadCorruption = true;
      } else if (rawUnlockedAt != null) {
        hadCorruption = true;
      }

      result[id] = AchievementProgress(
        achievementId: id,
        currentValue: currentValue,
        isUnlocked: isUnlocked,
        unlockedAt: unlockedAt,
      );
    }
    return (items: result, hadCorruption: hadCorruption);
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
