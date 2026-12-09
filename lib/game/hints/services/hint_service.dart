import 'package:nexus_mortis/game/clues/evaluators/clue_evaluation_result.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/clues/models/spatial_clue_data.dart';
import 'package:nexus_mortis/game/clues/models/spatial_relation.dart';
import 'package:nexus_mortis/game/generator/services/clue_text_formatter.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
import 'package:nexus_mortis/game/hints/models/hint_visual_focus.dart';
import 'package:nexus_mortis/game/player/models/player_board_state.dart';
import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/puzzles/models/cell_position.dart';
import 'package:nexus_mortis/game/validation/validation_service.dart';
import 'package:nexus_mortis/game/visual/models/furniture_type.dart';

/// Servicio determinista para la generación de pistas contextuales del informador.
/// No modifica el estado del juego ni gasta monedas directamente.
class HintService {
  HintService({
    required this.clueEvaluator,
  });

  final ClueEvaluator clueEvaluator;

  HintResult generateHint(
    HintType type,
    CaseData caseData,
    PlayerBoardState state,
    ValidationService validationService, {
    List<String> previousHints = const [],
    Set<String> reviewedClueIds = const {},
  }) {
    final normalizedHistory = previousHints.map(_normalizeMsg).toSet();

    switch (type) {
      case HintType.soft:
        return _generateSoftHint(
          caseData,
          state,
          normalizedHistory: normalizedHistory,
          reviewedClueIds: reviewedClueIds,
        );
      case HintType.medium:
        return _generateMediumHint(
          caseData,
          state,
          normalizedHistory: normalizedHistory,
        );
      case HintType.reveal:
        return _generateRevealHint(
          caseData,
          state,
          normalizedHistory: normalizedHistory,
        );
    }
  }

  /// Ayuda suave: orientación contextual hacia una pista o regla aún pendiente,
  /// evitando repetir sugerencias ya entregadas o revelar la celda exacta.
  HintResult _generateSoftHint(
    CaseData caseData,
    PlayerBoardState state, {
    required Set<String> normalizedHistory,
    required Set<String> reviewedClueIds,
  }) {
    final confirmed = state.confirmedPositions;
    final objectPositions = _extractObjectPositions(caseData);
    final zoneMap = _buildZoneMap(caseData);

    if (_areAllSuspectsConfirmedCorrectly(caseData, confirmed)) {
      return const HintResult(
        type: HintType.soft,
        message:
            'Ya tienes ubicaciones consistentes para todos los implicados. Solo acusa y resuelve el caso.',
        isActionable: false,
      );
    }

    // 1. Priorizar pistas unknown no tachadas y luego cualquier pista unknown no repetida
    final unknownClues = <SpatialClueData>[];
    for (final clue in caseData.clues) {
      if (clue.isVictimCard) continue;
      if (confirmed.containsKey(clue.suspectId)) continue;
      final eval = clueEvaluator.evaluate(
        clue,
        confirmed,
        objectPositions,
        zoneMap: zoneMap,
      );
      if (eval == ClueEvaluationResult.unknown) {
        unknownClues.add(clue);
      }
    }

    unknownClues.sort((a, b) {
      final aRev = reviewedClueIds.contains(a.id) ? 1 : 0;
      final bRev = reviewedClueIds.contains(b.id) ? 1 : 0;
      return aRev.compareTo(bRev);
    });

    for (final clue in unknownClues) {
      final msg = "Presta atención a esta pista: '${clue.text}'";
      if (normalizedHistory.contains(_normalizeMsg(msg))) continue;
      return HintResult(
        type: HintType.soft,
        message: msg,
        visualFocus: _buildClueSoftFocus(clue, caseData, objectPositions),
      );
    }

    // 2. Regla global del escenario si no ha sido sugerida todavía
    for (final rule in caseData.globalRules) {
      final msg = "Revisa la regla general del escenario: '${rule.text}'";
      if (normalizedHistory.contains(_normalizeMsg(msg))) continue;
      return HintResult(
        type: HintType.soft,
        message: msg,
        visualFocus: rule.targetId != null
            ? HintVisualFocus(kind: HintFocusKind.zone, zoneId: rule.targetId)
            : null,
      );
    }

    // 3. Orientación general sobre un sospechoso aún sin confirmar
    for (final entry in caseData.solution.suspectPositions.entries) {
      if (confirmed.containsKey(entry.key)) continue;
      final subject = _displaySubjectName(caseData, entry.key);
      final msg =
          'Cruza las filas y columnas ocupadas para acotar dónde pudo estar $subject.';
      if (normalizedHistory.contains(_normalizeMsg(msg))) continue;
      return HintResult(
        type: HintType.soft,
        message: msg,
        visualFocus: HintVisualFocus(
          kind: HintFocusKind.zone,
          zoneId: zoneMap[entry.value],
          suspectId: entry.key,
        ),
      );
    }

    return const HintResult(
      type: HintType.soft,
      message:
          'Ya revisaste todas las orientaciones iniciales disponibles. Prueba con una ayuda Media o Revelar.',
      isActionable: false,
    );
  }

