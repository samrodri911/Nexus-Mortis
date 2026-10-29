import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/clues/models/clue_type.dart';
import 'package:nexus_mortis/game/clues/models/object_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_constraint.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/difficulty/difficulty_analyzer.dart';
import 'package:nexus_mortis/game/difficulty/models/difficulty_level.dart';
import 'package:nexus_mortis/game/difficulty/models/reasoning_strategy.dart';
import 'package:nexus_mortis/game/generator/models/generator_config.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_generator.dart';
import 'package:nexus_mortis/game/generator/services/puzzle_structure_signature.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/placed_object_data.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  final solver = PuzzleSolver();
  const replay = HumanDeductionReplay();
  final analyzer = DifficultyAnalyzer(solver, simulator: replay);
  const signatureService = PuzzleStructureSignature();

  group('1. Profundidad Deductiva Causal Real vs Oleadas de Propagacion', () {
    test('Diferencia iteraciones de propagacion (steps) de la cadena causal genuina (causalChainDepth)', () {
      // Tablero 3x3 con 3 sospechosos: s1, s2, victim
      // s1 en (0,0) anclado directamente a obj1 en (0,1)
      // s2 en (1,1) depende de s1: diagonalmente junto a s1 -> unico candidato tras fijar s1 en (0,0)
      // victim en (2,2) resuelto por exclusion Murdoku tras fijar s1 y s2
      final zones = [
        const ZoneData(
          id: 'z_north',
          name: 'Vestibulo',
          cells: [
            CellPosition(0, 0),
            CellPosition(0, 1),
            CellPosition(0, 2),
          ],
        ),
        const ZoneData(
          id: 'z_crime',
          name: 'Sala',
          cells: [
            CellPosition(1, 0),
            CellPosition(1, 1),
            CellPosition(1, 2),
            CellPosition(2, 0),
            CellPosition(2, 1),
            CellPosition(2, 2),
          ],
        ),
      ];
      final caseData = CaseData(
        id: 'test_causal_chain',
        title: 'Test Causal',
        description: 'Desc',
        difficulty: PuzzleDifficulty.medium,
        boardRows: 3,
        boardColumns: 3,
        zones: zones,
        suspects: const [
          SuspectData(id: 's1', name: 'Ana'),
          SuspectData(id: 's2', name: 'Beto'),
          SuspectData(id: 'victim', name: 'Víctima'),
        ],
        victimId: 'victim',
        killerId: 's2',
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'o1', name: 'Mesa'),
            position: CellPosition(0, 1),
          ),
        ],
        clues: const [
          SpatialClueData(
            id: 'c_s1',
            text: 'Ana al oeste inmediato de la Mesa.',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's1',
            targetId: 'o1',
          ),
          SpatialClueData(
            id: 'c_s2',
            text: 'Beto en diagonal junto a Ana.',
            relation: SpatialRelation.diagonallyAdjacentTo,
            suspectId: 's2',
            targetId: 's1',
          ),
        ],
        solution: const SolutionData(
          suspectPositions: {
            's1': CellPosition(0, 0),
            's2': CellPosition(1, 1),
            'victim': CellPosition(2, 2),
          },
        ),
      );

      final sim = replay.simulate(caseData, caseData.clues);
      expect(sim.solved, isTrue);

      // s1 tiene profundidad causal 1 (anclaje directo independiente)
      expect(sim.entityCausalDepth['s1'], equals(1));
      // s2 depende causalmente de s1 -> profundidad causal 2
      expect(sim.entityCausalDepth['s2'], equals(2));
      // victim depende de s1 y s2 -> profundidad causal 3
      expect(sim.entityCausalDepth['victim'], equals(3));

      expect(sim.suspectCausalChainDepth, equals(2));
      expect(sim.causalChainDepth, equals(3));
      expect(sim.dependentSuspectCount, equals(1));
      expect(sim.requiredStrategies.contains(ReasoningStrategy.suspectRelation), isTrue);
      expect(sim.requiredStrategies.contains(ReasoningStrategy.deductionChain), isTrue);
    });
  });

  group('2. Regla Anti-Inflacion y Ablacion de Pistas Redundantes', () {
    test('Un tablero grande 6x6 con solo pistas directas independientes se clasifica como Easy (<= 32)', () {
      final crimeCells = <CellPosition>[
        const CellPosition(0, 0),
        const CellPosition(5, 5),
      ];
      final otherCells = <CellPosition>[
        for (int r = 0; r < 6; r++)
          for (int c = 0; c < 6; c++)
            if (!(r == 0 && c == 0) && !(r == 5 && c == 5)) CellPosition(r, c),
      ];
      final zones = [
        ZoneData(id: 'z_crime', name: 'Estudio', cells: crimeCells),
        ZoneData(id: 'z_other', name: 'Gran Salon', cells: otherCells),
      ];

      final caseData = CaseData(
        id: 'large_direct_board',
        title: 'Tablero Grande Directo',
        description: 'Desc',
        difficulty: PuzzleDifficulty.easy,
        boardRows: 6,
        boardColumns: 6,
        zones: zones,
        suspects: const [
          SuspectData(id: 's1', name: 'S1'),
          SuspectData(id: 's2', name: 'S2'),
          SuspectData(id: 's3', name: 'S3'),
          SuspectData(id: 's4', name: 'S4'),
          SuspectData(id: 's5', name: 'S5'),
          SuspectData(id: 'victim', name: 'Víctima'),
        ],
        victimId: 'victim',
        killerId: 's1',
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'o1', name: 'O1'),
            position: CellPosition(0, 1),
          ),
          PlacedObjectData(
            object: ObjectData(id: 'o2', name: 'O2'),
            position: CellPosition(1, 2),
          ),
          PlacedObjectData(
            object: ObjectData(id: 'o3', name: 'O3'),
            position: CellPosition(2, 3),
          ),
          PlacedObjectData(
            object: ObjectData(id: 'o4', name: 'O4'),
            position: CellPosition(3, 4),
          ),
          PlacedObjectData(
            object: ObjectData(id: 'o5', name: 'O5'),
            position: CellPosition(4, 5),
          ),
        ],
        clues: const [
          SpatialClueData(
            id: 'c1',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's1',
            targetId: 'o1',
          ),
          SpatialClueData(
            id: 'c2',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's2',
            targetId: 'o2',
          ),
          SpatialClueData(
            id: 'c3',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's3',
            targetId: 'o3',
          ),
          SpatialClueData(
            id: 'c4',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's4',
            targetId: 'o4',
          ),
          SpatialClueData(
            id: 'c5',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's5',
            targetId: 'o5',
          ),
        ],
        solution: const SolutionData(
          suspectPositions: {
            's1': CellPosition(0, 0),
            's2': CellPosition(1, 1),
            's3': CellPosition(2, 2),
            's4': CellPosition(3, 3),
            's5': CellPosition(4, 4),
            'victim': CellPosition(5, 5),
          },
        ),
      );

      final analysis = analyzer.analyze(caseData);
      expect(analysis.dependentSuspectCount, equals(0));
      expect(analysis.directClueRatio, equals(1.0));
      expect(analysis.difficultyScore, lessThanOrEqualTo(32));
      expect(analysis.level, equals(DifficultyLevel.easy));
    });

    test('Ablacion: añadir una restriccion redundante a un anclaje directo NO activa constraintIntersection ni exclusionDeduction', () {
      final zones = [
        const ZoneData(
          id: 'z1',
          name: 'Sala',
          cells: [
            CellPosition(0, 0),
            CellPosition(0, 1),
            CellPosition(1, 0),
            CellPosition(1, 1),
          ],
        ),
      ];
      final caseData = CaseData(
        id: 'redundant_constraint_case',
        title: 'Redundant Test',
        description: 'Desc',
        difficulty: PuzzleDifficulty.easy,
        boardRows: 2,
        boardColumns: 2,
        zones: zones,
        suspects: const [
          SuspectData(id: 's1', name: 'S1'),
          SuspectData(id: 'victim', name: 'Víctima'),
        ],
        victimId: 'victim',
        killerId: 's1',
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'o1', name: 'O1'),
            position: CellPosition(0, 1),
          ),
        ],
        clues: const [
          SpatialClueData(
            id: 'c1',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's1',
            targetId: 'o1',
            constraints: [
              SpatialConstraint(
                relation: SpatialRelation.immediatelyWestOf,
                targetId: 'o1',
                type: ClueType.cardinal,
              ),
              // Restriccion redundante: ya esta en (0,0) por immediatelyWestOf(o1)
              SpatialConstraint(
                relation: SpatialRelation.differentRow,
                targetId: 'o1',
                type: ClueType.coLocation,
              ),
            ],
          ),
        ],
        solution: const SolutionData(
          suspectPositions: {
            's1': CellPosition(0, 0),
            'victim': CellPosition(1, 1),
          },
        ),
      );

      final sim = replay.simulate(caseData, caseData.clues);
      expect(sim.requiredStrategies.contains(ReasoningStrategy.constraintIntersection), isFalse);
      expect(sim.requiredStrategies.contains(ReasoningStrategy.exclusionDeduction), isFalse);
    });
  });

  group('3. Firmas Estructurales Invariantes (PuzzleStructureSignature)', () {
    test('Puzzles isomorfos con distintos nombres, coordenadas rotadas y pistas reordenadas tienen similitud 1.0', () {
      final caseA = CaseData(
        id: 'iso_a',
        title: 'Caso A',
        description: '',
        difficulty: PuzzleDifficulty.medium,
        boardRows: 3,
        boardColumns: 3,
        zones: const [
          ZoneData(
            id: 'zone_alpha',
            name: 'Cocina',
            cells: [
              CellPosition(0, 0),
              CellPosition(0, 1),
              CellPosition(0, 2),
              CellPosition(1, 0),
              CellPosition(1, 1),
              CellPosition(1, 2),
              CellPosition(2, 0),
              CellPosition(2, 1),
              CellPosition(2, 2),
            ],
          ),
        ],
        suspects: const [
          SuspectData(id: 's_carlos', name: 'Carlos'),
          SuspectData(id: 's_elena', name: 'Elena'),
          SuspectData(id: 'victim', name: 'Víctima'),
        ],
        victimId: 'victim',
        killerId: 's_elena',
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'obj_piano', name: 'Piano'),
            position: CellPosition(0, 1),
          ),
        ],
        clues: const [
          SpatialClueData(
            id: 'c1',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's_carlos',
            targetId: 'obj_piano',
          ),
          SpatialClueData(
            id: 'c2',
            text: '',
            relation: SpatialRelation.diagonallyAdjacentTo,
            suspectId: 's_elena',
            targetId: 's_carlos',
          ),
        ],
        solution: const SolutionData(
          suspectPositions: {
            's_carlos': CellPosition(0, 0),
            's_elena': CellPosition(1, 1),
            'victim': CellPosition(2, 2),
          },
        ),
      );

      // Caso B: nombres de sospechosos/objetos/zonas distintos, pistas en orden inverso
      final caseB = CaseData(
        id: 'iso_b',
        title: 'Caso B',
        description: '',
        difficulty: PuzzleDifficulty.medium,
        boardRows: 3,
        boardColumns: 3,
        zones: const [
          ZoneData(
            id: 'zone_omega',
            name: 'Invernadero',
            cells: [
              CellPosition(0, 0),
              CellPosition(0, 1),
              CellPosition(0, 2),
              CellPosition(1, 0),
              CellPosition(1, 1),
              CellPosition(1, 2),
              CellPosition(2, 0),
              CellPosition(2, 1),
              CellPosition(2, 2),
            ],
          ),
        ],
        suspects: const [
          SuspectData(id: 's_marco', name: 'Marco'),
          SuspectData(id: 's_lucia', name: 'Lucía'),
          SuspectData(id: 'victim', name: 'Víctima'),
        ],
        victimId: 'victim',
        killerId: 's_lucia',
        placedObjects: const [
          PlacedObjectData(
            object: ObjectData(id: 'obj_estatua', name: 'Estatua'),
            position: CellPosition(0, 1),
          ),
        ],
        clues: const [
          // Orden invertido de pistas
          SpatialClueData(
            id: 'k99',
            text: '',
            relation: SpatialRelation.diagonallyAdjacentTo,
            suspectId: 's_lucia',
            targetId: 's_marco',
          ),
          SpatialClueData(
            id: 'k88',
            text: '',
            relation: SpatialRelation.immediatelyWestOf,
            suspectId: 's_marco',
            targetId: 'obj_estatua',
          ),
        ],
        solution: const SolutionData(
          suspectPositions: {
            's_marco': CellPosition(0, 0),
            's_lucia': CellPosition(1, 1),
            'victim': CellPosition(2, 2),
          },
        ),
      );

      final sigA = signatureService.buildSignature(caseA);
      final sigB = signatureService.buildSignature(caseB);
      expect(sigA, equals(sigB));
      expect(signatureService.computeSimilarity(sigA, sigB), equals(1.0));
    });

    test('Puzzles con estrategias y cadenas causales genuinamente distintas tienen similitud baja (< 0.50)', () {
      final generator = PuzzleGenerator(solver: solver, analyzer: analyzer);
      final easyRes = generator.generate(
        const GeneratorConfig(
          rows: 4,
          columns: 4,
          suspectCount: 3,
          objectCount: 2,
          targetDifficulty: DifficultyLevel.easy,
          randomSeed: 101,
          maxAttempts: 25,
          allowFallback: false,
        ),
      )!;
      final hardRes = generator.generate(
        const GeneratorConfig(
          rows: 6,
          columns: 5,
          suspectCount: 5,
          objectCount: 4,
          targetDifficulty: DifficultyLevel.hard,
          randomSeed: 303,
          maxAttempts: 40,
          allowFallback: false,
        ),
      )!;

      final sim = signatureService.computeSimilarity(
        easyRes.analysis.structuralSignature,
        hardRes.analysis.structuralSignature,
      );
      expect(sim, lessThan(0.50));
    });
  });

  group('4. Politica Transparente de Fallback y Clasificacion Honesta', () {
    test('Cuando no se alcanza el perfil Expert en un tablero 4x4 de 3 sospechosos, devuelve fallback etiquetado honestamente', () {
      final generator = PuzzleGenerator(solver: solver, analyzer: analyzer);
      final result = generator.generate(
        const GeneratorConfig(
          rows: 4,
          columns: 4,
          suspectCount: 3,
          objectCount: 2,
          targetDifficulty: DifficultyLevel.expert,
          randomSeed: 42,
          maxAttempts: 5,
          allowFallback: true,
        ),
      );

      expect(result, isNotNull);
      expect(result!.isFallback, isTrue);
      expect(result.fallbackReason, isNotNull);
      expect(result.fallbackReason, contains('difficulty_mismatch'));
      // Su dificultad reportada debe ser la real medida, no inflada artificialmente a Expert
      expect(result.analysis.level, isNot(equals(DifficultyLevel.expert)));
    });
  });

  group('5. Pruebas Comparativas Reproducibles por Perfil (Easy, Medium, Hard, Expert)', () {
    test('Genera y contrasta niveles reproducibles en los 4 perfiles de dificultad', () {
      final generator = PuzzleGenerator(solver: solver, analyzer: analyzer);

      final easyRes = generator.generate(
        const GeneratorConfig(
          rows: 4,
          columns: 4,
          suspectCount: 3,
          objectCount: 2,
          targetDifficulty: DifficultyLevel.easy,
          randomSeed: 101,
          maxAttempts: 25,
          allowFallback: false,
        ),
      );
      expect(easyRes, isNotNull);
      expect(easyRes!.isFallback, isFalse);
      expect(easyRes.analysis.solutionCount, equals(1));
      expect(easyRes.analysis.difficultyScore, lessThanOrEqualTo(42));

      final mediumRes = generator.generate(
        const GeneratorConfig(
          rows: 5,
          columns: 4,
          suspectCount: 4,
          objectCount: 3,
          targetDifficulty: DifficultyLevel.medium,
          randomSeed: 202,
          maxAttempts: 30,
          allowFallback: false,
        ),
      );
      expect(mediumRes, isNotNull);
      expect(mediumRes!.isFallback, isFalse);
      expect(mediumRes.analysis.solutionCount, equals(1));
      expect(mediumRes.analysis.requiredStrategies.length, greaterThanOrEqualTo(2));

      final hardRes = generator.generate(
        const GeneratorConfig(
          rows: 6,
          columns: 5,
          suspectCount: 5,
          objectCount: 4,
          targetDifficulty: DifficultyLevel.hard,
          randomSeed: 303,
          maxAttempts: 40,
          allowFallback: false,
        ),
      );
      expect(hardRes, isNotNull);
      expect(hardRes!.isFallback, isFalse);
      expect(hardRes.analysis.solutionCount, equals(1));
      expect(hardRes.analysis.dependentSuspectCount, greaterThanOrEqualTo(1));
      expect(hardRes.analysis.causalChainDepth, greaterThanOrEqualTo(2));
      expect(hardRes.analysis.requiredStrategies.length, greaterThanOrEqualTo(3));

      final expertRes = generator.generate(
        const GeneratorConfig(
          rows: 6,
          columns: 6,
          suspectCount: 5,
          objectCount: 4,
          targetDifficulty: DifficultyLevel.expert,
          randomSeed: 404,
          maxAttempts: 50,
          allowFallback: false,
        ),
      );
      expect(expertRes, isNotNull);
      expect(expertRes!.isFallback, isFalse);
      expect(expertRes.analysis.solutionCount, equals(1));
      expect(expertRes.analysis.dependentSuspectCount, greaterThanOrEqualTo(2));
      expect(expertRes.analysis.causalChainDepth, greaterThanOrEqualTo(3));
      expect(expertRes.analysis.difficultyScore, greaterThan(mediumRes.analysis.difficultyScore));
      expect(hardRes.analysis.difficultyScore, greaterThan(easyRes.analysis.difficultyScore));
    });
  });
}
