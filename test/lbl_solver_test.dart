import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/core/models/cube_face.dart';
import 'package:rubiks_cube_solver/core/models/cube_state.dart';
import 'package:rubiks_cube_solver/features/solver/data/beginner_lbl_solver_service.dart';
import 'package:rubiks_cube_solver/features/solver/domain/solver_step.dart';

void main() {
  group('Full 7-Stage Beginner LBL Solver', () {
    final solver = BeginnerLblSolverService();

    test('solves 50 random 25-move scrambles completely from scratch', () {
      for (var seed = 100; seed < 150; seed++) {
        final generated = CubeState.generateScramble(moveCount: 25, seed: seed);
        expect(generated.state.isSolved, isFalse);

        final result = solver.solve(generated.state);
        expect(
          result.isSuccess,
          isTrue,
          reason: 'Seed $seed failed: ${result.errorMessage}',
        );
        expect(result.isPartial, isFalse);
        expect(result.steps.where((s) => s.isStub), isEmpty);

        // Every stage 1..7 must be represented in order.
        final stagesPresent = result.steps.map((s) => s.stage).toSet();
        for (final stage in TutorialStage.values.skip(1)) {
          expect(
            stagesPresent.contains(stage),
            isTrue,
            reason: 'Missing $stage in solve for seed $seed',
          );
        }

        // Verify every step chain transition is continuous.
        var replay = generated.state;
        for (final step in result.steps) {
          expect(
            step.startState,
            replay,
            reason: 'Step "${step.title}" startState broke chain on seed $seed',
          );
          replay = replay.applyMoves(step.moves);
          expect(
            step.endState,
            replay,
            reason: 'Step "${step.title}" endState mismatch on seed $seed',
          );
        }

        expect(
          replay.isSolved,
          isTrue,
          reason: 'Full 7-stage LBL did not solve seed $seed!\n'
              'Remaining state:\n${replay.toAsciiNet()}',
        );
      }
    });

    test('solves already-solved cube cleanly across all 7 stages', () {
      final solved = CubeState.solved();
      final result = solver.solve(solved);
      expect(result.isSuccess, isTrue);
      expect(result.totalMoves, 0);
      expect(result.finalState.isSolved, isTrue);
    });

    test('handles flipped middle-layer edge ejection cleanly', () {
      // Flip FR edge via a classic insert/swap sequence that preserves U layer:
      // F2L-style self-flip: R U' R' U F' U2 F U' R U R' (on Yellow-up = D/L/F).
      final flipped = CubeState.solved()
          .applyAlgorithm("L' D L D' F D F' D2 L' D L D' F D2 F'");
      expect(flipped.isSolved, isFalse);

      final result = solver.solve(flipped);
      expect(result.isSuccess, isTrue);
      expect(result.finalState.isSolved, isTrue);
    });

    test('handles all Yellow Cross patterns (Dot, L-shape, Line)', () {
      // Checkerboard on U/D/F/B produces rich LBL states including flips.
      final cases = [
        "F R U R' U' F'", // produces L-shape / Line when solved
        "F R U R' U' F' D F R U R' U' F'", // triggers multiple Yellow Cross patterns
        "F R U R' U' F' B L D L' D' B'", // opposite edges flipped
        "M2", // unsupported? no, stick to outer face moves:
      ].where((alg) => !alg.contains('M')).toList();

      for (final alg in cases) {
        final state = CubeState.solved().applyAlgorithm(alg);
        final result = solver.solve(state);
        expect(result.isSuccess, isTrue, reason: 'Failed on $alg');
        expect(result.finalState.isSolved, isTrue, reason: 'Unsolved for $alg');

        // Confirm Yellow Cross is formed at the end of Stage 4.
        final yellowCrossEnd = result.steps
            .where((s) => s.stage == TutorialStage.yellowCross)
            .last
            .endState;
        final yellow = yellowCrossEnd.centerColor(CubeFace.down);
        for (final idx in const [28, 30, 32, 34]) {
          expect(
            yellowCrossEnd[idx],
            yellow,
            reason: 'Yellow cross incomplete after Stage 4 for $alg',
          );
        }
      }
    });
  });
}
