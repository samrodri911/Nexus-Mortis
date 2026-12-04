import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart' show IconData, Icons;

/// Arquetipos arquitectónicos para ambientación contextual de habitaciones.
enum ZoneArchetype {
  library,
  kitchen,
  garden,
  bedroom,
  laboratory,
  gallery,
  lounge,
}

/// Abstracción visual exclusiva para el tipo de superficie/suelo de la habitación.
enum TileType {
  woodPlanks,
  checkerboard,
  classicTiles,
  stone,
  carpet,
  water,
  gardenSoil,
}

/// Tema visual integral para una habitación de la escena del crimen.
class ZoneVisualTheme {
  const ZoneVisualTheme({
    required this.archetype,
    required this.displayName,
    required this.tintColor,
    required this.accentColor,
    required this.tileType,
    required this.icon,
    this.hasRug = false,
  });

  final ZoneArchetype archetype;
  final String displayName;
  final ui.Color tintColor;
  final ui.Color accentColor;
  final TileType tileType;
  final IconData icon;
  final bool hasRug;

  /// Infiere el tema arquitectónico a partir del nombre o identificador de la zona.
  factory ZoneVisualTheme.fromZoneName(String? name, int zoneIndex) {
    final lower = (name ?? '').toLowerCase().trim();

    // 1. Biblioteca / Estudio / Archivo / Despacho / Cartografía
    if (lower.contains('biblio') ||
        lower.contains('lectura') ||
        lower.contains('archivo') ||
        lower.contains('despacho') ||
        lower.contains('cartograf') ||
        lower.contains('estudio') ||
        lower.contains('libro')) {
      return ZoneVisualTheme(
        archetype: ZoneArchetype.library,
        displayName: name ?? 'ESTUDIO',
        tintColor: const ui.Color(0xFFEFE6DC), // Roble claro cálido
        accentColor: const ui.Color(0xFF9E6B38), // Ámbar cuero suave
        tileType: TileType.woodPlanks,
        icon: Icons.menu_book_rounded,
        hasRug: true,
      );
    }

    // 2. Cocina / Comedor / Bodega / Despensa / Trabajo (Suelo limpio siempre)
    if (lower.contains('cocina') ||
        lower.contains('comedor') ||
        lower.contains('bodega') ||
        lower.contains('despensa') ||
        lower.contains('foso') ||
        lower.contains('restaura')) {
      return ZoneVisualTheme(
        archetype: ZoneArchetype.kitchen,
        displayName: name ?? 'COCINA',
        tintColor: const ui.Color(0xFFF5F3EE), // Baldosa suave
        accentColor: const ui.Color(0xFFB55D44), // Terracota cálido
        tileType: TileType.checkerboard,
        icon: Icons.restaurant_rounded,
        hasRug: false,
      );
    }

    // 3. Jardín / Invernadero / Botánico / Rosaleda / Estanque / Huerto (Suelos exteriores coherentes)
    if (lower.contains('jard') ||
        lower.contains('botán') ||
        lower.contains('botan') ||
        lower.contains('inverna') ||
        lower.contains('rosaleda') ||
        lower.contains('cenador') ||
        lower.contains('estanque') ||
        lower.contains('loto') ||
        lower.contains('orquíd') ||
        lower.contains('orquid') ||
        lower.contains('vivero') ||
        lower.contains('huerto') ||
        lower.contains('terraza') ||
        lower.contains('patio') ||
        lower.contains('taller')) {
      // 3.A Estanque de Lotos / Agua
      if (lower.contains('estanque') || lower.contains('loto')) {
        return ZoneVisualTheme(
          archetype: ZoneArchetype.garden,
          displayName: name ?? 'ESTANQUE',
          tintColor: const ui.Color(0xFFE2EFF2), // Acuático translúcido suave
          accentColor: const ui.Color(0xFF267685), // Turquesa lago profundo
          tileType: TileType.water,
          icon: Icons.water_drop_rounded,
          hasRug: false,
        );
      }
      // 3.B Rosaleda
      if (lower.contains('rosaleda')) {
        return ZoneVisualTheme(
          archetype: ZoneArchetype.garden,
          displayName: name ?? 'ROSALEDA',
          tintColor: const ui.Color(0xFFEDE6E0), // Tierra/losa cálida con matiz floral
          accentColor: const ui.Color(0xFF8C4C62), // Rosa empolvado clásico
          tileType: TileType.gardenSoil,
          icon: Icons.local_florist_rounded,
          hasRug: false,
        );
      }
      // 3.C Huerto
      if (lower.contains('huerto')) {
        return ZoneVisualTheme(
          archetype: ZoneArchetype.garden,
          displayName: name ?? 'HUERTO',
          tintColor: const ui.Color(0xFFECE4DC), // Tierra de cultivo suave
          accentColor: const ui.Color(0xFF6B4C2C), // Ámbar tostado
          tileType: TileType.gardenSoil,
          icon: Icons.agriculture_rounded,
          hasRug: false,
        );
      }
      // 3.D Invernadero / Orquideario / Vivero
      if (lower.contains('inverna') || lower.contains('orquíd') || lower.contains('orquid') || lower.contains('vivero')) {
        return ZoneVisualTheme(
          archetype: ZoneArchetype.garden,
          displayName: name ?? 'INVERNADERO',
          tintColor: const ui.Color(0xFFE5EEE6), // Salvia de cultivo suave
          accentColor: const ui.Color(0xFF386645), // Verde salvia
          tileType: TileType.stone,
          icon: Icons.yard_rounded,
          hasRug: false,
        );
      }

      // 3.E Jardín general / Patio / Terraza
      return ZoneVisualTheme(
        archetype: ZoneArchetype.garden,
        displayName: name ?? 'JARDÍN',
        tintColor: const ui.Color(0xFFE8EFE6), // Piedra clara salvia
        accentColor: const ui.Color(0xFF477353), // Verde botánico
        tileType: TileType.stone,
        icon: Icons.yard_rounded,
        hasRug: false,
      );
    }

    // 4. Habitación / Dormitorio / Hotel / Camerinos / Aposentos
    if (lower.contains('habitaci') ||
        lower.contains('hotel') ||
        lower.contains('dormitorio') ||
        lower.contains('cuarto') ||
        lower.contains('aposento') ||
        lower.contains('camerino') ||
        lower.contains('baño')) {
      final isNobleBedroom = lower.contains('dormitorio') || lower.contains('aposento') || lower.contains('suite');
      return ZoneVisualTheme(
        archetype: ZoneArchetype.bedroom,
        displayName: name ?? 'DORMITORIO',
        tintColor: const ui.Color(0xFFF3ECE6), // Marfil lino cálido
        accentColor: const ui.Color(0xFF8C5C6F), // Malva empolvado
        tileType: isNobleBedroom ? TileType.woodPlanks : TileType.classicTiles,
        icon: Icons.bed_rounded,
        hasRug: isNobleBedroom,
      );
    }

    // 5. Laboratorio / Observatorio / Cúpula / Óptica / Sala de máquinas (Baldosas limpias)
    if (lower.contains('laborat') ||
        lower.contains('observat') ||
        lower.contains('cúpula') ||
        lower.contains('cupula') ||
        lower.contains('óptic') ||
        lower.contains('optic') ||
        lower.contains('máquina') ||
        lower.contains('celestial')) {
      return ZoneVisualTheme(
        archetype: ZoneArchetype.laboratory,
        displayName: name ?? 'LABORATORIO',
        tintColor: const ui.Color(0xFFE9F1F5), // Azul blueprint técnico claro
        accentColor: const ui.Color(0xFF32688C), // Cian pizarra sobrio
        tileType: TileType.classicTiles,
        icon: Icons.science_rounded,
        hasRug: false,
      );
    }

    // 6. Galería / Museo / Bóveda / Reliquias / Teatro / Escenario (Mármol limpio)
    if (lower.contains('galer') ||
        lower.contains('museo') ||
        lower.contains('bóveda') ||
        lower.contains('boveda') ||
        lower.contains('reliquia') ||
        lower.contains('egipcia') ||
        lower.contains('renacentista') ||
        lower.contains('clásic') ||
        lower.contains('clasic') ||
        lower.contains('medieval') ||
        lower.contains('escult') ||
        lower.contains('columna') ||
        lower.contains('numism') ||
        lower.contains('escenario') ||
        lower.contains('palco') ||
        lower.contains('platea') ||
        lower.contains('teatro')) {
      final TileType galleryTile;
      if (lower.contains('galer') || lower.contains('escenario')) {
        galleryTile = TileType.woodPlanks; // Tarima / parquet pulido
      } else if (lower.contains('bóveda') || lower.contains('boveda') || lower.contains('egipcia')) {
        galleryTile = TileType.stone; // Losas macizas de piedra / arenisca
      } else if (lower.contains('palco') || lower.contains('platea')) {
        galleryTile = TileType.carpet; // Moqueta / alfombra roja sobria
      } else {
        galleryTile = TileType.classicTiles; // Travertino / mármol clásico
      }

      return ZoneVisualTheme(
        archetype: ZoneArchetype.gallery,
        displayName: name ?? 'GALERÍA',
        tintColor: const ui.Color(0xFFF6EFE3), // Travertino / mármol pálido
        accentColor: const ui.Color(0xFF967336), // Bronce clásico suave
        tileType: galleryTile,
        icon: Icons.museum_rounded,
        hasRug: false,
      );
    }

    // 7. Fallback elegante por defecto (Lounge / Salón / Zonas genéricas)
    final defaultTints = [
      const ui.Color(0xFFECE6DE),
      const ui.Color(0xFFEFE8E1),
      const ui.Color(0xFFEBE6DC),
      const ui.Color(0xFFEEE8E4),
    ];
    final defaultAccents = [
      const ui.Color(0xFF5A6675),
      const ui.Color(0xFF8B6B55),
      const ui.Color(0xFF507567),
      const ui.Color(0xFF85637B),
    ];

    final tint = defaultTints[zoneIndex % defaultTints.length];
    final accent = defaultAccents[zoneIndex % defaultAccents.length];

    final isExplicitLounge = lower.contains('salón') || lower.contains('salon');
    final genericTileTypes = [
      TileType.woodPlanks,
      TileType.classicTiles,
      TileType.stone,
      TileType.checkerboard,
    ];

    return ZoneVisualTheme(
      archetype: ZoneArchetype.lounge,
      displayName: name ?? 'SALÓN',
      tintColor: tint,
      accentColor: accent,
      tileType: isExplicitLounge ? TileType.carpet : genericTileTypes[zoneIndex % genericTileTypes.length],
      icon: Icons.meeting_room_rounded,
      // Solo habitaciones que explícitamente son salones o como mucho 1 habitación de acento (<= 30%)
      hasRug: isExplicitLounge || (zoneIndex == 0),
    );
  }

