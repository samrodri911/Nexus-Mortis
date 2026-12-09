import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_definition.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/progression/models/reward_data.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/results/services/star_calculator.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/models/game_session.dart';
import 'package:nexus_mortis/game/session/models/game_session_status.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

/// Servicio orquestador del ciclo de vida de una partida en Nexus Mortis.
///
/// Coordina la transición entre estados (start, resume, pause, complete, abandon),
/// asegurando la sincronización atómica e idempotente entre el estado lógico, persistencia,
/// progresión, estadísticas y logros.
class GameSessionService {
  GameSessionService({
    required this.progressionService,
    required this.saveGameService,
    required this.statisticsService,
    required this.achievementService,
    this.starCalculator = const StarCalculator(),
  });

  final ProgressionService progressionService;
  final SaveGameService saveGameService;
  final StatisticsService statisticsService;
  final AchievementService achievementService;
  final StarCalculator starCalculator;

  final ValueNotifier<GameSession?> sessionNotifier = ValueNotifier<GameSession?>(null);
  final ValueNotifier<Set<String>> reviewedCluesNotifier =
      ValueNotifier<Set<String>>(const {});

  /// Mensaje amigable del último fallo de almacenamiento en segundo plano o pausa.
  final ValueNotifier<String?> lastStorageError = ValueNotifier<String?>(null);

  void clearStorageError() {
    if (lastStorageError.value != null) {
      lastStorageError.value = null;
    }
  }

  BoardController? _activeController;
  CaseData? _currentCase;
  ActiveGameState? _activeState;
  Timer? _autosaveTimer;
  Future<void> _saveChain = Future.value();
  GameSessionStatus _statusBeforePause = GameSessionStatus.playing;

  // Métricas de la sesión actual en memoria
  int _hintsUsed = 0;
  int _mistakes = 0;
  Duration _accumulatedDuration = Duration.zero;
  DateTime? _lastActiveSegmentStart;
  Set<String> _reviewedClueIds = {};
  List<String> _purchasedHints = [];

  GameResult? _lastResult;
  List<AchievementDefinition> _lastUnlockedAchievements = [];
  _PendingCompletion? _pendingCompletion;
  Future<GameResult>? _completionFuture;
  Future<void>? _pauseFuture;
  bool _resumeRequestedDuringPause = false;
  bool _isStorageClosing = false;
  int _inFlightSaveCount = 0;
  bool _finalizedBeforeRestart = false;

  GameSession? get currentSession => sessionNotifier.value;

  bool get hasPendingSaves =>
      _inFlightSaveCount > 0 ||
      _autosaveTimer != null ||
      _pauseFuture != null ||
      _completionFuture != null;

  /// Impide iniciar nuevas escrituras cuando comienza el cierre del almacenamiento,
  /// permitiendo que concluyan las operaciones ya encoladas.
  void markStorageClosing() {
    _isStorageClosing = true;
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
  }

  /// Espera a que terminen todas las operaciones de guardado ya iniciadas o encoladas.
  Future<void> flushPendingSaves() async {
    if (_autosaveTimer != null) {
      _autosaveTimer?.cancel();
      _autosaveTimer = null;
      if (!_isStorageClosing &&
          hasActiveSession &&
          _activeController != null &&
          _pauseFuture == null &&
          _completionFuture == null) {
        await saveProgressSnapshot();
      }
    }

    while (_pauseFuture != null ||
        _completionFuture != null ||
        _inFlightSaveCount > 0) {
      final pendingPause = _pauseFuture;
      if (pendingPause != null) {
        try {
          await pendingPause;
        } catch (_) {}
      }
      final pendingCompletion = _completionFuture;
      if (pendingCompletion != null) {
        try {
          await pendingCompletion;
        } catch (_) {}
      }
      await _saveChain;
    }
  }

  bool get hasActiveSession =>
      currentSession != null &&
      (currentSession!.status == GameSessionStatus.playing ||
       currentSession!.status == GameSessionStatus.awaitingKiller);

  CaseData? get currentCase => _currentCase;

  ActiveGameState? get activeState => _activeState;

  int get hintsUsed => _hintsUsed;

  int get mistakes => _mistakes;

