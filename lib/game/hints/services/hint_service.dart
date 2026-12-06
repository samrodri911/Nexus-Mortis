import 'package:nexus_mortis/game/clues/evaluators/clue_evaluation_result.dart';
import 'package:nexus_mortis/game/clues/evaluators/clue_evaluator.dart';
import 'package:nexus_mortis/game/hints/models/hint_result.dart';
import 'package:nexus_mortis/game/hints/models/hint_type.dart';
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
    ValidationService validationService,
  ) {
    switch (type) {
      case HintType.soft:
        return _generateSoftHint(caseData, state);
      case HintType.medium:
        return _generateMediumHint(caseData, state);
      case HintType.reveal:
        return _generateRevealHint(caseData, state);
    }
  }

  /// Pista suave: Señala una declaración relevante aún pendiente por resolver,
  /// incluyendo pistas de habitación gracias al mapeo de zonas.
  HintResult _generateSoftHint(CaseData caseData, PlayerBoardState state) {
    final activeAssignments = _extractActiveAssignments(state);
    final objectPositions = _extractObjectPositions(caseData);
    final zoneMap = _buildZoneMap(caseData);

    for (final clue in caseData.clues) {
      if (clue.isVictimCard) continue;
      final result = clueEvaluator.evaluate(
        clue,
        activeAssignments,
        objectPositions,
        zoneMap: zoneMap,
      );

      if (result == ClueEvaluationResult.unknown) {
        return HintResult(
          type: HintType.soft,
          message: "Presta atención a esta pista: '${clue.text}'",
        );
      }
    }

    // Si las tarjetas individuales ya fueron evaluables pero faltan ubicaciones (ej. regla global / víctima)
    final missingOrWrong = _findFirstMissingOrWrongSuspect(caseData, activeAssignments);
    if (missingOrWrong == null && caseData.solution.suspectPositions.isNotEmpty) {
      return const HintResult(
        type: HintType.soft,
        message: 'Ya tienes ubicaciones consistentes para todos los implicados. Solo confirma y resuelve el caso.',
        isActionable: false,
      );
    }

    if (caseData.globalRules.isNotEmpty) {
      return HintResult(
        type: HintType.soft,
        message:
            "Revisa la regla general del escenario: '${caseData.globalRules.first.text}'",
      );
    }

    return const HintResult(
      type: HintType.soft,
      message: 'Repasa cuidadosamente la ocupación de habitaciones y cruza filas y columnas libres.',
    );
  }

  /// Pista media: Evalúa errores reales del jugador respecto a ubicaciones, descartes `X`
  /// y contradicciones con las pistas espaciales/de zona.
  HintResult _generateMediumHint(CaseData caseData, PlayerBoardState state) {
    final activeAssignments = _extractActiveAssignments(state);
    final objectPositions = _extractObjectPositions(caseData);
    final zoneMap = _buildZoneMap(caseData);

    // 1. Detectar asignaciones actuales contradictorias con la solución real del caso
    for (final entry in activeAssignments.entries) {
      final expected = caseData.solution.suspectPositions[entry.key];
      if (expected != null && expected != entry.value) {
        final subject = _displaySubjectName(caseData, entry.key);
        return HintResult(
          type: HintType.medium,
          message:
              'Revisa la posición marcada para $subject: entra en conflicto con la deducción final del caso.',
        );
      }
    }

    // 2. Detectar descartes manuales 'X' que eliminaron la celda real de un implicado pendiente
    if (state.eliminatedCells.isNotEmpty) {
      final zoneNameById = {
        for (final z in caseData.zones) z.id: z.name ?? z.id,
      };
      for (final entry in caseData.solution.suspectPositions.entries) {
        if (activeAssignments[entry.key] == entry.value) continue;
        if (state.eliminatedCells.contains(entry.value)) {
          final zoneId = zoneMap[entry.value];
          final zoneName = zoneId != null ? zoneNameById[zoneId] : null;
          final subject = _displaySubjectName(caseData, entry.key);
          final areaText = zoneName != null
              ? 'en ${_withRoomArticle(zoneName)}'
              : 'en el tablero';
          return HintResult(
            type: HintType.medium,
            message:
                'Alerta: una marca «X» descartó por error la casilla verdadera de $subject $areaText.',
          );
        }
      }
    }

    // 3. Evaluar todas las pistas con soporte completo de zoneMap
    for (final clue in caseData.clues) {
      final result = clueEvaluator.evaluate(
        clue,
        activeAssignments,
        objectPositions,
        zoneMap: zoneMap,
      );

      if (result == ClueEvaluationResult.unsatisfied) {
        return HintResult(
          type: HintType.medium,
          message: "Hay una inconsistencia con esta pista: '${clue.text}'",
        );
      }
    }

    final allPlacedCorrectly = caseData.solution.suspectPositions.isNotEmpty &&
        _findFirstMissingOrWrongSuspect(caseData, activeAssignments) == null;

    if (allPlacedCorrectly) {
      return const HintResult(
        type: HintType.medium,
        message: 'Todas tus ubicaciones actuales son correctas. Ya puedes confirmarlas y acusar.',
        isActionable: false,
      );
    }

    return const HintResult(
      type: HintType.medium,
      message: 'Por ahora todo parece consistente con las pistas, ¡sigue así!',
    );
  }

  /// Pista Reveal: Revela una verdad espacial inequívoca para el primer implicado
  /// que aún no esté correctamente ubicado.
  HintResult _generateRevealHint(CaseData caseData, PlayerBoardState state) {
    final solution = caseData.solution;
    final activeAssignments = _extractActiveAssignments(state);
    final zoneMap = _buildZoneMap(caseData);

    final targetSuspectId = _findFirstMissingOrWrongSuspect(caseData, activeAssignments);
    final targetPos =
        targetSuspectId != null ? solution.suspectPositions[targetSuspectId] : null;

    if (targetSuspectId == null || targetPos == null) {
      return const HintResult(
        type: HintType.reveal,
        message: '¡Ya tienes a todos en su posición correcta! Solo confirma tus deducciones.',
        isActionable: false,
      );
    }

    final subject = _displaySubjectName(caseData, targetSuspectId);

    // 1. Priorizar adyacencia ortogonal estricta (dr + dc == 1)
    for (final obj in caseData.placedObjects) {
      final dr = (obj.position.row - targetPos.row).abs();
      final dc = (obj.position.col - targetPos.col).abs();
      if (dr + dc == 1) {
        final prepObj = _prepA(_withObjectArticle(obj.object.id, obj.object.name));
        return HintResult(
          type: HintType.reveal,
          message: '$subject está junto $prepObj.',
        );
      }
    }

    // 2. Distinguir explícitamente si está en diagonal (dr == 1 && dc == 1)
    for (final obj in caseData.placedObjects) {
      final dr = (obj.position.row - targetPos.row).abs();
      final dc = (obj.position.col - targetPos.col).abs();
      if (dr == 1 && dc == 1) {
        final prepObj = _prepA(_withObjectArticle(obj.object.id, obj.object.name));
        return HintResult(
          type: HintType.reveal,
          message: '$subject está en diagonal junto $prepObj.',
        );
      }
    }

    // 3. Fallback altamente útil: revelar la habitación real del implicado
    final zoneId = zoneMap[targetPos];
    if (zoneId != null) {
      final zone = caseData.zones.firstWhere((z) => z.id == zoneId);
      final roomName = zone.name ?? zone.id;
      return HintResult(
        type: HintType.reveal,
        message: '$subject se encontraba en ${_withRoomArticle(roomName)}.',
      );
    }

    // 4. Último recurso si no hubiera zonas definidas: orientación cardinal hacia un objeto fijo
    if (caseData.placedObjects.isNotEmpty) {
      final ref = caseData.placedObjects.first;
      final prepObj = _prepDe(_withObjectArticle(ref.object.id, ref.object.name));
      if (targetPos.row < ref.position.row) {
        return HintResult(
          type: HintType.reveal,
          message: '$subject estaba en una fila más al norte que ${_withObjectArticle(ref.object.id, ref.object.name)}.',
        );
      } else if (targetPos.row > ref.position.row) {
        return HintResult(
          type: HintType.reveal,
          message: '$subject estaba en una fila más al sur que ${_withObjectArticle(ref.object.id, ref.object.name)}.',
        );
      } else if (targetPos.col < ref.position.col) {
        return HintResult(
          type: HintType.reveal,
          message: '$subject estaba al oeste $prepObj.',
        );
      } else {
        return HintResult(
          type: HintType.reveal,
          message: '$subject estaba al este $prepObj.',
        );
      }
    }

    return HintResult(
      type: HintType.reveal,
      message: '$subject es clave para resolver este caso.',
      isActionable: false,
    );
  }

  String? _findFirstMissingOrWrongSuspect(
    CaseData caseData,
    Map<String, CellPosition> activeAssignments,
  ) {
    for (final entry in caseData.solution.suspectPositions.entries) {
      final currentPos = activeAssignments[entry.key];
      if (currentPos != entry.value) {
        return entry.key;
      }
    }
    return null;
  }

  Map<String, CellPosition> _extractActiveAssignments(PlayerBoardState state) {
    final activeAssignments = <String, CellPosition>{};
    for (final assignment in state.assignments) {
      if (assignment.candidates.length == 1) {
        activeAssignments[assignment.suspectId] = assignment.candidates.first;
      }
    }
    return activeAssignments;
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

  String _withObjectArticle(String objectId, String fallbackName) {
    final type = FurnitureType.tryParse(objectId, label: fallbackName);
    if (type != null) {
      return type.spanishNameWithArticle;
    }
    final lower = fallbackName.toLowerCase();
    final fem = lower.endsWith('a') || lower.endsWith('ón');
    return '${fem ? 'la' : 'el'} $fallbackName';
  }

  String _withRoomArticle(String name) {
    final trimmed = name.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('el ') ||
        lower.startsWith('la ') ||
        lower.startsWith('los ') ||
        lower.startsWith('las ')) {
      return trimmed;
    }
    if (lower == 'palcos' || lower == 'camerinos') {
      return 'los $trimmed';
    }
    final firstWord = lower.split(' ').first;
    const feminineStarts = {
      'sala',
      'galería',
      'galeria',
      'biblioteca',
      'cocina',
      'habitación',
      'habitacion',
      'platea',
      'rosaleda',
      'bodega',
      'cripta',
      'capilla',
      'fuente',
      'armería',
      'armeria',
      'alcoba',
      'terraza',
      'estancia',
      'recepción',
      'recepcion',
      'exposición',
      'exposicion',
    };
    final isFem = feminineStarts.contains(firstWord) ||
        (firstWord.endsWith('a') && !firstWord.endsWith('ma'));
    return '${isFem ? 'la' : 'el'} $trimmed';
  }

  String _prepA(String nounWithArticle) {
    if (nounWithArticle.startsWith('el ')) {
      return 'al ${nounWithArticle.substring(3)}';
    }
    return 'a $nounWithArticle';
  }

  String _prepDe(String nounWithArticle) {
    if (nounWithArticle.startsWith('el ')) {
      return 'del ${nounWithArticle.substring(3)}';
    }
    return 'de $nounWithArticle';
  }
}
