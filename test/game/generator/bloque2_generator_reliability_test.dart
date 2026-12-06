import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/in_memory_campaign_case_repository.dart';
import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/difficulty/models/level_policy.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';
import 'package:nexus_mortis/game/generator/models/case_generation_exception.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/progression/models/case_progress.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/services/case_identity_factory.dart';
import 'package:nexus_mortis/game/puzzles/sources/generated_case_source.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  group('Bloque 2 — Confiabilidad, Unicidad, Independencia y Diversidad del Generador', () {
    late PuzzleSolver solver;
    late HumanDeductionReplay replay;
    late DifficultyAnalyzer analyzer;
    late CaseIntegrityValidator validator;
    late PuzzleGenerator generator;

    setUp(() {
      solver = PuzzleSolver();
      replay = const HumanDeductionReplay();
      analyzer = DifficultyAnalyzer(solver);
      validator = CaseIntegrityValidator(solver: solver, simulator: replay);
      generator = PuzzleGenerator(solver: solver, analyzer: analyzer);
    });

    test(
      'PuzzleSolver y HumanDeductionReplay son estrictamente independientes del GroundTruth (solution y killerId)',
      () {
        final configs = [
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 3,
            objectCount: 2,
            targetDifficulty: DifficultyLevel.easy,
            randomSeed: 701,
            maxAttempts: 30,
          ),
          const GeneratorConfig(
            rows: 5,
            columns: 4,
            suspectCount: 4,
            objectCount: 3,
            targetDifficulty: DifficultyLevel.medium,
            randomSeed: 702,
            maxAttempts: 40,
          ),
          const GeneratorConfig(
            rows: 6,
            columns: 5,
            suspectCount: 5,
            objectCount: 4,
            targetDifficulty: DifficultyLevel.hard,
            randomSeed: 703,
            maxAttempts: 50,
          ),
        ];

        for (final config in configs) {
          final original = generator.generateOrThrow(config).caseData;
          final wrongKillerId = original.suspects
              .firstWhere((s) => s.id != original.killerId && s.id != original.victimId)
              .id;

          final blinded = original.copyWith(
            killerId: wrongKillerId,
            solution: const SolutionData(suspectPositions: {}),
          );

          final solverResult = solver.solve(blinded, maxSolutions: 2);
          expect(solverResult.solutionCount, equals(1));
          expect(
            solverResult.solutions.first.suspectPositions,
            equals(original.solution.suspectPositions),
          );

          final replayResult = replay.simulate(blinded, blinded.clues);
          expect(replayResult.solved, isTrue);
          expect(replayResult.requiresGuessing, isFalse);
          expect(
            replayResult.finalPositions,
            equals(original.solution.suspectPositions),
          );
          expect(replayResult.killerDeductionUnique, isTrue);
          expect(replayResult.deducedKillerId, equals(original.killerId));
        }
      },
    );

    test(
      'Elimina fallbacks silenciosos por defecto y clasifica errores de configuración o rango inalcanzable',
      () {
        expect(
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 3,
            objectCount: 2,
          ).allowFallback,
          isFalse,
        );

        final invalidConfigs = [
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 1,
            objectCount: 2,
          ),
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 5,
            objectCount: 2,
          ),
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 3,
            objectCount: 2,
            minDifficultyScore: 70,
            maxDifficultyScore: 50,
          ),
        ];

        for (final invalid in invalidConfigs) {
          expect(generator.generate(invalid), isNull);
          expect(
            () => generator.generateOrThrow(invalid),
            throwsA(
              isA<CaseGenerationException>().having(
                (e) => e.reason,
                'reason',
                CaseGenerationFailureReason.invalidConfiguration,
              ),
            ),
          );
        }

        const impossibleTarget = GeneratorConfig(
          rows: 5,
          columns: 4,
          suspectCount: 4,
          objectCount: 3,
          targetDifficulty: DifficultyLevel.easy,
          minDifficultyScore: 10,
          maxDifficultyScore: 14,
          randomSeed: 202,
          maxAttempts: 10,
        );

        expect(generator.generate(impossibleTarget), isNull);
        expect(
          () => generator.generateOrThrow(impossibleTarget),
          throwsA(
            isA<CaseGenerationException>()
                .having(
                  (e) => e.reason,
                  'reason',
                  CaseGenerationFailureReason.difficultyOutOfRange,
                )
                .having((e) => e.attemptsUsed, 'attemptsUsed', 10)
                .having((e) => e.rejectionCounts.containsKey('difficulty_mismatch'), 'hasDifficultyMismatch', isTrue),
          ),
        );

        final source = GeneratedCaseSource(puzzleGenerator: generator);
        expect(
          () => source.generateNew(
            impossibleTarget,
            const CaseIdentityFactory(),
          ),
          throwsA(
            isA<CaseGenerationException>().having(
              (e) => e.reason,
              'reason',
              CaseGenerationFailureReason.difficultyOutOfRange,
            ),
          ),
        );

        expect(
          CaseGenerationException.classifyFromRejections(const {'solution_failed': 3}),
          CaseGenerationFailureReason.solutionPlacementFailed,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {'chain_failed': 4}),
          CaseGenerationFailureReason.deductionChainFailed,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {'non_unique': 2}),
          CaseGenerationFailureReason.nonUniqueSolution,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {'similarity_too_high': 5}),
          CaseGenerationFailureReason.insufficientDiversity,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {'progression_jump_too_large': 2}),
          CaseGenerationFailureReason.progressionJumpTooLarge,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {
            'campaign_case_requires_exact_one_global_rule': 2,
          }),
          CaseGenerationFailureReason.globalRuleRequirementFailed,
        );
        expect(
          CaseGenerationException.classifyFromRejections(const {}),
          CaseGenerationFailureReason.attemptsExhausted,
        );
      },
    );

    test('LevelPolicy y DifficultyAnalyzer comparten exactamente la misma clasificación para niveles 0..100', () {
      for (int level = 0; level <= 100; level++) {
        final policy = LevelPolicy.forLevel(level);
        expect(
          policy.targetDifficulty,
          equals(DifficultyAnalyzer.levelForScore(policy.targetDifficultyScore)),
          reason: 'Desfase en nivel $level (score objetivo ${policy.targetDifficultyScore})',
        );
        expect(policy.suspectCount, lessThanOrEqualTo(policy.rows));
        expect(policy.suspectCount, lessThanOrEqualTo(policy.columns));
        expect(
          policy.suspectCount + policy.objectCount,
          lessThan(policy.rows * policy.columns),
        );
        expect(policy.minDifficultyScore, lessThanOrEqualTo(policy.targetDifficultyScore));
        expect(policy.maxDifficultyScore, greaterThanOrEqualTo(policy.targetDifficultyScore));
      }
    });

    test(
      'Prueba masiva (campaña 0..29 + niveles altos + perfiles): 100% únicos, válidos, en rango y diversos',
      () async {
        final repo = InMemoryCampaignCaseRepository();
        final campaignService = CaseCampaignService(
          campaignCaseRepository: repo,
          puzzleGenerator: generator,
          validator: validator,
          analyzer: analyzer,
          replay: replay,
        );

        // Generar 30 niveles consecutivos (Niveles 0..29) sin fallbacks
        for (int batch = 0; batch < 3; batch++) {
          final current = await campaignService.getAvailableCases();
          final completed = {
            for (final c in current)
              c.id: CaseProgress(caseId: c.id, completed: true, starsEarned: 3),
          };
          await campaignService.ensureBatchAvailable(
            PlayerProgress(coins: 0, totalStars: 0, completedCases: completed),
          );
        }

        final campaignCases = await campaignService.getAvailableCases();
        expect(campaignCases.length, equals(30));

        final observedThemes = <ZoneTheme>{};
        final observedStrategies = <ReasoningStrategy>{};
        final signatures = <String>[];

        for (int i = 0; i < campaignCases.length; i++) {
          final c = campaignCases[i];
          final policy = LevelPolicy.forLevel(i);

          final val = validator.validateDetailed(c);
          expect(val.isValid, isTrue, reason: 'Nivel $i inválido: ${val.details}');

          final solveRes = solver.solve(c, maxSolutions: 2);
          expect(solveRes.solutionCount, equals(1), reason: 'Nivel $i sin unicidad');
          expect(solveRes.solutions.first.suspectPositions, equals(c.solution.suspectPositions));

          final analysis = analyzer.analyze(c, solverResult: solveRes);
          expect(
            analysis.difficultyScore,
            inInclusiveRange(policy.minDifficultyScore, policy.maxDifficultyScore),
            reason:
                'Nivel $i fuera de ventana [${policy.minDifficultyScore}..${policy.maxDifficultyScore}]: ${analysis.difficultyScore}',
          );

          if (c.zoneTheme != null) observedThemes.add(c.zoneTheme!);
          observedStrategies.addAll(analysis.requiredStrategies);
          signatures.add(analysis.structuralSignature);
        }

        // Niveles altos específicos (40, 50, 65, 85) sin fallback
        for (final highLevel in [40, 50, 65, 85]) {
          final policy = LevelPolicy.forLevel(highLevel);
          CaseData? generatedHigh;
          for (int attempt = 0; attempt < 40; attempt++) {
            final res = generator.generate(
              GeneratorConfig(
                rows: policy.rows,
                columns: policy.columns,
                suspectCount: policy.suspectCount,
                objectCount: policy.objectCount,
                targetDifficulty: policy.targetDifficulty,
                minDifficultyScore: policy.minDifficultyScore,
                maxDifficultyScore: policy.maxDifficultyScore,
                randomSeed: 910000 + highLevel * 97 + attempt * 13,
                maxAttempts: 8,
              ),
            );
            if (res != null && validator.validateDetailed(res.caseData).isValid) {
              generatedHigh = res.caseData;
              if (generatedHigh.zoneTheme != null) {
                observedThemes.add(generatedHigh.zoneTheme!);
              }
              observedStrategies.addAll(res.analysis.requiredStrategies);
              signatures.add(res.analysis.structuralSignature);
              break;
            }
          }
          expect(
            generatedHigh,
            isNotNull,
            reason: 'Nivel alto $highLevel debe generar un caso válido dentro de su ventana sin fallback',
          );
        }

        // Perfiles directos representativos (Easy, Medium, Hard, Expert)
        final directProfiles = [
          const GeneratorConfig(
            rows: 4,
            columns: 4,
            suspectCount: 3,
            objectCount: 2,
            targetDifficulty: DifficultyLevel.easy,
            randomSeed: 101,
            maxAttempts: 25,
          ),
          const GeneratorConfig(
            rows: 5,
            columns: 4,
            suspectCount: 4,
            objectCount: 3,
            targetDifficulty: DifficultyLevel.medium,
            randomSeed: 202,
            maxAttempts: 30,
          ),
          const GeneratorConfig(
            rows: 6,
            columns: 5,
            suspectCount: 5,
            objectCount: 4,
            targetDifficulty: DifficultyLevel.hard,
            randomSeed: 303,
            maxAttempts: 40,
          ),
          const GeneratorConfig(
            rows: 6,
            columns: 6,
            suspectCount: 5,
            objectCount: 4,
            targetDifficulty: DifficultyLevel.expert,
            randomSeed: 404,
            maxAttempts: 50,
          ),
        ];

        for (final cfg in directProfiles) {
          final res = generator.generateOrThrow(cfg);
          expect(res.isFallback, isFalse);
          expect(validator.validateDetailed(res.caseData).isValid, isTrue);
          if (res.caseData.zoneTheme != null) {
            observedThemes.add(res.caseData.zoneTheme!);
          }
          observedStrategies.addAll(res.analysis.requiredStrategies);
          signatures.add(res.analysis.structuralSignature);
        }

        final uniqueRatio = signatures.toSet().length / signatures.length;
        expect(observedThemes.length, greaterThanOrEqualTo(3));
        expect(observedStrategies.length, greaterThanOrEqualTo(4));
        expect(uniqueRatio, greaterThanOrEqualTo(0.70));
      },
    );
  });
}
