import 'package:flutter/widgets.dart';

import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';

/// Available visualization backends for the cube viewport.
enum CubeViewportMode {
  net2d('2D Net'),
  preview3d('3D Cube');

  const CubeViewportMode(this.label);

  final String label;
}

/// Immutable event emitted whenever a single move should animate on the 3D cube.
@immutable
class CubeMoveAnimation {
  const CubeMoveAnimation({
    required this.id,
    required this.move,
    required this.stateBefore,
    required this.stateAfter,
  });

  /// Monotonically increasing sequence ID so identical back-to-back moves still
  /// trigger animations reliably.
  final int id;
  final CubeMove move;
  final CubeState stateBefore;
  final CubeState stateAfter;
}

/// Abstract renderer contract so the tutorial UI can seamlessly swap between
/// the pure-Flutter unfolded 2D net and the interactive Filament 3D renderer.
abstract interface class CubeRenderer {
  String get rendererName;

  bool get isHardware3D;

  Widget buildViewport({
    required BuildContext context,
    required CubeState state,
    Set<int> highlightedIndices,
    CubeMove? activeMove,
    ValueChanged<int>? onStickerTap,
  });
}
