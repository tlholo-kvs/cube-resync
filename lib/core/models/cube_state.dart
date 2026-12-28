import 'dart:math';

import 'package:flutter/foundation.dart';

import 'cube_color.dart';
import 'cube_face.dart';
import 'cube_move.dart';

/// Result of validating a 54-sticker [CubeState].
@immutable
class CubeValidationResult {
  const CubeValidationResult({required this.errors});

  const CubeValidationResult.valid() : errors = const [];

  /// Human-readable validation errors (empty when valid).
  final List<String> errors;

  bool get isValid => errors.isEmpty;

  @override
  String toString() =>
      isValid ? 'CubeValidationResult.valid' : 'Invalid: ${errors.join('; ')}';
}

/// Identifies one of the 12 physical edge pieces by its two sticker indices.
@immutable
class EdgeSlot {
  const EdgeSlot(this.name, this.indexA, this.indexB, this.faceA, this.faceB);

  final String name;
  final int indexA;
  final int indexB;
  final CubeFace faceA;
  final CubeFace faceB;

  List<int> get indices => [indexA, indexB];
}

/// Identifies one of the 8 physical corner pieces by its three sticker indices.
@immutable
class CornerSlot {
  const CornerSlot(
    this.name,
    this.indexA,
    this.indexB,
    this.indexC,
    this.faceA,
    this.faceB,
    this.faceC,
  );

  final String name;
  final int indexA;
  final int indexB;
  final int indexC;
  final CubeFace faceA;
  final CubeFace faceB;
  final CubeFace faceC;

  List<int> get indices => [indexA, indexB, indexC];
}

/// Immutable 54-sticker representation of a 3x3x3 Rubik's Cube.
///
/// Sticker indices strictly follow standard WCA / Kociemba (`cuber`) order:
/// - `0..8`:   `U` (Up / White default)
/// - `9..17`:  `R` (Right / Red default)
/// - `18..26`: `F` (Front / Green default)
/// - `27..35`: `D` (Down / Yellow default)
/// - `36..44`: `L` (Left / Orange default)
/// - `45..53`: `B` (Back / Blue default)
///
/// Within each face, stickers are indexed row-major from top-left (`0`) to
/// bottom-right (`8`) when looking straight at that face from outside the cube.
@immutable
class CubeState {
  CubeState._(List<CubeColor> stickers)
      : assert(stickers.length == stickerCount),
        stickers = List<CubeColor>.unmodifiable(stickers);

  /// Creates a [CubeState] from exactly 54 [CubeColor] stickers.
  factory CubeState.fromStickers(List<CubeColor> stickers) {
    if (stickers.length != stickerCount) {
      throw ArgumentError.value(
        stickers.length,
        'stickers',
        'A 3x3x3 cube must have exactly $stickerCount stickers.',
      );
    }
    return CubeState._(stickers);
  }

  /// Creates a solved cube using the standard Western color scheme
  /// (`U`=White, `R`=Red, `F`=Green, `D`=Yellow, `L`=Orange, `B`=Blue).
  factory CubeState.solved() {
    final list = <CubeColor>[
      for (final face in CubeFace.values)
        ...List<CubeColor>.filled(9, CubeColor.forFace(face)),
    ];
    return CubeState._(list);
  }

  /// Creates a [CubeState] from a 54-character Kociemba / `cuber` facelet string
  /// using `U`, `R`, `F`, `D`, `L`, `B` characters mapped to default colors.
  factory CubeState.fromCuberString(String facelets) {
    final cleaned = facelets.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (cleaned.length != stickerCount) {
      throw ArgumentError.value(
        cleaned.length,
        'facelets',
        'Expected $stickerCount facelet characters, got ${cleaned.length}.',
      );
    }
    final list = <CubeColor>[
      for (var i = 0; i < stickerCount; i++)
        CubeColor.forFace(CubeFace.fromCode(cleaned[i])),
    ];
    return CubeState._(list);
  }

  /// Creates a [CubeState] from a 54-character color-initial string
  /// using `W`, `R`, `G`, `Y`, `O`, `B`.
  factory CubeState.fromColorString(String colors) {
    final cleaned = colors.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (cleaned.length != stickerCount) {
      throw ArgumentError.value(
        cleaned.length,
        'colors',
        'Expected $stickerCount color characters, got ${cleaned.length}.',
      );
    }
    final list = <CubeColor>[
      for (var i = 0; i < stickerCount; i++)
        CubeColor.fromShortCode(cleaned[i]),
    ];
    return CubeState._(list);
  }

