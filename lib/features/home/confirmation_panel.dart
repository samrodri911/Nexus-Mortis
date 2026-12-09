import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';

/// Barra contextual de sellado y confirmación del sospechoso seleccionado.
///
/// Permite estampar el medallón definitivo de un sospechoso cuando tiene
/// exactamente 1 celda candidata, o levantar el sello para corregir.
class ConfirmationPanel extends StatelessWidget {
  const ConfirmationPanel({super.key, required this.controller});

  final BoardController controller;

  int _candidateCount(String suspectId) {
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller.version,
      builder: (context, _, _) {
        final animFast = effectiveDuration(context, NexusTokens.animFast);
        final suspect = controller.selectedSuspect;
        if (suspect == null) {
          return Container(
            width: double.infinity,
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: const BoxDecoration(
              color: NexusColors.deskWalnut,
              border: Border(
                bottom: BorderSide(color: NexusColors.deskBorder, width: 1.0),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.touch_app_outlined,
                  size: 16,
                  color: NexusColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Sin sospechoso activo',
                        style: NexusTokens.dossierTitle.copyWith(
                          fontSize: 13,
                          color: NexusColors.textParchment,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Selecciona un retrato arriba para anotar o sellar',
                        style: NexusTokens.bodySecondary.copyWith(
                          fontSize: 10.5,
                          color: NexusColors.textMuted,
                        ),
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

        final alreadyConfirmed = controller.isSuspectConfirmed(suspect.id);
        final canConfirm = controller.canConfirmSelectedSuspect();
        final cands = _candidateCount(suspect.id);

        final statusHint = alreadyConfirmed
            ? 'Ubicación sellada en el plano'
            : canConfirm
                ? '1 celda posible — listo para sellar'
                : cands == 0
                    ? 'Marca 1 celda posible para confirmar'
                    : '$cands celdas posibles (deja 1 para confirmar)';

        return Container(
          width: double.infinity,
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: const BoxDecoration(
            color: NexusColors.deskWalnut,
            border: Border(
              bottom: BorderSide(color: NexusColors.deskBorder, width: 1.0),
            ),
          ),
          child: Row(
            children: [
              Icon(
                alreadyConfirmed
                    ? Icons.verified_rounded
                    : canConfirm
                        ? Icons.workspace_premium_rounded
                        : Icons.pin_drop_outlined,
                size: 16,
                color: alreadyConfirmed
                    ? NexusColors.emeraldBright
                    : canConfirm
                        ? NexusColors.brassBright
                        : NexusColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      suspect.name,
                      style: NexusTokens.dossierTitle.copyWith(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      statusHint,
                      style: NexusTokens.bodySecondary.copyWith(
                        fontSize: 10.5,
                        color: canConfirm
                            ? NexusColors.brassBright
                            : alreadyConfirmed
                                ? NexusColors.emeraldBright
                                : NexusColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: animFast,
                child: !alreadyConfirmed
                    ? _SealActionButton(
                        key: const ValueKey('confirm'),
                        icon: Icons.check_rounded,
                        label: 'Confirmar',
                        enabled: canConfirm,
                        accent: NexusColors.brassPrimary,
                        onTap: () {
                          final ok = controller.confirmSelectedSuspect();
                          if (ok) {
                            NexusAudioService.instance.playSfx(NexusSfx.confirm);
                          }
                        },
                      )
                    : _SealActionButton(
                        key: const ValueKey('unconfirm'),
                        icon: Icons.undo_rounded,
                        label: 'Deshacer',
                        enabled: true,
                        accent: NexusColors.waxBright,
                        onTap: () {
                          NexusAudioService.instance.playSfx(NexusSfx.select);
                          controller.unconfirmSuspect(suspect.id);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SealActionButton extends StatelessWidget {
  const _SealActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = enabled ? NexusColors.textIvory : NexusColors.textDisabled;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: AnimatedContainer(
          duration: effectiveDuration(context, NexusTokens.animFast),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: enabled ? accent.withAlpha(42) : NexusColors.deskMahogany,
            borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
            border: Border.all(
              color: enabled ? accent : NexusColors.deskBorder,
              width: enabled ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: enabled ? accent : fg),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
