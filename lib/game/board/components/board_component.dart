import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/game/board/components/board_effects_component.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/components/desk_backdrop_component.dart';
import 'package:nexus_mortis/game/board/components/floor_plan_component.dart';
import 'package:nexus_mortis/game/board/components/furniture_layer_component.dart';
import 'package:nexus_mortis/game/board/components/hint_highlight_component.dart';
import 'package:nexus_mortis/game/board/components/walls_overlay_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/board/services/zone_geometry_builder.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/visual/services/visual_map_builder.dart';

/// Componente raíz del tablero arquitectónico espacial.
///
/// Orquesta la jerarquía estricta de capas visuales:
///   0. [DeskBackdropComponent] (Priority -10): Mesa de caoba, papel vellum y brújula N/S/E/O.
///   1. [FloorPlanComponent] (Priority 0): Suelo, alfombras, iluminación de zona y nombres.
///   2. [FurnitureLayerComponent] (Priority 10): Mobiliario 2.5D con sombras de contacto.
///   3. [WallsOverlayComponent] (Priority 20): Muros arquitectónicos continuos de doble línea.
///   4. [CellComponent]s (Priority 30): Medallones con retratos, candidatos y marcas X.
class BoardComponent extends Component {
  BoardComponent({
    required this.controller,
    required this.boardSize,
    this.victimId,
    this.onObjectInspected,
    this.onInvalidCellTapped,
    this.reducedMotion = false,
  });

  final BoardController controller;
  Vector2 boardSize;
  final String? victimId;
  final void Function(String objectId, String? label)? onObjectInspected;
  final void Function(String message)? onInvalidCellTapped;
  bool reducedMotion;

  static const _geometryBuilder = ZoneGeometryBuilder();

  static double _adaptivePadding(Vector2 viewport) {
    final shortest = viewport.x < viewport.y ? viewport.x : viewport.y;
    return (shortest * 0.042).clamp(6.0, 15.0);
  }

  DeskBackdropComponent? _deskBackdropComponent;
  FloorPlanComponent? _floorPlanComponent;
  FurnitureLayerComponent? _furnitureLayerComponent;
  WallsOverlayComponent? _wallsOverlayComponent;
  BoardEffectsComponent? _effectsComponent;
  HintHighlightComponent? _hintHighlightComponent;
  final List<List<CellComponent>> _cellComponents = [];
  final Map<String, CellPosition> _knownConfirmed = {};
  late BoardLayoutMetrics _metrics;
  late ZoneGeometryResult _geometry;
  String? _pendingHighlightedZoneId;
  HintVisualFocus? _pendingHintFocus;
  CellComponent? _hoveredCell;

  @visibleForTesting
  HintHighlightComponent? get hintHighlightComponent => _hintHighlightComponent;

  @visibleForTesting
  BoardEffectsComponent? get effectsComponent => _effectsComponent;

  @visibleForTesting
  FloorPlanComponent? get floorPlanComponent => _floorPlanComponent;

  @visibleForTesting
  CellComponent? cellComponentAt(int row, int col) {
    if (row < 0 || row >= _cellComponents.length) return null;
    if (col < 0 || col >= _cellComponents[row].length) return null;
    return _cellComponents[row][col];
  }