  /// Ayuda media: diagnostica contradicciones reales del tablero (confirmaciones,
  /// marcas X, Auto-X con su origen, o candidatos erróneos) y, si todo es consistente,
  /// explica una deducción espacial útil sin cobrar por relleno genérico.
  HintResult _generateMediumHint(
    CaseData caseData,
    PlayerBoardState state, {
    required Set<String> normalizedHistory,
  }) {
    final confirmed = state.confirmedPositions;
    final objectPositions = _extractObjectPositions(caseData);
    final zoneMap = _buildZoneMap(caseData);
    final zoneNameById = {
      for (final z in caseData.zones) z.id: z.name ?? z.id,
    };

    if (_areAllSuspectsConfirmedCorrectly(caseData, confirmed)) {
      return const HintResult(
        type: HintType.medium,
        message:
            'Todas tus ubicaciones confirmadas son correctas. Ya puedes acusar y resolver el caso.',
        isActionable: false,
      );
    }

    // 1. Confirmaciones erróneas reales
    for (final entry in confirmed.entries) {
      final expected = caseData.solution.suspectPositions[entry.key];
      if (expected != null && expected != entry.value) {
        final subject = _displaySubjectName(caseData, entry.key);
        final msg =
            'Revisa la posición confirmada de $subject: entra en conflicto con la solución del caso.';
        if (!normalizedHistory.contains(_normalizeMsg(msg))) {
          return HintResult(
            type: HintType.medium,
            message: msg,
            visualFocus: HintVisualFocus(
              kind: HintFocusKind.errorCell,
              cell: entry.value,
              suspectId: entry.key,
            ),
          );
        }
      }
    }

    // 2. Descarte manual 'X' sobre la casilla verdadera de un implicado no confirmado
    if (state.eliminatedCells.isNotEmpty) {
      for (final entry in caseData.solution.suspectPositions.entries) {
        if (confirmed[entry.key] == entry.value) continue;
        if (state.eliminatedCells.contains(entry.value)) {
          final zoneId = zoneMap[entry.value];
          final zoneName = zoneId != null ? zoneNameById[zoneId] : null;
          final subject = _displaySubjectName(caseData, entry.key);
          final areaText = zoneName != null
              ? 'en ${ClueTextFormatter.withArticle(zoneName)}'
              : 'en el tablero';
          final msg =
              'Alerta: una marca «X» descartó por error una casilla válida para $subject $areaText.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.medium,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.errorCell,
                cell: entry.value,
                zoneId: zoneId,
                suspectId: entry.key,
              ),
            );
          }
        }
      }
    }

    // 3. Auto-X con trazabilidad exacta a sus sospechosos origen
    if (state.autoEliminatedCells.isNotEmpty) {
      for (final entry in caseData.solution.suspectPositions.entries) {
        if (confirmed[entry.key] == entry.value) continue;
        final sources = state.autoEliminatedCells[entry.value];
        if (sources == null || sources.isEmpty) continue;

        final sourceList = sources.toList()..sort();
        final sourceNames = sourceList
            .map((id) => _displaySubjectName(caseData, id))
            .toList();
        final originText = sourceNames.length == 1
            ? 'la confirmación de ${sourceNames.first}'
            : 'las confirmaciones de ${sourceNames.join(' y ')}';
        final subject = _displaySubjectName(caseData, entry.key);
        final zoneId = zoneMap[entry.value];
        final zoneName = zoneId != null ? zoneNameById[zoneId] : null;
        final areaText = zoneName != null
            ? 'en ${ClueTextFormatter.withArticle(zoneName)}'
            : 'en el tablero';
        final firstSourceId = sourceList.first;
        final focusCell = confirmed[firstSourceId] ?? entry.value;

        final msg =
            'Alerta: $originText bloqueó con Auto-X una casilla necesaria para $subject $areaText.';
        if (!normalizedHistory.contains(_normalizeMsg(msg))) {
          return HintResult(
            type: HintType.medium,
            message: msg,
            visualFocus: HintVisualFocus(
              kind: HintFocusKind.errorCell,
              cell: focusCell,
              relatedCell:
                  confirmed[firstSourceId] != null ? entry.value : null,
              zoneId: zoneId,
              suspectId: firstSourceId,
            ),
          );
        }
      }
    }

    // 4. Hipótesis tentativas (1 o >=2 candidatos) que excluyen la casilla real
    final candidatesBySuspect = _extractCandidatesBySuspect(state, confirmed);
    for (final entry in caseData.solution.suspectPositions.entries) {
      if (confirmed.containsKey(entry.key)) continue;
      final candidates = candidatesBySuspect[entry.key];
      if (candidates == null || candidates.isEmpty) continue;
      if (candidates.contains(entry.value)) continue;

      final subject = _displaySubjectName(caseData, entry.key);
      final msg = candidates.length == 1
          ? 'La marca tentativa de $subject no coincide con su posición real; revisa sus pistas antes de confirmar.'
          : 'Ninguna de las ${candidates.length} marcas tentativas de $subject coincide con su posición real; descarta esas hipótesis.';
      if (!normalizedHistory.contains(_normalizeMsg(msg))) {
        return HintResult(
          type: HintType.medium,
          message: msg,
          visualFocus: HintVisualFocus(
            kind: HintFocusKind.errorCell,
            cell: candidates.first,
            suspectId: entry.key,
          ),
        );
      }
    }

    // 5. Pistas espaciales violadas frente a posiciones confirmadas
    for (final clue in caseData.clues) {
      final result = clueEvaluator.evaluate(
        clue,
        confirmed,
        objectPositions,
        zoneMap: zoneMap,
      );

      if (result == ClueEvaluationResult.unsatisfied) {
        final msg = "Hay una inconsistencia con esta pista: '${clue.text}'";
        if (!normalizedHistory.contains(_normalizeMsg(msg))) {
          return HintResult(
            type: HintType.medium,
            message: msg,
            visualFocus: HintVisualFocus(
              kind: HintFocusKind.errorCell,
              cell: confirmed[clue.suspectId],
              suspectId: clue.suspectId,
            ),
          );
        }
      }
    }

    // 6. Tablero consistente: ofrecer una deducción espacial útil no repetida
    final deductionHint = _buildConsistentMediumDeduction(
      caseData,
      confirmed,
      objectPositions,
      zoneMap,
      zoneNameById,
      normalizedHistory,
    );
    if (deductionHint != null) {
      return deductionHint;
    }

    return const HintResult(
      type: HintType.medium,
      message:
          'No se detectan errores nuevos en tus marcas y ya revisaste las deducciones de este nivel.',
      isActionable: false,
    );
  }

  HintResult? _buildConsistentMediumDeduction(
    CaseData caseData,
    Map<String, CellPosition> confirmed,
    Map<String, CellPosition> objectPositions,
    Map<CellPosition, String> zoneMap,
    Map<String, String> zoneNameById,
    Set<String> normalizedHistory,
  ) {
    // a) Cruce entre pista espacial de sospechoso pendiente y filas/columnas ya ocupadas
    for (final clue in caseData.clues) {
      if (clue.isVictimCard || confirmed.containsKey(clue.suspectId)) continue;
      final expected = caseData.solution.suspectPositions[clue.suspectId];
      if (expected == null) continue;
      final subject = _displaySubjectName(caseData, clue.suspectId);

      for (final c in clue.constraints) {
        if (c.relation == SpatialRelation.inZone) {
          final roomName = zoneNameById[c.targetId] ?? c.targetId;
          final roomWithArt = ClueTextFormatter.withArticle(roomName);
          final msg = confirmed.isNotEmpty
              ? 'Deducción: $subject pertenece a $roomWithArt y no puede compartir fila ni columna con quienes ya confirmaste.'
              : 'Deducción: comienza acotando las casillas libres dentro de $roomWithArt para $subject.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.medium,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.zone,
                zoneId: c.targetId,
                suspectId: clue.suspectId,
              ),
            );
          }
        }

        if ((c.relation == SpatialRelation.adjacentTo ||
                c.relation == SpatialRelation.diagonallyAdjacentTo) &&
            objectPositions.containsKey(c.targetId)) {
          final objPos = objectPositions[c.targetId]!;
          final objName = _resolveObjectName(caseData, c.targetId);
          final relLabel = c.relation == SpatialRelation.diagonallyAdjacentTo
              ? 'en diagonal junto ${ClueTextFormatter.prepA(objName)}'
              : 'junto ${ClueTextFormatter.prepA(objName)}';
          final msg =
              'Deducción: $subject debe quedar $relLabel; descarta las casillas vecinas bloqueadas o alineadas con confirmados.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.medium,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.objectCell,
                cell: objPos,
                suspectId: clue.suspectId,
              ),
            );
          }
        }

        if (objectPositions.containsKey(c.targetId)) {
          final objPos = objectPositions[c.targetId]!;
          final objName = _resolveObjectName(caseData, c.targetId);
          final msg =
              'Deducción: proyecta la relación de $subject con $objName y cruza las filas y columnas ya confirmadas.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.medium,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.objectCell,
                cell: objPos,
                suspectId: clue.suspectId,
              ),
            );
          }
        }

        final targetConfirmedPos = confirmed[c.targetId];
        if (targetConfirmedPos != null) {
          final refName = _displaySubjectName(caseData, c.targetId);
          final msg =
              'Deducción: como $refName ya está confirmado en la fila ${targetConfirmedPos.row + 1}, columna ${targetConfirmedPos.col + 1}, ya puedes aplicar directamente la pista de $subject.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.medium,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.spatialLink,
                cell: targetConfirmedPos,
                relatedCell: expected,
                suspectId: clue.suspectId,
              ),
            );
          }
        }
      }
    }

    // b) Descarte por fila/columna de algún confirmado aplicable a un pendiente
    for (final confEntry in confirmed.entries) {
      final confName = _displaySubjectName(caseData, confEntry.key);
      for (final pending in caseData.solution.suspectPositions.entries) {
        if (confirmed.containsKey(pending.key)) continue;
        final pendingName = _displaySubjectName(caseData, pending.key);
        final msg =
            'Deducción: al estar $confName en la fila ${confEntry.value.row + 1} y columna ${confEntry.value.col + 1}, toda esa cruz queda descartada para $pendingName.';
        if (!normalizedHistory.contains(_normalizeMsg(msg))) {
          return HintResult(
            type: HintType.medium,
            message: msg,
            visualFocus: HintVisualFocus(
              kind: HintFocusKind.row,
              row: confEntry.value.row,
              cell: confEntry.value,
              suspectId: pending.key,
            ),
          );
        }
      }
    }

    return null;
  }

  /// Ayuda Reveal: revela un hecho verdadero y genuinamente nuevo para el jugador,
  /// filtrando lo ya declarado en `caseData.clues`, lo confirmado y ayudas previas.
  HintResult _generateRevealHint(
    CaseData caseData,
    PlayerBoardState state, {
    required Set<String> normalizedHistory,
  }) {
    final solution = caseData.solution;
    final confirmed = state.confirmedPositions;
    final zoneMap = _buildZoneMap(caseData);
    final zoneNameById = {
      for (final z in caseData.zones) z.id: z.name ?? z.id,
    };

    if (_areAllSuspectsConfirmedCorrectly(caseData, confirmed)) {
      return const HintResult(
        type: HintType.reveal,
        message:
            '¡Ya tienes a todos en su posición correcta! Solo confirma y resuelve el caso.',
        isActionable: false,
      );
    }

    // Buscar entre todos los sospechosos aún no confirmados correctamente
    // para garantizar progresión sin repetir hechos ya declarados o revelados.
    for (final entry in solution.suspectPositions.entries) {
      final suspectId = entry.key;
      final targetPos = entry.value;
      if (confirmed[suspectId] == targetPos) continue;

      final subject = _displaySubjectName(caseData, suspectId);
      final declared = _collectDeclaredFactsForSuspect(caseData, suspectId);

      // 1. Adyacencia ortogonal nueva a un objeto fijo
      for (final obj in caseData.placedObjects) {
        final dr = (obj.position.row - targetPos.row).abs();
        final dc = (obj.position.col - targetPos.col).abs();
        if (dr + dc == 1 && !declared.adjacentObjectIds.contains(obj.object.id)) {
          final prepObj = ClueTextFormatter.prepA(
            _withObjectArticle(obj.object.id, obj.object.name),
          );
          final msg = '$subject está junto $prepObj.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.reveal,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.objectCell,
                cell: obj.position,
                suspectId: suspectId,
              ),
            );
          }
        }
      }

      // 2. Adyacencia diagonal nueva a un objeto fijo
      for (final obj in caseData.placedObjects) {
        final dr = (obj.position.row - targetPos.row).abs();
        final dc = (obj.position.col - targetPos.col).abs();
        if (dr == 1 &&
            dc == 1 &&
            !declared.diagonalObjectIds.contains(obj.object.id)) {
          final prepObj = ClueTextFormatter.prepA(
            _withObjectArticle(obj.object.id, obj.object.name),
          );
          final msg = '$subject está en diagonal junto $prepObj.';
          if (!normalizedHistory.contains(_normalizeMsg(msg))) {
            return HintResult(
              type: HintType.reveal,
              message: msg,
              visualFocus: HintVisualFocus(
                kind: HintFocusKind.objectCell,
                cell: obj.position,
                suspectId: suspectId,
              ),
            );
          }
        }
      }

      // 3. Habitación real si no estaba ya declarada en sus pistas
      final zoneId = zoneMap[targetPos];
      if (zoneId != null && !declared.inZoneIds.contains(zoneId)) {
        final roomName = zoneNameById[zoneId] ?? zoneId;
        final msg =
            '$subject se encontraba en ${ClueTextFormatter.withArticle(roomName)}.';
        if (!normalizedHistory.contains(_normalizeMsg(msg))) {
          return HintResult(
            type: HintType.reveal,
            message: msg,
            visualFocus: HintVisualFocus(
              kind: HintFocusKind.zone,
              zoneId: zoneId,
              suspectId: suspectId,
            ),
          );
        }
      }

      // 4. Fila exacta (1-based) si aún no se reveló
      final rowMsg =
          '$subject se encontraba en la fila ${targetPos.row + 1}.';
      if (!normalizedHistory.contains(_normalizeMsg(rowMsg))) {
        return HintResult(
          type: HintType.reveal,
          message: rowMsg,
          visualFocus: HintVisualFocus(
            kind: HintFocusKind.row,
            row: targetPos.row,
            suspectId: suspectId,
          ),
        );
      }

      // 5. Columna exacta (1-based) si aún no se reveló
      final colMsg =
          '$subject se encontraba en la columna ${targetPos.col + 1}.';
      if (!normalizedHistory.contains(_normalizeMsg(colMsg))) {
        return HintResult(
          type: HintType.reveal,
          message: colMsg,
          visualFocus: HintVisualFocus(
            kind: HintFocusKind.column,
            col: targetPos.col,
            suspectId: suspectId,
          ),
        );
      }

      // 6. Posición exacta si todos los pasos intermedios previos ya se entregaron
      final roomSuffix = zoneId != null
          ? ', en ${ClueTextFormatter.withArticle(zoneNameById[zoneId] ?? zoneId)}'
          : '';
      final exactMsg =
          '$subject se encontraba exactamente en la fila ${targetPos.row + 1}, columna ${targetPos.col + 1}$roomSuffix.';
      if (!normalizedHistory.contains(_normalizeMsg(exactMsg))) {
        return HintResult(
          type: HintType.reveal,
          message: exactMsg,
          visualFocus: HintVisualFocus(
            kind: HintFocusKind.cell,
            cell: targetPos,
            zoneId: zoneId,
            suspectId: suspectId,
          ),
        );
      }
    }

    return const HintResult(
      type: HintType.reveal,
      message:
          'Ya conoces todas las revelaciones disponibles para los implicados pendientes.',
      isActionable: false,
    );
  }

  HintVisualFocus? _buildClueSoftFocus(
    SpatialClueData clue,
    CaseData caseData,
    Map<String, CellPosition> objectPositions,
  ) {
    final zoneIds = {for (final z in caseData.zones) z.id};
    for (final c in clue.constraints) {
      if (zoneIds.contains(c.targetId)) {
        return HintVisualFocus(
          kind: HintFocusKind.zone,
          zoneId: c.targetId,
          suspectId: clue.suspectId,
        );
      }
      final objPos = objectPositions[c.targetId];
      if (objPos != null) {
        return HintVisualFocus(
          kind: HintFocusKind.objectCell,
          cell: objPos,
          suspectId: clue.suspectId,
        );
      }
    }
    return null;
  }

  bool _areAllSuspectsConfirmedCorrectly(
    CaseData caseData,
    Map<String, CellPosition> confirmed,
  ) {
    if (caseData.solution.suspectPositions.isEmpty) return false;
    for (final entry in caseData.solution.suspectPositions.entries) {
      if (confirmed[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  Map<String, List<CellPosition>> _extractCandidatesBySuspect(
    PlayerBoardState state,
    Map<String, CellPosition> confirmed,
  ) {
    final map = <String, List<CellPosition>>{};
    for (final assignment in state.assignments) {
      if (confirmed.containsKey(assignment.suspectId)) continue;
      if (assignment.candidates.isNotEmpty) {
        map[assignment.suspectId] = assignment.candidates;
      }
    }
    return map;
  }

  _DeclaredSuspectFacts _collectDeclaredFactsForSuspect(
    CaseData caseData,
    String suspectId,
  ) {
    final inZoneIds = <String>{};
    final adjacentObjIds = <String>{};
    final diagonalObjIds = <String>{};

    for (final clue in caseData.clues) {
      if (clue.suspectId != suspectId) continue;
      for (final c in clue.constraints) {
        switch (c.relation) {
          case SpatialRelation.inZone:
            inZoneIds.add(c.targetId);
            break;
          case SpatialRelation.adjacentTo:
            adjacentObjIds.add(c.targetId);
            break;
          case SpatialRelation.diagonallyAdjacentTo:
            diagonalObjIds.add(c.targetId);
            break;
          default:
            break;
        }
      }
    }

    return _DeclaredSuspectFacts(
      inZoneIds: inZoneIds,
      adjacentObjectIds: adjacentObjIds,
      diagonalObjectIds: diagonalObjIds,
    );
  }

  Map<String, CellPosition> _extractObjectPositions(CaseData caseData) {
    return {
      for (final obj in caseData.placedObjects) obj.object.id: obj.position,
    };
  }

  Map<CellPosition, String> _buildZoneMap(CaseData caseData) {
    final zoneMap = <CellPosition, String>{};
    for (final z in caseData.zones) {
      for (final c in z.cells) {
        zoneMap[c] = z.id;
      }
    }
    return zoneMap;
  }

  String _displaySubjectName(CaseData caseData, String suspectId) {
    if (suspectId == caseData.victimId || suspectId == 'victim') {
      return 'La víctima';
    }
    for (final s in caseData.suspects) {
      if (s.id == suspectId) return s.name;
    }
    return suspectId;
  }

  String _resolveObjectName(CaseData caseData, String objectId) {
    for (final obj in caseData.placedObjects) {
      if (obj.object.id == objectId) {
        return _withObjectArticle(obj.object.id, obj.object.name);
      }
    }
    return _withObjectArticle(objectId, objectId);
  }

  String _withObjectArticle(String objectId, String fallbackName) {
    final type = FurnitureType.tryParse(objectId, label: fallbackName);
    if (type != null) {
      return type.spanishNameWithArticle;
    }
    return ClueTextFormatter.withArticle(fallbackName);
  }

  static String _normalizeMsg(String raw) =>
      raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}

class _DeclaredSuspectFacts {
  const _DeclaredSuspectFacts({
    required this.inZoneIds,
    required this.adjacentObjectIds,
    required this.diagonalObjectIds,
  });

  final Set<String> inZoneIds;
  final Set<String> adjacentObjectIds;
  final Set<String> diagonalObjectIds;
}
