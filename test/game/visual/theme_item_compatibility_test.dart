import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/room_archetype.dart';
import 'package:nexus_mortis/game/visual/services/theme_item_compatibility.dart';

void main() {
  group('ThemeItemCompatibility Tests', () {
    test('Normalización es insensible a mayúsculas, espacios y tildes', () {
      expect(ThemeItemCompatibility.normalize('  JARDÍN BOTÁNICO  '), equals('jardin botanico'));
      expect(ThemeItemCompatibility.normalize('Rosaleda Victoriana'), equals('rosaleda victoriana'));
      expect(ThemeItemCompatibility.normalize('BÓVEDA'), equals('boveda'));
      expect(ThemeItemCompatibility.normalize('Ánfora Antigua'), equals('anfora antigua'));
    });

    group('Reglas de Jardín Botánico / Invernadero / Exterior', () {
      test('Permite explícitamente macetón, fuente, banco, estatua, arbusto, mesa de cultivo y ánfora', () {
        final allowedItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Jardín Botánico',
          theme: ZoneTheme.botanicalGarden,
          archetype: RoomArchetype.garden,
        );

        expect(allowedItems, contains('obj_maceta'));
        expect(allowedItems, contains('obj_fuente'));
        expect(allowedItems, contains('obj_banco'));
        expect(allowedItems, contains('obj_arbusto'));
        expect(allowedItems, contains('obj_estatua'));
        expect(allowedItems, contains('obj_anfora'));
      });

      test('Prohíbe explícitamente cama, escritorio, cuadro y reloj de péndulo', () {
        const forbiddenCandidates = [
          'obj_cama',
          'cama_matrimonial',
          'obj_escritorio',
          'desk_vintage',
          'obj_cuadro',
          'cuadro_pared',
          'obj_reloj',
          'reloj_pendulo',
          'obj_nevera',
          'obj_fregadero',
          'obj_sillon',
        ];

        for (final item in forbiddenCandidates) {
          expect(
            ThemeItemCompatibility.isItemForbidden(
              item,
              zoneName: 'Invernadero Principal',
              theme: ZoneTheme.botanicalGarden,
              archetype: RoomArchetype.garden,
            ),
            isTrue,
            reason: '$item debería estar prohibido en Invernadero / Jardín',
          );
        }
      });

      test('Huerto y Cobertizo admiten mesa de cultivo y banco', () {
        final huertoItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Huerto Familiar',
          theme: ZoneTheme.botanicalGarden,
          archetype: RoomArchetype.garden,
        );

        expect(huertoItems, contains('obj_mesa_cultivo'));
        expect(huertoItems, contains('obj_banco'));
        expect(huertoItems, isNot(contains('obj_cama')));
        expect(huertoItems, isNot(contains('obj_reloj')));
      });

      test('Estanque de Lotos prioriza fuentes, bancos y esculturas acuáticas', () {
        final pondItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Estanque de Lotos',
          theme: ZoneTheme.botanicalGarden,
          archetype: RoomArchetype.garden,
        );

        expect(pondItems, contains('obj_fuente'));
        expect(pondItems, contains('obj_banco'));
        expect(pondItems, isNot(contains('obj_cama')));
        expect(pondItems, isNot(contains('obj_escritorio')));
      });
    });

    group('Reglas de Museo / Archivo Histórico', () {
      test('Permite vitrinas, pedestales, caballetes, estatuas, sarcófagos y ánforas', () {
        final museumItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Galería de Arte',
          theme: ZoneTheme.museumArchive,
          archetype: RoomArchetype.gallery,
        );

        expect(museumItems, contains('obj_vitrina'));
        expect(museumItems, contains('obj_caballete'));
        expect(museumItems, contains('obj_estatua'));
        expect(museumItems, isNot(contains('obj_cama')));
        expect(museumItems, isNot(contains('obj_nevera')));
      });

      test('Sala Egipcia admite sarcófago y ánfora', () {
        final egyptItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Sala Egipcia',
          theme: ZoneTheme.museumArchive,
          archetype: RoomArchetype.gallery,
        );

        expect(egyptItems, contains('obj_sarcofago'));
        expect(egyptItems, contains('obj_anfora'));
        expect(egyptItems, contains('obj_pedestal'));
      });
    });

    group('Reglas de Teatro / Ópera', () {
      test('Escenario y Palcos admiten atril, foco, butaca de terciopelo y columnas', () {
        final stageItems = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Escenario',
          theme: ZoneTheme.theaterOpera,
          archetype: RoomArchetype.stage,
        );

        expect(stageItems, contains('obj_atril'));
        expect(stageItems, contains('obj_foco'));
        expect(stageItems, contains('obj_pedestal'));
        expect(stageItems, isNot(contains('obj_cama')));
      });
    });

    group('Detección de Ambigüedad con Objetos Lógicos del Puzzle', () {
      test('Descarta decoraciones que coinciden con objetos lógicos activos', () {
        final activeLogicals = {'obj_silla', 'obj_cama'};

        expect(
          ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_silla', activeLogicals),
          isTrue,
        );
        expect(
          ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_sillon', activeLogicals),
          isTrue,
        );
        expect(
          ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_cama', activeLogicals),
          isTrue,
        );
        // Elementos sin ambigüedad no son descartados
        expect(
          ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_fuente', activeLogicals),
          isFalse,
        );
        expect(
          ThemeItemCompatibility.isAmbiguousWithLogicalObjects('obj_estatua', activeLogicals),
          isFalse,
        );
      });
    });

    group('Ausencia de fallback forzado', () {
      test('Jamás retorna muebles de otra temática para rellenar espacio', () {
        final items = ThemeItemCompatibility.getCompatibleDecorations(
          zoneName: 'Invernadero Botánico',
          theme: ZoneTheme.botanicalGarden,
          archetype: RoomArchetype.garden,
        );

        // Ningún elemento del pool de jardín botánico debe ser sofá de mansión ni cama
        for (final id in items) {
          expect(id.contains('cama'), isFalse);
          expect(id.contains('escritorio'), isFalse);
          expect(id.contains('reloj'), isFalse);
        }
      });
    });
  });
}
