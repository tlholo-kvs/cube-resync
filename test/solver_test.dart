import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/core/models/cube_color.dart';
import 'package:rubiks_cube_solver/core/models/cube_state.dart';
import 'package:rubiks_cube_solver/features/solver/data/beginner_lbl_solver_service.dart';
import 'package:rubiks_cube_solver/features/solver/data/kociemba_solver_service.dart';
import 'package:rubiks_cube_solver/features/solver/domain/solver_step.dart';

void main() {
  group('KociembaSolverService', () {
    const solver = KociembaSolverService(maxDepth: 24);

    test('solves an already solved cube in 0 moves', () {
      final result = solver.solve(CubeState.solved());
      expect(result.isSuccess, isTrue);
      expect(result.totalMoves, 0);
      expect(result.finalState.isSolved, isTrue);
    });

    test('scramble -> solve returns cube to solved state across multiple seeds',
        () {
      for (var seed = 1; seed <= 10; seed++) {
        final generated = CubeState.generateScramble(moveCount: 16, seed: seed);
        expect(generated.state.isSolved, isFalse);

        final result = solver.solve(generated.state);
        expect(
          result.isSuccess,
          isTrue,
          reason: 'Seed $seed failed: ${result.errorMessage}',
        );
        expect(
          result.totalMoves,
          lessThanOrEqualTo(24),
          reason: 'Kociemba should produce a compact solution',
        );
        expect(
          result.finalState.isSolved,
          isTrue,
          reason: 'Applying Kociemba moves on seed $seed must solve the cube',
        );
      }
    });

    test('detects impossible twisted-corner cube state during rescan check', () {
      // Twist the UFR corner in place (valid sticker counts, impossible cube!).
      final twisted = CubeState.solved()
          .withSticker(8, CubeColor.green)
          .withSticker(20, CubeColor.red)
          .withSticker(9, CubeColor.white);
      expect(twisted.validate().isValid, isTrue);
      expect(solver.verifySolvability(twisted), isNotNull);

      final result = solver.solve(twisted);
      expect(result.isSuccess, isFalse);
    });
  });

  group('BeginnerLblSolverService', () {
    final lblSolver = BeginnerLblSolverService();
    const kociemba = KociembaSolverService(maxDepth: 24);

    test('full 7-stage LBL solves 50 random scrambles completely with zero stubs',
        () {
      for (var seed = 1; seed <= 50; seed++) {
        final generated = CubeState.generateScramble(moveCount: 20, seed: seed);
        final result = lblSolver.solve(generated.state);

        expect(result.isSuccess, isTrue, reason: 'Seed $seed failed');
        expect(result.isPartial, isFalse);

        // Verify Stage 1 (White Cross) completes accurately.
        final crossSteps =
            result.steps.where((s) => s.stage == TutorialStage.whiteCross);
        expect(crossSteps, isNotEmpty);
        expect(
          crossSteps.last.endState.isWhiteCrossSolved,
          isTrue,
          reason: 'White cross must be solved after Stage 1 (seed $seed)',
        );

        // Verify Stage 2 (White Corners) completes the entire White layer.
        final cornerSteps =
            result.steps.where((s) => s.stage == TutorialStage.whiteCorners);
        expect(cornerSteps, isNotEmpty);
        final afterStage2 = cornerSteps.last.endState;
        expect(
          afterStage2.isWhiteLayerSolved,
          isTrue,
          reason: 'White layer must be solved after Stage 2 (seed $seed)',
        );

        // Verify zero stubs remain and the cube is fully solved!
        expect(result.steps.where((s) => s.isStub), isEmpty);
        expect(
          result.finalState.isSolved,
          isTrue,
          reason: 'Full 7-stage LBL must solve seed $seed completely',
        );

        // Switching to Kociemba mid-tutorial after Stage 2 should still solve!
        if (seed <= 5) {
          final finish = kociemba.solve(afterStage2);
          expect(finish.isSuccess, isTrue);
          expect(finish.finalState.isSolved, isTrue);
        }
      }
    });
  });
}
