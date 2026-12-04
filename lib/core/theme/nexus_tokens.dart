import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';

/// Design tokens centralizados de tipografía, espaciado, bordes, sombras y animaciones.
class NexusTokens {
  const NexusTokens._();

  // ─── Familias Tipográficas Offline ────────────────────────────────────────
  static const List<String> editorialSerifFallback = [
    'Georgia',
    'Palatino Linotype',
    'Book Antiqua',
    'Noto Serif',
    'serif',
  ];

  static const List<String> cleanSansFallback = [
    'Segoe UI',
    'Roboto',
    'Helvetica Neue',
    'sans-serif',
  ];

  static const List<String> archivalMonoFallback = [
    'Consolas',
    'Courier New',
    'monospace',
  ];

  // ─── Escala de Espaciado ──────────────────────────────────────────────────
  static const double space2 = 2.0;
  static const double space4 = 4.0;
  static const double space6 = 6.0;
  static const double space8 = 8.0;
  static const double space10 = 10.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;

  // ─── Radios de Esquina ────────────────────────────────────────────────────
  static const double radiusXs = 4.0;
  static const double radiusSm = 6.0;
  static const double radiusMd = 10.0;
  static const double radiusLg = 14.0;
  static const double radiusXl = 18.0;

  // ─── Duraciones y Curvas de Animación ─────────────────────────────────────
  static const Duration animMicro = Duration(milliseconds: 120);
  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration animNormal = Duration(milliseconds: 250);
  static const Duration animSlow = Duration(milliseconds: 380);

  static const Curve curveSnap = Curves.easeOutCubic;
  static const Curve curveSmooth = Curves.easeInOutCubic;
  static const Curve curveStamp = Curves.easeOutBack;

  // ─── Sombras y Elevaciones Artesanales ────────────────────────────────────
  static const List<BoxShadow> shadowLow = [
    BoxShadow(
      color: Color(0x55000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> shadowMedium = [
    BoxShadow(
      color: Color(0x70000000),
      blurRadius: 14,
      offset: Offset(0, 5),
    ),
  ];

  static const List<BoxShadow> shadowDossier = [
    BoxShadow(
      color: Color(0x88050302),
      blurRadius: 20,
      spreadRadius: 1,
      offset: Offset(0, 8),
    ),
  ];

  static List<BoxShadow> glowColor(Color color, {double blur = 10}) => [
        BoxShadow(
          color: color.withAlpha(70),
          blurRadius: blur,
          offset: const Offset(0, 2),
        ),
      ];

  // ─── Estilos Tipográficos Semánticos ──────────────────────────────────────
  static const TextStyle displayLarge = TextStyle(
    fontFamilyFallback: editorialSerifFallback,
    color: NexusColors.textIvory,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.2,
    height: 1.2,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamilyFallback: editorialSerifFallback,
    color: NexusColors.textIvory,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    height: 1.25,
  );

  static const TextStyle dossierTitle = TextStyle(
    fontFamilyFallback: editorialSerifFallback,
    color: NexusColors.textIvory,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
    height: 1.25,
  );

  static const TextStyle sectionOverline = TextStyle(
    fontFamilyFallback: cleanSansFallback,
    color: NexusColors.brassPrimary,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.0,
  );

  static const TextStyle hudLabel = TextStyle(
    fontFamilyFallback: cleanSansFallback,
    color: NexusColors.textIvory,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
  );

  static const TextStyle bodyPrimary = TextStyle(
    fontFamilyFallback: cleanSansFallback,
    color: NexusColors.textParchment,
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    height: 1.38,
  );

  static const TextStyle bodySecondary = TextStyle(
    fontFamilyFallback: cleanSansFallback,
    color: NexusColors.textMuted,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.35,
  );

  static const TextStyle clueTestimony = TextStyle(
    fontFamilyFallback: editorialSerifFallback,
    color: NexusColors.textIvory,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.32,
  );

  static const TextStyle archivalCode = TextStyle(
    fontFamilyFallback: archivalMonoFallback,
    color: NexusColors.brassPrimary,
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
  );
}
