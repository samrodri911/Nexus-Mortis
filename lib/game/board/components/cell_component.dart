import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/cell_data.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/visual/services/portrait_sprite_cache.dart';

/// Componente visual interactivo de una celda del tablero.
///
/// Responsabilidades:
/// - Delegar el dibujo de objetos lógicos a [FurnitureLayerComponent] (sin dibujar nada en `render` si `isBlocked`).
/// - Renderizar confirmación como medallón artesanal con retrato ilustrado, bisel de latón y sello.
/// - Renderizar candidatos con código cromático por sospechoso y cápsula activa iluminada.
/// - Renderizar marcas de eliminación (X manual en tinta carmín y Auto-X en grafito).
/// - Ejecutar microanimaciones fluidas al marcar, descartar o confirmar en tiempo real.
class CellComponent extends PositionComponent with TapCallbacks, HoverCallbacks {
  CellComponent({
    required this.cellData,
    required this.onTapped,
    required this.getActiveSuspectId,
    required this.allSuspects,
    this.victimId,
    this.objectLabel,
    this.onBlockedTapped,
    this.onHoverChanged,
    this.reducedMotion = false,
    required super.position,
    required super.size,
  }) : _suspectInfoById = _buildSuspectInfoMap(allSuspects, victimId) {
    priority = 30;
    _syncSnapshot();
  }

  static Map<String, _SuspectRenderEntry> _buildSuspectInfoMap(
    List<SuspectData> allSuspects,
    String? victimId,
  ) {
    return {
      for (final s in allSuspects)
        s.id: _SuspectRenderEntry(
          suspect: s,
          profile: SuspectVisualProfile.resolve(
            s.id,
            s.name,
            victimId: victimId,
          ),
          initial: s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
        ),
    };
  }

  final CellData cellData;
  final void Function(int row, int col) onTapped;
  final String? Function() getActiveSuspectId;
  final List<SuspectData> allSuspects;
  final String? victimId;
  final String? objectLabel;
  final void Function(String objectId, String? label)? onBlockedTapped;
  final void Function(CellComponent cell, bool isHovered)? onHoverChanged;
  bool reducedMotion;
  final Map<String, _SuspectRenderEntry> _suspectInfoById;

  // Tintas de hover preasignadas para dibujar fuera de la caché sin asignaciones por frame
  static final ui.Paint _hoverFillPaint = ui.Paint()
    ..color = NexusColors.brassBright.withAlpha(24);
  static final ui.Paint _hoverBorderPaint = ui.Paint()
    ..color = NexusColors.brassPrimary.withAlpha(145)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 1.4;
  static final ui.Paint _blockedHoverBorderPaint = ui.Paint()
    ..color = NexusColors.brassBright.withAlpha(110)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 1.1;

  // Tintas de deducción sobre plano arquitectónico
  static const _colorEliminatedX = ui.Color(0xFFB82528);
  static const _colorEliminatedShadow = ui.Color(0x28561012);
  static const _colorAutoX = ui.Color(0xFF5D564E);

  // Medallón confirmado
  static const _colorMedalDark = ui.Color(0xFF1B1512);
  static const _colorBrassOuter = NexusColors.brassPrimary;
  static const _colorBrassInner = NexusColors.brassBright;
  static const _colorConfirmedText = NexusColors.parchmentLight;

  // Candidatos
  static const _colorCandidateText = NexusColors.inkCharcoal;

  // Estado previo para disparar microanimaciones solo ante cambios en vivo
  String? _prevConfirmedId;
  CellAnnotation _prevAnnotation = CellAnnotation.none;
  int _prevCandidateCount = 0;

  double _stampProgress = 1.0; // 0..1 para animación de confirmación
  double _inkProgress = 1.0;   // 0..1 para animación de trazo X / candidato
  double _tapRipple = 1.0;     // 0..1 para pulso sutil al tocar

