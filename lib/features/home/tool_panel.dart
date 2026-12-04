import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';

/// Barra compacta de instrumentos de anotación del investigador.
///
/// Permite alternar entre Pluma de Candidato ("Posible") y Tachado Carmín ("X (Descartar)").
class ToolPanel extends StatelessWidget {
  const ToolPanel({super.key, required this.controller});

  final BoardController controller;

  void _setTool(ToolMode mode) {
    if (controller.activeTool == mode) return;
    NexusAudioService.instance.playSfx(NexusSfx.select);
    controller.setToolMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller.version,
      builder: (context, _, _) {
        final activeTool = controller.activeTool;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              const SizedBox(width: 10),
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
            ],
          ),
        );
      },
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: NexusTokens.animFast,
        curve: NexusTokens.curveSnap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                style: TextStyle(
                  color: isActive ? NexusColors.textIvory : NexusColors.textMuted,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12.5,
                  letterSpacing: 0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
