import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/core/models/cube_color.dart';
import 'package:rubiks_cube_solver/core/models/cube_face.dart';
import 'package:rubiks_cube_solver/core/models/cube_state.dart';
import 'package:rubiks_cube_solver/features/scanner/data/camera_face_sampler.dart';
import 'package:rubiks_cube_solver/features/scanner/data/mock_cube_scanner_service.dart';
import 'package:rubiks_cube_solver/features/scanner/domain/cube_scanner_service.dart';
import 'package:rubiks_cube_solver/features/scanner/domain/hsv_color_classifier.dart';

void main() {
  group('HsvColorClassifier', () {
    const classifier = HsvColorClassifier();

    test(
      'classifies all 6 cube colors accurately including Red wrap-around',
      () {
        expect(
          classifier.classify(
            const HsvSample(hue: 10, saturation: 20, value: 230),
          ),
          CubeColor.white,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 2, saturation: 220, value: 200),
          ),
          CubeColor.red,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 175, saturation: 220, value: 200),
          ),
          CubeColor.red,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 15, saturation: 230, value: 230),
          ),
          CubeColor.orange,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 30, saturation: 210, value: 240),
          ),
          CubeColor.yellow,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 60, saturation: 200, value: 180),
          ),
          CubeColor.green,
        );
        expect(
          classifier.classify(
            const HsvSample(hue: 112, saturation: 220, value: 210),
          ),
          CubeColor.blue,
        );
      },
    );
  });

  test('calibrates noisy color samples against the six face centers', () {
    final target = CubeState.generateScramble(moveCount: 18, seed: 414).state;
    final scans = <CubeFace, ScannedFaceResult>{};
    for (final face in CubeFace.values) {
      final samples = target
          .faceStickers(face)
          .map(_sampleForColor)
          .toList(growable: false);
      scans[face] = ScannedFaceResult(
        face: face,
        colors: List.filled(9, CubeColor.white),
        hsvSamples: samples,
        confidence: 1,
      );
    }

    expect(
      const HsvColorClassifier().classify(
        const HsvSample(hue: 25, saturation: 225, value: 230),
      ),
      CubeColor.yellow,
    );
    final calibrated = calibrateScannedCube(scans);
    expect(calibrated, target);
    expect(calibrated.validate().isValid, isTrue);
  });

  group('MockCubeScannerService', () {
    test(
      'captures all 6 faces and reconstructs exact scrambled CubeState',
      () async {
        final target = CubeState.generateScramble(
          moveCount: 15,
          seed: 99,
        ).state;
        final scanner = MockCubeScannerService(referenceState: target);
        await scanner.initialize();

        final mockFrame = CameraFramePayload(
          width: 1,
          height: 1,
          format: CameraFrameFormat.mock,
          planes: [Uint8List(0)],
          bytesPerRow: const [0],
        );

        var progress = const CubeScanProgress.empty();
        for (final face in CubeFace.values) {
          final scanned = await scanner.analyzeFrame(
            mockFrame,
            targetFace: face,
          );
          expect(scanned, isNotNull);
          progress = progress.withFace(scanned!);
        }

        expect(progress.isComplete, isTrue);
        expect(progress.toCubeState(), target);
        await scanner.dispose();
      },
    );
  });
}

HsvSample _sampleForColor(CubeColor color) => switch (color) {
  CubeColor.white => const HsvSample(hue: 0, saturation: 18, value: 225),
  CubeColor.red => const HsvSample(hue: 3, saturation: 220, value: 210),
  CubeColor.green => const HsvSample(hue: 62, saturation: 205, value: 185),
  CubeColor.yellow => const HsvSample(hue: 33, saturation: 220, value: 230),
  CubeColor.orange => const HsvSample(hue: 25, saturation: 225, value: 230),
  CubeColor.blue => const HsvSample(hue: 110, saturation: 215, value: 205),
};
