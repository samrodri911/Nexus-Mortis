import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';

/// Capa temporal de retroalimentación visual para ayudas sobre el tablero Flame.
///
/// Dibuja pulsos y guías ligeras (celda, error, objeto, zona, fila, columna o
/// enlace espacial) sin invalidar las cachés `ui.Picture` del resto de capas.
class HintHighlightComponent extends PositionComponent {
  HintHighlightComponent({
    required this._metrics,
    required this.zones,
    required Vector2 viewportSize,
    this.reducedMotion = false,
  }) : super(position: Vector2.zero(), size: viewportSize) {
    priority = 35;
  }

  static const double defaultDurationSeconds = 3.5;

  BoardLayoutMetrics _metrics;
  final List<ZoneData> zones;
  bool reducedMotion;

  HintVisualFocus? _activeFocus;
  double _elapsed = 0.0;

  final ui.Paint _fillPaint = ui.Paint()..style = ui.PaintingStyle.fill;
  final ui.Paint _strokePaint = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeJoin = ui.StrokeJoin.round;
  final ui.Paint _linkPaint = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeWidth = 2.0;

  bool get isActive => _activeFocus != null;
  HintVisualFocus? get activeFocus => _activeFocus;

  void showFocus(HintVisualFocus focus) {
    _activeFocus = focus;
    _elapsed = 0.0;
  }

  void clearFocus() {
    _activeFocus = null;
    _elapsed = 0.0;
  }

  void updateMetrics(BoardLayoutMetrics metrics, Vector2 viewportSize) {
    _metrics = metrics;
    size = viewportSize;
  }

