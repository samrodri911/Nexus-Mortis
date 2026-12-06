import 'dart:convert';

import 'package:nexus_mortis/game/puzzles/models/generated_case_metadata.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/models/cell_snapshot.dart';

/// Codec JSON puro (sin dependencias de Isar ni E/S) para [ActiveGameState].
///
/// Compartido entre la capa Isar nativa y la persistencia IndexedDB de Web para
/// garantizar exactamente el mismo formato de serialización v1/v2.
class ActiveGameJsonCodec {
  ActiveGameJsonCodec._();

  static Map<String, dynamic> encodeStatePayload(ActiveGameState domain) {
    final List<Map<String, dynamic>> cellsMapList = domain.cells.map((cell) {
      return {
        'row': cell.row,
        'col': cell.col,
        'candidateIds': cell.candidateIds,
        'confirmedSuspectId': cell.confirmedSuspectId,
        'eliminated': cell.eliminated,
        'autoEliminationSources': cell.autoEliminationSources,
      };
    }).toList();

    return <String, dynamic>{
      'v': 2,
      'cells': cellsMapList,
      'mistakes': domain.mistakes,
      'hintsUsed': domain.hintsUsed,
      'elapsedSeconds': domain.elapsedSeconds,
      'reviewedClueIds': domain.reviewedClueIds,
      'purchasedHints': domain.purchasedHints,
      if (domain.selectedSuspectId != null)
        'selectedSuspectId': domain.selectedSuspectId,
      if (domain.activeToolName != null) 'activeToolName': domain.activeToolName,
      if (domain.sessionStatusName != null)
        'sessionStatusName': domain.sessionStatusName,
    };
  }

  static ActiveGameState decodeStatePayload({
    required String caseId,
    required DateTime savedAt,
    required String stateJson,
    String? proceduralMetadataJson,
  }) {
    final dynamic decoded = jsonDecode(stateJson);

    List<dynamic> rawCells;
    int mistakes = 0;
    int hintsUsed = 0;
    int elapsedSeconds = 0;
    List<String> reviewedClueIds = const [];
    List<String> purchasedHints = const [];
    String? selectedSuspectId;
    String? activeToolName;
    String? sessionStatusName;

    if (decoded is List<dynamic>) {
      // Compatibilidad retroactiva con snapshots v1 (solo lista de celdas).
      rawCells = decoded;
    } else if (decoded is Map<String, dynamic>) {
      rawCells = (decoded['cells'] as List<dynamic>?) ?? const [];
      mistakes = (decoded['mistakes'] as num?)?.toInt() ?? 0;
      hintsUsed = (decoded['hintsUsed'] as num?)?.toInt() ?? 0;
      elapsedSeconds = (decoded['elapsedSeconds'] as num?)?.toInt() ?? 0;
      reviewedClueIds = decoded['reviewedClueIds'] is List
          ? List<String>.from(decoded['reviewedClueIds'] as Iterable<dynamic>)
          : const [];
      purchasedHints = decoded['purchasedHints'] is List
          ? List<String>.from(decoded['purchasedHints'] as Iterable<dynamic>)
          : const [];
      selectedSuspectId = decoded['selectedSuspectId'] as String?;
      activeToolName = decoded['activeToolName'] as String?;
      sessionStatusName = decoded['sessionStatusName'] as String?;
    } else {
      throw const FormatException('Formato desconocido en stateJson de partida activa');
    }

    final cells = rawCells.map((dynamic item) {
      final map = item as Map<String, dynamic>;
      return CellSnapshot(
        row: (map['row'] as num).toInt(),
        col: (map['col'] as num).toInt(),
        candidateIds: List<String>.from(map['candidateIds'] as Iterable<dynamic>),
        confirmedSuspectId: map['confirmedSuspectId'] as String?,
        eliminated: map['eliminated'] as bool? ?? false,
        autoEliminationSources: map['autoEliminationSources'] is List
            ? List<String>.from(map['autoEliminationSources'] as Iterable<dynamic>)
            : const [],
      );
    }).toList();

    GeneratedCaseMetadata? metadata;
    if (proceduralMetadataJson != null) {
      try {
        metadata = GeneratedCaseMetadata.fromJson(
          jsonDecode(proceduralMetadataJson) as Map<String, dynamic>,
        );
      } catch (_) {
        metadata = null;
      }
    }

    return ActiveGameState(
      caseId: caseId,
      cells: cells,
      savedAt: savedAt,
      proceduralMetadata: metadata,
      mistakes: mistakes < 0 ? 0 : mistakes,
      hintsUsed: hintsUsed < 0 ? 0 : hintsUsed,
      elapsedSeconds: elapsedSeconds < 0 ? 0 : elapsedSeconds,
      reviewedClueIds: reviewedClueIds,
      purchasedHints: purchasedHints,
      selectedSuspectId: selectedSuspectId,
      activeToolName: activeToolName,
      sessionStatusName: sessionStatusName,
    );
  }

  /// Serialización completa de documento para almacenes clave-valor (IndexedDB).
  static Map<String, dynamic> toJson(ActiveGameState domain) {
    return {
      'caseId': domain.caseId,
      'savedAt': domain.savedAt.toIso8601String(),
      'stateJson': jsonEncode(encodeStatePayload(domain)),
      if (domain.proceduralMetadata != null)
        'proceduralMetadataJson': jsonEncode(domain.proceduralMetadata!.toJson()),
    };
  }

  static ActiveGameState fromJson(Map<String, dynamic> json) {
    final caseId = json['caseId'] as String;
    final savedAt = DateTime.parse(json['savedAt'] as String);
    final stateJson = json['stateJson'] as String;
    final metadataJson = json['proceduralMetadataJson'] as String?;

    return decodeStatePayload(
      caseId: caseId,
      savedAt: savedAt,
      stateJson: stateJson,
      proceduralMetadataJson: metadataJson,
    );
  }
}
