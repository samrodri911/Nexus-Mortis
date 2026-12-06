import 'package:nexus_mortis/game/puzzles/models/generated_case_metadata.dart';
import 'package:nexus_mortis/game/save_state/models/cell_snapshot.dart';

/// Snapshot inmutable del estado completo de una partida en curso.
class ActiveGameState {
  const ActiveGameState({
    required this.caseId,
    required this.cells,
    required this.savedAt,
    this.proceduralMetadata,
    this.mistakes = 0,
    this.hintsUsed = 0,
    this.elapsedSeconds = 0,
    this.reviewedClueIds = const [],
    this.purchasedHints = const [],
    this.selectedSuspectId,
    this.activeToolName,
    this.sessionStatusName,
  });

  final String caseId;
  final List<CellSnapshot> cells;
  final DateTime savedAt;
  final GeneratedCaseMetadata? proceduralMetadata;
  final int mistakes;
  final int hintsUsed;
  final int elapsedSeconds;
  final List<String> reviewedClueIds;
  final List<String> purchasedHints;
  final String? selectedSuspectId;
  final String? activeToolName;
  final String? sessionStatusName;

  ActiveGameState copyWith({
    String? caseId,
    List<CellSnapshot>? cells,
    DateTime? savedAt,
    GeneratedCaseMetadata? proceduralMetadata,
    int? mistakes,
    int? hintsUsed,
    int? elapsedSeconds,
    List<String>? reviewedClueIds,
    List<String>? purchasedHints,
    String? selectedSuspectId,
    String? activeToolName,
    String? sessionStatusName,
  }) {
    return ActiveGameState(
      caseId: caseId ?? this.caseId,
      cells: cells ?? this.cells,
      savedAt: savedAt ?? this.savedAt,
      proceduralMetadata: proceduralMetadata ?? this.proceduralMetadata,
      mistakes: mistakes ?? this.mistakes,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      reviewedClueIds: reviewedClueIds ?? this.reviewedClueIds,
      purchasedHints: purchasedHints ?? this.purchasedHints,
      selectedSuspectId: selectedSuspectId ?? this.selectedSuspectId,
      activeToolName: activeToolName ?? this.activeToolName,
      sessionStatusName: sessionStatusName ?? this.sessionStatusName,
    );
  }
}
