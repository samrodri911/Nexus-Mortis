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
    final map = await _db.readMap(
      WebStorageDatabase.statisticsStore,
      _recordKey,
      operation: 'loadStatistics',
      errorMessage: 'No se pudieron cargar las estadísticas en el navegador.',
    );
    if (map == null) return PlayerStatistics.empty();

    final rawBestStars = map['bestStarsPerCase'];
    final bestStars = <String, int>{};
    if (rawBestStars is Map) {
      for (final entry in rawBestStars.entries) {
        final v = entry.value;
        if (v is num) {
          bestStars[entry.key.toString()] = v.toInt();
        }
      }
    }

    return PlayerStatistics(
      puzzlesSolved: (map['puzzlesSolved'] as num?)?.toInt() ?? 0,
      totalPlayTime: Duration(
        seconds: (map['totalPlayTimeSeconds'] as num?)?.toInt() ?? 0,
      ),
      totalHintsUsed: (map['totalHintsUsed'] as num?)?.toInt() ?? 0,
      totalCoinsEarned: (map['totalCoinsEarned'] as num?)?.toInt() ?? 0,
      totalStarsEarned: (map['totalStarsEarned'] as num?)?.toInt() ?? 0,
      campaignCasesSolved: (map['campaignCasesSolved'] as num?)?.toInt() ?? 0,
      proceduralCasesSolved: (map['proceduralCasesSolved'] as num?)?.toInt() ?? 0,
      bestStarsPerCase: bestStars,
    );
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
