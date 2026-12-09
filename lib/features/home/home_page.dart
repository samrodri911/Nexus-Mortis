import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/features/case_selection/case_selection_page.dart';
import 'package:nexus_mortis/features/hints/hint_panel.dart';
import 'package:nexus_mortis/features/home/clue_panel.dart';
import 'package:nexus_mortis/features/home/confirmation_panel.dart';
import 'package:nexus_mortis/features/home/dialogs/killer_deduction_dialog.dart';
import 'package:nexus_mortis/features/home/suspect_panel.dart';
import 'package:nexus_mortis/features/home/tool_panel.dart';
import 'package:nexus_mortis/features/home/zone_legend_widget.dart';
import 'package:nexus_mortis/features/results/results_page.dart';
import 'package:nexus_mortis/features/tutorial/onboarding_guide_banner.dart';
import 'package:nexus_mortis/features/tutorial/tutorial_page.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/nexus_game.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';
import 'package:nexus_mortis/game/validation/models/validation_status.dart';

/// Mesa interactiva de investigación que integra los instrumentos Flutter con el plano Flame.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.sessionService,
    required this.economyService,
    required this.proceduralCaseService,
  });

  final GameSessionService sessionService;
  final HintEconomyService economyService;
  final ProceduralCaseService proceduralCaseService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final NexusGame _game;
  bool _isExiting = false;
  bool _isConfirmingExit = false;
  bool _isSubmittingSolution = false;
  bool _isNavigatingToResults = false;
  String? _selectedZoneId;
  bool _isHintPanelExpanded = false;
  bool _isCluePanelExpanded = false;
  bool _showOnboarding = false;
  int _onboardingRunId = 0;

  String? _inspectedFurnitureText;
  bool _boardFeedbackIsError = false;
  Timer? _inspectionTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final caseData = widget.sessionService.currentCase!;
    final saveState = widget.sessionService.activeState;
    final settings = NexusSettingsService.instance.current;

    _game = NexusGame(
      caseData: caseData,
      saveState: saveState,
      onObjectInspected: _showFurnitureInspection,
      onInvalidCellTapped: (msg) => _showBoardFeedback(msg, isError: true),
      reducedMotion: settings.reducedMotion,
    );

    _game.boardController.onCandidateRequiresSuspect = () {
      _showBoardFeedback(
        'Elige primero un sospechoso arriba o cambia a X',
        isError: true,
      );
    };

    if (settings.replayOnboardingRequested) {
      _showOnboarding = true;
      unawaited(
        NexusSettingsService.instance.update(
          settings.copyWith(replayOnboardingRequested: false),
        ),
      );
    } else if (!settings.hasCompletedOnboarding &&
        widget.sessionService.progressionService.progress.completedCases
            .isEmpty &&
        caseData.id == 'case_001' &&
        saveState == null &&
        _game.boardController.manualMarkCount == 0 &&
        widget.sessionService.hintsUsed == 0 &&
        widget.sessionService.mistakes == 0 &&
        widget.sessionService.reviewedClueIds.isEmpty &&
        widget.sessionService.purchasedHints.isEmpty) {
      _showOnboarding = true;
    }

    NexusSettingsService.instance.notifier.addListener(_syncReducedMotion);
    widget.sessionService.lastStorageError.addListener(_onStorageErrorChanged);
    widget.sessionService.clearStorageError();
    widget.sessionService.registerController(_game.boardController);
    _game.boardController.version.addListener(_onBoardMutated);
    NexusAudioService.instance.startInvestigationAmbience();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncReducedMotion();
  }

  void _syncReducedMotion() {
    if (!mounted) return;
    _game.setReducedMotion(isReducedMotion(context));
  }

  void _dismissOnboarding() {
    if (!mounted) return;
    setState(() {
      _showOnboarding = false;
    });
    final settings = NexusSettingsService.instance.current;
    unawaited(
      NexusSettingsService.instance.update(
        settings.copyWith(
          hasCompletedOnboarding: true,
          replayOnboardingRequested: false,
        ),
      ),
    );
  }

  void _onStorageErrorChanged() {
    final msg = widget.sessionService.lastStorageError.value;
    if (msg == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: NexusColors.waxCrimson,
        ),
      );
  }

  void _onBoardMutated() {
    widget.sessionService.scheduleAutosave();
  }

  void _showFurnitureInspection(String objectId, String? label) {
    final display = (label != null && label.isNotEmpty) ? label : objectId;
    _showBoardFeedback('Evidencia fija: $display');
  }

  void _showBoardFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    _inspectionTimer?.cancel();
    setState(() {
      _inspectedFurnitureText = message;
      _boardFeedbackIsError = isError;
    });
    _inspectionTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() {
          _inspectedFurnitureText = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _inspectionTimer?.cancel();
    NexusSettingsService.instance.notifier.removeListener(_syncReducedMotion);
    widget.sessionService.lastStorageError.removeListener(_onStorageErrorChanged);
    _game.boardController.version.removeListener(_onBoardMutated);
    _game.boardController.onCandidateRequiresSuspect = null;
    WidgetsBinding.instance.removeObserver(this);
    NexusAudioService.instance.stopInvestigationAmbience();
    widget.sessionService.unregisterController();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(widget.sessionService.pauseGame());
    } else if (state == AppLifecycleState.resumed) {
      widget.sessionService.resumeFromBackground();
    }
  }

  Future<void> _exitGame() async {
    if (_isExiting || _isConfirmingExit) return;
    _isConfirmingExit = true;

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: NexusColors.deskWalnut,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
          side: const BorderSide(color: NexusColors.brassPrimary, width: 1.2),
        ),
        title: const Text(
          '¿Salir de la investigación?',
          style: NexusTokens.displayMedium,
        ),
        content: const Text(
          'Tu progreso actual en el plano se guardará automáticamente para retomarlo después.',
          style: NexusTokens.bodyPrimary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Seguir investigando'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Guardar y salir'),
          ),
        ],
      ),
    );
    _isConfirmingExit = false;
    if (shouldExit != true || _isExiting) return;

    _isExiting = true;

    NexusAudioService.instance.playSfx(NexusSfx.paper);
    try {
      await widget.sessionService.pauseGame();
    } catch (e, st) {
      debugPrint('[HomePage._exitGame] Error guardando al salir: $e\n$st');
    }

    if (!mounted) return;

    _game.clearHoverState();
    Navigator.of(context).pushReplacement(
      buildNexusRoute(
        CaseSelectionPage(
          progressionService: widget.sessionService.progressionService,
          saveGameService: widget.sessionService.saveGameService,
          economyService: widget.economyService,
          proceduralCaseService: widget.proceduralCaseService,
          sessionService: widget.sessionService,
        ),
      ),
    );
  }

  Future<void> _submitSolution() async {
    if (_isSubmittingSolution || _isNavigatingToResults || _isExiting) return;
    _isSubmittingSolution = true;
    try {
      final currentCase = widget.sessionService.currentCase;
      if (currentCase == null) return;

      if (!_game.boardController.areAllSuspectsConfirmed) {
        NexusAudioService.instance.playSfx(NexusSfx.error);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'El tablero está incompleto. Debes confirmar la ubicación de todos los sospechosos y de la víctima.',
              ),
            ),
          );
        return;
      }

      final state = _game.boardController.exportPlayerState(onlyConfirmed: true);
      final result = _game.validationService.validateBoard(state);

      if (result.status == ValidationStatus.incomplete ||
          result.status == ValidationStatus.partial) {
        NexusAudioService.instance.playSfx(NexusSfx.error);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'El tablero está incompleto. Debes posicionar a todos los sospechosos y a la víctima en el tablero.',
              ),
            ),
          );
        return;
      } else if (result.status == ValidationStatus.invalid) {
        NexusAudioService.instance.playSfx(NexusSfx.error);
        widget.sessionService.recordMistake();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Hay contradicciones en tu deducción. Revisa las pistas.',
              ),
            ),
          );
        return;
      }

      if (result.status == ValidationStatus.readyForKiller) {
        NexusAudioService.instance.playSfx(NexusSfx.confirm);
        widget.sessionService.setAwaitingKiller();

        final gameResult = await showDialog<GameResult>(
          context: context,
          barrierDismissible: false,
          builder: (dialogCtx) => KillerDeductionDialog(
            caseData: currentCase,
            onAccuse: (suspectId) =>
                widget.sessionService.submitKillerDeduction(suspectId),
          ),
        );

        if (gameResult == null) {
          widget.sessionService.cancelAwaitingKiller();
          return;
        }

        if (mounted) {
          if (_isNavigatingToResults) return;
          _isNavigatingToResults = true;

          _game.clearHoverState();
          Navigator.of(context).pushReplacement(
            buildNexusRoute(
              ResultsPage(
                result: gameResult,
                unlockedAchievements:
                    widget.sessionService.lastUnlockedAchievements,
                onContinue: (resultsContext) {
                  Navigator.of(resultsContext).pushReplacement(
                    buildNexusRoute(
                      CaseSelectionPage(
                        progressionService:
                            widget.sessionService.progressionService,
                        saveGameService: widget.sessionService.saveGameService,
                        economyService: widget.economyService,
                        proceduralCaseService: widget.proceduralCaseService,
                        sessionService: widget.sessionService,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        }
      }
    } finally {
      _isSubmittingSolution = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentCase = widget.sessionService.currentCase!;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitGame();
      },
      child: Scaffold(
        backgroundColor: NexusColors.deskMahogany,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const topChromeBudget = 328.0;
              final onboardingBudget = _showOnboarding ? 128.0 : 0.0;
              final dynamicClueCap =
                  (constraints.maxHeight - topChromeBudget - onboardingBudget - 64.0)
                      .clamp(96.0, 260.0);

              return Column(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: _game.isBoardReadyToSubmit,
                    builder: (context, isReady, _) {
                      return _TopInvestigationBar(
                        caseTitle: currentCase.title,
                        isReadyForAccusation: isReady,
                        onExit: _exitGame,
                        onOpenGuide: () {
                          NexusAudioService.instance.playSfx(NexusSfx.paper);
                          Navigator.of(context).push(
                            buildNexusRoute(
                              TutorialPage(
                                onStartInteractiveGuide: () {
                                  if (!mounted) return;
                                  setState(() {
                                    _showOnboarding = true;
                                    _onboardingRunId++;
                                  });
                                },
                              ),
                            ),
                          );
                        },
                        onSubmit: _submitSolution,
                      );
                    },
                  ),
                  HintPanel(
                    economyService: widget.economyService,
                    progressionService:
                        widget.sessionService.progressionService,
                    boardController: _game.boardController,
                    validationService: _game.validationService,
                    caseData: currentCase,
                    getPurchasedHints: () =>
                        widget.sessionService.purchasedHints,
                    getReviewedClueIds: () =>
                        widget.sessionService.reviewedClueIds,
                    isExpanded: _isHintPanelExpanded,
                    onExpandedChanged: (expanded) {
                      setState(() {
                        _isHintPanelExpanded = expanded;
                        if (expanded) {
                          _isCluePanelExpanded = false;
                        }
                      });
                    },
                    onHintDismissed: (result) {
                      if (result.visualFocus != null) {
                        _game.showHintVisualFocus(result.visualFocus!);
                      }
                    },
                  ),
                  SuspectPanel(
                    controller: _game.boardController,
                    victimId: currentCase.victimId,
                  ),
                  ToolPanel(controller: _game.boardController),
                  ConfirmationPanel(controller: _game.boardController),
                  ZoneLegendWidget(
                    zones: currentCase.zones,
                    selectedZoneId: _selectedZoneId,
                    onZoneSelected: (zoneId) {
                      setState(() {
                        _selectedZoneId =
                            (_selectedZoneId == zoneId) ? null : zoneId;
                      });
                      _game.setHighlightedZone(_selectedZoneId);
                    },
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: MouseRegion(
                            onExit: (_) => _game.clearHoverState(),
                            child: GameWidget<NexusGame>(game: _game),
                          ),
                        ),
                        // Etiqueta flotante animada para inspección o advertencia de celda
                        Positioned(
                          top: 8,
                          left: 10,
                          right: 10,
                          child: IgnorePointer(
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: effectiveDuration(
                                  context,
                                  NexusTokens.animFast,
                                ),
                                transitionBuilder: (child, anim) {
                                  return FadeTransition(
                                    opacity: anim,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, -0.15),
                                        end: Offset.zero,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  );
                                },
                                child: _inspectedFurnitureText != null
                                    ? Container(
                                        key: ValueKey(
                                          '${_boardFeedbackIsError}_$_inspectedFurnitureText',
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _boardFeedbackIsError
                                              ? NexusColors.waxDark.withAlpha(235)
                                              : NexusColors.deskAbyss
                                                  .withAlpha(225),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: _boardFeedbackIsError
                                                ? NexusColors.waxBright
                                                : NexusColors.brassPrimary,
                                            width: 1.1,
                                          ),
                                          boxShadow: NexusTokens.shadowLow,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _boardFeedbackIsError
                                                  ? Icons.error_outline_rounded
                                                  : Icons.place_rounded,
                                              size: 13,
                                              color: _boardFeedbackIsError
                                                  ? NexusColors.waxBright
                                                  : NexusColors.brassBright,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                _inspectedFurnitureText!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: NexusTokens.bodySecondary
                                                    .copyWith(
                                                  color: NexusColors.textIvory,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_showOnboarding)
                    OnboardingGuideBanner(
                      key: ValueKey('onboarding_$_onboardingRunId'),
                      boardController: _game.boardController,
                      isCluePanelExpanded: _isCluePanelExpanded,
                      onDismiss: _dismissOnboarding,
                    ),
                  CluePanel(
                    controller: _game.boardController,
                    caseData: currentCase,
                    reviewedCluesListenable:
                        widget.sessionService.reviewedCluesNotifier,
                    onToggleClueReviewed:
                        widget.sessionService.toggleReviewedClue,
                    isExpanded: _isCluePanelExpanded,
                    maxExpandedHeightOverride: dynamicClueCap,
                    onExpandedChanged: (expanded) {
                      setState(() {
                        _isCluePanelExpanded = expanded;
                        if (expanded) {
                          _isHintPanelExpanded = false;
                        }
                      });
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TopInvestigationBar extends StatelessWidget {
  const _TopInvestigationBar({
    required this.caseTitle,
    required this.isReadyForAccusation,
    required this.onExit,
    required this.onOpenGuide,
    required this.onSubmit,
  });

  final String caseTitle;
  final bool isReadyForAccusation;
  final VoidCallback onExit;
  final VoidCallback onOpenGuide;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const BoxDecoration(
        color: NexusColors.deskWalnut,
        border: Border(
          bottom: BorderSide(color: NexusColors.brassDark, width: 1.1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: NexusColors.brassBright,
              size: 18,
            ),
            tooltip: 'Pausar y salir',
            onPressed: onExit,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  caseTitle,
                  style: NexusTokens.dossierTitle.copyWith(fontSize: 14.5),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(
              Icons.help_outline_rounded,
              color: NexusColors.textMuted,
              size: 19,
            ),
            tooltip: 'Manual del detective',
            onPressed: onOpenGuide,
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onSubmit,
              borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
              child: AnimatedContainer(
                duration: effectiveDuration(context, NexusTokens.animNormal),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isReadyForAccusation
                      ? NexusColors.waxCrimson
                      : NexusColors.brassPrimary.withAlpha(34),
                  borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                  border: Border.all(
                    color: isReadyForAccusation
                        ? NexusColors.brassBright
                        : NexusColors.brassPrimary,
                    width: isReadyForAccusation ? 1.4 : 1.0,
                  ),
                  boxShadow: isReadyForAccusation
                      ? NexusTokens.glowColor(NexusColors.waxBright, blur: 10)
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isReadyForAccusation
                          ? Icons.gavel_rounded
                          : Icons.fact_check_outlined,
                      size: 14,
                      color: NexusColors.brassBright,
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      'Resolver',
                      style: TextStyle(
                        color: NexusColors.textIvory,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
