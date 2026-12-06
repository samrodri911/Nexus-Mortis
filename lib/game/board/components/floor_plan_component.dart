import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/zone_visual_theme.dart';
import 'package:nexus_mortis/game/board/services/zone_geometry_builder.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/visual/models/visual_map_plan.dart';
import 'package:nexus_mortis/game/visual/services/atlas_manager.dart';
import 'package:nexus_mortis/game/visual/services/floor_catalog.dart';

/// Componente responsable del plano arquitectónico base del tablero.
///
/// Se ubica en [priority = 0] (capa base del plano).
/// Dibuja en una sola pasada optimizada (con caché de [ui.Picture]):
/// 1. Papel base arquitectónico.
/// 2. Suelos texturizados mediante atlas (`floors_general`) o fallback vectorial.
/// 3. Sombreado interior sutil de habitación y resaltado interactivo de zona seleccionada.
/// 4. Alfombras confinadas dentro del perímetro de la zona.
/// 5. Nombres de habitación con auto-fit, word-wrap y contorno arquitectónico fino.
/// 6. Cuadrícula técnica sutil.
class FloorPlanComponent extends PositionComponent {
  FloorPlanComponent({
    required this.controller,
    required super.size,
    this.geometry,
    this.visualPlan,
    this.highlightedZoneId,
  }) {
    priority = 0;
  }

  final BoardController controller;
  ZoneGeometryResult? geometry;
  VisualMapPlan? visualPlan;
  String? highlightedZoneId;
  static const _geometryBuilder = ZoneGeometryBuilder();

  ui.Picture? _cachedPicture;
  Vector2? _lastRecordedSize;
  int _lastLoadedAtlasCount = -1;