  Set<String> get reviewedClueIds => Set.unmodifiable(_reviewedClueIds);

  List<String> get purchasedHints => List.unmodifiable(_purchasedHints);

  Duration get elapsedDuration {
    if (_lastActiveSegmentStart == null) {
      return _accumulatedDuration;
    }
    return _accumulatedDuration + DateTime.now().difference(_lastActiveSegmentStart!);
  }

  List<AchievementDefinition> get lastUnlockedAchievements => _lastUnlockedAchievements;

  /// Registra el uso exitoso de una pista.
  void recordHintUsed() {
    _hintsUsed++;
    scheduleAutosave();
  }

  /// Almacena el texto de una pista adquirida durante la sesión.
  void recordPurchasedHint(String message) {
    if (message.trim().isEmpty) return;
    _purchasedHints = [..._purchasedHints, message];
    scheduleAutosave();
  }

  /// Alterna el tachado de una pista o regla consultada por el jugador.
  void toggleReviewedClue(String clueId) {
    final next = Set<String>.from(_reviewedClueIds);
    if (!next.add(clueId)) {
      next.remove(clueId);
    }
    _reviewedClueIds = next;
    reviewedCluesNotifier.value = Set.unmodifiable(next);
    scheduleAutosave();
  }

  /// Registra una acción errónea o corrección explícita del jugador.
  void recordMistake() {
    _mistakes++;
    scheduleAutosave();
  }

  /// Registra el [BoardController] activo y enlaza eventos de error.
  void registerController(BoardController controller) {
    _activeController = controller;
    _activeController?.onMistakeOccurred = recordMistake;
  }