  @override
  void onRemove() {
    clearFocus();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_activeFocus == null) return;
    _elapsed += dt;
    if (_elapsed >= defaultDurationSeconds) {
      clearFocus();
    }
  }

  @override
  void render(ui.Canvas canvas) {
    final focus = _activeFocus;
    final tileSize = _metrics.tileSize;
    if (focus == null || tileSize <= 0) return;

    final fadeOut = _elapsed > defaultDurationSeconds - 0.8
        ? ((defaultDurationSeconds - _elapsed) / 0.8).clamp(0.0, 1.0)
        : 1.0;
    final fadeIn = reducedMotion
        ? 1.0
        : (_elapsed < 0.18 ? (_elapsed / 0.18).clamp(0.0, 1.0) : 1.0);
    final pulse = reducedMotion
        ? 0.90
        : 0.65 + 0.35 * math.sin(_elapsed * 5.2);
    final intensity = fadeIn * fadeOut * pulse;

    final baseColor = focus.kind == HintFocusKind.errorCell
        ? NexusColors.waxBright
        : NexusColors.brassBright;

    switch (focus.kind) {
      case HintFocusKind.cell:
      case HintFocusKind.objectCell:
      case HintFocusKind.errorCell:
        if (focus.cell != null) {
          _drawCellHighlight(canvas, focus.cell!, baseColor, intensity);
        }
        if (focus.relatedCell != null) {
          _drawCellHighlight(
            canvas,
            focus.relatedCell!,
            NexusColors.brassPrimary,
            intensity * 0.85,
          );
          if (focus.cell != null) {
            _drawDashedLink(
              canvas,
              focus.cell!,
              focus.relatedCell!,
              baseColor,
              intensity,
            );
          }
        }
        break;

      case HintFocusKind.row:
        if (focus.row != null &&
            focus.row! >= 0 &&
            focus.row! < _metrics.rows) {
          final rect = ui.Rect.fromLTWH(
            _metrics.offsetX,
            _metrics.offsetY + (focus.row! * tileSize),
            _metrics.boardWidth,
            tileSize,
          );
          _drawBandHighlight(canvas, rect, baseColor, intensity);
        }
        if (focus.cell != null) {
          _drawCellHighlight(canvas, focus.cell!, baseColor, intensity);
        }
        break;

      case HintFocusKind.column:
        if (focus.col != null &&
            focus.col! >= 0 &&
            focus.col! < _metrics.cols) {
          final rect = ui.Rect.fromLTWH(
            _metrics.offsetX + (focus.col! * tileSize),
            _metrics.offsetY,
            tileSize,
            _metrics.boardHeight,
          );
          _drawBandHighlight(canvas, rect, baseColor, intensity);
        }
        if (focus.cell != null) {
          _drawCellHighlight(canvas, focus.cell!, baseColor, intensity);
        }
        break;

      case HintFocusKind.zone:
        if (focus.zoneId != null) {
          _drawZoneHighlight(canvas, focus.zoneId!, baseColor, intensity);
        }
        break;

      case HintFocusKind.spatialLink:
        if (focus.cell != null) {
          _drawCellHighlight(canvas, focus.cell!, baseColor, intensity);
        }
        if (focus.relatedCell != null) {
          _drawCellHighlight(
            canvas,
            focus.relatedCell!,
            NexusColors.tealBright,
            intensity,
          );
        }
        if (focus.cell != null && focus.relatedCell != null) {
          _drawDashedLink(
            canvas,
            focus.cell!,
            focus.relatedCell!,
            NexusColors.brassBright,
            intensity,
          );
        }
        break;
    }
  }

  ui.Rect _cellRect(CellPosition cell) {
    final pos = _metrics.getCellPosition(cell.row, cell.col);
    return ui.Rect.fromLTWH(pos.x, pos.y, _metrics.tileSize, _metrics.tileSize);
  }

  void _drawCellHighlight(
    ui.Canvas canvas,
    CellPosition cell,
    ui.Color color,
    double intensity,
  ) {
    if (cell.row < 0 ||
        cell.row >= _metrics.rows ||
        cell.col < 0 ||
        cell.col >= _metrics.cols) {
      return;
    }
    final inset = math.max(1.5, _metrics.tileSize * 0.05);
    final rect = _cellRect(cell).deflate(inset);
    final rrect = ui.RRect.fromRectAndRadius(rect, const ui.Radius.circular(5.0));

    _fillPaint.color = color.withAlpha((46 * intensity).round());
    canvas.drawRRect(rrect, _fillPaint);

    _strokePaint
      ..color = color.withAlpha((235 * intensity).round())
      ..strokeWidth = 2.6;
    canvas.drawRRect(rrect, _strokePaint);
  }

  void _drawBandHighlight(
    ui.Canvas canvas,
    ui.Rect rect,
    ui.Color color,
    double intensity,
  ) {
    final rrect = ui.RRect.fromRectAndRadius(
      rect.deflate(1.5),
      const ui.Radius.circular(4.0),
    );
    _fillPaint.color = color.withAlpha((34 * intensity).round());
    canvas.drawRRect(rrect, _fillPaint);

    _strokePaint
      ..color = color.withAlpha((210 * intensity).round())
      ..strokeWidth = 2.0;
    canvas.drawRRect(rrect, _strokePaint);
  }

  void _drawZoneHighlight(
    ui.Canvas canvas,
    String zoneId,
    ui.Color color,
    double intensity,
  ) {
    for (final z in zones) {
      if (z.id != zoneId) continue;
      _fillPaint.color = color.withAlpha((38 * intensity).round());
      _strokePaint
        ..color = color.withAlpha((185 * intensity).round())
        ..strokeWidth = 1.6;
      for (final cell in z.cells) {
        if (cell.row < 0 ||
            cell.row >= _metrics.rows ||
            cell.col < 0 ||
            cell.col >= _metrics.cols) {
          continue;
        }
        final rect = _cellRect(cell).deflate(1.0);
        canvas.drawRect(rect, _fillPaint);
        canvas.drawRect(rect, _strokePaint);
      }
      break;
    }
  }

  void _drawDashedLink(
    ui.Canvas canvas,
    CellPosition from,
    CellPosition to,
    ui.Color color,
    double intensity,
  ) {
    final start = _cellRect(from).center;
    final end = _cellRect(to).center;
    final delta = end - start;
    final dist = delta.distance;
    if (dist <= 4.0) return;

    final dir = delta / dist;
    _linkPaint.color = color.withAlpha((220 * intensity).round());

    const dashLen = 6.0;
    const gapLen = 5.0;
    double traveled = 0.0;
    while (traveled < dist) {
      final segEnd = math.min(dist, traveled + dashLen);
      canvas.drawLine(start + dir * traveled, start + dir * segEnd, _linkPaint);
      traveled += dashLen + gapLen;
    }
  }
}
