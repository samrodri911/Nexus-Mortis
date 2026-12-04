import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/services/board_layout_metrics.dart';

/// Superficie de la mesa de investigación y marco físico del plano arquitectónico.
///
/// Se ubica en [priority = -10], detrás del plano base ([FloorPlanComponent], priority 0),
/// sin alterar en absoluto las coordenadas lógicas ni físicas de las celdas.
class DeskBackdropComponent extends PositionComponent {
  DeskBackdropComponent({
    required this.metrics,
    required Vector2 viewportSize,
  }) : super(position: Vector2.zero(), size: viewportSize) {
    priority = -10;
  }

  BoardLayoutMetrics metrics;
  ui.Picture? _cachedPicture;
  Vector2? _lastViewport;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildCache();
  }

  void updateLayout(BoardLayoutMetrics newMetrics, Vector2 newViewport) {
    metrics = newMetrics;
    size = newViewport;
    _rebuildCache();
  }

  void _rebuildCache() {
    if (size.x <= 0 || size.y <= 0) return;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size.x, size.y));
    final fullRect = Rect.fromLTWH(0, 0, size.x, size.y);

    // 1. Mesa de caoba oscura iluminada por lámpara cálida cenital
    const deskGradient = RadialGradient(
      center: Alignment(0.0, -0.15),
      radius: 0.92,
      colors: [
        Color(0xFF2D2019),
        Color(0xFF1B1410),
        Color(0xFF100C0A),
      ],
      stops: [0.0, 0.65, 1.0],
    );
    canvas.drawRect(
      fullRect,
      Paint()..shader = deskGradient.createShader(fullRect),
    );

    // Vetas sutiles de madera en la mesa
    final grainPaint = Paint()
      ..color = const Color(0x0AEAD2A8)
      ..strokeWidth = 1.0;
    for (double y = 8; y < size.y; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.x, y), grainPaint);
    }

    // 2. Hoja física de papel vellum arquitectónico bajo el tablero
    final boardRect = Rect.fromLTWH(
      metrics.offsetX,
      metrics.offsetY,
      metrics.boardWidth,
      metrics.boardHeight,
    );
    final margin = (metrics.tileSize * 0.16).clamp(7.0, 13.0);
    final sheetRect = boardRect.inflate(margin);
    final sheetRRect = RRect.fromRectAndRadius(sheetRect, const Radius.circular(4.0));

    // Sombra profunda proyectada por el plano sobre la madera
    canvas.drawRRect(
      sheetRRect.shift(const Offset(0, 5.0)),
      Paint()
        ..color = const Color(0x80050302)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9.0),
    );

    // Papel de margen exterior envejecido
    canvas.drawRRect(
      sheetRRect,
      Paint()..color = NexusColors.blueprintMargin,
    );

    // Doble filete técnico de arquitectura
    canvas.drawRRect(
      sheetRRect.deflate(2.2),
      Paint()
        ..color = const Color(0xFF8C7B65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawRect(
      boardRect.inflate(1.5),
      Paint()
        ..color = const Color(0xFFA89882)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // 3. Cuatro chinchetas/remaches de latón en las esquinas del plano
    if (margin >= 7.5) {
      final pinOffset = margin * 0.52;
      final corners = [
        Offset(boardRect.left - pinOffset, boardRect.top - pinOffset),
        Offset(boardRect.right + pinOffset, boardRect.top - pinOffset),
        Offset(boardRect.left - pinOffset, boardRect.bottom + pinOffset),
        Offset(boardRect.right + pinOffset, boardRect.bottom + pinOffset),
      ];
      for (final c in corners) {
        canvas.drawCircle(
          c + const Offset(0, 1.0),
          3.2,
          Paint()..color = const Color(0x55000000),
        );
        canvas.drawCircle(
          c,
          3.0,
          Paint()..color = NexusColors.brassBurnished,
        );
        canvas.drawCircle(
          c - const Offset(0.7, 0.7),
          1.3,
          Paint()..color = NexusColors.brassBright,
        );
      }
    }

    // 4. Indicadores cardinales discretos (N / S / O / E) en el margen del plano
    if (margin >= 8.5) {
      _drawCardinal(
        canvas,
        'N',
        Offset(boardRect.center.dx, sheetRect.top + margin * 0.48),
      );
      _drawCardinal(
        canvas,
        'S',
        Offset(boardRect.center.dx, sheetRect.bottom - margin * 0.48),
      );
      _drawCardinal(
        canvas,
        'O',
        Offset(sheetRect.left + margin * 0.48, boardRect.center.dy),
      );
      _drawCardinal(
        canvas,
        'E',
        Offset(sheetRect.right - margin * 0.48, boardRect.center.dy),
      );
    }

    _cachedPicture?.dispose();
    _cachedPicture = recorder.endRecording();
    _lastViewport = size.clone();
  }

  void _drawCardinal(Canvas canvas, String letter, Offset center) {
    final pb = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textAlign: ui.TextAlign.center,
        fontSize: 8.5,
      ),
    )
      ..pushStyle(ui.TextStyle(
        color: const ui.Color(0xFF5A4B3C),
        fontWeight: ui.FontWeight.w700,
        letterSpacing: 0.6,
        fontFamily: 'Georgia',
      ))
      ..addText(letter);

    final p = pb.build()..layout(const ui.ParagraphConstraints(width: 16));
    canvas.drawParagraph(p, Offset(center.dx - 8, center.dy - p.height / 2));
  }

  @override
  void render(Canvas canvas) {
    if (_lastViewport != size) {
      _rebuildCache();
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
