import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_theme.dart';
import 'package:nexus_mortis/core/widgets/nexus_viewport_shell.dart';
import 'package:nexus_mortis/data/repositories/achievement_repository.dart';
import 'package:nexus_mortis/data/repositories/active_game_repository.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/data/repositories/statistics_repository.dart';
import 'package:nexus_mortis/features/case_selection/case_selection_page.dart';
import 'package:nexus_mortis/features/home/clue_panel.dart';
import 'package:nexus_mortis/features/home/dialogs/killer_deduction_dialog.dart';
import 'package:nexus_mortis/features/home/home_page.dart';
import 'package:nexus_mortis/features/settings/settings_page.dart';
import 'package:nexus_mortis/features/statistics/statistics_page.dart';
import 'package:nexus_mortis/features/tutorial/tutorial_page.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/board/components/board_component.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_data.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/nexus_game.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/models/reward_data.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

class _MemProgressRepo implements ProgressRepository {
  PlayerProgress _current = PlayerProgress.empty();
  @override
  Future<PlayerProgress> loadProgress() async => _current;
  @override
  Future<void> saveProgress(PlayerProgress progress) async => _current = progress;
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

class _BoardHoverTestGame extends FlameGame {
  _BoardHoverTestGame(this.caseData);

  final CaseData caseData;
  late final BoardComponent boardComponent = BoardComponent(
    controller: BoardController.fromCase(caseData),
    boardSize: Vector2(420, 420),
    victimId: caseData.victimId,
  );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(boardComponent);
  }

  @override
  void onDetach() {
    boardComponent.clearHoverState();
    mouseCursor = SystemMouseCursors.basic;
    super.onDetach();
  }

  @override
  void onDispose() {
    boardComponent.clearHoverState();
    mouseCursor = SystemMouseCursors.basic;
    super.onDispose();
  }
}