  /// Generates a random scramble of [moveCount] non-redundant outer-face turns.
  /// Returns both the scrambled [CubeState] and the scramble move sequence.
  static ({CubeState state, List<CubeMove> scramble}) generateScramble({
    int moveCount = 18,
    int? seed,
  }) {
    final random = Random(seed);
    final moves = <CubeMove>[];
    CubeFace? previousFace;
    CubeFace? twoAgoFace;

    while (moves.length < moveCount) {
      final face = CubeFace.values[random.nextInt(CubeFace.values.length)];
      // Avoid repeating the same face consecutively or bouncing across opposite
      // faces like U D U which adds redundant length.
      if (face == previousFace) continue;
      if (twoAgoFace == face && _isOpposite(face, previousFace!)) continue;

      final modifier =
          MoveModifier.values[random.nextInt(MoveModifier.values.length)];
      moves.add(CubeMove(face, modifier));
      twoAgoFace = previousFace;
      previousFace = face;
    }

    return (
      state: CubeState.solved().applyMoves(moves),
      scramble: List<CubeMove>.unmodifiable(moves),
    );
  }

  static bool _isOpposite(CubeFace a, CubeFace b) {
    return (a == CubeFace.up && b == CubeFace.down) ||
        (a == CubeFace.down && b == CubeFace.up) ||
        (a == CubeFace.left && b == CubeFace.right) ||
        (a == CubeFace.right && b == CubeFace.left) ||
        (a == CubeFace.front && b == CubeFace.back) ||
        (a == CubeFace.back && b == CubeFace.front);
  }

  static const int stickerCount = 54;

  /// All 12 edge slots in standard notation.
  static const List<EdgeSlot> edgeSlots = [
    // Up (White) edges
    EdgeSlot('UR', 5, 10, CubeFace.up, CubeFace.right),
    EdgeSlot('UF', 7, 19, CubeFace.up, CubeFace.front),
    EdgeSlot('UL', 3, 37, CubeFace.up, CubeFace.left),
    EdgeSlot('UB', 1, 46, CubeFace.up, CubeFace.back),
    // Middle layer (equatorial) edges
    EdgeSlot('FR', 23, 12, CubeFace.front, CubeFace.right),
    EdgeSlot('FL', 21, 41, CubeFace.front, CubeFace.left),
    EdgeSlot('BR', 48, 14, CubeFace.back, CubeFace.right),
    EdgeSlot('BL', 50, 39, CubeFace.back, CubeFace.left),
    // Down (Yellow) edges
    EdgeSlot('DF', 28, 25, CubeFace.down, CubeFace.front),
    EdgeSlot('DR', 32, 16, CubeFace.down, CubeFace.right),
    EdgeSlot('DB', 34, 52, CubeFace.down, CubeFace.back),
    EdgeSlot('DL', 30, 43, CubeFace.down, CubeFace.left),
  ];

  /// All 8 corner slots in standard notation.
  static const List<CornerSlot> cornerSlots = [
    // Up (White) corners
    CornerSlot('UFR', 8, 20, 9, CubeFace.up, CubeFace.front, CubeFace.right),
    CornerSlot('UFL', 6, 18, 38, CubeFace.up, CubeFace.front, CubeFace.left),
    CornerSlot('UBL', 0, 47, 36, CubeFace.up, CubeFace.back, CubeFace.left),
    CornerSlot('UBR', 2, 45, 11, CubeFace.up, CubeFace.back, CubeFace.right),
    // Down (Yellow) corners
    CornerSlot('DFR', 29, 26, 15, CubeFace.down, CubeFace.front, CubeFace.right),
    CornerSlot('DFL', 27, 24, 44, CubeFace.down, CubeFace.front, CubeFace.left),
    CornerSlot('DBL', 33, 53, 42, CubeFace.down, CubeFace.back, CubeFace.left),
    CornerSlot('DBR', 35, 51, 17, CubeFace.down, CubeFace.back, CubeFace.right),
  ];

