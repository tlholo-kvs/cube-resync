import '../../../core/models/cube_state.dart';
import 'solver_step.dart';

/// Base contract for any Rubik's Cube solver (optimal or instructional).
abstract interface class CubeSolver {
  String get name;

  SolveResult solve(CubeState state);
}

/// Contract for a single stage in the rule-based Beginner Layer-by-Layer
/// tutorial engine.
abstract interface class BeginnerSolverStage {
  TutorialStage get stage;

  /// Whether this stage contains real solving logic or is currently a stub.
  bool get isImplemented;

  /// Evaluates [state] and returns the ordered sub-steps needed to complete
  /// this stage (or a single stub step explaining the upcoming stage).
  List<SolverStep> buildSteps(CubeState state);
}
