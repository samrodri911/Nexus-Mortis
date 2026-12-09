import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/features/case_selection/resume_game_page.dart';
import 'package:nexus_mortis/features/home/home_page.dart';
import 'package:nexus_mortis/features/settings/settings_page.dart';
import 'package:nexus_mortis/features/statistics/statistics_page.dart';
import 'package:nexus_mortis/features/tutorial/tutorial_page.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/progression/models/player_progress.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/puzzle_difficulty.dart';
import 'package:nexus_mortis/game/puzzles/services/procedural_case_service.dart';
import 'package:nexus_mortis/game/save_state/save_game_service.dart';
import 'package:nexus_mortis/game/session/models/game_session.dart';
import 'package:nexus_mortis/game/session/models/game_session_status.dart';
import 'package:nexus_mortis/game/session/services/game_session_service.dart';

/// Pantalla principal: Despacho del Inspector y Archivo de Expedientes de Investigación.
class CaseSelectionPage extends StatefulWidget {
  const CaseSelectionPage({
    super.key,
    required this.progressionService,
    required this.saveGameService,
    required this.economyService,
    required this.proceduralCaseService,
    required this.sessionService,
    this.isEphemeralSession = false,
  });

  final ProgressionService progressionService;
  final SaveGameService saveGameService;
  final HintEconomyService economyService;
  final ProceduralCaseService proceduralCaseService;
  final GameSessionService sessionService;
  final bool isEphemeralSession;

  @override
  State<CaseSelectionPage> createState() => _CaseSelectionPageState();
}

class _CaseSelectionPageState extends State<CaseSelectionPage> {
  late Future<List<CaseData>> _casesFuture;

  @override
  void initState() {
    super.initState();
    _loadCases();
  }

  void _loadCases() {
    _casesFuture = widget.proceduralCaseService
        .getAvailableCases(waitForBackgroundBatch: false)
        .then((cases) {
      final pending = widget
          .proceduralCaseService.caseCampaignService.activeBatchGeneration;
      if (pending != null) {
        pending.then((_) {
          if (mounted) {
            setState(() {
              _casesFuture = widget.proceduralCaseService.caseCampaignService
                  .getAvailableCases();
            });
          }
        }).catchError((Object e, StackTrace st) {
          debugPrint(
            '[CaseSelectionPage] Error en pre-generación en segundo plano: $e\n$st',
          );
        });
      }
      return cases;
    });
  }

  void _retryLoadCases() {
    setState(() {
      _loadCases();
    });
  }

