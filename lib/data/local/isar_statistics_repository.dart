import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/mappers/statistics_mapper.dart';
import 'package:nexus_mortis/data/local/models/statistics_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

/// Implementación Isar de [StatisticsRepository].
class IsarStatisticsRepository implements StatisticsRepository {
  IsarStatisticsRepository(this._isar);

  final Isar _isar;

  @override
  Future<PlayerStatistics> loadStatistics() async {
    final StatisticsEntity? entity;
    try {
      entity = await _isar.statisticsEntitys.get(0);
    } catch (e, st) {
      debugPrint('[IsarStatisticsRepository.loadStatistics] $e\n$st');
      throw StorageException(
        operation: 'loadStatistics',
        message: 'No se pudieron cargar las estadísticas.',
        cause: e,
        stackTrace: st,
      );
    }

    if (entity == null) {
      return PlayerStatistics.empty();
    }

    final sanitized = StatisticsMapper.toDomainSanitized(entity);
    if (sanitized.hadCorruption) {
      debugPrint(
        '[IsarStatisticsRepository.loadStatistics] Datos corruptos saneados conservando estadísticas válidas.',
      );
      try {
        await saveStatistics(sanitized.statistics);
      } catch (rewriteErr, rewriteSt) {
        debugPrint(
          '[IsarStatisticsRepository.loadStatistics] No se pudo persistir el saneamiento: $rewriteErr\n$rewriteSt',
        );
      }
    }
    return sanitized.statistics;
  }

  @override
  Future<void> saveStatistics(PlayerStatistics statistics) async {
    try {
      final entity = StatisticsMapper.toEntity(statistics);
      await _isar.writeTxn(() async {
        await _isar.statisticsEntitys.put(entity);
      });
    } catch (e, st) {
      debugPrint('[IsarStatisticsRepository.saveStatistics] $e\n$st');
      throw StorageException(
        operation: 'saveStatistics',
        message: 'No se pudieron guardar las estadísticas.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clearStatistics() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.statisticsEntitys.delete(0);
      });
    } catch (e, st) {
      debugPrint('[IsarStatisticsRepository.clearStatistics] $e\n$st');
      throw StorageException(
        operation: 'clearStatistics',
        message: 'No se pudieron limpiar las estadísticas.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
