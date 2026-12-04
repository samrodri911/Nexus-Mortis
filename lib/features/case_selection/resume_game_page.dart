import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/features/case_selection/case_selection_page.dart';
import 'package:nexus_mortis/features/home/home_page.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';

/// Pantalla de reanudación del expediente abierto sobre la mesa de investigación.
class ResumeGamePage extends StatelessWidget {
  const ResumeGamePage({
    super.key,
    required this.saveState,
    required this.progressionService,
    required this.saveGameService,
    required this.economyService,
    required this.proceduralCaseService,
    required this.sessionService,
  });

  final ActiveGameState saveState;
  final ProgressionService progressionService;
  final SaveGameService saveGameService;
  final HintEconomyService economyService;
  final ProceduralCaseService proceduralCaseService;
  final GameSessionService sessionService;

  Future<void> _onContinue(BuildContext context, CaseData caseData) async {
    NexusAudioService.instance.playSfx(NexusSfx.paper);
    await sessionService.resumeGame(saveState, caseData);

    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      buildNexusRoute(
        HomePage(
          sessionService: sessionService,
          economyService: economyService,
          proceduralCaseService: proceduralCaseService,
        ),
      ),
    );
  }

  Future<void> _onAbandon(BuildContext context) async {
    NexusAudioService.instance.playSfx(NexusSfx.select);
    await sessionService.abandonGame();
    if (!context.mounted) return;

    Navigator.of(context).pushReplacement(
      buildNexusRoute(
        CaseSelectionPage(
          progressionService: progressionService,
          saveGameService: saveGameService,
          economyService: economyService,
          proceduralCaseService: proceduralCaseService,
          sessionService: sessionService,
        ),
      ),
    );
  }

  String _formatTimeAgo(DateTime savedAt) {
    final diff = DateTime.now().difference(savedAt);
    if (diff.inDays > 0) return 'Hace ${diff.inDays} días';
    if (diff.inHours > 0) return 'Hace ${diff.inHours} horas';
    if (diff.inMinutes > 0) return 'Hace ${diff.inMinutes} minutos';
    return 'Hace unos instantes';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CaseData?>(
      future: Future.value(proceduralCaseService.getCaseById(
        saveState.caseId,
        metadata: saveState.proceduralMetadata,
      )),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: NexusColors.deskMahogany,
            body: Center(
              child: CircularProgressIndicator(color: NexusColors.brassPrimary),
            ),
          );
        }

        final caseData = snapshot.data;
        if (caseData == null) {
          sessionService.abandonGame();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            Navigator.of(context).pushReplacement(
              buildNexusRoute(
                CaseSelectionPage(
                  progressionService: progressionService,
                  saveGameService: saveGameService,
                  economyService: economyService,
                  proceduralCaseService: proceduralCaseService,
                  sessionService: sessionService,
                ),
              ),
            );
          });
          return const Scaffold(backgroundColor: NexusColors.deskMahogany);
        }

        final artAsset = resolveThemeIllustrationAsset(
          caseData.zoneTheme,
          titleHint: caseData.title,
        );
        final timeAgo = _formatTimeAgo(saveState.savedAt);

        return Scaffold(
          backgroundColor: NexusColors.deskMahogany,
          body: DeskAtmosphereBackground(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: BrassCornerFrame(
                      backgroundColor: NexusColors.deskWalnut,
                      accentColor: NexusColors.brassPrimary,
                      padding: EdgeInsets.zero,
                      shadows: NexusTokens.shadowDossier,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 150,
                              width: double.infinity,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    artAsset,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: NexusColors.deskCedar,
                                    ),
                                  ),
                                  Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0x28000000),
                                          Color(0xEA201814),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Positioned(
                                    bottom: 12,
                                    left: 18,
                                    child: WaxSealBadge(
                                      size: 44,
                                      color: NexusColors.waxCrimson,
                                      rimColor: NexusColors.brassBright,
                                      icon: Icons.folder_open_rounded,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                              child: Column(
                                children: [
                                  const Text(
                                    'EXPEDIENTE ABIERTO EN MESA',
                                    style: NexusTokens.sectionOverline,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Continuar Investigación',
                                    style: NexusTokens.displayMedium.copyWith(
                                      fontSize: 21,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: NexusColors.parchmentBase,
                                      borderRadius: BorderRadius.circular(
                                        NexusTokens.radiusSm,
                                      ),
                                      border: Border.all(
                                        color: NexusColors.parchmentShadow,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          caseData.title,
                                          style: NexusTokens.dossierTitle.copyWith(
                                            color: NexusColors.inkCharcoal,
                                            fontSize: 16,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          'Última sesión: $timeAgo • Tablero ${caseData.boardRows}×${caseData.boardColumns}',
                                          style: NexusTokens.bodySecondary.copyWith(
                                            color: NexusColors.inkSepia,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _onAbandon(context),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: NexusColors.waxBright,
                                            side: const BorderSide(
                                              color: NexusColors.waxCrimson,
                                              width: 1.2,
                                            ),
                                          ),
                                          child: const Text('Abandonar'),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () => _onContinue(context, caseData),
                                          child: const Text('Continuar'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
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
      },
    );
  }
}
