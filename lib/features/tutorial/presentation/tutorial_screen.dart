import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cube_3d/presentation/cube_viewport_widget.dart';
import '../../scanner/presentation/rescan_sheet.dart';
import '../../solver/domain/solve_mode.dart';
import '../../solver/domain/solver_step.dart';
import '../application/cube_session_controller.dart';
import 'widgets/playback_controls.dart';
import 'widgets/stage_explanation_card.dart';

/// Main interactive Material 3 screen for CubeResync.
///
/// Features:
/// - Top live viewport (2D unfolded net & 3D Thermion/Filament placeholder)
/// - Always-available **"Rescan Cube"** action in case of any mistake mid-solve
/// - Toggle between **Quick Solve (Kociemba)** and **Beginner Tutorial (LBL)**
/// - Playback controls (Prev, Play/Pause, Next, Scramble, Reset)
/// - Bottom plain-English explanation card with move-by-move chips
class TutorialScreen extends ConsumerWidget {
  const TutorialScreen({super.key});

  Future<void> _openRescanSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = ref.read(cubeSessionProvider.notifier);
    controller.pause();
    final currentCube = ref.read(cubeSessionProvider).currentState;
    final rescanned = await RescanSheet.show(
      context,
      currentState: currentCube,
    );
    if (rescanned != null) {
      controller.applyRescannedCube(rescanned);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cube re-synced! Solution recalculated from your scan.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(cubeSessionProvider);
    final controller = ref.read(cubeSessionProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'CubeResync',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              session.rescanCount > 0
                  ? 'Solver & LBL Tutor • Rescanned ${session.rescanCount}×'
                  : 'Solver & Interactive Beginner Tutor',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _openRescanSheet(context, ref),
              icon: const Icon(Icons.document_scanner_rounded, size: 18),
              label: const Text('Rescan Cube'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mode toggle: Quick Solve (Kociemba) vs Beginner Tutorial (LBL)
              SegmentedButton<SolveMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: SolveMode.optimal,
                    icon: Icon(Icons.bolt_rounded, size: 18),
                    label: Text('Quick Solve (Kociemba)'),
                  ),
                  ButtonSegment(
                    value: SolveMode.beginner,
                    icon: Icon(Icons.school_rounded, size: 18),
                    label: Text('Beginner Tutorial (LBL)'),
                  ),
                ],
                selected: {session.solveMode},
                onSelectionChanged: (selection) =>
                    controller.setSolveMode(selection.first),
              ),
              if (session.solveMode == SolveMode.beginner) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: 7,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final stage = TutorialStage.values[index + 1];
                      final isActive = session.currentStep?.stage == stage;
                      final isDone = session.currentStep != null &&
                          session.currentStep!.stage.order > stage.order;
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                        padding: EdgeInsets.zero,
                        label: Text(
                          '${stage.order}. ${_shortStageLabel(stage)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        avatar: isDone
                            ? const Icon(Icons.check_rounded, size: 14)
                            : null,
                        selected: isActive,
                        onSelected: (_) => controller.jumpToStage(stage),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 10),
              // Top viewport: live 2D net or animated 3D Filament/Thermion cube
              Expanded(
                flex: 5,
                child: CubeViewportWidget(
                  state: session.currentState,
                  mode: session.viewportMode,
                  onModeChanged: controller.setViewportMode,
                  highlightedIndices: session.highlightedStickerIndices,
                  activeMove: session.nextMove,
                  moveAnimation: session.lastMoveAnimation,
                  playbackSpeed: session.playbackSpeed,
                  onStickerTap: (_) => _openRescanSheet(context, ref),
                ),
              ),
              const SizedBox(height: 10),
              // Playback controls + speed slider
              PlaybackControls(
                canStepBackward: session.canStepBackward,
                canStepForward: session.canStepForward,
                isPlaying: session.isPlaying,
                playbackSpeed: session.playbackSpeed,
                onSpeedChanged: controller.setPlaybackSpeed,
                onPrevious: controller.previousStep,
                onTogglePlay: controller.togglePlayPause,
                onNext: controller.nextStep,
                onScramble: () => controller.scrambleCube(),
                onReset: controller.resetCube,
              ),
              const SizedBox(height: 10),
              // Bottom stage explanation card
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  child: StageExplanationCard(
                    step: session.currentStep,
                    stepIndex: session.currentStepIndex,
                    totalSteps: session.solveResult.steps.length,
                    movesAppliedInStep: session.movesAppliedInStep,
                    errorMessage: session.solveResult.errorMessage,
                    onRescanPressed: () => _openRescanSheet(context, ref),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _shortStageLabel(TutorialStage stage) {
    return switch (stage) {
      TutorialStage.whiteCross => 'White Cross',
      TutorialStage.whiteCorners => 'White Corners',
      TutorialStage.middleLayer => 'Middle Layer',
      TutorialStage.yellowCross => 'Yellow Cross',
      TutorialStage.yellowEdges => 'Yellow Edges',
      TutorialStage.yellowCornersPosition => 'Pos. Corners',
      TutorialStage.yellowCornersOrientation => 'Twist Corners',
      TutorialStage.optimal => 'Optimal',
    };
  }
}
