import 'package:nexus_mortis/data/local/models/case_progress_embedded.dart';
import 'package:nexus_mortis/data/local/models/player_progress_entity.dart';
import 'package:nexus_mortis/game/progression/models/case_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';

/// Convierte datos entre la capa de Dominio (PlayerProgress) y la capa Local/Isar (PlayerProgressEntity).
class PlayerProgressMapper {
  PlayerProgressMapper._();

  /// Convierte Entity (Isar) a Dominio.
  static PlayerProgress toDomain(PlayerProgressEntity entity) {
    return toDomainSanitized(entity).progress;
  }

  /// Convierte Entity (Isar) a Dominio preservando entradas válidas y reportando
  /// si fue necesario descartar campos/entradas corruptas.
  static ({PlayerProgress progress, bool hadCorruption}) toDomainSanitized(
    PlayerProgressEntity entity,
  ) {
    var hadCorruption = false;

    final coins = entity.coins >= 0 ? entity.coins : 0;
    if (entity.coins < 0) hadCorruption = true;

    final totalStars = entity.totalStars >= 0 ? entity.totalStars : 0;
    if (entity.totalStars < 0) hadCorruption = true;

    final Map<String, CaseProgress> casesMap = {};
    for (final c in entity.completedCases) {
      if (c.caseId.trim().isEmpty || c.starsEarned < 0 || c.starsEarned > 3) {
        hadCorruption = true;
        continue;
      }
      casesMap[c.caseId] = CaseProgress(
        caseId: c.caseId,
        completed: c.completed,
        starsEarned: c.starsEarned,
      );
    }

    return (
      progress: PlayerProgress(
        coins: coins,
        totalStars: totalStars,
        completedCases: casesMap,
      ),
      hadCorruption: hadCorruption,
    );
  }

  /// Convierte Dominio a Entity (Isar).
  static PlayerProgressEntity toEntity(PlayerProgress domain) {
    final entity = PlayerProgressEntity()
      ..id = 0
      ..coins = domain.coins
      ..totalStars = domain.totalStars;

    final List<CaseProgressEmbedded> embeddedList = [];
    domain.completedCases.forEach((key, value) {
      final embedded = CaseProgressEmbedded()
        ..caseId = value.caseId
        ..completed = value.completed
        ..starsEarned = value.starsEarned;
      embeddedList.add(embedded);
    });

    entity.completedCases = embeddedList;
    return entity;
  }
}
