import 'package:nexus_mortis/game/clues/evaluators/clue_evaluation_result.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/puzzles/models/board_rule_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/solution_data.dart';
import 'package:nexus_mortis/game/solver/heuristics/variable_ordering.dart';
import 'package:nexus_mortis/game/solver/models/assignment_state.dart';
import 'package:nexus_mortis/game/solver/models/solver_result.dart';

/// Motor de resolución CSP (Constraint Satisfaction Problem) para Nexus Mortis.
///
/// Resuelve exclusivamente a partir de pistas, reglas de escena del crimen y
/// restricciones públicas conocidas por el jugador, sin consultar `killerId`.
class PuzzleSolver {
  PuzzleSolver({
    ClueEvaluator? clueEvaluator,
    VariableOrdering? ordering,
  })  : _clueEvaluator =
            clueEvaluator ?? const ClueEvaluator(SpatialClueEvaluator()),
        _ordering = ordering ?? const VariableOrdering();

  final ClueEvaluator _clueEvaluator;
  final VariableOrdering _ordering;

  SolverResult solve(CaseData caseData, {int maxSolutions = 2}) {
    final suspectIds = caseData.suspects.map((s) => s.id).toList();
    final clues = caseData.clues;

    final objectPositions = <String, CellPosition>{};
    for (final obj in caseData.placedObjects) {
      objectPositions[obj.object.id] = obj.position;
    }

    final blockedCells = objectPositions.values.toSet();

    // Crear mapa de CellPosition a Zone ID para evaluación rápida.
    final zoneMap = <CellPosition, String>{};
    for (final zone in caseData.zones) {
      for (final cell in zone.cells) {
        zoneMap[cell] = zone.id;
      }
    }

    final zonesWithObjects = objectPositions.values
        .map((p) => zoneMap[p])
        .whereType<String>()
        .toSet();

    final allFreeCells = <CellPosition>[];
    for (int r = 0; r < caseData.boardRows; r++) {
      for (int c = 0; c < caseData.boardColumns; c++) {
        final pos = CellPosition(r, c);
        if (!blockedCells.contains(pos)) {
          allFreeCells.add(pos);
        }
      }
    }

    final initialDomains = <String, List<CellPosition>>{
      for (final id in suspectIds) id: List.of(allFreeCells),
    };

    final solutions = <SolutionData>[];
    var visitedNodes = 0;

    _backtrack(
      state: const AssignmentState({}),
      unassigned: suspectIds,
      domains: initialDomains,
      clues: clues,
      objectPositions: objectPositions,
      solutions: solutions,
      visitedNodes: (count) => visitedNodes = count,
      visitedNodesMutable: _MutableInt(0),
      maxSolutions: maxSolutions,
      zoneMap: zoneMap,
      zonesWithObjects: zonesWithObjects,
      victimId: caseData.victimId,
      globalRules: caseData.globalRules,
    );

    return SolverResult(
      solutionCount: solutions.length,
      solutions: solutions,
      visitedNodes: visitedNodes,
    );
  }

  bool _backtrack({
    required AssignmentState state,
    required List<String> unassigned,
    required Map<String, List<CellPosition>> domains,
    required List<SpatialClueData> clues,
    required Map<String, CellPosition> objectPositions,
    required List<SolutionData> solutions,
    required void Function(int) visitedNodes,
    required _MutableInt visitedNodesMutable,
    required int maxSolutions,
    required Map<CellPosition, String> zoneMap,
    required Set<String> zonesWithObjects,
    required String victimId,
    required List<BoardRuleData> globalRules,
  }) {
    visitedNodesMutable.value++;
    visitedNodes(visitedNodesMutable.value);

    if (unassigned.isEmpty) {
      if (zoneMap.isNotEmpty) {
        final victimPos = state.assignments[victimId];
        if (victimPos != null) {
          final victimZone = zoneMap[victimPos];
          if (victimZone == null) return false;
          int victimZoneOccupants = 0;
          for (final pos in state.assignments.values) {
            if (zoneMap[pos] == victimZone) {
              victimZoneOccupants++;
            }
          }
          // La víctima debe estar a solas con exactamente 1 acompañante en su habitación.
          if (victimZoneOccupants != 2) {
            return false;
          }
        }
      }

      if (globalRules.any((r) => r.type == BoardRuleType.noEmptyRooms)) {
        final occupiedZones = state.assignments.values
            .map((p) => zoneMap[p])
            .whereType<String>()
            .toSet();
        final allZones = zoneMap.values.toSet();
        if (occupiedZones.length < allZones.length) {
          return false;
        }
      }

      if (_allCluesSatisfied(
        state.assignments,
        clues,
        objectPositions,
        zoneMap: zoneMap,
      )) {
        solutions.add(SolutionData(suspectPositions: Map.of(state.assignments)));
      }
      return solutions.length >= maxSolutions;
    }

    final suspectId = _ordering.pickNext(unassigned, domains);
    final remainingUnassigned =
        unassigned.where((id) => id != suspectId).toList();
    final domain = domains[suspectId] ?? [];

    for (final position in domain) {
      final newState = state.extend(suspectId, position);

      if (!_isZoneRuleSatisfied(
        newState.assignments,
        zoneMap,
        zonesWithObjects,
        victimId,
        globalRules,
      )) {
        continue;
      }

      if (_hasUnsatisfiedClue(
        newState.assignments,
        clues,
        objectPositions,
        zoneMap: zoneMap,
      )) {
        continue;
      }

      final prunedDomains = _forwardCheck(
        remainingUnassigned,
        domains,
        position,
      );

      if (prunedDomains == null) continue;

      final shouldStop = _backtrack(
        state: newState,
        unassigned: remainingUnassigned,
        domains: prunedDomains,
        clues: clues,
        objectPositions: objectPositions,
        solutions: solutions,
        visitedNodes: visitedNodes,
        visitedNodesMutable: visitedNodesMutable,
        maxSolutions: maxSolutions,
        zoneMap: zoneMap,
        zonesWithObjects: zonesWithObjects,
        victimId: victimId,
        globalRules: globalRules,
      );

      if (shouldStop) return true;
    }

    return false;
  }

