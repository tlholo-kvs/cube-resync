import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_scanner_service.dart';
import '../domain/hsv_color_classifier.dart';

/// Pure-Dart mock & manual color-picker fallback implementation of
/// [CubeScannerService].
///
/// Works seamlessly on Web, Linux, cloud sandboxes, and unit tests without any
/// physical camera hardware or native OpenCV libraries.
class MockCubeScannerService implements CubeScannerService {
  MockCubeScannerService({
    CubeState? referenceState,
    this.classifier = const HsvColorClassifier(),
  }) : _referenceState = referenceState ?? CubeState.solved();

  CubeState _referenceState;
  final HsvColorClassifier classifier;

  /// Updates the simulated physical cube that [analyzeFrame] "sees".
  void setSimulatedPhysicalCube(CubeState state) {
    _referenceState = state;
  }

  @override
  String get backendName => 'Manual / Simulated Scanner Fallback';

  @override
  bool get supportsLiveCamera => false;

  @override
  Future<void> initialize() async {
    // No hardware camera initialization required in fallback mode.
  }

  @override
  Future<ScannedFaceResult?> analyzeFrame(
    CameraFramePayload frame, {
    required CubeFace targetFace,
  }) async {
    final colors = _referenceState.faceStickers(targetFace);
    return ScannedFaceResult(
      face: targetFace,
      colors: colors,
      hsvSamples: colors.map(_nominalHsvForColor).toList(growable: false),
      confidence: 1.0,
    );
  }

  @override
  ScannedFaceResult buildManualFace(CubeFace face, List<CubeColor> colors) {
    if (colors.length != 9) {
      throw ArgumentError.value(
        colors.length,
        'colors',
        'A face must contain exactly 9 colors.',
      );
    }
    return ScannedFaceResult(
      face: face,
      colors: List<CubeColor>.unmodifiable(colors),
      hsvSamples: colors.map(_nominalHsvForColor).toList(growable: false),
      confidence: 1.0,
      isManualOverride: true,
    );
  }

  @override
  Future<void> dispose() async {
    // Nothing to release in fallback mode.
  }

  static HsvSample _nominalHsvForColor(CubeColor color) {
    return switch (color) {
      CubeColor.white => const HsvSample(hue: 0, saturation: 10, value: 245),
      CubeColor.red => const HsvSample(hue: 2, saturation: 230, value: 210),
      CubeColor.orange => const HsvSample(hue: 14, saturation: 235, value: 240),
      CubeColor.yellow => const HsvSample(hue: 30, saturation: 225, value: 245),
      CubeColor.green => const HsvSample(hue: 62, saturation: 210, value: 185),
      CubeColor.blue => const HsvSample(hue: 110, saturation: 225, value: 215),
    };
  }
}
