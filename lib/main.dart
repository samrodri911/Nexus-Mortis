import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart'
    show PlatformDispatcher, debugPrint, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_theme.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/runtime_env.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/core/widgets/nexus_viewport_shell.dart';
import 'package:nexus_mortis/data/local/local_storage_bundle.dart';
import 'package:nexus_mortis/data/local/local_storage_factory.dart';
import 'package:nexus_mortis/features/case_selection/case_selection_page.dart';
import 'package:nexus_mortis/features/case_selection/resume_game_page.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/evaluators/spatial_clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/hints/services/hint_service.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/services/case_campaign_service.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[NexusMortis FlutterError] ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[NexusMortis UncaughtError] $error\n$stack');
    return true;
  };

  if (!kIsWeb && !isFlutterTestEnv) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF16100C),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  await NexusSettingsService.instance.initialize();
  runApp(const _NexusBootstrapApp());
}

class _NexusBootstrapResult {
  const _NexusBootstrapResult({
    required this.storage,
    required this.progressionService,
    required this.saveGameService,
    required this.economyService,
    required this.proceduralCaseService,
    required this.gameSessionService,
    required this.activeGameState,
    this.isEphemeralSession = false,
  });

  final LocalStorageBundle storage;
  final ProgressionService progressionService;
  final SaveGameService saveGameService;
  final HintEconomyService economyService;
  final ProceduralCaseService proceduralCaseService;
  final GameSessionService gameSessionService;
  final ActiveGameState? activeGameState;
  final bool isEphemeralSession;
}

class _NexusBootstrapApp extends StatefulWidget {
  const _NexusBootstrapApp();

  @override
  State<_NexusBootstrapApp> createState() => _NexusBootstrapAppState();
}

