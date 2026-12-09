import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nexus_mortis/core/services/nexus_audio_service.dart';
import 'package:nexus_mortis/core/services/nexus_settings_service.dart';
import 'package:nexus_mortis/core/theme/nexus_colors.dart';
import 'package:nexus_mortis/core/theme/nexus_tokens.dart';
import 'package:nexus_mortis/core/utils/motion_utils.dart';
import 'package:nexus_mortis/core/widgets/archival_widgets.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';

/// Expediente desplegable de declaraciones de sospechosos, pista de víctima y reglas de escenario.
///
/// Características:
/// - Numeración editorial de evidencias (#01, #02...).
/// - Retrato en miniatura de cada implicado junto a su declaración.
/// - Resaltado automático de la declaración del sospechoso seleccionado actualmente.
/// - Posibilidad de marcar pistas como revisadas/verificadas visualmente sin alterar la lógica.
class CluePanel extends StatefulWidget {
  const CluePanel({
    super.key,
    required this.controller,
    this.caseData,
    this.reviewedCluesListenable,
    this.onToggleClueReviewed,
    this.isExpanded,
    this.onExpandedChanged,
    this.maxExpandedHeightOverride,
  });

  final BoardController controller;
  final CaseData? caseData;
  final ValueListenable<Set<String>>? reviewedCluesListenable;
  final ValueChanged<String>? onToggleClueReviewed;
  final bool? isExpanded;
  final ValueChanged<bool>? onExpandedChanged;
  final double? maxExpandedHeightOverride;

  @override
  State<CluePanel> createState() => _CluePanelState();
}

class _CluePanelState extends State<CluePanel> {
  bool _localExpanded = false;
  bool _showDescription = false;
  final Set<String> _localReviewedClueIds = {};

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

  Set<String> get _reviewedClueIds =>
      widget.reviewedCluesListenable?.value ?? _localReviewedClueIds;

