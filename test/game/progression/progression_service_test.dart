import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/models/reward_data.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';

class _MockProgressRepo extends Mock implements ProgressRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(PlayerProgress.empty());
  });

  group('ProgressionService — Recompensas diferenciales al rejugar', () {
    late _MockProgressRepo repo;
    late ProgressionService service;

    setUp(() {
      repo = _MockProgressRepo();
      when(() => repo.saveProgress(any())).thenAnswer((_) async {});
      service = ProgressionService(repo);
    });

    test('primera resolución otorga recompensa completa', () async {
      final credited = await service.completeCase(
        'case_001',
        const RewardData(coins: 100, stars: 3),
      );

      expect(credited.coins, 100);
      expect(credited.stars, 3);
      expect(service.progress.coins, 300);
      expect(service.progress.totalStars, 3);
      expect(service.progress.completedCases['case_001']?.starsEarned, 3);
    });

    test('rejugar sin mejorar estrellas no duplica monedas ni estrellas', () async {
      await service.completeCase(
        'case_001',
        const RewardData(coins: 75, stars: 2),
      );

      final replayCredited = await service.completeCase(
        'case_001',
        const RewardData(coins: 75, stars: 2),
        previousBestCoins: 75,
      );

      expect(replayCredited.coins, 0);
      expect(replayCredited.stars, 0);
      expect(service.progress.coins, 275);
      expect(service.progress.totalStars, 2);
      verify(() => repo.saveProgress(any())).called(1);
    });

    test('rejugar mejorando de 1 a 3 estrellas acredita solo el diferencial real', () async {
      await service.completeCase(
        'case_001',
        const RewardData(coins: 50, stars: 1),
      );

      final upgradeCredited = await service.completeCase(
        'case_001',
        const RewardData(coins: 100, stars: 3),
        previousBestCoins: 50,
      );

      expect(upgradeCredited.stars, 2);
      expect(upgradeCredited.coins, 50);
      expect(service.progress.totalStars, 3);
      expect(service.progress.coins, 200 + 50 + 50);
      expect(service.progress.completedCases['case_001']?.starsEarned, 3);
    });
  });
}
