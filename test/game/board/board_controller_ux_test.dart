import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_mortis/game/board/controllers/board_controller.dart';
import 'package:nexus_mortis/game/board/models/cell_annotation.dart';
import 'package:nexus_mortis/game/board/models/tool_mode.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';

void main() {
  group('BoardController UX Polish (E.1)', () {
    test('unconfirmSuspect NO dispara onMistakeOccurred y restaura candidatos ocultados por Auto-X', () {
      int mistakeCalls = 0;
      final controller = BoardController.fromCase(demoCase001);
      controller.onMistakeOccurred = () => mistakeCalls++;

      final s0 = controller.suspects[0];
      final s1 = controller.suspects[1];

      // Buscar dos celdas libres en la misma fila
      int? targetRow;
      int? col0;
      int? col1;
      for (int r = 0; r < controller.cells.length; r++) {
        final freeCols = <int>[];
        for (int c = 0; c < controller.cells[r].length; c++) {
          if (!controller.cells[r][c].isBlocked) freeCols.add(c);
        }
        if (freeCols.length >= 2) {
          targetRow = r;
          col0 = freeCols[0];
          col1 = freeCols[1];
          break;
        }
      }
      expect(targetRow, isNotNull);

      // Marcar candidato s1 en col1 y luego confirmar s0 en col0 de la misma fila
      controller.setToolMode(ToolMode.candidate);
      controller.selectSuspect(s1);
      expect(controller.toggleMark(targetRow!, col1!), isTrue);
      expect(controller.cells[targetRow][col1].candidateSuspectIds, contains(s1.id));

      controller.selectSuspect(s0);
      expect(controller.toggleMark(targetRow, col0!), isTrue);
      expect(controller.confirmSelectedSuspect(), isTrue);

      // La celda col1 recibe Auto-X de s0 y limpia visualmente el candidato de s1
      expect(controller.cells[targetRow][col1].isAutoEliminated, isTrue);
      expect(controller.cells[targetRow][col1].candidateSuspectIds, isEmpty);

      // Al desconfirmar s0: cero penalización de error y el candidato previo de s1 regresa
      controller.unconfirmSuspect(s0.id);
      expect(mistakeCalls, equals(0));
      expect(controller.cells[targetRow][col1].isAutoEliminated, isFalse);
      expect(controller.cells[targetRow][col1].candidateSuspectIds, contains(s1.id));
    });

    test('undo revierte marcas/X/confirmaciones y clearAllMarks es reversible con undo', () {
      final controller = BoardController.fromCase(demoCase001);
      final s0 = controller.suspects[0];

      int? freeR;
      int? freeC;
      int? otherR;
      int? otherC;
      for (int r = 0; r < controller.cells.length; r++) {
        for (int c = 0; c < controller.cells[r].length; c++) {
          if (controller.cells[r][c].isBlocked) continue;
          if (freeR == null) {
            freeR = r;
            freeC = c;
          } else if (otherR == null) {
            otherR = r;
            otherC = c;
          }
        }
      }

      expect(controller.canUndo, isFalse);

      // Tap en candidato sin sospechoso dispara callback de guía
      bool missingNotified = false;
      controller.onCandidateRequiresSuspect = () => missingNotified = true;
      expect(controller.toggleMark(freeR!, freeC!), isFalse);
      expect(missingNotified, isTrue);

      controller.selectSuspect(s0);
      expect(controller.toggleMark(freeR, freeC), isTrue);
      controller.setToolMode(ToolMode.eliminated);
      expect(controller.toggleMark(otherR!, otherC!), isTrue);

      expect(controller.canUndo, isTrue);
      expect(controller.hasAnyMarks, isTrue);
      expect(controller.manualMarkCount, equals(2));

      // Clear all marks
      expect(controller.clearAllMarks(), isTrue);
      expect(controller.hasAnyMarks, isFalse);

      // Undo restaura las marcas previas a clearAllMarks
      expect(controller.undo(), isTrue);
      expect(controller.hasAnyMarks, isTrue);
      expect(controller.cells[freeR][freeC].candidateSuspectIds, contains(s0.id));
      expect(controller.cells[otherR][otherC].annotation, equals(CellAnnotation.eliminated));

      // Dos undos adicionales vacían por completo las jugadas
      expect(controller.undo(), isTrue);
      expect(controller.cells[otherR][otherC].annotation, equals(CellAnnotation.none));
      expect(controller.undo(), isTrue);
      expect(controller.cells[freeR][freeC].candidateSuspectIds, isEmpty);
      expect(controller.canUndo, isFalse);
    });
  });
}
