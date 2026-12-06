import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/clue_text_formatter.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';

void main() {
  const formatter = ClueTextFormatter();

  const suspects = {'s_carlos': 'Carlos', 's_ana': 'Ana', 'victim': 'Víctima'};
  const objects = {'obj_fuente': 'fuente', 'obj_reloj': 'reloj'};
  const zones = {'z_invernadero': 'Invernadero', 'z_biblioteca': 'Biblioteca'};

  test('Formatea pistas en lenguaje natural sin exponer IDs técnicos', () {
    const clue1 = SpatialClueData(
      id: 'c1',
      text: '',
      relation: SpatialRelation.leftOf,
      suspectId: 's_carlos',
      targetId: 'obj_fuente',
    );

    const clue2 = SpatialClueData(
      id: 'c2',
      text: '',
      relation: SpatialRelation.inZone,
      suspectId: 's_ana',
      targetId: 'z_biblioteca',
    );

    const clue3 = SpatialClueData(
      id: 'c3',
      text: '',
      relation: SpatialRelation.sameRow,
      suspectId: 's_carlos',
      targetId: 'victim',
    );

    final text1 = formatter.format(
      clue: clue1,
      suspectNames: suspects,
      objectNames: objects,
      zoneNames: zones,
      victimId: 'victim',
    );

    final text2 = formatter.format(
      clue: clue2,
      suspectNames: suspects,
      objectNames: objects,
      zoneNames: zones,
      victimId: 'victim',
    );

    final text3 = formatter.format(
      clue: clue3,
      suspectNames: suspects,
      objectNames: objects,
      zoneNames: zones,
      victimId: 'victim',
    );

    expect(text1, equals('Carlos estaba al oeste de la fuente.'));
    expect(text2, equals('Ana se encontraba en la Biblioteca.'));
    expect(text3, equals('Carlos estaba en la misma fila que la víctima.'));

    expect(text1.contains('s_carlos'), isFalse);
    expect(text1.contains('obj_fuente'), isFalse);
  });

  test('Formatea las nuevas relaciones Murdoku inter-sospechoso en español natural', () {
    const diagClue = SpatialClueData(
      id: 'c_diag',
      text: '',
      relation: SpatialRelation.diagonallyAdjacentTo,
      suspectId: 's_carlos',
      targetId: 's_ana',
    );
    const diffZoneClue = SpatialClueData(
      id: 'c_dz',
      text: '',
      relation: SpatialRelation.differentZoneFrom,
      suspectId: 's_carlos',
      targetId: 's_ana',
    );
    const northRowClue = SpatialClueData(
      id: 'c_nr',
      text: '',
      relation: SpatialRelation.northRowOf,
      suspectId: 's_ana',
      targetId: 's_carlos',
    );

    expect(
      formatter.format(
        clue: diagClue,
        suspectNames: suspects,
        objectNames: objects,
        zoneNames: zones,
        victimId: 'victim',
      ),
      equals('Carlos estaba en diagonal junto a Ana.'),
    );
    expect(
      formatter.format(
        clue: diffZoneClue,
        suspectNames: suspects,
        objectNames: objects,
        zoneNames: zones,
        victimId: 'victim',
      ),
      equals('Carlos estaba en una estancia distinta a la de Ana.'),
    );
    expect(
      formatter.format(
        clue: northRowClue,
        suspectNames: suspects,
        objectNames: objects,
        zoneNames: zones,
        victimId: 'victim',
      ),
      equals('Ana estaba en una fila más al norte que Carlos.'),
    );
  });

  test('Contracciones (al/del), concordancia de salas y ausencia de errores gramaticales', () {
    // Contracciones y concordancia con muebles masculinos y salas compuestas/plurales
    final zonesAll = {
      'z_juegos': 'Sala de Juegos',
      'z_ensayos': 'Sala de Ensayos',
      'z_arte': 'Galería de Arte',
      'z_palcos': 'Palcos',
      'z_camerinos': 'Camerinos',
      'z_salon': 'Salón Principal',
    };
    final objectsMasc = {
      'obj_escritorio': 'Escritorio',
      'obj_librero': 'Librero',
    };

    final doubleClue = SpatialClueData(
      id: 'c_dual',
      text: '',
      suspectId: 's_carlos',
      constraints: const [
        SpatialConstraint(
          targetId: 'z_juegos',
          relation: SpatialRelation.inZone,
          type: ClueType.zone,
        ),
        SpatialConstraint(
          targetId: 'obj_escritorio',
          relation: SpatialRelation.adjacentTo,
          type: ClueType.adjacency,
        ),
      ],
    );

    final formattedDual = formatter.format(
      clue: doubleClue,
      suspectNames: suspects,
      objectNames: objectsMasc,
      zoneNames: zonesAll,
      victimId: 'victim',
    );
    expect(
      formattedDual,
      equals('Carlos se encontraba en la Sala de Juegos y estaba junto al Escritorio.'),
    );

    final palcosClue = formatter.format(
      clue: const SpatialClueData(
        id: 'c_palcos',
        text: '',
        suspectId: 's_ana',
        constraints: [
          SpatialConstraint(targetId: 'z_palcos', relation: SpatialRelation.notInZone),
        ],
      ),
      suspectNames: suspects,
      objectNames: objectsMasc,
      zoneNames: zonesAll,
      victimId: 'victim',
    );
    expect(palcosClue, equals('Ana no estaba en los Palcos.'));

    final diffRow = formatter.format(
      clue: const SpatialClueData(
        id: 'c_dr',
        text: '',
        suspectId: 's_carlos',
        constraints: [
          SpatialConstraint(targetId: 'obj_librero', relation: SpatialRelation.differentRow),
        ],
      ),
      suspectNames: suspects,
      objectNames: objectsMasc,
      zoneNames: zonesAll,
      victimId: 'victim',
    );
    expect(diffRow, equals('Carlos estaba en una fila distinta a la del Librero.'));

    // Barrido de las 24 habitaciones y todos los FurnitureType
    for (final theme in ZoneTheme.values) {
      for (final room in theme.availableZoneNames) {
        final art = ClueTextFormatter.withArticle(room);
        expect(art.startsWith('el Sala'), isFalse, reason: '$room -> $art');
        expect(art.startsWith('el Galería'), isFalse, reason: '$room -> $art');
        expect(art.startsWith('el Palcos'), isFalse, reason: '$room -> $art');
        expect(art.startsWith('el Camerinos'), isFalse, reason: '$room -> $art');
        expect(art.startsWith('la Salón'), isFalse, reason: '$room -> $art');
      }
    }
    for (final f in FurnitureType.values) {
      expect(f.spanishNameWithArticle.isNotEmpty, isTrue);
    }

    // Barrido real de 30 casos generados verificando cero defectos sintácticos
    final gen = PuzzleGenerator();
    for (int i = 0; i < 30; i++) {
      final res = gen.generate(GeneratorConfig(
        rows: 5,
        columns: 5,
        suspectCount: 4,
        objectCount: 3,
        randomSeed: 7700 + i * 29,
      ));
      if (res == null) continue;
      for (final cl in res.caseData.clues) {
        expect(cl.text.contains(' a el '), isFalse, reason: cl.text);
        expect(cl.text.contains(' de el '), isFalse, reason: cl.text);
        expect(cl.text.contains('el Sala '), isFalse, reason: cl.text);
        expect(cl.text.contains('el Galería'), isFalse, reason: cl.text);
        expect(cl.text.contains('el Palcos'), isFalse, reason: cl.text);
        expect(cl.text.contains('el Camerinos'), isFalse, reason: cl.text);
        expect(cl.text.contains('la Salón'), isFalse, reason: cl.text);
        expect(cl.text.contains(', estaba '), isFalse, reason: cl.text);
        expect(cl.text.contains(', no estaba '), isFalse, reason: cl.text);
      }
    }
  });
}
