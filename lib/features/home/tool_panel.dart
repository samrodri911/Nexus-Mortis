import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';

/// Barra compacta de instrumentos de anotación del investigador.
///
/// Permite alternar entre Pluma de Candidato ("Posible"), Tachado Carmín ("X"),
/// Deshacer la última acción y Limpiar marcas del tablero.
class ToolPanel extends StatelessWidget {
  const ToolPanel({super.key, required this.controller});

  final BoardController controller;

  void _setTool(ToolMode mode) {
    if (controller.activeTool == mode) return;
    NexusAudioService.instance.playSfx(NexusSfx.select);
    controller.setToolMode(mode);
  }

  Future<void> _handleClear(BuildContext context) async {
    if (!controller.hasAnyMarks) return;
    if (controller.manualMarkCount < 3) {
      NexusAudioService.instance.playSfx(NexusSfx.paper);
      controller.clearAllMarks();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: NexusColors.deskWalnut,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
          side: const BorderSide(color: NexusColors.brassPrimary, width: 1.2),
        ),
        title: const Text(
          '¿Limpiar marcas del plano?',
          style: NexusTokens.displayMedium,
        ),
        content: const Text(
          'Se borrarán todas las anotaciones y sellos del tablero actual. Podrás revertir esta acción con Deshacer.',
          style: NexusTokens.bodyPrimary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      NexusAudioService.instance.playSfx(NexusSfx.paper);
      controller.clearAllMarks();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller.version,
      builder: (context, _, _) {
        final activeTool = controller.activeTool;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: const BoxDecoration(
            color: NexusColors.deskMahogany,
            border: Border(
              bottom: BorderSide(color: NexusColors.deskSubtleLine, width: 1.0),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _InstrumentButton(
                  icon: Icons.edit_rounded,
                  label: 'Posible',
                  activeAccent: NexusColors.brassPrimary,
                  activeSurface: NexusColors.deskCedar,
                  isActive: activeTool == ToolMode.candidate,
                  onTap: () => _setTool(ToolMode.candidate),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _InstrumentButton(
                  icon: Icons.close_rounded,
                  label: 'X (Descartar)',
                  activeAccent: NexusColors.waxBright,
                  activeSurface: const Color(0xFF2D1618),
                  isActive: activeTool == ToolMode.eliminated,
                  onTap: () => _setTool(ToolMode.eliminated),
                ),
              ),
              const SizedBox(width: 8),
              _CompactToolActionButton(
                icon: Icons.undo_rounded,
                tooltip: 'Deshacer',
                enabled: controller.canUndo,
                onTap: () {
                  NexusAudioService.instance.playSfx(NexusSfx.select);
                  controller.undo();
                },
              ),
              const SizedBox(width: 10),
              _CompactToolActionButton(
                icon: Icons.delete_sweep_outlined,
                tooltip: 'Limpiar marcas',
                enabled: controller.hasAnyMarks,
                onTap: () => _handleClear(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CompactToolActionButton extends StatelessWidget {
  const _CompactToolActionButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: enabled ? NexusColors.deskWalnut : NexusColors.deskAbyss,
                borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                border: Border.all(
                  color: enabled ? NexusColors.deskBorder : const Color(0xFF241B16),
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: enabled ? NexusColors.brassBright : NexusColors.textDisabled,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InstrumentButton extends StatelessWidget {
  const _InstrumentButton({
    required this.icon,
    required this.label,
    required this.activeAccent,
    required this.activeSurface,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color activeAccent;
  final Color activeSurface;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: AnimatedContainer(
          duration: effectiveDuration(context, NexusTokens.animFast),
          curve: NexusTokens.curveSnap,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? activeSurface : NexusColors.deskWalnut,
            borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
            border: Border.all(
              color: isActive ? activeAccent : NexusColors.deskBorder,
              width: isActive ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive ? activeAccent : NexusColors.textMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? NexusColors.textIvory : NexusColors.textMuted,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12.5,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