  /// Verifica la validez parcial o total de las restricciones públicas de zonas y reglas globales.
  ///
  /// Nunca utiliza el `killerId` secreto: únicamente exige consistencia pública de la
  /// habitación de la víctima (máximo 2 ocupantes durante la búsqueda parcial) y reglas globales.
  bool _isZoneRuleSatisfied(
    Map<String, CellPosition> assignments,
    Map<CellPosition, String> zoneMap,
    Set<String> zonesWithObjects,
    String victimId,
    List<BoardRuleData> globalRules,
  ) {
    final victimPos = assignments[victimId];
    final victimZone = victimPos != null ? zoneMap[victimPos] : null;

    if (victimPos != null && zoneMap.isNotEmpty) {
      if (victimZone == null) return false;
      int victimZoneCount = 0;
      for (final pos in assignments.values) {
        if (zoneMap[pos] == victimZone) {
          victimZoneCount++;
          if (victimZoneCount > 2) return false;
        }
      }
    }

    if (globalRules.isEmpty) return true;

    for (final rule in globalRules) {
      switch (rule.type) {
        case BoardRuleType.maxOnePersonPerRoomExceptCrime:
          final zoneCount = <String, int>{};
          for (final pos in assignments.values) {
            final z = zoneMap[pos];
            if (z != null) {
              zoneCount[z] = (zoneCount[z] ?? 0) + 1;
            }
          }
          int multiOccupantRooms = 0;
          for (final entry in zoneCount.entries) {
            if (victimZone != null) {
              if (entry.key == victimZone) {
                if (entry.value > 2) return false;
              } else {
                if (entry.value > 1) return false;
              }
            } else {
              if (entry.value > 2) return false;
              if (entry.value == 2) {
                multiOccupantRooms++;
                if (multiOccupantRooms > 1) return false;
              }
            }
          }
          break;

        case BoardRuleType.noEmptyRooms:
          break;

        case BoardRuleType.singleOccupantZone:
          if (rule.targetId != null) {
            final targetZone = rule.targetId;
            if (victimZone != null && victimZone == targetZone) return false;
            int count = 0;
            for (final pos in assignments.values) {
              if (zoneMap[pos] == targetZone) count++;
            }
            if (count > 1) return false;
          }
          break;

        case BoardRuleType.crimeSceneHasObject:
          if (victimZone != null && !zonesWithObjects.contains(victimZone)) {
            return false;
          }
          break;

        case BoardRuleType.crimeSceneHasNoObject:
          if (victimZone != null && zonesWithObjects.contains(victimZone)) {
            return false;
          }
          break;
      }
    }

    return true;
  }

  bool _hasUnsatisfiedClue(
    Map<String, CellPosition> assignments,
    List<SpatialClueData> clues,
    Map<String, CellPosition> objectPositions, {
    Map<CellPosition, String>? zoneMap,
  }) {
    for (final clue in clues) {
      final result = _clueEvaluator.evaluate(
        clue,
        assignments,
        objectPositions,
        zoneMap: zoneMap,
      );
      if (result == ClueEvaluationResult.unsatisfied) return true;
    }
    return false;
  }

  bool _allCluesSatisfied(
    Map<String, CellPosition> assignments,
    List<SpatialClueData> clues,
    Map<String, CellPosition> objectPositions, {
    Map<CellPosition, String>? zoneMap,
  }) {
    for (final clue in clues) {
      final result = _clueEvaluator.evaluate(
        clue,
        assignments,
        objectPositions,
        zoneMap: zoneMap,
      );
      if (result != ClueEvaluationResult.satisfied) return false;
    }
    return true;
  }

  Map<String, List<CellPosition>>? _forwardCheck(
    List<String> unassigned,
    Map<String, List<CellPosition>> currentDomains,
    CellPosition occupiedPosition,
  ) {
    final pruned = <String, List<CellPosition>>{};

    for (final id in unassigned) {
      final domain = currentDomains[id] ?? [];
      final filtered = domain.where((pos) {
        return pos.row != occupiedPosition.row && pos.col != occupiedPosition.col;
      }).toList();

      if (filtered.isEmpty) return null;

      pruned[id] = filtered;
    }

    return pruned;
  }
}

class _MutableInt {
  _MutableInt(this.value);
  int value;
}