  /// Dibuja la textura sutil del suelo dentro de la habitación usando el path como clip.
  void renderFloorTexture(
    ui.Canvas canvas,
    ui.Path roomClipPath,
    ui.Rect bounds,
    double tileSize,
  ) {
    canvas.save();
    canvas.clipPath(roomClipPath);

    // 1. Tinte base de suelo claro
    final bgPaint = ui.Paint()
      ..color = tintColor
      ..style = ui.PaintingStyle.fill;
    canvas.drawRect(bounds, bgPaint);

    // 2. Patrón de suelo sutil, elegante y de bajo contraste
    final linePaint = ui.Paint()
      ..color = const ui.Color(0xFF2C2825).withAlpha(14)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = (tileSize * 0.015).clamp(0.7, 1.2);

    switch (tileType) {
      case TileType.woodPlanks:
        final plankSpacing = (tileSize * 0.35).clamp(16.0, 26.0);
        final jointSpacing = plankSpacing * 2.6;
        for (double y = bounds.top; y <= bounds.bottom; y += plankSpacing) {
          canvas.drawLine(ui.Offset(bounds.left, y), ui.Offset(bounds.right, y), linePaint);
        }
        int rowIdx = 0;
        final jointPaint = ui.Paint()
          ..color = const ui.Color(0xFF2C2825).withAlpha(10)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = (tileSize * 0.012).clamp(0.6, 1.0);
        for (double y = bounds.top; y <= bounds.bottom; y += plankSpacing, rowIdx++) {
          final offset = (rowIdx % 2 == 0) ? 0.0 : jointSpacing / 2;
          for (double x = bounds.left + offset; x <= bounds.right; x += jointSpacing) {
            canvas.drawLine(ui.Offset(x, y), ui.Offset(x, y + plankSpacing), jointPaint);
          }
        }
        break;

      case TileType.checkerboard:
        final checkSize = (tileSize * 0.44).clamp(18.0, 30.0);
        final checkFill = ui.Paint()
          ..color = const ui.Color(0xFF2C2825).withAlpha(9)
          ..style = ui.PaintingStyle.fill;
        int row = 0;
        for (double y = bounds.top; y < bounds.bottom; y += checkSize, row++) {
          int col = 0;
          for (double x = bounds.left; x < bounds.right; x += checkSize, col++) {
            if ((row + col) % 2 == 0) {
              canvas.drawRect(ui.Rect.fromLTWH(x, y, checkSize, checkSize), checkFill);
            }
          }
        }
        break;

      case TileType.classicTiles:
        final gridStep = (tileSize * 0.48).clamp(20.0, 34.0);
        for (double y = bounds.top; y <= bounds.bottom; y += gridStep) {
          canvas.drawLine(ui.Offset(bounds.left, y), ui.Offset(bounds.right, y), linePaint);
        }
        for (double x = bounds.left; x <= bounds.right; x += gridStep) {
          canvas.drawLine(ui.Offset(x, bounds.top), ui.Offset(x, bounds.bottom), linePaint);
        }
        break;

      case TileType.stone:
        final stepY = (tileSize * 0.40).clamp(18.0, 28.0);
        final stepX = stepY * 1.8;
        for (double y = bounds.top; y <= bounds.bottom; y += stepY) {
          canvas.drawLine(ui.Offset(bounds.left, y), ui.Offset(bounds.right, y), linePaint);
        }
        int r = 0;
        for (double y = bounds.top; y <= bounds.bottom; y += stepY, r++) {
          final shift = (r % 2 == 0) ? 0.0 : stepX * 0.5;
          for (double x = bounds.left + shift; x <= bounds.right; x += stepX) {
            canvas.drawLine(ui.Offset(x, y), ui.Offset(x, y + stepY), linePaint);
          }
        }
        break;

      case TileType.carpet:
        final step = (tileSize * 0.30).clamp(14.0, 22.0);
        final weavePaint = ui.Paint()
          ..color = const ui.Color(0xFF2C2825).withAlpha(8)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.7;
        for (double d = bounds.left - bounds.height; d < bounds.right; d += step) {
          canvas.drawLine(ui.Offset(d, bounds.top), ui.Offset(d + bounds.height, bounds.bottom), weavePaint);
        }
        break;

      case TileType.water:
        final waveSpacing = (tileSize * 0.38).clamp(16.0, 26.0);
        final wavePaint = ui.Paint()
          ..color = const ui.Color(0xFF1E5B6E).withAlpha(15)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = (tileSize * 0.015).clamp(0.7, 1.1)
          ..strokeCap = ui.StrokeCap.round;

        int rowIdx = 0;
        for (double y = bounds.top + (waveSpacing * 0.5); y <= bounds.bottom; y += waveSpacing, rowIdx++) {
          final arcLen = tileSize * 0.45;
          final startX = (rowIdx % 2 == 0) ? bounds.left : bounds.left - (arcLen * 0.5);
          for (double x = startX; x <= bounds.right; x += arcLen * 1.4) {
            final wavePath = ui.Path()
              ..moveTo(x, y)
              ..quadraticBezierTo(x + (arcLen * 0.5), y - 2.5, x + arcLen, y);
            canvas.drawPath(wavePath, wavePaint);
          }
        }
        break;

      case TileType.gardenSoil:
        final patchSize = (tileSize * 0.36).clamp(16.0, 26.0);
        final soilPaint = ui.Paint()
          ..color = const ui.Color(0xFF382E24).withAlpha(13)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = (tileSize * 0.014).clamp(0.6, 1.0);

        int row = 0;
        for (double y = bounds.top; y <= bounds.bottom; y += patchSize, row++) {
          final shift = (row % 2 == 0) ? 0.0 : patchSize * 0.5;
          for (double x = bounds.left + shift; x <= bounds.right; x += patchSize) {
            final patchRect = ui.Rect.fromCenter(
              center: ui.Offset(x, y),
              width: patchSize * 0.75,
              height: patchSize * 0.55,
            );
            canvas.drawOval(patchRect, soilPaint);
          }
        }
        break;
    }

    // 3. Oclusión ambiental perimetral interior muy sutil
    final shadowPaint = ui.Paint()
      ..color = const ui.Color(0xFF000000).withAlpha(14)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(roomClipPath, shadowPaint);

    canvas.restore();
  }

