import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';

/// Transición editorial suave entre pantallas de investigación.
Route<T> buildNexusRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: NexusTokens.animNormal,
    reverseTransitionDuration: NexusTokens.animFast,
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (isReducedMotion(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: NexusTokens.curveSnap,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Resuelve la ilustración atmosférica asociada a la temática de un caso.
String resolveThemeIllustrationAsset(ZoneTheme? theme, {String? titleHint}) {
  if (theme != null) {
    switch (theme) {
      case ZoneTheme.classicMansion:
        return 'assets/game/illustrations/theme_mansion.jpg';
      case ZoneTheme.theaterOpera:
        return 'assets/game/illustrations/theme_theater.jpg';
      case ZoneTheme.botanicalGarden:
        return 'assets/game/illustrations/theme_garden.jpg';
      case ZoneTheme.museumArchive:
        return 'assets/game/illustrations/theme_museum.jpg';
    }
  }
  final lower = (titleHint ?? '').toLowerCase();
  if (lower.contains('teatro') || lower.contains('ópera') || lower.contains('opera')) {
    return 'assets/game/illustrations/theme_theater.jpg';
  }
  if (lower.contains('jard') || lower.contains('botán') || lower.contains('inverna')) {
    return 'assets/game/illustrations/theme_garden.jpg';
  }
  if (lower.contains('museo') || lower.contains('galer') || lower.contains('archivo')) {
    return 'assets/game/illustrations/theme_museum.jpg';
  }
  return 'assets/game/illustrations/theme_mansion.jpg';
}

/// Fondo atmosférico de mesa de caoba con iluminación cálida de lámpara de banquero.
class DeskAtmosphereBackground extends StatelessWidget {
  const DeskAtmosphereBackground({
    super.key,
    required this.child,
    this.showBlueprintWatermark = true,
  });

  final Widget child;
  final bool showBlueprintWatermark;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DeskSurfacePainter(showBlueprintWatermark: showBlueprintWatermark),
      child: child,
    );
  }
}

class _DeskSurfacePainter extends CustomPainter {
  const _DeskSurfacePainter({required this.showBlueprintWatermark});

  final bool showBlueprintWatermark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Base de madera de caoba ahumada con foco cálido superior
    final radial = RadialGradient(
      center: const Alignment(0.0, -0.55),
      radius: 1.15,
      colors: const [
        Color(0xFF2A1E17),
        NexusColors.deskMahogany,
        NexusColors.deskAbyss,
      ],
      stops: const [0.0, 0.58, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = radial.createShader(rect));

    // 2. Vetas horizontales muy sutiles de madera noble
    final grainPaint = Paint()
      ..color = const Color(0x09EAD2A8)
      ..strokeWidth = 1.0;
    for (double y = 12; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grainPaint);
    }

    // 3. Retícula arquitectónica tenue en esquinas si se solicita
    if (showBlueprintWatermark) {
      final gridPaint = Paint()
        ..color = NexusColors.brassPrimary.withAlpha(9)
        ..strokeWidth = 0.7;
      const step = 44.0;
      for (double x = 0; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = 0; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DeskSurfacePainter oldDelegate) =>
      oldDelegate.showBlueprintWatermark != showBlueprintWatermark;
}

/// Contenedor con cantoneras de latón antiguo grabadas en las cuatro esquinas.
class BrassCornerFrame extends StatelessWidget {
  const BrassCornerFrame({
    super.key,
    required this.child,
    this.accentColor = NexusColors.brassBurnished,
    this.backgroundColor = NexusColors.deskWalnut,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = NexusTokens.radiusMd,
    this.cornerSize = 10.0,
    this.shadows,
  });

  final Widget child;
  final Color accentColor;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double cornerSize;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: accentColor.withAlpha(150), width: 1.1),
        boxShadow: shadows ?? NexusTokens.shadowLow,
      ),
      child: CustomPaint(
        foregroundPainter: _BrassCornerPainter(
          color: accentColor,
          cornerSize: cornerSize,
        ),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class _BrassCornerPainter extends CustomPainter {
  const _BrassCornerPainter({
    required this.color,
    required this.cornerSize,
  });

  final Color color;
  final double cornerSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < cornerSize * 3 || size.height < cornerSize * 3) return;
    final paint = Paint()
      ..color = color.withAlpha(210)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.square;

    const inset = 3.5;
    final l = cornerSize;

    // Superior izquierda
    canvas.drawLine(const Offset(inset, inset + 0), Offset(inset + l, inset), paint);
    canvas.drawLine(const Offset(inset, inset), Offset(inset, inset + l), paint);

    // Superior derecha
    canvas.drawLine(Offset(size.width - inset - l, inset), Offset(size.width - inset, inset), paint);
    canvas.drawLine(Offset(size.width - inset, inset), Offset(size.width - inset, inset + l), paint);

    // Inferior izquierda
    canvas.drawLine(Offset(inset, size.height - inset - l), Offset(inset, size.height - inset), paint);
    canvas.drawLine(Offset(inset, size.height - inset), Offset(inset + l, size.height - inset), paint);

    // Inferior derecha
    canvas.drawLine(Offset(size.width - inset - l, size.height - inset), Offset(size.width - inset, size.height - inset), paint);
    canvas.drawLine(Offset(size.width - inset, size.height - inset - l), Offset(size.width - inset, size.height - inset), paint);
  }

  @override
  bool shouldRepaint(covariant _BrassCornerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cornerSize != cornerSize;
}

