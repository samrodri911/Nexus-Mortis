import 'package:flutter/foundation.dart' show debugPrint;
import 'package:isar/isar.dart';
import 'package:nexus_mortis/data/local/mappers/achievement_mapper.dart';
import 'package:nexus_mortis/data/local/models/achievements_entity.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';

/// Implementación Isar de [AchievementRepository] usando un único registro (id = 0).
class IsarAchievementRepository implements AchievementRepository {
  IsarAchievementRepository(this._isar);

  final Isar _isar;

  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async {
    try {
      final entity = await _isar.achievementsEntitys.get(0);
      if (entity == null) {
        return {};
      }
      final map = <String, AchievementProgress>{};
      for (final item in entity.items) {
        map[item.achievementId] = AchievementMapper.toDomain(item);
      }
      return map;
    } catch (e, st) {
      debugPrint('[IsarAchievementRepository.loadAchievements] $e\n$st');
      throw StorageException(
        operation: 'loadAchievements',
        message: 'No se pudieron cargar los logros.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> saveAchievement(AchievementProgress progress) async {
    await saveAll([progress]);
  }

  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {
    if (progresses.isEmpty) return;

    try {
      await _isar.writeTxn(() async {
        final existingEntity = await _isar.achievementsEntitys.get(0);
        final current = <String, AchievementProgress>{};
        if (existingEntity != null) {
          for (final item in existingEntity.items) {
            final domain = AchievementMapper.toDomain(item);
            current[domain.achievementId] = domain;
          }
        }
        for (final p in progresses) {
          current[p.achievementId] = p;
        }

        final entity = AchievementsEntity()
          ..id = 0
          ..items = current.values.map(AchievementMapper.toEmbedded).toList();

        await _isar.achievementsEntitys.put(entity);
      });
    } catch (e, st) {
      debugPrint('[IsarAchievementRepository.saveAll] $e\n$st');
      throw StorageException(
        operation: 'saveAllAchievements',
        message: 'No se pudieron guardar los logros.',
        cause: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> clearAchievements() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.achievementsEntitys.delete(0);
      });
    } catch (e, st) {
      debugPrint('[IsarAchievementRepository.clearAchievements] $e\n$st');
      throw StorageException(
        operation: 'clearAchievements',
        message: 'No se pudieron limpiar los logros.',
        cause: e,
        stackTrace: st,
      );
    }
  }
}