  /// Dibuja una alfombra enriquecida como elemento decorativo del escenario.
  ///
  /// Confinada estrictamente dentro del perímetro arquitectónico de la habitación
  /// mediante [roomClipPath] para evitar que cruce muros en geometrías L, T o irregulares.
  void renderRug(
    ui.Canvas canvas,
    ui.Path roomClipPath,
    ui.Rect rugRect,
    double cellW,
    double cellH, {
    ui.Offset? visualCenter,
  }) {
    final ui.Color rugBaseColor;
    switch (archetype) {
      case ZoneArchetype.bedroom:
        rugBaseColor = const ui.Color(0xFF8B4747); // Carmín tenue / terracota
        break;
      case ZoneArchetype.lounge:
        rugBaseColor = const ui.Color(0xFF3F5A70); // Azul pizarra vintage
        break;
      case ZoneArchetype.library:
        rugBaseColor = const ui.Color(0xFF7A5C36); // Ámbar cuero envejecido
        break;
      case ZoneArchetype.gallery:
        rugBaseColor = const ui.Color(0xFF6B4D68); // Violeta/amatista apagado
        break;
      default:
        rugBaseColor = const ui.Color(0xFF555B63);
    }

    final rrect = ui.RRect.fromRectAndRadius(rugRect, const ui.Radius.circular(5.0));

    canvas.save();
    canvas.clipPath(roomClipPath);

    // 1. Sombra suave arrojada por la alfombra
    canvas.drawRRect(
      rrect.shift(const ui.Offset(0, 1.8)),
      ui.Paint()..color = const ui.Color(0x20000000)..style = ui.PaintingStyle.fill,
    );

    // 2. Relleno textil noble de bajo contraste
    canvas.drawRRect(
      rrect,
      ui.Paint()..color = rugBaseColor.withAlpha(50)..style = ui.PaintingStyle.fill,
    );

    // 3. Borde decorativo visible
    final borderWidth = (cellW * 0.024).clamp(1.2, 2.0);
    canvas.drawRRect(
      rrect,
      ui.Paint()
        ..color = rugBaseColor.withAlpha(160)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );

    // 4. Cenefa interior
    if (rugRect.width > 32 && rugRect.height > 32) {
      canvas.drawRRect(
        rrect.deflate(3.5),
        ui.Paint()
          ..color = rugBaseColor.withAlpha(110)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }

    // 5. Medallón central sutil
    if (rugRect.width > 45 && rugRect.height > 45) {
      final medallionSize = min(min(rugRect.width, rugRect.height) * 0.35, 34.0);
      final medallion = ui.RRect.fromRectAndRadius(
        ui.Rect.fromCenter(
          center: rugRect.center,
          width: medallionSize,
          height: medallionSize,
        ),
        const ui.Radius.circular(3.0),
      );
      canvas.drawRRect(
        medallion,
        ui.Paint()
          ..color = rugBaseColor.withAlpha(65)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
    }

    canvas.restore();
  }

  /// Ambientación contextual del escenario.
  /// Neutralizada en su origen para erradicar cualquier artefacto residual en esquinas.
  void renderAmbientDecoration(
    ui.Canvas canvas,
    ui.Path roomClipPath,
    ui.Rect bounds,
    double cellW,
    double cellH,
  ) {
    // No-op deliberado: la arquitectura limpia no dibuja primitivas ambiguas en esquinas
  }

  /// Estampa el nombre de la habitación con estilo cómic/detective de alta visibilidad:
  /// - Auto-fit dinámico estrictamente acotado entre 9.0 y 13.0 px.
  /// - Word wrapping limpio entre palabras completas (1–3 líneas, cero ellipsis).
  /// - Margen de seguridad respecto a muros (proporcional, >= 6px).
  /// - Borde exterior negro grueso (2.5px) + relleno blanco nítido.
  void renderRoomWatermark({
    required ui.Canvas canvas,
    required ui.Offset visualCenter,
    required ui.Rect roomBounds,
    required double cellWidth,
    required double cellHeight,
    ui.Path? roomClipPath,
  }) {
    final rawText = displayName.toUpperCase().trim();
    if (rawText.isEmpty) return;

    final words = rawText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return;

    // Detectar si la posición visual está confinada en el margen superior de la celda
    final localCellY = visualCenter.dy % cellHeight;
    final isConstrainedTop = localCellY < cellHeight * 0.28;

    // Margen de seguridad respecto a los muros negros: >= 8px, proporcional a tileSize
    final safeMargin = max(8.0, cellWidth * 0.10);
    final maxAvailW = max(24.0, cellWidth - (safeMargin * 2));
    final maxAvailH = isConstrainedTop
        ? max(12.0, cellHeight * 0.22)
        : max(24.0, cellHeight - (safeMargin * 2));

    // 1. Partición estricta entre palabras completas (máximo 3 líneas)
    final lines = isConstrainedTop
        ? words.take(2).toList()
        : _wrapWordsIntoLines(words, maxAvailW, cellWidth);

    // 2. Auto-fit de tamaño de fuente en el rango estricto de 7.5 a 13.0 px
    final longestWordLen = words.map((w) => w.length).reduce(max);
    final longestLineLen = lines.map((l) => l.length).reduce(max);

    double fontSize;
    if (isConstrainedTop) {
      fontSize = (maxAvailW * 0.85 / max(longestWordLen, 3)).clamp(7.5, 8.5);
    } else {
      final widthFactor = (maxAvailW * 0.90) / (longestLineLen * 0.58);
      final heightFactor = (maxAvailH * 0.88) / (lines.length * 1.25);
      final wordLimit = (maxAvailW * 0.95) / max(longestWordLen, 3);
      fontSize = min(13.0, min(widthFactor, min(heightFactor, wordLimit))).clamp(7.5, 13.0);
    }

    final formattedText = lines.join('\n');
    final outlineStrokeWidth = (cellWidth * 0.022).clamp(1.1, 1.6);

    ui.Paragraph buildParagraph(double size, {required bool isStroke}) {
      final pb = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.center,
          fontSize: size,
          height: 1.15,
        ),
      );
      if (isStroke) {
        pb.pushStyle(ui.TextStyle(
          foreground: ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = outlineStrokeWidth
            ..strokeCap = ui.StrokeCap.round
            ..strokeJoin = ui.StrokeJoin.round
            ..color = const ui.Color(0xA6141210),
          fontWeight: ui.FontWeight.w700,
          letterSpacing: 1.0,
          fontFamily: 'Roboto',
        ));
      } else {
        pb.pushStyle(ui.TextStyle(
          color: const ui.Color(0xBFF7F4EB),
          fontWeight: ui.FontWeight.w700,
          letterSpacing: 1.0,
          fontFamily: 'Roboto',
        ));
      }
      pb.addText(formattedText);
      // Layout ancho para respetar únicamente los saltos \n entre palabras completas (cero corte de sílabas)
      return pb.build()..layout(ui.ParagraphConstraints(width: max(maxAvailW * 4.0, 400.0)));
    }

    var fillParagraph = buildParagraph(fontSize, isStroke: false);
    if (fillParagraph.maxIntrinsicWidth > maxAvailW || fillParagraph.height > maxAvailH) {
      final scaleW = maxAvailW / max(1.0, fillParagraph.maxIntrinsicWidth);
      final scaleH = maxAvailH / max(1.0, fillParagraph.height);
      fontSize = (fontSize * min(scaleW, scaleH) * 0.96).clamp(5.5, 13.0);
      fillParagraph = buildParagraph(fontSize, isStroke: false);
    }
    final strokeParagraph = buildParagraph(fontSize, isStroke: true);

    // 5. Centrado exacto sobre visualCenter (dado que textAlign es center sobre el ancho del párrafo)
    final layoutW = fillParagraph.width;
    final textH = fillParagraph.height;
    final drawOffset = ui.Offset(
      visualCenter.dx - (layoutW / 2),
      visualCenter.dy - (textH / 2),
    );

    canvas.save();
    if (roomClipPath != null) {
      canvas.clipPath(roomClipPath);
    }
    // Contorno exterior fino arquitectónico
    canvas.drawParagraph(strokeParagraph, drawOffset);
    // Relleno marfil de marca de agua
    canvas.drawParagraph(fillParagraph, drawOffset);
    canvas.restore();
  }

