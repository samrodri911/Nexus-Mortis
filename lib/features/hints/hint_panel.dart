import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/services/hint_economy_service.dart';
import 'package:nexus_mortis/game/progression/progression_service.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';

/// Panel desplegable de informes confidenciales y ayudas del informador.
class HintPanel extends StatefulWidget {
  const HintPanel({
    super.key,
    required this.economyService,
    required this.progressionService,
    required this.boardController,
    required this.validationService,
    required this.caseData,
    this.getPurchasedHints,
    this.getReviewedClueIds,
    this.onHintDismissed,
    this.isExpanded,
    this.onExpandedChanged,
  });

  final HintEconomyService economyService;
  final ProgressionService progressionService;
  final BoardController boardController;
  final ValidationService validationService;
  final CaseData caseData;
  final List<String> Function()? getPurchasedHints;
  final Set<String> Function()? getReviewedClueIds;
  final ValueChanged<HintResult>? onHintDismissed;
  final bool? isExpanded;
  final ValueChanged<bool>? onExpandedChanged;

  @override
  State<HintPanel> createState() => _HintPanelState();
}

class _HintPanelState extends State<HintPanel> {
  bool _localExpanded = false;
  bool _isProcessingHint = false;
  final List<String> _localFallbackHints = [];

  bool get _isExpanded => widget.isExpanded ?? _localExpanded;

  void _setExpanded(bool expanded) {
    if (widget.onExpandedChanged != null) {
      widget.onExpandedChanged!(expanded);
    } else {
      setState(() {
        _localExpanded = expanded;
      });
    }
  }

  int _costForType(HintType type) {
    switch (type) {
      case HintType.soft:
        return widget.economyService.costs.soft;
      case HintType.medium:
        return widget.economyService.costs.medium;
      case HintType.reveal:
        return widget.economyService.costs.reveal;
    }
  }

  Future<void> _buyHint(BuildContext context, HintType type) async {
    if (_isProcessingHint) return;
    _isProcessingHint = true;

    try {
      final cost = _costForType(type);
      if (widget.progressionService.progress.coins < cost) {
        NexusAudioService.instance.playSfx(NexusSfx.error);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No tienes suficientes monedas.'),
            backgroundColor: NexusColors.waxCrimson,
          ),
        );
        return;
      }

      final state = widget.boardController.exportPlayerState();
      final previousHints =
          widget.getPurchasedHints?.call() ?? _localFallbackHints;
      final reviewedClueIds = widget.getReviewedClueIds?.call() ?? const <String>{};

      final result = widget.economyService.buyHint(
        type,
        widget.caseData,
        state,
        widget.validationService,
        previousHints: previousHints,
        reviewedClueIds: reviewedClueIds,
      );

