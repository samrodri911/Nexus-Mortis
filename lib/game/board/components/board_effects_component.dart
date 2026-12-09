import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';

enum BoardEffectKind {
  autoEliminationSweep,
  furnitureInspect,
  cellRejected,
  markRemoved,
}

class _ActiveBoardEffect {
  _ActiveBoardEffect({
    required this.kind,
    required this.cell,
    required this.duration,
  });

  final BoardEffectKind kind;
  final CellPosition cell;
  final double duration;
  double elapsed = 0.0;

  double get progress =>
      duration <= 0 ? 1.0 : (elapsed / duration).clamp(0.0, 1.0);
}

/// Capa vectorial efímera (`priority = 34`) para feedback funcional sobre el tablero.
///
/// Dibuja barridos de Auto-X, pulsos de inspección de muebles, avisos de celda
/// rechazada y retiradas de marca sin invalidar cachés `ui.Picture`.
class BoardEffectsComponent extends PositionComponent {
  BoardEffectsComponent({
    required this._metrics,
    required Vector2 viewportSize,
    this.reducedMotion = false,
  }) : super(position: Vector2.zero(), size: viewportSize) {
    priority = 34;
  }

  BoardLayoutMetrics _metrics;
  bool reducedMotion;
  final List<_ActiveBoardEffect> _effects = [];

  final ui.Paint _fillPaint = ui.Paint()..style = ui.PaintingStyle.fill;
  final ui.Paint _strokePaint = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeJoin = ui.StrokeJoin.round;

  @visibleForTesting
  int get activeEffectCount => _effects.length;

  @visibleForTesting
  bool hasEffectOfKind(BoardEffectKind kind) =>
      _effects.any((e) => e.kind == kind);

  void updateMetrics(BoardLayoutMetrics metrics, Vector2 viewportSize) {
    _metrics = metrics;
    size = viewportSize;
  }

  void clearEffects() {
    _effects.clear();
  }

  /// Barrido breve sobre fila y columna al confirmar y disparar Auto-X.
  void triggerAutoEliminationSweep(CellPosition origin) {
    _enqueue(
      BoardEffectKind.autoEliminationSweep,
      origin,
      reducedMotion ? 0.22 : 0.34,
    );
  }

  /// Anillo breve de latón sobre un mueble tocado para inspección.
  void triggerFurnitureInspect(CellPosition cell) {
    _enqueue(
      BoardEffectKind.furnitureInspect,
      cell,
      reducedMotion ? 0.20 : 0.28,
    );
  }

  /// Destello carmín breve cuando se toca una celda rechazada o sin sospechoso.
  void triggerCellRejected(CellPosition cell) {
    _enqueue(
      BoardEffectKind.cellRejected,
      cell,
      reducedMotion ? 0.20 : 0.26,
    );
  }

  /// Pulso neutro breve al retirar un candidato o una X manual.
  void triggerMarkRemoved(CellPosition cell) {
    if (reducedMotion) return;
    _enqueue(BoardEffectKind.markRemoved, cell, 0.18);
  }

  void _enqueue(BoardEffectKind kind, CellPosition cell, double duration) {
    _effects.removeWhere((e) => e.kind == kind && e.cell == cell);
    _effects.add(
      _ActiveBoardEffect(kind: kind, cell: cell, duration: duration),
    );
  }

  @override
  void onRemove() {
    clearEffects();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_effects.isEmpty) return;
    for (int i = _effects.length - 1; i >= 0; i--) {
      final effect = _effects[i];
      effect.elapsed += dt;
      if (effect.elapsed >= effect.duration) {
        _effects.removeAt(i);
      }
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (_effects.isEmpty || _metrics.tileSize <= 0) return;

    for (final effect in _effects) {
      final t = effect.progress;
      final fade = reducedMotion ? (1.0 - t * 0.4) : (1.0 - t);

      switch (effect.kind) {
        case BoardEffectKind.autoEliminationSweep:
          _renderAutoSweep(canvas, effect.cell, t, fade);
          break;
        case BoardEffectKind.furnitureInspect:
          _renderCellPulse(
            canvas,
            effect.cell,
            NexusColors.brassBright,
            t,
            fade,
            maxExpandFactor: 0.12,
          );
          break;
        case BoardEffectKind.cellRejected:
          _renderCellRejected(canvas, effect.cell, t, fade);
          break;
        case BoardEffectKind.markRemoved:
          _renderCellPulse(
            canvas,
            effect.cell,
            NexusColors.textParchment,
            t,
            fade * 0.7,
            maxExpandFactor: 0.06,
          );
          break;
      }
    }
  }

