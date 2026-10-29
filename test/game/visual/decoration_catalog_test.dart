import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/visual/models/decoration_catalog_entry.dart';
import 'package:nexus_mortis/game/visual/services/atlas_registry.dart';
import 'package:nexus_mortis/game/visual/services/decoration_catalog.dart';

void main() {
  group('DecorationCatalog', () {
    final catalog = DecorationCatalog.instance;
    final registry = AtlasRegistry.instance;

    test('all pre-registered decoration entries point to verified atlas regions', () {
      expect(catalog.getEntry('obj_fuente')?.regionName, 'garden_09');
      expect(catalog.getEntry('obj_banco')?.regionName, 'garden_13');
      expect(catalog.getEntry('obj_maceta')?.regionName, 'garden_11');
      expect(catalog.getEntry('obj_arbusto')?.regionName, 'garden_06');
      expect(catalog.getEntry('obj_estatua')?.regionName, 'museum_11');
      expect(catalog.getEntry('obj_cuadro')?.regionName, 'museum_01');
      expect(catalog.getEntry('obj_sarcofago')?.regionName, 'museum_29');
      expect(catalog.getEntry('obj_pedestal')?.regionName, 'museum_04');
      expect(catalog.getEntry('obj_vitrina')?.regionName, 'museum_05');

      // Elementos que usan fallback vectorial dedicado
      expect(catalog.findEntryForDecoration('obj_anfora'), isNull);
      expect(catalog.findEntryForDecoration('obj_caballete'), isNull);
      expect(catalog.findEntryForDecoration('obj_mesa_cultivo'), isNull);

      for (final entry in catalog.allEntries) {
        final atlas = registry.getAtlas(entry.atlasId);
        expect(atlas, isNotNull, reason: 'Atlas ${entry.atlasId} must exist');
        final region = atlas!.getRegion(entry.regionName);
        expect(region, isNotNull,
            reason: 'Region ${entry.regionName} must exist in ${entry.atlasId}');
        expect(region!.x + region.width, lessThanOrEqualTo(1024.0));
        expect(region.y + region.height, lessThanOrEqualTo(559.0));
      }
    });

    test('can register and retrieve entries', () {
      const entry = DecorationCatalogEntry(
        id: 'plant_fern_01',
        atlasId: 'decorations_garden',
        regionName: 'garden_08',
        category: 'plant',
        defaultScaleRatio: 0.70,
      );

      catalog.register(entry);

      expect(catalog.hasEntry('plant_fern_01'), isTrue);
      expect(catalog.getEntry('plant_fern_01'), equals(entry));
      expect(catalog.allEntries.contains(entry), isTrue);
    });

    test('findEntryForDecoration returns entry if registered, null otherwise', () {
      const entry = DecorationCatalogEntry(
        id: 'curiosity_globe',
        atlasId: 'decorations_museum',
        regionName: 'museum_14',
      );
      catalog.register(entry);

      expect(catalog.findEntryForDecoration('curiosity_globe'), equals(entry));
      expect(catalog.findEntryForDecoration('unregistered_dec_xyz'), isNull);
    });

    test('entry scale ratio default is within required bounds [0.65, 0.80]', () {
      const entry = DecorationCatalogEntry(
        id: 'test_default_scale',
        atlasId: 'decorations_museum',
        regionName: 'museum_01',
      );
      expect(entry.defaultScaleRatio, greaterThanOrEqualTo(0.65));
      expect(entry.defaultScaleRatio, lessThanOrEqualTo(0.80));
    });
  });
}
