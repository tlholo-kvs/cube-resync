import 'package:cuber/cuber.dart' as cuber;
import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/core/models/cube_color.dart';
import 'package:rubiks_cube_solver/core/models/cube_face.dart';
import 'package:rubiks_cube_solver/core/models/cube_move.dart';
import 'package:rubiks_cube_solver/core/models/cube_state.dart';

void main() {
  group('CubeState core model', () {
    test('solved cube has valid counts and standard cuber string', () {
      final solved = CubeState.solved();
      expect(solved.isSolved, isTrue);
      expect(solved.validate().isValid, isTrue);
      expect(
        solved.toCuberString(),
        'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB',
      );
      expect(CubeState.fromCuberString(solved.toCuberString()), solved);
    });

    test('every move satisfies M^4 = I, M * M\' = I, and M2 * M2 = I', () {
      final solved = CubeState.solved();

      for (final face in CubeFace.values) {
        final cw = CubeMove(face, MoveModifier.clockwise);
        final ccw = CubeMove(face, MoveModifier.counterClockwise);
        final half = CubeMove(face, MoveModifier.halfTurn);

        expect(
          solved.applyMoves([cw, cw, cw, cw]),
          solved,
          reason: '${cw.notation}^4 should return to solved',
        );
        expect(
          solved.applyMoves([cw, ccw]),
          solved,
          reason: '${cw.notation} ${ccw.notation} should cancel',
        );
        expect(
          solved.applyMoves([half, half]),
          solved,
          reason: '${half.notation}^2 should cancel',
        );
        expect(
          solved.applyMoves([cw, cw]),
          solved.applyMove(half),
          reason: '${cw.notation}^2 should equal ${half.notation}',
        );
      }
    });

    test('classic Rubik\'s cube identities hold', () {
      final solved = CubeState.solved();

      // Sexy move (R U R' U') has order 6.
      final sexy = CubeMove.parseSequence("R U R' U'");
      var state = solved;
      for (var i = 0; i < 6; i++) {
        state = state.applyMoves(sexy);
      }
      expect(state, solved);

      // T-Perm has order 2.
      final tPerm =
          CubeMove.parseSequence("R U R' U' R' F R2 U' R' U' R U R' F'");
      expect(solved.applyMoves(tPerm).isSolved, isFalse);
      expect(solved.applyMoves([...tPerm, ...tPerm]), solved);
    });

    test('matches cuber package state exactly for every face turn & scramble',
        () {
      for (final move in CubeMove.allMoves) {
        final mine = CubeState.solved().applyMove(move).toCuberString();
        final ref = cuber.Cube.solved
            .move(cuber.Move.parse(move.notation))
            .definition;
        expect(
          mine,
          ref,
          reason: 'Mismatch with cuber on move ${move.notation}',
        );
      }

      // Check 10 multi-move random scrambles against cuber.
      for (var seed = 0; seed < 10; seed++) {
        final generated = CubeState.generateScramble(moveCount: 20, seed: seed);
        var ref = cuber.Cube.solved;
        for (final move in generated.scramble) {
          ref = ref.move(cuber.Move.parse(move.notation));
        }
        expect(
          generated.state.toCuberString(),
          ref.definition,
          reason: 'Scramble seed $seed diverged from cuber reference',
        );
      }
    });

    test('validation detects invalid sticker counts and duplicate centers', () {
      final badCount = CubeState.solved().withSticker(0, CubeColor.red);
      expect(badCount.validate().isValid, isFalse);
      expect(
        badCount.validate().errors.any((e) => e.contains('White')),
        isTrue,
      );

      final badCenter = CubeState.solved()
          .withSticker(CubeFace.up.centerIndex, CubeColor.red)
          .withSticker(CubeFace.right.centerIndex, CubeColor.white);
      // Still valid colors if swapped, wait — duplicate means same color:
      final dupCenter = CubeState.solved()
          .withSticker(CubeFace.up.centerIndex, CubeColor.red);
      expect(dupCenter.validate().isValid, isFalse);
      expect(
        dupCenter.validate().errors.any((e) => e.contains('center')),
        isTrue,
      );
      expect(badCenter.validate().isValid, isTrue);
    });

    test('move parser and simplifier handle sequences properly', () {
      final parsed = CubeMove.parseSequence("U U U R R' F2 F2 D");
      final simplified = CubeMove.simplify(parsed);
      expect(CubeMove.formatSequence(simplified), "U' D");
    });
  });
}
