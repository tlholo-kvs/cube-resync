import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../data/camera_face_sampler.dart';
import '../domain/cube_scanner_service.dart';

class PhysicalCubeScanScreen extends StatefulWidget {
  const PhysicalCubeScanScreen({super.key});

  @override
  State<PhysicalCubeScanScreen> createState() => _PhysicalCubeScanScreenState();
}

class _PhysicalCubeScanScreenState extends State<PhysicalCubeScanScreen> {
  final Map<CubeFace, ScannedFaceResult> _capturedFaces = {};
  CameraController? _cameraController;
  CameraImage? _latestImage;
  CubeFace _targetFace = CubeFace.up;
  bool _isOpeningCamera = true;
  bool _hasFrame = false;
  String? _cameraError;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    unawaited(_openCamera());
  }

  Future<void> _openCamera() async {
    setState(() {
      _isOpeningCamera = true;
      _cameraError = null;
      _hasFrame = false;
    });

    CameraController? pendingController;
    try {
      final cameras = await availableCameras();
      final backCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.back)
          .toList();
      if (backCameras.isEmpty) {
        throw CameraException(
          'NoBackCameraAvailable',
          'A rear-facing camera is required to scan the cube.',
        );
      }
      final controller = CameraController(
        backCameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      pendingController = controller;
      await controller.initialize();
      await controller.startImageStream((image) {
        _latestImage = image;
        if (!_hasFrame && mounted) {
          setState(() => _hasFrame = true);
        }
      });
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isOpeningCamera = false;
      });
      pendingController = null;
    } on CameraException catch (error) {
      final controller = pendingController;
      if (controller != null) {
        await controller.dispose();
      }
      if (!mounted) return;
      setState(() {
        _cameraError = error.description ?? error.code;
        _isOpeningCamera = false;
      });
    }
  }

  Future<void> _captureFace() async {
    final controller = _cameraController;
    final image = _latestImage;
    if (controller == null || image == null) return;

    try {
      final result = sampleCameraFace(
        image: image,
        camera: controller.description,
        deviceOrientation: controller.value.deviceOrientation,
        face: _targetFace,
      );
      setState(() {
        _capturedFaces[_targetFace] = result;
        _scanError = null;
        _targetFace = _nextUncapturedFace() ?? _targetFace;
      });
    } on UnsupportedError catch (error) {
      setState(() => _scanError = error.message);
    }
  }

  CubeFace? _nextUncapturedFace() {
    for (final face in CubeFace.values) {
      if (!_capturedFaces.containsKey(face)) return face;
    }
    return null;
  }

  String _faceAlignmentHint(CubeFace face) => switch (face) {
    CubeFace.up => 'Show the white face. Keep the green/front edge at the bottom of the grid.',
    CubeFace.right => 'Show the red face. Keep white/up at the top and green/front on the left.',
    CubeFace.front => 'Show the green face. Keep white/up at the top and orange/left on the left.',
    CubeFace.down =>
      'Show the yellow face. Keep the green/front edge at the top of the grid.',
    CubeFace.left => 'Show the orange face. Keep white/up at the top and green/front on the right.',
    CubeFace.back =>
      'Show the blue face. Keep white/up at the top and red/right on the left.',
  };

  Future<void> _closeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    _latestImage = null;
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      await controller.dispose();
    }
  }

  Future<void> _finishScan() async {
    if (_capturedFaces.length != CubeFace.values.length) return;
    await _closeCamera();
    if (!mounted) return;
    Navigator.of(context).pop(calibrateScannedCube(_capturedFaces));
  }

  @override
  void dispose() {
    unawaited(_closeCamera());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = _cameraController;
    final complete = _capturedFaces.length == CubeFace.values.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan your cube'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                complete
                    ? 'All six faces captured'
                    : 'Face ${_targetFace.code}: ${_targetFace.label} '
                          '(${CubeColor.forFace(_targetFace).label} center)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _faceAlignmentHint(_targetFace),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: Colors.black),
                  child: _cameraError != null
                      ? _CameraFailure(
                          message: _cameraError!,
                          onRetry: _openCamera,
                        )
                      : controller == null
                      ? Center(
                          child: _isOpeningCamera
                              ? const CircularProgressIndicator()
                              : const Text(
                                  'Opening camera…',
                                  style: TextStyle(color: Colors.white),
                                ),
                        )
                      : Center(
                          child: CameraPreview(
                            controller,
                            child: const CustomPaint(
                              painter: _FaceGridPainter(),
                              child: SizedBox.expand(),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final face in CubeFace.values)
                    ChoiceChip(
                      label: Text(face.code),
                      selected: _targetFace == face,
                      avatar: _capturedFaces.containsKey(face)
                          ? const Icon(Icons.check, size: 15)
                          : null,
                      onSelected: complete
                          ? null
                          : (_) => setState(() => _targetFace = face),
                    ),
                ],
              ),
              if (_scanError != null) ...[
                const SizedBox(height: 4),
                Text(
                  _scanError!,
                  style: TextStyle(color: theme.colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: complete
                    ? _finishScan
                    : (_hasFrame ? _captureFace : null),
                icon: Icon(
                  complete ? Icons.done_all : Icons.camera_alt_outlined,
                ),
                label: Text(
                  complete
                      ? 'Review scanned cube'
                      : 'Capture ${_targetFace.code} face '
                            '(${_capturedFaces.length}/6)',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraFailure extends StatelessWidget {
  const _CameraFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Retry camera')),
          ],
        ),
      ),
    );
  }
}

class _FaceGridPainter extends CustomPainter {
  const _FaceGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) * 0.72;
    final left = (size.width - side) / 2;
    final top = (size.height - side) / 2;
    final rect = Rect.fromLTWH(left, top, side, side);
    final outline = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = 1.5;

    canvas.drawRect(rect, outline);
    for (var i = 1; i < 3; i++) {
      final offset = side * i / 3;
      canvas.drawLine(
        Offset(left + offset, top),
        Offset(left + offset, top + side),
        grid,
      );
      canvas.drawLine(
        Offset(left, top + offset),
        Offset(left + side, top + offset),
        grid,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FaceGridPainter oldDelegate) => false;
}