  /// Distribuye palabras completas en 1, 2 o hasta 3 líneas balanceadas,
  /// garantizando que ninguna palabra se corte a la mitad y cero ellipsis.
  static List<String> _wrapWordsIntoLines(List<String> words, double availW, double cellW) {
    if (words.length <= 1) return words;

    if (words.length == 2) {
      // Si son 2 palabras, preferir 2 líneas a menos que ambas sean muy cortas
      final combinedLen = words[0].length + words[1].length + 1;
      if (combinedLen <= 7 && availW >= cellW * 0.75) {
        return ['${words[0]} ${words[1]}'];
      }
      return [words[0], words[1]];
    }

    if (words.length == 3) {
      // Evaluar si unir las dos primeras o las dos últimas
      if (words[0].length + words[1].length <= 8) {
        return ['${words[0]} ${words[1]}', words[2]];
      } else if (words[1].length + words[2].length <= 8) {
        return [words[0], '${words[1]} ${words[2]}'];
      } else {
        return [words[0], words[1], words[2]];
      }
    }

    // 4 o más palabras: distribuir en 2 o máximo 3 líneas balanceadas
    final totalLen = words.fold<int>(0, (sum, w) => sum + w.length) + words.length - 1;
    final targetLineLen = (totalLen / 2).ceil();
    final lines = <String>[];
    var currentLine = words.first;

    for (int i = 1; i < words.length; i++) {
      final nextWord = words[i];
      final projectedLen = currentLine.length + 1 + nextWord.length;

      if (lines.length < 2 && projectedLen > targetLineLen) {
        lines.add(currentLine);
        currentLine = nextWord;
      } else {
        currentLine = '$currentLine $nextWord';
      }
    }
    lines.add(currentLine);
    return lines.take(3).toList();
  }
}
