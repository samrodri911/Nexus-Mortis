import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/features/hints/hint_panel.dart';
import 'package:nexus_mortis/features/home/clue_panel.dart';
import 'package:nexus_mortis/features/home/confirmation_panel.dart';
import 'package:nexus_mortis/features/home/tool_panel.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';

class _FakeProgressRepo implements ProgressRepository {
  @override
  Future<void> clearProgress() async {}
  @override
  Future<PlayerProgress> loadProgress() async => PlayerProgress.empty();
  @override
  Future<void> saveProgress(PlayerProgress progress) async {}
}

void main() {
  testWidgets('Paneles de investigación toleran textScaler 1.3 en 360px sin overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final testCase = demoCase001;
    final controller = BoardController.fromCase(testCase);
    controller.selectSuspect(testCase.suspects.first);

    final progressionService = ProgressionService(
      _FakeProgressRepo(),
      initialProgress: const PlayerProgress(
        coins: 120,
        totalStars: 5,
        completedCases: {},
      ),
    );

    const clueEvaluator = ClueEvaluator(SpatialClueEvaluator());
    final economy = HintEconomyService(
      progressionService: progressionService,
      hintService: HintService(clueEvaluator: clueEvaluator),
    );
    final validation = ValidationService(
      caseData: testCase,
      clueEvaluator: clueEvaluator,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HintPanel(
                  economyService: economy,
                  progressionService: progressionService,
                  boardController: controller,
                  validationService: validation,
                  caseData: testCase,
                ),
                ToolPanel(controller: controller),
                ConfirmationPanel(controller: controller),
                const Expanded(child: SizedBox()),
                CluePanel(controller: controller, caseData: testCase),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Expandir HintPanel con textScaler 1.3
    await tester.tap(find.text('AYUDAS'));
    await tester.pumpAndSettle();

    // Expandir CluePanel con textScaler 1.3
    await tester.tap(find.text('PISTAS'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
