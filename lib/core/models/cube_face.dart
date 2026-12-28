/// Standard face notation following WCA and Kociemba (`cuber`) order:
/// U (Up), R (Right), F (Front), D (Down), L (Left), B (Back).
enum CubeFace {
  up('U', 'Up', 0),
  right('R', 'Right', 1),
  front('F', 'Front', 2),
  down('D', 'Down', 3),
  left('L', 'Left', 4),
  back('B', 'Back', 5);

  const CubeFace(this.code, this.label, this.faceIndex);

  /// Single-letter standard notation (`U`, `R`, `F`, `D`, `L`, `B`).
  final String code;

  /// Human-readable face name.
  final String label;

  /// Zero-based index of this face in the 54-sticker array (each face has 9 stickers).
  final int faceIndex;

  /// First sticker index for this face in the 54-sticker array.
  int get startIndex => faceIndex * 9;

  /// Index of the fixed center sticker for this face.
  int get centerIndex => startIndex + 4;

  /// Returns the global 0..53 index for a local facelet [row] (0..2) and [col] (0..2).
  int stickerIndex(int row, int col) {
    assert(row >= 0 && row < 3 && col >= 0 && col < 3);
    return startIndex + row * 3 + col;
  }

  /// Parses a single-letter face code (`U`, `R`, `F`, `D`, `L`, `B`).
  static CubeFace fromCode(String code) {
    final upper = code.toUpperCase();
    for (final face in CubeFace.values) {
      if (face.code == upper) return face;
    }
    throw ArgumentError.value(code, 'code', 'Invalid Rubik\'s cube face code.');
  }
}