  /// Desregistra el [BoardController] al salir o destruir la vista del juego.
  void unregisterController() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _activeController?.onMistakeOccurred = null;
    _activeController = null;
  }

  /// Programa un auto-guardado discreto (debounce) tras cambios del jugador.
  void scheduleAutosave() {
    if (_isStorageClosing ||
        !hasActiveSession ||
        _activeController == null ||
        _pauseFuture != null ||
        _completionFuture != null) {
      return;
    }
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 500), () {
      saveProgressSnapshot();
    });
  }

  Future<void> _enqueueSave(Future<void> Function() operation) {
    _inFlightSaveCount++;
    final next = _saveChain.then((_) => operation());
    final tracked = next.whenComplete(() {
      _inFlightSaveCount--;
    });
    _saveChain = tracked.catchError((_) {});
    return tracked;
  }

  /// Persiste una instantánea de progreso sin cambiar el estado de reproducción.
  Future<void> saveProgressSnapshot() {
    if (_isStorageClosing) {
      return Future<void>.value();
    }
    return _enqueueSave(() async {
      final session = currentSession;
      final controller = _activeController;
      if (session == null ||
          controller == null ||
          !hasActiveSession ||
          _pauseFuture != null ||
          _completionFuture != null) {
        return;
      }
      try {
        _activeState = await saveGameService.saveCurrentGame(
          session.caseId,
          controller,
          mistakes: _mistakes,
          hintsUsed: _hintsUsed,
          elapsedSeconds: elapsedDuration.inSeconds,
          reviewedClueIds: _reviewedClueIds.toList(),
          purchasedHints: _purchasedHints,
          sessionStatusName: session.status.name,
        );
        lastStorageError.value = null;
      } catch (e, st) {
        debugPrint('[GameSessionService.saveProgressSnapshot] Error guardando partida: $e\n$st');
        lastStorageError.value =
            'No se pudo guardar automáticamente la partida. Reintentaremos al continuar.';
      }
    });
  }

  /// Inicia una nueva sesión de juego para un [CaseData].
  Future<GameSession> startNewGame(CaseData caseData) async {
    // Si ya existe una sesión en juego para este mismo caso, la retornamos (idempotente).
    if (hasActiveSession) {
      if (currentSession!.caseId == caseData.id) {
        return currentSession!;
      }
      throw StateError('Cannot start a new game session while another session is playing.');
    }

    // Proteger contra sobreescritura accidental de otra partida guardada en disco.
    final savedGame = await saveGameService.loadGame();
    if (savedGame != null && savedGame.caseId != caseData.id) {
      throw StateError('Cannot start a new game session because a different game is saved on disk.');
    }

    final now = DateTime.now();
    _autosaveTimer?.cancel();
    _hintsUsed = 0;
    _mistakes = 0;
    _accumulatedDuration = Duration.zero;
    _lastActiveSegmentStart = now;
    _reviewedClueIds = {};
    reviewedCluesNotifier.value = const {};
    _purchasedHints = [];
    _statusBeforePause = GameSessionStatus.playing;
    _lastResult = null;
    _lastUnlockedAchievements = [];
    _pendingCompletion = null;
    _completionFuture = null;
    _finalizedBeforeRestart = false;

    final session = GameSession(
      caseId: caseData.id,
      origin: caseData.origin,
      status: GameSessionStatus.playing,
      startedAt: now,
    );

    _currentCase = caseData;
    _activeState = null;
    sessionNotifier.value = session;
    return session;
  }

  /// Reanuda una partida existente a partir de su [ActiveGameState] y [CaseData].
  Future<GameSession> resumeGame(
    ActiveGameState activeState,
    CaseData caseData,
  ) async {
    if (hasActiveSession) {
      if (currentSession!.caseId == caseData.id) {
        return currentSession!;
      }
      throw StateError('Cannot resume a game session while another session is active.');
    }

    final now = DateTime.now();
    _autosaveTimer?.cancel();
    _hintsUsed = activeState.hintsUsed;
    _mistakes = activeState.mistakes;
    _accumulatedDuration = Duration(seconds: activeState.elapsedSeconds);
    _lastActiveSegmentStart = now;
    _reviewedClueIds = activeState.reviewedClueIds.toSet();
    reviewedCluesNotifier.value = Set.unmodifiable(_reviewedClueIds);
    _purchasedHints = List<String>.from(activeState.purchasedHints);
    _statusBeforePause = GameSessionStatus.playing;
    _lastResult = null;
    _lastUnlockedAchievements = [];
    _pendingCompletion = null;
    _completionFuture = null;
    _finalizedBeforeRestart =
        activeState.sessionStatusName == GameSessionStatus.solved.name;

    final session = GameSession(
      caseId: caseData.id,
      origin: caseData.origin,
      status: GameSessionStatus.playing,
      startedAt: activeState.savedAt,
      lastResumedAt: now,
    );

    _currentCase = caseData;
    _activeState = activeState;
    sessionNotifier.value = session;
    return session;
  }

  /// Pasa la sesión al estado de espera de acusación del asesino y persiste el tablero.
  void setAwaitingKiller() {
    final session = currentSession;
    if (session == null ||
        (session.status != GameSessionStatus.playing &&
         session.status != GameSessionStatus.paused)) {
      return;
    }

    _statusBeforePause = GameSessionStatus.awaitingKiller;
    sessionNotifier.value = session.copyWith(
      status: GameSessionStatus.awaitingKiller,
    );
    unawaited(saveProgressSnapshot());
  }

  /// Revierte el estado `awaitingKiller` a `playing` si el usuario cancela la acusación.
  void cancelAwaitingKiller() {
    final session = currentSession;
    if (session == null || session.status != GameSessionStatus.awaitingKiller) {
      return;
    }
    _statusBeforePause = GameSessionStatus.playing;
    sessionNotifier.value = session.copyWith(
      status: GameSessionStatus.playing,
    );
  }

  /// Reactiva la sesión y el cronómetro cuando la app regresa de segundo plano.
  void resumeFromBackground() {
    final session = currentSession;
    if (session == null) return;

    // Si el evento `resumed` llega mientras `pauseGame()` sigue guardando tras
    // un estado `inactive`, marcamos la reanudación para no congelar en `paused`.
    if (_pauseFuture != null) {
      _resumeRequestedDuringPause = true;
      _lastActiveSegmentStart ??= DateTime.now();
      return;
    }

    if (session.status != GameSessionStatus.paused) {
      return;
    }
    _lastActiveSegmentStart ??= DateTime.now();
    final restoredStatus = _statusBeforePause == GameSessionStatus.awaitingKiller
        ? GameSessionStatus.awaitingKiller
        : GameSessionStatus.playing;
    sessionNotifier.value = session.copyWith(
      status: restoredStatus,
      lastResumedAt: DateTime.now(),
    );
  }

  /// Procesa la deducción del asesino por parte del jugador.
  ///
  /// Retorna el [GameResult] si la acusación fue correcta (completando la partida),
  /// o null si fue incorrecta (incrementando errores y permitiendo reintentar).
  Future<GameResult?> submitKillerDeduction(String suspectId) async {
    final session = currentSession;
    if (session == null) {
      throw StateError('No active session for killer deduction.');
    }

    if (session.status != GameSessionStatus.playing &&
        session.status != GameSessionStatus.awaitingKiller &&
        session.status != GameSessionStatus.paused) {
      throw StateError('Cannot submit killer deduction in state: ${session.status}');
    }

    final caseData = _currentCase;
    if (caseData == null) {
      throw StateError('Current case data is missing.');
    }

    if (suspectId == caseData.killerId) {
      // Deducción correcta: completar caso y otorgar recompensas
      return await completeGame();
    } else {
      // Deducción incorrecta: penalizar y permitir reintentar
      recordMistake();
      return null;
    }
  }

  /// Pausa la partida activa actual y persiste el estado del tablero.
  /// Es idempotente y seguro ante múltiples llamadas concurrentes de ciclo de vida.
  Future<void> pauseGame() {
    final inFlightPause = _pauseFuture;
    if (inFlightPause != null) {
      return inFlightPause;
    }

    if (_isStorageClosing) {
      return Future<void>.value();
    }

    final session = currentSession;
    if (session == null) {
      return Future<void>.value();
    }

    // Solo se permite pausar si el estado es 'playing' o 'awaitingKiller'.
    if (session.status != GameSessionStatus.playing &&
        session.status != GameSessionStatus.awaitingKiller) {
      return Future<void>.value();
    }

    final future = _executePauseGame(session);
    _pauseFuture = future;
    return future.whenComplete(() {
      if (identical(_pauseFuture, future)) {
        _pauseFuture = null;
      }
    });
  }

  Future<void> _executePauseGame(GameSession session) async {
    _resumeRequestedDuringPause = false;
    _autosaveTimer?.cancel();
    _autosaveTimer = null;

    _statusBeforePause = session.status;
    if (_lastActiveSegmentStart != null) {
      _accumulatedDuration += DateTime.now().difference(_lastActiveSegmentStart!);
      _lastActiveSegmentStart = null;
    }

    if (_activeController != null) {
      await _enqueueSave(() async {
        try {
          _activeState = await saveGameService.saveCurrentGame(
            session.caseId,
            _activeController!,
            mistakes: _mistakes,
            hintsUsed: _hintsUsed,
            elapsedSeconds: _accumulatedDuration.inSeconds,
            reviewedClueIds: _reviewedClueIds.toList(),
            purchasedHints: _purchasedHints,
            sessionStatusName: _statusBeforePause.name,
          );
          lastStorageError.value = null;
        } catch (e, st) {
          debugPrint('[GameSessionService.pauseGame] Error persistiendo pausa: $e\n$st');
          lastStorageError.value =
              'No se pudo guardar la partida en el almacenamiento local.';
        }
      });
    }

    if (_resumeRequestedDuringPause) {
      _resumeRequestedDuringPause = false;
      _lastActiveSegmentStart ??= DateTime.now();
      sessionNotifier.value = session.copyWith(
        status: _statusBeforePause,
        lastResumedAt: DateTime.now(),
      );
      return;
    }

    sessionNotifier.value = session.copyWith(
      status: GameSessionStatus.paused,
      pausedAt: DateTime.now(),
    );
  }

  /// Abandona la partida actual, eliminando el estado guardado en disco y limpiando la sesión.
  /// No otorga progreso ni recompensas.
  Future<void> abandonGame() async {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    await saveGameService.clearGame();

    final session = currentSession;
    if (session != null) {
      sessionNotifier.value = session.copyWith(
        status: GameSessionStatus.abandoned,
      );
    }

    clearSession();
  }

  /// Completa la partida actual de forma idempotente y segura ante fallos parciales.
  ///
  /// Calcula estrellas, recompensas, genera el [GameResult], actualiza progreso,
  /// estadísticas y logros antes de limpiar la partida guardada en disco.
  /// Ante errores intermedios o reinicios con guardado residual, permite reintentar
  /// sin duplicar recompensas, estadísticas ni logros.
  Future<GameResult> completeGame() {
    final inFlight = _completionFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final session = currentSession;
    if (session == null) {
      return Future<GameResult>.error(
        StateError('No active session to complete.'),
      );
    }

    // Idempotencia: si ya está resuelto, retornamos el resultado previo sin duplicar nada.
    if (session.status == GameSessionStatus.solved && _lastResult != null) {
      return Future<GameResult>.value(_lastResult!);
    }

    if (session.status != GameSessionStatus.playing &&
        session.status != GameSessionStatus.paused &&
        session.status != GameSessionStatus.awaitingKiller) {
      return Future<GameResult>.error(
        StateError('Cannot complete game from state: ${session.status}'),
      );
    }

    final future = _executeCompleteGame(session);
    _completionFuture = future;
    return future.whenComplete(() {
      if (identical(_completionFuture, future)) {
        _completionFuture = null;
      }
    });
  }

  Future<GameResult> _executeCompleteGame(GameSession session) async {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;

    if (_lastActiveSegmentStart != null) {
      _accumulatedDuration += DateTime.now().difference(_lastActiveSegmentStart!);
      _lastActiveSegmentStart = null;
    }

    final caseData = _currentCase;
    if (caseData == null) {
      throw StateError('Current case data is missing.');
    }

    final pending = _pendingCompletion ??= _buildPendingCompletion(
      session: session,
      caseData: caseData,
    );

    if (_finalizedBeforeRestart && progressionService.isCaseCompleted(session.caseId)) {
      pending.progressSaved = true;
      final statsAlreadySaved =
          statisticsService.statistics.bestStarsPerCase.containsKey(session.caseId);
      if (statsAlreadySaved) {
        pending.statisticsSaved = true;
      }
      pending.result ??= GameResult(
        caseId: session.caseId,
        caseOrigin: session.origin,
        solved: true,
        stars: pending.stars,
        coinsEarned: statsAlreadySaved ? 0 : pending.rawCoins,
        hintsUsed: pending.hintsUsed,
        mistakes: pending.mistakes,
        duration: pending.duration,
        difficulty: caseData.difficulty,
        newStarsEarned: 0,
        isReplay: pending.prevBestCoins != null,
      );
    }

    // 1. Guardar progreso y acreditar recompensas antes de actualizar stats/limpiar partida
    if (!pending.progressSaved) {
      final creditedReward = await progressionService.completeCase(
        session.caseId,
        RewardData(coins: pending.rawCoins, stars: pending.stars),
        previousBestCoins: pending.prevBestCoins,
      );

      pending.result = GameResult(
        caseId: session.caseId,
        caseOrigin: session.origin,
        solved: true,
        stars: pending.stars,
        coinsEarned: creditedReward.coins,
        hintsUsed: pending.hintsUsed,
        mistakes: pending.mistakes,
        duration: pending.duration,
        difficulty: caseData.difficulty,
        newStarsEarned: creditedReward.stars,
        isReplay: pending.prevBestCoins != null,
      );
      pending.progressSaved = true;
    }

    var result = pending.result!;
    _lastResult = result;

    // 2. Registrar estadísticas acumuladas
    if (!pending.statisticsSaved) {
      try {
        await statisticsService.recordResult(result);
        pending.statisticsSaved = true;
      } catch (_) {
        await _markSolvedSnapshotBestEffort(session.caseId);
        rethrow;
      }
    }

    // 3. Evaluar y desbloquear logros
    if (!pending.achievementsSaved) {
      try {
        final newlyUnlocked = await achievementService.processResult(
          result: result,
          statistics: statisticsService.statistics,
          playerProgress: progressionService.progress,
        );
        pending.unlockedAchievements = newlyUnlocked;
        pending.achievementsSaved = true;
      } catch (_) {
        await _markSolvedSnapshotBestEffort(session.caseId);
        rethrow;
      }
    }

    // 3b. Acreditar recompensas en monedas de logros recién desbloqueados (idempotente)
    if (!pending.achievementCoinsCredited) {
      final bonusCoins = pending.unlockedAchievements.fold<int>(
        0,
        (sum, ach) => sum + ach.rewardCoins,
      );
      if (bonusCoins > 0) {
        try {
          await progressionService.addCoins(bonusCoins);
          result = result.copyWith(achievementCoinsEarned: bonusCoins);
          pending.result = result;
          _lastResult = result;
        } catch (_) {
          await _markSolvedSnapshotBestEffort(session.caseId);
          rethrow;
        }
      }
      pending.achievementCoinsCredited = true;
    }
    _lastUnlockedAchievements = pending.unlockedAchievements;

    // 4. Limpiar partida guardada activa al final
    if (!pending.activeGameCleared) {
      try {
        await saveGameService.clearGame();
        pending.activeGameCleared = true;
        _activeState = null;
      } catch (_) {
        await _markSolvedSnapshotBestEffort(session.caseId);
        rethrow;
      }
    }

    // 5. Confirmar estado 'solved'
    sessionNotifier.value = session.copyWith(
      status: GameSessionStatus.solved,
      completedAt: DateTime.now(),
    );
    _pendingCompletion = null;

    return result;
  }

  _PendingCompletion _buildPendingCompletion({
    required GameSession session,
    required CaseData caseData,
  }) {
    final stars = starCalculator.calculateStars(
      solved: true,
      difficulty: caseData.difficulty,
      hintsUsed: _hintsUsed,
      mistakes: _mistakes,
      duration: _accumulatedDuration,
    );

    final rawCoins = starCalculator.calculateCoins(
      solved: true,
      difficulty: caseData.difficulty,
      stars: stars,
    );

    final prevStars =
        progressionService.progress.completedCases[session.caseId]?.starsEarned ??
            0;
    final prevBestCoins = prevStars > 0
        ? starCalculator.calculateCoins(
            solved: true,
            difficulty: caseData.difficulty,
            stars: prevStars,
          )
        : null;

    return _PendingCompletion(
      stars: stars,
      rawCoins: rawCoins,
      prevBestCoins: prevBestCoins,
      hintsUsed: _hintsUsed,
      mistakes: _mistakes,
      duration: _accumulatedDuration,
    );
  }

  Future<void> _markSolvedSnapshotBestEffort(String caseId) async {
    try {
      final candidate = _activeState ?? await saveGameService.loadGame();
      if (candidate == null || candidate.caseId != caseId) return;
      if (candidate.sessionStatusName == GameSessionStatus.solved.name) return;
      final marked = candidate.copyWith(
        sessionStatusName: GameSessionStatus.solved.name,
      );
      await saveGameService.saveSnapshot(marked);
      _activeState = marked;
    } catch (_) {
      // No ocultar el fallo original si el marcado de respaldo también falla.
    }
  }

  /// Limpia las referencias en memoria de la sesión activa.
  void clearSession() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _pendingCompletion = null;
    _completionFuture = null;
    _finalizedBeforeRestart = false;
    sessionNotifier.value = null;
    _activeController = null;
    _currentCase = null;
    _activeState = null;
    _hintsUsed = 0;
    _mistakes = 0;
    _accumulatedDuration = Duration.zero;
    _lastActiveSegmentStart = null;
    _reviewedClueIds = {};
    reviewedCluesNotifier.value = const {};
    _purchasedHints = [];
    _statusBeforePause = GameSessionStatus.playing;
  }
}

class _PendingCompletion {
  _PendingCompletion({
    required this.stars,
    required this.rawCoins,
    required this.prevBestCoins,
    required this.hintsUsed,
    required this.mistakes,
    required this.duration,
  });

  final int stars;
  final int rawCoins;
  final int? prevBestCoins;
  final int hintsUsed;
  final int mistakes;
  final Duration duration;

  GameResult? result;
  List<AchievementDefinition> unlockedAchievements = const [];
  bool progressSaved = false;
  bool statisticsSaved = false;
  bool achievementsSaved = false;
  bool achievementCoinsCredited = false;
  bool activeGameCleared = false;
}
