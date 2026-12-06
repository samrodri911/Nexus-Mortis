import 'package:nexus_mortis/game/puzzles/models/case_data.dart';
import 'package:nexus_mortis/game/solver/models/solver_result.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

/// Valida si un puzzle generado tiene solución única.
class UniquenessValidator {
  const UniquenessValidator(this._solver);

  final PuzzleSolver _solver;

  /// Retorna el número de nodos visitados si la solución es única y coincide con el Ground Truth, o -1 en caso contrario.
  int validate(CaseData caseData) {
    return validateResult(caseData)?.visitedNodes ?? -1;
  }

  /// Valida unicidad y devuelve el [SolverResult] reutilizable (o null si no es único / no coincide).
  SolverResult? validateResult(CaseData caseData) {
    final result = _solver.solve(caseData, maxSolutions: 2);
    if (result.solutionCount != 1) {
      return null;
    }

    // Validación externa separada del proceso de búsqueda: verificar la solución real esperada.
    final found = result.solutions.first.suspectPositions;
    for (final entry in caseData.solution.suspectPositions.entries) {
      if (found[entry.key] != entry.value) {
        return null;
      }
    }

    return result;
  }
}