  Future<void> _startCase(BuildContext context, CaseData caseData) async {
    if (widget.sessionService.hasActiveSession) return;
    try {
      // Si hay una partida pausada (en memoria o en disco), preguntar al usuario en vez de lanzar StateError.
      final pausedInMemory =
          widget.sessionService.currentSession?.status == GameSessionStatus.paused;
      final savedOnDisk =
          widget.sessionService.activeState ?? await widget.saveGameService.loadGame();

      if ((pausedInMemory || savedOnDisk != null) && context.mounted) {
        final action = await showDialog<String>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            backgroundColor: NexusColors.deskWalnut,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
              side: const BorderSide(color: NexusColors.brassPrimary, width: 1.2),
            ),
            title: const Text(
              'Investigación en curso',
              style: NexusTokens.displayMedium,
            ),
            content: const Text(
              'Ya tienes un expediente abierto sobre la mesa. ¿Deseas retomarlo o abandonarlo para iniciar uno nuevo?',
              style: NexusTokens.bodyPrimary,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop('cancel'),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop('resume'),
                child: const Text('Retomar actual'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogCtx).pop('abandon'),
                child: const Text('Abrir nuevo'),
              ),
            ],
          ),
        );

        if (action == null || action == 'cancel') return;
        if (action == 'resume') {
          if (context.mounted) {
            await _resumePaused(context);
          }
          return;
        }
        await widget.sessionService.abandonGame();
      }

      NexusAudioService.instance.playSfx(NexusSfx.paper);
      await widget.sessionService.startNewGame(caseData);
      if (!context.mounted) return;
      Navigator.of(context).pushReplacement(
        buildNexusRoute(
          HomePage(
            economyService: widget.economyService,
            proceduralCaseService: widget.proceduralCaseService,
            sessionService: widget.sessionService,
          ),
        ),
      );
    } catch (e, st) {
      debugPrint('[CaseSelectionPage._startCase] Error iniciando ${caseData.id}: $e\n$st');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir el expediente. Verifica el almacenamiento e inténtalo de nuevo.',
          ),
        ),
      );
    }
  }

  Future<void> _resumePaused(BuildContext context) async {
    try {
      final activeState = widget.sessionService.activeState ??
          await widget.saveGameService.loadGame();

      if (activeState == null) {
        // Caso límite en memoria sin snapshot en disco: reanudar directamente si sigue la sesión en memoria.
        if (widget.sessionService.currentCase != null) {
          widget.sessionService.resumeFromBackground();
          if (!context.mounted) return;
          NexusAudioService.instance.playSfx(NexusSfx.paper);
          Navigator.of(context).pushReplacement(
            buildNexusRoute(
              HomePage(
                economyService: widget.economyService,
                proceduralCaseService: widget.proceduralCaseService,
                sessionService: widget.sessionService,
              ),
            ),
          );
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se encontró ninguna investigación pendiente.'),
            ),
          );
        }
        return;
      }

      if (!context.mounted) return;
      NexusAudioService.instance.playSfx(NexusSfx.paper);
      Navigator.of(context).pushReplacement(
        buildNexusRoute(
          ResumeGamePage(
            saveState: activeState,
            progressionService: widget.progressionService,
            saveGameService: widget.saveGameService,
            economyService: widget.economyService,
            proceduralCaseService: widget.proceduralCaseService,
            sessionService: widget.sessionService,
          ),
        ),
      );
    } catch (e, st) {
      debugPrint('[CaseSelectionPage._resumePaused] $e\n$st');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo leer la partida guardada. Inténtalo nuevamente.',
          ),
        ),
      );
    }
  }

  void _openStatistics() {
    NexusAudioService.instance.playSfx(NexusSfx.paper);
    Navigator.of(context).push(
      buildNexusRoute(
        StatisticsPage(
          statisticsService: widget.sessionService.statisticsService,
          achievementService: widget.sessionService.achievementService,
        ),
      ),
    );
  }

  void _openSettings() {
    NexusAudioService.instance.playSfx(NexusSfx.select);
    Navigator.of(context).push(buildNexusRoute(const SettingsPage()));
  }

  void _openTutorial() {
    NexusAudioService.instance.playSfx(NexusSfx.paper);
    Navigator.of(context).push(buildNexusRoute(const TutorialPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NexusColors.deskMahogany,
      body: DeskAtmosphereBackground(
        child: SafeArea(
          child: Column(
            children: [
              ValueListenableBuilder<PlayerProgress>(
                valueListenable: widget.progressionService.progressNotifier,
                builder: (context, progress, _) => _BureauHeader(
                  progress: progress,
                  onOpenSettings: _openSettings,
                ),
              ),
              Expanded(
                child: ValueListenableBuilder<GameSession?>(
                  valueListenable: widget.sessionService.sessionNotifier,
                  builder: (context, session, _) {
                    return ValueListenableBuilder<PlayerProgress>(
                      valueListenable: widget.progressionService.progressNotifier,
                      builder: (context, progress, _) {
                        return FutureBuilder<List<CaseData>>(
                          future: _casesFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: NexusColors.brassPrimary,
                                ),
                              );
                            }

                            if (snapshot.hasError) {
                              debugPrint(
                                '[CaseSelectionPage] Error cargando expedientes: ${snapshot.error}',
                              );
                              return _ArchiveStateMessage(
                                icon: Icons.warning_amber_rounded,
                                accentColor: NexusColors.waxBright,
                                title: 'No se pudieron cargar los expedientes',
                                message:
                                    'Ocurrió un problema al leer o preparar la campaña local. Tu progreso guardado permanece intacto.',
                                actionLabel: 'Reintentar',
                                onAction: _retryLoadCases,
                              );
                            }

                            final cases = snapshot.data ?? [];
                            if (cases.isEmpty) {
                              return _ArchiveStateMessage(
                                icon: Icons.folder_off_outlined,
                                accentColor: NexusColors.brassPrimary,
                                title: 'Archivo sin expedientes disponibles',
                                message:
                                    'Aún no hay casos listos en este lote de investigación.',
                                actionLabel: 'Generar expedientes',
                                onAction: _retryLoadCases,
                              );
                            }

                            return _ArchiveBody(
                              cases: cases,
                              progress: progress,
                              session: session,
                              progressionService: widget.progressionService,
                              onStartCase: (c) => _startCase(context, c),
                              onResumePaused: () => _resumePaused(context),
                              onOpenStatistics: _openStatistics,
                              onOpenTutorial: _openTutorial,
                              onOpenSettings: _openSettings,
                              isEphemeralSession: widget.isEphemeralSession,
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchiveStateMessage extends StatelessWidget {
  const _ArchiveStateMessage({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: BrassCornerFrame(
            backgroundColor: NexusColors.deskWalnut,
            accentColor: accentColor,
            padding: const EdgeInsets.all(22),
            shadows: NexusTokens.shadowDossier,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 42, color: accentColor),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: NexusTokens.displayMedium.copyWith(fontSize: 18),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: NexusTokens.bodyPrimary,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(actionLabel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BureauHeader extends StatelessWidget {
  const _BureauHeader({
    required this.progress,
    required this.onOpenSettings,
  });

  final PlayerProgress progress;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: const BoxDecoration(
        color: NexusColors.deskWalnut,
        border: Border(
          bottom: BorderSide(color: NexusColors.brassDark, width: 1.2),
        ),
        boxShadow: NexusTokens.shadowLow,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: NexusColors.deskMahogany,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/game/illustrations/nexus_mortis_emblem.png',
              fit: BoxFit.cover,
              cacheWidth: 96,
              errorBuilder: (_, _, _) => Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NexusColors.waxCrimson,
                  border: Border.all(color: NexusColors.brassBright, width: 1.3),
                ),
                child: const Icon(
                  Icons.search_rounded,
                  color: NexusColors.brassBright,
                  size: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'NEXUS MORTIS',
              style: NexusTokens.displayMedium.copyWith(
                fontSize: 15.5,
                letterSpacing: 1.8,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _ResourceBadge(
            icon: Icons.workspace_premium_rounded,
            iconColor: NexusColors.brassBright,
            value: '${progress.totalStars}',
          ),
          const SizedBox(width: 8),
          _ResourceBadge(
            icon: Icons.monetization_on_rounded,
            iconColor: NexusColors.brassPrimary,
            value: '${progress.coins}',
          ),
          const SizedBox(width: 4),
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            tooltip: 'Ajustes',
            onPressed: onOpenSettings,
            icon: const Icon(
              Icons.tune_rounded,
              color: NexusColors.textParchment,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceBadge extends StatelessWidget {
  const _ResourceBadge({
    required this.icon,
    required this.iconColor,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: NexusColors.deskAbyss.withAlpha(185),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NexusColors.brassDark, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 15),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: NexusColors.textIvory,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArchiveBody extends StatelessWidget {
  const _ArchiveBody({
    required this.cases,
    required this.progress,
    required this.session,
    required this.progressionService,
    required this.onStartCase,
    required this.onResumePaused,
    required this.onOpenStatistics,
    required this.onOpenTutorial,
    required this.onOpenSettings,
    this.isEphemeralSession = false,
  });

  final List<CaseData> cases;
  final PlayerProgress progress;
  final GameSession? session;
  final ProgressionService progressionService;
  final void Function(CaseData) onStartCase;
  final VoidCallback onResumePaused;
  final VoidCallback onOpenStatistics;
  final VoidCallback onOpenTutorial;
  final VoidCallback onOpenSettings;
  final bool isEphemeralSession;

  bool get _hasPausedSession =>
      session?.status == GameSessionStatus.paused ||
      session?.status == GameSessionStatus.playing;

  String _detectiveRank(int solvedCount) {
    if (solvedCount >= 15) return 'INSPECTOR JEFE DE ARCHIVO';
    if (solvedCount >= 8) return 'DETECTIVE DE PRIMERA';
    if (solvedCount >= 3) return 'INVESTIGADOR TITULAR';
    return 'INSPECTOR ADJUNTO';
  }

  @override
  Widget build(BuildContext context) {
    final solvedCount = progress.completedCases.length;
    final headerItems = <Widget>[
      if (isEphemeralSession) ...[
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: NexusColors.amberLantern.withAlpha(24),
            borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
            border: Border.all(
              color: NexusColors.amberLantern.withAlpha(140),
            ),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: NexusColors.amberLantern,
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sesión temporal sin almacenamiento local: el progreso no se guardará y desaparecerá al cerrar o recargar la página.',
                  style: TextStyle(
                    color: NexusColors.textParchment,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      _HeroDetectiveDeskBanner(
        rankTitle: _detectiveRank(solvedCount),
        onOpenTutorial: onOpenTutorial,
        onOpenStatistics: onOpenStatistics,
        onOpenSettings: onOpenSettings,
      ),
      const SizedBox(height: 14),
      if (_hasPausedSession) ...[
        _PausedDossierBanner(onResume: onResumePaused),
        const SizedBox(height: 16),
      ],
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: NexusColors.brassPrimary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'EXPEDIENTES DE INVESTIGACIÓN',
                style: NexusTokens.sectionOverline,
              ),
            ),
            Text(
              '$solvedCount/${cases.length}',
              style: NexusTokens.archivalCode.copyWith(
                color: NexusColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: headerItems.length + cases.length,
      itemBuilder: (context, itemIndex) {
        if (itemIndex < headerItems.length) {
          return headerItems[itemIndex];
        }
        final index = itemIndex - headerItems.length;
        final caseData = cases[index];
        final isUnlocked = progressionService.isCaseUnlocked(
          caseData,
          allCases: cases,
          index: index,
        );
        final caseProgress = progress.completedCases[caseData.id];
        final isCompleted = caseProgress != null;
        final stars = caseProgress?.starsEarned ?? 0;

        return _DossierCaseCard(
          index: index,
          caseData: caseData,
          isUnlocked: isUnlocked,
          isCompleted: isCompleted,
          starsEarned: stars,
          onTap: isUnlocked ? () => onStartCase(caseData) : null,
        );
      },
    );
  }
}

class _HeroDetectiveDeskBanner extends StatelessWidget {
  const _HeroDetectiveDeskBanner({
    required this.rankTitle,
    required this.onOpenTutorial,
    required this.onOpenStatistics,
    required this.onOpenSettings,
  });

  final String rankTitle;
  final VoidCallback onOpenTutorial;
  final VoidCallback onOpenStatistics;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: NexusColors.deskWalnut,
        borderRadius: BorderRadius.circular(NexusTokens.radiusLg),
        border: Border.all(color: NexusColors.brassBurnished, width: 1.3),
        boxShadow: NexusTokens.shadowMedium,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 118,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/game/illustrations/hero_detective_desk.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, 0.15),
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) => Container(color: NexusColors.deskCedar),
                ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x380E0A08),
                        Color(0xD815100D),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: NexusColors.deskAbyss.withAlpha(190),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: NexusColors.brassPrimary.withAlpha(170),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          rankTitle,
                          style: NexusTokens.archivalCode.copyWith(fontSize: 9.5),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'La Mesa del Inspector',
                        style: NexusTokens.displayMedium.copyWith(
                          fontSize: 18,
                          letterSpacing: 0.7,
                        ),
                      ),
                      Text(
                        'Deducción arquitectónica y reconstrucción forense',
                        style: NexusTokens.bodySecondary.copyWith(
                          color: NexusColors.textParchment,
                          fontSize: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: const BoxDecoration(
              color: NexusColors.deskWalnut,
              border: Border(top: BorderSide(color: NexusColors.deskBorder)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _QuickBureauAction(
                    icon: Icons.menu_book_rounded,
                    label: 'Manual',
                    onTap: onOpenTutorial,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickBureauAction(
                    icon: Icons.military_tech_rounded,
                    label: 'Logros',
                    onTap: onOpenStatistics,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickBureauAction(
                    icon: Icons.settings_suggest_rounded,
                    label: 'Ajustes',
                    onTap: onOpenSettings,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickBureauAction extends StatelessWidget {
  const _QuickBureauAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: NexusColors.deskCedar.withAlpha(175),
              borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
              border: Border.all(color: NexusColors.deskBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: NexusColors.brassPrimary),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    style: NexusTokens.bodySecondary.copyWith(
                      color: NexusColors.textIvory,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PausedDossierBanner extends StatelessWidget {
  const _PausedDossierBanner({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return BrassCornerFrame(
      accentColor: NexusColors.brassPrimary,
      backgroundColor: NexusColors.deskCedar,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      shadows: NexusTokens.shadowMedium,
      child: Row(
        children: [
          const WaxSealBadge(
            size: 40,
            color: NexusColors.waxCrimson,
            rimColor: NexusColors.brassBright,
            icon: Icons.pending_actions_rounded,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Investigación en curso',
                  style: NexusTokens.dossierTitle.copyWith(
                    color: NexusColors.brassBright,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Tienes una investigación en curso',
                  style: NexusTokens.bodySecondary,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onResume,
            style: ElevatedButton.styleFrom(
              backgroundColor: NexusColors.brassPrimary,
              foregroundColor: NexusColors.inkCharcoal,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text('CONTINUAR'),
          ),
        ],
      ),
    );
  }
}

class _DossierCaseCard extends StatelessWidget {
  const _DossierCaseCard({
    required this.index,
    required this.caseData,
    required this.isUnlocked,
    required this.isCompleted,
    required this.starsEarned,
    this.onTap,
  });

  final int index;
  final CaseData caseData;
  final bool isUnlocked;
  final bool isCompleted;
  final int starsEarned;
  final VoidCallback? onTap;

  Color _difficultyColor(PuzzleDifficulty diff) {
    switch (diff) {
      case PuzzleDifficulty.easy:
        return NexusColors.difficultyEasy;
      case PuzzleDifficulty.medium:
        return NexusColors.difficultyMedium;
      case PuzzleDifficulty.hard:
        return NexusColors.difficultyHard;
    }
  }

  String _difficultyLabel(PuzzleDifficulty diff) {
    switch (diff) {
      case PuzzleDifficulty.easy:
        return 'FÁCIL';
      case PuzzleDifficulty.medium:
        return 'MEDIO';
      case PuzzleDifficulty.hard:
        return 'DIFÍCIL';
    }
  }

  @override
  Widget build(BuildContext context) {
    final diffColor = _difficultyColor(caseData.difficulty);
    final artAsset = resolveThemeIllustrationAsset(
      caseData.zoneTheme,
      titleHint: caseData.title,
    );
    final fileCode = 'EXP-${(index + 1).toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isUnlocked ? NexusColors.deskWalnut : NexusColors.deskAbyss,
        borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
        border: Border.all(
          color: isCompleted
              ? NexusColors.brassPrimary
              : isUnlocked
                  ? NexusColors.deskBorder
                  : const Color(0xFF241C17),
          width: isCompleted ? 1.4 : 1.0,
        ),
        boxShadow: isUnlocked ? NexusTokens.shadowLow : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Miniatura atmosférica del escenario del crimen
                SizedBox(
                  width: 86,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColorFiltered(
                        colorFilter: isUnlocked
                            ? const ColorFilter.mode(
                                Colors.transparent,
                                BlendMode.dst,
                              )
                            : const ColorFilter.mode(
                                Color(0xB80E0B09),
                                BlendMode.srcATop,
                              ),
                        child: Image.asset(
                          artAsset,
                          fit: BoxFit.cover,
                          cacheWidth: 260,
                          errorBuilder: (_, _, _) => Container(
                            color: NexusColors.deskCedar,
                          ),
                        ),
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0x20000000),
                              Color(0xAA201814),
                            ],
                          ),
                        ),
                      ),
                      Center(
                        child: isCompleted
                            ? const WaxSealBadge(
                                size: 36,
                                color: NexusColors.waxCrimson,
                                rimColor: NexusColors.brassBright,
                                icon: Icons.verified_rounded,
                              )
                            : isUnlocked
                                ? Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: NexusColors.deskAbyss.withAlpha(190),
                                      border: Border.all(
                                        color: NexusColors.brassBright,
                                        width: 1.3,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: NexusColors.brassBright,
                                      size: 20,
                                    ),
                                  )
                                : Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: NexusColors.deskAbyss.withAlpha(210),
                                      border: Border.all(
                                        color: NexusColors.textDisabled,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.lock_outline_rounded,
                                      color: NexusColors.textDisabled,
                                      size: 16,
                                    ),
                                  ),
                      ),
                    ],
                  ),
                ),

                // Cuerpo del expediente
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '$fileCode • ${caseData.boardRows}×${caseData.boardColumns}',
                              style: NexusTokens.archivalCode.copyWith(
                                color: isUnlocked
                                    ? NexusColors.brassBurnished
                                    : NexusColors.textDisabled,
                                fontSize: 9.5,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: isUnlocked
                                    ? diffColor.withAlpha(38)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: isUnlocked
                                      ? diffColor.withAlpha(190)
                                      : NexusColors.textDisabled,
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                _difficultyLabel(caseData.difficulty),
                                style: TextStyle(
                                  color: isUnlocked
                                      ? diffColor
                                      : NexusColors.textDisabled,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          caseData.title,
                          style: NexusTokens.dossierTitle.copyWith(
                            color: isUnlocked
                                ? NexusColors.textIvory
                                : NexusColors.textDisabled,
                            fontSize: 14.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          caseData.description.isNotEmpty
                              ? caseData.description
                              : (caseData.zoneTheme?.displayName ??
                                  'Reconstruye las posiciones en la escena del crimen.'),
                          style: NexusTokens.bodySecondary.copyWith(
                            color: isUnlocked
                                ? NexusColors.textMuted
                                : NexusColors.textDisabled,
                            fontSize: 11.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (isCompleted) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              ...List.generate(3, (starIdx) {
                                final earned = starIdx < starsEarned;
                                return Icon(
                                  earned ? Icons.star : Icons.star_border,
                                  color: earned
                                      ? NexusColors.brassBright
                                      : NexusColors.textDisabled,
                                  size: 16,
                                );
                              }),
                              const SizedBox(width: 6),
                              Text(
                                'CASO RESUELTO',
                                style: NexusTokens.archivalCode.copyWith(
                                  color: NexusColors.emeraldBright,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
