import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_theme.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/features/home/home_page.dart';
import 'package:nexus_mortis/features/tutorial/onboarding_guide_banner.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/progression/models/case_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/models/cell_snapshot.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

class _MemProgressRepo implements ProgressRepository {
  _MemProgressRepo([PlayerProgress? initial])
      : _current = initial ?? PlayerProgress.empty();
  PlayerProgress _current;
  @override
  Future<PlayerProgress> loadProgress() async => _current;
  @override
  Future<void> saveProgress(PlayerProgress progress) async =>
      _current = progress;
  @override
  Future<void> clearProgress() async => _current = PlayerProgress.empty();
}

class _MemActiveGameRepo implements ActiveGameRepository {
  ActiveGameState? _saved;
  @override
  Future<void> saveGame(ActiveGameState state) async => _saved = state;
  @override
  Future<ActiveGameState?> loadGame() async => _saved;
  @override
  Future<void> clearGame() async => _saved = null;
}

class _MemStatsRepo implements StatisticsRepository {
  @override
  Future<PlayerStatistics> loadStatistics() async => PlayerStatistics.empty();
  @override
  Future<void> saveStatistics(PlayerStatistics statistics) async {}
  @override
  Future<void> clearStatistics() async {}
}

class _MemAchRepo implements AchievementRepository {
  @override
  Future<Map<String, AchievementProgress>> loadAchievements() async => {};
  @override
  Future<void> saveAchievement(AchievementProgress progress) async {}
  @override
  Future<void> saveAll(List<AchievementProgress> progresses) async {}
  @override
  Future<void> clearAchievements() async {}
}

Future<
    ({
      ProgressionService progressionService,
      HintEconomyService economyService,
      ProceduralCaseService proceduralCaseService,
      GameSessionService sessionService,
      List<CaseData> batch,
    })> _buildSessionEnv({
  PlayerProgress? initialProgress,
}) async {
  final progressionService = ProgressionService(
    _MemProgressRepo(initialProgress),
    initialProgress: initialProgress ?? PlayerProgress.empty(),
  );
  final saveGameService = SaveGameService(_MemActiveGameRepo());
  final statisticsService = StatisticsService(_MemStatsRepo());
  final achievementService = AchievementService(_MemAchRepo());
  final economyService = HintEconomyService(
    progressionService: progressionService,
    hintService: HintService(
      clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
    ),
  );
  final campaignService = CaseCampaignService(
    campaignCaseRepository: InMemoryCampaignCaseRepository(),
  );
  final proceduralCaseService = ProceduralCaseService(
    progressionService: progressionService,
    caseCampaignService: campaignService,
  );
  final batch = await proceduralCaseService.getAvailableCases();
  final sessionService = GameSessionService(
    progressionService: progressionService,
    saveGameService: saveGameService,
    statisticsService: statisticsService,
    achievementService: achievementService,
  );
  return (
    progressionService: progressionService,
    economyService: economyService,
    proceduralCaseService: proceduralCaseService,
    sessionService: sessionService,
    batch: batch,
  );
}

