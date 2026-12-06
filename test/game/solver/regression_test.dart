import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  group('Mathematical Regression - Killer and Victim rules', () {
    late PuzzleSolver solver;

    setUp(() {
      solver = PuzzleSolver();
    });

    test('Asesino y víctima en ZONAS DISTINTAS genera 0 soluciones (Imposible)', () {
      final caseDataNoClues = CaseData(
        id: 'test_1',
        title: 'Test',
        description: 'Test',
        difficulty: PuzzleDifficulty.easy,
        boardRows: 2,
        boardColumns: 2,
        suspects: const [
          SuspectData(id: 'victim', name: 'Victim'),
          SuspectData(id: 'killer', name: 'Killer'),
        ],
        victimId: 'victim',
        killerId: 'killer',
        zones: const [
          ZoneData(id: 'z1', name: 'Z1', cells: [CellPosition(0, 0)]),
          ZoneData(id: 'z2', name: 'Z2', cells: [CellPosition(0, 1)]),
          ZoneData(id: 'z3', name: 'Z3', cells: [CellPosition(1, 0)]),
          ZoneData(id: 'z4', name: 'Z4', cells: [CellPosition(1, 1)]),
        ],
        placedObjects: const [],
        clues: const [],
        solution: const SolutionData(suspectPositions: {}),
      );

      final result = solver.solve(caseDataNoClues);
      expect(result.solutions, isEmpty);
    });

    test('La zona de la víctima siempre alberga exactamente 2 personas (víctima + 1 acompañante)', () {
      final caseData = CaseData(
        id: 'test_2',
        title: 'Test',
        description: 'Test',
        difficulty: PuzzleDifficulty.easy,
        boardRows: 3,
        boardColumns: 3,
        suspects: const [
          SuspectData(id: 'victim', name: 'Victim'),
          SuspectData(id: 'killer', name: 'Killer'),
          SuspectData(id: 'innocent', name: 'Innocent'),
        ],
        victimId: 'victim',
        killerId: 'killer',
        zones: const [
          ZoneData(id: 'z1', name: 'Z1', cells: [
            CellPosition(0, 0),
            CellPosition(0, 1),
            CellPosition(1, 0),
            CellPosition(1, 1),
          ]),
          ZoneData(id: 'z2', name: 'Z2', cells: [
            CellPosition(2, 2),
          ]),
          ZoneData(id: 'z3', name: 'Z3', cells: [
            CellPosition(0, 2),
            CellPosition(1, 2),
            CellPosition(2, 0),
            CellPosition(2, 1),
          ]),
        ],
        placedObjects: const [],
        clues: const [],
        solution: const SolutionData(suspectPositions: {}),
      );

      final result = solver.solve(caseData, maxSolutions: 10);

      expect(result.solutions, isNotEmpty);
      expect(result.isAmbiguous, isTrue);

      for (final sol in result.solutions) {
        final victimPos = sol.suspectPositions['victim']!;
        final victimZone =
            caseData.zones.firstWhere((z) => z.cells.contains(victimPos));
        final occupantsInVictimZone = sol.suspectPositions.values
            .where((p) => victimZone.cells.contains(p))
            .length;
        expect(
          occupantsInVictimZone,
          equals(2),
          reason: 'La víctima debe compartir su zona con exactamente 1 persona',
        );
      }
    });
  });
}
