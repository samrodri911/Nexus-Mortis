import 'package:nexus_mortis/data/local/isar_achievement_repository.dart';
import 'package:nexus_mortis/data/local/isar_active_game_repository.dart';
import 'package:nexus_mortis/data/local/isar_campaign_case_repository.dart';
import 'package:nexus_mortis/data/local/isar_database.dart';
import 'package:nexus_mortis/data/local/isar_progress_repository.dart';
import 'package:nexus_mortis/data/local/isar_statistics_repository.dart';
import 'package:nexus_mortis/data/local/local_storage_bundle.dart';

/// Abre la base de datos local nativa (Isar) y entrega los repositorios acoplados a ella.
Future<LocalStorageBundle> openLocalStorage() async {
  final isar = await IsarDatabase.open();
  return LocalStorageBundle(
    progressRepository: IsarProgressRepository(isar),
    activeGameRepository: IsarActiveGameRepository(isar),
    statisticsRepository: IsarStatisticsRepository(isar),
    achievementRepository: IsarAchievementRepository(isar),
    campaignCaseRepository: IsarCampaignCaseRepository(isar),
    onClose: () => IsarDatabase.close(isar),
  );
}
