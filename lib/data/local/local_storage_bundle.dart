import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';

/// Agrupa las implementaciones concretas de todos los repositorios locales
/// junto con el cierre ordenado de la base de datos subyacente (Isar o IndexedDB).
class LocalStorageBundle {
  const LocalStorageBundle({
    required this.progressRepository,
    required this.activeGameRepository,
    required this.statisticsRepository,
    required this.achievementRepository,
    required this.campaignCaseRepository,
    required this.onClose,
  });

  final ProgressRepository progressRepository;
  final ActiveGameRepository activeGameRepository;
  final StatisticsRepository statisticsRepository;
  final AchievementRepository achievementRepository;
  final CampaignCaseRepository campaignCaseRepository;
  final Future<void> Function() onClose;

  Future<void> close() => onClose();
}
