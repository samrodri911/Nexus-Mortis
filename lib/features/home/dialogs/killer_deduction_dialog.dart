import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/results/models/game_result.dart';

/// Expediente solemne de acusación final del asesino.
class KillerDeductionDialog extends StatefulWidget {
  const KillerDeductionDialog({
    super.key,
    required this.caseData,
    required this.onAccuse,
  });

  final CaseData caseData;
  final Future<GameResult?> Function(String suspectId) onAccuse;

  @override
  State<KillerDeductionDialog> createState() => _KillerDeductionDialogState();
}

class _KillerDeductionDialogState extends State<KillerDeductionDialog> {
  String? _selectedSuspectId;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final accusedCandidates = widget.caseData.suspects
        .where((s) => s.id != widget.caseData.victimId)
        .toList();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: BrassCornerFrame(
          backgroundColor: NexusColors.deskWalnut,
          accentColor: NexusColors.waxBright,
          padding: const EdgeInsets.all(20),
          shadows: NexusTokens.shadowDossier,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const WaxSealBadge(
                    size: 42,
                    color: NexusColors.waxCrimson,
                    rimColor: NexusColors.brassBright,
                    icon: Icons.fingerprint_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ACUSACIÓN FORMAL',
                          style: NexusTokens.archivalCode.copyWith(
                            color: NexusColors.waxBright,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '¿QUIÉN ES EL ASESINO?',
                          style: NexusTokens.displayMedium.copyWith(fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: NexusColors.textMuted,
                      size: 20,
                    ),
                    onPressed:
                        _isProcessing ? null : () => Navigator.of(context).pop(null),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: NexusColors.parchmentBase,
                  borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
                  border: Border.all(color: NexusColors.parchmentShadow),
                ),
                child: Text(
                  'Has reconstruido las posiciones del plano. Basándote en la habitación donde se encontraba la víctima, señala al culpable.',
                  style: NexusTokens.bodyPrimary.copyWith(
                    color: NexusColors.inkCharcoal,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              AnimatedSize(
                duration: effectiveDuration(context, NexusTokens.animFast),
                curve: Curves.easeOutCubic,
                child: _errorMessage != null
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: NexusColors.waxDark,
                            borderRadius: BorderRadius.circular(
                              NexusTokens.radiusSm,
                            ),
                            border: Border.all(color: NexusColors.waxBright),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: NexusColors.waxBright,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: NexusTokens.bodySecondary.copyWith(
                                    color: NexusColors.textIvory,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),

              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: accusedCandidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final suspect = accusedCandidates[index];
                    final isSelected = _selectedSuspectId == suspect.id;

                    return InkWell(
                      onTap: _isProcessing
                          ? null
                          : () {
                              NexusAudioService.instance.playSfx(NexusSfx.select);
                              setState(() {
                                _selectedSuspectId = suspect.id;
                                _errorMessage = null;
                              });
                            },
                      borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                      child: AnimatedContainer(
                        duration: NexusTokens.animFast,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF35191C)
                              : NexusColors.deskCedar,
                          borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                          border: Border.all(
                            color: isSelected
                                ? NexusColors.waxBright
                                : NexusColors.deskBorder,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            SuspectAvatarWidget(
                              suspectId: suspect.id,
                              suspectName: suspect.name,
                              victimId: widget.caseData.victimId,
                              size: 42,
                              isSelected: isSelected,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                suspect.name,
                                style: NexusTokens.dossierTitle.copyWith(
                                  color: isSelected
                                      ? NexusColors.textIvory
                                      : NexusColors.textParchment,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.gavel_rounded,
                                color: NexusColors.waxBright,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),

              ElevatedButton(
                onPressed: (_selectedSuspectId == null || _isProcessing)
                    ? null
                    : () async {
                        setState(() {
                          _isProcessing = true;
                          _errorMessage = null;
                        });

                        try {
                          final result = await widget.onAccuse(_selectedSuspectId!);

                          if (!context.mounted) return;

                          if (result != null) {
                            NexusAudioService.instance.playSfx(NexusSfx.solved);
                            Navigator.of(context).pop(result);
                          } else {
                            NexusAudioService.instance.playSfx(NexusSfx.error);
                            setState(() {
                              _isProcessing = false;
                              _errorMessage =
                                  'Acusación incorrecta. Recuerda: el culpable estaba a solas en la misma habitación que la víctima.';
                            });
                          }
                        } catch (e, st) {
                          debugPrint('[KillerDeductionDialog.onAccuse] $e\n$st');
                          if (!context.mounted) return;
                          NexusAudioService.instance.playSfx(NexusSfx.error);
                          setState(() {
                            _isProcessing = false;
                            _errorMessage =
                                'No se pudo procesar la acusación. Inténtalo nuevamente.';
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: NexusColors.waxCrimson,
                  foregroundColor: NexusColors.textIvory,
                  disabledBackgroundColor: NexusColors.deskMahogany,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NexusTokens.radiusMd),
                    side: BorderSide(
                      color: _selectedSuspectId != null
                          ? NexusColors.brassBright
                          : NexusColors.deskBorder,
                    ),
                  ),
                ),
                child: _isProcessing
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: NexusColors.textIvory,
                        ),
                      )
                    : const Text(
                        'ACUSAR AL SOSPECHOSO',
                        style: TextStyle(
                          color: NexusColors.textIvory,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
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
