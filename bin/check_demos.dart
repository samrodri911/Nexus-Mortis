import 'dart:io';

import 'package:nexus_mortis/game/puzzles/data/demo_case_001.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_002.dart';
import 'package:nexus_mortis/game/puzzles/data/demo_case_003.dart';
import 'package:nexus_mortis/game/puzzles/validation/case_integrity_validator.dart';
import 'package:nexus_mortis/game/puzzles/validation/human_deduction_replay.dart';
import 'package:nexus_mortis/game/solver/puzzle_solver.dart';

void main() {
  final validator = CaseIntegrityValidator(
    solver: PuzzleSolver(),
    simulator: const HumanDeductionReplay(),
  );

  final cases = [
    demoCase001,
    demoCase002,
    demoCase003,
  ];

  for (final c in cases) {
    stdout.writeln('Checking ${c.id}...');
    final result = validator.validateDetailed(c);
    stdout.writeln('  Valid: ${result.isValid}');
    if (!result.isValid) {
      stdout.writeln('  Reason: ${result.rejectionReason?.name}');
      stdout.writeln('  Details: ${result.details}');
    }
  }
}
