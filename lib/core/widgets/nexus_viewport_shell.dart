import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';

/// Envoltorio responsive que conserva la interfaz móvil intacta y enmarca
/// la experiencia en tablet y escritorio dentro de un contenedor vertical
/// centrado sobre el escritorio ambiental de Nexus Mortis.
class NexusViewportShell extends StatelessWidget {
  const NexusViewportShell({
    super.key,
    required this.child,
  });

  final Widget? child;

  static const double mobileBreakpoint = 600.0;
  static const double desktopBreakpoint = 960.0;
  static const double desktopShellWidth = 448.0;
  static const double tabletMaxShellWidth = 580.0;
  static const double tabletMinSideMargin = 24.0;
  static const double tabletWidthFraction = 0.78;

  static const Key shellFrameKey = ValueKey<String>('nexus_viewport_shell_frame');

  /// Calcula el ancho del contenedor para [viewportWidth], o `null` en móvil
  /// para mantener el diseño a pantalla completa sin envoltorios.
  static double? resolveShellWidth(double viewportWidth) {
    if (viewportWidth < mobileBreakpoint) {
      return null;
    }

    final maxAllowed = math.max(0.0, viewportWidth - (tabletMinSideMargin * 2));
    if (viewportWidth >= desktopBreakpoint) {
      return math.min(desktopShellWidth, maxAllowed);
    }

    final proportional = math.min(
      tabletMaxShellWidth,
      viewportWidth * tabletWidthFraction,
    );
    return math.min(maxAllowed, proportional);
  }

  @override
  Widget build(BuildContext context) {
    final innerChild = child;
    if (innerChild == null) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final viewportHeight = constraints.maxHeight;
        final shellWidth = resolveShellWidth(viewportWidth);

        if (shellWidth == null) {
          return innerChild;
        }

        final sideMargin = math.max(0.0, (viewportWidth - shellWidth) / 2);
        final mediaQuery = MediaQuery.of(context);
        final adjustedPadding = _trimHorizontalInsets(
          mediaQuery.padding,
          sideMargin,
        );
        final adjustedViewPadding = _trimHorizontalInsets(
          mediaQuery.viewPadding,
          sideMargin,
        );

        final framedChild = MediaQuery(
          data: mediaQuery.copyWith(
            size: Size(shellWidth, viewportHeight),
            padding: adjustedPadding,
            viewPadding: adjustedViewPadding,
          ),
          child: innerChild,
        );

        return SizedBox.expand(
          child: RepaintBoundary(
            child: DeskAtmosphereBackground(
              child: Center(
                child: Container(
                  key: shellFrameKey,
                  width: shellWidth,
                  height: viewportHeight,
                  decoration: BoxDecoration(
                    color: NexusColors.deskMahogany,
                    boxShadow: NexusTokens.shadowDossier,
                  ),
                  foregroundDecoration: BoxDecoration(
                    border: Border.symmetric(
                      vertical: BorderSide(
                        color: NexusColors.brassBurnished.withAlpha(140),
                        width: 1.0,
                      ),
                    ),
                  ),
                  child: ClipRect(child: framedChild),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static EdgeInsets _trimHorizontalInsets(EdgeInsets insets, double margin) {
    return insets.copyWith(
      left: math.max(0.0, insets.left - margin),
      right: math.max(0.0, insets.right - margin),
    );
  }
}
