import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/board/components/board_effects_component.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/components/floor_plan_component.dart';
import 'package:nexus_mortis/game/board/components/hint_highlight_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/cell_data.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';

void main() {
  group('BoardEffectsComponent y preservación de cachés ui.Picture', () {
    test('renderiza y expira efectos funcionales sin invalidar CellComponent', () {
      final metrics = BoardLayoutMetrics.calculate(
        availableWidth: 320,
        availableHeight: 320,
        rows: 4,
        cols: 4,
      );
      final effects = BoardEffectsComponent(
        metrics: metrics,
        viewportSize: Vector2(320, 320),
      );

      final cell = CellComponent(
        cellData: CellData(row: 0, col: 0, type: CellType.free)
          ..annotation = CellAnnotation.eliminated,
        onTapped: (_, _) {},
        getActiveSuspectId: () => 's1',
        allSuspects: const [
          SuspectData(id: 's1', name: 'Juan'),
          SuspectData(id: 's2', name: 'Ana'),
        ],
        position: metrics.getCellPosition(0, 0),
        size: Vector2.all(metrics.tileSize),
      );

      void drawFrame() {
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 320, 320));
        cell.render(canvas);
        effects.render(canvas);
        rec.endRecording().dispose();
      }

      drawFrame();
      expect(cell.debugCacheBuildCount, 1);
      expect(effects.activeEffectCount, 0);

      effects.triggerAutoEliminationSweep(const CellPosition(1, 1));
      effects.triggerFurnitureInspect(const CellPosition(0, 2));
      effects.triggerCellRejected(const CellPosition(0, 0));
      effects.triggerMarkRemoved(const CellPosition(2, 2));

      expect(effects.activeEffectCount, 4);
      expect(effects.hasEffectOfKind(BoardEffectKind.autoEliminationSweep), isTrue);
      expect(effects.hasEffectOfKind(BoardEffectKind.furnitureInspect), isTrue);
      expect(effects.hasEffectOfKind(BoardEffectKind.cellRejected), isTrue);
      expect(effects.hasEffectOfKind(BoardEffectKind.markRemoved), isTrue);

      effects.update(0.1);
      drawFrame();
      expect(cell.debugCacheBuildCount, 1);

      // Expiración completa tras 0.5s
      effects.update(0.5);
      expect(effects.activeEffectCount, 0);

      // En modo reducido no añade markRemoved decorativo y respeta reducedMotion en celdas
      effects.reducedMotion = true;
      effects.triggerMarkRemoved(const CellPosition(2, 2));
      expect(effects.hasEffectOfKind(BoardEffectKind.markRemoved), isFalse);

      cell.onRemove();
    });

    test('CellComponent no reconstruye caché de celdas con solo X al cambiar sospechoso activo y FloorPlanComponent no reconstruye al resaltar zona', () async {
      final metrics = BoardLayoutMetrics.calculate(
        availableWidth: 320,
        availableHeight: 320,
        rows: 5,
        cols: 5,
      );

      String? activeId = 's1';
      final xOnlyCell = CellComponent(
        cellData: CellData(row: 0, col: 0, type: CellType.free)
          ..annotation = CellAnnotation.eliminated,
        onTapped: (_, _) {},
        getActiveSuspectId: () => activeId,
        allSuspects: const [
          SuspectData(id: 's1', name: 'Juan'),
          SuspectData(id: 's2', name: 'Ana'),
        ],
        position: metrics.getCellPosition(0, 0),
        size: Vector2.all(metrics.tileSize),
      );

      void renderCell() {
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 320, 320));
        xOnlyCell.render(canvas);
        rec.endRecording().dispose();
      }

      renderCell();
      expect(xOnlyCell.debugCacheBuildCount, 1);

      activeId = 's2';
      renderCell();
      expect(xOnlyCell.debugCacheBuildCount, 1);
      xOnlyCell.onRemove();

      // Verificar FloorPlanComponent.setHighlightedZone sin rebuild de caché
      final controller = BoardController.fromCase(demoCase001);
      final floorPlan = FloorPlanComponent(
        controller: controller,
        size: Vector2(300, 300),
      );
      await floorPlan.onLoad();
      expect(floorPlan.debugCacheBuildCount, 1);

      floorPlan.setHighlightedZone(demoCase001.zones.first.id);
      floorPlan.update(0.2);
      final rec = ui.PictureRecorder();
      floorPlan.render(ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 300, 300)));
      rec.endRecording().dispose();

      expect(floorPlan.debugCacheBuildCount, 1);

      floorPlan.setHighlightedZone(null);
      floorPlan.update(0.25);
      expect(floorPlan.debugCacheBuildCount, 1);
      floorPlan.onRemove();
    });

    test('HintHighlightComponent y CellComponent completan animaciones de inmediato bajo reducedMotion', () {
      final metrics = BoardLayoutMetrics.calculate(
        availableWidth: 320,
        availableHeight: 320,
        rows: 4,
        cols: 4,
      );

      final hintHighlight = HintHighlightComponent(
        metrics: metrics,
        zones: const [
          ZoneData(id: 'z1', name: 'Salón', cells: [CellPosition(0, 0)]),
        ],
        viewportSize: Vector2(320, 320),
        reducedMotion: true,
      );
      hintHighlight.showFocus(
        const HintVisualFocus(kind: HintFocusKind.cell, cell: CellPosition(0, 0)),
      );
      final rec = ui.PictureRecorder();
      hintHighlight.render(ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 320, 320)));
      rec.endRecording().dispose();
      expect(hintHighlight.isActive, isTrue);
      hintHighlight.onRemove();

      final cellData = CellData(row: 0, col: 0, type: CellType.free);
      final cell = CellComponent(
        cellData: cellData,
        onTapped: (_, _) {},
        getActiveSuspectId: () => 's1',
        allSuspects: const [SuspectData(id: 's1', name: 'Juan')],
        reducedMotion: true,
        position: metrics.getCellPosition(0, 0),
        size: Vector2.all(metrics.tileSize),
      );

      cellData.confirmedSuspectId = 's1';
      cell.update(0.001);
      final rec2 = ui.PictureRecorder();
      cell.render(ui.Canvas(rec2, const ui.Rect.fromLTWH(0, 0, 320, 320)));
      rec2.endRecording().dispose();
      // Bajo reducedMotion entra de inmediato a caché sin esperar frames live
      expect(cell.debugCacheBuildCount, 1);
      cell.onRemove();
    });
  });
}
