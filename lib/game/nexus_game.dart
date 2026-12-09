import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/components/board_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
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
    this.onInvalidCellTapped,
    this.reducedMotion = false,
    this.preloadAssets = true,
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
  final void Function(String message)? onInvalidCellTapped;
  bool reducedMotion;
  final bool preloadAssets;
  late final BoardController boardController;
  late final ValidationService validationService;

  final ValueNotifier<ValidationStatus> puzzleStatus =
      ValueNotifier(ValidationStatus.incomplete);

  /// Indica de forma neutral si todos los sospechosos y la víctima están confirmados,
  /// sin consultar ni revelar si coinciden con la solución oculta.
  final ValueNotifier<bool> isBoardReadyToSubmit = ValueNotifier(false);

  BoardComponent? _boardComponent;
  bool _notifiersDisposed = false;
  bool _childrenDisposed = false;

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

  /// Activa una animación breve sobre el tablero para la ayuda recién entregada.
  void showHintVisualFocus(HintVisualFocus focus) {
    _boardComponent?.showHintVisualFocus(focus);
  }

  /// Limpia cualquier resaltado visual activo de ayudas en el tablero.
  void clearHintVisualFocus() {
    _boardComponent?.clearHintVisualFocus();
  }

  /// Actualiza la preferencia de movimiento reducido en el tablero Flame.
  void setReducedMotion(bool enabled) {
    reducedMotion = enabled;
    _boardComponent?.setReducedMotion(enabled);
  }

  /// Limpia el estado de hover activo y restaura el cursor por defecto.
  void clearHoverState() {
    _boardComponent?.clearHoverState(updateCursor: false);
    if (mouseCursor != SystemMouseCursors.click) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return;
    }
    mouseCursor = SystemMouseCursors.basic;
  }

  @visibleForTesting
  BoardComponent? get boardComponent => _boardComponent;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    if (preloadAssets) {
      try {
        await Future.wait([
          AtlasRegistry.instance.preloadAll(AtlasManager.instance),
          PortraitSpriteCache.instance.preloadAll(),
        ]);
      } catch (_) {
        // Fallback silencioso en tests unitarios o entornos sin assets
      }
    }

    final board = BoardComponent(
      controller: boardController,
      boardSize: size,
      victimId: caseData.victimId,
      onObjectInspected: onObjectInspected,
      onInvalidCellTapped: onInvalidCellTapped,
      reducedMotion: reducedMotion,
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
    _boardComponent?.clearHoverState(updateCursor: false);
    if (mouseCursor == SystemMouseCursors.click) {
      mouseCursor = SystemMouseCursors.basic;
    }
    super.onDetach();
  }

  @override
  void onDispose() {
    _boardComponent?.clearHoverState(updateCursor: false);
    if (mouseCursor == SystemMouseCursors.click) {
      mouseCursor = SystemMouseCursors.basic;
    }
    if (!_childrenDisposed) {
      _childrenDisposed = true;
      // FlameGame.dispose() remueve todos los hijos y ejecuta sus onRemove(),
      // liberando ui.Picture cacheados y listeners mientras boardController sigue vivo.
      super.dispose();
      _boardComponent = null;
      boardController.dispose();
    }
    super.onDispose();
  }

  @override
  void onRemove() {
    clearHoverState();
    if (!_notifiersDisposed) {
      _notifiersDisposed = true;
      boardController.version.removeListener(_onBoardChanged);
      puzzleStatus.dispose();
      isBoardReadyToSubmit.dispose();
    }
    super.onRemove();
  }
}