  static const _colorPaperBase = NexusColors.blueprintPaper;
  static const _colorInternalGrid = NexusColors.blueprintGrid;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildCache(size);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (_lastRecordedSize != this.size) {
      _rebuildCache(this.size);
    }
  }

  /// Actualiza las dimensiones y regenera la caché gráfica del plano arquitectónico.
  void updateBoardSize(Vector2 newSize) {
    size = newSize;
    if (_lastRecordedSize != size) {
      _rebuildCache(size);
    }
  }

  /// Actualiza la geometría precalculada y regenera la caché.
  void updateGeometry(
    ZoneGeometryResult newGeometry,
    Vector2 newSize, [
    VisualMapPlan? newVisualPlan,
  ]) {
    geometry = newGeometry;
    if (newVisualPlan != null) {
      visualPlan = newVisualPlan;
    }
    size = newSize;
    _rebuildCache(size);
  }

  /// Invalida y reconstruye la caché cuando cambia el plan visual.
  void updateVisualPlan(VisualMapPlan? newPlan) {
    if (visualPlan != newPlan) {
      visualPlan = newPlan;
      _rebuildCache(size);
    }
  }

  /// Resalta visualmente una habitación seleccionada desde la leyenda de zonas.
  void setHighlightedZone(String? zoneId) {
    if (highlightedZoneId != zoneId) {
      highlightedZoneId = zoneId;
      _rebuildCache(size);
    }
  }

  void _rebuildCache(Vector2 boardSize) {
    if (controller.cells.isEmpty || controller.cells[0].isEmpty) return;
    if (boardSize.x <= 0 || boardSize.y <= 0) return;

    final rows = controller.cells.length;
    final cols = controller.cells[0].length;

    final blocked = <CellPosition>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (controller.cells[r][c].isBlocked) {
          blocked.add(CellPosition(r, c));
        }
      }
    }

    final geom = geometry ??
        _geometryBuilder.build(
          rows: rows,
          columns: cols,
          zones: controller.zones,
          boardWidth: boardSize.x,
          boardHeight: boardSize.y,
          blockedCells: blocked,
          theme: controller.zoneTheme,
        );

    final themes = <String, ZoneVisualTheme>{};
    for (int i = 0; i < controller.zones.length; i++) {
      final zone = controller.zones[i];
      final baseTheme = ZoneVisualTheme.fromZoneName(zone.name, i);
      final roomPlan = visualPlan?.forZone(zone.id);

      if (roomPlan != null) {
        themes[zone.id] = ZoneVisualTheme(
          archetype: baseTheme.archetype,
          displayName: baseTheme.displayName,
          tintColor: baseTheme.tintColor,
          accentColor: baseTheme.accentColor,
          tileType: roomPlan.floorTileType,
          icon: baseTheme.icon,
          hasRug: roomPlan.hasRug,
        );
      } else {
        themes[zone.id] = baseTheme;
      }
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, boardSize.x, boardSize.y));

    // A. Fondo base del plano arquitectónico
    canvas.drawRect(
      Rect.fromLTWH(0, 0, boardSize.x, boardSize.y),
      Paint()..color = _colorPaperBase,
    );

    // B. Texturas, alfombras y ambientación de suelo por habitación
    for (final zone in controller.zones) {
      final path = geom.zoneFloorPaths[zone.id];
      final bounds = geom.zoneBoundingBoxes[zone.id];
      final theme = themes[zone.id];
      if (path == null || bounds == null || theme == null) continue;

      final visualCenter = geom.zoneVisualCenters[zone.id] ?? geom.zoneCentroids[zone.id];
      final isHighlighted = highlightedZoneId != null && highlightedZoneId == zone.id;
      final isDimmed = highlightedZoneId != null && !isHighlighted;

      _renderRoomFloor(
        canvas: canvas,
        path: path,
        bounds: bounds,
        zone: zone,
        theme: theme,
        geom: geom,
      );

      final rugRect = geom.zoneRugRects[zone.id];
      if (theme.hasRug && rugRect != null) {
        theme.renderRug(
          canvas,
          path,
          rugRect,
          geom.cellWidth,
          geom.cellHeight,
        );
      }

      // Atenuación suave de zonas no seleccionadas o iluminación dorada de zona activa
      if (isDimmed) {
        canvas.save();
        canvas.clipPath(path);
        canvas.drawRect(
          bounds,
          Paint()..color = const Color(0x2218120E),
        );
        canvas.restore();
      } else if (isHighlighted) {
        canvas.save();
        canvas.clipPath(path);
        canvas.drawRect(
          bounds,
          Paint()..color = theme.accentColor.withAlpha(34),
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = theme.accentColor.withAlpha(195)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5,
        );
        canvas.restore();
      }

      if (visualCenter != null) {
        theme.renderRoomWatermark(
          canvas: canvas,
          visualCenter: visualCenter,
          roomBounds: bounds,
          cellWidth: geom.cellWidth,
          cellHeight: geom.cellHeight,
          roomClipPath: path,
        );
      }
    }

    // C. Cuadrícula técnica arquitectónica sutil en aristas internas
    final gridWidth = (geom.cellWidth * 0.015).clamp(0.8, 1.15);
    final gridPaint = Paint()
      ..color = _colorInternalGrid.withAlpha(165)
      ..style = PaintingStyle.stroke
      ..strokeWidth = gridWidth;

    for (int r = 1; r < rows; r++) {
      final y = r * geom.cellHeight;
      canvas.drawLine(Offset(0, y), Offset(boardSize.x, y), gridPaint);
    }
    for (int c = 1; c < cols; c++) {
      final x = c * geom.cellWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, boardSize.y), gridPaint);
    }

    _cachedPicture?.dispose();
    _cachedPicture = recorder.endRecording();
    _lastRecordedSize = boardSize.clone();
    _lastLoadedAtlasCount = AtlasManager.instance.loadedAtlasIds.length;
  }

  void _renderRoomFloor({
    required Canvas canvas,
    required ui.Path path,
    required Rect bounds,
    required ZoneData zone,
    required ZoneVisualTheme theme,
    required ZoneGeometryResult geom,
  }) {
    final roomPlan = visualPlan?.forZone(zone.id);
    final tileType = roomPlan?.floorTileType ?? theme.tileType;
    final floorEntry = FloorCatalog.instance.getFloorForTileType(tileType);

    if (floorEntry.hasSprite) {
      final sprite = AtlasManager.instance.getSprite(
        floorEntry.atlasId!,
        floorEntry.regionName!,
      );
      if (sprite != null && sprite.srcSize.x > 0 && sprite.srcSize.y > 0) {
        canvas.save();
        canvas.clipPath(path);

        // Tinte cromático arquitectónico base de la habitación
        canvas.drawRect(bounds, Paint()..color = theme.tintColor);

        // Textura de suelo del atlas mezclada suavemente para preservar legibilidad máxima
        final floorPaint = Paint()..color = const Color(0xBAFFFFFF);
        for (final cell in zone.cells) {
          final cellRect = Rect.fromLTWH(
            cell.col * geom.cellWidth,
            cell.row * geom.cellHeight,
            geom.cellWidth,
            geom.cellHeight,
          );
          sprite.renderRect(canvas, cellRect, overridePaint: floorPaint);
        }

        // Oclusión ambiental perimetral interior junto a los muros
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0x20221810)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2,
        );

        canvas.restore();
        return;
      }
    }

    theme.renderFloorTexture(canvas, path, bounds, geom.cellWidth);
  }

  @override
  void render(Canvas canvas) {
    if (_lastLoadedAtlasCount != AtlasManager.instance.loadedAtlasCount) {
      _rebuildCache(size);
    }
    if (_cachedPicture != null) {
      canvas.drawPicture(_cachedPicture!);
    }
  }

  @override
  void onRemove() {
    _cachedPicture?.dispose();
    _cachedPicture = null;
    super.onRemove();
  }
}