  ui.Rect _cellRect(CellPosition cell) {
    final pos = _metrics.getCellPosition(cell.row, cell.col);
    return ui.Rect.fromLTWH(pos.x, pos.y, _metrics.tileSize, _metrics.tileSize);
  }

  void _renderAutoSweep(
    ui.Canvas canvas,
    CellPosition origin,
    double t,
    double fade,
  ) {
    final tile = _metrics.tileSize;
    if (origin.row >= 0 && origin.row < _metrics.rows) {
      final rowRect = ui.Rect.fromLTWH(
        _metrics.offsetX,
        _metrics.offsetY + origin.row * tile,
        _metrics.boardWidth,
        tile,
      );
      _fillPaint.color = NexusColors.brassPrimary.withAlpha((34 * fade).round());
      canvas.drawRect(rowRect, _fillPaint);
      _strokePaint
        ..color = NexusColors.brassBright.withAlpha((130 * fade).round())
        ..strokeWidth = 1.4;
      canvas.drawRect(rowRect.deflate(1.0), _strokePaint);
    }

    if (origin.col >= 0 && origin.col < _metrics.cols) {
      final colRect = ui.Rect.fromLTWH(
        _metrics.offsetX + origin.col * tile,
        _metrics.offsetY,
        tile,
        _metrics.boardHeight,
      );
      _fillPaint.color = NexusColors.brassPrimary.withAlpha((34 * fade).round());
      canvas.drawRect(colRect, _fillPaint);
      _strokePaint
        ..color = NexusColors.brassBright.withAlpha((130 * fade).round())
        ..strokeWidth = 1.4;
      canvas.drawRect(colRect.deflate(1.0), _strokePaint);
    }

    if (!reducedMotion) {
      final ringRect = _cellRect(origin).inflate(_metrics.tileSize * 0.18 * t);
      _strokePaint
        ..color = NexusColors.emeraldBright.withAlpha((210 * fade).round())
        ..strokeWidth = 2.2;
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(ringRect, const ui.Radius.circular(6)),
        _strokePaint,
      );
    }
  }

  void _renderCellPulse(
    ui.Canvas canvas,
    CellPosition cell,
    ui.Color color,
    double t,
    double fade, {
    required double maxExpandFactor,
  }) {
    if (cell.row < 0 ||
        cell.row >= _metrics.rows ||
        cell.col < 0 ||
        cell.col >= _metrics.cols) {
      return;
    }
    final expand = reducedMotion ? 0.0 : _metrics.tileSize * maxExpandFactor * t;
    final rect = _cellRect(cell).deflate(2.0).inflate(expand);
    final rrect = ui.RRect.fromRectAndRadius(rect, const ui.Radius.circular(5));

    _fillPaint.color = color.withAlpha((38 * fade).round());
    canvas.drawRRect(rrect, _fillPaint);

    _strokePaint
      ..color = color.withAlpha((220 * fade).round())
      ..strokeWidth = 2.2;
    canvas.drawRRect(rrect, _strokePaint);
  }

  void _renderCellRejected(
    ui.Canvas canvas,
    CellPosition cell,
    double t,
    double fade,
  ) {
    if (cell.row < 0 ||
        cell.row >= _metrics.rows ||
        cell.col < 0 ||
        cell.col >= _metrics.cols) {
      return;
    }
    final shakeDx = reducedMotion
        ? 0.0
        : math.sin(t * math.pi * 4) * (_metrics.tileSize * 0.05) * (1.0 - t);
    final rect = _cellRect(cell).deflate(2.0).shift(ui.Offset(shakeDx, 0));
    final rrect = ui.RRect.fromRectAndRadius(rect, const ui.Radius.circular(5));

    _fillPaint.color = NexusColors.waxBright.withAlpha((55 * fade).round());
    canvas.drawRRect(rrect, _fillPaint);

    _strokePaint
      ..color = NexusColors.waxBright.withAlpha((230 * fade).round())
      ..strokeWidth = 2.4;
    canvas.drawRRect(rrect, _strokePaint);
  }
}
