import 'package:flutter/foundation.dart';

import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';

/// The 7 canonical stages of the Beginner Layer-by-Layer (LBL) method,
/// plus [optimal] for Kociemba quick-solve mode.
enum TutorialStage {
  optimal(0, 'Optimal Solve', 'Kociemba Two-Phase'),
  whiteCross(1, 'Stage 1: White Cross', 'Implemented'),
  whiteCorners(2, 'Stage 2: White Corners', 'Implemented'),
  middleLayer(3, 'Stage 3: Middle Layer', 'Implemented'),
  yellowCross(4, 'Stage 4: Yellow Cross', 'Implemented'),
  yellowEdges(5, 'Stage 5: Yellow Edges', 'Implemented'),
  yellowCornersPosition(6, 'Stage 6: Position Yellow Corners', 'Implemented'),
  yellowCornersOrientation(7, 'Stage 7: Orient Yellow Corners', 'Implemented');

  const TutorialStage(this.order, this.title, this.badge);

  final int order;
  final String title;
  final String badge;
}

/// A single actionable step returned by either the Kociemba optimal solver
/// or the Beginner Layer-by-Layer tutorial engine.
@immutable
class SolverStep {
  const SolverStep({
    required this.stage,
    required this.title,
    required this.explanation,
    required this.targetStickerIndices,
    required this.moves,
    required this.startState,
    this.isStub = false,
  });

  /// Which tutorial stage (or [TutorialStage.optimal]) this step belongs to.
  final TutorialStage stage;

  /// Short headline for the sub-step (e.g. "Insert White-Green Edge").
  final String title;

  /// Beginner-friendly explanation ("Why we are doing this").
  final String explanation;

  /// Sticker indices (`0..53`) highlighted on the 2D/3D cube viewport.
  final List<int> targetStickerIndices;

  /// Exact sequence of moves for this sub-step.
  final List<CubeMove> moves;

  /// Cube state immediately before applying [moves].
  final CubeState startState;

  /// True for planned future stages (Stages 3–7 stubs).
  final bool isStub;

  /// Cube state immediately after applying all [moves] in this step.
  CubeState get endState => startState.applyMoves(moves);

  /// Space-separated notation of [moves].
  String get algorithmNotation => CubeMove.formatSequence(moves);
}

/// Aggregated result produced by any [CubeSolver].
@immutable
class SolveResult {
  const SolveResult({
    required this.steps,
    required this.initialState,
    this.errorMessage,
    this.isPartial = false,
  });

  const SolveResult.error(this.errorMessage, this.initialState)
      : steps = const [],
        isPartial = false;

  final List<SolverStep> steps;
  final CubeState initialState;
  final String? errorMessage;

  /// True when the solver only covers a subset of stages (e.g. LBL Stages 1–2
  /// implemented while Stages 3–7 are stubs).
  final bool isPartial;

  bool get isSuccess => errorMessage == null;

  /// All moves concatenated across every non-stub step.
  List<CubeMove> get allMoves => [
        for (final step in steps) ...step.moves,
      ];

  /// Final state after applying every move in [steps].
  CubeState get finalState => initialState.applyMoves(allMoves);

  /// Total number of moves across all steps.
  int get totalMoves => allMoves.length;
}