void main() {
  group('Onboarding interactivo y reglas de activación', () {
    setUp(() async {
      await NexusSettingsService.instance.update(const NexusSettings());
    });

    testWidgets('se activa automáticamente en case_001 limpio para jugador nuevo y avanza con acciones o botón Siguiente', (tester) async {
      final env = await _buildSessionEnv();
      await env.sessionService.startNewGame(env.batch.first);

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: HomePage(
            sessionService: env.sessionService,
            economyService: env.economyService,
            proceduralCaseService: env.proceduralCaseService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(OnboardingGuideBanner), findsOneWidget);
      expect(find.text('GUÍA 1/7'), findsOneWidget);

      // Paso 1 -> Paso 2 mediante botón Comenzar
      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 2/7'), findsOneWidget);

      // Paso 2 -> Paso 3 automáticamente al abrir PISTAS
      await tester.tap(find.text('PISTAS'));
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 3/7'), findsOneWidget);

      // Paso 3 -> Paso 4 automáticamente al seleccionar un sospechoso
      await tester.tap(find.text(env.batch.first.suspects.first.name).first);
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 4/7'), findsOneWidget);

      // Botones alternativos permiten completar sin obligar acciones
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 5/7'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 6/7'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('GUÍA 7/7'), findsOneWidget);

      await tester.tap(find.text('Investigar libremente'));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingGuideBanner), findsNothing);
      expect(NexusSettingsService.instance.current.hasCompletedOnboarding, isTrue);
      // Nunca alteró marcas ni estadísticas ni casos completados
      expect(env.progressionService.progress.completedCases, isEmpty);
      expect(env.sessionService.hintsUsed, 0);
      expect(env.sessionService.mistakes, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('botón Omitir cierra la guía y persiste hasCompletedOnboarding sin alterar progreso', (tester) async {
      final env = await _buildSessionEnv();
      await env.sessionService.startNewGame(env.batch.first);

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: HomePage(
            sessionService: env.sessionService,
            economyService: env.economyService,
            proceduralCaseService: env.proceduralCaseService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(OnboardingGuideBanner), findsOneWidget);
      await tester.tap(find.text('Omitir'));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingGuideBanner), findsNothing);
      expect(NexusSettingsService.instance.current.hasCompletedOnboarding, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('NO se activa automáticamente al reanudar una investigación iniciada previamente ni si ya completó casos', (tester) async {
      // 1. Partida activa previa (saveState != null aunque case_001 esté en 0 casos completados)
      final env1 = await _buildSessionEnv();
      final c1 = env1.batch.first;
      final savedState = ActiveGameState(
        caseId: c1.id,
        cells: [
          for (int r = 0; r < c1.boardRows; r++)
            for (int col = 0; col < c1.boardColumns; col++)
              CellSnapshot(
                row: r,
                col: col,
                candidateIds: const [],
                confirmedSuspectId: null,
                eliminated: false,
                autoEliminationSources: const [],
              ),
        ],
        savedAt: DateTime.now(),
        elapsedSeconds: 45,
      );
      await env1.sessionService.resumeGame(savedState, c1);

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: HomePage(
            sessionService: env1.sessionService,
            economyService: env1.economyService,
            proceduralCaseService: env1.proceduralCaseService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(OnboardingGuideBanner), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      // 2. Jugador que ya completó al menos un caso (aunque hasCompletedOnboarding sea false)
      final env2 = await _buildSessionEnv(
        initialProgress: const PlayerProgress(
          coins: 500,
          totalStars: 3,
          completedCases: {
            'case_001': CaseProgress(
              caseId: 'case_001',
              completed: true,
              starsEarned: 3,
            ),
          },
        ),
      );
      await env2.sessionService.startNewGame(env2.batch[1]);

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: HomePage(
            sessionService: env2.sessionService,
            economyService: env2.economyService,
            proceduralCaseService: env2.proceduralCaseService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(OnboardingGuideBanner), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('activación manual (replayOnboardingRequested) funciona aunque el jugador ya haya completado casos y no borra progreso', (tester) async {
      await NexusSettingsService.instance.update(
        const NexusSettings(
          hasCompletedOnboarding: true,
          replayOnboardingRequested: true,
        ),
      );

      final env = await _buildSessionEnv(
        initialProgress: const PlayerProgress(
          coins: 650,
          totalStars: 6,
          completedCases: {
            'case_001': CaseProgress(
              caseId: 'case_001',
              completed: true,
              starsEarned: 3,
            ),
            'case_002': CaseProgress(
              caseId: 'case_002',
              completed: true,
              starsEarned: 3,
            ),
          },
        ),
      );
      await env.sessionService.startNewGame(env.batch[2]);

      await tester.pumpWidget(
        MaterialApp(
          theme: NexusTheme.build(),
          home: HomePage(
            sessionService: env.sessionService,
            economyService: env.economyService,
            proceduralCaseService: env.proceduralCaseService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(OnboardingGuideBanner), findsOneWidget);
      expect(find.text('GUÍA 1/7'), findsOneWidget);
      // Limpia el flag de solicitud manual al mostrarse, pero preserva progreso
      expect(
        NexusSettingsService.instance.current.replayOnboardingRequested,
        isFalse,
      );
      expect(env.progressionService.progress.completedCases.length, 2);
      expect(env.progressionService.progress.coins, 650);
      expect(env.progressionService.progress.totalStars, 6);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
