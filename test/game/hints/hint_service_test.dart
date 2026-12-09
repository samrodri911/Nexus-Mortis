import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/object_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/generator/services/clue_text_formatter.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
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

  // En este caso:
  // - s_juan: solución (0,0), pista dice Biblioteca (z_biblio). Diagonal a Escritorio (1,1).
  // - s_ana: solución (2,3), pista dice Biblioteca (z_biblio) intencionalmente conflictiva para test de pista violada,
  //   y (2,3) está en Salón Principal (z_salon), sin adyacencia a Escritorio.
  // - victim: solución (3,2).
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
      's_juan': CellPosition(0, 0),
      's_ana': CellPosition(2, 3),
      'victim': CellPosition(3, 2),
    }),
  );

  // Caso limpio y coherente para probar progresión sin contradicciones ni pistas repetidas
  final consistentCase = CaseData(
    id: 'hint_consistent_case',
    title: 'Teatro Real',
    description: '',
    difficulty: PuzzleDifficulty.medium,
    boardRows: 4,
    boardColumns: 4,
    zones: const [
      ZoneData(id: 'z_bambalinas', name: 'Bambalinas', cells: [
        CellPosition(0, 0),
        CellPosition(0, 1),
        CellPosition(1, 0),
        CellPosition(1, 1),
      ]),
      ZoneData(id: 'z_palcos', name: 'Palcos', cells: [
        CellPosition(0, 2),
        CellPosition(0, 3),
        CellPosition(1, 2),
        CellPosition(1, 3),
      ]),
      ZoneData(id: 'z_galerias', name: 'Galerías', cells: [
        CellPosition(2, 0),
        CellPosition(2, 1),
        CellPosition(3, 0),
        CellPosition(3, 1),
      ]),
      ZoneData(id: 'z_mansion', name: 'Mansión', cells: [
        CellPosition(2, 2),
        CellPosition(2, 3),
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
        object: ObjectData(id: 'furniture_armario', name: 'Armario'),
        position: CellPosition(1, 0),
      ),
      PlacedObjectData(
        object: ObjectData(id: 'furniture_fuente', name: 'Fuente'),
        position: CellPosition(2, 1),
      ),
    ],
    clues: const [
      SpatialClueData(
        id: 'cc_juan',
        text: 'Juan se encontraba en las Bambalinas.',
        suspectId: 's_juan',
        constraints: [
          SpatialConstraint(
            targetId: 'z_bambalinas',
            relation: SpatialRelation.inZone,
            type: ClueType.zone,
          ),
        ],
      ),
      SpatialClueData(
        id: 'cc_ana',
        text: 'Ana se encontraba en la Mansión.',
        suspectId: 's_ana',
        constraints: [
          SpatialConstraint(
            targetId: 'z_mansion',
            relation: SpatialRelation.inZone,
            type: ClueType.zone,
          ),
        ],
      ),
    ],
    solution: const SolutionData(suspectPositions: {
      // Ortogonal a Armario (1,0), en Bambalinas (ya declarada)
      's_juan': CellPosition(0, 0),
      // En Mansión (ya declarada), sin adyacencia directa a Armario/Fuente
      's_ana': CellPosition(2, 3),
      // Diagonal a Armario (1,0) es (0,1), o usar (3,0) en Galerías junto a Fuente (2,1) en diagonal
      'victim': CellPosition(3, 0),
    }),
  );

  final validationService = ValidationService(
    caseData: testCase,
    clueEvaluator: clueEvaluator,
  );
  final consistentValidation = ValidationService(
    caseData: consistentCase,
    clueEvaluator: clueEvaluator,
  );

  group('HintService — Separación de candidatos, confirmaciones y Auto-X', () {
    test('un candidato único no confirmado NO se interpreta como posición confirmada', () {
      // Juan tiene 1 candidato en (0,0) y Ana en (2,3), víctima en (3,2), pero NINGUNO confirmado.
      const unconfirmedSingleCandidates = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_juan', candidates: [CellPosition(0, 0)]),
          PlayerAssignment(suspectId: 's_ana', candidates: [CellPosition(2, 3)]),
          PlayerAssignment(suspectId: 'victim', candidates: [CellPosition(3, 2)]),
        ],
        eliminatedCells: {},
        confirmedPositions: {},
      );

      final soft = hintService.generateHint(
        HintType.soft,
        consistentCase,
        unconfirmedSingleCandidates,
        consistentValidation,
      );
      expect(soft.isActionable, isTrue);
      expect(soft.message, contains('Juan'));

      final reveal = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        unconfirmedSingleCandidates,
        consistentValidation,
      );
      expect(reveal.isActionable, isTrue);
      expect(reveal.message, isNot(contains('Ya tienes a todos')));

      // También verificando exportPlayerState() real desde BoardController sin confirmar
      final controller = BoardController.fromCase(consistentCase);
      controller.selectSuspect(consistentCase.suspects.first);
      controller.setToolMode(ToolMode.candidate);
      controller.toggleMark(0, 0);
      final exported = controller.exportPlayerState();
      expect(exported.confirmedPositions, isEmpty);

      final softFromBoard = hintService.generateHint(
        HintType.soft,
        consistentCase,
        exported,
        consistentValidation,
      );
      expect(softFromBoard.message, contains('Juan'));
    });

    test('posiciones confirmadas sí se reconocen como resueltas en Soft, Medium y Reveal', () {
      const confirmedJuanOnly = PlayerBoardState(
        assignments: [
          PlayerAssignment(suspectId: 's_juan', candidates: [CellPosition(0, 0)]),
        ],
        eliminatedCells: {},
        confirmedPositions: {'s_juan': CellPosition(0, 0)},
      );

      // Como Juan ya está confirmado, Soft pasa a Ana
      final soft = hintService.generateHint(
        HintType.soft,
        testCase,
        confirmedJuanOnly,
        validationService,
      );
      expect(soft.message, contains('Ana'));

      // Cuando todos están confirmados correctamente, isActionable == false
      const allConfirmed = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {
          's_juan': CellPosition(0, 0),
          's_ana': CellPosition(2, 3),
          'victim': CellPosition(3, 0),
        },
      );
      for (final type in HintType.values) {
        final res = hintService.generateHint(
          type,
          consistentCase,
          allConfirmed,
          consistentValidation,
        );
        expect(res.isActionable, isFalse);
      }
    });

    test('Medium detecta error cuando 2+ candidatos excluyen la celda real y no falla si la incluyen', () {
      const validMulti = PlayerBoardState(
        assignments: [
          PlayerAssignment(
            suspectId: 's_juan',
            candidates: [CellPosition(0, 0), CellPosition(0, 1)],
          ),
        ],
        eliminatedCells: {},
      );
      final okHint = hintService.generateHint(
        HintType.medium,
        consistentCase,
        validMulti,
        consistentValidation,
      );
      expect(okHint.visualFocus?.kind, isNot(HintFocusKind.errorCell));
      expect(okHint.message, startsWith('Deducción:'));

      const wrongMulti = PlayerBoardState(
        assignments: [
          PlayerAssignment(
            suspectId: 's_juan',
            candidates: [CellPosition(0, 1), CellPosition(1, 1)],
          ),
        ],
        eliminatedCells: {},
      );
      final errHint = hintService.generateHint(
        HintType.medium,
        consistentCase,
        wrongMulti,
        consistentValidation,
      );
      expect(errHint.isActionable, isTrue);
      expect(errHint.message, contains('2 marcas tentativas de Juan'));
      expect(errHint.visualFocus?.kind, HintFocusKind.errorCell);
      expect(errHint.visualFocus?.cell, const CellPosition(0, 1));
    });

    test('Medium rastrea autoEliminatedCells identificando exactamente el sospechoso confirmado origen', () {
      // Simular que la casilla real de Ana (2,3) quedó bloqueada por Auto-X originada por Juan
      final autoXConflict = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {'s_juan': CellPosition(0, 0)},
        autoEliminatedCells: {
          CellPosition(2, 3): {'s_juan'},
        },
      );

      final res = hintService.generateHint(
        HintType.medium,
        consistentCase,
        autoXConflict,
        consistentValidation,
      );
      expect(res.isActionable, isTrue);
      expect(res.message, contains('Auto-X'));
      expect(res.message, contains('Juan'));
      expect(res.message, contains('Ana'));
      expect(res.message, contains('en la Mansión'));
      expect(res.visualFocus?.kind, HintFocusKind.errorCell);
      expect(res.visualFocus?.suspectId, 's_juan');

      // También con BoardController real: confirmar a Juan en (2,1) genera Auto-X en (2,3)
      final controller = BoardController.fromCase(consistentCase);
      controller.selectSuspect(consistentCase.suspects[0]);
      controller.setToolMode(ToolMode.candidate);
      controller.toggleMark(2, 2);
      controller.confirmSelectedSuspect();
      final exported = controller.exportPlayerState();
      expect(exported.autoEliminatedCells[const CellPosition(2, 3)], contains('s_juan'));
    });

    test('Medium detecta confirmación errónea, marca X manual y pista violada con focus visual', () {
      const wrongConfirmed = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {'s_juan': CellPosition(0, 1)},
      );
      final wrongRes = hintService.generateHint(
        HintType.medium,
        testCase,
        wrongConfirmed,
        validationService,
      );
      expect(wrongRes.message, contains('Revisa la posición confirmada de Juan'));
      expect(wrongRes.visualFocus?.kind, HintFocusKind.errorCell);
      expect(wrongRes.visualFocus?.cell, const CellPosition(0, 1));

      final wrongXState = PlayerBoardState(
        assignments: [],
        eliminatedCells: {CellPosition(0, 0)},
      );
      final xRes = hintService.generateHint(
        HintType.medium,
        testCase,
        wrongXState,
        validationService,
      );
      expect(xRes.message, contains('marca «X»'));
      expect(xRes.message, contains('Juan'));
      expect(xRes.visualFocus?.kind, HintFocusKind.errorCell);

      // Ana confirmada en (2,3) viola su pista de testCase ('Ana en Biblioteca')
      const violatedClueState = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {'s_ana': CellPosition(2, 3)},
      );
      final clueErr = hintService.generateHint(
        HintType.medium,
        testCase,
        violatedClueState,
        validationService,
      );
      expect(clueErr.message.toLowerCase(), contains('inconsistencia'));
      expect(clueErr.visualFocus?.kind, HintFocusKind.errorCell);
    });
  });

  group('HintService — Progresión, no repetición y gramática española', () {
    test('Reveal filtra hechos ya declarados en clues y progresa sin repetir con previousHints', () {
      const empty = PlayerBoardState(assignments: [], eliminatedCells: {});

      // Juan en Bambalinas ya fue declarado por cc_juan, pero está ortogonal al Armario (1,0)
      final r1 = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        empty,
        consistentValidation,
      );
      expect(r1.isActionable, isTrue);
      expect(r1.message, equals('Juan está junto al Armario.'));
      expect(r1.visualFocus?.kind, HintFocusKind.objectCell);
      expect(r1.visualFocus?.cell, const CellPosition(1, 0));

      // Con r1 en historial, NO repite habitación Bambalinas (ya declarada en cc_juan): pasa a fila de Juan
      final r2 = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        empty,
        consistentValidation,
        previousHints: [r1.message],
      );
      expect(r2.isActionable, isTrue);
      expect(r2.message, isNot(contains('Bambalinas')));
      expect(r2.message, equals('Juan se encontraba en la fila 1.'));
      expect(r2.visualFocus?.kind, HintFocusKind.row);
      expect(r2.visualFocus?.row, 0);

      // Con r1 y r2, pasa a columna de Juan
      final r3 = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        empty,
        consistentValidation,
        previousHints: [r1.message, r2.message],
      );
      expect(r3.message, equals('Juan se encontraba en la columna 1.'));
      expect(r3.visualFocus?.kind, HintFocusKind.column);

      // Con Juan confirmado, Ana ya tiene Mansión en cc_ana -> pasa a fila de Ana (no repite "en la Mansión")
      const juanConfirmed = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {'s_juan': CellPosition(0, 0)},
      );
      final rAna = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        juanConfirmed,
        consistentValidation,
      );
      expect(rAna.message, equals('Ana se encontraba en la fila 3.'));

      // La víctima (sin inZone en clues) en (3,0) está en diagonal junto a la Fuente (2,1) -> artículo femenino correcto
      const juanAnaConfirmed = PlayerBoardState(
        assignments: [],
        eliminatedCells: {},
        confirmedPositions: {
          's_juan': CellPosition(0, 0),
          's_ana': CellPosition(2, 3),
        },
      );
      final rVictimObj = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        juanAnaConfirmed,
        consistentValidation,
      );
      expect(rVictimObj.message, equals('La víctima está en diagonal junto a la Fuente.'));

      // Siguiente revelación de víctima (tras rVictimObj): su habitación (las Galerías)
      final rVictimRoom = hintService.generateHint(
        HintType.reveal,
        consistentCase,
        juanAnaConfirmed,
        consistentValidation,
        previousHints: [rVictimObj.message],
      );
      expect(rVictimRoom.message, equals('La víctima se encontraba en las Galerías.'));
      expect(rVictimRoom.visualFocus?.kind, HintFocusKind.zone);
      expect(rVictimRoom.visualFocus?.zoneId, 'z_galerias');
    });

    test('Soft y Medium respetan previousHints y devuelven isActionable = false cuando se agotan', () {
      const empty = PlayerBoardState(assignments: [], eliminatedCells: {});

      final history = <String>[];
      HintResult? lastSoft;
      for (var i = 0; i < 10; i++) {
        final next = hintService.generateHint(
          HintType.soft,
          consistentCase,
          empty,
          consistentValidation,
          previousHints: history,
        );
        if (!next.isActionable) {
          lastSoft = next;
          break;
        }
        expect(history, isNot(contains(next.message)));
        history.add(next.message);
      }
      expect(lastSoft, isNotNull);
      expect(lastSoft!.isActionable, isFalse);

      // Medium con tablero consistente entrega deducción real y no cobra por genérico
      final medHistory = <String>[];
      final m1 = hintService.generateHint(
        HintType.medium,
        consistentCase,
        empty,
        consistentValidation,
        previousHints: medHistory,
      );
      expect(m1.isActionable, isTrue);
      expect(m1.message, startsWith('Deducción:'));
      expect(m1.message, contains('las Bambalinas'));
    });

    test('gramática española correcta para Bambalinas, Galerías, Mansión, Palcos, Camerinos, Escritorio, Armario y Fuente', () {
      expect(ClueTextFormatter.withArticle('Bambalinas'), 'las Bambalinas');
      expect(ClueTextFormatter.withArticle('Galerías'), 'las Galerías');
      expect(ClueTextFormatter.withArticle('Mansión'), 'la Mansión');
      expect(ClueTextFormatter.withArticle('Palcos'), 'los Palcos');
      expect(ClueTextFormatter.withArticle('Camerinos'), 'los Camerinos');
      expect(ClueTextFormatter.prepA(ClueTextFormatter.withArticle('Escritorio')), 'al Escritorio');
      expect(ClueTextFormatter.prepDe(ClueTextFormatter.withArticle('Armario')), 'del Armario');
      expect(ClueTextFormatter.prepA(ClueTextFormatter.withArticle('Fuente')), 'a la Fuente');
    });

    test('HintEconomyService no descuenta monedas cuando todos los implicados ya están confirmados correctamente', () {
      final prog = ProgressionService(_MemProgressRepo());
      final economy = HintEconomyService(
        progressionService: prog,
        hintService: hintService,
      );
      final solvedState = PlayerBoardState(
        assignments: const [],
        eliminatedCells: const {},
        confirmedPositions: testCase.solution.suspectPositions,
      );

      final beforeCoins = prog.progress.coins;
      final res = economy.buyHint(
        HintType.reveal,
        testCase,
        solvedState,
        validationService,
      );
      expect(res, isNotNull);
      expect(res!.isActionable, isFalse);
      expect(prog.progress.coins, equals(beforeCoins));
    });
  });
}
