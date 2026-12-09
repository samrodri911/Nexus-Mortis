import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/game/hints/models/hint_cost.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/player/models/player_board_state.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';

/// Orquesta la compra de pistas verificando los fondos del jugador.
class HintEconomyService {
  HintEconomyService({
    required this.progressionService,
    required this.hintService,
    this.costs = HintCost.defaults,
    this.onHintPurchased,
    this.onHintMessagePurchased,
  });

  final ProgressionService progressionService;
  final HintService hintService;
  final HintCost costs;
  VoidCallback? onHintPurchased;
  ValueChanged<String>? onHintMessagePurchased;
  bool _isBuying = false;

  /// Intenta comprar una pista.
  /// Si no hay fondos suficientes, ocurre un error en generación o ya hay una
  /// compra en curso, retorna null sin descontar monedas.
  /// Si la pista no es accionable (`isActionable == false`), tampoco cobra monedas.
  HintResult? buyHint(
    HintType type,
    CaseData caseData,
    PlayerBoardState state,
    ValidationService validationService, {
    List<String> previousHints = const [],
    Set<String> reviewedClueIds = const {},
  }) {
    if (_isBuying) {
      return null;
    }

    final cost = _getCost(type);
    if (progressionService.progress.coins < cost) {
      return null;
    }

    _isBuying = true;
    try {
      final hint = hintService.generateHint(
        type,
        caseData,
        state,
        validationService,
        previousHints: previousHints,
        reviewedClueIds: reviewedClueIds,
      );

      if (!hint.isActionable) {
        return hint;
      }

      if (progressionService.spendCoins(cost)) {
        onHintPurchased?.call();
        onHintMessagePurchased?.call(hint.message);
        return hint;
      }

      return null;
    } catch (e, st) {
      debugPrint('[HintEconomyService.buyHint] Error generando ayuda: $e\n$st');
      return null;
    } finally {
      _isBuying = false;
    }
  }

  int _getCost(HintType type) {
    switch (type) {
      case HintType.soft:
        return costs.soft;
      case HintType.medium:
        return costs.medium;
      case HintType.reveal:
        return costs.reveal;
    }
  }
}