/// Sello de lacre en relieve para expedientes resueltos, acusaciones y logros.
class WaxSealBadge extends StatelessWidget {
  const WaxSealBadge({
    super.key,
    this.size = 42,
    this.color = NexusColors.waxCrimson,
    this.rimColor = NexusColors.brassBright,
    this.icon = Icons.verified_rounded,
  });

  final double size;
  final Color color;
  final Color rimColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WaxSealPainter(color: color, rimColor: rimColor),
        child: Center(
          child: Icon(
            icon,
            size: size * 0.46,
            color: rimColor,
          ),
        ),
      ),
    );
  }
}

class _WaxSealPainter extends CustomPainter {
  const _WaxSealPainter({required this.color, required this.rimColor});

  final Color color;
  final Color rimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2;

    // Borde orgánico lobulado de lacre fundido
    final path = Path();
    const lobes = 14;
    for (int i = 0; i <= lobes * 4; i++) {
      final angle = (i / (lobes * 4)) * math.pi * 2;
      final wave = 1.0 + 0.055 * math.sin(angle * lobes);
      final r = (outerR - 1.5) * wave;
      final pt = Offset(center.dx + math.cos(angle) * r, center.dy + math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    // Sombra proyectada
    canvas.drawPath(
      path.shift(const Offset(0, 2)),
      Paint()..color = const Color(0x66000000),
    );

    // Relleno degradado de lacre
    final grad = RadialGradient(
      center: const Alignment(-0.3, -0.35),
      radius: 0.95,
      colors: [
        Color.lerp(color, Colors.white, 0.18)!,
        color,
        Color.lerp(color, Colors.black, 0.42)!,
      ],
    );
    canvas.drawPath(
      path,
      Paint()..shader = grad.createShader(Offset.zero & size),
    );

    // Anillo interior estampado en bajorrelieve
    final innerR = outerR * 0.72;
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = Color.lerp(color, Colors.black, 0.35)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      center,
      innerR - 1.2,
      Paint()
        ..color = rimColor.withAlpha(155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _WaxSealPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.rimColor != rimColor;
}

/// Retrato circular/medallón de sospechoso con anillo de estado y fallback seguro.
class SuspectAvatarWidget extends StatelessWidget {
  const SuspectAvatarWidget({
    super.key,
    required this.suspectId,
    required this.suspectName,
    this.victimId,
    this.size = 38,
    this.isSelected = false,
    this.isConfirmed = false,
    this.candidateCount = 0,
  });

  final String suspectId;
  final String suspectName;
  final String? victimId;
  final double size;
  final bool isSelected;
  final bool isConfirmed;
  final int candidateCount;

  @override
  Widget build(BuildContext context) {
    final profile = SuspectVisualProfile.resolve(
      suspectId,
      suspectName,
      victimId: victimId,
    );
    final initial = suspectName.isNotEmpty ? suspectName[0].toUpperCase() : '?';

    final ringColor = isSelected
        ? NexusColors.brassBright
        : isConfirmed
            ? NexusColors.emeraldBright
            : profile.accentColor;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: profile.surfaceColor,
              border: Border.all(
                color: ringColor,
                width: isSelected ? 2.2 : 1.5,
              ),
              boxShadow: isSelected
                  ? NexusTokens.glowColor(NexusColors.brassPrimary, blur: 8)
                  : const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 4,
                        offset: Offset(0, 1.5),
                      ),
                    ],
            ),
            child: ClipOval(
              child: Image.asset(
                profile.portraitAsset,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: NexusColors.textIvory,
                      fontWeight: FontWeight.w700,
                      fontSize: size * 0.44,
                      fontFamilyFallback: NexusTokens.editorialSerifFallback,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Sello de confirmado (✓) o indicador de víctima o conteo de candidatos
          Positioned(
            right: -3,
            bottom: -2,
            top: isConfirmed || profile.isVictim ? null : -3,
            child: AnimatedSwitcher(
              duration: effectiveDuration(context, NexusTokens.animFast),
              switchInCurve: Curves.easeOutBack,
              child: isConfirmed
                  ? Container(
                      key: const ValueKey('confirmed'),
                      width: size * 0.40,
                      height: size * 0.40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: NexusColors.emeraldSeal,
                        border: Border.all(
                          color: NexusColors.brassBright,
                          width: 1.1,
                        ),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: size * 0.26,
                        color: NexusColors.textIvory,
                      ),
                    )
                  : profile.isVictim
                      ? Container(
                          key: const ValueKey('victim'),
                          width: size * 0.40,
                          height: size * 0.40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: NexusColors.waxCrimson,
                            border: Border.all(
                              color: NexusColors.brassBright,
                              width: 1.0,
                            ),
                          ),
                          child: Icon(
                            Icons.crisis_alert_rounded,
                            size: size * 0.25,
                            color: NexusColors.textIvory,
                          ),
                        )
                      : candidateCount > 0
                          ? Align(
                              key: ValueKey('count_$candidateCount'),
                              alignment: Alignment.topRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: profile.accentColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: NexusColors.deskAbyss,
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  '$candidateCount',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (size * 0.23).clamp(8.5, 10.5),
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(key: ValueKey('empty')),
            ),
          ),
        ],
      ),
    );
  }
}


