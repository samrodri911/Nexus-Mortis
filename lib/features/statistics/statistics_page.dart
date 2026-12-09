import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_definition.dart';
import 'package:nexus_mortis/game/achievements/models/achievement_progress.dart';
import 'package:nexus_mortis/game/achievements/services/achievement_service.dart';
import 'package:nexus_mortis/game/statistics/models/player_statistics.dart';
import 'package:nexus_mortis/game/statistics/services/statistics_service.dart';

/// Pantalla de registro estadístico y galería de condecoraciones del inspector.
class StatisticsPage extends StatelessWidget {
  const StatisticsPage({
    super.key,
    required this.statisticsService,
    required this.achievementService,
  });

  final StatisticsService statisticsService;
  final AchievementService achievementService;

  String _formatPlayTime(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    final secs = d.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours}h ${mins.toString().padLeft(2, '0')}m';
    }
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  IconData _resolveAchievementIcon(String iconName) {
    switch (iconName) {
      case 'search':
        return Icons.manage_search_rounded;
      case 'badge':
        return Icons.local_police_rounded;
      case 'psychology':
        return Icons.psychology_rounded;
      case 'star':
        return Icons.stars_rounded;
      case 'auto_awesome':
        return Icons.auto_awesome_rounded;
      case 'lightbulb':
        return Icons.wb_incandescent_rounded;
      case 'military_tech':
        return Icons.military_tech_rounded;
      case 'explore':
        return Icons.explore_rounded;
      case 'shield':
        return Icons.shield_rounded;
      default:
        return Icons.emoji_events_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NexusColors.deskMahogany,
      body: DeskAtmosphereBackground(
        child: SafeArea(
          child: Column(
            children: [
              _StatsTopBar(
                onBack: () {
                  NexusAudioService.instance.playSfx(NexusSfx.paper);
                  Navigator.of(context).pop();
                },
              ),
              Expanded(
                child: ValueListenableBuilder<PlayerStatistics>(
                  valueListenable: statisticsService.statisticsNotifier,
                  builder: (context, stats, _) {
                    return ValueListenableBuilder<Map<String, AchievementProgress>>(
                      valueListenable: achievementService.achievementsNotifier,
                      builder: (context, achMap, _) {
                        final definitions = achievementService.definitions;
                        final unlockedCount = definitions
                            .where((a) => achMap[a.id]?.isUnlocked ?? false)
                            .length;

                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                          children: [
                            // 1. Resumen general de carrera detectivesca
                            const Text(
                              'HOJA DE SERVICIO',
                              style: NexusTokens.sectionOverline,
                            ),
                            const SizedBox(height: 10),
                            BrassCornerFrame(
                              backgroundColor: NexusColors.deskWalnut,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _LedgerStatTile(
                                          icon: Icons.folder_special_rounded,
                                          label: 'Casos Resueltos',
                                          value: '${stats.puzzlesSolved}',
                                          accent: NexusColors.brassPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _LedgerStatTile(
                                          icon: Icons.star_rounded,
                                          label: 'Estrellas Totales',
                                          value: '${stats.totalStarsEarned}',
                                          accent: NexusColors.brassBright,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _LedgerStatTile(
                                          icon: Icons.schedule_rounded,
                                          label: 'Tiempo Activo',
                                          value: _formatPlayTime(stats.totalPlayTime),
                                          accent: NexusColors.tealBright,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _LedgerStatTile(
                                          icon: Icons.monetization_on_rounded,
                                          label: 'Honorarios',
                                          value: '${stats.totalCoinsEarned}',
                                          accent: NexusColors.amberLantern,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: NexusColors.deskMahogany.withAlpha(160),
                                      borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                                      border: Border.all(color: NexusColors.deskBorder),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                                      children: [
                                        Expanded(
                                          child: _MiniStatPill(
                                            label: 'Campaña',
                                            value: '${stats.campaignCasesSolved}',
                                          ),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 22,
                                          color: NexusColors.deskBorder,
                                        ),
                                        Expanded(
                                          child: _MiniStatPill(
                                            label: 'Casos 3★',
                                            value:
                                                '${stats.bestStarsPerCase.values.where((s) => s == 3).length}',
                                          ),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 22,
                                          color: NexusColors.deskBorder,
                                        ),
                                        Expanded(
                                          child: _MiniStatPill(
                                            label: 'Tiempo Prom.',
                                            value: stats.puzzlesSolved > 0
                                                ? _formatPlayTime(
                                                    stats.averageSolveTime,
                                                  )
                                                : '—',
                                          ),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 22,
                                          color: NexusColors.deskBorder,
                                        ),
                                        Expanded(
                                          child: _MiniStatPill(
                                            label: 'Ayudas',
                                            value: '${stats.totalHintsUsed}',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            // 2. Condecoraciones y Logros
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'CONDECORACIONES Y LOGROS',
                                    style: NexusTokens.sectionOverline,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: NexusColors.deskCedar,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: NexusColors.brassBurnished),
                                  ),
                                  child: Text(
                                    '$unlockedCount / ${definitions.length}',
                                    style: NexusTokens.archivalCode,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            ...definitions.map((def) {
                              final prog = achMap[def.id];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _AchievementPlaque(
                                  definition: def,
                                  progress: prog,
                                  icon: _resolveAchievementIcon(def.iconName),
                                ),
                              );
                            }),
                          ],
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

class _StatsTopBar extends StatelessWidget {
  const _StatsTopBar({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        color: NexusColors.deskWalnut,
        border: Border(bottom: BorderSide(color: NexusColors.deskBorder, width: 1.2)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
            color: NexusColors.brassBright,
            tooltip: 'Volver al archivo',
          ),
          const Expanded(
            child: Text(
              'REGISTRO DEL INSPECTOR',
              textAlign: TextAlign.center,
              style: NexusTokens.displayMedium,
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _LedgerStatTile extends StatelessWidget {
  const _LedgerStatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: NexusColors.deskCedar.withAlpha(190),
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        border: Border.all(color: accent.withAlpha(90)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withAlpha(32),
              border: Border.all(color: accent.withAlpha(140)),
            ),
            child: Icon(icon, color: accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: NexusTokens.dossierTitle.copyWith(fontSize: 17),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: NexusTokens.bodySecondary.copyWith(fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: NexusTokens.hudLabel.copyWith(
            color: NexusColors.brassBright,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: NexusTokens.bodySecondary.copyWith(fontSize: 10.5),
        ),
      ],
    );
  }
}

class _AchievementPlaque extends StatelessWidget {
  const _AchievementPlaque({
    required this.definition,
    required this.progress,
    required this.icon,
  });

  final AchievementDefinition definition;
  final AchievementProgress? progress;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final isUnlocked = progress?.isUnlocked ?? false;
    final rawCurrent = progress?.currentValue ?? 0;
    final current = isUnlocked
        ? definition.targetValue
        : rawCurrent.clamp(0, math.max(0, definition.targetValue - 1));
    final ratio = definition.targetValue > 0
        ? (current / definition.targetValue).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUnlocked ? NexusColors.deskCedar : NexusColors.deskWalnut.withAlpha(190),
        borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
        border: Border.all(
          color: isUnlocked ? NexusColors.brassPrimary : NexusColors.deskBorder,
          width: isUnlocked ? 1.4 : 1.0,
        ),
        boxShadow: isUnlocked ? NexusTokens.shadowLow : null,
      ),
      child: Row(
        children: [
          if (isUnlocked)
            WaxSealBadge(
              size: 44,
              color: NexusColors.waxCrimson,
              rimColor: NexusColors.brassBright,
              icon: icon,
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NexusColors.deskMahogany,
                border: Border.all(color: NexusColors.deskBorder, width: 1.2),
              ),
              child: Icon(icon, color: NexusColors.textDisabled, size: 20),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        definition.title,
                        style: NexusTokens.dossierTitle.copyWith(
                          color: isUnlocked
                              ? NexusColors.brassBright
                              : NexusColors.textParchment,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    if (definition.rewardCoins > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: NexusColors.deskAbyss,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isUnlocked
                                ? NexusColors.brassBurnished
                                : NexusColors.deskBorder,
                          ),
                        ),
                        child: Text(
                          '+${definition.rewardCoins}',
                          style: TextStyle(
                            color: isUnlocked
                                ? NexusColors.brassBright
                                : NexusColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                    Text(
                      isUnlocked ? 'SELLADO' : '$current/${definition.targetValue}',
                      style: NexusTokens.archivalCode.copyWith(
                        color: isUnlocked
                            ? NexusColors.emeraldBright
                            : NexusColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  definition.description,
                  style: NexusTokens.bodySecondary,
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: isUnlocked ? 1.0 : ratio,
                    minHeight: 4.5,
                    backgroundColor: NexusColors.deskAbyss,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isUnlocked ? NexusColors.brassPrimary : NexusColors.brassBurnished,
                    ),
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
