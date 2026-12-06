import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/object_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/player/models/player_assignment.dart';
import 'package:nexus_mortis/game/player/models/player_board_state.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/placed_object_data.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';

class _MemProgressRepo implements ProgressRepository {
  PlayerProgress _p = PlayerProgress.empty();
  @override
  Future<void> clearProgress() async => _p = PlayerProgress.empty();
  @override
  Future<PlayerProgress> loadProgress() async => _p;
  @override
  Future<void> saveProgress(PlayerProgress progress) async => _p = progress;
}

void main() {
  const clueEvaluator = ClueEvaluator(SpatialClueEvaluator());
  final hintService = HintService(clueEvaluator: clueEvaluator);

  final testCase = CaseData(
    id: 'hint_test_case',
    title: 'Caso de Pruebas',
    description: '',
    difficulty: PuzzleDifficulty.easy,
    boardRows: 4,
    boardColumns: 4,
    zones: const [
      ZoneData(id: 'z_biblio', name: 'Biblioteca', cells: [
        CellPosition(0, 0),
        CellPosition(0, 1),
        CellPosition(1, 0),
        CellPosition(1, 1),
      ]),
      ZoneData(id: 'z_salon', name: 'Salón Principal', cells: [
        CellPosition(0, 2),
        CellPosition(0, 3),
        CellPosition(1, 2),
        CellPosition(1, 3),
        CellPosition(2, 0),
        CellPosition(2, 1),
        CellPosition(2, 2),
        CellPosition(2, 3),
        CellPosition(3, 0),
        CellPosition(3, 1),
        CellPosition(3, 2),
        CellPosition(3, 3),
      ]),
    ],
    suspects: const [
      SuspectData(id: 's_juan', name: 'Juan'),
      SuspectData(id: 's_ana', name: 'Ana'),
      SuspectData(id: 'victim', name: 'Víctima'),
    ],
    victimId: 'victim',
    killerId: 's_ana',
    placedObjects: const [
      PlacedObjectData(
        object: ObjectData(id: 'obj_escritorio', name: 'Escritorio'),
        position: CellPosition(1, 1),
      ),
    ],
    clues: const [
      SpatialClueData(
        id: 'c_juan',
        text: 'Juan se encontraba en la Biblioteca.',
        suspectId: 's_juan',
        constraints: [
          SpatialConstraint(
            targetId: 'z_biblio',
            relation: SpatialRelation.inZone,
            type: ClueType.zone,
          ),
        ],
      ),
      SpatialClueData(
        id: 'c_ana',
        text: 'Ana se encontraba en la Biblioteca.',
        suspectId: 's_ana',
        constraints: [
          SpatialConstraint(
            targetId: 'z_biblio',
            relation: SpatialRelation.inZone,
            type: ClueType.zone,
          ),
        ],
      ),
    ],
    solution: const SolutionData(suspectPositions: {
      // Diagonal a Escritorio (1,1) -> dr=1, dc=1
      's_juan': CellPosition(0, 0),
      // Fuera de adyacencia de Escritorio
      's_ana': CellPosition(2, 3),
      'victim': CellPosition(3, 2),
    }),
  );

  final validationService = ValidationService(
    caseData: testCase,
    clueEvaluator: clueEvaluator,
  );

  group('HintService — C.3 Corrección Lógica y Coherencia', () {
    test('Soft y Medium usan zoneMap: detectan pistas de habitación ya cumplidas y violadas', () {
      // Si Juan ya está colocado en Biblioteca (0,0), Soft NO debe sugerir c_juan sino c_ana (unknown)
      const partialState = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_juan', candidates: [CellPosition(0, 0)]),
        ],
        eliminatedCells: {},
      );
      final soft = hintService.generateHint(
        HintType.soft,
        testCase,
        partialState,
        validationService,
      );
      expect(soft.message, contains('Ana'));

      // Si Ana es ubicada en (3,3) (Salón Principal, solución real (2,3) y pista exige Biblioteca)
      const wrongState = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_ana', candidates: [CellPosition(2, 3)]),
        ],
        eliminatedCells: {},
      );
      // En wrongState (2,3) coincide con solution['s_ana'], pero viola pista de Biblioteca (o detecta inconsistencia de zona):
      final medium = hintService.generateHint(
        HintType.medium,
        testCase,
        wrongState,
        validationService,
      );
      expect(medium.message.toLowerCase(), contains('inconsistencia'));
    });

    test('Medium detecta asignación errónea y marcas X que eliminaron una casilla real', () {
      const wrongPosState = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_juan', candidates: [CellPosition(0, 1)]),
        ],
        eliminatedCells: {},
      );
      final wrongRes = hintService.generateHint(
        HintType.medium,
        testCase,
        wrongPosState,
        validationService,
      );
      expect(wrongRes.message, contains('Revisa la posición marcada para Juan'));

      final wrongXState = PlayerBoardState(
        assignments: const [],
        eliminatedCells: {const CellPosition(0, 0)},
      );
      final xRes = hintService.generateHint(
        HintType.medium,
        testCase,
        wrongXState,
        validationService,
      );
      expect(xRes.message, contains('marca «X»'));
      expect(xRes.message, contains('Juan'));
    });

    test('Reveal distingue diagonal de adyacencia ortogonal y usa habitación cuando no hay mueble cercano', () {
      const emptyState = PlayerBoardState(assignments: [], eliminatedCells: {});
      // s_juan en (0,0) está en DIAGONAL a Escritorio (1,1) -> NO debe decir simplemente "adyacente"
      final juanReveal = hintService.generateHint(
        HintType.reveal,
        testCase,
        emptyState,
        validationService,
      );
      expect(juanReveal.message, contains('en diagonal junto al Escritorio'));

      // Con s_juan ya ubicado, pasa a s_ana en (2,3), que no toca ningún mueble -> revela su habitación
      const juanDoneState = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_juan', candidates: [CellPosition(0, 0)]),
        ],
        eliminatedCells: {},
      );
      final anaReveal = hintService.generateHint(
        HintType.reveal,
        testCase,
        juanDoneState,
        validationService,
      );
      expect(anaReveal.message, contains('Salón Principal'));
    });

    test('HintEconomyService no descuenta monedas cuando todos los implicados ya están bien ubicados', () {
      final prog = ProgressionService(_MemProgressRepo());
      final economy = HintEconomyService(
        progressionService: prog,
        hintService: hintService,
      );
      final solvedState = PlayerBoardState(
        assignments: testCase.solution.suspectPositions.entries
            .map((e) => PlayerAssignment(suspectId: e.key, candidates: [e.value]))
            .toList(),
        eliminatedCells: const {},
      );

      final beforeCoins = prog.progress.coins;
      final res = economy.buyHint(HintType.reveal, testCase, solvedState, validationService);
      expect(res, isNotNull);
      expect(res!.isActionable, isFalse);
      expect(prog.progress.coins, equals(beforeCoins));
    });
  });
}
