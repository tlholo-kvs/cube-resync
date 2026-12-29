import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_scanner_service.dart';
import '../domain/hsv_color_classifier.dart';

ScannedFaceResult sampleCameraFace({
  required CameraImage image,
  required CameraDescription camera,
  required DeviceOrientation deviceOrientation,
  required CubeFace face,
  HsvColorClassifier classifier = const HsvColorClassifier(),
}) {
  if (image.format.group != ImageFormatGroup.yuv420 ||
      image.planes.length < 3) {
    throw UnsupportedError('This camera image format is not supported.');
  }

  final rotation =
      (camera.sensorOrientation -
          _orientationDegrees(deviceOrientation) +
          360) %
      360;
  if (rotation % 90 != 0) {
    throw UnsupportedError('The camera image has an unsupported orientation.');
  }

  final orientedWidth = rotation % 180 == 0 ? image.width : image.height;
  final orientedHeight = rotation % 180 == 0 ? image.height : image.width;
  final side = math.min(orientedWidth, orientedHeight) * 0.72;
  final left = (orientedWidth - side) / 2;
  final top = (orientedHeight - side) / 2;
  final cellSize = side / 3;
  final samples = <HsvSample>[];
  final colors = <CubeColor>[];
  var totalConfidence = 0.0;

  for (var row = 0; row < 3; row++) {
    for (var col = 0; col < 3; col++) {
      final reds = <int>[];
      final greens = <int>[];
      final blues = <int>[];
      final colorCounts = <CubeColor, int>{};
      for (var sampleY = 0; sampleY < 5; sampleY++) {
        for (var sampleX = 0; sampleX < 5; sampleX++) {
          final x = left + (col + 0.35 + sampleX * 0.075) * cellSize;
          final y = top + (row + 0.35 + sampleY * 0.075) * cellSize;
          final (rawX, rawY) = _toRawCoordinates(
            x.round(),
            y.round(),
            image.width,
            image.height,
            rotation,
          );
          final (red, green, blue) = _readYuv420(image, rawX, rawY);
          reds.add(red);
          greens.add(green);
          blues.add(blue);
          final pixelColor = classifier.classify(_rgbToHsv(red, green, blue));
          colorCounts[pixelColor] = (colorCounts[pixelColor] ?? 0) + 1;
        }
      }

      final hsv = _rgbToHsv(_median(reds), _median(greens), _median(blues));
      samples.add(hsv);
      final mostCommon = colorCounts.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      colors.add(mostCommon.key);
      totalConfidence += mostCommon.value / 25;
    }
  }

  // Fixed centers identify each face on a standard-color cube.
  colors[4] = CubeColor.forFace(face);

  return ScannedFaceResult(
    face: face,
    colors: colors,
    hsvSamples: samples,
    confidence: totalConfidence / 9,
  );
}

CubeState calibrateScannedCube(Map<CubeFace, ScannedFaceResult> scannedFaces) {
  if (scannedFaces.length != CubeFace.values.length) {
    throw ArgumentError.value(
      scannedFaces.length,
      'scannedFaces',
      'Exactly six scanned faces are required.',
    );
  }

  final centerSamples = <CubeColor, HsvSample>{};
  for (final face in CubeFace.values) {
    final result = scannedFaces[face];
    if (result == null ||
        result.face != face ||
        result.hsvSamples.length != 9) {
      throw ArgumentError.value(
        scannedFaces,
        'scannedFaces',
        'Each face must include nine samples in standard face order.',
      );
    }
    centerSamples[CubeColor.forFace(face)] = result.hsvSamples[4];
  }

  final stickerIndices = [
    for (final face in CubeFace.values)
      for (var index = 0; index < 9; index++)
        if (index != 4) face.startIndex + index,
  ];
  final colorSlots = [
    for (final color in CubeColor.values)
      for (var count = 0; count < 8; count++) color,
  ];
  final costs = [
    for (final index in stickerIndices)
      [
        for (final color in colorSlots)
          _colorDistance(
            scannedFaces[CubeFace.values[index ~/ 9]]!.hsvSamples[index % 9],
            centerSamples[color]!,
          ),
      ],
  ];
  final assignments = _minimumCostAssignment(costs);

  final stickers = List<CubeColor>.filled(
    CubeState.stickerCount,
    CubeColor.white,
  );
  for (final face in CubeFace.values) {
    stickers[face.centerIndex] = CubeColor.forFace(face);
  }
  for (var index = 0; index < stickerIndices.length; index++) {
    stickers[stickerIndices[index]] = colorSlots[assignments[index]];
  }
  return CubeState.fromStickers(stickers);
}

double _colorDistance(HsvSample sample, HsvSample reference) {
  final hueDelta = (sample.hue - reference.hue).abs();
  final circularHueDelta = math.min(hueDelta, 180 - hueDelta) / 90;
  final saturation = sample.saturation / 255;
  final referenceSaturation = reference.saturation / 255;
  final hueWeight = math.min(saturation, referenceSaturation);
  final saturationDelta = (saturation - referenceSaturation).abs();
  final valueDelta = (sample.value - reference.value).abs() / 255;

  return circularHueDelta * hueWeight * 0.72 +
      saturationDelta * 0.18 +
      valueDelta * 0.10;
}

