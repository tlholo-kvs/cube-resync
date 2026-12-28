import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_renderer.dart';

/// Fallback isometric 3D preview renderer standing in for `thermion_flutter`
/// (Filament PBR engine) when running in Web, Linux, or headless test builds.
///
/// Renders the `U` (top), `F` (left-front), and `R` (right-front) faces live
/// using pure Flutter `CustomPainter` with zero native C++ dependencies.
class ThermionPlaceholderRenderer implements CubeRenderer {
  const ThermionPlaceholderRenderer();

  @override
  String get rendererName => 'Isometric 3D Fallback (Thermion/Filament Stub)';

  @override
  bool get isHardware3D => false;

  @override
  Widget buildViewport({
    required BuildContext context,
    required CubeState state,
    Set<int> highlightedIndices = const {},
    CubeMove? activeMove,
    ValueChanged<int>? onStickerTap,
  }) {
    return Cube3dPlaceholderWidget(
      state: state,
      highlightedIndices: highlightedIndices,
      activeMove: activeMove,
    );
  }
}

/// Interactive-looking isometric 3D cube placeholder with a clear badge noting
/// where `thermion_flutter` Filament rendering mounts on Android.
class Cube3dPlaceholderWidget extends StatelessWidget {
  const Cube3dPlaceholderWidget({
    super.key,
    required this.state,
    this.highlightedIndices = const {},
    this.activeMove,
  });

  final CubeState state;
  final Set<int> highlightedIndices;
  final CubeMove? activeMove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 1.15,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: CustomPaint(
                painter: _IsometricCubePainter(
                  state: state,
                  highlightedIndices: highlightedIndices,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 8,
          right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.view_in_ar_rounded, size: 14, color: scheme.primary),
                const SizedBox(width: 5),
                Text(
                  'Thermion / Filament Slot (3D Preview)',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
        ),
        if (activeMove != null)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Next: ${activeMove!.notation}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
      ],
    );
  }
}

class _IsometricCubePainter extends CustomPainter {
  const _IsometricCubePainter({
    required this.state,
    required this.highlightedIndices,
  });

  final CubeState state;
  final Set<int> highlightedIndices;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / 6.2, size.height / 6.2);
    final origin = Offset(size.width / 2, size.height / 2);

    // Isometric basis vectors (30° tilt).
    const cos30 = 0.8660254;
    const sin30 = 0.5;
    final rightVec = Offset(cos30 * unit, -sin30 * unit); // +x (towards R)
    final leftVec = Offset(-cos30 * unit, -sin30 * unit); // +z (towards L)
    final downVec = Offset(0, unit); // -y (downwards)

    Offset project(double x, double y, double z) =>
        origin + rightVec * x + leftVec * z + downVec * y;

    // 1. Top face (U): row 0 is back (z=3->2), col 0 is left (x=0->1)
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final idx = CubeFace.up.stickerIndex(r, c);
        final x0 = (c - 1.5);
        final z0 = (1.5 - r);
        _drawQuad(
          canvas,
          [
            project(x0, -1.5, z0),
            project(x0 + 1, -1.5, z0),
            project(x0 + 1, -1.5, z0 - 1),
            project(x0, -1.5, z0 - 1),
          ],
          idx,
          shade: 1.0,
        );
      }
    }

    // 2. Front face (F): left-visible isometric wall
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final idx = CubeFace.front.stickerIndex(r, c);
        final x0 = (c - 1.5);
        final y0 = (r - 1.5);
        _drawQuad(
          canvas,
          [
            project(x0, y0, 1.5),
            project(x0 + 1, y0, 1.5),
            project(x0 + 1, y0 + 1, 1.5),
            project(x0, y0 + 1, 1.5),
          ],
          idx,
          shade: 0.94,
        );
      }
    }

    // 3. Right face (R): right-visible isometric wall
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final idx = CubeFace.right.stickerIndex(r, c);
        final z0 = (1.5 - c);
        final y0 = (r - 1.5);
        _drawQuad(
          canvas,
          [
            project(1.5, y0, z0),
            project(1.5, y0, z0 - 1),
            project(1.5, y0 + 1, z0 - 1),
            project(1.5, y0 + 1, z0),
          ],
          idx,
          shade: 0.84,
        );
      }
    }
  }

  void _drawQuad(
    Canvas canvas,
    List<Offset> corners,
    int globalIndex, {
    required double shade,
  }) {
    final center = Offset(
      corners.map((p) => p.dx).reduce((a, b) => a + b) / 4,
      corners.map((p) => p.dy).reduce((a, b) => a + b) / 4,
    );

    // Draw dark plastic base cell.
    final basePath = Path()..addPolygon(corners, true);
    canvas.drawPath(
      basePath,
      Paint()
        ..color = const Color(0xFF1A1C20)
        ..style = PaintingStyle.fill,
    );

    // Inset sticker slightly for crisp black Rubik's borders.
    final inset = corners
        .map((p) => Offset.lerp(center, p, 0.84)!)
        .toList(growable: false);
    final stickerPath = Path()..addPolygon(inset, true);

    final baseColor = Color(state[globalIndex].argb);
    final shaded = Color.fromARGB(
      255,
      (baseColor.r * 255 * shade).round().clamp(0, 255),
      (baseColor.g * 255 * shade).round().clamp(0, 255),
      (baseColor.b * 255 * shade).round().clamp(0, 255),
    );
    canvas.drawPath(
      stickerPath,
      Paint()
        ..color = shaded
        ..style = PaintingStyle.fill,
    );

    if (highlightedIndices.contains(globalIndex)) {
      canvas.drawPath(
        stickerPath,
        Paint()
          ..color = const Color(0xFF14B8A6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IsometricCubePainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.highlightedIndices != highlightedIndices;
  }
}
