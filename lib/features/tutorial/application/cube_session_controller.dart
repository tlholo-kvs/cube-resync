import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../../cube_3d/domain/cube_renderer.dart';
import '../../solver/application/solver_providers.dart';
import '../../solver/domain/solve_mode.dart';
import '../../solver/domain/solver_step.dart';

/// Immutable UI state for an active solving/tutorial session.
@immutable
class CubeSessionState {
  const CubeSessionState({
    required this.currentState,
    required this.initialState,
    required this.solveMode,
    required this.viewportMode,
    required this.solveResult,
    required this.currentStepIndex,
    required this.movesAppliedInStep,
    required this.isPlaying,
    required this.lastScramble,
    required this.rescanCount,
    this.lastMoveAnimation,
    this.playbackSpeed = 1.0,
  });

  /// Live cube state reflecting every move applied up to the current cursor.
  final CubeState currentState;

  /// Starting state of the active solve (scrambled or most recently rescanned).
  final CubeState initialState;

  final SolveMode solveMode;
  final CubeViewportMode viewportMode;
  final SolveResult solveResult;

  /// Zero-based index into [solveResult.steps].
  final int currentStepIndex;

  /// Number of moves already executed within the current [SolverStep].
  final int movesAppliedInStep;

  final bool isPlaying;
  final List<CubeMove> lastScramble;

  /// Tracks how many times the user used mid-solve rescan recovery.
  final int rescanCount;

  /// Latest animated move event consumed by the 3D Filament/software renderer.
  final CubeMoveAnimation? lastMoveAnimation;

  /// Playback speed multiplier (`0.5` slow, `1.0` normal, `2.0` fast).
  final double playbackSpeed;

  SolverStep? get currentStep {
    if (solveResult.steps.isEmpty) return null;
    final idx = currentStepIndex.clamp(0, solveResult.steps.length - 1);
    return solveResult.steps[idx];
  }

  CubeMove? get nextMove {
    final step = currentStep;
    if (step == null || movesAppliedInStep >= step.moves.length) return null;
    return step.moves[movesAppliedInStep];
  }

  bool get canStepBackward => currentStepIndex > 0 || movesAppliedInStep > 0;

  bool get canStepForward {
    final step = currentStep;
    if (step == null) return false;
    if (movesAppliedInStep < step.moves.length) return true;
    return currentStepIndex < solveResult.steps.length - 1;
  }

  Set<int> get highlightedStickerIndices {
    final step = currentStep;
    if (step == null) return const {};
    return step.targetStickerIndices.toSet();
  }

