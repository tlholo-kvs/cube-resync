import 'cube_face.dart';

/// Standard Western color scheme mapped to the default solved faces:
/// - U = White
/// - R = Red
/// - F = Green
/// - D = Yellow
/// - L = Orange
/// - B = Blue
enum CubeColor {
  white('W', 'White', 0xFFF8F9FA, 0xFF1F2937, CubeFace.up),
  red('R', 'Red', 0xFFD92D20, 0xFFFFFFFF, CubeFace.right),
  green('G', 'Green', 0xFF16A34A, 0xFFFFFFFF, CubeFace.front),
  yellow('Y', 'Yellow', 0xFFFACC15, 0xFF1F2937, CubeFace.down),
  orange('O', 'Orange', 0xFFF97316, 0xFFFFFFFF, CubeFace.left),
  blue('B', 'Blue', 0xFF2563EB, 0xFFFFFFFF, CubeFace.back);

  const CubeColor(
    this.shortCode,
    this.label,
    this.argb,
    this.onColorArgb,
    this.defaultFace,
  );

  /// Single-character color initial (`W`, `R`, `G`, `Y`, `O`, `B`).
  final String shortCode;

  /// Human-readable color name.
  final String label;

  /// Pure ARGB hex value for rendering (no Flutter dependency in core models).
  final int argb;

  /// Contrasting foreground ARGB hex value for labels placed on top of this sticker.
  final int onColorArgb;

  /// Face that holds this color in the default solved orientation.
  final CubeFace defaultFace;

  /// Returns the default solved color for a given [face].
  static CubeColor forFace(CubeFace face) {
    return switch (face) {
      CubeFace.up => CubeColor.white,
      CubeFace.right => CubeColor.red,
      CubeFace.front => CubeColor.green,
      CubeFace.down => CubeColor.yellow,
      CubeFace.left => CubeColor.orange,
      CubeFace.back => CubeColor.blue,
    };
  }

  /// Parses a color from its short code (`W`, `R`, `G`, `Y`, `O`, `B`).
  static CubeColor fromShortCode(String code) {
    final upper = code.toUpperCase();
    for (final color in CubeColor.values) {
      if (color.shortCode == upper) return color;
    }
    throw ArgumentError.value(code, 'code', 'Invalid cube color code.');
  }
}