  void _toggleReviewed(String id) {
    NexusAudioService.instance.playSfx(NexusSfx.select);
    final callback = widget.onToggleClueReviewed;
    if (callback != null) {
      callback(id);
      setState(() {});
      return;
    }
    setState(() {
      if (_localReviewedClueIds.contains(id)) {
        _localReviewedClueIds.remove(id);
      } else {
        _localReviewedClueIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final caseData = widget.caseData;
    final clues = widget.controller.clues;

    final globalRulesCount = caseData?.globalRules.length ?? 0;
    final totalClues = globalRulesCount + clues.length;
    final countLabel = totalClues == 1 ? '1 disponible' : '$totalClues disponibles';

    final expanded = _isExpanded;
    final screenH = MediaQuery.sizeOf(context).height;
    final defaultExpandedH = (screenH * 0.34).clamp(185.0, 260.0);
    final maxExpandedH = widget.maxExpandedHeightOverride ?? defaultExpandedH;
    final currentHeight = expanded ? maxExpandedH : 46.0;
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
          top: BorderSide(
            color: expanded ? NexusColors.brassPrimary : NexusColors.deskBorder,
            width: 1.5,
          ),
        ),
        boxShadow: expanded
            ? [
                const BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 12,
                  offset: Offset(0, -4),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cabecera táctil desacoplada del botón auxiliar "Ver Caso"
          Container(
            height: 44,
            color: expanded ? NexusColors.deskCedar : NexusColors.deskWalnut,
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        NexusAudioService.instance.playSfx(NexusSfx.paper);
                        _setExpanded(!expanded);
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.only(left: 14, right: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              color: NexusColors.brassBright,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'PISTAS',
                              style: NexusTokens.hudLabel,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: NexusColors.deskAbyss,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: NexusColors.brassBurnished,
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  countLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: NexusColors.brassBright,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (expanded &&
                    caseData != null &&
                    caseData.description.isNotEmpty)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        NexusAudioService.instance.playSfx(NexusSfx.paper);
                        setState(() {
                          _showDescription = !_showDescription;
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 40,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _showDescription
                                    ? Icons.visibility_off_outlined
                                    : Icons.menu_book_rounded,
                                color: NexusColors.brassPrimary,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _showDescription ? 'Ocultar Caso' : 'Ver Caso',
                                style: const TextStyle(
                                  color: NexusColors.brassPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      NexusAudioService.instance.playSfx(NexusSfx.paper);
                      _setExpanded(!expanded);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10, left: 6),
                        child: AnimatedRotation(
                          turns: expanded ? 0.5 : 0.0,
                          duration: fastDuration,
                          child: const Icon(
                            Icons.keyboard_arrow_up_rounded,
                            color: NexusColors.brassBright,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Lista desplegable de declaraciones y reglas
          if (expanded)
            Expanded(
              child: ValueListenableBuilder<NexusSettings>(
                valueListenable: NexusSettingsService.instance.notifier,
                builder: (context, settings, _) {
                  final highlightKeywords = settings.highlightClueKeywords;
                  final suspectTokens = <String>{
                    'víctima',
                    'asesino',
                    'culpable',
                    if (caseData != null)
                      for (final s in caseData.suspects) s.name,
                  };
                  final placeTokens = <String>{
                    if (caseData != null) ...[
                      for (final z in caseData.zones)
                        if (z.name != null && z.name!.trim().isNotEmpty) z.name!,
                      for (final po in caseData.placedObjects) po.object.name,
                    ],
                  };

                  return ValueListenableBuilder<int>(
                    valueListenable: widget.controller.version,
                    builder: (context, _, _) {
                      final activeSuspectId =
                          widget.controller.selectedSuspect?.id;

                      if (clues.isEmpty &&
                          (caseData == null || caseData.globalRules.isEmpty)) {
                        return const Center(
                          child: Text(
                            'No hay tarjetas de pistas disponibles.',
                            style: NexusTokens.bodySecondary,
                          ),
                        );
                      }

                      return ListView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        children: [
                          AnimatedSize(
                            duration: fastDuration,
                            curve: Curves.easeOutCubic,
                            child: (_showDescription && caseData != null)
                                ? Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    margin: const EdgeInsets.only(bottom: 7),
                                    decoration: BoxDecoration(
                                      color: NexusColors.parchmentBase,
                                      borderRadius: BorderRadius.circular(
                                          NexusTokens.radiusSm),
                                      border: Border.all(
                                          color: NexusColors.parchmentShadow),
                                    ),
                                    child: Text(
                                      caseData.description,
                                      style: NexusTokens.bodyPrimary.copyWith(
                                        color: NexusColors.inkCharcoal,
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  )
                                : const SizedBox(width: double.infinity),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text(
                              'Toca cualquier regla o declaración para tacharla como revisada.',
                              style: NexusTokens.bodySecondary.copyWith(
                                fontSize: 10.5,
                                color: NexusColors.textMuted,
                              ),
                            ),
                          ),

                          if (caseData != null &&
                              caseData.globalRules.isNotEmpty)
                            ...caseData.globalRules.asMap().entries.map((entry) {
                              final rule = entry.value;
                              final ruleKey = 'rule_${rule.id}';
                              final isReviewed =
                                  _reviewedClueIds.contains(ruleKey);
                              final ruleStyle = NexusTokens.clueTestimony
                                  .copyWith(
                                color: isReviewed
                                    ? NexusColors.textMuted
                                    : NexusColors.textIvory,
                                decoration: isReviewed
                                    ? TextDecoration.lineThrough
                                    : null,
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _toggleReviewed(ruleKey),
                                    borderRadius: BorderRadius.circular(
                                      NexusTokens.radiusSm,
                                    ),
                                    child: AnimatedContainer(
                                      duration: fastDuration,
                                      constraints: const BoxConstraints(
                                        minHeight: 44,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isReviewed
                                            ? NexusColors.deskMahogany
                                            : const Color(0xFF17272B),
                                        borderRadius: BorderRadius.circular(
                                            NexusTokens.radiusSm),
                                        border: Border.all(
                                          color: isReviewed
                                              ? NexusColors.deskBorder
                                              : NexusColors.tealRule,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: NexusColors.tealRule
                                                .withAlpha(55),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                              color: NexusColors.tealBright
                                                  .withAlpha(180),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.gavel_rounded,
                                                color: NexusColors.tealBright,
                                                size: 11,
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                'PISTA GENERAL',
                                                style: TextStyle(
                                                  color: NexusColors.tealBright,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 9.5,
                                                  letterSpacing: 0.8,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text.rich(
                                            buildClueKeywordSpan(
                                              rule.text,
                                              baseStyle: ruleStyle,
                                              enabled: highlightKeywords &&
                                                  !isReviewed,
                                              suspectTokens: suspectTokens,
                                              placeTokens: placeTokens,
                                            ),
                                          ),
                                        ),
                                        if (isReviewed)
                                          const Padding(
                                            padding: EdgeInsets.only(
                                                left: 6, top: 2),
                                            child: Icon(
                                              Icons
                                                  .check_circle_outline_rounded,
                                              size: 14,
                                              color: NexusColors.emeraldBright,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                            }),

                          ...clues.asMap().entries.map((entry) {
                            final idx = entry.key + 1;
                            final clue = entry.value;
                            final suspectName =
                                _resolveSuspectName(clue.suspectId, caseData);
                            final isHighlighted = activeSuspectId != null &&
                                activeSuspectId == clue.suspectId;
                            final isReviewed =
                                _reviewedClueIds.contains(clue.id);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _SuspectClueCardWidget(
                                indexNumber: idx,
                                clue: clue,
                                suspectName: suspectName,
                                victimId: caseData?.victimId,
                                isHighlighted: isHighlighted,
                                isReviewed: isReviewed,
                                highlightKeywords: highlightKeywords,
                                suspectTokens: suspectTokens,
                                placeTokens: placeTokens,
                                onTap: () => _toggleReviewed(clue.id),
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
    );
  }

  String _resolveSuspectName(String suspectId, CaseData? caseData) {
    if (suspectId == 'victim' || suspectId == caseData?.victimId) {
      return 'VÍCTIMA';
    }
    if (caseData != null) {
      for (final s in caseData.suspects) {
        if (s.id == suspectId) return s.name.toUpperCase();
      }
    }
    return suspectId.toUpperCase();
  }
}

class _SuspectClueCardWidget extends StatelessWidget {
  const _SuspectClueCardWidget({
    required this.indexNumber,
    required this.clue,
    required this.suspectName,
    required this.victimId,
    required this.isHighlighted,
    required this.isReviewed,
    required this.highlightKeywords,
    required this.suspectTokens,
    required this.placeTokens,
    required this.onTap,
  });

  final int indexNumber;
  final SpatialClueData clue;
  final String suspectName;
  final String? victimId;
  final bool isHighlighted;
  final bool isReviewed;
  final bool highlightKeywords;
  final Set<String> suspectTokens;
  final Set<String> placeTokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isVictim = clue.isVictimCard || suspectName == 'VÍCTIMA';
    final profile = SuspectVisualProfile.resolve(
      clue.suspectId,
      suspectName,
      victimId: victimId,
    );

    final bgColor = isReviewed
        ? NexusColors.deskMahogany
        : isVictim
            ? const Color(0xFF281315)
            : isHighlighted
                ? Color.lerp(NexusColors.deskCedar, profile.accentColor, 0.20)!
                : NexusColors.deskCedar.withAlpha(195);

    final borderColor = isReviewed
        ? NexusColors.deskBorder
        : isHighlighted
            ? NexusColors.brassBright
            : isVictim
                ? NexusColors.waxCrimson
                : profile.accentColor.withAlpha(135);

    final animFast = effectiveDuration(context, NexusTokens.animFast);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
        child: AnimatedContainer(
          duration: animFast,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(NexusTokens.radiusSm),
            border: Border.all(
              color: borderColor,
              width: isHighlighted ? 1.4 : 1.0,
            ),
          ),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SuspectAvatarWidget(
              suspectId: clue.suspectId,
              suspectName: suspectName,
              victimId: victimId,
              size: 28,
              isSelected: isHighlighted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${indexNumber.toString().padLeft(2, '0')}',
                        style: NexusTokens.archivalCode.copyWith(
                          fontSize: 9.5,
                          color: NexusColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: profile.accentColor.withAlpha(42),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: profile.accentColor.withAlpha(180),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          suspectName,
                          style: TextStyle(
                            color: isVictim
                                ? const Color(0xFFFFA4A4)
                                : NexusColors.textIvory,
                            fontWeight: FontWeight.w800,
                            fontSize: 9.5,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (isReviewed)
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 13,
                          color: NexusColors.emeraldBright,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    buildClueKeywordSpan(
                      clue.text,
                      baseStyle: NexusTokens.clueTestimony.copyWith(
                        color: isReviewed
                            ? NexusColors.textMuted
                            : isVictim
                                ? const Color(0xFFFFD8D8)
                                : NexusColors.textIvory,
                        fontStyle: isVictim ? FontStyle.italic : FontStyle.normal,
                        decoration: isReviewed ? TextDecoration.lineThrough : null,
                      ),
                      enabled: highlightKeywords && !isReviewed,
                      suspectTokens: suspectTokens,
                      placeTokens: placeTokens,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

const List<String> _spatialTerms = [
  'misma fila',
  'misma columna',
  'misma habitación',
  'otra fila',
  'otra columna',
  'no está',
  'al lado de',
  'al lado',
  'junto a',
  'junto al',
  'norte',
  'sur',
  'este',
  'oeste',
  'esquina',
  'borde',
  'estancia',
  'habitación',
];

/// Construye un [TextSpan] con énfasis cromático sobre nombres de implicados,
/// ubicaciones/muebles y operadores espaciales cuando [enabled] es verdadero.
@visibleForTesting
TextSpan buildClueKeywordSpan(
  String text, {
  required TextStyle baseStyle,
  required bool enabled,
  Set<String> suspectTokens = const {},
  Set<String> placeTokens = const {},
}) {
  if (!enabled || text.isEmpty) {
    return TextSpan(text: text, style: baseStyle);
  }

  final lowerSuspects = {
    for (final s in suspectTokens)
      if (s.trim().isNotEmpty) s.trim().toLowerCase(),
  };
  final lowerPlaces = {
    for (final p in placeTokens)
      if (p.trim().isNotEmpty) p.trim().toLowerCase(),
  };
  final lowerSpatial = _spatialTerms.toSet();

  final allTokens = <String>{
    ...lowerSuspects,
    ...lowerPlaces,
    ...lowerSpatial,
  }.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  if (allTokens.isEmpty) {
    return TextSpan(text: text, style: baseStyle);
  }

  final pattern = RegExp(
    '(?<![\\p{L}\\p{N}_])(${allTokens.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}_])',
    caseSensitive: false,
    unicode: true,
  );

  final spans = <InlineSpan>[];
  int cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final token = match.group(0)!;
    final norm = token.toLowerCase();
    final Color accent;
    final FontWeight weight;
    if (lowerSuspects.contains(norm)) {
      accent = NexusColors.brassBright;
      weight = FontWeight.w700;
    } else if (lowerPlaces.contains(norm)) {
      accent = NexusColors.tealBright;
      weight = FontWeight.w700;
    } else {
      accent = const Color(0xFFE6C27A);
      weight = FontWeight.w600;
    }
    spans.add(
      TextSpan(
        text: token,
        style: baseStyle.copyWith(color: accent, fontWeight: weight),
      ),
    );
    cursor = match.end;
  }

  if (spans.isEmpty) {
    return TextSpan(text: text, style: baseStyle);
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }
  return TextSpan(style: baseStyle, children: spans);
}
