import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/components/board_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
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

  /// Indica de forma neutral si todos los sospechosos y la víctima están confirmados,
  /// sin consultar ni revelar si coinciden con la solución oculta.
  final ValueNotifier<bool> isBoardReadyToSubmit = ValueNotifier(false);

  BoardComponent? _boardComponent;

  @override
  ui.Color backgroundColor() => NexusColors.deskMahogany;

  void _onBoardChanged() {
    final allConfirmed = boardController.areAllSuspectsConfirmed;
    if (isBoardReadyToSubmit.value != allConfirmed) {
      isBoardReadyToSubmit.value = allConfirmed;
    }

    final hasAnyMark = allConfirmed ||
        boardController.cells.any(
          (row) => row.any(
            (c) =>
                c.confirmedSuspectId != null ||
                c.candidateSuspectIds.isNotEmpty,
          ),
        );
    final neutralStatus =
        hasAnyMark ? ValidationStatus.partial : ValidationStatus.incomplete;
    if (puzzleStatus.value != neutralStatus) {
      puzzleStatus.value = neutralStatus;
    }
  }

  /// Resalta en el tablero la zona seleccionada por el jugador en la leyenda.
  void setHighlightedZone(String? zoneId) {
    _boardComponent?.setHighlightedZone(zoneId);
  }

  /// Limpia el estado de hover activo y restaura el cursor por defecto.
  void clearHoverState() {
    _boardComponent?.clearHoverState();
    mouseCursor = SystemMouseCursors.basic;
  }

  @visibleForTesting
  BoardComponent? get boardComponent => _boardComponent;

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

  @override
  void onDetach() {
    clearHoverState();
    super.onDetach();
  }

  @override
  void onDispose() {
    clearHoverState();
    super.onDispose();
  }

  @override
  void onRemove() {
    clearHoverState();
    boardController.version.removeListener(_onBoardChanged);
    puzzleStatus.dispose();
    isBoardReadyToSubmit.dispose();
    super.onRemove();
  }
}