  CubeSessionState copyWith({
    CubeState? currentState,
    CubeState? initialState,
    SolveMode? solveMode,
    CubeViewportMode? viewportMode,
    SolveResult? solveResult,
    int? currentStepIndex,
    int? movesAppliedInStep,
    bool? isPlaying,
    List<CubeMove>? lastScramble,
    int? rescanCount,
    CubeMoveAnimation? lastMoveAnimation,
    bool clearLastMoveAnimation = false,
    double? playbackSpeed,
  }) {
    return CubeSessionState(
      currentState: currentState ?? this.currentState,
      initialState: initialState ?? this.initialState,
      solveMode: solveMode ?? this.solveMode,
      viewportMode: viewportMode ?? this.viewportMode,
      solveResult: solveResult ?? this.solveResult,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      movesAppliedInStep: movesAppliedInStep ?? this.movesAppliedInStep,
      isPlaying: isPlaying ?? this.isPlaying,
      lastScramble: lastScramble ?? this.lastScramble,
      rescanCount: rescanCount ?? this.rescanCount,
      lastMoveAnimation: clearLastMoveAnimation
          ? null
          : (lastMoveAnimation ?? this.lastMoveAnimation),
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}

/// Manages cube state, dual solving modes, playback cursor, and anytime rescan
/// recovery.
class CubeSessionController extends Notifier<CubeSessionState> {
  Timer? _playTimer;
  int _animationSeq = 0;

  @override
  CubeSessionState build() {
    ref.onDispose(_stopTimer);

    // Start with an inviting deterministic scramble so the tutorial UI is
    // immediately interactive on first load.
    final initial = CubeState.generateScramble(moveCount: 10, seed: 42);
    final mode = SolveMode.beginner;
    final result = _solveForMode(initial.state, mode);

    return CubeSessionState(
      currentState: initial.state,
      initialState: initial.state,
      solveMode: mode,
      viewportMode: CubeViewportMode.net2d,
      solveResult: result,
      currentStepIndex: 0,
      movesAppliedInStep: 0,
      isPlaying: false,
      lastScramble: initial.scramble,
      rescanCount: 0,
    );
  }

  SolveResult _solveForMode(CubeState cube, SolveMode mode) {
    return switch (mode) {
      SolveMode.optimal => ref.read(kociembaSolverProvider).solve(cube),
      SolveMode.beginner => ref.read(beginnerLblSolverProvider).solve(cube),
    };
  }

  void _stopTimer() {
    _playTimer?.cancel();
    _playTimer = null;
  }

  void setViewportMode(CubeViewportMode mode) {
    state = state.copyWith(viewportMode: mode);
  }

  /// Updates the playback speed multiplier (`0.5`..`2.0`) and rescales the
  /// active auto-play timer smoothly if currently playing.
  void setPlaybackSpeed(double speed) {
    final clamped = speed.clamp(0.5, 2.0);
    state = state.copyWith(playbackSpeed: clamped);
    if (state.isPlaying) {
      _restartPlayTimer();
    }
  }

  /// Toggles between Quick Solve (Kociemba) and Beginner Tutorial (LBL),
  /// re-solving from the **current live cube state** so progress is preserved.
  void setSolveMode(SolveMode mode) {
    if (state.solveMode == mode) return;
    _stopTimer();
    final result = _solveForMode(state.currentState, mode);
    state = state.copyWith(
      solveMode: mode,
      initialState: state.currentState,
      solveResult: result,
      currentStepIndex: 0,
      movesAppliedInStep: 0,
      isPlaying: false,
      clearLastMoveAnimation: true,
    );
  }

  /// Generates a fresh random scramble and computes a new solution.
  void scrambleCube({int moveCount = 14}) {
    _stopTimer();
    final generated = CubeState.generateScramble(moveCount: moveCount);
    final result = _solveForMode(generated.state, state.solveMode);
    state = state.copyWith(
      currentState: generated.state,
      initialState: generated.state,
      solveResult: result,
      currentStepIndex: 0,
      movesAppliedInStep: 0,
      isPlaying: false,
      lastScramble: generated.scramble,
      clearLastMoveAnimation: true,
    );
  }

  /// Resets the cube back to a clean solved state.
  void resetCube() {
    _stopTimer();
    final solved = CubeState.solved();
    final result = _solveForMode(solved, state.solveMode);
    state = state.copyWith(
      currentState: solved,
      initialState: solved,
      solveResult: result,
      currentStepIndex: 0,
      movesAppliedInStep: 0,
      isPlaying: false,
      lastScramble: const [],
      clearLastMoveAnimation: true,
    );
  }

  /// Replaces the cube state with a freshly scanned (or manually corrected)
  /// state at ANY time during solving and immediately recalculates the path.
  void applyRescannedCube(CubeState rescannedState) {
    _stopTimer();
    final result = _solveForMode(rescannedState, state.solveMode);
    state = state.copyWith(
      currentState: rescannedState,
      initialState: rescannedState,
      solveResult: result,
      currentStepIndex: 0,
      movesAppliedInStep: 0,
      isPlaying: false,
      rescanCount: state.rescanCount + 1,
      clearLastMoveAnimation: true,
    );
  }

  /// Jumps directly to the first sub-step of [stage] in Beginner LBL mode.
  void jumpToStage(TutorialStage stage) {
    final idx = state.solveResult.steps.indexWhere((s) => s.stage == stage);
    if (idx == -1) return;
    _stopTimer();
    final targetStep = state.solveResult.steps[idx];
    state = state.copyWith(
      currentStepIndex: idx,
      movesAppliedInStep: 0,
      currentState: targetStep.startState,
      isPlaying: false,
      clearLastMoveAnimation: true,
    );
  }

  /// Advances by a single move (or into the next tutorial step).
  void nextStep() {
    final step = state.currentStep;
    if (step == null) return;

    if (state.movesAppliedInStep < step.moves.length) {
      final move = step.moves[state.movesAppliedInStep];
      final before = state.currentState;
      final after = before.applyMove(move);
      state = state.copyWith(
        currentState: after,
        movesAppliedInStep: state.movesAppliedInStep + 1,
        lastMoveAnimation: CubeMoveAnimation(
          id: ++_animationSeq,
          move: move,
          stateBefore: before,
          stateAfter: after,
        ),
      );
      if (!state.canStepForward && state.isPlaying) {
        pause();
      }
      return;
    }

    if (state.currentStepIndex < state.solveResult.steps.length - 1) {
      final nextIdx = state.currentStepIndex + 1;
      final nextStep = state.solveResult.steps[nextIdx];
      state = state.copyWith(
        currentStepIndex: nextIdx,
        movesAppliedInStep: 0,
        currentState: nextStep.startState,
        clearLastMoveAnimation: true,
      );
    } else if (state.isPlaying) {
      pause();
    }
  }

  /// Rewinds by a single move (or jumps to the end of the previous step).
  void previousStep() {
    _stopTimer();
    final step = state.currentStep;
    if (step == null) return;

    if (state.movesAppliedInStep > 0) {
      final undoneMove = step.moves[state.movesAppliedInStep - 1];
      final newMovesCount = state.movesAppliedInStep - 1;
      final before = state.currentState;
      final after = step.startState.applyMoves(step.moves.take(newMovesCount));
      state = state.copyWith(
        movesAppliedInStep: newMovesCount,
        currentState: after,
        isPlaying: false,
        lastMoveAnimation: CubeMoveAnimation(
          id: ++_animationSeq,
          move: undoneMove.inverse,
          stateBefore: before,
          stateAfter: after,
        ),
      );
      return;
    }

    if (state.currentStepIndex > 0) {
      final prevIdx = state.currentStepIndex - 1;
      final prevStep = state.solveResult.steps[prevIdx];
      state = state.copyWith(
        currentStepIndex: prevIdx,
        movesAppliedInStep: prevStep.moves.length,
        currentState: prevStep.endState,
        isPlaying: false,
        clearLastMoveAnimation: true,
      );
    }
  }

  /// Starts or pauses automatic step-by-step move playback.
  void togglePlayPause() {
    if (state.isPlaying) {
      pause();
    } else {
      play();
    }
  }

  void play() {
    if (!state.canStepForward) return;
    state = state.copyWith(isPlaying: true);
    _restartPlayTimer();
  }

  void _restartPlayTimer() {
    _stopTimer();
    _scheduleNextMove();
  }

  void _scheduleNextMove() {
    final interval = Duration(
      milliseconds: (650 / state.playbackSpeed).round().clamp(240, 1500),
    );
    _playTimer = Timer(interval, () {
      _playTimer = null;
      if (!state.canStepForward) {
        pause();
      } else {
        nextStep();
        if (state.isPlaying) {
          _scheduleNextMove();
        }
      }
    });
  }

  void pause() {
    _stopTimer();
    if (state.isPlaying) {
      state = state.copyWith(isPlaying: false);
    }
  }
}

/// Global Riverpod provider for the active Rubik's Cube solving/tutorial session.
final cubeSessionProvider =
    NotifierProvider<CubeSessionController, CubeSessionState>(
      CubeSessionController.new,
    );
