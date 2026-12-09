import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/data/repositories/campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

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
    this.isEphemeral = false,
  });

  /// Crea una sesión temporal en memoria cuando el almacenamiento persistente no
  /// está disponible (por ejemplo, IndexedDB bloqueado en navegación privada).
  factory LocalStorageBundle.inMemory() {
    return LocalStorageBundle(
      progressRepository: _InMemoryProgressRepository(),
      activeGameRepository: _InMemoryActiveGameRepository(),
      statisticsRepository: _InMemoryStatisticsRepository(),
      achievementRepository: _InMemoryAchievementRepository(),
      campaignCaseRepository: InMemoryCampaignCaseRepository(),
      onClose: () async {},
      isEphemeral: true,
    );
  }

  final ProgressRepository progressRepository;
  final ActiveGameRepository activeGameRepository;
  final StatisticsRepository statisticsRepository;
  final AchievementRepository achievementRepository;
  final CampaignCaseRepository campaignCaseRepository;
  final Future<void> Function() onClose;
  final bool isEphemeral;

  Future<void> close() => onClose();
}

class _InMemoryProgressRepository implements ProgressRepository {
  PlayerProgress _progress = PlayerProgress.empty();

  @override
  Future<PlayerProgress> loadProgress() async => _progress;

  @override
  Future<void> saveProgress(PlayerProgress progress) async {
    _progress = progress;
  }

  @override
  Future<void> clearProgress() async {
    _progress = PlayerProgress.empty();
  }
}

class _InMemoryActiveGameRepository implements ActiveGameRepository {
  ActiveGameState? _state;

  @override
  Future<ActiveGameState?> loadGame() async => _state;

  @override
  Future<void> saveGame(ActiveGameState state) async {
    _state = state;
  }

  @override
  Future<void> clearGame() async {
    _state = null;
  }
}

class _InMemoryStatisticsRepository implements StatisticsRepository {
  PlayerStatistics _stats = PlayerStatistics.empty();

  @override
  Future<PlayerStatistics> loadStatistics() async => _stats;

  @override
  Future<void> saveStatistics(PlayerStatistics statistics) async {
    _stats = statistics;
  }

  @override
  Future<void> clearStatistics() async {
    _stats = PlayerStatistics.empty();
  }
}

class _InMemoryAchievementRepository implements AchievementRepository {
  final Map<String, AchievementProgress> _items = {};

  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async =>
      Map<String, AchievementProgress>.unmodifiable(_items);

  @override
  Future<void> saveAchievement(AchievementProgress progress) async {
    _items[progress.achievementId] = progress;
  }

  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {
    for (final p in progresses) {
      _items[p.achievementId] = p;
    }
  }

  @override
  Future<void> clearAchievements() async {
    _items.clear();
  }
}