class _NexusBootstrapAppState extends State<_NexusBootstrapApp>
    with WidgetsBindingObserver {
  _NexusBootstrapResult? _ready;
  Future<bool>? _closingFuture;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeStorage();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_closeStorageSafely());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached && _ready != null) {
      unawaited(_closeStorageSafely());
    }
  }

  Future<bool> _closeStorageSafely() {
    final inFlightClose = _closingFuture;
    if (inFlightClose != null) return inFlightClose;

    final ready = _ready;
    if (ready == null) return Future<bool>.value(false);

    _ready = null;
    final future = closeStorageAfterFlush(
      storage: ready.storage,
      gameSessionService: ready.gameSessionService,
      progressionService: ready.progressionService,
    );
    _closingFuture = future;
    return future;
  }

  Future<void> _initializeStorage() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    LocalStorageBundle? openedStorage;
    try {
      openedStorage = await openLocalStorage();
      final readyResult = await _buildServicesFromBundle(openedStorage);

      if (!mounted) {
        await openedStorage.close();
        return;
      }

      setState(() {
        _ready = readyResult;
        _isLoading = false;
      });
    } catch (e, st) {
      debugPrint('[NexusMortis Bootstrap] Error inicializando almacenamiento: $e\n$st');
      await openedStorage?.close();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'No se pudo acceder al archivo local de progreso. Verifica el espacio disponible o si la navegación privada bloquea el almacenamiento.';
      });
    }
  }

  Future<void> _startEphemeralSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final memoryStorage = LocalStorageBundle.inMemory();
    final readyResult = await _buildServicesFromBundle(memoryStorage);
    if (!mounted) {
      await memoryStorage.close();
      return;
    }
    setState(() {
      _ready = readyResult;
      _isLoading = false;
    });
  }

  Future<_NexusBootstrapResult> _buildServicesFromBundle(
    LocalStorageBundle storage,
  ) async {
    final progressRepository = storage.progressRepository;
    final activeGameRepository = storage.activeGameRepository;
    final statisticsRepository = storage.statisticsRepository;
    final achievementRepository = storage.achievementRepository;
    final campaignCaseRepository = storage.campaignCaseRepository;

    final initialProgress = await progressRepository.loadProgress();
    final progressionService = ProgressionService(
      progressRepository,
      initialProgress: initialProgress,
    );

    final initialStatistics = await statisticsRepository.loadStatistics();
    final statisticsService = StatisticsService(
      statisticsRepository,
      initialStatistics: initialStatistics,
    );

    final initialAchievements = await achievementRepository.loadAchievements();
    final achievementService = AchievementService(
      achievementRepository,
      initialProgress: initialAchievements,
    );

    final saveGameService = SaveGameService(activeGameRepository);
    final activeGameState = await saveGameService.loadGame();

    final hintService = HintService(
      clueEvaluator: const ClueEvaluator(SpatialClueEvaluator()),
    );
    final economyService = HintEconomyService(
      progressionService: progressionService,
      hintService: hintService,
    );

    final caseCampaignService = CaseCampaignService(
      campaignCaseRepository: campaignCaseRepository,
    );

    final proceduralCaseService = ProceduralCaseService(
      progressionService: progressionService,
      caseCampaignService: caseCampaignService,
    );

    final gameSessionService = GameSessionService(
      progressionService: progressionService,
      saveGameService: saveGameService,
      statisticsService: statisticsService,
      achievementService: achievementService,
    );

    economyService.onHintPurchased = gameSessionService.recordHintUsed;
    economyService.onHintMessagePurchased = gameSessionService.recordPurchasedHint;

    return _NexusBootstrapResult(
      storage: storage,
      progressionService: progressionService,
      saveGameService: saveGameService,
      economyService: economyService,
      proceduralCaseService: proceduralCaseService,
      gameSessionService: gameSessionService,
      activeGameState: activeGameState,
      isEphemeralSession: storage.isEphemeral,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ready;
    if (ready != null) {
      return NexusMortisApp(
        progressionService: ready.progressionService,
        saveGameService: ready.saveGameService,
        economyService: ready.economyService,
        proceduralCaseService: ready.proceduralCaseService,
        gameSessionService: ready.gameSessionService,
        activeGameState: ready.activeGameState,
        isEphemeralSession: ready.isEphemeralSession,
      );
    }

    return MaterialApp(
      title: 'Nexus Mortis',
      debugShowCheckedModeBanner: false,
      theme: NexusTheme.build(),
      home: Scaffold(
        backgroundColor: NexusColors.deskMahogany,
        body: DeskAtmosphereBackground(
          child: SafeArea(
            child: Center(
              child: _isLoading
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/game/illustrations/nexus_mortis_logo.png',
                          width: 148,
                          height: 148,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 12),
                        const CircularProgressIndicator(
                          color: NexusColors.brassPrimary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Abriendo archivo local...',
                          style: NexusTokens.bodySecondary.copyWith(
                            color: NexusColors.textParchment,
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: BrassCornerFrame(
                          backgroundColor: NexusColors.deskWalnut,
                          accentColor: NexusColors.waxBright,
                          padding: const EdgeInsets.all(22),
                          shadows: NexusTokens.shadowDossier,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.storage_rounded,
                                size: 42,
                                color: NexusColors.waxBright,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Error de Archivo Local',
                                style: NexusTokens.displayMedium.copyWith(
                                  fontSize: 19,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _errorMessage ??
                                    'No se pudo inicializar el almacenamiento local.',
                                style: NexusTokens.bodyPrimary,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: _initializeStorage,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Reintentar'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    unawaited(_startEphemeralSession());
                                  },
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Jugar sin guardado local'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'El progreso de esta sesión temporal no se guardará y desaparecerá al cerrar o recargar la página.',
                                style: NexusTokens.bodySecondary.copyWith(
                                  color: NexusColors.amberLantern,
                                  fontSize: 11.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Comportamiento de scroll habilitado para interacción táctil, ratón y trackpad.
class _NexusScrollBehavior extends MaterialScrollBehavior {
  const _NexusScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

/// Drena todas las escrituras ya encoladas antes de cerrar el almacenamiento.
///
/// Si el drenado falla o aún quedan operaciones pendientes, evita cerrar
/// [storage] de forma insegura.
Future<bool> closeStorageAfterFlush({
  required LocalStorageBundle storage,
  required GameSessionService gameSessionService,
  required ProgressionService progressionService,
}) async {
  if (gameSessionService.hasActiveSession) {
    try {
      await gameSessionService.pauseGame();
    } catch (e, st) {
      debugPrint('[NexusMortis Shutdown] Error pausando sesión activa: $e\n$st');
    }
  }

  gameSessionService.markStorageClosing();
  progressionService.markStorageClosing();

  try {
    await Future.wait([
      gameSessionService.flushPendingSaves(),
      progressionService.flushPendingWrites(),
      NexusSettingsService.instance.flushWrites(),
    ]);
  } catch (e, st) {
    debugPrint('[NexusMortis Shutdown] Error drenando escrituras: $e\n$st');
    return false;
  }

  if (gameSessionService.hasPendingSaves || progressionService.hasPendingWrites) {
    debugPrint('[NexusMortis Shutdown] Cierre omitido por escrituras aún activas.');
    return false;
  }

  await storage.close();
  return true;
}

/// Raíz visual y de navegación de Nexus Mortis.
class NexusMortisApp extends StatelessWidget {
  const NexusMortisApp({
    super.key,
    required this.progressionService,
    required this.saveGameService,
    required this.economyService,
    required this.proceduralCaseService,
    required this.gameSessionService,
    this.activeGameState,
    this.isEphemeralSession = false,
  });

  final ProgressionService progressionService;
  final SaveGameService saveGameService;
  final HintEconomyService economyService;
  final ProceduralCaseService proceduralCaseService;
  final GameSessionService gameSessionService;
  final ActiveGameState? activeGameState;
  final bool isEphemeralSession;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nexus Mortis',
      debugShowCheckedModeBanner: false,
      theme: NexusTheme.build(),
      scrollBehavior: const _NexusScrollBehavior(),
      builder: (context, child) => NexusViewportShell(child: child),
      home: activeGameState != null
          ? ResumeGamePage(
              saveState: activeGameState!,
              progressionService: progressionService,
              saveGameService: saveGameService,
              economyService: economyService,
              proceduralCaseService: proceduralCaseService,
              sessionService: gameSessionService,
            )
          : CaseSelectionPage(
              progressionService: progressionService,
              saveGameService: saveGameService,
              economyService: economyService,
              proceduralCaseService: proceduralCaseService,
              sessionService: gameSessionService,
              isEphemeralSession: isEphemeralSession,
            ),
    );
  }
}
