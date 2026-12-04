import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/components/board_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';
import 'package:nexus_mortis/game/validation/models/validation_status.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';
import 'package:nexus_mortis/game/visual/services/atlas_manager.dart';
import 'package:nexus_mortis/game/visual/services/atlas_registry.dart';
import 'package:nexus_mortis/game/visual/services/portrait_sprite_cache.dart';

/// Motor principal del juego Nexus Mortis.
///
/// Responsable de inicializar el estado del tablero y montar
/// los componentes Flame a partir de un [CaseData].
class NexusGame extends FlameGame {
  NexusGame({
    required this.caseData,
    this.saveState,
    this.onObjectInspected,
  }) {
    if (saveState != null) {
      boardController = BoardController.fromSaveState(caseData, saveState!);
    } else {
      boardController = BoardController.fromCase(caseData);
    }

    final Map<String, CellPosition> objectPositions = {};
    for (final obj in caseData.placedObjects) {
      objectPositions[obj.object.id] = obj.position;
    }

    validationService = ValidationService(
      caseData: caseData,
      clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
    );

    boardController.version.addListener(_onBoardChanged);
    _onBoardChanged();
  }

  final CaseData caseData;
  final ActiveGameState? saveState;
  final void Function(String objectId, String? label)? onObjectInspected;
  late final BoardController boardController;
  late final ValidationService validationService;

  final ValueNotifier<ValidationStatus> puzzleStatus =
      ValueNotifier(ValidationStatus.incomplete);

  BoardComponent? _boardComponent;

  @override
  ui.Color backgroundColor() => NexusColors.deskMahogany;

  void _onBoardChanged() {
    final state = boardController.exportPlayerState();
    final result = validationService.validate(state);

    if (puzzleStatus.value != result.status) {
      puzzleStatus.value = result.status;
    }
  }

  /// Resalta en el tablero la zona seleccionada por el jugador en la leyenda.
  void setHighlightedZone(String? zoneId) {
    _boardComponent?.setHighlightedZone(zoneId);
  }

  void debugValidatePuzzle() {
    final state = boardController.exportPlayerState();
    final result = validationService.validate(state);

    // ignore: avoid_print
    print('--- VALIDATION DEBUG ---');
    // ignore: avoid_print
    print(result.toString());
    // ignore: avoid_print
    print('------------------------');
  }

  void debugSolveDemoCase() {
    final solver = PuzzleSolver();
    final result = solver.solve(caseData, maxSolutions: 2);

    // ignore: avoid_print
    print('--- SOLVER DEBUG ---');
    // ignore: avoid_print
    print('Solutions: ${result.solutionCount}');
    // ignore: avoid_print
    print('Visited nodes: ${result.visitedNodes}');
    for (final solution in result.solutions) {
      solution.suspectPositions.forEach((id, pos) {
        // ignore: avoid_print
        print('  $id -> $pos');
      });
    }
    // ignore: avoid_print
    print('--------------------');
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    try {
      await Future.wait([
        AtlasRegistry.instance.preloadAll(AtlasManager.instance),
        PortraitSpriteCache.instance.preloadAll(),
      ]);
    } catch (_) {
      // Fallback silencioso en tests unitarios o entornos sin assets
    }

    final board = BoardComponent(
      controller: boardController,
      boardSize: size,
      victimId: caseData.victimId,
      onObjectInspected: onObjectInspected,
    );
    _boardComponent = board;
    await add(board);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) {
      _boardComponent?.resize(size);
    }
  }
}
