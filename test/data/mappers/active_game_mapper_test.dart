import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/local/mappers/active_game_mapper.dart';
import 'package:nexus_mortis/data/local/models/active_game_entity.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/models/cell_snapshot.dart';

void main() {
  group('ActiveGameMapper', () {
    test('toEntity y toDomain conservan celdas, métricas, pistas revisadas y herramienta activa (v2)', () {
      final domain = ActiveGameState(
        caseId: 'case_007',
        cells: const [
          CellSnapshot(
            row: 0,
            col: 1,
            candidateIds: ['suspect_juan', 'suspect_ana'],
            confirmedSuspectId: null,
            eliminated: true,
            autoEliminationSources: ['suspect_pedro'],
          ),
        ],
        savedAt: DateTime(2026, 5, 1, 10, 30),
        mistakes: 2,
        hintsUsed: 1,
        elapsedSeconds: 185,
        reviewedClueIds: const ['clue_1', 'rule_global'],
        purchasedHints: const ['Juan estaba junto al Escritorio.'],
        selectedSuspectId: 'suspect_ana',
        activeToolName: 'eliminate',
        sessionStatusName: 'playing',
      );

      final entity = ActiveGameMapper.toEntity(domain);
      final restored = ActiveGameMapper.toDomain(entity);

      expect(restored.caseId, 'case_007');
      expect(restored.cells.length, 1);
      expect(restored.cells.first.eliminated, isTrue);
      expect(restored.cells.first.candidateIds, ['suspect_juan', 'suspect_ana']);
      expect(restored.mistakes, 2);
      expect(restored.hintsUsed, 1);
      expect(restored.elapsedSeconds, 185);
      expect(restored.reviewedClueIds, ['clue_1', 'rule_global']);
      expect(restored.purchasedHints, ['Juan estaba junto al Escritorio.']);
      expect(restored.selectedSuspectId, 'suspect_ana');
      expect(restored.activeToolName, 'eliminate');
      expect(restored.sessionStatusName, 'playing');
    });

    test('toDomain mantiene compatibilidad retroactiva con snapshots v1 (List cruda)', () {
      final legacyEntity = ActiveGameEntity()
        ..id = 0
        ..caseId = 'case_001'
        ..stateJson = jsonEncode([
          {
            'row': 1,
            'col': 2,
            'candidateIds': ['victim'],
            'confirmedSuspectId': 'victim',
            'eliminated': false,
            'autoEliminationSources': <String>[],
          }
        ])
        ..savedAt = DateTime(2025, 12, 1);

      final restored = ActiveGameMapper.toDomain(legacyEntity);

      expect(restored.caseId, 'case_001');
      expect(restored.cells.length, 1);
      expect(restored.cells.first.confirmedSuspectId, 'victim');
      expect(restored.mistakes, 0);
      expect(restored.hintsUsed, 0);
      expect(restored.elapsedSeconds, 0);
      expect(restored.reviewedClueIds, isEmpty);
    });

    test('toDomain lanza excepción controlada ante JSON inválido para que el repo limpie', () {
      final corruptEntity = ActiveGameEntity()
        ..id = 0
        ..caseId = 'case_corrupt'
        ..stateJson = '42'
        ..savedAt = DateTime.now();

      expect(
        () => ActiveGameMapper.toDomain(corruptEntity),
        throwsFormatException,
      );
    });
  });
}