  /// Adjacent sticker cycles for a 90° clockwise rotation of each face.
  ///
  /// Each list contains 4 triples `[a, b, c, d]` representing the cycle
  /// `a -> b -> c -> d -> a`.
  static const Map<CubeFace, List<List<int>>> _adjacentCycles = {
    CubeFace.up: [
      [18, 19, 20], // F top row
      [36, 37, 38], // L top row
      [45, 46, 47], // B top row
      [9, 10, 11], // R top row
    ],
    CubeFace.down: [
      [24, 25, 26], // F bottom row
      [15, 16, 17], // R bottom row
      [51, 52, 53], // B bottom row
      [42, 43, 44], // L bottom row
    ],
    CubeFace.front: [
      [6, 7, 8], // U bottom row
      [9, 12, 15], // R left col
      [29, 28, 27], // D top row (reversed)
      [44, 41, 38], // L right col (reversed)
    ],
    CubeFace.back: [
      [2, 1, 0], // U top row (reversed)
      [36, 39, 42], // L left col
      [33, 34, 35], // D bottom row
      [17, 14, 11], // R right col (reversed)
    ],
    CubeFace.right: [
      [8, 5, 2], // U right col (bottom to top)
      [45, 48, 51], // B left col (top to bottom)
      [35, 32, 29], // D right col (bottom to top)
      [26, 23, 20], // F right col (bottom to top)
    ],
    CubeFace.left: [
      [0, 3, 6], // U left col (top to bottom)
      [18, 21, 24], // F left col (top to bottom)
      [27, 30, 33], // D left col (top to bottom)
      [53, 50, 47], // B right col (bottom to top)
    ],
  };

  /// The 54 immutable sticker colors in `U, R, F, D, L, B` face order.
  final List<CubeColor> stickers;

  /// Gets the color at a global sticker [index] (`0..53`).
  CubeColor operator [](int index) => stickers[index];

  /// Returns the 9 stickers for a specific [face] in row-major order.
  List<CubeColor> faceStickers(CubeFace face) {
    final start = face.startIndex;
    return stickers.sublist(start, start + 9);
  }

  /// Returns the color of the center sticker for [face].
  CubeColor centerColor(CubeFace face) => stickers[face.centerIndex];

  /// Returns a new [CubeState] with a single sticker at [index] replaced.
  /// Used by manual color-picker edits and rescan corrections.
  CubeState withSticker(int index, CubeColor color) {
    if (index < 0 || index >= stickerCount) {
      throw RangeError.range(index, 0, stickerCount - 1, 'index');
    }
    final next = List<CubeColor>.of(stickers);
    next[index] = color;
    return CubeState._(next);
  }

  /// Returns a new [CubeState] with all 9 stickers of [face] replaced.
  CubeState withFace(CubeFace face, List<CubeColor> faceColors) {
    if (faceColors.length != 9) {
      throw ArgumentError.value(
        faceColors.length,
        'faceColors',
        'A face must have exactly 9 stickers.',
      );
    }
    final next = List<CubeColor>.of(stickers);
    final start = face.startIndex;
    for (var i = 0; i < 9; i++) {
      next[start + i] = faceColors[i];
    }
    return CubeState._(next);
  }

  /// Returns a new [CubeState] after applying a single [move].
  CubeState applyMove(CubeMove move) {
    final turns = move.modifier.quarterTurns;
    var current = List<CubeColor>.of(stickers);
    for (var t = 0; t < turns; t++) {
      current = _rotateFaceClockwise(current, move.face);
    }
    return CubeState._(current);
  }

  /// Returns a new [CubeState] after applying a sequence of [moves].
  CubeState applyMoves(Iterable<CubeMove> moves) {
    var current = List<CubeColor>.of(stickers);
    for (final move in moves) {
      final turns = move.modifier.quarterTurns;
      for (var t = 0; t < turns; t++) {
        current = _rotateFaceClockwise(current, move.face);
      }
    }
    return CubeState._(current);
  }

  /// Parses and applies a space-separated Singmaster algorithm string.
  CubeState applyAlgorithm(String algorithm) =>
      applyMoves(CubeMove.parseSequence(algorithm));

  static List<CubeColor> _rotateFaceClockwise(
    List<CubeColor> state,
    CubeFace face,
  ) {
    final next = List<CubeColor>.of(state);
    final b = face.startIndex;

    // Rotate the 9 stickers on the turned face 90° clockwise.
    next[b + 0] = state[b + 6];
    next[b + 1] = state[b + 3];
    next[b + 2] = state[b + 0];
    next[b + 3] = state[b + 7];
    next[b + 4] = state[b + 4];
    next[b + 5] = state[b + 1];
    next[b + 6] = state[b + 8];
    next[b + 7] = state[b + 5];
    next[b + 8] = state[b + 2];

    // Rotate the 4 adjacent strips of 3 stickers around the face.
    final cycle = _adjacentCycles[face]!;
    for (var s = 0; s < 4; s++) {
      final src = cycle[s];
      final dst = cycle[(s + 1) % 4];
      for (var i = 0; i < 3; i++) {
        next[dst[i]] = state[src[i]];
      }
    }

    return next;
  }

  /// True when every face is uniformly a single color.
  bool get isSolved {
    for (final face in CubeFace.values) {
      final center = centerColor(face);
      final start = face.startIndex;
      for (var i = 0; i < 9; i++) {
        if (stickers[start + i] != center) return false;
      }
    }
    return true;
  }