  @override
  Future<void> onLoad() async {
    final rows = controller.cells.length;
    final cols = controller.cells[0].length;

    _metrics = BoardLayoutMetrics.calculate(
      availableWidth: boardSize.x,
      availableHeight: boardSize.y,
      rows: rows,
      cols: cols,
      padding: _adaptivePadding(boardSize),
    );

    _geometry = _calculateGeometry(_metrics, rows, cols);

    final blocked = <CellPosition>{};
    final logicalObjectIds = <String>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cell = controller.cells[r][c];
        if (cell.isBlocked) {
          blocked.add(CellPosition(r, c));
          if (cell.objectId != null && cell.objectId!.isNotEmpty) {
            logicalObjectIds.add(cell.objectId!);
          }
        }
      }
    }

    final zoneNameCells = <String, CellPosition>{};
    for (final entry in _geometry.zoneVisualCenters.entries) {
      final col = (entry.value.dx / _geometry.cellWidth).floor().clamp(0, cols - 1);
      final row = (entry.value.dy / _geometry.cellHeight).floor().clamp(0, rows - 1);
      zoneNameCells[entry.key] = CellPosition(row, col);
    }

    final caseSeed = _buildCaseSeed(rows, cols, controller.zones.length);
    final visualPlan = VisualMapBuilder.build(
      zones: controller.zones,
      blockedCells: blocked,
      caseSeed: caseSeed,
      theme: controller.zoneTheme,
      logicalObjectIds: logicalObjectIds,
      zoneNameCells: zoneNameCells,
      suppressEmptyRoomDecorations: controller.hasObjectPresenceRule,
    );

    // 0. Capa -10: Mesa de detective y hoja de plano vellum con orientación cardinal
    final backdrop = DeskBackdropComponent(
      metrics: _metrics,
      viewportSize: boardSize.clone(),
    );
    _deskBackdropComponent = backdrop;
    await add(backdrop);

    // 1. Capa 0: Plano arquitectónico continuo
    final floorPlan = FloorPlanComponent(
      controller: controller,
      geometry: _geometry,
      visualPlan: visualPlan,
      highlightedZoneId: _pendingHighlightedZoneId,
      reducedMotion: reducedMotion,
      size: Vector2(_metrics.boardWidth, _metrics.boardHeight),
    )..position = Vector2(_metrics.offsetX, _metrics.offsetY);
    _floorPlanComponent = floorPlan;
    await add(floorPlan);

    // 2. Capa 10: Mobiliario arquitectónico 2.5D y sombras
    final furnitureLayer = FurnitureLayerComponent(
      controller: controller,
      metrics: _metrics,
      geometry: _geometry,
      visualPlan: visualPlan,
      size: Vector2(_metrics.boardWidth, _metrics.boardHeight),
    )..position = Vector2(_metrics.offsetX, _metrics.offsetY);
    _furnitureLayerComponent = furnitureLayer;
    await add(furnitureLayer);

    // 3. Capa 20: Muros arquitectónicos continuos
    final wallsOverlay = WallsOverlayComponent(
      geometry: _geometry,
      size: Vector2(_metrics.boardWidth, _metrics.boardHeight),
    )..position = Vector2(_metrics.offsetX, _metrics.offsetY);
    _wallsOverlayComponent = wallsOverlay;
    await add(wallsOverlay);

    // 4. Capa 30: Celdas interactivas
    for (var r = 0; r < rows; r++) {
      final rowList = <CellComponent>[];
      for (var c = 0; c < cols; c++) {
        final cellData = controller.cells[r][c];
        final objectLabel = cellData.objectId != null
            ? controller.getObjectLabel(cellData.objectId!)
            : null;

        final cellComp = CellComponent(
          cellData: cellData,
          onTapped: _onCellTapped,
          getActiveSuspectId: () => controller.selectedSuspect?.id,
          allSuspects: controller.suspects,
          victimId: victimId,
          objectLabel: objectLabel,
          onBlockedTapped: (objId, label) {
            NexusAudioService.instance.playSfx(NexusSfx.select);
            _effectsComponent?.triggerFurnitureInspect(CellPosition(r, c));
            onObjectInspected?.call(objId, label);
          },
          onHoverChanged: _handleCellHoverChanged,
          reducedMotion: reducedMotion,
          position: _metrics.getCellPosition(r, c),
          size: Vector2(_metrics.tileSize, _metrics.tileSize),
        );
        rowList.add(cellComp);
        await add(cellComp);
      }
      _cellComponents.add(rowList);
    }

    _syncKnownConfirmations();
    controller.version.addListener(_onControllerMutated);

    // 5. Capa 34: Efectos funcionales efímeros (Auto-X, inspección, rechazos)
    final effectsComp = BoardEffectsComponent(
      metrics: _metrics,
      viewportSize: boardSize.clone(),
      reducedMotion: reducedMotion,
    );
    _effectsComponent = effectsComp;
    await add(effectsComp);

    // 6. Capa 35: Resaltado temporal de ayudas contextuales
    final hintHighlight = HintHighlightComponent(
      metrics: _metrics,
      zones: controller.zones,
      viewportSize: boardSize.clone(),
      reducedMotion: reducedMotion,
    );
    if (_pendingHintFocus != null) {
      hintHighlight.showFocus(_pendingHintFocus!);
      _pendingHintFocus = null;
    }
    _hintHighlightComponent = hintHighlight;
    await add(hintHighlight);
  }

  void _handleCellHoverChanged(CellComponent cell, bool isHovered) {
    if (isHovered) {
      if (_hoveredCell != null && _hoveredCell != cell) {
        _hoveredCell!.clearHover();
      }
      _hoveredCell = cell;
      findGame()?.mouseCursor = SystemMouseCursors.click;
      return;
    }

    if (_hoveredCell == cell) {
      _hoveredCell = null;
      findGame()?.mouseCursor = SystemMouseCursors.basic;
    }
  }

  /// Limpia el hover activo y restaura el cursor por defecto al salir del tablero.
  void clearHoverState({bool updateCursor = true}) {
    _hoveredCell?.clearHover();
    _hoveredCell = null;
    if (!updateCursor) return;
    final game = findGame();
    if (game == null || game.mouseCursor != SystemMouseCursors.click) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return;
    }
    game.mouseCursor = SystemMouseCursors.basic;
  }

  /// Muestra un foco visual contextual para la ayuda recibida.
  void showHintVisualFocus(HintVisualFocus focus) {
    final comp = _hintHighlightComponent;
    if (comp != null) {
      comp.showFocus(focus);
    } else {
      _pendingHintFocus = focus;
    }
  }

  /// Limpia el resaltado visual temporal de ayudas.
  void clearHintVisualFocus() {
    _pendingHintFocus = null;
    _hintHighlightComponent?.clearFocus();
  }

  /// Actualiza la preferencia de movimiento reducido en todas las capas del tablero.
  void setReducedMotion(bool enabled) {
    reducedMotion = enabled;
    _floorPlanComponent?.setReducedMotion(enabled);
    _effectsComponent?.reducedMotion = enabled;
    _hintHighlightComponent?.reducedMotion = enabled;
    for (final row in _cellComponents) {
      for (final cell in row) {
        cell.setReducedMotion(enabled);
      }
    }
  }

  void _syncKnownConfirmations() {
    _knownConfirmed.clear();
    for (final s in controller.suspects) {
      final pos = controller.getConfirmedPosition(s.id);
      if (pos != null) {
        _knownConfirmed[s.id] = pos;
      }
    }
  }

  void _onControllerMutated() {
    for (final s in controller.suspects) {
      final currentPos = controller.getConfirmedPosition(s.id);
      final prevPos = _knownConfirmed[s.id];
      if (currentPos != null && currentPos != prevPos) {
        _knownConfirmed[s.id] = currentPos;
        _effectsComponent?.triggerAutoEliminationSweep(currentPos);
      } else if (currentPos == null && prevPos != null) {
        _knownConfirmed.remove(s.id);
      }
    }
  }

  @override
  void onRemove() {
    controller.version.removeListener(_onControllerMutated);
    clearHoverState();
    clearHintVisualFocus();
    _effectsComponent?.clearEffects();
    super.onRemove();
  }

  /// Resalta en el plano la habitación seleccionada desde la leyenda.
  void setHighlightedZone(String? zoneId) {
    _pendingHighlightedZoneId = zoneId;
    _floorPlanComponent?.setHighlightedZone(zoneId);
  }

  /// Recalcula métricas y reposiciona/reescala componentes cuando cambia el viewport disponible.
  void resize(Vector2 newViewportSize) {
    if (newViewportSize.x <= 0 || newViewportSize.y <= 0) return;
    boardSize = newViewportSize;

    final rows = controller.cells.length;
    final cols = controller.cells[0].length;

    _metrics = BoardLayoutMetrics.calculate(
      availableWidth: boardSize.x,
      availableHeight: boardSize.y,
      rows: rows,
      cols: cols,
      padding: _adaptivePadding(boardSize),
    );

    _geometry = _calculateGeometry(_metrics, rows, cols);

    final boardDim = Vector2(_metrics.boardWidth, _metrics.boardHeight);
    final boardOffset = Vector2(_metrics.offsetX, _metrics.offsetY);

    _deskBackdropComponent?.updateLayout(_metrics, boardSize.clone());

    _floorPlanComponent?.position = boardOffset;
    _floorPlanComponent?.updateGeometry(_geometry, boardDim);

    _furnitureLayerComponent?.position = boardOffset;
    _furnitureLayerComponent?.updateMetrics(_metrics, boardDim, _geometry);

    _wallsOverlayComponent?.position = boardOffset;
    _wallsOverlayComponent?.updateGeometry(_geometry, boardDim);

    _effectsComponent?.updateMetrics(_metrics, boardSize.clone());
    _hintHighlightComponent?.updateMetrics(_metrics, boardSize.clone());

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (r < _cellComponents.length && c < _cellComponents[r].length) {
          final cellComp = _cellComponents[r][c];
          cellComp.position = _metrics.getCellPosition(r, c);
          cellComp.size = Vector2(_metrics.tileSize, _metrics.tileSize);
        }
      }
    }
  }

  ZoneGeometryResult _calculateGeometry(BoardLayoutMetrics metrics, int rows, int cols) {
    final blocked = <CellPosition>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (controller.cells[r][c].isBlocked) {
          blocked.add(CellPosition(r, c));
        }
      }
    }

    return _geometryBuilder.build(
      rows: rows,
      columns: cols,
      zones: controller.zones,
      boardWidth: metrics.boardWidth,
      boardHeight: metrics.boardHeight,
      blockedCells: blocked,
      theme: controller.zoneTheme,
    );
  }

  void _onCellTapped(int row, int col) {
    clearHintVisualFocus();
    final cell = controller.cells[row][col];
    final prevCount = cell.candidateSuspectIds.length;
    final prevAnn = cell.annotation;

    final changed = controller.toggleMark(row, col);
    if (changed) {
      final removed = (cell.annotation == CellAnnotation.none &&
              prevAnn == CellAnnotation.eliminated) ||
          cell.candidateSuspectIds.length < prevCount;
      if (removed) {
        _effectsComponent?.triggerMarkRemoved(CellPosition(row, col));
      }
      final sfx = controller.activeTool == ToolMode.eliminated
          ? NexusSfx.eliminate
          : NexusSfx.candidate;
      NexusAudioService.instance.playSfx(sfx);
      return;
    }

    _effectsComponent?.triggerCellRejected(CellPosition(row, col));
    if (controller.activeTool == ToolMode.candidate &&
        controller.selectedSuspect == null) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
      return;
    }
    if (cell.confirmedSuspectId != null) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
      onInvalidCellTapped?.call(
        'Casilla sellada: usa «Deshacer» abajo si deseas corregirla',
      );
    } else if (controller.activeTool == ToolMode.candidate &&
        cell.annotation == CellAnnotation.eliminated) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
      onInvalidCellTapped?.call(
        'Casilla descartada con X: quita la X antes de anotar',
      );
    }
  }

  static int _buildCaseSeed(int rows, int cols, int zoneCount) {
    int seed = 0x5F3759DF;
    seed = ((seed * 31) + rows) & 0x7FFFFFFF;
    seed = ((seed * 37) + cols) & 0x7FFFFFFF;
    seed = ((seed * 41) + zoneCount) & 0x7FFFFFFF;
    return seed;
  }
}
