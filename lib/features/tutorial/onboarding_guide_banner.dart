import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';

/// Guía interactiva progresiva y no bloqueante sobre la mesa de investigación.
///
/// Enseña las mecánicas reales reaccionando a deltas del jugador sin modificar
/// nunca candidatos, marcas X, confirmaciones ni estadísticas.
class OnboardingGuideBanner extends StatefulWidget {
  const OnboardingGuideBanner({
    super.key,
    required this.boardController,
    required this.isCluePanelExpanded,
    required this.onDismiss,
  });

  final BoardController boardController;
  final bool isCluePanelExpanded;
  final VoidCallback onDismiss;

  @override
  State<OnboardingGuideBanner> createState() => _OnboardingGuideBannerState();
}

class _OnboardingGuideBannerState extends State<OnboardingGuideBanner> {
  static const int _totalSteps = 7;

  int _stepIndex = 0;

  late int _baselineCandidates;
  late int _baselineEliminations;
  late int _baselineConfirmed;
  String? _initialSuspectId;
  bool _hasSelectedNewSuspect = false;
  bool _sawClueOpenedDuringStep = false;

  @override
  void initState() {
    super.initState();
    _syncBaselines();
    widget.boardController.version.addListener(_onBoardChanged);
  }

  @override
  void didUpdateWidget(covariant OnboardingGuideBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.boardController != widget.boardController) {
      oldWidget.boardController.version.removeListener(_onBoardChanged);
      _syncBaselines();
      widget.boardController.version.addListener(_onBoardChanged);
    }