  /// True when the White (`U`) cross is solved and all 4 adjacent side-edge
  /// stickers match their respective center colors.
  bool get isWhiteCrossSolved {
    final uCenter = centerColor(CubeFace.up);
    for (final slot in edgeSlots.take(4)) {
      if (stickers[slot.indexA] != uCenter) return false;
      if (stickers[slot.indexB] != centerColor(slot.faceB)) return false;
    }
    return true;
  }

  /// True when the entire White (`U`) layer (cross + 4 corners + top-row side
  /// stickers) is solved.
  bool get isWhiteLayerSolved {
    if (!isWhiteCrossSolved) return false;
    final uCenter = centerColor(CubeFace.up);
    for (final slot in cornerSlots.take(4)) {
      if (stickers[slot.indexA] != uCenter) return false;
      if (stickers[slot.indexB] != centerColor(slot.faceB)) return false;
      if (stickers[slot.indexC] != centerColor(slot.faceC)) return false;
    }
    return true;
  }

  /// Validates sticker counts, center uniqueness, and basic color consistency.
  ///
  /// Note: Full group-theoretic solvability (edge/corner parity & orientation)
  /// is verified by `KociembaSolverService` via `cuber`'s `verify()`.
  CubeValidationResult validate() {
    final errors = <String>[];

    if (stickers.length != stickerCount) {
      errors.add('Expected $stickerCount stickers, found ${stickers.length}.');
      return CubeValidationResult(errors: errors);
    }

    // Check all 6 center colors are distinct.
    final centerCounts = <CubeColor, int>{};
    for (final face in CubeFace.values) {
      final color = centerColor(face);
      centerCounts[color] = (centerCounts[color] ?? 0) + 1;
    }
    if (centerCounts.length != 6) {
      errors.add(
        'Each face center must have a unique color '
        '(found ${centerCounts.length} distinct center colors).',
      );
    }

    // Check each color appears exactly 9 times.
    final counts = <CubeColor, int>{
      for (final color in CubeColor.values) color: 0,
    };
    for (final sticker in stickers) {
      counts[sticker] = (counts[sticker] ?? 0) + 1;
    }
    for (final entry in counts.entries) {
      if (entry.value != 9) {
        errors.add(
          '${entry.key.label} has ${entry.value} stickers (expected 9).',
        );
      }
    }

    return CubeValidationResult(errors: errors);
  }

  /// Converts this cube into the 54-character `U/R/F/D/L/B` string expected
  /// by `cuber`'s `Cube.from(...)` constructor.
  ///
  /// Colors are mapped dynamically from the cube's actual center stickers so
  /// any valid orientation is preserved.
  String toCuberString() {
    final colorToFace = <CubeColor, String>{};
    for (final face in CubeFace.values) {
      colorToFace[centerColor(face)] = face.code;
    }
    if (colorToFace.length != 6) {
      throw StateError(
        'Cannot convert to cuber format: duplicate center colors detected.',
      );
    }

    final buffer = StringBuffer();
    for (final sticker in stickers) {
      final code = colorToFace[sticker];
      if (code == null) {
        throw StateError('Sticker color $sticker does not match any center.');
      }
      buffer.write(code);
    }
    return buffer.toString();
  }

  /// Returns a compact 54-character string of color initials (`W, R, G, Y, O, B`).
  String toColorString() => stickers.map((c) => c.shortCode).join();

  /// Returns a visual multi-line ASCII net useful for debugging and test logs.
  String toAsciiNet() {
    String row(CubeFace face, int r) {
      final s = face.startIndex + r * 3;
      return '${stickers[s].shortCode} ${stickers[s + 1].shortCode} ${stickers[s + 2].shortCode}';
    }

    final b = StringBuffer();
    for (var r = 0; r < 3; r++) {
      b.writeln('      ${row(CubeFace.up, r)}');
    }
    for (var r = 0; r < 3; r++) {
      b.writeln(
        '${row(CubeFace.left, r)} ${row(CubeFace.front, r)} '
        '${row(CubeFace.right, r)} ${row(CubeFace.back, r)}',
      );
    }
    for (var r = 0; r < 3; r++) {
      b.writeln('      ${row(CubeFace.down, r)}');
    }
    return b.toString();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CubeState &&
          runtimeType == other.runtimeType &&
          listEquals(stickers, other.stickers);

  @override
  int get hashCode => Object.hashAll(stickers);

  @override
  String toString() => 'CubeState(${toColorString()})';
}
