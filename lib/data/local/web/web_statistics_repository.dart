import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/local/web/web_storage_database.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

/// Implementación IndexedDB de [StatisticsRepository] para Flutter Web.
class WebStatisticsRepository implements StatisticsRepository {
  WebStatisticsRepository(this._db);

  static const String _recordKey = 'default';
  final WebStorageDatabase _db;

  @override
  Future<PlayerStatistics> loadStatistics() async {
    final Map<String, dynamic>? map;
    try {
      map = await _db.readMap(
        WebStorageDatabase.statisticsStore,
        _recordKey,
        operation: 'loadStatistics',
        errorMessage: 'No se pudieron cargar las estadísticas en el navegador.',
      );
    } on StorageCorruptDataException catch (e, st) {
      debugPrint(
        '[WebStatisticsRepository.loadStatistics] Raíz corrupta eliminada: $e\n$st',
      );
      try {
        await clearStatistics();
      } catch (clearErr, clearSt) {
        debugPrint(
          '[WebStatisticsRepository.loadStatistics] No se pudo limpiar registro corrupto: $clearErr\n$clearSt',
        );
      }
      return PlayerStatistics.empty();
    }

    if (map == null) return PlayerStatistics.empty();

    var hadCorruption = false;

    int readNonNegInt(String key) {
      final raw = map![key];
      if (raw is num && raw.isFinite && raw.toInt() >= 0) {
        return raw.toInt();
      }
      hadCorruption = true;
      return 0;
    }

    final rawBestStars = map['bestStarsPerCase'];
    final bestStars = <String, int>{};
    if (rawBestStars == null) {
      if (!map.containsKey('bestStarsPerCase')) {
        hadCorruption = true;
      }
    } else if (rawBestStars is Map) {
      for (final entry in rawBestStars.entries) {
        final k = entry.key;
        final v = entry.value;
        if (k is String &&
            k.trim().isNotEmpty &&
            v is num &&
            v.isFinite &&
            v.toInt() >= 0 &&
            v.toInt() <= 3) {
          bestStars[k] = v.toInt();
        } else {
          hadCorruption = true;
        }
      }
    } else {
      hadCorruption = true;
    }

    final sanitized = PlayerStatistics(
      puzzlesSolved: readNonNegInt('puzzlesSolved'),
      totalPlayTime: Duration(seconds: readNonNegInt('totalPlayTimeSeconds')),
      totalHintsUsed: readNonNegInt('totalHintsUsed'),
      totalCoinsEarned: readNonNegInt('totalCoinsEarned'),
      totalStarsEarned: readNonNegInt('totalStarsEarned'),
      campaignCasesSolved: readNonNegInt('campaignCasesSolved'),
      proceduralCasesSolved: readNonNegInt('proceduralCasesSolved'),
      bestStarsPerCase: bestStars,
    );

    if (hadCorruption) {
      debugPrint(
        '[WebStatisticsRepository.loadStatistics] Campos o entradas corruptas saneadas conservando datos válidos.',
      );
      try {
        await saveStatistics(sanitized);
      } catch (rewriteErr, rewriteSt) {
        debugPrint(
          '[WebStatisticsRepository.loadStatistics] No se pudo persistir el saneamiento: $rewriteErr\n$rewriteSt',
        );
      }
    }
    return sanitized;
  }

  @override
  Future<void> saveStatistics(PlayerStatistics statistics) {
    final payload = <String, dynamic>{
      'puzzlesSolved': statistics.puzzlesSolved,
      'totalPlayTimeSeconds': statistics.totalPlayTime.inSeconds,
      'totalHintsUsed': statistics.totalHintsUsed,
      'totalCoinsEarned': statistics.totalCoinsEarned,
      'totalStarsEarned': statistics.totalStarsEarned,
      'campaignCasesSolved': statistics.campaignCasesSolved,
      'proceduralCasesSolved': statistics.proceduralCasesSolved,
      'bestStarsPerCase': statistics.bestStarsPerCase,
    };

    return _db.putMap(
      WebStorageDatabase.statisticsStore,
      _recordKey,
      payload,
      operation: 'saveStatistics',
      errorMessage: 'No se pudieron guardar las estadísticas en el navegador.',
    );
  }

  @override
  Future<void> clearStatistics() {
    return _db.deleteKey(
      WebStorageDatabase.statisticsStore,
      _recordKey,
      operation: 'clearStatistics',
      errorMessage: 'No se pudieron limpiar las estadísticas en el navegador.',
    );
  }
}
