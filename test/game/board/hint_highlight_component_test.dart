import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/components/hint_highlight_component.dart';
import 'package:nexus_mortis/game/board/models/cell_data.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';

void main() {
  group('HintHighlightComponent — Feedback visual Flame y preservación de caché', () {
    test('activa foco contextual, se adapta a resize, expira automáticamente y no invalida ui.Picture de CellComponent', () {
      final initialMetrics = BoardLayoutMetrics.calculate(
        availableWidth: 320,
        availableHeight: 320,
        rows: 4,
        cols: 4,
      );
      final resizedMetrics = BoardLayoutMetrics.calculate(
        availableWidth: 420,
        availableHeight: 420,
        rows: 4,
        cols: 4,
      );

      final component = HintHighlightComponent(
        metrics: initialMetrics,
        zones: const [
          ZoneData(
            id: 'z_biblio',
            name: 'Biblioteca',
            cells: [CellPosition(0, 0), CellPosition(0, 1)],
          ),
        ],
        viewportSize: Vector2(320, 320),
      );

      final cell = CellComponent(
        cellData: CellData(row: 0, col: 0, type: CellType.free)
          ..confirmedSuspectId = 's1',
        onTapped: (_, _) {},
        getActiveSuspectId: () => 's1',
        allSuspects: const [SuspectData(id: 's1', name: 'Juan')],
        position: initialMetrics.getCellPosition(0, 0),
        size: Vector2.all(initialMetrics.tileSize),
      );

      void renderPass() {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 420, 420));
        cell.render(canvas);
        component.render(canvas);
        recorder.endRecording().dispose();
      }

      // Render inicial: construye caché 1 sola vez
      renderPass();
      expect(cell.debugCacheBuildCount, 1);
      expect(component.isActive, isFalse);

      // Probar cada tipo de foco visual contextual y resize sin invalidar CellComponent
      for (final focus in const [
        HintVisualFocus(kind: HintFocusKind.cell, cell: CellPosition(0, 0)),
        HintVisualFocus(
          kind: HintFocusKind.errorCell,
          cell: CellPosition(1, 1),
          relatedCell: CellPosition(2, 3),
        ),
        HintVisualFocus(kind: HintFocusKind.objectCell, cell: CellPosition(1, 0)),
        HintVisualFocus(kind: HintFocusKind.zone, zoneId: 'z_biblio'),
        HintVisualFocus(kind: HintFocusKind.row, row: 2),
        HintVisualFocus(kind: HintFocusKind.column, col: 3),
        HintVisualFocus(
          kind: HintFocusKind.spatialLink,
          cell: CellPosition(0, 0),
          relatedCell: CellPosition(2, 3),
        ),
      ]) {
        component.showFocus(focus);
        expect(component.isActive, isTrue);
        expect(component.activeFocus?.kind, focus.kind);
        component.update(0.2);
        renderPass();
        expect(cell.debugCacheBuildCount, 1);
      }

      component.updateMetrics(resizedMetrics, Vector2(420, 420));
      expect(component.size, Vector2(420, 420));
      renderPass();
      expect(cell.debugCacheBuildCount, 1);

      // Expiración automática tras defaultDurationSeconds (3.5s)
      component.update(HintHighlightComponent.defaultDurationSeconds);
      expect(component.isActive, isFalse);

      // onRemove limpia cualquier foco activo
      component.showFocus(
        const HintVisualFocus(kind: HintFocusKind.cell, cell: CellPosition(0, 0)),
      );
      expect(component.isActive, isTrue);
      component.onRemove();
      expect(component.isActive, isFalse);

      cell.onRemove();
    });
  });
}
