import 'package:flutter/widgets.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';

/// Indica si el usuario o el sistema operativo prefieren reducir el movimiento.
bool isReducedMotion(BuildContext context) {
  return MediaQuery.disableAnimationsOf(context) ||
      NexusSettingsService.instance.current.reducedMotion;
}

/// Devuelve [Duration.zero] cuando el movimiento reducido está activo.
Duration effectiveDuration(BuildContext context, Duration normal) {
  return isReducedMotion(context) ? Duration.zero : normal;
}
