import 'package:flutter/foundation.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/cell_data.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/suspect_data.dart';
import 'package:nexus_mortis/game/player/models/player_assignment.dart';
import 'package:nexus_mortis/game/player/models/player_board_state.dart';
import 'package:nexus_mortis/game/puzzles/models/board_rule_data.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/puzzles/models/placed_object_data.dart';
import 'package:nexus_mortis/game/save_state/models/active_game_state.dart';
import 'package:nexus_mortis/game/save_state/models/cell_snapshot.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_data.dart';
import 'package:nexus_mortis/game/puzzles/models/zone_theme.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';

/// Controla el estado lógico del tablero.
///
/// Responsabilidades:
/// - Mantener la grilla de [CellData] y construirla a partir de un [CaseData].
/// - Gestionar el sospechoso seleccionado y la herramienta activa.
/// - Aplicar marcas según las reglas.
/// - Gestionar confirmaciones y Auto-X.
///
/// NO conoce ni utiliza [SolutionData] para garantizar que el estado del
/// jugador esté aislado de la verdad del puzzle.
class BoardController {
  BoardController({
    required this.cells,
    required this.suspects,
    required this.clues,
    required this.placedObjects,
    required this.zones,
    this.zoneTheme,
    this.globalRules = const [],
  });

  /// Construye el controlador extrayendo solo lo necesario del [CaseData].
  factory BoardController.fromCase(CaseData caseData) {
    final cells = List.generate(
      caseData.boardRows,
      (r) => List.generate(caseData.boardColumns, (c) {
        return CellData(row: r, col: c, type: CellType.free);
      }),
    );

    // Posicionar objetos físicos que bloquean celdas
    for (final placed in caseData.placedObjects) {
      final pos = placed.position;
      if (pos.row >= 0 &&
          pos.row < caseData.boardRows &&
          pos.col >= 0 &&
          pos.col < caseData.boardColumns) {
        cells[pos.row][pos.col] = CellData(
          row: pos.row,
          col: pos.col,
          type: CellType.blocked,
          objectId: placed.object.id,
        );
      }
    }

    return BoardController(
      cells: cells,
      suspects: caseData.suspects,
      clues: caseData.clues,
      placedObjects: caseData.placedObjects,
      zones: caseData.zones,
      zoneTheme: caseData.zoneTheme,
      globalRules: caseData.globalRules,
    );
  }

  /// Construye el controlador reconstruyendo su estado interno a partir de un snapshot de guardado.
  factory BoardController.fromSaveState(CaseData caseData, ActiveGameState saveState) {
    final controller = BoardController.fromCase(caseData);

    final expectedCount = caseData.boardRows * caseData.boardColumns;
    if (saveState.cells.length == expectedCount) {
      final validSuspectIds = controller.suspects.map((s) => s.id).toSet();

      for (int r = 0; r < controller.cells.length; r++) {
        for (int c = 0; c < controller.cells[r].length; c++) {
          final cell = controller.cells[r][c];
          if (cell.isBlocked) continue;

          final snapshot = saveState.cells[r * caseData.boardColumns + c];

          cell.candidateSuspectIds.addAll(
            snapshot.candidateIds.where(validSuspectIds.contains),
          );
          if (snapshot.confirmedSuspectId != null &&
              validSuspectIds.contains(snapshot.confirmedSuspectId)) {
            cell.confirmedSuspectId = snapshot.confirmedSuspectId;
            controller._confirmedAssignments[snapshot.confirmedSuspectId!] =
                CellPosition(r, c);
          }
          cell.annotation =
              snapshot.eliminated ? CellAnnotation.eliminated : CellAnnotation.none;
          cell.autoEliminationSources.addAll(
            snapshot.autoEliminationSources.where(validSuspectIds.contains),
          );
        }
      }
    }

    if (saveState.selectedSuspectId != null) {
      for (final suspect in controller.suspects) {
        if (suspect.id == saveState.selectedSuspectId) {
          controller.selectedSuspect = suspect;
          break;
        }
      }
    }

    if (saveState.activeToolName != null) {
      for (final tool in ToolMode.values) {
        if (tool.name == saveState.activeToolName) {
          controller.activeTool = tool;
          break;
        }
      }
    }

    return controller;
  }

