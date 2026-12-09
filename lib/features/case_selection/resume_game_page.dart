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
class ResumeGamePage extends StatefulWidget {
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

  @override
  State<ResumeGamePage> createState() => _ResumeGamePageState();
}

class _ResumeGamePageState extends State<ResumeGamePage> {
  late Future<CaseData?> _caseFuture;
  bool _handlingMissingCase = false;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _loadCase();
  }

  void _loadCase() {
    _caseFuture = widget.proceduralCaseService.getCaseById(
      widget.saveState.caseId,
      metadata: widget.saveState.proceduralMetadata,
    );
  }

  Future<void> _onContinue(BuildContext context, CaseData caseData) async {
    if (_isNavigating) return;
    _isNavigating = true;
    try {
      NexusAudioService.instance.playSfx(NexusSfx.paper);
      await widget.sessionService.resumeGame(widget.saveState, caseData);

      if (!context.mounted) return;
      Navigator.of(context).pushReplacement(
        buildNexusRoute(
          HomePage(
            sessionService: widget.sessionService,
            economyService: widget.economyService,
            proceduralCaseService: widget.proceduralCaseService,
          ),
        ),
      );
    } catch (e, st) {
      _isNavigating = false;
      debugPrint('[ResumeGamePage._onContinue] $e\n$st');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo reanudar la partida. Inténtalo nuevamente.'),
        ),
      );
    }
  }

  Future<void> _onAbandon(BuildContext context) async {
    if (_isNavigating) return;
    _isNavigating = true;
    try {
      NexusAudioService.instance.playSfx(NexusSfx.select);
      await widget.sessionService.abandonGame();
      if (!context.mounted) return;

      _navigateToArchive(context);
    } catch (e, st) {
      _isNavigating = false;
      debugPrint('[ResumeGamePage._onAbandon] $e\n$st');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo descartar el expediente guardado.'),
        ),
      );
    }
  }

  void _navigateToArchive(BuildContext context) {
    Navigator.of(context).pushReplacement(
      buildNexusRoute(
        CaseSelectionPage(
          progressionService: widget.progressionService,
          saveGameService: widget.saveGameService,
          economyService: widget.economyService,
          proceduralCaseService: widget.proceduralCaseService,
          sessionService: widget.sessionService,
        ),
      ),
    );
  }

  Future<void> _recoverMissingCase() async {
    if (_handlingMissingCase) return;
    _handlingMissingCase = true;
    try {
      await widget.sessionService.abandonGame();
    } catch (e, st) {
      debugPrint('[ResumeGamePage._recoverMissingCase] $e\n$st');
    }
    if (!mounted) return;
    _navigateToArchive(context);
  }

  String _formatTimeAgo(DateTime savedAt) {
    final diff = DateTime.now().difference(savedAt);
    if (diff.inDays > 0) {
      return diff.inDays == 1 ? 'Hace 1 día' : 'Hace ${diff.inDays} días';
    }
    if (diff.inHours > 0) {
      return diff.inHours == 1 ? 'Hace 1 hora' : 'Hace ${diff.inHours} horas';
    }
    if (diff.inMinutes > 0) {
      return diff.inMinutes == 1
          ? 'Hace 1 minuto'
          : 'Hace ${diff.inMinutes} minutos';
    }
    return 'Hace unos instantes';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CaseData?>(
      future: _caseFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: NexusColors.deskMahogany,
            body: Center(
              child: CircularProgressIndicator(color: NexusColors.brassPrimary),
            ),
          );
        }

        // Precaución crítica: un error de lectura nunca elimina ni descarta la partida guardada.
        if (snapshot.hasError) {
          debugPrint(
            '[ResumeGamePage] Error cargando caso ${widget.saveState.caseId}: ${snapshot.error}',
          );
          return Scaffold(
            backgroundColor: NexusColors.deskMahogany,
            body: DeskAtmosphereBackground(
              child: SafeArea(
                child: Center(
                  child: Padding(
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
                              Icons.warning_amber_rounded,
                              size: 42,
                              color: NexusColors.waxBright,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No se pudo abrir el expediente',
                              style: NexusTokens.displayMedium.copyWith(fontSize: 18),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Ocurrió un error al leer los datos del caso en curso. Tu partida guardada se ha conservado intacta.',
                              style: NexusTokens.bodyPrimary,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _navigateToArchive(context),
                                    child: const Text('Volver al archivo'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _loadCase();
                                      });
                                    },
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: const Text('Reintentar'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final caseData = snapshot.data;
        if (caseData == null) {
          if (!_handlingMissingCase) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _recoverMissingCase();
            });
          }
          return const Scaffold(backgroundColor: NexusColors.deskMahogany);
        }

        final artAsset = resolveThemeIllustrationAsset(
          caseData.zoneTheme,
          titleHint: caseData.title,
        );
        final timeAgo = _formatTimeAgo(widget.saveState.savedAt);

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
