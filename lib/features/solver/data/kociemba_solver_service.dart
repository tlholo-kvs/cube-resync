import 'package:cuber/cuber.dart' as cuber;

import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_solver.dart';
import '../domain/solver_step.dart';

/// Optimal solver wrapping the pure-Dart `cuber` package (Herbert Kociemba's
/// two-phase algorithm).
class KociembaSolverService implements CubeSolver {
  const KociembaSolverService({
    this.maxDepth = 22,
    this.timeout = const Duration(seconds: 5),
  });

  /// Maximum search depth passed to Kociemba's two-phase algorithm.
  /// Typical scrambles solve in 18–20 moves; 22 guarantees fast termination.
  final int maxDepth;

  /// Upper bound on solver search time.
  final Duration timeout;

  @override
  String get name => 'Kociemba Two-Phase Optimal Solver';

  /// Verifies both sticker counts and full group-theoretic solvability
  /// (corner twist, edge flip, and permutation parity) using `cuber`.
  String? verifySolvability(CubeState state) {
    final basic = state.validate();
    if (!basic.isValid) {
      return basic.errors.first;
    }

    try {
      final cuberCube = cuber.Cube.from(state.toCuberString());
      final status = cuberCube.verify();
      if (status != cuber.CubeStatus.ok) {
        return 'Impossible cube state ($status). Try rescanning or checking '
            'for a swapped/twisted sticker.';
      }
      return null;
    } catch (e) {
      return 'Could not parse cube configuration: $e';
    }
  }

  @override
  SolveResult solve(CubeState state) {
    if (state.isSolved) {
      return SolveResult(
        initialState: state,
        steps: [
          SolverStep(
            stage: TutorialStage.optimal,
            title: 'Cube Already Solved',
            explanation:
                'Every face matches its center sticker. Scramble the cube or '
                'rescan a physical cube to begin a new solve.',
            targetStickerIndices: const [],
            moves: const [],
            startState: state,
          ),
        ],
      );
    }

    final validationError = verifySolvability(state);
    if (validationError != null) {
      return SolveResult.error(validationError, state);
    }

    try {
      final cuberCube = cuber.Cube.from(state.toCuberString());
      final solution = cuberCube.solve(maxDepth: maxDepth, timeout: timeout);
      if (solution == null) {
        return SolveResult.error(
          'No solution found within $maxDepth moves / ${timeout.inSeconds}s.',
          state,
        );
      }

      final moves = solution.algorithm.moves
          .map((m) => CubeMove.parse(m.toString()))
          .toList(growable: false);

      return SolveResult(
        initialState: state,
        steps: [
          SolverStep(
            stage: TutorialStage.optimal,
            title: 'Optimal Kociemba Solution (${moves.length} moves)',
            explanation:
                'This near-optimal sequence solves the entire cube directly '
                'using Herbert Kociemba\'s two-phase algorithm. If you make a '
                'wrong turn at any point, tap "Rescan Cube" to re-sync and '
                'recalculate immediately from your new state.',
            targetStickerIndices: const [4, 13, 22, 31, 40, 49],
            moves: moves,
            startState: state,
          ),
        ],
      );
    } catch (e) {
      return SolveResult.error('Solver error: $e', state);
    }
  }
}
