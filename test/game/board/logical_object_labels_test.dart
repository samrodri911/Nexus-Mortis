import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/board/components/architectural_furniture_renderer.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_002.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_003.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';
import 'package:nexus_mortis/game/visual/services/furniture_catalog.dart';
import 'package:nexus_mortis/game/visual/services/theme_item_compatibility.dart';
import 'package:nexus_mortis/game/visual/services/visual_map_builder.dart';

/// Verifica el recorrido completo y la consistencia entre:
/// CaseData → PlacedObjectData → FurnitureType → FurnitureCatalog → Renderer → Pistas,
/// y garantiza la ausencia de etiquetas de texto residuales debajo de los muebles.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<CaseData> buildCases() {
    final cases = <CaseData>[demoCase001, demoCase002, demoCase003];
    final gen = PuzzleGenerator();
    for (final dims in const [(4, 4), (5, 5), (5, 6)]) {
      final result = gen.generate(GeneratorConfig(
        rows: dims.$1,
        columns: dims.$2,
        suspectCount: 3,
        objectCount: dims.$1 >= 5 ? 3 : 2,
        randomSeed: 4200 + dims.$1 * 10 + dims.$2,
        targetDifficulty: DifficultyLevel.easy,
        maxAttempts: 25,
      ));
      if (result != null) cases.add(result.caseData);
    }
    return cases;
  }

  final cases = buildCases();

  test('Se dispone de casos demo y procedurales para el recorrido', () {
    expect(cases.length, greaterThanOrEqualTo(3));
  });

  group('Consistencia Modelo → Catálogo → Renderer → Pistas', () {
    test('Cada PlacedObjectData conserva su FurnitureType, sprite o fallback y nombre en español', () {
      for (final c in cases) {
        final controller = BoardController.fromCase(c);
        for (final placed in c.placedObjects) {
          final cell = controller.cells[placed.position.row][placed.position.col];
          expect(cell.isBlocked, isTrue, reason: '${c.id}: ${placed.object.id} no bloquea su celda');
          expect(cell.objectId, equals(placed.object.id));

          final canonicalType = FurnitureType.fromLogicalId(placed.object.id);
          expect(canonicalType, isNotNull,
              reason: '${placed.object.id} debe tener un FurnitureType canónico');
          expect(canonicalType!.spanishName, equals(placed.object.name));

          final label = controller.getObjectLabel(placed.object.id);
          expect(label, equals(canonicalType.spanishName));

          // Verificar asociación en FurnitureCatalog (sprite verificado o fallback explícito)
          final entry = FurnitureCatalog.instance.findEntryForLogicalObject(
            placed.object.id,
            label: placed.object.name,
          );
          if (canonicalType.usesVectorFallback) {
            expect(entry, isNull,
                reason: '${canonicalType.name} debe usar fallback vectorial explícito');
          } else {
            expect(entry, isNotNull,
                reason: '${canonicalType.name} debe tener entrada de sprite en FurnitureCatalog');
            expect(entry!.type, equals(canonicalType));
            expect(entry.id, equals(canonicalType.catalogEntryId));
          }
        }
        final blockedCount = controller.cells.expand((r) => r).where((x) => x.isBlocked).length;
        expect(blockedCount, equals(c.placedObjects.length), reason: c.id);
      }
    });

    test('VisualMapPlan nunca coloca decoración sobre objetos lógicos ni los elimina (todos los temas)', () {
      for (final c in cases) {
        final blocked = {for (final p in c.placedObjects) p.position};
        final ids = {for (final p in c.placedObjects) p.object.id};
        for (final theme in [null, ...ZoneTheme.values]) {
          final plan = VisualMapBuilder.build(
            zones: c.zones,
            blockedCells: Set<CellPosition>.of(blocked),
            caseSeed: 7,
            theme: theme,
            logicalObjectIds: ids,
          );
          for (final room in plan.rooms.values) {
            for (final d in room.decorations) {
              expect(blocked.contains(CellPosition(d.row, d.col)), isFalse);
              expect(ThemeItemCompatibility.isAmbiguousWithLogicalObjects(d.objectId, ids), isFalse,
                  reason: '${c.id}: decoración ${d.objectId} confundible con objeto lógico');
            }
          }
          final controller = BoardController.fromCase(c);
          for (final p in c.placedObjects) {
            expect(controller.cells[p.position.row][p.position.col].objectId, p.object.id);
          }
        }
      }
    });

    test('Una cama lógica en un caso botánico se conserva aunque esté prohibida como decoración', () {
      expect(
        ThemeItemCompatibility.isItemForbidden('obj_cama',
            zoneName: 'Rosaleda', theme: ZoneTheme.botanicalGarden),
        isTrue,
      );
      final controller = BoardController.fromCase(demoCase001);
      final cama = demoCase001.placedObjects.firstWhere((p) => p.object.id == 'obj_cama');
      expect(controller.cells[cama.position.row][cama.position.col].objectId, 'obj_cama');
    });

    test('Decoraciones vegetales y relojes se descartan si hay objetos lógicos equivalentes', () {
      expect(ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_arbusto', {'obj_maceta'}), isTrue);
      expect(ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_reloj', {'obj_reloj'}), isTrue);
    });
  });

  group('Ausencia de etiquetas de texto residuales en celdas de muebles y fallbacks', () {
    test('CellComponent en celdas bloqueadas no dibuja cajas de texto ni etiquetas residuales', () async {
      for (final c in [demoCase001, demoCase002, demoCase003]) {
        final controller = BoardController.fromCase(c);
        for (final p in c.placedObjects) {
          final data = controller.cells[p.position.row][p.position.col];
          final cell = CellComponent(
            cellData: data,
            onTapped: (_, _) {},
            getActiveSuspectId: () => null,
            allSuspects: c.suspects,
            objectLabel: controller.getObjectLabel(p.object.id),
            position: Vector2.zero(),
            size: Vector2.all(64.0),
          );

          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, 64, 64));
          cell.render(canvas);
          final image = await recorder.endRecording().toImage(64, 64);
          final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          image.dispose();

          // Una celda bloqueada delega el mueble a FurnitureLayerComponent (Priority 10)
          // y NO dibuja ninguna caja ni etiqueta en CellComponent (Priority 30).
          final bytes = byteData!.buffer.asUint8List();
          final anyOpaquePixel = bytes.any((b) => b != 0);
          expect(anyOpaquePixel, isFalse,
              reason: '${p.object.name} no debe dibujar cajas de texto residuales en CellComponent');
        }
      }
    });

    test('ArchitecturalFurnitureRenderer dibuja todos los FurnitureType sin errores ni textos', () async {
      const renderer = ArchitecturalFurnitureRenderer();
      for (final type in FurnitureType.values) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, 64, 64));
        expect(
          () => renderer.render(
            canvas: canvas,
            objectId: type.logicalId,
            objectLabel: type.spanishName,
            cellRect: const Rect.fromLTWH(0, 0, 64, 64),
            tileSize: 64.0,
          ),
          returnsNormally,
          reason: 'Fallback vectorial para ${type.name} (${type.spanishName})',
        );
        final image = await recorder.endRecording().toImage(64, 64);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final bytes = byteData!.buffer.asUint8List();
        expect(bytes.any((b) => b != 0), isTrue,
            reason: '${type.name} debe dibujar su geometría vectorial de mueble');
      }
    });
  });
}
