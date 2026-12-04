import 'package:flutter/material.dart';

/// Paleta cromática y perfiles visuales centralizados de Nexus Mortis.
///
/// Dirección artística: "La Mesa del Inspector" (Archivo Noir Arquitectónico).
/// Combina caoba oscura, nogal ahumado, pergamino envejecido, latón bruñido,
/// lacre carmesí y tintas estilográficas de investigación.
class NexusColors {
  const NexusColors._();

  // ─── Superficies de Mesa (Caoba, Nogal y Cuero) ───────────────────────────
  static const Color deskAbyss = Color(0xFF0E0B09);
  static const Color deskMahogany = Color(0xFF16110E);
  static const Color deskWalnut = Color(0xFF201814);
  static const Color deskCedar = Color(0xFF2B211B);
  static const Color deskLeather = Color(0xFF352820);
  static const Color deskBorder = Color(0xFF46362B);
  static const Color deskSubtleLine = Color(0xFF2E231C);

  // ─── Pergamino, Papel Vellum y Plano Arquitectónico ───────────────────────
  static const Color parchmentLight = Color(0xFFF6F1E7);
  static const Color parchmentBase = Color(0xFFEEE5D5);
  static const Color parchmentAged = Color(0xFFE2D5C0);
  static const Color parchmentShadow = Color(0xFFCBBBA2);
  static const Color blueprintPaper = Color(0xFFF1ECE1);
  static const Color blueprintGrid = Color(0xFFD5CEC0);
  static const Color blueprintMargin = Color(0xFFE5DDD0);

  // ─── Tintas sobre Pergamino ───────────────────────────────────────────────
  static const Color inkCharcoal = Color(0xFF221C18);
  static const Color inkSepia = Color(0xFF4E4035);
  static const Color inkMuted = Color(0xFF7A6A5B);

  // ─── Latón Antiguo y Oro Bruñido ──────────────────────────────────────────
  static const Color brassBright = Color(0xFFECD296);
  static const Color brassPrimary = Color(0xFFCFA75B);
  static const Color brassBurnished = Color(0xFF9C7838);
  static const Color brassDark = Color(0xFF5B441D);
  static const Color brassGlow = Color(0x38CFA75B);

  // ─── Lacre, Tintas de Investigación y Estados ─────────────────────────────
  static const Color waxCrimson = Color(0xFFA8282B);
  static const Color waxBright = Color(0xFFD64545);
  static const Color waxDark = Color(0xFF561315);

  static const Color prussianInk = Color(0xFF244D73);
  static const Color prussianBright = Color(0xFF5D9CE0);
  static const Color prussianSurface = Color(0xFF182838);

  static const Color emeraldSeal = Color(0xFF2B6B4F);
  static const Color emeraldBright = Color(0xFF58B98B);
  static const Color emeraldSurface = Color(0xFF162C23);

  static const Color amberLantern = Color(0xFFD88B2C);
  static const Color tealRule = Color(0xFF2E7D87);
  static const Color tealBright = Color(0xFF78C6D0);

  // ─── Jerarquía de Texto sobre Superficies Oscuras ─────────────────────────
  static const Color textIvory = Color(0xFFF5EFE6);
  static const Color textParchment = Color(0xFFD9CBB8);
  static const Color textMuted = Color(0xFF9E8E7B);
  static const Color textDisabled = Color(0xFF615449);

  // ─── Colores de Dificultad ────────────────────────────────────────────────
  static const Color difficultyEasy = Color(0xFF4E9A6F);
  static const Color difficultyMedium = Color(0xFFD88B2C);
  static const Color difficultyHard = Color(0xFFC84343);
}

/// Perfil visual puramente presentacional para sospechosos y víctima.
///
/// Asocia retratos ilustrados y colores de lacre/ficha sin modificar [SuspectData].
class SuspectVisualProfile {
  const SuspectVisualProfile({
    required this.accentColor,
    required this.surfaceColor,
    required this.portraitAsset,
    required this.isVictim,
  });

  final Color accentColor;
  final Color surfaceColor;
  final String portraitAsset;
  final bool isVictim;

