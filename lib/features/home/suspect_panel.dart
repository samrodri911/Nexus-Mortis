import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';

/// Galería horizontal de retratos y fichas de sospechosos en la mesa de investigación.
///
/// Muestra el retrato ilustrado, color de expediente, conteo de candidatos activos
/// y estado sellado/confirmado de cada persona involucrada en el caso.
class SuspectPanel extends StatelessWidget {
  const SuspectPanel({
    super.key,
    required this.controller,
    this.victimId,
  });

  final BoardController controller;
  final String? victimId;

  int _countCandidatesFor(String suspectId) {
    int count = 0;
    for (final row in controller.cells) {
      for (final cell in row) {
        if (cell.candidateSuspectIds.contains(suspectId)) {
          count++;
        }
      }
    }
    return count;
  }

  void _onTap(SuspectData suspect) {
    NexusAudioService.instance.playSfx(NexusSfx.select);
    final isActive = controller.selectedSuspect?.id == suspect.id;
    controller.selectSuspect(isActive ? null : suspect);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller.version,
      builder: (context, _, _) {
        final selected = controller.selectedSuspect;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const BoxDecoration(
            color: NexusColors.deskWalnut,
            border: Border(
              bottom: BorderSide(color: NexusColors.deskBorder, width: 1.0),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: controller.suspects.map((suspect) {
                final isActive = selected?.id == suspect.id;
                final isConfirmed = controller.isSuspectConfirmed(suspect.id);
                final candCount = _countCandidatesFor(suspect.id);
                final profile = SuspectVisualProfile.resolve(
                  suspect.id,
                  suspect.name,
                  victimId: victimId,
                );

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _SuspectDossierTab(
                    suspect: suspect,
                    profile: profile,
                    victimId: victimId,
                    isActive: isActive,
                    isConfirmed: isConfirmed,
                    candidateCount: candCount,
                    onTap: () => _onTap(suspect),
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}

class _SuspectDossierTab extends StatelessWidget {
  const _SuspectDossierTab({
    required this.suspect,
    required this.profile,
    required this.victimId,
    required this.isActive,
    required this.isConfirmed,
    required this.candidateCount,
    required this.onTap,
  });

  final SuspectData suspect;
  final SuspectVisualProfile profile;
  final String? victimId;
  final bool isActive;
  final bool isConfirmed;
  final int candidateCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = isActive
        ? NexusColors.brassBright
        : isConfirmed
            ? NexusColors.emeraldBright.withAlpha(180)
            : profile.accentColor.withAlpha(115);

    final bgColor = isActive
        ? Color.lerp(NexusColors.deskCedar, profile.accentColor, 0.25)!
        : NexusColors.deskMahogany.withAlpha(210);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: effectiveDuration(context, NexusTokens.animFast),
          curve: NexusTokens.curveSnap,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.fromLTRB(6, 5, 11, 5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: borderColor,
            width: isActive ? 1.6 : 1.0,
          ),
          boxShadow: isActive
              ? NexusTokens.glowColor(NexusColors.brassPrimary, blur: 8)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SuspectAvatarWidget(
              suspectId: suspect.id,
              suspectName: suspect.name,
              victimId: victimId,
              size: 32,
              isSelected: isActive,
              isConfirmed: isConfirmed,
              candidateCount: candidateCount,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  suspect.name,
                  style: TextStyle(
                    fontFamilyFallback: NexusTokens.editorialSerifFallback,
                    color: isActive
                        ? NexusColors.textIvory
                        : isConfirmed
                            ? NexusColors.emeraldBright
                            : NexusColors.textParchment,
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                Text(
                  isConfirmed
                      ? 'Confirmado'
                      : profile.isVictim
                          ? 'Víctima'
                          : candidateCount > 0
                              ? '$candidateCount pos.'
                              : 'Sin marcas',
                  style: TextStyle(
                    color: isConfirmed
                        ? NexusColors.emeraldBright
                        : profile.isVictim
                            ? NexusColors.waxBright
                            : NexusColors.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }
}
