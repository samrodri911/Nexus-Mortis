import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/game/achievements/definitions/default_achievements.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/progression/models/case_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_origin.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';

class MockAchievementRepository extends Mock implements AchievementRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(<AchievementProgress>[]);
  });

  late MockAchievementRepository mockRepo;
  late AchievementService service;

  final dummyCampaignCases = [
    CaseData(
      id: 'demo_001',
      title: 'Caso 1',
      description: '',
      difficulty: PuzzleDifficulty.easy,
      boardRows: 3,
      boardColumns: 3,
      suspects: const [],
      victimId: 'dummy1', killerId: 'dummy2', zones: const [], placedObjects: const [],
      clues: const [],
      solution: const SolutionData(suspectPositions: {}),
      origin: CaseOrigin.campaign,
    ),
    CaseData(
      id: 'demo_002',
      title: 'Caso 2',
      description: '',
      difficulty: PuzzleDifficulty.medium,
      boardRows: 3,
      boardColumns: 3,
      suspects: const [],
      victimId: 'dummy1', killerId: 'dummy2', zones: const [], placedObjects: const [],
      clues: const [],
      solution: const SolutionData(suspectPositions: {}),
      origin: CaseOrigin.campaign,
    ),
  ];

  setUp(() {
    mockRepo = MockAchievementRepository();
    when(() => mockRepo.saveAll(any())).thenAnswer((_) async {});
    service = AchievementService(mockRepo);
  });

  group('AchievementService', () {
    test('Desbloquea primer caso y caso sin pistas al resolver impecable', () async {
      const result = GameResult(
        caseId: 'demo_001',
        caseOrigin: CaseOrigin.campaign,
        solved: true,
        stars: 3,
        coinsEarned: 100,
        hintsUsed: 0,
        mistakes: 0,
        duration: Duration(minutes: 1),
        difficulty: PuzzleDifficulty.easy,
      );

      final stats = PlayerStatistics.empty().copyWithResult(result);
      final progress = PlayerProgress(
        coins: 100,
        totalStars: 3,
        completedCases: {
          'demo_001': const CaseProgress(caseId: 'demo_001', completed: true, starsEarned: 3),
        },
      );

      final unlocked = await service.processResult(
        result: result,
        statistics: stats,
        playerProgress: progress,
        campaignCases: dummyCampaignCases,
      );

      final unlockedIds = unlocked.map((a) => a.id).toSet();
      expect(unlockedIds.contains('first_case'), isTrue);
      expect(unlockedIds.contains('first_3_stars'), isTrue);
      expect(unlockedIds.contains('no_hints'), isTrue);
      expect(service.isUnlocked('first_case'), isTrue);
      expect(service.isUnlocked('first_3_stars'), isTrue);
      expect(service.isUnlocked('no_hints'), isTrue);
      expect(service.isUnlocked('campaign_complete'), isFalse);
    });

    test('Desbloquea campaign_complete dinámicamente cuando todos los casos de campaña están completos', () async {
      const result = GameResult(
        caseId: 'demo_002',
        caseOrigin: CaseOrigin.campaign,
        solved: true,
        stars: 3,
        coinsEarned: 100,
        hintsUsed: 0,
        mistakes: 0,
        duration: Duration(minutes: 1),
        difficulty: PuzzleDifficulty.medium,
      );

      final stats = PlayerStatistics.empty()
          .copyWith(puzzlesSolved: 2, campaignCasesSolved: 2, totalStarsEarned: 6);
      final progress = PlayerProgress(
        coins: 200,
        totalStars: 6,
        completedCases: {
          'demo_001': const CaseProgress(caseId: 'demo_001', completed: true, starsEarned: 3),
          'demo_002': const CaseProgress(caseId: 'demo_002', completed: true, starsEarned: 3),
        },
      );

      final unlocked = await service.processResult(
        result: result,
        statistics: stats,
        playerProgress: progress,
        campaignCases: dummyCampaignCases,
      );

      final unlockedIds = unlocked.map((a) => a.id).toSet();
      expect(unlockedIds.contains('campaign_complete'), isTrue);
      expect(service.isUnlocked('campaign_complete'), isTrue);
    });

    test('Logros ya desbloqueados no se vuelven a desbloquear ni notificar', () async {
      const result = GameResult(
        caseId: 'demo_001',
        caseOrigin: CaseOrigin.campaign,
        solved: true,
        stars: 3,
        coinsEarned: 100,
        hintsUsed: 0,
        mistakes: 0,
        duration: Duration(minutes: 1),
        difficulty: PuzzleDifficulty.easy,
      );

      final stats = PlayerStatistics.empty().copyWithResult(result);
      final progress = PlayerProgress(
        coins: 100,
        totalStars: 3,
        completedCases: {
          'demo_001': const CaseProgress(caseId: 'demo_001', completed: true, starsEarned: 3),
        },
      );

      // Primer proceso
      await service.processResult(
        result: result,
        statistics: stats,
        playerProgress: progress,
        campaignCases: dummyCampaignCases,
      );

      // Segundo proceso
      final unlockedSecondTime = await service.processResult(
        result: result,
        statistics: stats,
        playerProgress: progress,
        campaignCases: dummyCampaignCases,
      );

      expect(unlockedSecondTime, isEmpty);
      // Sin cambios en logros pendientes => no debe volver a persistir saveAll
      verify(() => mockRepo.saveAll(any())).called(1);
    });

    test('campaign_complete requiere 10 casos en campaña continua y solve_10_cases ("Sin un rasguño") respeta progreso histórico', () async {
      final campaignDef = DefaultAchievements.all
          .firstWhere((d) => d.id == 'campaign_complete');
      expect(campaignDef.targetValue, 10);
      expect(campaignDef.rewardCoins, 50);

      final scratchDef =
          DefaultAchievements.all.firstWhere((d) => d.id == 'solve_10_cases');
      expect(scratchDef.title, 'Sin un rasguño');
      expect(scratchDef.targetValue, 1);
      expect(scratchDef.rewardCoins, 25);

      // Perfil histórico previo: solve_10_cases tenía currentValue: 4 pero isUnlocked: false
      final seededService = AchievementService(
        mockRepo,
        initialProgress: const {
          'solve_10_cases': AchievementProgress(
            achievementId: 'solve_10_cases',
            currentValue: 4,
            isUnlocked: false,
          ),
        },
      );

      // Si resuelve CON errores, solve_10_cases normaliza currentValue a 0 y no desbloquea
      const imperfectResult = GameResult(
        caseId: 'case_001',
        caseOrigin: CaseOrigin.campaign,
        solved: true,
        stars: 2,
        coinsEarned: 75,
        hintsUsed: 0,
        mistakes: 1,
        duration: Duration(minutes: 1),
        difficulty: PuzzleDifficulty.easy,
      );
      await seededService.processResult(
        result: imperfectResult,
        statistics: PlayerStatistics.empty().copyWithResult(imperfectResult),
        playerProgress: PlayerProgress.empty().copyWithCompletion(
          caseId: 'case_001',
          earnedCoins: 75,
          earnedStars: 2,
        ),
      );
      expect(seededService.isUnlocked('solve_10_cases'), isFalse);
      expect(seededService.progressMap['solve_10_cases']?.currentValue, 0);
      expect(seededService.isUnlocked('campaign_complete'), isFalse);
      expect(seededService.progressMap['campaign_complete']?.currentValue, 1);

      // Al resolver sin errores (mistakes == 0), desbloquea Sin un rasguño
      const cleanResult = GameResult(
        caseId: 'case_002',
        caseOrigin: CaseOrigin.campaign,
        solved: true,
        stars: 3,
        coinsEarned: 100,
        hintsUsed: 0,
        mistakes: 0,
        duration: Duration(minutes: 1),
        difficulty: PuzzleDifficulty.easy,
      );
      final unlocked = await seededService.processResult(
        result: cleanResult,
        statistics: PlayerStatistics.empty().copyWith(puzzlesSolved: 2, totalStarsEarned: 5),
        playerProgress: PlayerProgress(
          coins: 375,
          totalStars: 5,
          completedCases: {
            'case_001': const CaseProgress(caseId: 'case_001', completed: true, starsEarned: 2),
            'case_002': const CaseProgress(caseId: 'case_002', completed: true, starsEarned: 3),
          },
        ),
      );
      expect(unlocked.any((a) => a.id == 'solve_10_cases'), isTrue);
      expect(seededService.isUnlocked('solve_10_cases'), isTrue);
    });
  });
}
