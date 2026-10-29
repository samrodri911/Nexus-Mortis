import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:nexus_mortis/game/board/components/architectural_furniture_renderer.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/board/services/decorative_furniture_evaluator.dart';
import 'package:nexus_mortis/game/board/services/zone_geometry_builder.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/visual/models/visual_map_plan.dart';
import 'package:nexus_mortis/game/visual/services/atlas_manager.dart';
import 'package:nexus_mortis/game/visual/services/atlas_registry.dart';
import 'package:nexus_mortis/game/visual/services/decoration_catalog.dart';
import 'package:nexus_mortis/game/visual/services/furniture_catalog.dart';
import 'package:nexus_mortis/game/visual/utils/sprite_layout_helper.dart';

/// Componente responsable de renderizar el mobiliario arquitectónico en capa 2.5D.
///
/// Se ubica en [priority = 10], por encima del suelo y alfombras (priority = 0),
/// pero por debajo de los muros continuos (priority = 20) y de las marcas
/// interactivas del jugador (priority = 30).
///
/// Dibuja:
/// 1. Mobiliario decorativo temático sutil (con densidad controlada y safe margins).
/// 2. Objetos lógicos 2.5D con sombras proyectadas y trazo de contorno nítido.
///
/// Prioriza sprites de [FurnitureCatalog] y [AtlasManager]. Si un sprite o atlas
/// no está disponible, realiza fallback transparente e inmediato a
/// [ArchitecturalFurnitureRenderer].
/// Optimizado con caché de [ui.Picture].
class FurnitureLayerComponent extends PositionComponent {
  FurnitureLayerComponent({
    required this.controller,
    required this.metrics,
    this.geometry,
    this.visualPlan,
    required super.size,
  }) {
    priority = 10;
  }

  final BoardController controller;
  BoardLayoutMetrics metrics;
  ZoneGeometryResult? geometry;
  VisualMapPlan? visualPlan;

  static const _furnitureRenderer = ArchitecturalFurnitureRenderer();
  static const _decorativeEvaluator = DecorativeFurnitureEvaluator();

  ui.Picture? _cachedPicture;
  Vector2? _lastRecordedSize;
  int _lastLoadedAtlasCount = -1;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildCache(size);

