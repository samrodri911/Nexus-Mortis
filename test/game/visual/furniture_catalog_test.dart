import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/generator/models/generator_catalog.dart';
import 'package:nexus_mortis/game/generator/services/clue_text_formatter.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/visual/models/furniture_catalog_entry.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';
import 'package:nexus_mortis/game/visual/services/atlas_registry.dart';
import 'package:nexus_mortis/game/visual/services/furniture_catalog.dart';

void main() {
  group('FurnitureCatalog & FurnitureType Canonical Tests', () {
    final catalog = FurnitureCatalog.instance;
    final registry = AtlasRegistry.instance;

    test('registers all verified furniture sprite entries', () {
      final entries = catalog.allEntries;
      expect(entries.length, greaterThanOrEqualTo(16));

      final ids = entries.map((e) => e.id).toSet();
      expect(
        ids,
        containsAll([
          'chair_01',
          'table_01',
          'table_round_01',
          'cabinet_01',
          'refrigerator_01',
          'stove_01',
          'sink_01',
          'bed_01',
          'wardrobe_01',
          'box_01',
          'bookshelf_01',
          'desk_01',
          'plant_01',
          'fountain_01',
          'statue_01',
          'painting_01',
        ]),
      );
    });

    test('every registered entry points to an existing atlas and valid region within 1024x559', () {
      const maxSheetWidth = 1024.0;
      const maxSheetHeight = 559.0;

      for (final entry in catalog.allEntries) {
        final atlas = registry.getAtlas(entry.atlasId);
        expect(atlas, isNotNull, reason: 'Atlas ${entry.atlasId} for ${entry.id} must be registered');

        final region = atlas!.getRegion(entry.regionName);
        expect(region, isNotNull,
            reason: 'Region ${entry.regionName} for ${entry.id} must exist in ${entry.atlasId}');

        expect(region!.x, greaterThanOrEqualTo(0));
        expect(region.y, greaterThanOrEqualTo(0));
        expect(region.width, greaterThan(0));
        expect(region.height, greaterThan(0));
        expect(region.x + region.width, lessThanOrEqualTo(maxSheetWidth),
            reason: '${entry.regionName} exceeds atlas width');
        expect(region.y + region.height, lessThanOrEqualTo(maxSheetHeight),
            reason: '${entry.regionName} exceeds atlas height');

        expect(entry.defaultScaleRatio, greaterThanOrEqualTo(0.65));
        expect(entry.defaultScaleRatio, lessThanOrEqualTo(0.80));
      }
    });

    test('no cross-assignments exist between bookcase, desk, bed, wardrobe, box, chair, and lamp', () {
      final bookcase = catalog.findEntryForLogicalObject('obj_librero')!;
      final desk = catalog.findEntryForLogicalObject('obj_escritorio')!;
      final bed = catalog.findEntryForLogicalObject('obj_cama')!;
      final wardrobe = catalog.findEntryForLogicalObject('obj_armario')!;
      final box = catalog.findEntryForLogicalObject('obj_caja')!;
      final chair = catalog.findEntryForLogicalObject('obj_silla')!;
      final table = catalog.findEntryForLogicalObject('obj_mesa')!;

      // Librero usa library_01 (estantería alta de 2 cuerpos)
      expect(bookcase.id, 'bookshelf_01');
      expect(bookcase.atlasId, 'furniture_library');
      expect(bookcase.regionName, 'library_01');
      expect(bookcase.type, FurnitureType.bookcase);

      // Escritorio usa library_08 (escritorio con cajoneras laterales), NUNCA library_02 (librero triple)
      expect(desk.id, 'desk_01');
      expect(desk.atlasId, 'furniture_library');
      expect(desk.regionName, 'library_08');
      expect(desk.regionName, isNot('library_02'));
      expect(desk.type, FurnitureType.desk);

      // Cama usa bedroom_01
      expect(bed.id, 'bed_01');
      expect(bed.atlasId, 'furniture_bedroom');
      expect(bed.regionName, 'bedroom_01');
      expect(bed.type, FurnitureType.bed);

      // Armario usa bedroom_08 (ropero de 3 puertas), NUNCA bedroom_05 (cama con dosel)
      expect(wardrobe.id, 'wardrobe_01');
      expect(wardrobe.atlasId, 'furniture_bedroom');
      expect(wardrobe.regionName, 'bedroom_08');
      expect(wardrobe.regionName, isNot('bedroom_05'));
      expect(wardrobe.type, FurnitureType.wardrobe);

      // Caja usa bedroom_22 (baúl/caja de madera), NUNCA library_13 (sillón Chester)
      expect(box.id, 'box_01');
      expect(box.atlasId, 'furniture_bedroom');
      expect(box.regionName, 'bedroom_22');
      expect(box.regionName, isNot('library_13'));
      expect(box.type, FurnitureType.box);

      // Silla y Mesa
      expect(chair.id, 'chair_01');
      expect(chair.type, FurnitureType.chair);
      expect(table.id, 'table_01');
      expect(table.type, FurnitureType.table);

      // Ninguna región se comparte entre tipos distintos
      final regions = {
        bookcase.regionName,
        desk.regionName,
        bed.regionName,
        wardrobe.regionName,
        box.regionName,
        chair.regionName,
        table.regionName,
      };
      expect(regions.length, 7);

      // Lámpara y Reloj NO usan sprites erróneos (como library_11 que es un secreter),
      // sino su fallback vectorial explícito.
      expect(FurnitureType.lamp.usesVectorFallback, isTrue);
      expect(FurnitureType.clock.usesVectorFallback, isTrue);
      expect(catalog.findEntryForLogicalObject('obj_lampara'), isNull);
      expect(catalog.findEntryForLogicalObject('obj_reloj'), isNull);
    });

    test('each FurnitureType has a unique logicalId, spanishName, and coherent clue formatting', () {
      final logicalIds = <String>{};
      final spanishNames = <String>{};
      const formatter = ClueTextFormatter();

      for (final type in FurnitureType.values) {
        expect(logicalIds.add(type.logicalId), isTrue,
            reason: 'Duplicate logicalId: ${type.logicalId}');
        expect(spanishNames.add(type.spanishName), isTrue,
            reason: 'Duplicate spanishName: ${type.spanishName}');

        expect(FurnitureType.fromLogicalId(type.logicalId), equals(type));
        expect(catalog.resolveType(type.logicalId), equals(type));
        expect(catalog.resolveSpanishName(type.logicalId), equals(type.spanishName));

        // Verificar que ClueTextFormatter utiliza el mismo nombre español canónico
        const suspectId = 'suspect_juan';
        final clue = SpatialClueData(
          id: 'test_clue_${type.name}',
          suspectId: suspectId,
          text: '',
          constraints: [
            SpatialConstraint(
              relation: SpatialRelation.adjacentTo,
              targetId: type.logicalId,
              type: ClueType.adjacency,
            ),
          ],
        );
        final text = formatter.format(
          clue: clue,
          suspectNames: const {suspectId: 'Juan'},
          objectNames: {type.logicalId: type.spanishName},
          zoneNames: const {},
          victimId: 'victim',
        );
        expect(text, contains(type.spanishName),
            reason: 'Clue for ${type.logicalId} must contain ${type.spanishName}');
      }

      // Verificar sincronización exacta con GeneratorCatalog.objects
      for (final obj in GeneratorCatalog.objects) {
        final type = FurnitureType.fromLogicalId(obj.id);
        expect(type, isNotNull, reason: '${obj.id} must have a canonical FurnitureType');
        expect(type!.spanishName, equals(obj.name));
      }
    });

    test('findEntryForLogicalObject resolves verified sprites and preserves fallbacks', () {
      expect(catalog.findEntryForLogicalObject('obj_silla')?.id, 'chair_01');
      expect(catalog.findEntryForLogicalObject('silla_madera', label: 'Silla')?.id, 'chair_01');
      expect(catalog.findEntryForLogicalObject('obj_mesa')?.id, 'table_01');
      expect(catalog.findEntryForLogicalObject('mesa_comedor', label: 'Mesa')?.id, 'table_01');
      expect(catalog.findEntryForLogicalObject('obj_cama')?.id, 'bed_01');
      expect(catalog.findEntryForLogicalObject('obj_librero')?.id, 'bookshelf_01');
      expect(catalog.findEntryForLogicalObject('obj_armario')?.id, 'wardrobe_01');
      expect(catalog.findEntryForLogicalObject('obj_escritorio')?.id, 'desk_01');
      expect(catalog.findEntryForLogicalObject('obj_caja')?.id, 'box_01');
      expect(catalog.findEntryForLogicalObject('obj_maceta')?.id, 'plant_01');
      expect(catalog.findEntryForLogicalObject('obj_fuente')?.id, 'fountain_01');
      expect(catalog.findEntryForLogicalObject('obj_estatua')?.id, 'statue_01');
      expect(catalog.findEntryForLogicalObject('obj_cuadro')?.id, 'painting_01');

      // Objetos con fallback vectorial explícito
      expect(catalog.findEntryForLogicalObject('obj_lampara'), isNull);
      expect(catalog.findEntryForLogicalObject('obj_reloj'), isNull);

      // Decoraciones compuestas no roban sprites de objetos lógicos
      expect(catalog.findEntryForLogicalObject('obj_mesa_cultivo'), isNull);
      expect(catalog.findEntryForLogicalObject('obj_silla_terciopelo'), isNull);

      // Consulta directa por ID de catálogo
      expect(catalog.findEntryForLogicalObject('chair_01')?.id, 'chair_01');
      expect(catalog.findEntryForLogicalObject('table_01')?.id, 'table_01');
      expect(catalog.findEntryForLogicalObject('table_round_01')?.id, 'table_round_01');
      expect(catalog.findEntryForLogicalObject('cabinet_01')?.id, 'cabinet_01');
      expect(catalog.findEntryForLogicalObject('refrigerator_01')?.id, 'refrigerator_01');
      expect(catalog.findEntryForLogicalObject('stove_01')?.id, 'stove_01');
      expect(catalog.findEntryForLogicalObject('sink_01')?.id, 'sink_01');

      // Objetos desconocidos o decorativos sin registrar retornan null para activar fallback
      expect(catalog.findEntryForLogicalObject('obj_desconocido_xyz'), isNull);
      expect(catalog.findEntryForLogicalObject('sarcofago'), isNull);
      expect(catalog.findEntryForLogicalObject('vitrina'), isNull);
    });

    test('register permits adding new entries with valid region', () {
      const newEntry = FurnitureCatalogEntry(
        id: 'chair_01_alias',
        atlasId: FurnitureCatalog.kitchenAtlasId,
        regionName: 'chair_01',
        category: 'chair',
        defaultScaleRatio: 0.70,
      );

      catalog.register(newEntry);
      expect(catalog.hasEntry('chair_01_alias'), isTrue);
      expect(catalog.getEntry('chair_01_alias')?.category, 'chair');
    });
  });
}
