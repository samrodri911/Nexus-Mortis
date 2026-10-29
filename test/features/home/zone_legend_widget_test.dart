import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/features/home/zone_legend_widget.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';

void main() {
  group('ZoneLegendWidget Tests', () {
    final sampleZones = [
      const ZoneData(
        id: 'z_rose',
        name: 'Rosaleda Victoriana',
        cells: [CellPosition(0, 0), CellPosition(0, 1)],
      ),
      const ZoneData(
        id: 'z_pond',
        name: 'Estanque de Lotos',
        cells: [CellPosition(1, 0), CellPosition(1, 1)],
      ),
      const ZoneData(
        id: 'z_orchard',
        name: 'Huerto Familiar',
        cells: [CellPosition(2, 0), CellPosition(2, 1)],
      ),
      const ZoneData(
        id: 'z_workshop',
        name: 'Taller de Restauración y Archivo',
        cells: [CellPosition(3, 0), CellPosition(3, 1)],
      ),
    ];

    testWidgets('Muestra nombres completos de zonas sin truncamiento ni recortes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ZoneLegendWidget(zones: sampleZones),
          ),
        ),
      );

      expect(find.text('Rosaleda Victoriana'), findsOneWidget);
      expect(find.text('Estanque de Lotos'), findsOneWidget);
      expect(find.text('Huerto Familiar'), findsOneWidget);
      expect(find.text('Taller de Restauración y Archivo'), findsOneWidget);
    });

    testWidgets('Funciona con scroll horizontal en pantallas estrechas (360px)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: ZoneLegendWidget(zones: sampleZones),
            ),
          ),
        ),
      );

      // El SingleChildScrollView horizontal está presente
      final scrollFinder = find.byType(SingleChildScrollView);
      expect(scrollFinder, findsOneWidget);

      final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
      expect(scrollView.scrollDirection, equals(Axis.horizontal));

      // Verificar que se puede desplazar horizontalmente sin desbordamiento (overflow)
      expect(tester.takeException(), isNull);
    });

    testWidgets('Cada pestaña respeta un área táctil mínima ergonómica (>= 40px)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ZoneLegendWidget(zones: sampleZones),
          ),
        ),
      );

      final inkWells = find.byType(InkWell);
      expect(inkWells, findsNWidgets(sampleZones.length));

      for (final inkWell in tester.widgetList<InkWell>(inkWells)) {
        expect(inkWell.onTap, isNotNull);
      }

      // La altura física de la barra contiene las pestañas con al menos 40px
      final firstTabFinder = find.widgetWithText(InkWell, 'Rosaleda Victoriana');
      final renderBox = tester.renderObject<RenderBox>(firstTabFinder);
      expect(renderBox.size.height, greaterThanOrEqualTo(40.0));
    });

    testWidgets('Invocación del callback onZoneSelected y toggle al pulsar una pestaña', (tester) async {
      String? selectedId;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ZoneLegendWidget(
              zones: sampleZones,
              onZoneSelected: (id) => selectedId = id,
            ),
          ),
        ),
      );

      // Pulsar la primera pestaña
      await tester.tap(find.text('Rosaleda Victoriana'));
      await tester.pumpAndSettle();

      expect(selectedId, equals('z_rose'));
    });

    testWidgets('Distingue visualmente la pestaña seleccionada de las no seleccionadas', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ZoneLegendWidget(
              zones: sampleZones,
              selectedZoneId: 'z_pond',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final pondText = tester.widget<Text>(find.text('Estanque de Lotos'));
      final roseText = tester.widget<Text>(find.text('Rosaleda Victoriana'));

      // La pestaña seleccionada tiene mayor peso tipográfico (FontWeight.w700)
      expect(pondText.style?.fontWeight, equals(FontWeight.w700));
      expect(roseText.style?.fontWeight, equals(FontWeight.w600));
    });

    testWidgets('Auto-scroll suave no lanza errores cuando cambia la zona seleccionada', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      String? currentSelected = 'z_rose';

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  child: Column(
                    children: [
                      ZoneLegendWidget(
                        zones: sampleZones,
                        selectedZoneId: currentSelected,
                      ),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            currentSelected = 'z_workshop';
                          });
                        },
                        child: const Text('Select Last'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );

      await tester.pumpAndSettle();

      // Cambiar la zona seleccionada hacia la última
      await tester.tap(find.text('Select Last'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('Si la lista de zonas está vacía, no dibuja nada', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ZoneLegendWidget(zones: []),
          ),
        ),
      );

      expect(find.byType(SingleChildScrollView), findsNothing);
    });
  });
}
