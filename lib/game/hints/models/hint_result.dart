import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';

/// Resultado generado al solicitar una pista.
class HintResult {
  const HintResult({
    required this.type,
    required this.message,
    this.isActionable = true,
    this.visualFocus,
  });

  final HintType type;
  final String message;

  /// Indica si la ayuda aportó información útil accionable; cuando es `false`
  /// (por ejemplo, todos los implicados ya están ubicados correctamente),
  /// no se cobran monedas.
  final bool isActionable;

  /// Foco visual contextual opcional para destacar en el tablero Flame.
  final HintVisualFocus? visualFocus;
}