    if (!oldWidget.isCluePanelExpanded && widget.isCluePanelExpanded) {
      if (_stepIndex == 0 || _stepIndex == 1) {
        _advanceToStep(2);
      } else {
        _sawClueOpenedDuringStep = true;
      }
    }
  }

  @override
  void dispose() {
    widget.boardController.version.removeListener(_onBoardChanged);
    super.dispose();
  }

  void _syncBaselines() {
    _baselineCandidates = _countCandidates();
    _baselineEliminations = _countEliminations();
    _baselineConfirmed = _countConfirmed();
    _initialSuspectId = widget.boardController.selectedSuspect?.id;
    _hasSelectedNewSuspect = false;
    _sawClueOpenedDuringStep = false;
  }

  int _countCandidates() {
    int total = 0;
    for (final row in widget.boardController.cells) {
      for (final cell in row) {
        if (!cell.isBlocked) {
          total += cell.candidateSuspectIds.length;
        }
      }
    }
    return total;
  }

  int _countEliminations() {
    int total = 0;
    for (final row in widget.boardController.cells) {
      for (final cell in row) {
        if (!cell.isBlocked && cell.annotation == CellAnnotation.eliminated) {
          total++;
        }
      }
    }
    return total;
  }

  int _countConfirmed() {
    int total = 0;
    for (final row in widget.boardController.cells) {
      for (final cell in row) {
        if (cell.confirmedSuspectId != null) {
          total++;
        }
      }
    }
    return total;
  }

  void _onBoardChanged() {
    if (!mounted) return;
    final currentSuspectId = widget.boardController.selectedSuspect?.id;
    if (currentSuspectId != null && currentSuspectId != _initialSuspectId) {
      _hasSelectedNewSuspect = true;
    }

    switch (_stepIndex) {
      case 0:
        if (_hasSelectedNewSuspect) {
          _advanceToStep(3);
        }
        break;
      case 1:
        if (_sawClueOpenedDuringStep || _hasSelectedNewSuspect) {
          _advanceToStep(_hasSelectedNewSuspect ? 3 : 2);
        }
        break;
      case 2:
        if (_hasSelectedNewSuspect) {
          _advanceToStep(3);
        }
        break;
      case 3:
        if (_countCandidates() > _baselineCandidates) {
          _advanceToStep(4);
        }
        break;
      case 4:
        if (_countEliminations() > _baselineEliminations ||
            (widget.boardController.activeTool == ToolMode.eliminated &&
                _countEliminations() >= _baselineEliminations &&
                _stepIndex == 4 &&
                _countCandidates() > _baselineCandidates)) {
          // Avanza automáticamente al colocar una marca X real.
        }
        if (_countEliminations() > _baselineEliminations) {
          _advanceToStep(5);
        }
        break;
      case 5:
        if (_countConfirmed() > _baselineConfirmed) {
          _advanceToStep(6);
        }
        break;
      default:
        break;
    }
  }

  void _advanceToStep(int nextStep) {
    if (!mounted || nextStep <= _stepIndex) return;
    if (nextStep >= _totalSteps) {
      widget.onDismiss();
      return;
    }
    setState(() {
      _stepIndex = nextStep;
      _baselineCandidates = _countCandidates();
      _baselineEliminations = _countEliminations();
      _baselineConfirmed = _countConfirmed();
      _initialSuspectId = widget.boardController.selectedSuspect?.id;
      _hasSelectedNewSuspect = false;
      _sawClueOpenedDuringStep = false;
    });
  }

  void _onNextPressed() {
    NexusAudioService.instance.playSfx(NexusSfx.select);
    if (_stepIndex >= _totalSteps - 1) {
      NexusAudioService.instance.playSfx(NexusSfx.confirm);
      widget.onDismiss();
      return;
    }
    _advanceToStep(_stepIndex + 1);
  }

  void _onSkipPressed() {
    NexusAudioService.instance.playSfx(NexusSfx.paper);
    widget.onDismiss();
  }

  _GuideStepContent _stepData(int index) {
    switch (index) {
      case 0:
        return const _GuideStepContent(
          title: 'Objetivo del expediente',
          body:
              'Ubica a cada sospechoso y a la Víctima (1 por fila y columna) para descubrir quién estuvo a solas con la Víctima.',
          actionLabel: 'Comenzar',
        );
      case 1:
        return const _GuideStepContent(
          title: 'Pistas y Pista General',
          body:
              'Abre «PISTAS» abajo para leer las declaraciones y la PISTA GENERAL. Toca una pista si deseas tacharla como revisada.',
          actionLabel: 'Siguiente',
        );
      case 2:
        return const _GuideStepContent(
          title: 'Selecciona un sospechoso',
          body:
              'Toca una ficha arriba para elegir a un implicado (se resaltará su pista). Toca la misma ficha de nuevo para deseleccionarla.',
          actionLabel: 'Siguiente',
        );
      case 3:
        return const _GuideStepContent(
          title: 'Anota celdas con «Posible»',
          body:
              'Toca celdas libres para anotar candidatos (puedes poner varios). Toca muebles para inspeccionarlos o estancias para iluminarlas.',
          actionLabel: 'Siguiente',
        );
      case 4:
        return const _GuideStepContent(
          title: 'Descarta con «X» carmesí',
          body:
              'Cambia a «X» y tacha casillas imposibles: borra y bloquea candidatos hasta quitarla. Usa «Deshacer» si quieres revertir un paso.',
          actionLabel: 'Siguiente',
        );
      case 5:
        return const _GuideStepContent(
          title: 'Confirmar y Auto-X',
          body:
              'Con 1 sola celda posible, pulsa «Confirmar»: sella el medallón y traza Auto-X en grafito. «Deshacer» levanta el sello gratis y restaura notas.',
          actionLabel: 'Siguiente',
        );
      default:
        return const _GuideStepContent(
          title: 'Víctima, Ayudas y Resolver',
          body:
              'La Víctima también se confirma por descarte. «AYUDAS» orienta (25/50/100; gratis si no aporta nada nuevo). Al sellar a todos, pulsa «Resolver».',
          actionLabel: 'Investigar libremente',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _stepData(_stepIndex);
    final animDur = effectiveDuration(context, NexusTokens.animFast);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
      decoration: const BoxDecoration(
        color: NexusColors.deskLeather,
        border: Border(
          top: BorderSide(color: NexusColors.brassBurnished, width: 1.2),
          bottom: BorderSide(color: NexusColors.deskBorder, width: 1.0),
        ),
      ),
      child: AnimatedSwitcher(
        duration: animDur,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: Column(
          key: ValueKey(_stepIndex),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: NexusColors.brassPrimary.withAlpha(34),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: NexusColors.brassBurnished),
                  ),
                  child: Text(
                    'GUÍA ${_stepIndex + 1}/$_totalSteps',
                    style: const TextStyle(
                      color: NexusColors.brassBright,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NexusTokens.dossierTitle.copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              step.body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: NexusTokens.bodySecondary.copyWith(
                color: NexusColors.textParchment,
                fontSize: 11,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _onSkipPressed,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    foregroundColor: NexusColors.textMuted,
                  ),
                  child: const Text(
                    'Omitir',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _onNextPressed,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    step.actionLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideStepContent {
  const _GuideStepContent({
    required this.title,
    required this.body,
    required this.actionLabel,
  });

  final String title;
  final String body;
  final String actionLabel;
}
