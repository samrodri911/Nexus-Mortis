import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/data/repositories/progress_repository.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/models/reward_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';

/// Servicio encargado de gestionar el progreso del jugador.
///
/// Es independiente de la UI y del motor del juego. Expone el estado a través
/// de [progressNotifier] para que Flutter reaccione a los cambios.
class ProgressionService {
  ProgressionService(
    this._repository, {
    PlayerProgress? initialProgress,
  }) {
    progressNotifier = ValueNotifier<PlayerProgress>(
      initialProgress ?? PlayerProgress.empty(),
    );
  }

  final ProgressRepository _repository;
  late final ValueNotifier<PlayerProgress> progressNotifier;
  Future<void> _persistChain = Future<void>.value();
  int _inFlightPersistCount = 0;
  bool _isStorageClosing = false;

  PlayerProgress get progress => progressNotifier.value;

  bool get hasPendingWrites => _inFlightPersistCount > 0;

  /// Impide nuevas escrituras diferidas tras iniciar el cierre del almacenamiento,
  /// permitiendo que finalicen las ya encoladas.
  void markStorageClosing() {
    _isStorageClosing = true;
  }

  /// Espera a que terminen todas las escrituras ya encoladas.
  Future<void> flushPendingWrites() => _persistChain;

  /// Determina si un caso está desbloqueado basándose en las dependencias
  /// del propio caso, el progreso actual o la secuencia del listado de campaña.
  bool isCaseUnlocked(CaseData caseData, {List<CaseData>? allCases, int? index}) {
    // 1. Si no requiere caso previo, o es el primer caso de la lista (índice 0 o primer elemento), SIEMPRE está desbloqueado
    if (caseData.requiredCaseId == null ||
        index == 0 ||
        (allCases != null && allCases.isNotEmpty && allCases.first.id == caseData.id)) {
      return true;
    }

    if (progress.completedCases.containsKey(caseData.requiredCaseId)) {
      return true;
    }

    // Regla de progresión secuencial: si el caso anterior en el listado fue completado,
    // este caso queda automáticamente desbloqueado.
    if (allCases != null && index != null && index > 0) {
      final prevCase = allCases[index - 1];
      if (progress.completedCases.containsKey(prevCase.id)) {
        return true;
      }
    }

    return false;
  }

  /// Verifica si un caso ya fue completado.
  bool isCaseCompleted(String caseId) {
    return progress.completedCases.containsKey(caseId);
  }

  /// Devuelve el próximo caso de campaña desbloqueado y no completado.
  CaseData? getNextCampaignCase(List<CaseData> campaignCases) {
    for (final caseData in campaignCases) {
      if (isCaseUnlocked(caseData) && !isCaseCompleted(caseData.id)) {
        return caseData;
      }
    }
    return null;
  }

  /// Marca un caso como completado y otorga recompensas de forma diferencial.
  ///
  /// - En la primera resolución otorga todas las monedas y estrellas.
  /// - Al rejugar un caso ya resuelto, únicamente acredita el diferencial positivo
  ///   si el jugador mejora su récord de estrellas.
  Future<RewardData> completeCase(
    String caseId,
    RewardData reward, {
    int? previousBestCoins,
  }) async {
    final existing = progress.completedCases[caseId];
    if (existing != null) {
      if (reward.stars <= existing.starsEarned) {
        return const RewardData(coins: 0, stars: 0);
      }

      final deltaStars = reward.stars - existing.starsEarned;
      final prevCoins = previousBestCoins ?? 0;
      final deltaCoins = previousBestCoins != null
          ? (reward.coins > prevCoins ? reward.coins - prevCoins : 0)
          : ((reward.coins * deltaStars) / (reward.stars > 0 ? reward.stars : 1))
              .round();

      final nextProgress = progress.copyWithCompletion(
        caseId: caseId,
        earnedCoins: deltaCoins,
        earnedStars: reward.stars,
      );

      await _persistTarget(nextProgress);
      progressNotifier.value = nextProgress;
      return RewardData(coins: deltaCoins, stars: deltaStars);
    }

    final nextProgress = progress.copyWithCompletion(
      caseId: caseId,
      earnedCoins: reward.coins,
      earnedStars: reward.stars,
    );

    await _persistTarget(nextProgress);
    progressNotifier.value = nextProgress;
    return reward;
  }

  /// Gasta monedas, retorna false si no hay fondos suficientes.
  bool spendCoins(int amount) {
    if (progress.coins < amount) return false;
    final nextProgress = progress.copyWithSpend(amount);
    progressNotifier.value = nextProgress;
    if (!_isStorageClosing) {
      _persistTarget(nextProgress).catchError((_) {});
    }
    return true;
  }

  /// Añade monedas garantizando persistencia ordenada antes de notificar al estado en memoria.
  Future<void> addCoins(int amount) async {
    if (amount <= 0) return;
    final nextProgress = progress.copyWithAdd(amount);
    await _persistTarget(nextProgress);
    progressNotifier.value = nextProgress;
  }

  /// Guarda el progreso indicado de forma secuencial sin romper la cola ante fallos.
  Future<void> _persistTarget(PlayerProgress target) {
    if (_isStorageClosing) {
      return Future<void>.error(
        StateError('Cannot persist progress while storage is closing.'),
      );
    }
    _inFlightPersistCount++;
    final next = _persistChain.then((_) async {
      await _repository.saveProgress(target);
    });
    final tracked = next.whenComplete(() {
      _inFlightPersistCount--;
    });
    _persistChain = tracked.catchError((_) {});
    return tracked;
  }
}