    // Asegurar que todos los atlas con regiones registradas estén precargados
    // y regenerar la caché gráfica si se cargaron nuevos atlas.
    try {
      await AtlasRegistry.instance.preloadAll(AtlasManager.instance);
      if (AtlasManager.instance.loadedAtlasIds.length != _lastLoadedAtlasCount) {
        _rebuildCache(size);
      }
    } catch (_) {
      // Fallback garantizado: ArchitecturalFurnitureRenderer se mantiene activo.
    }
  }

  /// Invalida y regenera inmediatamente la caché gráfica de mobiliario.
  void invalidateCache() {
    _rebuildCache(size);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (_lastRecordedSize != this.size) {
      _rebuildCache(this.size);
    }
  }

  /// Actualiza las métricas, geometría y opcionalmente el plan visual, regenerando la caché.
  void updateMetrics(
    BoardLayoutMetrics newMetrics,
    Vector2 newSize, [
    ZoneGeometryResult? newGeometry,
    VisualMapPlan? newVisualPlan,
  ]) {
    metrics = newMetrics;
    if (newGeometry != null) {
      geometry = newGeometry;
    }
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

  void _rebuildCache(Vector2 boardSize) {
    if (controller.cells.isEmpty || controller.cells[0].isEmpty) return;
    if (boardSize.x <= 0 || boardSize.y <= 0) return;

    final rows = controller.cells.length;
    final cols = controller.cells[0].length;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, boardSize.x, boardSize.y));

    // Detectar celdas bloqueadas por objetos lógicos
    final blocked = <CellPosition>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (controller.cells[r][c].isBlocked) {
          blocked.add(CellPosition(r, c));
        }
      }
    }

    // 1. Mobiliario decorativo temático sutil (capa base de mobiliario)
    // Si hay VisualMapPlan, sus decoraciones son la fuente de verdad visual.
    // De lo contrario, se usa el evaluador decorativo existente como fallback.
    if (visualPlan != null) {
      for (final room in visualPlan!.rooms.values) {
        for (final placement in room.decorations) {
          final pos = metrics.getCellPosition(placement.row, placement.col);
          final localX = pos.x - metrics.offsetX;
          final localY = pos.y - metrics.offsetY;

          _renderFurnitureItem(
            canvas: canvas,
            objectId: placement.objectId,
            cellRect: Rect.fromLTWH(localX, localY, metrics.tileSize, metrics.tileSize),
            tileSize: metrics.tileSize,
            isDecorative: true,
          );
        }
      }
    } else {
      final decorativeItems = _decorativeEvaluator.evaluate(
        rows: rows,
        columns: cols,
        zones: controller.zones,
        blockedCells: blocked,
        zoneVisualCenters: geometry?.zoneVisualCenters ?? const {},
        zoneRugRects: geometry?.zoneRugRects ?? const {},
        theme: controller.zoneTheme,
        cellWidth: metrics.tileSize,
        cellHeight: metrics.tileSize,
      );

      for (final item in decorativeItems) {
        final pos = metrics.getCellPosition(item.position.row, item.position.col);
        final localX = pos.x - metrics.offsetX;
        final localY = pos.y - metrics.offsetY;

        _renderFurnitureItem(
          canvas: canvas,
          objectId: item.objectId,
          cellRect: Rect.fromLTWH(localX, localY, metrics.tileSize, metrics.tileSize),
          tileSize: metrics.tileSize,
          isDecorative: true,
        );
      }
    }

    // 2. Objetos lógicos del caso (capa principal con contornos nítidos)
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cellData = controller.cells[r][c];
        if (!cellData.isBlocked) continue;

        final pos = metrics.getCellPosition(r, c);
        // Ajuste relativo a la posición local del componente (offsetX, offsetY)
        final localX = pos.x - metrics.offsetX;
        final localY = pos.y - metrics.offsetY;

        final objectLabel = cellData.objectId != null
            ? controller.getObjectLabel(cellData.objectId!)
            : null;

        _renderFurnitureItem(
          canvas: canvas,
          objectId: cellData.objectId ?? '',
          objectLabel: objectLabel,
          cellRect: Rect.fromLTWH(localX, localY, metrics.tileSize, metrics.tileSize),
          tileSize: metrics.tileSize,
          isDecorative: false,
        );
      }
    }

    _cachedPicture?.dispose();
    _cachedPicture = recorder.endRecording();
    _lastRecordedSize = boardSize.clone();
    _lastLoadedAtlasCount = AtlasManager.instance.loadedAtlasIds.length;
  }

  void _renderFurnitureItem({
    required Canvas canvas,
    required String objectId,
    String? objectLabel,
    required Rect cellRect,
    required double tileSize,
    required bool isDecorative,
  }) {
    // 1. Intentar resolver sprite desde FurnitureCatalog.
    // Los sprites de FurnitureCatalog quedan reservados a objetos lógicos: una
    // decoración nunca reutiliza el sprite de un mueble mencionable en una pista
    // (p. ej. 'obj_mesa_cultivo' no debe parecer la 'Mesa' lógica).
    final entry = isDecorative
        ? null
        : FurnitureCatalog.instance
            .findEntryForLogicalObject(objectId, label: objectLabel);
    if (entry != null) {
      final sprite =
          AtlasManager.instance.getSprite(entry.atlasId, entry.regionName);
      if (sprite != null) {
        final destRect = SpriteLayoutHelper.calculateDestRect(
          cellRect: cellRect,
          srcWidth: sprite.srcSize.x,
          srcHeight: sprite.srcSize.y,
          fillRatio: entry.defaultScaleRatio,
        );

        // Sombra de contacto sutil en el suelo bajo el mueble
        if (SpriteLayoutHelper.shouldHaveContactShadow(objectId, category: entry.category)) {
          final shadowRect = SpriteLayoutHelper.calculateContactShadowRect(
            destRect: destRect,
            cellRect: cellRect,
          );
          final shadowPaint = Paint()
            ..color = const Color(0x30000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
          canvas.drawOval(shadowRect, shadowPaint);
        }

        final paint = isDecorative
            ? (Paint()..color = const Color(0xDDFFFFFF))
            : null;
        sprite.renderRect(canvas, destRect, overridePaint: paint);
        return;
      }
    }

    // 1b. Si es decorativo, intentar resolver desde DecorationCatalog
    if (isDecorative) {
      final decEntry =
          DecorationCatalog.instance.findEntryForDecoration(objectId);
      if (decEntry != null) {
        final sprite = AtlasManager.instance
            .getSprite(decEntry.atlasId, decEntry.regionName);
        if (sprite != null) {
          final destRect = SpriteLayoutHelper.calculateDestRect(
            cellRect: cellRect,
            srcWidth: sprite.srcSize.x,
            srcHeight: sprite.srcSize.y,
            fillRatio: decEntry.defaultScaleRatio,
          );

          // Sombra de contacto sutil para utilería decorativa de suelo
          if (SpriteLayoutHelper.shouldHaveContactShadow(objectId, category: decEntry.category)) {
            final shadowRect = SpriteLayoutHelper.calculateContactShadowRect(
              destRect: destRect,
              cellRect: cellRect,
            );
            final shadowPaint = Paint()
              ..color = const Color(0x30000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
            canvas.drawOval(shadowRect, shadowPaint);
          }

          final paint = Paint()..color = const Color(0xDDFFFFFF);
          sprite.renderRect(canvas, destRect, overridePaint: paint);
          return;
        }
      }
    }

    // 2. Fallback garantizado a ArchitecturalFurnitureRenderer
    _furnitureRenderer.render(
      canvas: canvas,
      objectId: objectId,
      objectLabel: objectLabel,
      cellRect: cellRect,
      tileSize: tileSize,
      isDecorative: isDecorative,
    );
  }

  @override
  void render(Canvas canvas) {
    if (_lastLoadedAtlasCount != AtlasManager.instance.loadedAtlasIds.length) {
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
