import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/game/board/components/cell_component.dart';
import 'package:nexus_mortis/game/board/components/desk_backdrop_component.dart';
import 'package:nexus_mortis/game/board/components/floor_plan_component.dart';
import 'package:nexus_mortis/game/board/components/furniture_layer_component.dart';
import 'package:nexus_mortis/game/board/components/walls_overlay_component.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/board/services/zone_geometry_builder.dart';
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
  });

  final BoardController controller;
  Vector2 boardSize;
  final String? victimId;
  final void Function(String objectId, String? label)? onObjectInspected;

  static const _geometryBuilder = ZoneGeometryBuilder();

  static double _adaptivePadding(Vector2 viewport) {
    final shortest = viewport.x < viewport.y ? viewport.x : viewport.y;
    return (shortest * 0.042).clamp(6.0, 15.0);
  }

  DeskBackdropComponent? _deskBackdropComponent;
  FloorPlanComponent? _floorPlanComponent;
  FurnitureLayerComponent? _furnitureLayerComponent;
  WallsOverlayComponent? _wallsOverlayComponent;
  final List<List<CellComponent>> _cellComponents = [];
  late BoardLayoutMetrics _metrics;
  late ZoneGeometryResult _geometry;
  String? _pendingHighlightedZoneId;
  CellComponent? _hoveredCell;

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
            onObjectInspected?.call(objId, label);
          },
          onHoverChanged: _handleCellHoverChanged,
          position: _metrics.getCellPosition(r, c),
          size: Vector2(_metrics.tileSize, _metrics.tileSize),
        );
        rowList.add(cellComp);
        await add(cellComp);
      }
      _cellComponents.add(rowList);
    }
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
  void clearHoverState() {
    _hoveredCell?.clearHover();
    _hoveredCell = null;
    findGame()?.mouseCursor = SystemMouseCursors.basic;
  }

  @override
  void onRemove() {
    clearHoverState();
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
    final changed = controller.toggleMark(row, col);
    if (changed) {
      final sfx = controller.activeTool == ToolMode.eliminated
          ? NexusSfx.eliminate
          : NexusSfx.candidate;
      NexusAudioService.instance.playSfx(sfx);
    } else if (controller.activeTool == ToolMode.candidate &&
        controller.selectedSuspect == null) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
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
