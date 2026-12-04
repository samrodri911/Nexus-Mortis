import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:nexus_mortis/game/board/services/zone_geometry_builder.dart';

/// Componente responsable de renderizar los muros continuos del plano arquitectónico.
///
/// Se ubica en [priority = 20], por encima del suelo, alfombras y mobiliario,
/// representando muros arquitectónicos de doble línea con sombra proyectada,
/// núcleo de mampostería cálida y pilares de intersección limpios.
class WallsOverlayComponent extends PositionComponent {
  WallsOverlayComponent({
    required this.geometry,
    required super.size,
  }) {
    priority = 20;
  }

  ZoneGeometryResult geometry;
  ui.Picture? _cachedPicture;
  Vector2? _lastRecordedSize;

  static const _colorWallShadow = ui.Color(0x361A110B);
  static const _colorOuterCasing = ui.Color(0xFF1A1411);
  static const _colorInteriorCore = ui.Color(0xFF544337);
  static const _colorExteriorCore = ui.Color(0xFF3E3026);
  static const _colorCornerPillar = ui.Color(0xFF8C7248);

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

  /// Actualiza la geometría y regenera la caché gráfica de muros.
  void updateGeometry(ZoneGeometryResult newGeometry, Vector2 newSize) {
    geometry = newGeometry;
    size = newSize;
    _rebuildCache(size);
  }

  void _rebuildCache(Vector2 boardSize) {
    if (boardSize.x <= 0 || boardSize.y <= 0) return;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, boardSize.x, boardSize.y));

    final wallThickness = (geometry.cellWidth * 0.085).clamp(4.2, 6.6);
    final exteriorThickness = wallThickness + 1.2;

    final interiorPath = _buildPath(geometry.interiorWalls);
    final exteriorPath = _buildPath(geometry.exteriorWalls);

    // 1. Sombra ambiental proyectada por los muros sobre el suelo
    final shadowPaint = Paint()
      ..color = _colorWallShadow
      ..style = PaintingStyle.stroke
      ..strokeWidth = wallThickness + 2.0
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8);

    if (geometry.interiorWalls.isNotEmpty) {
      canvas.drawPath(interiorPath.shift(const Offset(1.2, 1.8)), shadowPaint);
    }
    if (geometry.exteriorWalls.isNotEmpty) {
      canvas.drawPath(exteriorPath.shift(const Offset(1.2, 1.8)), shadowPaint);
    }

    // 2. Trazo estructural exterior oscuro (muros divisorios y perimetrales)
    if (geometry.interiorWalls.isNotEmpty) {
      canvas.drawPath(
        interiorPath,
        Paint()
          ..color = _colorOuterCasing
          ..style = PaintingStyle.stroke
          ..strokeWidth = wallThickness
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    }

    if (geometry.exteriorWalls.isNotEmpty) {
      canvas.drawPath(
        exteriorPath,
        Paint()
          ..color = _colorOuterCasing
          ..style = PaintingStyle.stroke
          ..strokeWidth = exteriorThickness
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    }

    // 3. Núcleo arquitectónico interior (doble línea de plano técnico, evita bloques negros planos)
    if (geometry.interiorWalls.isNotEmpty) {
      canvas.drawPath(
        interiorPath,
        Paint()
          ..color = _colorInteriorCore
          ..style = PaintingStyle.stroke
          ..strokeWidth = (wallThickness * 0.40).clamp(1.4, 2.5)
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    }

    if (geometry.exteriorWalls.isNotEmpty) {
      canvas.drawPath(
        exteriorPath,
        Paint()
          ..color = _colorExteriorCore
          ..style = PaintingStyle.stroke
          ..strokeWidth = (exteriorThickness * 0.42).clamp(1.6, 2.8)
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    }

    // 4. Pilares arquitectónicos discretos en las 4 esquinas exteriores del edificio
    final pillarSize = exteriorThickness * 1.15;
    final corners = [
      const Offset(0, 0),
      Offset(boardSize.x, 0),
      Offset(0, boardSize.y),
      Offset(boardSize.x, boardSize.y),
    ];
    for (final pt in corners) {
      final rect = Rect.fromCenter(center: pt, width: pillarSize, height: pillarSize);
      canvas.drawRect(rect, Paint()..color = _colorOuterCasing);
      canvas.drawRect(
        rect.deflate(pillarSize * 0.28),
        Paint()..color = _colorCornerPillar,
      );
    }

    _cachedPicture?.dispose();
    _cachedPicture = recorder.endRecording();
    _lastRecordedSize = boardSize.clone();
  }

  Path _buildPath(List<WallSegment> walls) {
    final path = Path();
    for (final wall in walls) {
      path.moveTo(wall.start.dx, wall.start.dy);
      path.lineTo(wall.end.dx, wall.end.dy);
    }
    return path;
  }

  @override
  void render(Canvas canvas) {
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