      if (result == null) {
        NexusAudioService.instance.playSfx(NexusSfx.error);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo generar la ayuda en este momento.'),
            backgroundColor: NexusColors.waxCrimson,
          ),
        );
        return;
      }

      if (widget.getPurchasedHints == null && result.isActionable) {
        _localFallbackHints.add(result.message);
      }

      NexusAudioService.instance.playSfx(NexusSfx.paper);
      _setExpanded(false);

      await showDialog<void>(
        context: context,
        builder: (context) {
          return Dialog(
            backgroundColor: Colors.transparent,
            child: BrassCornerFrame(
              backgroundColor: NexusColors.deskWalnut,
              accentColor: NexusColors.brassPrimary,
              padding: const EdgeInsets.all(20),
              shadows: NexusTokens.shadowDossier,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      WaxSealBadge(
                        size: 36,
                        color: NexusColors.waxCrimson,
                        rimColor: NexusColors.brassBright,
                        icon: Icons.lightbulb_rounded,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Informe del Informador',
                          style: NexusTokens.displayMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: NexusColors.parchmentBase,
                      borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                      border: Border.all(color: NexusColors.parchmentShadow),
                    ),
                    child: Text(
                      result.message,
                      style: NexusTokens.bodyPrimary.copyWith(
                        color: NexusColors.inkCharcoal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () {
                        NexusAudioService.instance.playSfx(NexusSfx.select);
                        Navigator.of(context).pop();
                      },
                      child: const Text('Entendido'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

      if (mounted) {
        widget.onHintDismissed?.call(result);
      }
    } finally {
      _isProcessingHint = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: widget.progressionService.progressNotifier,
      builder: (context, progress, _) {
        final expanded = _isExpanded;
        final currentHeight = expanded ? 128.0 : 44.0;
        final panelDuration = effectiveDuration(
          context,
          const Duration(milliseconds: 250),
        );
        final fastDuration = effectiveDuration(context, NexusTokens.animFast);

        return AnimatedContainer(
          duration: panelDuration,
          curve: Curves.easeInOutCubic,
          width: double.infinity,
          height: currentHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: NexusColors.deskWalnut,
            border: Border(
              bottom: BorderSide(
                color: expanded ? NexusColors.brassBurnished : NexusColors.deskBorder,
                width: 1.2,
              ),
            ),
            boxShadow: expanded ? NexusTokens.shadowLow : null,
          ),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () {
                    NexusAudioService.instance.playSfx(NexusSfx.paper);
                    _setExpanded(!expanded);
                  },
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    color: expanded ? NexusColors.deskCedar : NexusColors.deskWalnut,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: NexusColors.deskAbyss,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: NexusColors.brassBurnished,
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.monetization_on_rounded,
                                color: NexusColors.brassBright,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              AnimatedSwitcher(
                                duration: fastDuration,
                                child: Text(
                                  '${progress.coins}',
                                  key: ValueKey(progress.coins),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: NexusColors.brassBright,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'AYUDAS',
                          style: NexusTokens.hudLabel,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            expanded ? 'Toca para ocultar' : 'Consultar opciones',
                            style: NexusTokens.bodySecondary.copyWith(fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0.0,
                          duration: fastDuration,
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: NexusColors.brassBright,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (expanded)
                  Container(
                    height: 84,
                    padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HintOptionCard(
                            icon: Icons.lightbulb_outline_rounded,
                            title: 'Suave',
                            description: 'Sugerencia sutil',
                            cost: widget.economyService.costs.soft,
                            playerCoins: progress.coins,
                            onTap: () => _buyHint(context, HintType.soft),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HintOptionCard(
                            icon: Icons.search_rounded,
                            title: 'Media',
                            description: 'Evalúa marcas',
                            cost: widget.economyService.costs.medium,
                            playerCoins: progress.coins,
                            onTap: () => _buyHint(context, HintType.medium),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HintOptionCard(
                            icon: Icons.visibility_outlined,
                            title: 'Revelar',
                            description: 'Ubicación clave',
                            cost: widget.economyService.costs.reveal,
                            playerCoins: progress.coins,
                            onTap: () => _buyHint(context, HintType.reveal),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HintOptionCard extends StatelessWidget {
  const _HintOptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.cost,
    required this.playerCoins,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final int cost;
  final int playerCoins;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canAfford = playerCoins >= cost;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: canAfford ? NexusColors.deskCedar : NexusColors.deskMahogany,
            borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
            border: Border.all(
              color: canAfford ? NexusColors.brassBurnished : NexusColors.deskBorder,
              width: 1.0,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 110,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 13,
                        color: canAfford ? NexusColors.brassBright : NexusColors.textDisabled,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: canAfford ? NexusColors.textIvory : NexusColors.textDisabled,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      color: canAfford ? NexusColors.textMuted : NexusColors.textDisabled,
                      fontSize: 9.5,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: NexusColors.deskAbyss,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: canAfford ? NexusColors.brassPrimary : NexusColors.deskBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$cost',
                          style: TextStyle(
                            color: canAfford ? NexusColors.brassBright : NexusColors.textDisabled,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.monetization_on_rounded,
                          color: canAfford ? NexusColors.brassBright : NexusColors.textDisabled,
                          size: 11,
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
    );
  }
}
