import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/local/storage_exception.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/features/case_selection/resume_game_page.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/generated_case_metadata.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

class _TrackingActiveGameRepo implements ActiveGameRepository {
  ActiveGameState? saved = ActiveGameState(
    caseId: demoCase001.id,
    cells: const [],
    savedAt: DateTime(2026, 6, 1),
  );
  int clearCalls = 0;

  @override
  Future<void> clearGame() async {
    clearCalls++;
    saved = null;
  }

  @override
  Future<ActiveGameState?> loadGame() async => saved;

  @override
  Future<void> saveGame(ActiveGameState state) async => saved = state;
}

class _FakeProgressRepo implements ProgressRepository {
  @override
  Future<void> clearProgress() async {}
  @override
  Future<PlayerProgress> loadProgress() async => PlayerProgress.empty();
  @override
  Future<void> saveProgress(PlayerProgress progress) async {}
}

class _FakeStatsRepo implements StatisticsRepository {
  @override
  Future<void> clearStatistics() async {}
  @override
  Future<PlayerStatistics> loadStatistics() async => PlayerStatistics.empty();
  @override
  Future<void> saveStatistics(PlayerStatistics statistics) async {}
}

class _FakeAchRepo implements AchievementRepository {
  @override
  Future<void> clearAchievements() async {}
  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async => {};
  @override
  Future<void> saveAchievement(AchievementProgress progress) async {}
  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {}
}

class _FlakyProceduralCaseService extends ProceduralCaseService {
  _FlakyProceduralCaseService({
    required super.progressionService,
    required super.caseCampaignService,
    required this.failCount,
    this.returnNull = false,
  });

  int failCount;
  final bool returnNull;

  @override
  Future<CaseData?> getCaseById(
    String id, {
    GeneratedCaseMetadata? metadata,
  }) async {
    if (failCount > 0) {
      failCount--;
      throw const StorageException(
        operation: 'getCaseById',
        message: 'Fallo temporal simulado',
      );
    }
    if (returnNull) return null;
    return demoCase001;
  }
}

void main() {
  testWidgets(
    'ResumeGamePage ante error temporal NO borra la partida guardada y permite Reintentar',
    (tester) async {
      final progressService = ProgressionService(_FakeProgressRepo());
      final activeRepo = _TrackingActiveGameRepo();
      final saveService = SaveGameService(activeRepo);
      final sessionService = GameSessionService(
        progressionService: progressService,
        saveGameService: saveService,
        statisticsService: StatisticsService(_FakeStatsRepo()),
        achievementService: AchievementService(_FakeAchRepo()),
      );
      final campaignService = CaseCampaignService(
        campaignCaseRepository: InMemoryCampaignCaseRepository(),
      );
      final proceduralService = _FlakyProceduralCaseService(
        progressionService: progressService,
        caseCampaignService: campaignService,
        failCount: 1,
      );
      final economyService = HintEconomyService(
        progressionService: progressService,
        hintService: HintService(
          clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResumeGamePage(
            saveState: activeRepo.saved!,
            progressionService: progressService,
            saveGameService: saveService,
            economyService: economyService,
            proceduralCaseService: proceduralService,
            sessionService: sessionService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Precaución crítica: muestra error recuperable y NO borra la partida
      expect(find.text('No se pudo abrir el expediente'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(activeRepo.clearCalls, equals(0));
      expect(activeRepo.saved, isNotNull);

      // Reintentar con éxito restaura el diálogo de reanudación
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Continuar Investigación'), findsOneWidget);
      expect(find.text(demoCase001.title), findsOneWidget);
      expect(activeRepo.clearCalls, equals(0));
    },
  );

  testWidgets(
    'ResumeGamePage limpia solo cuando el caso realmente no existe (null sin error)',
    (tester) async {
      final progressService = ProgressionService(_FakeProgressRepo());
      final activeRepo = _TrackingActiveGameRepo();
      final saveService = SaveGameService(activeRepo);
      final sessionService = GameSessionService(
        progressionService: progressService,
        saveGameService: saveService,
        statisticsService: StatisticsService(_FakeStatsRepo()),
        achievementService: AchievementService(_FakeAchRepo()),
      );
      final campaignService = CaseCampaignService(
        campaignCaseRepository: InMemoryCampaignCaseRepository(),
      );
      await campaignService.ensureBatchAvailable(PlayerProgress.empty());
      final proceduralService = _FlakyProceduralCaseService(
        progressionService: progressService,
        caseCampaignService: campaignService,
        failCount: 0,
        returnNull: true,
      );
      final economyService = HintEconomyService(
        progressionService: progressService,
        hintService: HintService(
          clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResumeGamePage(
            saveState: activeRepo.saved!,
            progressionService: progressService,
            saveGameService: saveService,
            economyService: economyService,
            proceduralCaseService: proceduralService,
            sessionService: sessionService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(activeRepo.clearCalls, equals(1));
      expect(find.text('EXPEDIENTES DE INVESTIGACIÓN'), findsOneWidget);
    },
  );
}
