import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nexus_mortis/data/local/models/statistics_entity.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

/// Mapeador entre [PlayerStatistics] del dominio y [StatisticsEntity] de Isar.
class StatisticsMapper {
  StatisticsMapper._();

  static PlayerStatistics toDomain(StatisticsEntity entity) {
    return toDomainSanitized(entity).statistics;
  }

  /// Convierte [StatisticsEntity] preservando contadores y entradas válidas de
  /// [bestStarsJson], e indicando si se detectó corrupción recuperable.
  static ({PlayerStatistics statistics, bool hadCorruption}) toDomainSanitized(
    StatisticsEntity entity,
  ) {
    var hadCorruption = false;
    final bestStars = <String, int>{};

    if (entity.bestStarsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(entity.bestStarsJson);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (key is String &&
                key.trim().isNotEmpty &&
                value is num &&
                value.isFinite &&
                value.toInt() >= 0 &&
                value.toInt() <= 3) {
              bestStars[key] = value.toInt();
            } else {
              hadCorruption = true;
            }
          });
        } else {
          hadCorruption = true;
          debugPrint(
            '[StatisticsMapper] bestStarsJson raíz inválida (${decoded.runtimeType}).',
          );
        }
      } catch (e) {
        hadCorruption = true;
        debugPrint('[StatisticsMapper] bestStarsJson malformado: $e');
      }
    }

    int sanitizeNonNeg(int value) {
      if (value < 0) {
        hadCorruption = true;
        return 0;
      }
      return value;
    }

    return (
      statistics: PlayerStatistics(
        puzzlesSolved: sanitizeNonNeg(entity.puzzlesSolved),
        totalPlayTime: Duration(seconds: sanitizeNonNeg(entity.totalPlayTimeSeconds)),
        totalHintsUsed: sanitizeNonNeg(entity.totalHintsUsed),
        totalCoinsEarned: sanitizeNonNeg(entity.totalCoinsEarned),
        totalStarsEarned: sanitizeNonNeg(entity.totalStarsEarned),
        campaignCasesSolved: sanitizeNonNeg(entity.campaignCasesSolved),
        proceduralCasesSolved: sanitizeNonNeg(entity.proceduralCasesSolved),
        bestStarsPerCase: bestStars,
      ),
      hadCorruption: hadCorruption,
    );
  }

  static StatisticsEntity toEntity(PlayerStatistics domain) {
    final entity = StatisticsEntity()
      ..id = 0
      ..puzzlesSolved = domain.puzzlesSolved
      ..totalPlayTimeSeconds = domain.totalPlayTime.inSeconds
      ..totalHintsUsed = domain.totalHintsUsed
      ..totalCoinsEarned = domain.totalCoinsEarned
      ..totalStarsEarned = domain.totalStarsEarned
      ..campaignCasesSolved = domain.campaignCasesSolved
      ..proceduralCasesSolved = domain.proceduralCasesSolved
      ..bestStarsJson = jsonEncode(domain.bestStarsPerCase);

    return entity;
  }
}
