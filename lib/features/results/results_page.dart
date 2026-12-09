import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_definition.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';

/// Presentación solemne del informe final al cerrar un caso exitosamente.
class ResultsPage extends StatefulWidget {
  const ResultsPage({
    super.key,
    required this.result,
    required this.unlockedAchievements,
    required this.onContinue,
  });

  final GameResult result;
  final List<AchievementDefinition> unlockedAchievements;
  final void Function(BuildContext) onContinue;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final CurvedAnimation _headerFade;
  late final CurvedAnimation _starsScale;
  late final CurvedAnimation _metricsFade;
  late final CurvedAnimation _rewardsScale;
  late final CurvedAnimation _achievementsSlide;
  late final CurvedAnimation _buttonFade;
  bool _playedAchievementSfx = false;
  bool _checkedReducedMotion = false;

  void _onAnimationProgress() {
    if (!_playedAchievementSfx &&
        widget.unlockedAchievements.isNotEmpty &&
        _animController.value >= 0.72) {
      _playedAchievementSfx = true;
      NexusAudioService.instance.playSfx(NexusSfx.confirm);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedReducedMotion) {
      _checkedReducedMotion = true;
      if (isReducedMotion(context) && _animController.value < 1.0) {
        _animController.value = 1.0;
        _onAnimationProgress();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..addListener(_onAnimationProgress);

    _headerFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _starsScale = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.18, 0.58, curve: Curves.easeOutBack),
    );
    _metricsFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.38, 0.70, curve: Curves.easeOut),
    );
    _rewardsScale = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.58, 0.85, curve: Curves.easeOutBack),
    );
    _achievementsSlide = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.72, 0.95, curve: Curves.easeOut),
    );
    _buttonFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.84, 1.0, curve: Curves.easeIn),
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.removeListener(_onAnimationProgress);
    _headerFade.dispose();
    _starsScale.dispose();
    _metricsFade.dispose();
    _rewardsScale.dispose();
    _achievementsSlide.dispose();
    _buttonFade.dispose();
    _animController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  String _formatCaseLabel(String caseId) {
    final match = RegExp(r'^case_(\d+)$', caseSensitive: false).firstMatch(caseId);
    if (match != null) {
      final number = int.parse(match.group(1)!);
      return 'Expediente #${number.toString().padLeft(2, '0')}';
    }
    return 'Expediente: ${caseId.toUpperCase()}';
  }

  String _formatStarsRewardLabel(GameResult res) {
    if (!res.isReplay) {
      final unit = res.stars == 1 ? 'Estrella' : 'Estrellas';
      return '+${res.stars} $unit';
    }
    if (res.newStarsEarned > 0) {
      final unit =
          res.newStarsEarned == 1 ? 'Estrella nueva' : 'Estrellas nuevas';
      return '+${res.newStarsEarned} $unit';
    }
    return 'Récord mantenido';
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          NexusAudioService.instance.playSfx(NexusSfx.paper);
          widget.onContinue(context);
        }
      },
      child: Scaffold(
        backgroundColor: NexusColors.deskMahogany,
      body: DeskAtmosphereBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: BrassCornerFrame(
                  backgroundColor: NexusColors.deskWalnut,
                  accentColor: NexusColors.brassPrimary,
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                  shadows: NexusTokens.shadowDossier,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // 1. Sello de Lacre y Encabezado Editorial
                      FadeTransition(
                        opacity: _headerFade,
                        child: Column(
                          children: [
                            const WaxSealBadge(
                              size: 62,
                              color: NexusColors.waxCrimson,
                              rimColor: NexusColors.brassBright,
                              icon: Icons.verified_rounded,
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'ARCHIVO FORENSE CERRADO',
                              style: NexusTokens.sectionOverline,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'CASO RESUELTO',
                              style: NexusTokens.displayLarge.copyWith(
                                color: NexusColors.brassBright,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _formatCaseLabel(res.caseId),
                              style: NexusTokens.archivalCode.copyWith(
                                color: NexusColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      // 2. Calificación de Estrellas en Latón Brillante
                      ScaleTransition(
                        scale: _starsScale,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: NexusColors.deskAbyss.withAlpha(160),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: NexusColors.brassBurnished),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(3, (index) {
                                final isEarned = index < res.stars;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Icon(
                                    isEarned ? Icons.star_rounded : Icons.star_border_rounded,
                                    color: isEarned
                                        ? NexusColors.brassBright
                                        : NexusColors.textDisabled,
                                    size: 40,
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // 3. Acta de Métricas sobre Pergamino
                      FadeTransition(
                        opacity: _metricsFade,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: NexusColors.parchmentBase,
                            borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                            border: Border.all(color: NexusColors.parchmentShadow),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _MetricItem(
                                  icon: Icons.timer_outlined,
                                  label: 'Tiempo',
                                  value: _formatDuration(res.duration),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 36,
                                color: NexusColors.parchmentShadow,
                              ),
                              Expanded(
                                child: _MetricItem(
                                  icon: Icons.lightbulb_outline_rounded,
                                  label: 'Ayudas',
                                  value: '${res.hintsUsed}',
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 36,
                                color: NexusColors.parchmentShadow,
                              ),
                              Expanded(
                                child: _MetricItem(
                                  icon: Icons.error_outline_rounded,
                                  label: 'Errores',
                                  value: '${res.mistakes}',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 4. Honorarios y Estrellas Obtenidas
                      ScaleTransition(
                        scale: _rewardsScale,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: NexusColors.deskCedar,
                            borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                            border: Border.all(color: NexusColors.brassBurnished),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 18,
                            runSpacing: 8,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.monetization_on_rounded,
                                    color: NexusColors.brassBright,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '+${res.coinsEarned} Monedas',
                                      style: NexusTokens.dossierTitle.copyWith(
                                        color: NexusColors.brassBright,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (res.achievementCoinsEarned > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.military_tech_rounded,
                                      color: NexusColors.emeraldBright,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        '+${res.achievementCoinsEarned} Logros',
                                        style: NexusTokens.dossierTitle.copyWith(
                                          color: NexusColors.emeraldBright,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: NexusColors.brassBright,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _formatStarsRewardLabel(res),
                                      style: NexusTokens.dossierTitle.copyWith(
                                        color: NexusColors.brassBright,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 5. Condecoraciones Desbloqueadas
                      if (widget.unlockedAchievements.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        FadeTransition(
                          opacity: _achievementsSlide,
                          child: Column(
                            children: widget.unlockedAchievements.map((ach) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: NexusColors.emeraldSurface,
                                  borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                                  border: Border.all(color: NexusColors.emeraldBright),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.military_tech_rounded,
                                      color: NexusColors.brassBright,
                                      size: 26,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '¡CONDECORACIÓN: ${ach.title.toUpperCase()}!',
                                            style: NexusTokens.archivalCode.copyWith(
                                              color: NexusColors.brassBright,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            ach.description,
                                            style: NexusTokens.bodySecondary.copyWith(
                                              color: NexusColors.textIvory,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (ach.rewardCoins > 0) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: NexusColors.deskAbyss,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: NexusColors.brassBurnished,
                                          ),
                                        ),
                                        child: Text(
                                          '+${ach.rewardCoins}',
                                          style: const TextStyle(
                                            color: NexusColors.brassBright,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // 6. Botón Continuar
                      AnimatedBuilder(
                        animation: _buttonFade,
                        builder: (context, child) {
                          return IgnorePointer(
                            ignoring: _buttonFade.value < 0.5,
                            child: FadeTransition(
                              opacity: _buttonFade,
                              child: child,
                            ),
                          );
                        },
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              NexusAudioService.instance.playSfx(NexusSfx.paper);
                              widget.onContinue(context);
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                            child: const Text('CONTINUAR'),
                          ),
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
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: NexusColors.inkSepia, size: 20),
        const SizedBox(height: 4),
        Text(
          label,
          style: NexusTokens.bodySecondary.copyWith(
            color: NexusColors.inkMuted,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: NexusTokens.dossierTitle.copyWith(
            color: NexusColors.inkCharcoal,
            fontSize: 15.5,
          ),
        ),
      ],
    );
  }
}
