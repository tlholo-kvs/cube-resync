import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_renderer.dart';
import 'cube_2d_net_widget.dart';
import 'thermion_cube_widget.dart';

/// Unified top viewport hosting both the interactive 2D unfolded net and the
/// animated 3D Filament/Thermion Rubik's Cube behind the abstract [CubeRenderer].
class CubeViewportWidget extends StatelessWidget {
  const CubeViewportWidget({
    super.key,
    required this.state,
    required this.mode,
    required this.onModeChanged,
    this.highlightedIndices = const {},
    this.activeMove,
    this.moveAnimation,
    this.playbackSpeed = 1.0,
    this.onStickerTap,
    this.netRenderer = const Cube2dNetRenderer(),
    this.renderer3d,
  });

  final CubeState state;
  final CubeViewportMode mode;
  final ValueChanged<CubeViewportMode> onModeChanged;
  final Set<int> highlightedIndices;
  final CubeMove? activeMove;
  final CubeMoveAnimation? moveAnimation;
  final double playbackSpeed;
  final ValueChanged<int>? onStickerTap;
  final CubeRenderer netRenderer;
  final CubeRenderer? renderer3d;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeRenderer = mode == CubeViewportMode.net2d
        ? netRenderer
        : (renderer3d ??
            ThermionCubeRenderer(
              moveAnimation: moveAnimation,
              playbackSpeed: playbackSpeed,
              preferSoftwareFallback:
                  defaultTargetPlatform == TargetPlatform.android,
            ));

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                Icon(
                  state.isSolved
                      ? Icons.check_circle_rounded
                      : Icons.grid_view_rounded,
                  size: 18,
                  color: state.isSolved ? const Color(0xFF16A34A) : scheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  state.isSolved ? 'Solved' : 'Live Cube View',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                SegmentedButton<CubeViewportMode>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: WidgetStateProperty.all(
                      const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
                  segments: [
                    for (final m in CubeViewportMode.values)
                      ButtonSegment(
                        value: m,
                        label: Text(
                          m.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (selection) =>
                      onModeChanged(selection.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(mode),
                child: activeRenderer.buildViewport(
                  context: context,
                  state: state,
                  highlightedIndices: highlightedIndices,
                  activeMove: activeMove,
                  onStickerTap: onStickerTap,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
