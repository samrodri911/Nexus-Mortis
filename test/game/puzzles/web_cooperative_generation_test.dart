import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';

void main() {
  group('CaseCampaignService — Generación cooperativa Web sin pérdida de determinismo', () {
    test('generateSingleLevelCooperative produce exactamente el mismo resultado que generateSingleLevelSync', () async {
      final validator = CaseIntegrityValidator();
      final samples = [
        (levelIndex: 0, baseSeed: 1045231),
        (levelIndex: 12, baseSeed: 2345678),
        (levelIndex: 25, baseSeed: 3456789),
        (levelIndex: 40, baseSeed: 4567891),
      ];

      for (final sample in samples) {
        final syncOutcome = generateSingleLevelSync(
          levelIndex: sample.levelIndex,
          baseSeed: sample.baseSeed,
          lastCaseId: sample.levelIndex > 0 ? 'case_${sample.levelIndex.toString().padLeft(3, '0')}' : null,
          lastScore: null,
          recentSignatures: const [],
        );

        final coopOutcome = await generateSingleLevelCooperative(
          levelIndex: sample.levelIndex,
          baseSeed: sample.baseSeed,
          lastCaseId: sample.levelIndex > 0 ? 'case_${sample.levelIndex.toString().padLeft(3, '0')}' : null,
          lastScore: null,
          recentSignatures: const [],
          yieldBudgetMs: 0, // Forzar yield cooperativo tras cada intento fallido
        );

        expect(coopOutcome.winningSeed, equals(syncOutcome.winningSeed));
        expect(coopOutcome.winningScore, equals(syncOutcome.winningScore));
        expect(coopOutcome.winningSignature, equals(syncOutcome.winningSignature));
        expect(coopOutcome.validCase.id, equals(syncOutcome.validCase.id));
        expect(coopOutcome.validCase.title, equals(syncOutcome.validCase.title));
        expect(coopOutcome.validCase.difficulty, equals(syncOutcome.validCase.difficulty));
        expect(coopOutcome.validCase.zoneTheme, equals(syncOutcome.validCase.zoneTheme));
        expect(coopOutcome.validCase.victimId, equals(syncOutcome.validCase.victimId));
        expect(coopOutcome.validCase.killerId, equals(syncOutcome.validCase.killerId));
        expect(
          coopOutcome.validCase.clues.map((c) => c.text).toList(),
          equals(syncOutcome.validCase.clues.map((c) => c.text).toList()),
        );
        expect(
          coopOutcome.validCase.solution.suspectPositions,
          equals(syncOutcome.validCase.solution.suspectPositions),
        );
        expect(validator.validateDetailed(coopOutcome.validCase).isValid, isTrue);
      }
    });

    test('generateSingleLevelCooperative cede turnos al event loop permitiendo ejecutar micro-tareas concurrentes', () async {
      int eventLoopTicks = 0;
      final timer = Timer.periodic(Duration.zero, (_) => eventLoopTicks++);
      addTearDown(timer.cancel);

      // lastScore: 10 fuerza múltiples iteraciones rechazadas por delta y múltiples yields cooperativos
      await expectLater(
        generateSingleLevelCooperative(
          levelIndex: 40,
          baseSeed: 7654321,
          lastCaseId: 'case_040',
          lastScore: 10,
          recentSignatures: const [],
          yieldBudgetMs: 0,
        ),
        throwsA(isA<CaseGenerationException>()),
      );

      timer.cancel();
      expect(eventLoopTicks, greaterThan(10));
    });
  });
}
