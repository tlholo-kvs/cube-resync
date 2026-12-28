import 'package:material_ui/material_ui.dart';

import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_renderer.dart';

/// Pure-Flutter unfolded 2D net renderer displaying all 54 stickers live.
///
/// Layout:
/// ```
///      [ U ]
/// [ L ][ F ][ R ][ B ]
///      [ D ]
/// ```
class Cube2dNetRenderer implements CubeRenderer {
  const Cube2dNetRenderer();

  @override
  String get rendererName => 'Interactive 2D Net Renderer';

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
    return Cube2dNetWidget(
      state: state,
      highlightedIndices: highlightedIndices,
      activeMove: activeMove,
      onStickerTap: onStickerTap,
    );
  }
}

/// Interactive unfolded 2D net widget supporting target-piece highlighting
/// and tap-to-inspect/edit stickers.
class Cube2dNetWidget extends StatelessWidget {
  const Cube2dNetWidget({
    super.key,
    required this.state,
    this.highlightedIndices = const {},
    this.activeMove,
    this.onStickerTap,
    this.showFaceLabels = true,
  });

  final CubeState state;
  final Set<int> highlightedIndices;
  final CubeMove? activeMove;
  final ValueChanged<int>? onStickerTap;
  final bool showFaceLabels;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 360;
        final maxH =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 260;

        // 4 faces wide x 3 faces tall, plus inter-face spacing.
        final faceSizeFromW = (maxW - 32) / 4;
        final faceSizeFromH = (maxH - 24) / 3;
        final faceSize =
            (faceSizeFromW < faceSizeFromH ? faceSizeFromW : faceSizeFromH)
                .clamp(48.0, 128.0);
        const gap = 6.0;

        return Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top row: [ ][ U ][ ][ ]
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: faceSize + gap),
                    _FaceGrid(
                      face: CubeFace.up,
                      state: state,
                      size: faceSize,
                      highlightedIndices: highlightedIndices,
                      isActiveFace: activeMove?.face == CubeFace.up,
                      onStickerTap: onStickerTap,
                      showLabel: showFaceLabels,
                    ),
                    SizedBox(width: (faceSize + gap) * 2),
                  ],
                ),
                const SizedBox(height: gap),
                // Middle row: [ L ][ F ][ R ][ B ]
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final face in const [
                      CubeFace.left,
                      CubeFace.front,
                      CubeFace.right,
                      CubeFace.back,
                    ]) ...[
                      _FaceGrid(
                        face: face,
                        state: state,
                        size: faceSize,
                        highlightedIndices: highlightedIndices,
                        isActiveFace: activeMove?.face == face,
                        onStickerTap: onStickerTap,
                        showLabel: showFaceLabels,
                      ),
                      if (face != CubeFace.back) const SizedBox(width: gap),
                    ],
                  ],
                ),
                const SizedBox(height: gap),
                // Bottom row: [ ][ D ][ ][ ]
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: faceSize + gap),
                    _FaceGrid(
                      face: CubeFace.down,
                      state: state,
                      size: faceSize,
                      highlightedIndices: highlightedIndices,
                      isActiveFace: activeMove?.face == CubeFace.down,
                      onStickerTap: onStickerTap,
                      showLabel: showFaceLabels,
                    ),
                    SizedBox(width: (faceSize + gap) * 2),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FaceGrid extends StatelessWidget {
  const _FaceGrid({
    required this.face,
    required this.state,
    required this.size,
    required this.highlightedIndices,
    required this.isActiveFace,
    required this.onStickerTap,
    required this.showLabel,
  });

  final CubeFace face;
  final CubeState state;
  final double size;
  final Set<int> highlightedIndices;
  final bool isActiveFace;
  final ValueChanged<int>? onStickerTap;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cellGap = (size * 0.04).clamp(1.5, 3.0);
    final pad = (size * 0.05).clamp(2.0, 4.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C20),
        borderRadius: BorderRadius.circular(size * 0.1),
        border: Border.all(
          color: isActiveFace ? scheme.primary : const Color(0xFF2E323A),
          width: isActiveFace ? 2.5 : 1.0,
        ),
        boxShadow: isActiveFace
            ? [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.35),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: Column(
        children: [
          for (var row = 0; row < 3; row++) ...[
            Expanded(
              child: Row(
                children: [
                  for (var col = 0; col < 3; col++) ...[
                    Expanded(
                      child: _StickerTile(
                        globalIndex: face.stickerIndex(row, col),
                        face: face,
                        isCenter: row == 1 && col == 1,
                        cubeState: state,
                        isHighlighted: highlightedIndices
                            .contains(face.stickerIndex(row, col)),
                        showLabel: showLabel,
                        onTap: onStickerTap,
                      ),
                    ),
                    if (col < 2) SizedBox(width: cellGap),
                  ],
                ],
              ),
            ),
            if (row < 2) SizedBox(height: cellGap),
          ],
        ],
      ),
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.globalIndex,
    required this.face,
    required this.isCenter,
    required this.cubeState,
    required this.isHighlighted,
    required this.showLabel,
    required this.onTap,
  });

  final int globalIndex;
  final CubeFace face;
  final bool isCenter;
  final CubeState cubeState;
  final bool isHighlighted;
  final bool showLabel;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final cubeColor = cubeState[globalIndex];
    final tileColor = Color(cubeColor.argb);
    final labelColor = Color(cubeColor.onColorArgb);

    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(4),
        border: isHighlighted
            ? Border.all(color: const Color(0xFF14B8A6), width: 2.5)
            : Border.all(color: Colors.black26, width: 0.6),
        boxShadow: isHighlighted
            ? [
                BoxShadow(
                  color: const Color(0xFF14B8A6).withValues(alpha: 0.65),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
      child: Center(
        child: isCenter && showLabel
            ? Text(
                face.code,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              )
            : isHighlighted
                ? Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: labelColor.withValues(alpha: 0.8),
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
      ),
    );

    if (onTap == null) return tile;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap!(globalIndex),
      child: tile,
    );
  }
}
