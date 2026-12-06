import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/object_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/level_policy.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/nexus_game.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/models/board_rule_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/placed_object_data.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  group('C.2 — Solver sin killerId, Dificultad Alta, SpatialClueData y Fin del Oráculo', () {
    test('PuzzleSolver no oculta soluciones con otro acompañante cuando killerId es indistinguible', () {
      const s1 = SuspectData(id: 's1', name: 'Carlos');
      const s2 = SuspectData(id: 's2', name: 'Ana');
      const v = SuspectData(id: 'victim', name: 'Víctima');

      // z1: (0,0), (1,1), (0,2)  |  z2: (2,0), (2,1), (2,2), (0,1), (1,0), (1,2)
      final caseSymmetric = CaseData(
        id: 'sym_case',
        title: 'Simétrico',
        description: '',
        difficulty: PuzzleDifficulty.easy,
        boardRows: 3,
        boardColumns: 3,
        suspects: const [s1, s2, v],
        victimId: 'victim',
        killerId: 's1',
        zones: const [
          ZoneData(id: 'z_crime', name: 'Sala', cells: [
            CellPosition(0, 0),
            CellPosition(0, 1),
            CellPosition(1, 0),
            CellPosition(1, 1),
          ]),
          ZoneData(id: 'z_other', name: 'Pasillo', cells: [
            CellPosition(0, 2),
            CellPosition(1, 2),
            CellPosition(2, 0),
            CellPosition(2, 1),
            CellPosition(2, 2),
          ]),
        ],
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'o1', name: 'Mesa'),
            position: CellPosition(1, 2),
          ),
        ],
        clues: const [
          // Víctima fija en (0,0) -> Sala
          SpatialClueData(
            id: 'c_v',
            text: '',
            suspectId: 'victim',
            constraints: [
              SpatialConstraint(targetId: 'z_crime', relation: SpatialRelation.inZone),
            ],
          ),
          // Ambos sospechosos restringidos por pista simétrica que permite a cualquiera acompañar
          SpatialClueData(
            id: 'c_s1',
            text: '',
            suspectId: 's1',
            constraints: [
              SpatialConstraint(targetId: 'o1', relation: SpatialRelation.differentRow),
            ],
          ),
        ],
        globalRules: const [
          BoardRuleData(
            id: 'r1',
            type: BoardRuleType.crimeSceneHasNoObject,
            text: '',
          ),
        ],
        solution: const SolutionData(suspectPositions: {
          'victim': CellPosition(0, 0),
          's1': CellPosition(1, 1),
          's2': CellPosition(2, 2),
        }),
      );

      final result = PuzzleSolver().solve(caseSymmetric, maxSolutions: 5);
      // Debe encontrar soluciones tanto con s1 en Sala como con s2 en Sala -> ambiguo
      expect(result.isAmbiguous, isTrue);
      final companions = result.solutions.map((sol) {
        return sol.suspectPositions.entries
            .firstWhere((e) =>
                e.key != 'victim' &&
                caseSymmetric.zones[0].cells.contains(e.value))
            .key;
      }).toSet();
      expect(companions, containsAll(['s1', 's2']));
    });

    test('SpatialClueData.== y hashCode distinguen tarjetas con distintas constraints', () {
      const a = SpatialClueData(
        id: 'clue_s1',
        text: '',
        suspectId: 's1',
        constraints: [
          SpatialConstraint(targetId: 'obj_1', relation: SpatialRelation.inZone),
        ],
      );
      const b = SpatialClueData(
        id: 'clue_s1',
        text: '',
        suspectId: 's1',
        constraints: [
          SpatialConstraint(targetId: 'obj_2', relation: SpatialRelation.notInZone),
        ],
      );

      expect(a == b, isFalse);
      expect(a.hashCode == b.hashCode, isFalse);
    });

    test('LevelPolicy y DifficultyAnalyzer convergen dentro de ventana en niveles 50, 65, 85 y 100', () {
      final solver = PuzzleSolver();
      final analyzer = DifficultyAnalyzer(solver);
      const replay = HumanDeductionReplay();
      final validator = CaseIntegrityValidator(solver: solver, simulator: replay);
      final generator = PuzzleGenerator(solver: solver, analyzer: analyzer);

      for (final levelIndex in [50, 65, 85, 100]) {
        final policy = LevelPolicy.forLevel(levelIndex);
        bool generatedWithinPolicy = false;

        for (int attempt = 0; attempt < 60; attempt++) {
          final res = generator.generate(GeneratorConfig(
            rows: policy.rows,
            columns: policy.columns,
            suspectCount: policy.suspectCount,
            objectCount: policy.objectCount,
            targetDifficulty: policy.targetDifficulty,
            minDifficultyScore: policy.minDifficultyScore,
            maxDifficultyScore: policy.maxDifficultyScore,
            randomSeed: 500000 + levelIndex * 131 + attempt * 17,
            maxAttempts: 6,
          ));
          if (res == null) continue;
          final c = res.caseData;
          if (!validator.validateDetailed(c).isValid) continue;
          final sim = replay.simulate(c, c.clues);
          final score = analyzer.calculateScore(c, simResult: sim);
          if (score >= policy.minDifficultyScore && score <= policy.maxDifficultyScore) {
            generatedWithinPolicy = true;
            break;
          }
        }

        expect(
          generatedWithinPolicy,
          isTrue,
          reason:
              'Nivel $levelIndex debe generar caso válido dentro de [${policy.minDifficultyScore}..${policy.maxDifficultyScore}] sin fallback imposible',
        );
      }
    });

    test('NexusGame.isBoardReadyToSubmit no actúa como oráculo de solución con marcas Posible ni con confirmaciones falsas', () {
      final game = NexusGame(caseData: demoCase001);
      final freeCells = <CellPosition>[];
      for (int r = 0; r < demoCase001.boardRows; r++) {
        for (int c = 0; c < demoCase001.boardColumns; c++) {
          if (!game.boardController.cells[r][c].isBlocked) {
            freeCells.add(CellPosition(r, c));
          }
        }
      }

      // 1. Marcar candidatos únicos en las posiciones exactas de la solución SIN confirmar
      for (final suspect in demoCase001.suspects) {
        final pos = demoCase001.solution.suspectPositions[suspect.id]!;
        game.boardController.selectSuspect(suspect);
        game.boardController.toggleMark(pos.row, pos.col);
      }
      expect(game.isBoardReadyToSubmit.value, isFalse);

      // 2. Confirmar a todos los sospechosos en posiciones INCORRECTAS -> sigue habilitando el envío neutralmente
      // Limpiar candidatos manuales previos primero
      for (final suspect in demoCase001.suspects) {
        final pos = demoCase001.solution.suspectPositions[suspect.id]!;
        game.boardController.selectSuspect(suspect);
        game.boardController.toggleMark(pos.row, pos.col);
      }

      int idx = 0;
      for (final suspect in demoCase001.suspects) {
        final truePos = demoCase001.solution.suspectPositions[suspect.id]!;
        final wrongPos = freeCells.firstWhere(
          (p) =>
              p != truePos &&
              game.boardController.cells[p.row][p.col].confirmedSuspectId ==
                  null &&
              game.boardController.cells[p.row][p.col].annotation.name !=
                  'eliminated',
        );
        game.boardController.selectSuspect(suspect);
        game.boardController.toggleMark(wrongPos.row, wrongPos.col);
        expect(game.boardController.confirmSelectedSuspect(), isTrue);
        idx++;
      }
      expect(idx, demoCase001.suspects.length);
      expect(game.isBoardReadyToSubmit.value, isTrue);

      // Al validar explícitamente con onlyConfirmed: true detecta contradicción
      final explicitCheck = game.validationService.validateBoard(
        game.boardController.exportPlayerState(onlyConfirmed: true),
      );
      expect(explicitCheck.status.name, 'invalid');
    });
  });
}
