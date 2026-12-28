import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/beginner_lbl_solver_service.dart';
import '../data/kociemba_solver_service.dart';

/// Provides the Kociemba two-phase optimal solver (`cuber`).
final kociembaSolverProvider = Provider<KociembaSolverService>((ref) {
  return const KociembaSolverService();
});

/// Provides the rule-based Beginner Layer-by-Layer tutorial solver.
final beginnerLblSolverProvider = Provider<BeginnerLblSolverService>((ref) {
  return BeginnerLblSolverService();
});