  final List<List<CellData>> cells;
  final List<SuspectData> suspects;
  final List<SpatialClueData> clues;
  final List<PlacedObjectData> placedObjects;
  final List<ZoneData> zones;
  final ZoneTheme? zoneTheme;
  final List<BoardRuleData> globalRules;

  /// True si el caso contiene una regla global vinculada a presencia/ausencia de objetos en la escena.
  bool get hasObjectPresenceRule => globalRules.any(
        (r) =>
            r.type == BoardRuleType.crimeSceneHasNoObject ||
            r.type == BoardRuleType.crimeSceneHasObject,
      );

  SuspectData? selectedSuspect;
  ToolMode activeTool = ToolMode.candidate;

  /// Callback invocado cuando ocurre un error explícito de deducción.
  VoidCallback? onMistakeOccurred;

  /// Callback invocado cuando el jugador intenta marcar un candidato sin sospechoso seleccionado.
  VoidCallback? onCandidateRequiresSuspect;

  bool _isDisposed = false;

  /// Versión de estado. Cada mutación incrementa este valor.
  /// Los widgets de Flutter pueden usar [ValueListenableBuilder] para
  /// reconstruirse automáticamente cuando el tablero cambia.
  final ValueNotifier<int> version = ValueNotifier(0);

  /// Libera los recursos asociados al controlador al cerrar la partida.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    onMistakeOccurred = null;
    onCandidateRequiresSuspect = null;
    version.dispose();
  }

  /// Fuente de verdad de las confirmaciones activas (ID sospechoso → posición).
  /// Las celdas derivan su [CellData.confirmedSuspectId] de este mapa.
  final Map<String, CellPosition> _confirmedAssignments = {};

  /// Candidatos de otros sospechosos ocultados temporalmente al generarse un Auto-X,
  /// para restaurarlos limpiamente si el sello se levanta.
  final Map<String, Map<CellPosition, Set<String>>> _stashedByAutoSource = {};

  static const int _maxUndoDepth = 40;
  final List<_BoardUndoSnapshot> _undoStack = [];

  /// Indica si hay acciones en el historial que pueden deshacerse.
  bool get canUndo => _undoStack.isNotEmpty;

  /// Indica si existe al menos una marca o confirmación del jugador en el tablero.
  bool get hasAnyMarks {
    if (_confirmedAssignments.isNotEmpty) return true;
    for (final row in cells) {
      for (final cell in row) {
        if (cell.isBlocked) continue;
        if (cell.annotation != CellAnnotation.none ||
            cell.candidateSuspectIds.isNotEmpty) {
          return true;
        }
      }
    }
    return false;
  }

  /// Cantidad de marcas manuales o confirmaciones activas (para diálogo de limpieza).
  int get manualMarkCount {
    int count = _confirmedAssignments.length;
    for (final row in cells) {
      for (final cell in row) {
        if (cell.isBlocked) continue;
        if (cell.annotation != CellAnnotation.none) count++;
        count += cell.candidateSuspectIds.length;
      }
    }
    return count;
  }

  void _pushUndoSnapshot() {
    final gridCopy = [
      for (final row in cells)
        [
          for (final cell in row)
            _CellUndoState(
              annotation: cell.annotation,
              candidates: Set<String>.from(cell.candidateSuspectIds),
              confirmedSuspectId: cell.confirmedSuspectId,
              autoSources: Set<String>.from(cell.autoEliminationSources),
            ),
        ],
    ];
    final stashCopy = <String, Map<CellPosition, Set<String>>>{};
    for (final entry in _stashedByAutoSource.entries) {
      stashCopy[entry.key] = {
        for (final cellEntry in entry.value.entries)
          cellEntry.key: Set<String>.from(cellEntry.value),
      };
    }

    _undoStack.add(
      _BoardUndoSnapshot(
        confirmedAssignments: Map<String, CellPosition>.from(_confirmedAssignments),
        stashedByAutoSource: stashCopy,
        grid: gridCopy,
      ),
    );
    if (_undoStack.length > _maxUndoDepth) {
      _undoStack.removeAt(0);
    }
  }

  /// Revierte la última mutación de marcas/confirmación sobre el tablero.
  bool undo() {
    if (_undoStack.isEmpty) return false;
    final snap = _undoStack.removeLast();

    _confirmedAssignments
      ..clear()
      ..addAll(snap.confirmedAssignments);

    _stashedByAutoSource
      ..clear()
      ..addAll(snap.stashedByAutoSource);

    for (int r = 0; r < cells.length; r++) {
      for (int c = 0; c < cells[r].length; c++) {
        final cell = cells[r][c];
        if (cell.isBlocked) continue;
        final saved = snap.grid[r][c];
        cell.annotation = saved.annotation;
        cell.confirmedSuspectId = saved.confirmedSuspectId;
        cell.candidateSuspectIds
          ..clear()
          ..addAll(saved.candidates);
        cell.autoEliminationSources
          ..clear()
          ..addAll(saved.autoSources);
      }
    }

    _notifyChanged();
    return true;
  }

  /// Limpia todas las marcas manuales, Auto-X y confirmaciones (reversible vía [undo]).
  bool clearAllMarks() {
    if (!hasAnyMarks) return false;
    _pushUndoSnapshot();

    _confirmedAssignments.clear();
    _stashedByAutoSource.clear();
    for (final row in cells) {
      for (final cell in row) {
        if (cell.isBlocked) continue;
        cell.annotation = CellAnnotation.none;
        cell.confirmedSuspectId = null;
        cell.candidateSuspectIds.clear();
        cell.autoEliminationSources.clear();
      }
    }
    _notifyChanged();
    return true;
  }

  // ─── Notificación ─────────────────────────────────────────────────────────

  void _notifyChanged() => version.value++;

  // ─── Selección y herramienta ──────────────────────────────────────────────

  void selectSuspect(SuspectData? suspect) {
    selectedSuspect = suspect;
    _notifyChanged();
  }

  void setToolMode(ToolMode mode) {
    activeTool = mode;
    _notifyChanged();
  }

  // ─── Utilidades ───────────────────────────────────────────────────────────

  /// Retorna el nombre canónico en español de un objeto a partir de su ID.
  String? getObjectLabel(String objectId) {
    for (final placed in placedObjects) {
      if (placed.object.id == objectId) {
        return FurnitureType.fromLogicalId(objectId)?.spanishName ??
            placed.object.name;
      }
    }
    return FurnitureType.tryParse(objectId)?.spanishName;
  }

  /// Una celda está bloqueada (dura) si tiene un objeto físico o una
  /// confirmación activa. Las Auto-X son visuales y NO bloquean.
  bool isCellLocked(int row, int col) {
    final cell = cells[row][col];
    return cell.isBlocked || cell.confirmedSuspectId != null;
  }

  /// Devuelve true si todos los implicados (sospechosos y víctima) tienen posición confirmada.
  bool get areAllSuspectsConfirmed =>
      _confirmedAssignments.length == suspects.length;

  /// Devuelve true si el sospechoso tiene una posición confirmada.
  bool isSuspectConfirmed(String suspectId) =>
      _confirmedAssignments.containsKey(suspectId);

  /// Devuelve la posición confirmada del sospechoso, o null si no existe.
  CellPosition? getConfirmedPosition(String suspectId) =>
      _confirmedAssignments[suspectId];

  // ─── Marcas ───────────────────────────────────────────────────────────────

  bool toggleMark(int row, int col) {
    // Bloqueo duro: objetos y celdas confirmadas.
    if (isCellLocked(row, col)) return false;

    final cell = cells[row][col];

    if (activeTool == ToolMode.eliminated) {
      _pushUndoSnapshot();
      // Modo X: anotación global de la celda.
      if (cell.annotation == CellAnnotation.eliminated) {
        cell.annotation = CellAnnotation.none;
      } else {
        cell.annotation = CellAnnotation.eliminated;
        // Regla: poner X elimina todos los candidatos manuales.
        cell.candidateSuspectIds.clear();
      }
      _notifyChanged();
      return true;
    } else if (activeTool == ToolMode.candidate) {
      // Modo Posible: requiere un sospechoso seleccionado.
      if (selectedSuspect == null) {
        onCandidateRequiresSuspect?.call();
        return false;
      }

      // Regla: si la celda tiene X manual, no se pueden agregar candidatos.
      if (cell.annotation == CellAnnotation.eliminated) return false;

      _pushUndoSnapshot();
      final id = selectedSuspect!.id;
      if (cell.candidateSuspectIds.contains(id)) {
        cell.candidateSuspectIds.remove(id);
      } else {
        cell.candidateSuspectIds.add(id);
      }
      _notifyChanged();
      return true;
    }

    return false;
  }

  // ─── Confirmation System ──────────────────────────────────────────────────

  /// Devuelve todas las posiciones candidatas de un sospechoso en la grilla.
  List<CellPosition> _getCandidatesFor(String suspectId) {
    final result = <CellPosition>[];
    for (int r = 0; r < cells.length; r++) {
      for (int c = 0; c < cells[r].length; c++) {
        if (cells[r][c].candidateSuspectIds.contains(suspectId)) {
          result.add(CellPosition(r, c));
        }
      }
    }
    return result;
  }

  /// Devuelve true si el sospechoso seleccionado puede ser confirmado.
  bool canConfirmSelectedSuspect() {
    if (selectedSuspect == null) return false;

    // Regla: no se puede confirmar si ya está confirmado.
    if (isSuspectConfirmed(selectedSuspect!.id)) return false;

    // Regla: exactamente 1 candidato activo.
    final candidates = _getCandidatesFor(selectedSuspect!.id);
    if (candidates.length != 1) return false;

    // Regla: la celda objetivo no está confirmada por otro sospechoso.
    final target = candidates.first;
    if (cells[target.row][target.col].confirmedSuspectId != null) return false;

    return true;
  }

  /// Confirma la posición del sospechoso seleccionado.
  /// Aplica Auto-X en la fila y columna y elimina candidatos duplicados.
  /// Retorna true si la confirmación fue exitosa.
  bool confirmSelectedSuspect() {
    if (!canConfirmSelectedSuspect()) return false;

    _pushUndoSnapshot();

    final suspect = selectedSuspect!;
    final target = _getCandidatesFor(suspect.id).first;
    final targetCell = cells[target.row][target.col];

    // 1. Registrar en la fuente de verdad.
    _confirmedAssignments[suspect.id] = target;

    // 2. Sincronizar la caché de la celda.
    targetCell.confirmedSuspectId = suspect.id;

    // 3. El candidato de la celda confirmada ya no es necesario.
    targetCell.candidateSuspectIds.remove(suspect.id);

    // 4. Limpiar todos los demás candidatos del sospechoso en la grilla.
    for (int r = 0; r < cells.length; r++) {
      for (int c = 0; c < cells[r].length; c++) {
        if (r == target.row && c == target.col) continue;
        cells[r][c].candidateSuspectIds.remove(suspect.id);
      }
    }

    // 5. Aplicar Auto-X en fila y columna (preservando candidatos ocultos de otros sospechosos).
    _applyAutoX(suspect.id, target);

    // ─── EXTENSION POINT: Statistics ───────────────────────────────────────
    _onConfirmationEvent(suspectId: suspect.id, position: target);
    // ───────────────────────────────────────────────────────────────────────

    _notifyChanged();
    return true;
  }

  /// Revierte la confirmación de un sospechoso.
  /// Restaura la celda, elimina las Auto-X generadas y devuelve candidatos previos si aplica.
  void unconfirmSuspect(String suspectId) {
    final pos = _confirmedAssignments[suspectId];
    if (pos == null) return;

    _pushUndoSnapshot();

    final cell = cells[pos.row][pos.col];

    // 1. Eliminar de la fuente de verdad.
    _confirmedAssignments.remove(suspectId);

    // 2. Limpiar la caché de la celda y restaurar como candidato.
    cell.confirmedSuspectId = null;
    cell.candidateSuspectIds.add(suspectId);

    // 3. Revertir Auto-X de la fila y columna generadas por este sospechoso.
    _removeAutoX(suspectId, pos);

    // ─── EXTENSION POINT: Statistics ───────────────────────────────────────
    _onConfirmationEvent(suspectId: suspectId, position: null);
    // ───────────────────────────────────────────────────────────────────────

    _notifyChanged();
  }

  /// Aplica Auto-X en la fila y columna de [pos] en nombre de [suspectId].
  void _applyAutoX(String suspectId, CellPosition pos) {
    final stashed = _stashedByAutoSource.putIfAbsent(suspectId, () => {});
    for (int c = 0; c < cells[pos.row].length; c++) {
      if (c == pos.col) continue;
      _addAutoSource(pos.row, c, suspectId, stashed);
    }
    for (int r = 0; r < cells.length; r++) {
      if (r == pos.row) continue;
      _addAutoSource(r, pos.col, suspectId, stashed);
    }
    if (stashed.isEmpty) {
      _stashedByAutoSource.remove(suspectId);
    }
  }

  /// Elimina la Auto-X de [suspectId] en la fila y columna de [pos] y restaura candidatos ocultos.
  void _removeAutoX(String suspectId, CellPosition pos) {
    for (int c = 0; c < cells[pos.row].length; c++) {
      cells[pos.row][c].autoEliminationSources.remove(suspectId);
    }
    for (int r = 0; r < cells.length; r++) {
      cells[r][pos.col].autoEliminationSources.remove(suspectId);
    }

    final stashed = _stashedByAutoSource.remove(suspectId);
    if (stashed != null) {
      for (final entry in stashed.entries) {
        final p = entry.key;
        final c = cells[p.row][p.col];
        if (!c.isBlocked &&
            c.confirmedSuspectId == null &&
            c.annotation != CellAnnotation.eliminated &&
            c.autoEliminationSources.isEmpty) {
          for (final id in entry.value) {
            if (!isSuspectConfirmed(id)) {
              c.candidateSuspectIds.add(id);
            }
          }
        }
      }
    }
  }

  /// Agrega [suspectId] a las fuentes de Auto-X de la celda (r, c),
  /// respetando las reglas: no sobreescribir objetos ni celdas confirmadas.
  void _addAutoSource(
    int r,
    int c,
    String suspectId,
    Map<CellPosition, Set<String>> stashed,
  ) {
    final cell = cells[r][c];
    // No marcar sobre objetos físicos ni celdas ya confirmadas.
    if (cell.isBlocked || cell.confirmedSuspectId != null) return;
    cell.autoEliminationSources.add(suspectId);
    if (cell.candidateSuspectIds.isNotEmpty) {
      stashed[CellPosition(r, c)] = Set<String>.from(cell.candidateSuspectIds);
      cell.candidateSuspectIds.clear();
    }
  }

  // ─── EXTENSION POINT: Statistics ──────────────────────────────────────────
  void _onConfirmationEvent({
    required String suspectId,
    required CellPosition? position, // null = desconfirmación
  }) {
    // Desconfirmar un sello en la mesa de trabajo es una acción reversible del jugador
    // y no penaliza estrellas ni errores de envío.
  }
  // ──────────────────────────────────────────────────────────────────────────

  // ─── Exportar estado ──────────────────────────────────────────────────────

  /// Extrae una fotografía del estado lógico actual del jugador
  /// para ser inyectada en el Validation System.
  ///
  /// Cuando [onlyConfirmed] es `true`, únicamente exporta las posiciones
  /// confirmadas explícitamente por el jugador (ignorando marcas tentativas).
  PlayerBoardState exportPlayerState({bool onlyConfirmed = false}) {
    final assignmentsMap = <String, List<CellPosition>>{};
    for (final s in suspects) {
      assignmentsMap[s.id] = [];
    }

    final eliminatedCells = <CellPosition>{};
    final autoEliminatedCells = <CellPosition, Set<String>>{};

    for (int r = 0; r < cells.length; r++) {
      for (int c = 0; c < cells[r].length; c++) {
        final cell = cells[r][c];
        final pos = CellPosition(r, c);

        // 1. Las confirmaciones tienen prioridad como posición única.
        if (cell.confirmedSuspectId != null) {
          assignmentsMap[cell.confirmedSuspectId!]?.add(pos);
        } else if (!onlyConfirmed) {
          // 2. Recolectar candidatos normales únicamente si no se restringe a confirmados.
          for (final suspectId in cell.candidateSuspectIds) {
            assignmentsMap[suspectId]?.add(pos);
          }
        }

        // 3. Recolectar celdas eliminadas globalmente (X manual).
        if (cell.annotation == CellAnnotation.eliminated) {
          eliminatedCells.add(pos);
        }

        // 4. Conservar trazabilidad exacta de Auto-X por sospechoso origen.
        if (cell.autoEliminationSources.isNotEmpty) {
          autoEliminatedCells[pos] =
              Set<String>.unmodifiable(cell.autoEliminationSources);
        }
      }
    }

    final assignments = assignmentsMap.entries
        .map((e) => PlayerAssignment(suspectId: e.key, candidates: e.value))
        .toList();

    return PlayerBoardState(
      assignments: assignments,
      eliminatedCells: eliminatedCells,
      confirmedPositions: Map<String, CellPosition>.unmodifiable(_confirmedAssignments),
      autoEliminatedCells:
          Map<CellPosition, Set<String>>.unmodifiable(autoEliminatedCells),
    );
  }

  /// Extrae un snapshot completo del estado lógico interno de la grilla,
  /// incluyendo candidatos, confirmaciones y auto eliminaciones,
  /// para ser persistido por el SaveGameService.
  ActiveGameState exportGameState(String caseId) {
    final snapshots = <CellSnapshot>[];
    for (int r = 0; r < cells.length; r++) {
      for (int c = 0; c < cells[r].length; c++) {
        final cell = cells[r][c];
        snapshots.add(CellSnapshot(
          row: r,
          col: c,
          candidateIds: cell.candidateSuspectIds.toList(),
          confirmedSuspectId: cell.confirmedSuspectId,
          eliminated: cell.annotation == CellAnnotation.eliminated,
          autoEliminationSources: cell.autoEliminationSources.toList(),
        ));
      }
    }

    return ActiveGameState(
      caseId: caseId,
      cells: snapshots,
      savedAt: DateTime.now(),
      selectedSuspectId: selectedSuspect?.id,
      activeToolName: activeTool.name,
    );
  }
}

class _BoardUndoSnapshot {
  const _BoardUndoSnapshot({
    required this.confirmedAssignments,
    required this.stashedByAutoSource,
    required this.grid,
  });

  final Map<String, CellPosition> confirmedAssignments;
  final Map<String, Map<CellPosition, Set<String>>> stashedByAutoSource;
  final List<List<_CellUndoState>> grid;
}

class _CellUndoState {
  const _CellUndoState({
    required this.annotation,
    required this.candidates,
    required this.confirmedSuspectId,
    required this.autoSources,
  });

  final CellAnnotation annotation;
  final Set<String> candidates;
  final String? confirmedSuspectId;
  final Set<String> autoSources;
}
