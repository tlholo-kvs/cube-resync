import 'package:material_ui/material_ui.dart';

/// Playback control bar: Previous Step, Play/Pause, Next Step, Speed Slider
/// (0.5x – 2.0x), Scramble Cube, and Reset Cube.
class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.canStepBackward,
    required this.canStepForward,
    required this.isPlaying,
    required this.playbackSpeed,
    required this.onSpeedChanged,
    required this.onPrevious,
    required this.onTogglePlay,
    required this.onNext,
    required this.onScramble,
    required this.onReset,
  });

  final bool canStepBackward;
  final bool canStepForward;
  final bool isPlaying;
  final double playbackSpeed;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onScramble;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final speedLabel = '${playbackSpeed.toStringAsFixed(1)}x';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Previous Step',
                  onPressed: canStepBackward ? onPrevious : null,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: (canStepForward || isPlaying) ? onTogglePlay : null,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                    backgroundColor:
                        isPlaying ? scheme.tertiary : scheme.primary,
                    foregroundColor:
                        isPlaying ? scheme.onTertiary : scheme.onPrimary,
                  ),
                  icon: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    isPlaying ? 'Pause' : 'Play',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filledTonal(
                  tooltip: 'Next Step',
                  onPressed: canStepForward ? onNext : null,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  speedLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 14),
                    ),
                    child: Slider(
                      value: playbackSpeed.clamp(0.5, 2.0),
                      min: 0.5,
                      max: 2.0,
                      divisions: 3, // 0.5x, 1.0x, 1.5x, 2.0x
                      label: speedLabel,
                      onChanged: onSpeedChanged,
                    ),
                  ),
                ),
                Text(
                  '0.5x–2.0x',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onScramble,
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: const Text('Scramble Cube'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Reset Cube'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
