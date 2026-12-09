import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  group('CaseCampaignService — Generación cooperativa Web sin pérdida de determinismo', () {
    test(
      'generateSingleLevelCooperative mantiene el resultado determinista exacto previo a la optimización y unicidad en niveles 0..40',
      () async {
        final validator = CaseIntegrityValidator();
        final solver = PuzzleSolver();

        // Huellas deterministas exactas medidas antes de la optimización del Bloque D
        final samples = [
          (
            levelIndex: 0,
            baseSeed: 1045231,
            expectedSeed: 1045231,
            expectedScore: 30,
            expectedKiller: 'suspect_lucia',
            expectedClues: 3,
            expectedSignature:
                'CD=2|DEP=1|CARDS=D1:I1:[immediatelyNorthOf:O],D2:I2:[inZone:Z+sameRow:O]|ATOMS=immediatelyNorthOf:O,inZone:Z,sameRow:O|STRAT=combinatorialGlobal,constraintIntersection,deductionChain,directSpatial,geometricRestriction,mixedStrategy|RULES=singleOccupantZone',
          ),
          (
            levelIndex: 12,
            baseSeed: 2345678,
            expectedSeed: 2345678,
            expectedScore: 46,
            expectedKiller: 'suspect_pedro',
            expectedClues: 4,
            expectedSignature:
                'CD=2|DEP=1|CARDS=D1:I1:[below:O+leftOf:O],D1:I1:[eastColOf:O+rightOf:O],D2:I2:[adjacentTo:O+differentColumn:O]|ATOMS=adjacentTo:O,below:O,differentColumn:O,eastColOf:O,leftOf:O,rightOf:O|STRAT=combinatorialGlobal,constraintIntersection,deductionChain,exclusionDeduction,mixedStrategy|RULES=crimeSceneHasObject',
          ),
          (
            levelIndex: 25,
            baseSeed: 3456789,
            expectedSeed: 3456789,
            expectedScore: 51,
            expectedKiller: 'suspect_lucia',
            expectedClues: 4,
            expectedSignature:
                'CD=2|DEP=1|CARDS=D1:I1:[inZone:Z+southRowOf:O],D1:I1:[leftOf:O+notInZone:Z],D2:I2:[diagonallyAdjacentTo:O+northRowOf:S1]|ATOMS=diagonallyAdjacentTo:O,inZone:Z,leftOf:O,northRowOf:S1,notInZone:Z,southRowOf:O|STRAT=combinatorialGlobal,constraintIntersection,deductionChain,exclusionDeduction,mixedStrategy,suspectRelation|RULES=singleOccupantZone',
          ),
          (
            levelIndex: 40,
            baseSeed: 4567891,
            expectedSeed: 4567891,
            expectedScore: 55,
            expectedKiller: 'suspect_carlos',
            expectedClues: 5,
            expectedSignature:
                'CD=2|DEP=0|CARDS=D1:I1:[above:O+leftOf:O],D1:I1:[leftOf:O+sameColumn:O],D1:I1:[leftOf:O],D2:I1:[diagonallyAdjacentTo:O+northRowOf:S1]|ATOMS=above:O,diagonallyAdjacentTo:O,leftOf:O,leftOf:O,leftOf:O,northRowOf:S1,sameColumn:O|STRAT=combinatorialGlobal,constraintIntersection,directSpatial,mixedStrategy,suspectRelation|RULES=crimeSceneHasNoObject',
          ),
        ];

        for (final sample in samples) {
          final lastCaseId = sample.levelIndex > 0
              ? 'case_${sample.levelIndex.toString().padLeft(3, '0')}'
              : null;

          final syncOutcome = generateSingleLevelSync(
            levelIndex: sample.levelIndex,
            baseSeed: sample.baseSeed,
            lastCaseId: lastCaseId,
            lastScore: null,
            recentSignatures: const [],
          );

          final coopOutcome = await generateSingleLevelCooperative(
            levelIndex: sample.levelIndex,
            baseSeed: sample.baseSeed,
            lastCaseId: lastCaseId,
            lastScore: null,
            recentSignatures: const [],
            yieldBudgetMs: 0, // Forzar yield cooperativo tras cada intento
          );

          // Comparación exacta contra huella previa a la optimización
          expect(coopOutcome.winningSeed, equals(sample.expectedSeed));
          expect(coopOutcome.winningScore, equals(sample.expectedScore));
          expect(coopOutcome.validCase.killerId, equals(sample.expectedKiller));
          expect(coopOutcome.validCase.clues.length, equals(sample.expectedClues));
          expect(coopOutcome.winningSignature, equals(sample.expectedSignature));

          // Equivalencia 100% entre ruta cooperativa y síncrona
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

          // Unicidad y calidad intactas
          expect(validator.validateDetailed(coopOutcome.validCase).isValid, isTrue);
          expect(
            solver.solve(coopOutcome.validCase, maxSolutions: 2).solutionCount,
            equals(1),
          );
        }
      },
    );

    test('ventana de continuidad matemáticamente imposible falla rápido con CaseGenerationException', () async {
      final sw = Stopwatch()..start();
      await expectLater(
        generateSingleLevelCooperative(
          levelIndex: 40,
          baseSeed: 7654321,
          lastCaseId: 'case_040',
          lastScore: 10,
          recentSignatures: const [],
          yieldBudgetMs: 0,
        ),
        throwsA(
          isA<CaseGenerationException>()
              .having(
                (e) => e.reason,
                'reason',
                CaseGenerationFailureReason.progressionJumpTooLarge,
              )
              .having((e) => e.attemptsUsed, 'attemptsUsed', 0),
        ),
      );
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('generateSingleLevelCooperative cede turnos al event loop permitiendo ejecutar micro-tareas concurrentes sin bloquear', () async {
      int eventLoopTicks = 0;
      final timer = Timer.periodic(Duration.zero, (_) => eventLoopTicks++);
      addTearDown(timer.cancel);

      // En nivel 12 (5x4, política 33..51, maxDelta=8), lastScore=26 produce
      // intersección válida estrecha [33..34] que requiere decenas de intentos
      // reales cediendo el event loop hasta encontrar un caso válido (~43 intentos).
      final outcome = await generateSingleLevelCooperative(
        levelIndex: 12,
        baseSeed: 7654321,
        lastCaseId: 'case_012',
        lastScore: 26,
        recentSignatures: const [],
        yieldBudgetMs: 0,
      );

      timer.cancel();
      expect(outcome.winningScore, inInclusiveRange(33, 34));
      expect(CaseIntegrityValidator().validateDetailed(outcome.validCase).isValid, isTrue);
      expect(eventLoopTicks, greaterThan(10));
    });
  });
}