  static const List<Color> _fallbackPalette = [
    Color(0xFF3A6EA5), // Azul Prusia
    Color(0xFF3B8EA5), // Verde Esmeralda / Cerceta
    Color(0xFFB54448), // Borgoña
    Color(0xFFC98A35), // Ocre Ámbar
    Color(0xFF52796F), // Pizarra Salvia
    Color(0xFF845EC2), // Ciruela Real
    Color(0xFFB56545), // Siena Tostado
    Color(0xFF8D7B4C), // Bronce Antiguo
  ];

  static const List<String> _fallbackPortraits = [
    'assets/game/portraits/suspect_juan.png',
    'assets/game/portraits/suspect_ana.png',
    'assets/game/portraits/suspect_carlos.png',
    'assets/game/portraits/suspect_maria.png',
    'assets/game/portraits/suspect_pedro.png',
    'assets/game/portraits/suspect_sofia.png',
    'assets/game/portraits/suspect_lucia.png',
    'assets/game/portraits/suspect_diego.png',
  ];

  static SuspectVisualProfile resolve(
    String suspectId,
    String suspectName, {
    String? victimId,
  }) {
    final normId = suspectId.trim().toLowerCase();
    final normName = suspectName.trim().toLowerCase();
    final isVictim = normId == 'victim' ||
        (victimId != null && suspectId == victimId) ||
        normName == 'víctima' ||
        normName == 'victima';

    if (isVictim) {
      return const SuspectVisualProfile(
        accentColor: NexusColors.waxBright,
        surfaceColor: Color(0xFF2D1416),
        portraitAsset: 'assets/game/portraits/victim.png',
        isVictim: true,
      );
    }

    if (normId.contains('juan') || normName.contains('juan')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFF4A80B8),
        surfaceColor: Color(0xFF182433),
        portraitAsset: 'assets/game/portraits/suspect_juan.png',
        isVictim: false,
      );
    }
    if (normId.contains('ana') || normName == 'ana') {
      return const SuspectVisualProfile(
        accentColor: Color(0xFF469B76),
        surfaceColor: Color(0xFF162B22),
        portraitAsset: 'assets/game/portraits/suspect_ana.png',
        isVictim: false,
      );
    }
    if (normId.contains('carlos') || normName.contains('carlos')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFFC45155),
        surfaceColor: Color(0xFF2E181A),
        portraitAsset: 'assets/game/portraits/suspect_carlos.png',
        isVictim: false,
      );
    }
    if (normId.contains('maria') || normName.contains('maría') || normName.contains('maria')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFFD0943E),
        surfaceColor: Color(0xFF2D2214),
        portraitAsset: 'assets/game/portraits/suspect_maria.png',
        isVictim: false,
      );
    }
    if (normId.contains('pedro') || normName.contains('pedro')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFF568A94),
        surfaceColor: Color(0xFF17272B),
        portraitAsset: 'assets/game/portraits/suspect_pedro.png',
        isVictim: false,
      );
    }
    if (normId.contains('sofia') || normName.contains('sofía') || normName.contains('sofia')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFF9B6BC6),
        surfaceColor: Color(0xFF251A30),
        portraitAsset: 'assets/game/portraits/suspect_sofia.png',
        isVictim: false,
      );
    }
    if (normId.contains('lucia') || normName.contains('lucía') || normName.contains('lucia')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFFC77350),
        surfaceColor: Color(0xFF2E1E17),
        portraitAsset: 'assets/game/portraits/suspect_lucia.png',
        isVictim: false,
      );
    }
    if (normId.contains('diego') || normName.contains('diego')) {
      return const SuspectVisualProfile(
        accentColor: Color(0xFFA29058),
        surfaceColor: Color(0xFF282418),
        portraitAsset: 'assets/game/portraits/suspect_diego.png',
        isVictim: false,
      );
    }

    // Fallback determinista para cualquier otro identificador
    int hash = 0;
    for (int i = 0; i < normId.length; i++) {
      hash = (hash * 31 + normId.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    final idx = hash % _fallbackPalette.length;
    final accent = _fallbackPalette[idx];
    return SuspectVisualProfile(
      accentColor: accent,
      surfaceColor: Color.lerp(NexusColors.deskWalnut, accent, 0.22)!,
      portraitAsset: _fallbackPortraits[idx],
      isVictim: false,
    );
  }
}
