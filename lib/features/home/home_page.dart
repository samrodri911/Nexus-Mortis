import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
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
  bool _isNavigatingToResults = false;
  String? _selectedZoneId;

  String? _inspectedFurnitureText;
  Timer? _inspectionTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final caseData = widget.sessionService.currentCase!;
    final saveState = widget.sessionService.activeState;

    _game = NexusGame(
      caseData: caseData,
      saveState: saveState,
      onObjectInspected: _showFurnitureInspection,
    );

    widget.sessionService.registerController(_game.boardController);
    NexusAudioService.instance.startInvestigationAmbience();
  }

  void _showFurnitureInspection(String objectId, String? label) {
    if (!mounted) return;
    final display = (label != null && label.isNotEmpty) ? label : objectId;
    _inspectionTimer?.cancel();
    setState(() {
      _inspectedFurnitureText = 'Evidencia fija: $display';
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
    WidgetsBinding.instance.removeObserver(this);
    NexusAudioService.instance.stopInvestigationAmbience();
    widget.sessionService.unregisterController();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      widget.sessionService.pauseGame();
      NexusAudioService.instance.stopInvestigationAmbience();
    } else if (state == AppLifecycleState.resumed) {
      NexusAudioService.instance.startInvestigationAmbience();
    }
  }

  Future<void> _exitGame() async {
    if (_isExiting) return;
    _isExiting = true;

    NexusAudioService.instance.playSfx(NexusSfx.paper);
    await widget.sessionService.pauseGame();

    if (!mounted) return;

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
    final currentCase = widget.sessionService.currentCase;
    if (currentCase == null) return;

    final state = _game.boardController.exportPlayerState();
    final result = _game.validationService.validateBoard(state);

    if (result.status == ValidationStatus.incomplete ||
        result.status == ValidationStatus.partial) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
      ScaffoldMessenger.of(context).showSnackBar(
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hay contradicciones en tu deducción. Revisa las pistas.'),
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

      if (gameResult != null && mounted) {
        if (_isNavigatingToResults) return;
        _isNavigatingToResults = true;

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
          child: Column(
            children: [
              ValueListenableBuilder<ValidationStatus>(
                valueListenable: _game.puzzleStatus,
                builder: (context, status, _) {
                  return _TopInvestigationBar(
                    caseTitle: currentCase.title,
                    isReadyForAccusation: status == ValidationStatus.readyForKiller,
                    onExit: _exitGame,
                    onOpenGuide: () {
                      NexusAudioService.instance.playSfx(NexusSfx.paper);
                      Navigator.of(context).push(
                        buildNexusRoute(const TutorialPage()),
                      );
                    },
                    onSubmit: _submitSolution,
                  );
                },
              ),
              HintPanel(
                economyService: widget.economyService,
                progressionService: widget.sessionService.progressionService,
                boardController: _game.boardController,
                validationService: _game.validationService,
                caseData: currentCase,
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
                    _selectedZoneId = (_selectedZoneId == zoneId) ? null : zoneId;
                  });
                  _game.setHighlightedZone(_selectedZoneId);
                },
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GameWidget<NexusGame>(game: _game),
                    ),
                    // Etiqueta flotante de inspección al tocar un mueble fijo del plano
                    if (_inspectedFurnitureText != null)
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: NexusColors.deskAbyss.withAlpha(225),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: NexusColors.brassPrimary,
                                  width: 1.0,
                                ),
                                boxShadow: NexusTokens.shadowLow,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.place_rounded,
                                    size: 13,
                                    color: NexusColors.brassBright,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _inspectedFurnitureText!,
                                    style: NexusTokens.bodySecondary.copyWith(
                                      color: NexusColors.textIvory,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              CluePanel(
                controller: _game.boardController,
                caseData: currentCase,
              ),
            ],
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
            icon: const Icon(
              Icons.help_outline_rounded,
              color: NexusColors.textMuted,
              size: 19,
            ),
            tooltip: 'Manual del detective',
            onPressed: onOpenGuide,
          ),
          const SizedBox(width: 2),
          GestureDetector(
            onTap: onSubmit,
            child: AnimatedContainer(
              duration: NexusTokens.animNormal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                    color: isReadyForAccusation
                        ? NexusColors.brassBright
                        : NexusColors.brassBright,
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
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
