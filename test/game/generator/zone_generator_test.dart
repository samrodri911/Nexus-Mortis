import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/generator/services/zone_generator.dart';

void main() {
  test('ZoneGenerator fusiona huérfanos y garantiza >= 2 celdas por zona en 4x4..6x6', () {
    final configs = [
      (rows: 4, cols: 4, zones: 4),
      (rows: 5, cols: 5, zones: 5),
      (rows: 6, cols: 6, zones: 5),
    ];

    for (final cfg in configs) {
      for (int seed = 0; seed < 40; seed++) {
        final zones = ZoneGenerator.generateZones(
          cfg.rows,
          cfg.cols,
          cfg.zones,
          Random(seed),
        );
        expect(zones.isNotEmpty, isTrue);
        int totalCells = 0;
        for (final z in zones) {
          expect(
            z.cells.length,
            greaterThanOrEqualTo(2),
            reason: 'Board ${cfg.rows}x${cfg.cols} seed=$seed zona=${z.id}',
          );
          totalCells += z.cells.length;
        }
        expect(totalCells, equals(cfg.rows * cfg.cols));
      }
    }
  });
}
