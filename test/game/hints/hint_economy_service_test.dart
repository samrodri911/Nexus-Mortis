import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/player/models/player_board_state.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';

class _MemProgressRepository implements ProgressRepository {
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

class _ThrowingHintService extends HintService {
  _ThrowingHintService()
      : super(clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()));

  @override
  HintResult generateHint(
    HintType type,
    CaseData caseData,
    PlayerBoardState state,
    ValidationService validationService, {
    List<String> previousHints = const [],
    Set<String> reviewedClueIds = const {},
  }) {
    throw StateError('Error simulado al generar ayuda');
  }
}

class _ReentrantHintService extends HintService {
  _ReentrantHintService()
      : super(clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()));

  late HintEconomyService economy;
  late ValidationService validationService;
  HintResult? nestedResult;

  @override
  HintResult generateHint(
    HintType type,
    CaseData caseData,
    PlayerBoardState state,
    ValidationService validationService, {
    List<String> previousHints = const [],
    Set<String> reviewedClueIds = const {},
  }) {
    // Intento concurrente/reentrante antes de concluir la compra actual
    nestedResult = economy.buyHint(
      type,
      caseData,
      state,
      validationService,
    );
    return super.generateHint(
      type,
      caseData,
      state,
      validationService,
      previousHints: previousHints,
      reviewedClueIds: reviewedClueIds,
    );
  }
}

void main() {
  group('HintEconomyService', () {
    late ProgressionService progressionService;
    late HintEconomyService economyService;
    late ValidationService validationService;
    final dummyCase = demoCase001;

    setUp(() {
      progressionService = ProgressionService(
        _MemProgressRepository(),
        initialProgress: PlayerProgress.empty(),
      );
      final hintService = HintService(
        clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
      );
      economyService = HintEconomyService(
        progressionService: progressionService,
        hintService: hintService,
      );
      validationService = ValidationService(
        caseData: dummyCase,
        clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
      );
    });

    test('buyHint aplica los costes 25 / 50 / 100 correctamente', () {
      const state = PlayerBoardState(assignments: [], eliminatedCells: {});
      expect(progressionService.progress.coins, 200);

      final soft = economyService.buyHint(
        HintType.soft,
        dummyCase,
        state,
        validationService,
      );
      expect(soft, isNotNull);
      expect(progressionService.progress.coins, 175);

      final medium = economyService.buyHint(
        HintType.medium,
        dummyCase,
        state,
        validationService,
      );
      expect(medium, isNotNull);
      expect(progressionService.progress.coins, 125);

      final reveal = economyService.buyHint(
        HintType.reveal,
        dummyCase,
        state,
        validationService,
      );
      expect(reveal, isNotNull);
      expect(progressionService.progress.coins, 25);
    });

    test('buyHint retorna null si no hay monedas', () {
      progressionService.spendCoins(200);
      expect(progressionService.progress.coins, 0);

      const state = PlayerBoardState(assignments: [], eliminatedCells: {});
      final result = economyService.buyHint(
        HintType.soft,
        dummyCase,
        state,
        validationService,
      );

      expect(result, isNull);
    });

    test('error al generar ayuda deja el saldo intacto y no dispara callbacks', () {
      var purchaseCallbacks = 0;
      final failingEconomy = HintEconomyService(
        progressionService: progressionService,
        hintService: _ThrowingHintService(),
        onHintPurchased: () => purchaseCallbacks++,
      );

      const state = PlayerBoardState(assignments: [], eliminatedCells: {});
      final beforeCoins = progressionService.progress.coins;

      final result = failingEconomy.buyHint(
        HintType.reveal,
        dummyCase,
        state,
        validationService,
      );

      expect(result, isNull);
      expect(progressionService.progress.coins, beforeCoins);
      expect(purchaseCallbacks, 0);
    });

    test('solicitud reentrante / concurrente no duplica descuentos', () {
      final reentrantService = _ReentrantHintService();
      final guardedEconomy = HintEconomyService(
        progressionService: progressionService,
        hintService: reentrantService,
      );
      reentrantService.economy = guardedEconomy;
      reentrantService.validationService = validationService;

      const state = PlayerBoardState(assignments: [], eliminatedCells: {});
      final result = guardedEconomy.buyHint(
        HintType.soft,
        dummyCase,
        state,
        validationService,
      );

      expect(result, isNotNull);
      expect(reentrantService.nestedResult, isNull);
      expect(progressionService.progress.coins, 175);
    });
  });
}
