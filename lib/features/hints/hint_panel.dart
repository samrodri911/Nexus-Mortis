import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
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
  });

  final HintEconomyService economyService;
  final ProgressionService progressionService;
  final BoardController boardController;
  final ValidationService validationService;
  final CaseData caseData;

  @override
  State<HintPanel> createState() => _HintPanelState();
}

class _HintPanelState extends State<HintPanel> {
  bool _isExpanded = false;

  void _buyHint(BuildContext context, HintType type) {
    final state = widget.boardController.exportPlayerState();
    final result = widget.economyService.buyHint(
      type,
      widget.caseData,
      state,
      widget.validationService,
    );

    if (result == null) {
      NexusAudioService.instance.playSfx(NexusSfx.error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No tienes suficientes monedas.'),
          backgroundColor: NexusColors.waxCrimson,
        ),
      );
      return;
    }

    NexusAudioService.instance.playSfx(NexusSfx.paper);
    setState(() {
      _isExpanded = false;
    });

    showDialog(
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
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: widget.progressionService.progressNotifier,
      builder: (context, progress, _) {
        final currentHeight = _isExpanded ? 122.0 : 38.0;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOutCubic,
          width: double.infinity,
          height: currentHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: NexusColors.deskWalnut,
            border: Border(
              bottom: BorderSide(
                color: _isExpanded ? NexusColors.brassBurnished : NexusColors.deskBorder,
                width: 1.2,
              ),
            ),
            boxShadow: _isExpanded ? NexusTokens.shadowLow : null,
          ),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () {
                    NexusAudioService.instance.playSfx(NexusSfx.paper);
                    setState(() {
                      _isExpanded = !_isExpanded;
                    });
                  },
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    color: _isExpanded ? NexusColors.deskCedar : NexusColors.deskWalnut,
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
                              Text(
                                '${progress.coins}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: NexusColors.brassBright,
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
                            _isExpanded ? 'Toca para ocultar' : 'Consultar opciones',
                            style: NexusTokens.bodySecondary.copyWith(fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          _isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: NexusColors.brassBright,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isExpanded)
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
