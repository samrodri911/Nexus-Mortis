import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/features/hints/hint_panel.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/models/hint_cost.dart';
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

class _FakeProgressRepo implements ProgressRepository {
  @override
  Future<void> clearProgress() async {}
  @override
  Future<PlayerProgress> loadProgress() async => PlayerProgress.empty();
  @override
  Future<void> saveProgress(PlayerProgress progress) async {}
}

class _FailingHintService extends HintService {
  _FailingHintService()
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
    throw StateError('Fallo simulado');
  }
}

void main() {
  group('HintPanel Widget Tests', () {
    late CaseData testCase;
    late BoardController controller;
    late ProgressionService progressionService;
    late HintEconomyService economyService;
    late ValidationService validationService;

    setUp(() {
      testCase = demoCase001;
      controller = BoardController.fromCase(testCase);
      progressionService = ProgressionService(
        _FakeProgressRepo(),
        initialProgress: const PlayerProgress(
          coins: 20,
          totalStars: 5,
          completedCases: {},
        ),
      );
      final clueEvaluator = const ClueEvaluator(SpatialClueEvaluator());
      final hintService = HintService(
        clueEvaluator: clueEvaluator,
      );
      economyService = HintEconomyService(
        progressionService: progressionService,
        hintService: hintService,
        costs: const HintCost(soft: 5, medium: 15, reveal: 30),
      );
      validationService = ValidationService(
        caseData: testCase,
        clueEvaluator: clueEvaluator,
      );
    });

    Widget createWidgetUnderTest({
      ValueChanged<HintResult>? onHintDismissed,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              HintPanel(
                economyService: economyService,
                progressionService: progressionService,
                boardController: controller,
                validationService: validationService,
                caseData: testCase,
                onHintDismissed: onHintDismissed,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      );
    }

    testWidgets('HintPanel inicia en estado COLLAPSED con saldo de monedas visible y altura compacta', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());

      // Verificar que se muestra el dinero (20 monedas)
      expect(find.text('20'), findsOneWidget);
      expect(find.text('AYUDAS'), findsOneWidget);
      expect(find.text('Consultar opciones'), findsOneWidget);

      // En estado colapsado NO se muestran las opciones con sus descripciones
      expect(find.text('Sugerencia sutil'), findsNothing);
      expect(find.text('Evalúa marcas'), findsNothing);
      expect(find.text('Ubicación clave'), findsNothing);

      // Altura inicial compacta (44px)
      final containerFinder = find.byType(AnimatedContainer);
      expect(containerFinder, findsOneWidget);
      final RenderBox box = tester.renderObject(containerFinder);
      expect(box.size.height, equals(44.0));
    });

    testWidgets('Al pulsar la barra, HintPanel se expande y muestra las 3 ayudas con sus costos', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());

      // Tocar la barra de cabecera
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();

      // Verificar que el estado ahora indica que se puede ocultar
      expect(find.text('Toca para ocultar'), findsOneWidget);

      // Ahora deben aparecer las 3 opciones con sus títulos, descripciones y costos
      expect(find.text('Suave'), findsOneWidget);
      expect(find.text('Sugerencia sutil'), findsOneWidget);
      expect(find.text('Media'), findsOneWidget);
      expect(find.text('Evalúa marcas'), findsOneWidget);
      expect(find.text('Revelar'), findsOneWidget);
      expect(find.text('Ubicación clave'), findsOneWidget);

      // Verificar los costos de las pistas
      expect(find.text('${economyService.costs.soft}'), findsOneWidget);
      expect(find.text('${economyService.costs.medium}'), findsOneWidget);
      expect(find.text('${economyService.costs.reveal}'), findsOneWidget);

      // Altura expandida
      final RenderBox box = tester.renderObject(find.byType(AnimatedContainer));
      expect(box.size.height, equals(128.0));

      // Tocar nuevamente para colapsar
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();

      // Vuelve a estar colapsado a 44px
      final RenderBox collapsedBox = tester.renderObject(find.byType(AnimatedContainer));
      expect(collapsedBox.size.height, equals(44.0));
    });

    testWidgets('Comprar una ayuda descuenta monedas y colapsa el panel automáticamente', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());

      // Abrir panel
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();

      // Tocar la opción "Suave" (cuesta 5 monedas, el jugador tiene 20)
      await tester.tap(find.text('Suave'));
      await tester.pumpAndSettle();

      // Se abre el diálogo del informador con el resultado
      expect(find.text('Informe del Informador'), findsOneWidget);
      expect(find.text('Entendido'), findsOneWidget);

      // Las monedas se descuentan (20 - 5 = 15)
      expect(progressionService.progress.coins, equals(15));

      // Cerrar diálogo
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      // El panel se ha colapsado automáticamente devolviendo espacio al tablero
      final RenderBox box = tester.renderObject(find.byType(AnimatedContainer));
      expect(box.size.height, equals(44.0));
      expect(find.text('15'), findsOneWidget);
    });

    testWidgets('emite visualFocus vía onHintDismissed al cerrar diálogo y evita repetir pistas consecutivas', (tester) async {
      final dismissedResults = <HintResult>[];
      await tester.pumpWidget(
        createWidgetUnderTest(onHintDismissed: dismissedResults.add),
      );

      // Marcar 1 candidato sin confirmar para Juan -> NO debe asumirse confirmado
      controller.selectSuspect(testCase.suspects[0]);
      controller.setToolMode(ToolMode.candidate);
      final solPos = testCase.solution.suspectPositions[testCase.suspects[0].id]!;
      controller.toggleMark(solPos.row, solPos.col);

      // Primera ayuda Suave
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suave'));
      await tester.pumpAndSettle();
      expect(find.text('Informe del Informador'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      expect(dismissedResults.length, 1);
      expect(progressionService.progress.coins, equals(15));

      // Segunda ayuda Suave no repite el mismo mensaje
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suave'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      expect(dismissedResults.length, 2);
      expect(dismissedResults[1].message, isNot(equals(dismissedResults[0].message)));
      expect(progressionService.progress.coins, equals(10));
    });

    testWidgets('muestra SnackBar específico por saldo insuficiente y por error al generar ayuda', (tester) async {
      // 1. Saldo insuficiente (coins = 20, Revelar = 30)
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revelar'));
      await tester.pumpAndSettle();

      expect(find.text('No tienes suficientes monedas.'), findsOneWidget);
      expect(progressionService.progress.coins, equals(20));

      // Desmontar el Scaffold anterior para evitar cola de SnackBars
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      // 2. Error generando ayuda con saldo suficiente
      economyService = HintEconomyService(
        progressionService: progressionService,
        hintService: _FailingHintService(),
        costs: const HintCost(soft: 5, medium: 15, reveal: 30),
      );
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.tap(find.text('AYUDAS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suave'));
      await tester.pumpAndSettle();

      expect(
        find.text('No se pudo generar la ayuda en este momento.'),
        findsOneWidget,
      );
      expect(progressionService.progress.coins, equals(20));
    });
  });
}