  // Caché ui.Picture para celdas en estado estable (cero layout de texto por frame)
  ui.Picture? _cachedPicture;
  double _cachedW = -1;
  double _cachedH = -1;
  String? _cachedConfirmedId;
  CellAnnotation _cachedAnnotation = CellAnnotation.none;
  bool _cachedAutoEliminated = false;
  String? _cachedActiveId;
  int _cachedPortraitCount = -1;
  List<String> _cachedCandidateIds = const [];
  bool _hoverActive = false;
  int _cacheBuildCount = 0;

  @override
  bool get isHovered => _hoverActive;

  bool get _isInteractive => !cellData.isBlocked || cellData.objectId != null;

  @visibleForTesting
  int get debugCacheBuildCount => _cacheBuildCount;

  /// Activa o desactiva el modo de movimiento reducido en la celda.
  void setReducedMotion(bool enabled) {
    reducedMotion = enabled;
    if (enabled) {
      _stampProgress = 1.0;
      _inkProgress = 1.0;
      _tapRipple = 1.0;
    }
  }

  /// Restaura el estado de hover de la celda sin invalidar [_cachedPicture].
  void clearHover() {
    _hoverActive = false;
  }

  void _disposeCache() {
    _cachedPicture?.dispose();
    _cachedPicture = null;
  }

  @override
  void onHoverEnter() {
    if (!_isInteractive || _hoverActive) return;
    _hoverActive = true;
    onHoverChanged?.call(this, true);
  }

  @override
  void onHoverExit() {
    if (!_hoverActive) return;
    _hoverActive = false;
    onHoverChanged?.call(this, false);
  }

  @override
  void onRemove() {
    if (_hoverActive) {
      _hoverActive = false;
      onHoverChanged?.call(this, false);
    }
    _disposeCache();
    super.onRemove();
  }

  static bool _matchesCandidates(Set<String> current, List<String> cached) {
    if (current.length != cached.length) return false;
    for (final id in cached) {
      if (!current.contains(id)) return false;
    }
    return true;
  }

  void _syncSnapshot() {
    _prevConfirmedId = cellData.confirmedSuspectId;
    _prevAnnotation = cellData.annotation;
    _prevCandidateCount = cellData.candidateSuspectIds.length;
  }

  @override
  void update(double dt) {
    super.update(dt);

    // Detectar transiciones de estado para animar con respuesta inmediata
    if (cellData.confirmedSuspectId != _prevConfirmedId) {
      if (cellData.confirmedSuspectId != null) {
        _stampProgress = reducedMotion ? 1.0 : 0.0;
      }
      _prevConfirmedId = cellData.confirmedSuspectId;
    }

    if (cellData.annotation != _prevAnnotation) {
      if (cellData.annotation == CellAnnotation.eliminated) {
        _inkProgress = reducedMotion ? 1.0 : 0.0;
      }
      _prevAnnotation = cellData.annotation;
    }

    if (cellData.candidateSuspectIds.length != _prevCandidateCount) {
      if (cellData.candidateSuspectIds.length > _prevCandidateCount) {
        _tapRipple = reducedMotion ? 1.0 : 0.0;
      }
      _prevCandidateCount = cellData.candidateSuspectIds.length;
    }

    if (reducedMotion) {
      _stampProgress = 1.0;
      _inkProgress = 1.0;
      _tapRipple = 1.0;
      return;
    }

    if (_stampProgress < 1.0) {
      _stampProgress = (_stampProgress + dt * 4.8).clamp(0.0, 1.0);
    }
    if (_inkProgress < 1.0) {
      _inkProgress = (_inkProgress + dt * 6.2).clamp(0.0, 1.0);
    }
    if (_tapRipple < 1.0) {
      _tapRipple = (_tapRipple + dt * 5.5).clamp(0.0, 1.0);
    }
  }

