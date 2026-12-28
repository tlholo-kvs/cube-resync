import 'package:flutter/foundation.dart';

import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_state.dart';
import 'hsv_color_classifier.dart';

/// Raw camera image pixel format produced by the `camera` plugin.
enum CameraFrameFormat {
  /// Android default CameraX/Camera2 multi-plane format.
  yuv420,

  /// iOS / Desktop packed BGRA format.
  bgra8888,

  /// Synthetic test frame for Web/Linux/unit tests without hardware.
  mock,
}

/// Platform-agnostic container for a single camera image frame so our scanner
/// interfaces never leak `dart:ui`, `camera`, or `opencv_dart` types upward.
@immutable
class CameraFramePayload {
  const CameraFramePayload({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    required this.bytesPerRow,
  });

  final int width;
  final int height;
  final CameraFrameFormat format;
  final List<Uint8List> planes;
  final List<int> bytesPerRow;
}

/// Result of analyzing one camera frame for a single 3x3 cube face.
@immutable
class ScannedFaceResult {
  const ScannedFaceResult({
    required this.face,
    required this.colors,
    required this.hsvSamples,
    required this.confidence,
    this.isManualOverride = false,
  }) : assert(colors.length == 9);

  final CubeFace face;
  final List<CubeColor> colors;
  final List<HsvSample> hsvSamples;

  /// Normalized confidence score (`0.0..1.0`) from contour grid detection.
  final double confidence;

  /// True when the user corrected or entered this face manually.
  final bool isManualOverride;
}

/// Tracks which faces have been captured during an initial scan or mid-solve
/// rescan session.
@immutable
class CubeScanProgress {
  const CubeScanProgress({
    required this.capturedFaces,
  });

  const CubeScanProgress.empty() : capturedFaces = const {};

  final Map<CubeFace, ScannedFaceResult> capturedFaces;

  bool get isComplete => capturedFaces.length == CubeFace.values.length;

  int get capturedCount => capturedFaces.length;

  CubeFace? get nextMissingFace {
    for (final face in CubeFace.values) {
      if (!capturedFaces.containsKey(face)) return face;
    }
    return null;
  }

  CubeScanProgress withFace(ScannedFaceResult result) {
    return CubeScanProgress(
      capturedFaces: {...capturedFaces, result.face: result},
    );
  }

  /// Builds a [CubeState] once all 6 faces are captured, falling back to
  /// [fallbackState] for any uncaptured face during partial mid-solve rescans.
  CubeState toCubeState({CubeState? fallbackState}) {
    var state = fallbackState ?? CubeState.solved();
    for (final entry in capturedFaces.entries) {
      state = state.withFace(entry.key, entry.value.colors);
    }
    return state;
  }
}

/// Abstract computer-vision scanner contract supporting both real Android
/// OpenCV camera scanning and manual/mock fallbacks on Web/Linux/CI.
abstract interface class CubeScannerService {
  /// Human-readable name of this scanner backend.
  String get backendName;

  /// True when live camera frame processing is available on this platform.
  bool get supportsLiveCamera;

  /// Prepares camera/vision resources before starting a scan or rescan session.
  Future<void> initialize();

  /// Analyzes a single raw [frame] for the expected [targetFace].
  /// Returns `null` when no stable 3x3 grid contour is detected.
  Future<ScannedFaceResult?> analyzeFrame(
    CameraFramePayload frame, {
    required CubeFace targetFace,
  });

  /// Creates a manual/override scan result for one face (used by the manual
  /// color-picker fallback and mid-solve mistake correction).
  ScannedFaceResult buildManualFace(CubeFace face, List<CubeColor> colors);

  /// Releases camera/OpenCV native buffers.
  Future<void> dispose();
}