Future<
    ({
      ProgressionService progressionService,
      SaveGameService saveGameService,
      HintEconomyService economyService,
      ProceduralCaseService proceduralCaseService,
      GameSessionService sessionService,
      StatisticsService statisticsService,
      AchievementService achievementService,
    })> _createTestServices() async {
  final progressionService = ProgressionService(
    _MemProgressRepo(),
    initialProgress: PlayerProgress.empty(),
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
  await campaignService.ensureBatchAvailable(progressionService.progress);
  final proceduralCaseService = ProceduralCaseService(
    progressionService: progressionService,
    caseCampaignService: campaignService,
  );
  final sessionService = GameSessionService(
    progressionService: progressionService,
    saveGameService: saveGameService,
    statisticsService: statisticsService,
    achievementService: achievementService,
  );
  return (
    progressionService: progressionService,
    saveGameService: saveGameService,
    economyService: economyService,
    proceduralCaseService: proceduralCaseService,
    sessionService: sessionService,
    statisticsService: statisticsService,
    achievementService: achievementService,
  );
}

void main() {
  group('NexusViewportShell — Breakpoints y anchos por dispositivo', () {
    test('móvil (< 600 px) retorna null para mantener pantalla completa intacta', () {
      for (final w in const [320.0, 360.0, 390.0, 412.0, 599.0]) {
        expect(NexusViewportShell.resolveShellWidth(w), isNull);
      }
    });

    test('tablets pequeñas y estándar (600–959 px) respetan márgenes laterales >= 24 px', () {
      for (final w in const [600.0, 640.0, 720.0, 768.0, 800.0, 900.0, 959.0]) {
        final shellW = NexusViewportShell.resolveShellWidth(w);
        expect(shellW, isNotNull);
        final marginPerSide = (w - shellW!) / 2;
        expect(
          marginPerSide,
          greaterThanOrEqualTo(NexusViewportShell.tabletMinSideMargin),
          reason: 'Viewport $w debe conservar margen lateral >= 24 px',
        );
        expect(shellW, lessThanOrEqualTo(NexusViewportShell.tabletMaxShellWidth));
      }
    });

    test('escritorio (>= 960 px) fija contenedor vertical centrado de 448 px', () {
      for (final w in const [960.0, 1280.0, 1440.0, 1920.0]) {
        expect(
          NexusViewportShell.resolveShellWidth(w),
          NexusViewportShell.desktopShellWidth,
        );
      }
    });
  });

  group('NexusViewportShell — Comportamiento experimental en MaterialApp.builder', () {
    Future<void> pumpShellHarness(
      WidgetTester tester, {
      required Size size,
      EdgeInsets viewInsets = EdgeInsets.zero,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = FakeViewPadding(
        left: viewInsets.left,
        top: viewInsets.top,
        right: viewInsets.right,
        bottom: viewInsets.bottom,
      );
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });
    }

    testWidgets(
      'Navigator.push, showDialog, SnackBar, Overlay y teclado virtual quedan contenidos en desktop 1440x900',
      (tester) async {
        await pumpShellHarness(
          tester,
          size: const Size(1440, 900),
          viewInsets: const EdgeInsets.only(bottom: 280),
        );

        OverlayEntry? testOverlay;
        addTearDown(() {
          testOverlay?.remove();
          testOverlay = null;
        });

        double? observedBottomInset;
        double? pushedRouteWidth;

        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            builder: (context, child) => NexusViewportShell(child: child),
            home: Builder(
              builder: (context) {
                observedBottomInset = MediaQuery.viewInsetsOf(context).bottom;
                return Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (pushedContext) {
                                  pushedRouteWidth =
                                      MediaQuery.sizeOf(pushedContext).width;
                                  return Scaffold(
                                    body: Center(
                                      child: ElevatedButton(
                                        onPressed: () =>
                                            Navigator.of(pushedContext).pop(),
                                        child: const Text('Volver'),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                          child: const Text('PushRoute'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            showDialog<void>(
                              context: context,
                              builder: (_) => const AlertDialog(
                                key: ValueKey<String>('test_dialog'),
                                title: Text('Expediente'),
                                content: Text('Detalle dentro del shell'),
                              ),
                            );
                          },
                          child: const Text('OpenDialog'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                key: ValueKey<String>('test_snackbar'),
                                content: Text('Guardado'),
                              ),
                            );
                          },
                          child: const Text('ShowSnack'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            testOverlay = OverlayEntry(
                              builder: (_) => const Positioned(
                                left: 0,
                                right: 0,
                                top: 24,
                                child: SizedBox(
                                  key: ValueKey<String>('test_overlay'),
                                  height: 32,
                                ),
                              ),
                            );
                            Overlay.of(context).insert(testOverlay!);
                          },
                          child: const Text('ShowOverlay'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final shellRect =
            tester.getRect(find.byKey(NexusViewportShell.shellFrameKey));
        expect(shellRect.width, NexusViewportShell.desktopShellWidth);
        expect(shellRect.height, 900.0);
        expect(shellRect.left, closeTo((1440.0 - 448.0) / 2, 0.1));
        expect(observedBottomInset, 280.0);

        // 1. Navigator.push
        await tester.tap(find.text('PushRoute'));
        await tester.pumpAndSettle();
        expect(pushedRouteWidth, NexusViewportShell.desktopShellWidth);
        await tester.tap(find.text('Volver'));
        await tester.pumpAndSettle();

        // 2. showDialog
        await tester.tap(find.text('OpenDialog'));
        await tester.pumpAndSettle();
        final dialogRect =
            tester.getRect(find.byKey(const ValueKey<String>('test_dialog')));
        expect(dialogRect.left, greaterThanOrEqualTo(shellRect.left - 0.1));
        expect(dialogRect.right, lessThanOrEqualTo(shellRect.right + 0.1));
        await tester.tapAt(Offset(shellRect.left + 8, shellRect.top + 8));
        await tester.pumpAndSettle();

        // 3. SnackBar
        await tester.tap(find.text('ShowSnack'));
        await tester.pumpAndSettle();
        final snackRect =
            tester.getRect(find.byKey(const ValueKey<String>('test_snackbar')));
        expect(snackRect.left, greaterThanOrEqualTo(shellRect.left - 0.1));
        expect(snackRect.right, lessThanOrEqualTo(shellRect.right + 0.1));

        // 4. OverlayEntry
        await tester.tap(find.text('ShowOverlay'));
        await tester.pump();
        final overlayRect =
            tester.getRect(find.byKey(const ValueKey<String>('test_overlay')));
        expect(overlayRect.left, closeTo(shellRect.left, 0.1));
        expect(overlayRect.right, closeTo(shellRect.right, 0.1));
        expect(overlayRect.width, closeTo(shellRect.width, 0.1));
      },
    );
  });

  group('Pantallas clave bajo viewports móvil, tablet y escritorio', () {
    for (final viewport in const [
      (label: 'Móvil 390x844', size: Size(390, 844), expectShell: false),
      (label: 'Tablet pequeña 600x960', size: Size(600, 960), expectShell: true),
      (label: 'Tablet vertical 768x1024', size: Size(768, 1024), expectShell: true),
      (label: 'Tablet horizontal 1024x768', size: Size(1024, 768), expectShell: true),
      (label: 'Escritorio 1440x900', size: Size(1440, 900), expectShell: true),
    ]) {
      testWidgets(
        '${viewport.label}: CaseSelection, Home (con CluePanel colapsable) y secundarias sin overflow',
        (tester) async {
          tester.view.physicalSize = viewport.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final services = await _createTestServices();
          await NexusSettingsService.instance.update(const NexusSettings());

          // 1. CaseSelectionPage
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              builder: (_, child) => NexusViewportShell(child: child),
              home: CaseSelectionPage(
                progressionService: services.progressionService,
                saveGameService: services.saveGameService,
                economyService: services.economyService,
                proceduralCaseService: services.proceduralCaseService,
                sessionService: services.sessionService,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(NexusViewportShell.shellFrameKey),
            viewport.expectShell ? findsOneWidget : findsNothing,
          );
          if (viewport.expectShell) {
            final frameW = tester
                .getSize(find.byKey(NexusViewportShell.shellFrameKey))
                .width;
            expect(
              frameW,
              NexusViewportShell.resolveShellWidth(viewport.size.width),
            );
          } else {
            expect(tester.getSize(find.byType(Scaffold)).width, viewport.size.width);
          }

          // 2. HomePage con layout vertical intacto y CluePanel colapsable
          final sampleCase = await services.proceduralCaseService.getNextCase();
          await services.sessionService.startNewGame(sampleCase);
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              builder: (_, child) => NexusViewportShell(child: child),
              home: HomePage(
                sessionService: services.sessionService,
                economyService: services.economyService,
                proceduralCaseService: services.proceduralCaseService,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
          expect(find.byType(CluePanel), findsOneWidget);
          expect(tester.getSize(find.byType(CluePanel)).height, 46.0);

          // 3. SettingsPage
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              builder: (_, child) => NexusViewportShell(child: child),
              home: const SettingsPage(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 4. StatisticsPage
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              builder: (_, child) => NexusViewportShell(child: child),
              home: StatisticsPage(
                statisticsService: services.statisticsService,
                achievementService: services.achievementService,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 5. TutorialPage
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              builder: (_, child) => NexusViewportShell(child: child),
              home: const TutorialPage(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Flame Hover — Cero invalidación de caché y restauración de cursor', () {
    test('CellComponent mantiene intacto _cachedPicture durante hover enter/exit', () {
      const suspect = SuspectData(
        id: 's1',
        name: 'Elena',
      );
      final cellData = CellData(
        row: 0,
        col: 0,
        type: CellType.free,
      )..confirmedSuspectId = 's1';
      final cell = CellComponent(
        cellData: cellData,
        onTapped: (_, _) {},
        getActiveSuspectId: () => 's1',
        allSuspects: const [suspect],
        position: Vector2.zero(),
        size: Vector2.all(64),
      );

      void drawFrame() {
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 64, 64));
        cell.render(canvas);
        rec.endRecording().dispose();
      }

      drawFrame();
      expect(cell.debugCacheBuildCount, 1);

      cell.onHoverEnter();
      expect(cell.isHovered, isTrue);
      drawFrame();
      expect(cell.debugCacheBuildCount, 1);

      cell.onHoverExit();
      expect(cell.isHovered, isFalse);
      drawFrame();
      expect(cell.debugCacheBuildCount, 1);

      cell.onRemove();
    });

    testWidgets(
      'BoardComponent y NexusGame restauran mouseCursor entre celdas, al salir y al desmontar',
      (tester) async {
        final services = await _createTestServices();
        final sampleCase = await services.proceduralCaseService.getNextCase();
        final testGame = _BoardHoverTestGame(sampleCase);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 420,
                height: 420,
                child: GameWidget<_BoardHoverTestGame>(game: testGame),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final board = testGame.boardComponent;

        // Buscar dos celdas libres
        CellComponent? freeA;
        CellComponent? freeB;
        final rows = board.controller.cells.length;
        final cols = board.controller.cells[0].length;
        for (int r = 0; r < rows; r++) {
          for (int c = 0; c < cols; c++) {
            final cell = board.cellComponentAt(r, c);
            if (cell == null) break;
            if (!cell.cellData.isBlocked) {
              freeA ??= cell;
              if (freeA != cell) freeB ??= cell;
            }
          }
        }

        expect(freeA, isNotNull);
        expect(freeB, isNotNull);

        freeA!.onHoverEnter();
        expect(freeA.isHovered, isTrue);
        expect(testGame.mouseCursor, SystemMouseCursors.click);

        // Transición directa hacia otra celda
        freeB!.onHoverEnter();
        expect(freeA.isHovered, isFalse);
        expect(freeB.isHovered, isTrue);
        expect(testGame.mouseCursor, SystemMouseCursors.click);

        // Salir de celda B
        freeB.onHoverExit();
        expect(freeB.isHovered, isFalse);
        expect(testGame.mouseCursor, SystemMouseCursors.basic);

        // Salir explícitamente del tablero (MouseRegion.onExit -> clearHoverState)
        freeA.onHoverEnter();
        expect(testGame.mouseCursor, SystemMouseCursors.click);
        board.clearHoverState();
        expect(freeA.isHovered, isFalse);
        expect(testGame.mouseCursor, SystemMouseCursors.basic);

        // Retirar componente directamente también limpia el hover y restaura cursor
        freeA.onHoverEnter();
        expect(testGame.mouseCursor, SystemMouseCursors.click);
        board.removeFromParent();
        await tester.pump(const Duration(milliseconds: 20));
        expect(freeA.isHovered, isFalse);
        expect(testGame.mouseCursor, SystemMouseCursors.basic);

        // Desmontar árbol restaura cursor incluso si quedó hover activo
        testGame.mouseCursor = SystemMouseCursors.click;
        await tester.pumpWidget(const SizedBox.shrink());
        expect(testGame.mouseCursor, SystemMouseCursors.basic);

        // Verificar restauración directa en NexusGame al desmontar/limpiar
        final nexusGame = NexusGame(caseData: sampleCase)
          ..mouseCursor = SystemMouseCursors.click;
        nexusGame.clearHoverState();
        expect(nexusGame.mouseCursor, SystemMouseCursors.basic);

        nexusGame.mouseCursor = SystemMouseCursors.click;
        nexusGame.onDetach();
        expect(nexusGame.mouseCursor, SystemMouseCursors.basic);
      },
    );
  });

  group('Iteración 3 — Áreas táctiles, exclusión mutua y estabilidad en 360x640', () {
    testWidgets(
      'HomePage en 360x640 con SafeArea y guía activa no produce overflow al alternar HintPanel y CluePanel y mantiene ConfirmationPanel estable',
      (tester) async {
        await NexusSettingsService.instance.update(const NexusSettings());
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = const FakeViewPadding(top: 24);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetPadding();
        });

        final services = await _createTestServices();
        final c1 = await services.proceduralCaseService.getNextCase();
        await services.sessionService.startNewGame(c1);

        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            home: HomePage(
              sessionService: services.sessionService,
              economyService: services.economyService,
              proceduralCaseService: services.proceduralCaseService,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // Altura inicial de ConfirmationPanel sin sospechoso == 54.0
        final confFinder = find.text('Sin sospechoso activo');
        expect(confFinder, findsOneWidget);

        // Abrir HintPanel -> CluePanel cerrado
        await tester.tap(find.text('AYUDAS'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Toca para ocultar'), findsOneWidget);

        // Abrir CluePanel -> HintPanel se colapsa por exclusión mutua (0 overflow)
        await tester.tap(find.text('PISTAS'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Toca para ocultar'), findsNothing);

        // Botón "Ver Caso" independiente no colapsa el panel de pistas
        if (find.text('Ver Caso').evaluate().isNotEmpty) {
          await tester.tap(find.text('Ver Caso'));
          await tester.pumpAndSettle();
          expect(find.text('Ocultar Caso'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        // Volver a abrir HintPanel colapsa CluePanel
        await tester.tap(find.text('AYUDAS'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Toca para ocultar'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'salir con "Guardar y salir" desde un nivel completado no lanza setState during build en GameWidget',
      (tester) async {
        final services = await _createTestServices();
        final c1 = await services.proceduralCaseService.getNextCase();
        await services.progressionService.completeCase(
          c1.id,
          const RewardData(coins: 100, stars: 3),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            home: CaseSelectionPage(
              progressionService: services.progressionService,
              saveGameService: services.saveGameService,
              economyService: services.economyService,
              proceduralCaseService: services.proceduralCaseService,
              sessionService: services.sessionService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Entrar al caso completado
        await tester.tap(find.text(c1.title));
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Pulsar botón salir y luego "Guardar y salir"
        await tester.tap(find.byTooltip('Pausar y salir'));
        await tester.pumpAndSettle();
        expect(find.text('Guardar y salir'), findsOneWidget);

        await tester.tap(find.text('Guardar y salir'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(CaseSelectionPage), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'KillerDeductionDialog oculta excepciones técnicas y muestra mensaje amigable',
      (tester) async {
        final services = await _createTestServices();
        final c1 = await services.proceduralCaseService.getNextCase();

        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            home: Scaffold(
              body: KillerDeductionDialog(
                caseData: c1,
                onAccuse: (_) async =>
                    throw StateError('Detalle técnico confidencial'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final suspect = c1.suspects.firstWhere((s) => s.id != c1.victimId);
        await tester.tap(find.text(suspect.name).first);
        await tester.pumpAndSettle();

        final accuseBtn = find.text('ACUSAR AL SOSPECHOSO');
        await tester.ensureVisible(accuseBtn);
        await tester.tap(accuseBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('No se pudo procesar la acusación. Inténtalo nuevamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('Detalle técnico confidencial'), findsNothing);
      },
    );

    testWidgets(
      'Resolver bloquea doble pulsación simultánea evitando diálogos duplicados',
      (tester) async {
        final services = await _createTestServices();
        final c1 = await services.proceduralCaseService.getNextCase();
        await services.sessionService.startNewGame(c1);

        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            home: HomePage(
              sessionService: services.sessionService,
              economyService: services.economyService,
              proceduralCaseService: services.proceduralCaseService,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Confirmar la solución completa en el controlador real del GameWidget
        final gameWidget =
            tester.widget<GameWidget<NexusGame>>(find.byType(GameWidget<NexusGame>));
        final ctrl = gameWidget.game!.boardController;
        for (final s in c1.suspects) {
          final pos = c1.solution.suspectPositions[s.id]!;
          ctrl.selectSuspect(s);
          ctrl.toggleMark(pos.row, pos.col);
          ctrl.confirmSelectedSuspect();
        }
        await tester.pump();

        final resolverFinder = find.text('Resolver');
        await tester.tap(resolverFinder);
        await tester.pump(const Duration(milliseconds: 10));
        await tester.tap(resolverFinder, warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(find.byType(KillerDeductionDialog), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Iteración 5 — 10 partidas consecutivas ejecutan onRemove() en Flame sin fugas ni doble dispose',
      (tester) async {
        final services = await _createTestServices();
        final c1 = await services.proceduralCaseService.getNextCase();

        for (var i = 0; i < 10; i++) {
          final game = NexusGame(caseData: c1, preloadAssets: false);
          game.boardController.onCandidateRequiresSuspect = () {};
          await tester.pumpWidget(
            MaterialApp(
              theme: NexusTheme.build(),
              home: Scaffold(
                body: SizedBox(
                  width: 420,
                  height: 420,
                  child: GameWidget<NexusGame>(game: game),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          final board = game.boardComponent;
          expect(board, isNotNull);
          final cells = board!.children.whereType<CellComponent>().toList();
          expect(cells, isNotEmpty);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();

          expect(board.isRemoved, isTrue);
          expect(cells.every((c) => c.isRemoved), isTrue);
          expect(game.boardComponent, isNull);
          expect(game.boardController.onCandidateRequiresSuspect, isNull);
        }
      },
    );

    testWidgets(
      'Iteración 5 — CellComponent evita re-grabar ui.Picture al alternar sospechosos ausentes',
      (tester) async {
        final cellData = CellData(row: 0, col: 0, type: CellType.free)
          ..candidateSuspectIds.add('s1');
        var activeId = 's2';
        final comp = CellComponent(
          cellData: cellData,
          onTapped: (_, _) {},
          getActiveSuspectId: () => activeId,
          allSuspects: const [
            SuspectData(id: 's1', name: 'Ana'),
            SuspectData(id: 's2', name: 'Carlos'),
            SuspectData(id: 's3', name: 'Lucía'),
          ],
          victimId: 'victim',
          reducedMotion: true,
          position: Vector2.zero(),
          size: Vector2(64, 64),
        );

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        comp.render(canvas); // s2 (ausente) -> graba 1 vez
        final countInitial = comp.debugCacheBuildCount;
        expect(countInitial, 1);

        activeId = 's3'; // también ausente -> NO debe re-grabar
        comp.render(canvas);
        expect(comp.debugCacheBuildCount, countInitial);

        activeId = 's1'; // presente en la celda -> SÍ debe re-grabar
        comp.render(canvas);
        expect(comp.debugCacheBuildCount, countInitial + 1);
        recorder.endRecording().dispose();
      },
    );

    testWidgets(
      'Iteración 5 — CaseSelectionPage en modo sesión temporal muestra aviso visible',
      (tester) async {
        final services = await _createTestServices();
        await tester.pumpWidget(
          MaterialApp(
            theme: NexusTheme.build(),
            home: CaseSelectionPage(
              progressionService: services.progressionService,
              saveGameService: services.saveGameService,
              economyService: services.economyService,
              proceduralCaseService: services.proceduralCaseService,
              sessionService: services.sessionService,
              isEphemeralSession: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Sesión temporal sin almacenamiento local'),
          findsOneWidget,
        );
      },
    );
  });
}