  @override
  void render(ui.Canvas canvas) {
    final w = size.x;
    final h = size.y;
    if (w <= 0 || h <= 0) return;

    // 1. Celdas Bloqueadas: delegadas íntegramente a FurnitureLayerComponent (Priority 10).
    if (cellData.isBlocked) {
      if (_cachedPicture != null) _disposeCache();
      if (_hoverActive && cellData.objectId != null) {
        _renderHoverOverlay(canvas, w, h, blocked: true);
      }
      return;
    }

    final cands = cellData.candidateSuspectIds;
    final hasContent = cellData.confirmedSuspectId != null ||
        cellData.isAutoEliminated ||
        cellData.annotation == CellAnnotation.eliminated ||
        (cellData.isFree && cands.isNotEmpty);

    final settled =
        _stampProgress >= 1.0 && _inkProgress >= 1.0 && _tapRipple >= 1.0;

    if (!settled) {
      if (_cachedPicture != null) _disposeCache();
      _renderLive(canvas, w, h);
      if (_hoverActive) {
        _renderHoverOverlay(canvas, w, h);
      }
      return;
    }

    if (!hasContent) {
      if (_cachedPicture != null) _disposeCache();
      if (_hoverActive) {
        _renderHoverOverlay(canvas, w, h);
      }
      return;
    }

    final needsActiveHighlight =
        cellData.confirmedSuspectId != null || cands.isNotEmpty;
    final rawActiveId = needsActiveHighlight ? getActiveSuspectId() : null;
    final isActiveInCell = rawActiveId != null &&
        (cellData.confirmedSuspectId == rawActiveId ||
            cands.contains(rawActiveId));
    final effectiveActiveId = isActiveInCell ? rawActiveId : null;
    final portraitCount = PortraitSpriteCache.instance.loadedCount;

    if (_cachedPicture == null ||
        _cachedW != w ||
        _cachedH != h ||
        _cachedConfirmedId != cellData.confirmedSuspectId ||
        _cachedAnnotation != cellData.annotation ||
        _cachedAutoEliminated != cellData.isAutoEliminated ||
        _cachedActiveId != effectiveActiveId ||
        _cachedPortraitCount != portraitCount ||
        !_matchesCandidates(cands, _cachedCandidateIds)) {
      _disposeCache();
      final recorder = ui.PictureRecorder();
      final recCanvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, w, h));
      _renderLive(recCanvas, w, h, activeIdOverride: effectiveActiveId);
      _cachedPicture = recorder.endRecording();
      _cacheBuildCount++;
      _cachedW = w;
      _cachedH = h;
      _cachedConfirmedId = cellData.confirmedSuspectId;
      _cachedAnnotation = cellData.annotation;
      _cachedAutoEliminated = cellData.isAutoEliminated;
      _cachedActiveId = effectiveActiveId;
      _cachedPortraitCount = portraitCount;
      _cachedCandidateIds = List<String>.of(cands, growable: false);
    }

    canvas.drawPicture(_cachedPicture!);
    if (_hoverActive) {
      _renderHoverOverlay(canvas, w, h);
    }
  }

  void _renderHoverOverlay(
    ui.Canvas canvas,
    double w,
    double h, {
    bool blocked = false,
  }) {
    final inset = min(w, h) * 0.055;
    final rect = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(inset, inset, max(0.0, w - inset * 2), max(0.0, h - inset * 2)),
      const ui.Radius.circular(3.5),
    );
    if (!blocked) {
      canvas.drawRRect(rect, _hoverFillPaint);
    }
    canvas.drawRRect(rect, blocked ? _blockedHoverBorderPaint : _hoverBorderPaint);
  }

  void _renderLive(
    ui.Canvas canvas,
    double w,
    double h, {
    String? activeIdOverride,
  }) {
    // Pulso sutil de retroalimentación táctil
    if (_tapRipple < 1.0) {
      final ease = 1.0 - _tapRipple;
      canvas.drawRect(
        ui.Rect.fromLTWH(2, 2, w - 4, h - 4),
        ui.Paint()..color = NexusColors.brassPrimary.withAlpha((ease * 48).round()),
      );
    }

    // 2. Celda Confirmada (Medallón de evidencia con retrato y lacre)
    if (cellData.confirmedSuspectId != null) {
      _renderConfirmed(canvas, w, h, activeIdOverride: activeIdOverride);
      return;
    }

    // 3. Auto-X (trazo fino de grafito del sistema)
    if (cellData.isAutoEliminated) {
      _renderAutoX(canvas, w, h);
    }

    // 4. Marca X Manual (tinta estilográfica carmín con trazo progresivo)
    if (cellData.annotation == CellAnnotation.eliminated) {
      _renderEliminatedX(canvas, w, h);
    }

    // 5. Candidatos (mini-cuadrícula con color de expediente por sospechoso)
    if (cellData.isFree && cellData.candidateSuspectIds.isNotEmpty) {
      _renderCandidates(canvas, w, h, activeIdOverride: activeIdOverride);
    }
  }

  void _renderConfirmed(
    ui.Canvas canvas,
    double w,
    double h, {
    String? activeIdOverride,
  }) {
    final suspectId = cellData.confirmedSuspectId!;
    final entry = _suspectInfoById[suspectId] ??
        _SuspectRenderEntry(
          suspect: SuspectData(id: suspectId, name: '?'),
          profile: SuspectVisualProfile.resolve(
            suspectId,
            '?',
            victimId: victimId,
          ),
          initial: '?',
        );
    final suspect = entry.suspect;
    final profile = entry.profile;
    final initial = entry.initial;

    final center = ui.Offset(w / 2, h / 2);
    final baseRadius = min(w, h) * 0.40;

    // Curva elástica sutil al estampar el medallón
    final t = _stampProgress;
    final scale = t >= 1.0 ? 1.0 : (0.72 + 0.34 * sin(t * pi * 0.78)).clamp(0.72, 1.06);
    final radius = baseRadius * scale;

    canvas.save();

    // Sombra proyectada cálida sobre el plano
    canvas.drawCircle(
      center + const ui.Offset(0, 2.5),
      radius,
      ui.Paint()
        ..color = const ui.Color(0x520B0705)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2.5),
    );

    // Halo sutil si este sospechoso está seleccionado actualmente
    final isSelected = (activeIdOverride ?? getActiveSuspectId()) == suspectId;
    if (isSelected) {
      canvas.drawCircle(
        center,
        radius + 3.0,
        ui.Paint()
          ..color = NexusColors.brassPrimary.withAlpha(90)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Fondo oscuro noble del medallón
    canvas.drawCircle(
      center,
      radius,
      ui.Paint()..color = profile.isVictim ? const ui.Color(0xFF2B1113) : _colorMedalDark,
    );

    // Retrato ilustrado circular si está en caché; fallback tipográfico si no
    final portraitImg = PortraitSpriteCache.instance.getForSuspect(
      suspect.id,
      suspect.name,
      victimId: victimId,
    );

    if (portraitImg != null) {
      final imgRadius = radius - 2.0;
      final dstRect = ui.Rect.fromCircle(center: center, radius: imgRadius);
      canvas.save();
      canvas.clipPath(ui.Path()..addOval(dstRect));
      canvas.drawImageRect(
        portraitImg,
        ui.Rect.fromLTWH(
          0,
          0,
          portraitImg.width.toDouble(),
          portraitImg.height.toDouble(),
        ),
        dstRect,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      canvas.restore();
    } else {
      final fontSize = radius * 1.02;
      final pb = ui.ParagraphBuilder(
        ui.ParagraphStyle(textAlign: ui.TextAlign.center, fontSize: fontSize),
      )
        ..pushStyle(ui.TextStyle(
          color: _colorConfirmedText,
          fontWeight: ui.FontWeight.bold,
          fontFamily: 'Georgia',
        ))
        ..addText(initial);

      final p = pb.build()..layout(ui.ParagraphConstraints(width: radius * 2));
      canvas.drawParagraph(p, ui.Offset(center.dx - radius, center.dy - (p.height / 2)));
    }

    // Bisel exterior metálico (carmesí para víctima, latón bruñido para sospechosos)
    final outerRimColor = profile.isVictim ? NexusColors.waxBright : _colorBrassOuter;
    canvas.drawCircle(
      center,
      radius,
      ui.Paint()
        ..color = outerRimColor
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Anillo interior de color de identidad del sospechoso
    canvas.drawCircle(
      center,
      radius - 2.3,
      ui.Paint()
        ..color = profile.isVictim ? _colorBrassInner : profile.accentColor.withAlpha(220)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Sello inferior derecho de verificación con checkmark vectorial nítido
    final badgeRadius = radius * 0.34;
    final badgeCenter = ui.Offset(
      center.dx + radius * 0.66,
      center.dy + radius * 0.66,
    );

    canvas.drawCircle(
      badgeCenter + const ui.Offset(0, 1.0),
      badgeRadius,
      ui.Paint()..color = const ui.Color(0x55000000),
    );
    canvas.drawCircle(
      badgeCenter,
      badgeRadius,
      ui.Paint()
        ..color = profile.isVictim ? NexusColors.waxCrimson : NexusColors.emeraldSeal,
    );
    canvas.drawCircle(
      badgeCenter,
      badgeRadius,
      ui.Paint()
        ..color = _colorBrassInner
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Checkmark vectorial de precisión (independiente de glifos de fuente)
    final checkPath = ui.Path()
      ..moveTo(badgeCenter.dx - badgeRadius * 0.42, badgeCenter.dy + badgeRadius * 0.02)
      ..lineTo(badgeCenter.dx - badgeRadius * 0.10, badgeCenter.dy + badgeRadius * 0.34)
      ..lineTo(badgeCenter.dx + badgeRadius * 0.46, badgeCenter.dy - badgeRadius * 0.30);
    canvas.drawPath(
      checkPath,
      ui.Paint()
        ..color = NexusColors.parchmentLight
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = (badgeRadius * 0.24).clamp(1.4, 2.2)
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round,
    );

    canvas.restore();
  }

  void _renderEliminatedX(ui.Canvas canvas, double w, double h) {
    final padding = min(w, h) * 0.23;
    final p1Start = ui.Offset(padding, padding);
    final p1End = ui.Offset(w - padding, h - padding);
    final p2Start = ui.Offset(w - padding, padding);
    final p2End = ui.Offset(padding, h - padding);

    final shadowPaint = ui.Paint()
      ..color = _colorEliminatedShadow
      ..style = ui.PaintingStyle.stroke
      ..strokeCap = ui.StrokeCap.round
      ..strokeWidth = 3.2;

    final paint = ui.Paint()
      ..color = _colorEliminatedX
      ..style = ui.PaintingStyle.stroke
      ..strokeCap = ui.StrokeCap.round
      ..strokeWidth = 2.5;

    final t1 = (_inkProgress * 2.0).clamp(0.0, 1.0);
    final t2 = ((_inkProgress - 0.45) / 0.55).clamp(0.0, 1.0);

    if (t1 > 0) {
      final cur1 = ui.Offset.lerp(p1Start, p1End, t1)!;
      canvas.drawLine(p1Start + const ui.Offset(0, 1), cur1 + const ui.Offset(0, 1), shadowPaint);
      canvas.drawLine(p1Start, cur1, paint);
    }
    if (t2 > 0) {
      final cur2 = ui.Offset.lerp(p2Start, p2End, t2)!;
      canvas.drawLine(p2Start + const ui.Offset(0, 1), cur2 + const ui.Offset(0, 1), shadowPaint);
      canvas.drawLine(p2Start, cur2, paint);
    }
  }

  void _renderAutoX(ui.Canvas canvas, double w, double h) {
    final paint = ui.Paint()
      ..color = _colorAutoX
      ..style = ui.PaintingStyle.stroke
      ..strokeCap = ui.StrokeCap.round
      ..strokeWidth = 1.7;
    final padding = min(w, h) * 0.29;
    canvas.drawLine(ui.Offset(padding, padding), ui.Offset(w - padding, h - padding), paint);
    canvas.drawLine(ui.Offset(w - padding, padding), ui.Offset(padding, h - padding), paint);
  }

  void _renderCandidates(
    ui.Canvas canvas,
    double w,
    double h, {
    String? activeIdOverride,
  }) {
    final activeId = activeIdOverride ?? getActiveSuspectId();
    final count = allSuspects.length;
    if (count == 0) return;

    final cols = sqrt(count).ceil();
    final rows = (count / cols).ceil();

    final inset = min(w, h) * 0.08;
    final innerW = max(1.0, w - inset * 2);
    final innerH = max(1.0, h - inset * 2);
    final slotW = innerW / cols;
    final slotH = innerH / rows;

    for (var i = 0; i < count; i++) {
      final suspect = allSuspects[i];
      if (!cellData.candidateSuspectIds.contains(suspect.id)) {
        continue;
      }

      final row = i ~/ cols;
      final col = i % cols;

      final cx = inset + col * slotW + (slotW / 2);
      final cy = inset + row * slotH + (slotH / 2);

      final isActive = suspect.id == activeId;
      final entry = _suspectInfoById[suspect.id];
      final profile = entry?.profile ??
          SuspectVisualProfile.resolve(
            suspect.id,
            suspect.name,
            victimId: victimId,
          );
      final initial = entry?.initial ??
          (suspect.name.isNotEmpty ? suspect.name[0].toUpperCase() : '?');
      final boxSize = min(slotW, slotH) * 0.80;

      if (isActive) {
        final boxRect = ui.Rect.fromCenter(
          center: ui.Offset(cx, cy),
          width: boxSize,
          height: boxSize,
        );
        final rrect = ui.RRect.fromRectAndRadius(boxRect, const ui.Radius.circular(4.0));

        canvas.drawRRect(
          rrect.shift(const ui.Offset(0, 1.2)),
          ui.Paint()..color = const ui.Color(0x40000000),
        );
        canvas.drawRRect(
          rrect,
          ui.Paint()..color = profile.accentColor,
        );
        canvas.drawRRect(
          rrect,
          ui.Paint()
            ..color = NexusColors.brassBright
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
      } else {
        // Pastilla sutil de pergamino con acento inferior del color del sospechoso
        final pillRect = ui.Rect.fromCenter(
          center: ui.Offset(cx, cy),
          width: boxSize * 0.88,
          height: boxSize * 0.88,
        );
        canvas.drawRRect(
          ui.RRect.fromRectAndRadius(pillRect, const ui.Radius.circular(3.0)),
          ui.Paint()..color = const ui.Color(0xB8F7F2E8),
        );
        canvas.drawLine(
          ui.Offset(pillRect.left + 2.5, pillRect.bottom - 1.2),
          ui.Offset(pillRect.right - 2.5, pillRect.bottom - 1.2),
          ui.Paint()
            ..color = profile.accentColor.withAlpha(210)
            ..strokeWidth = 1.8
            ..strokeCap = ui.StrokeCap.round,
        );
      }

      _renderInitial(
        canvas: canvas,
        text: initial,
        cx: cx,
        cy: cy - (isActive ? 0.0 : 0.6),
        color: isActive ? const ui.Color(0xFFFFFFFF) : _colorCandidateText,
        weight: ui.FontWeight.w800,
        fontSize: min(slotW, slotH) * 0.50,
      );
    }
  }

  void _renderInitial({
    required ui.Canvas canvas,
    required String text,
    required double cx,
    required double cy,
    required ui.Color color,
    required ui.FontWeight weight,
    required double fontSize,
  }) {
    final pb = ui.ParagraphBuilder(
      ui.ParagraphStyle(textAlign: ui.TextAlign.center, fontSize: fontSize),
    )
      ..pushStyle(ui.TextStyle(
        color: color,
        fontWeight: weight,
        fontFamily: 'Roboto',
      ))
      ..addText(text);

    final paragraph = pb.build()..layout(const ui.ParagraphConstraints(width: 40));
    canvas.drawParagraph(paragraph, ui.Offset(cx - 20, cy - (paragraph.height / 2)));
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (cellData.isBlocked) {
      if (cellData.objectId != null) {
        onBlockedTapped?.call(cellData.objectId!, objectLabel);
      }
      return;
    }
    onTapped(cellData.row, cellData.col);
  }
}

class _SuspectRenderEntry {
  const _SuspectRenderEntry({
    required this.suspect,
    required this.profile,
    required this.initial,
  });

  final SuspectData suspect;
  final SuspectVisualProfile profile;
  final String initial;
}
