import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';

/// Configuración central de [ThemeData] para la identidad visual de Nexus Mortis.
class NexusTheme {
  const NexusTheme._();

  static ThemeData build() {
    const colorScheme = ColorScheme.dark(
      primary: NexusColors.brassPrimary,
      onPrimary: NexusColors.inkCharcoal,
      secondary: NexusColors.waxCrimson,
      onSecondary: NexusColors.textIvory,
      surface: NexusColors.deskWalnut,
      onSurface: NexusColors.textIvory,
      error: NexusColors.waxBright,
      onError: NexusColors.textIvory,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamilyFallback: NexusTokens.cleanSansFallback,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: NexusColors.deskMahogany,
      canvasColor: NexusColors.deskWalnut,
      dividerColor: NexusColors.deskBorder,
      splashColor: NexusColors.brassPrimary.withAlpha(28),
      highlightColor: NexusColors.brassPrimary.withAlpha(18),
      appBarTheme: const AppBarTheme(
        backgroundColor: NexusColors.deskWalnut,
        foregroundColor: NexusColors.textIvory,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: NexusTokens.displayMedium,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: NexusColors.deskWalnut,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexusTokens.radiusLg),
          side: const BorderSide(color: NexusColors.brassBurnished, width: 1.5),
        ),
        titleTextStyle: NexusTokens.displayMedium,
        contentTextStyle: NexusTokens.bodyPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: NexusColors.deskCedar,
        contentTextStyle: NexusTokens.bodyPrimary.copyWith(
          color: NexusColors.textIvory,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
          side: const BorderSide(color: NexusColors.brassBurnished, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: NexusColors.brassPrimary,
          foregroundColor: NexusColors.inkCharcoal,
          disabledBackgroundColor: NexusColors.deskCedar,
          disabledForegroundColor: NexusColors.textDisabled,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: NexusTokens.hudLabel.copyWith(
            fontSize: 13,
            letterSpacing: 1.3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NexusColors.textParchment,
          side: const BorderSide(color: NexusColors.brassBurnished, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: NexusTokens.hudLabel.copyWith(letterSpacing: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: NexusColors.brassPrimary,
          textStyle: NexusTokens.hudLabel,
        ),
      ),
    );
  }
}
