import 'cube_face.dart';

/// Quarter/half-turn modifier for a face rotation.
enum MoveModifier {
  /// 90 degrees clockwise (looking straight at the face).
  clockwise('', 1, '90° clockwise'),

  /// 90 degrees counter-clockwise (prime move `'`).
  counterClockwise("'", 3, '90° counter-clockwise'),

  /// 180 degrees half turn (`2`).
  halfTurn('2', 2, '180° half turn');

  const MoveModifier(this.suffix, this.quarterTurns, this.description);

  final String suffix;

  /// Equivalent number of clockwise 90° quarter turns (mod 4).
  final int quarterTurns;

  final String description;
}

/// Immutable representation of a standard Singmaster Rubik's Cube move
/// (e.g. `U`, `U'`, `U2`, `R`, `L'`, `F2`, `B`, `D`).
class CubeMove {
  const CubeMove(this.face, [this.modifier = MoveModifier.clockwise]);

  final CubeFace face;
  final MoveModifier modifier;

  /// Standard Singmaster notation string (e.g. `R'`, `U2`, `F`).
  String get notation => '${face.code}${modifier.suffix}';

  /// Human-readable instruction for beginners.
  String get friendlyInstruction =>
      'Turn ${face.label} (${face.code}) ${modifier.description}';

  /// Returns the exact inverse move that undoes this move.
  CubeMove get inverse => switch (modifier) {
        MoveModifier.clockwise => CubeMove(face, MoveModifier.counterClockwise),
        MoveModifier.counterClockwise => CubeMove(face, MoveModifier.clockwise),
        MoveModifier.halfTurn => this,
      };

  /// Parses a single move token like `U`, `R'`, or `F2`.
  static CubeMove parse(String token) {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      throw FormatException('Move token cannot be empty.');
    }
    final face = CubeFace.fromCode(trimmed[0]);
    if (trimmed.length == 1) {
      return CubeMove(face, MoveModifier.clockwise);
    }
    if (trimmed.length == 2) {
      return switch (trimmed[1]) {
        "'" || '’' => CubeMove(face, MoveModifier.counterClockwise),
        '2' => CubeMove(face, MoveModifier.halfTurn),
        _ => throw FormatException('Unknown move modifier in "$trimmed".'),
      };
    }
    throw FormatException('Invalid move notation "$trimmed".');
  }

  /// Parses a whitespace-separated algorithm string into a list of [CubeMove]s.
  static List<CubeMove> parseSequence(String algorithm) {
    final trimmed = algorithm.trim();
    if (trimmed.isEmpty) return const [];
    return trimmed
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .map(CubeMove.parse)
        .toList(growable: false);
  }

  /// Formats a list of moves as a space-separated Singmaster algorithm string.
  static String formatSequence(Iterable<CubeMove> moves) {
    return moves.map((m) => m.notation).join(' ');
  }

  /// Simplifies consecutive moves on the same face (e.g. `U U` -> `U2`, `R R'` -> removed).
  static List<CubeMove> simplify(Iterable<CubeMove> moves) {
    final result = <CubeMove>[];
    for (final move in moves) {
      if (result.isNotEmpty && result.last.face == move.face) {
        final combined =
            (result.last.modifier.quarterTurns + move.modifier.quarterTurns) %
                4;
        result.removeLast();
        if (combined == 1) {
          result.add(CubeMove(move.face, MoveModifier.clockwise));
        } else if (combined == 2) {
          result.add(CubeMove(move.face, MoveModifier.halfTurn));
        } else if (combined == 3) {
          result.add(CubeMove(move.face, MoveModifier.counterClockwise));
        }
      } else {
        result.add(move);
      }
    }
    return result;
  }

  /// Returns the inverse sequence that undoes [moves].
  static List<CubeMove> invertSequence(Iterable<CubeMove> moves) {
    return moves.toList().reversed.map((m) => m.inverse).toList(growable: false);
  }

  /// All 18 standard outer-face Singmaster moves.
  static List<CubeMove> get allMoves => [
        for (final face in CubeFace.values)
          for (final mod in MoveModifier.values) CubeMove(face, mod),
      ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CubeMove &&
          runtimeType == other.runtimeType &&
          face == other.face &&
          modifier == other.modifier;

  @override
  int get hashCode => Object.hash(face, modifier);

  @override
  String toString() => notation;
}
