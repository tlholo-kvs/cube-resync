import 'package:flutter/foundation.dart';

import '../../../core/models/cube_color.dart';

/// Represents a sampled HSV pixel in OpenCV scale:
/// - [hue]: `0..180` (OpenCV half-degree convention)
/// - [saturation]: `0..255`
/// - [value]: `0..255`
@immutable
class HsvSample {
  const HsvSample({
    required this.hue,
    required this.saturation,
    required this.value,
  });

  final double hue;
  final double saturation;
  final double value;

  @override
  String toString() =>
      'HsvSample(H:${hue.toStringAsFixed(1)}, '
      'S:${saturation.toStringAsFixed(1)}, '
      'V:${value.toStringAsFixed(1)})';
}

/// Configurable HSV threshold classifier mapping a dominant sticker [HsvSample]
/// to the nearest standard [CubeColor].
class HsvColorClassifier {
  const HsvColorClassifier({
    this.whiteMaxSaturation = 58,
    this.whiteMinValue = 135,
  });

  final double whiteMaxSaturation;
  final double whiteMinValue;

  /// Classifies a single OpenCV-scale HSV sample into one of the 6 cube colors.
  ///
  /// Hue bands (0..180):
  /// - Red:    `0..8` or `168..180`
  /// - Orange: `9..23`
  /// - Yellow: `24..40`
  /// - Green:  `41..88`
  /// - Blue:   `89..132`
  CubeColor classify(HsvSample sample) {
    // Low saturation + bright value indicates White regardless of ambient tint.
    if (sample.saturation <= whiteMaxSaturation &&
        sample.value >= whiteMinValue) {
      return CubeColor.white;
    }

    final h = sample.hue % 180;
    if (h <= 8 || h >= 168) return CubeColor.red;
    if (h <= 23) return CubeColor.orange;
    if (h <= 40) return CubeColor.yellow;
    if (h <= 88) return CubeColor.green;
    if (h <= 132) return CubeColor.blue;
    return CubeColor.red;
  }

  /// Classifies a full 3x3 face (9 sampled stickers in row-major order).
  List<CubeColor> classifyFace(List<HsvSample> samples) {
    if (samples.length != 9) {
      throw ArgumentError.value(
        samples.length,
        'samples',
        'A face scan must contain exactly 9 HSV samples.',
      );
    }
    return samples.map(classify).toList(growable: false);
  }
}