List<int> _minimumCostAssignment(List<List<double>> costs) {
  final size = costs.length;
  final rowPotentials = List<double>.filled(size + 1, 0);
  final columnPotentials = List<double>.filled(size + 1, 0);
  final matchedRows = List<int>.filled(size + 1, 0);
  final previousColumns = List<int>.filled(size + 1, 0);

  for (var row = 1; row <= size; row++) {
    matchedRows[0] = row;
    var currentColumn = 0;
    final minimumCosts = List<double>.filled(size + 1, double.infinity);
    final usedColumns = List<bool>.filled(size + 1, false);

    do {
      usedColumns[currentColumn] = true;
      final currentRow = matchedRows[currentColumn];
      var delta = double.infinity;
      var nextColumn = 0;

      for (var column = 1; column <= size; column++) {
        if (usedColumns[column]) continue;
        final reducedCost =
            costs[currentRow - 1][column - 1] -
            rowPotentials[currentRow] -
            columnPotentials[column];
        if (reducedCost < minimumCosts[column]) {
          minimumCosts[column] = reducedCost;
          previousColumns[column] = currentColumn;
        }
        if (minimumCosts[column] < delta) {
          delta = minimumCosts[column];
          nextColumn = column;
        }
      }

      for (var column = 0; column <= size; column++) {
        if (usedColumns[column]) {
          rowPotentials[matchedRows[column]] += delta;
          columnPotentials[column] -= delta;
        } else {
          minimumCosts[column] -= delta;
        }
      }
      currentColumn = nextColumn;
    } while (matchedRows[currentColumn] != 0);

    do {
      final previousColumn = previousColumns[currentColumn];
      matchedRows[currentColumn] = matchedRows[previousColumn];
      currentColumn = previousColumn;
    } while (currentColumn != 0);
  }

  final assignments = List<int>.filled(size, -1);
  for (var column = 1; column <= size; column++) {
    assignments[matchedRows[column] - 1] = column - 1;
  }
  return assignments;
}

int _orientationDegrees(DeviceOrientation orientation) => switch (orientation) {
  DeviceOrientation.portraitUp => 0,
  DeviceOrientation.landscapeLeft => 90,
  DeviceOrientation.portraitDown => 180,
  DeviceOrientation.landscapeRight => 270,
};

(int, int) _toRawCoordinates(
  int x,
  int y,
  int width,
  int height,
  int rotation,
) {
  return switch (rotation) {
    0 => (x.clamp(0, width - 1), y.clamp(0, height - 1)),
    90 => (y.clamp(0, width - 1), (height - 1 - x).clamp(0, height - 1)),
    180 => (
      (width - 1 - x).clamp(0, width - 1),
      (height - 1 - y).clamp(0, height - 1),
    ),
    270 => ((width - 1 - y).clamp(0, width - 1), x.clamp(0, height - 1)),
    _ => throw UnsupportedError('The camera image rotation is not supported.'),
  };
}

(int, int, int) _readYuv420(CameraImage image, int x, int y) {
  final yPlane = image.planes[0];
  final uPlane = image.planes[1];
  final vPlane = image.planes[2];
  final yValue = yPlane.bytes[y * yPlane.bytesPerRow + x];
  final uIndex =
      (y ~/ 2) * uPlane.bytesPerRow + (x ~/ 2) * (uPlane.bytesPerPixel ?? 1);
  final vIndex =
      (y ~/ 2) * vPlane.bytesPerRow + (x ~/ 2) * (vPlane.bytesPerPixel ?? 1);
  final luminance = math.max(0, yValue - 16);
  final u = uPlane.bytes[uIndex] - 128;
  final v = vPlane.bytes[vIndex] - 128;

  return (
    (1.164 * luminance + 1.596 * v).round().clamp(0, 255),
    (1.164 * luminance - 0.392 * u - 0.813 * v).round().clamp(0, 255),
    (1.164 * luminance + 2.017 * u).round().clamp(0, 255),
  );
}

int _median(List<int> values) {
  values.sort();
  return values[values.length ~/ 2];
}

HsvSample _rgbToHsv(int red, int green, int blue) {
  final r = red / 255;
  final g = green / 255;
  final b = blue / 255;
  final maxChannel = math.max(r, math.max(g, b));
  final minChannel = math.min(r, math.min(g, b));
  final delta = maxChannel - minChannel;
  var hue = 0.0;

  if (delta != 0) {
    if (maxChannel == r) {
      hue = 60 * (((g - b) / delta) % 6);
    } else if (maxChannel == g) {
      hue = 60 * ((b - r) / delta + 2);
    } else {
      hue = 60 * ((r - g) / delta + 4);
    }
  }
  if (hue < 0) hue += 360;

  return HsvSample(
    hue: hue / 2,
    saturation: maxChannel == 0 ? 0 : delta / maxChannel * 255,
    value: maxChannel * 255,
  );
}
