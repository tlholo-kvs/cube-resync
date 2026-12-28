import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:thermion_flutter/thermion_flutter.dart' as thermion;

import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../data/thermion_cube_scene.dart';
import '../domain/cube_3d_geometry.dart';
import '../domain/cube_renderer.dart';

/// Interactive 3D Rubik's Cube renderer backed by `thermion_flutter` (Google
/// Filament) on supported native devices, with a synchronized animated 26-cubie
/// software 3D fallback for Web, headless tests, and non-Filament devices.
class ThermionCubeRenderer implements CubeRenderer {
  const ThermionCubeRenderer({
    this.moveAnimation,
    this.playbackSpeed = 1.0,
    this.preferSoftwareFallback = false,
  });

  final CubeMoveAnimation? moveAnimation;
  final double playbackSpeed;
  final bool preferSoftwareFallback;

  @override
  String get rendererName => 'Thermion / Filament 3D Rubik\'s Cube';

  @override
  bool get isHardware3D => true;

  @override
  Widget buildViewport({
    required BuildContext context,
    required CubeState state,
    Set<int> highlightedIndices = const {},
    CubeMove? activeMove,
    ValueChanged<int>? onStickerTap,
  }) {
    return ThermionCubeWidget(
      state: state,
      highlightedIndices: highlightedIndices,
      activeMove: activeMove,
      moveAnimation: moveAnimation,
      playbackSpeed: playbackSpeed,
      preferSoftwareFallback: preferSoftwareFallback,
    );
  }
}

/// Interactive 3D Rubik's Cube viewport with:
/// - 1 internal core + 26 outer beveled cubies + 54 raised sticker plates
/// - Smooth quaternion 90°/180° face-turn animations (`Curves.easeInOutCubic`)
/// - Soft pulsing highlight on active tutorial target pieces
/// - Touch/mouse orbit controls + "Reset Camera Angle" button
/// - Automatic Filament -> animated software 3D fallback when running on Web
///   or headless test environments.
class ThermionCubeWidget extends StatefulWidget {
  const ThermionCubeWidget({
    super.key,
    required this.state,
    this.highlightedIndices = const {},
    this.activeMove,
    this.moveAnimation,
    this.playbackSpeed = 1.0,
    this.preferSoftwareFallback = false,
  });

  final CubeState state;
  final Set<int> highlightedIndices;
  final CubeMove? activeMove;
  final CubeMoveAnimation? moveAnimation;
  final double playbackSpeed;

  /// Forces the pure-Flutter animated 26-cubie 3D renderer (used in headless
  /// tests or debug previews).
  final bool preferSoftwareFallback;

  @override
  State<ThermionCubeWidget> createState() => _ThermionCubeWidgetState();
}

class _ThermionCubeWidgetState extends State<ThermionCubeWidget>
    with TickerProviderStateMixin {
  late final AnimationController _turnController;
  late final Animation<double> _turnCurve;
  late final AnimationController _pulseController;

  // Orbit camera state (radians).
  double _yaw = Cube3dGeometry.defaultCameraYaw;
  double _pitch = Cube3dGeometry.defaultCameraPitch;

  // Active move animation state.
  CubeMoveAnimation? _activeAnimation;
  int _lastHandledAnimationId = -1;
  late CubeState _displayState;

  // Live Filament state (when running on Android/desktop native engine).
  ThermionCubeScene? _filamentScene;
  bool _useFilament = false;
  bool _filamentFailed = false;

  @override
  void initState() {
    super.initState();
    _displayState = widget.state;

    _turnController = AnimationController(
      vsync: this,
      duration: _turnDurationForSpeed(widget.playbackSpeed),
    )..addListener(_onTurnTick);
    _turnCurve = CurvedAnimation(
      parent: _turnController,
      curve: Curves.easeInOutCubic,
    );
    _turnController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        final finished = _activeAnimation;
        setState(() {
          _activeAnimation = null;
          _displayState = finished?.stateAfter ?? widget.state;
        });
        unawaited(
          _filamentScene?.resetLayerTransformsAndCommit(
            _displayState,
            highlightedIndices: widget.highlightedIndices,
          ),
        );
      }
    });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )
      ..addListener(() {
        final scene = _filamentScene;
        if (scene != null && scene.isBuilt) {
          unawaited(scene.setHighlightPulse(_pulseValue));
        }
      })
      ..repeat(reverse: true);

    // Enable Filament only when not explicitly running in fallback mode and on
    // a non-Web runtime. (In flutter_test, Binding type checks disable native
    // texture creation automatically below.)
    final isWidgetTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    _useFilament = !widget.preferSoftwareFallback &&
        !isWidgetTest &&
        !_isWebRuntime;
  }

  static bool get _isWebRuntime => identical(0, 0.0);

  double get _pulseValue =>
      0.5 + 0.5 * math.sin(_pulseController.value * math.pi * 2 - math.pi / 2);

  Duration _turnDurationForSpeed(double speed) {
    final safeSpeed = speed.clamp(0.25, 4.0);
    return Duration(milliseconds: (260 / safeSpeed).round());
  }

  void _onTurnTick() {
    final anim = _activeAnimation;
    final scene = _filamentScene;
    if (anim != null && scene != null && scene.isBuilt) {
      scene.applyLayerRotation(anim.move, _turnCurve.value);
    }
  }

  @override
  void didUpdateWidget(covariant ThermionCubeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.playbackSpeed != widget.playbackSpeed) {
      _turnController.duration = _turnDurationForSpeed(widget.playbackSpeed);
    }

    final incoming = widget.moveAnimation;
    if (incoming != null && incoming.id != _lastHandledAnimationId) {
      _lastHandledAnimationId = incoming.id;
      _startMoveAnimation(incoming);
    } else if (incoming == null && oldWidget.state != widget.state) {
      // Hard reset / scramble / rescan: cancel any in-flight turn and snap cleanly.
      _turnController.stop();
      _activeAnimation = null;
      _displayState = widget.state;
      unawaited(
        _filamentScene?.resetLayerTransformsAndCommit(
          _displayState,
          highlightedIndices: widget.highlightedIndices,
        ),
      );
    } else if (oldWidget.highlightedIndices != widget.highlightedIndices &&
        _activeAnimation == null) {
      unawaited(
        _filamentScene?.syncStickers(
          _displayState,
          highlightedIndices: widget.highlightedIndices,
        ),
      );
    }
  }

  void _startMoveAnimation(CubeMoveAnimation animation) {
    _activeAnimation = animation;
    _displayState = animation.stateBefore;
    unawaited(
      _filamentScene?.syncStickers(
        _displayState,
        highlightedIndices: widget.highlightedIndices,
      ),
    );
    _turnController.duration = _turnDurationForSpeed(widget.playbackSpeed);
    _turnController.forward(from: 0.0);
  }

  Future<thermion.ThermionViewer> _createFilamentViewer() async {
    try {
      final viewer = await thermion.ThermionFlutterPlugin.createViewer();
      final scene = ThermionCubeScene(viewer);
      await scene.build(
        initialState: _displayState,
        highlightedIndices: widget.highlightedIndices,
      );
      _filamentScene = scene;
      return viewer;
    } catch (_) {
      if (mounted) {
        setState(() {
          _filamentFailed = true;
          _useFilament = false;
        });
      }
      rethrow;
    }
  }

  void _onOrbitDrag(DragUpdateDetails details) {
    final dyaw = -details.delta.dx * 0.012;
    final dpitch = details.delta.dy * 0.012;
    setState(() {
      _yaw += dyaw;
      _pitch = (_pitch + dpitch).clamp(-1.35, 1.35);
    });
    unawaited(_filamentScene?.orbitBy(dyaw, dpitch));
  }

  void _resetCamera() {
    setState(() {
      _yaw = Cube3dGeometry.defaultCameraYaw;
      _pitch = Cube3dGeometry.defaultCameraPitch;
    });
    unawaited(_filamentScene?.resetCamera());
  }

  @override
  void dispose() {
    _turnController.dispose();
    _pulseController.dispose();
    final scene = _filamentScene;
    _filamentScene = null;
    if (scene != null) {
      unawaited(scene.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final renderFilament = _useFilament && !_filamentFailed;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: _onOrbitDrag,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (renderFilament)
            thermion.ThermionWidget.create(
              viewerFactory: _createFilamentViewer,
              initial: _buildSoftwareCube(),
            )
          else
            _buildSoftwareCube(),
          // Active move badge (top-left)
          if (_activeAnimation != null || widget.activeMove != null)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _activeAnimation != null
                      ? 'Turning: ${_activeAnimation!.move.notation}'
                      : 'Next: ${widget.activeMove!.notation}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          // Reset Camera Angle button (top-right)
          Positioned(
            top: 4,
            right: 6,
            child: IconButton.filledTonal(
              tooltip: 'Reset Camera Angle',
              visualDensity: VisualDensity.compact,
              onPressed: _resetCamera,
              icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
            ),
          ),
          // Renderer status pill (bottom-right)
          Positioned(
            bottom: 6,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.view_in_ar_rounded,
                    size: 13,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    renderFilament
                        ? 'Filament 3D • Drag to orbit'
                        : '3D Preview • Drag to orbit',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSoftwareCube() {
    return AnimatedBuilder(
      animation: Listenable.merge([_turnController, _pulseController]),
      builder: (context, _) {
        return CustomPaint(
          painter: _Animated26CubiePainter(
            state: _displayState,
            highlightedIndices: widget.highlightedIndices,
            activeMove: _activeAnimation?.move,
            moveProgress: _activeAnimation != null ? _turnCurve.value : 0.0,
            yaw: _yaw,
            pitch: _pitch,
            pulse: _pulseValue,
          ),
        );
      },
    );
  }
}

/// Depth-sorted software 3D renderer using the exact same 26-cubie geometry,
/// raised sticker plates, quaternion layer-turn kinematics, and orbit angles
/// as [ThermionCubeScene].
class _Animated26CubiePainter extends CustomPainter {
  const _Animated26CubiePainter({
    required this.state,
    required this.highlightedIndices,
    required this.activeMove,
    required this.moveProgress,
    required this.yaw,
    required this.pitch,
    required this.pulse,
  });

  final CubeState state;
  final Set<int> highlightedIndices;
  final CubeMove? activeMove;
  final double moveProgress;
  final double yaw;
  final double pitch;
  final double pulse;

  static final List<_LocalFaceQuad> _cubieBodyQuads = _buildBodyQuads();

  static List<_LocalFaceQuad> _buildBodyQuads() {
    const h = Cube3dGeometry.cubieSize / 2;
    return [
      _LocalFaceQuad(
        normal: thermion.Vector3(0, 0, 1),
        corners: [
          thermion.Vector3(-h, -h, h),
          thermion.Vector3(h, -h, h),
          thermion.Vector3(h, h, h),
          thermion.Vector3(-h, h, h),
        ],
      ),
      _LocalFaceQuad(
        normal: thermion.Vector3(0, 0, -1),
        corners: [
          thermion.Vector3(h, -h, -h),
          thermion.Vector3(-h, -h, -h),
          thermion.Vector3(-h, h, -h),
          thermion.Vector3(h, h, -h),
        ],
      ),
      _LocalFaceQuad(
        normal: thermion.Vector3(1, 0, 0),
        corners: [
          thermion.Vector3(h, -h, h),
          thermion.Vector3(h, -h, -h),
          thermion.Vector3(h, h, -h),
          thermion.Vector3(h, h, h),
        ],
      ),
      _LocalFaceQuad(
        normal: thermion.Vector3(-1, 0, 0),
        corners: [
          thermion.Vector3(-h, -h, -h),
          thermion.Vector3(-h, -h, h),
          thermion.Vector3(-h, h, h),
          thermion.Vector3(-h, h, -h),
        ],
      ),
      _LocalFaceQuad(
        normal: thermion.Vector3(0, 1, 0),
        corners: [
          thermion.Vector3(-h, h, h),
          thermion.Vector3(h, h, h),
          thermion.Vector3(h, h, -h),
          thermion.Vector3(-h, h, -h),
        ],
      ),
      _LocalFaceQuad(
        normal: thermion.Vector3(0, -1, 0),
        corners: [
          thermion.Vector3(-h, -h, -h),
          thermion.Vector3(h, -h, -h),
          thermion.Vector3(h, -h, h),
          thermion.Vector3(-h, -h, h),
        ],
      ),
    ];
  }

  static final Map<CubeFace, _LocalFaceQuad> _stickerQuads = {
    for (final face in CubeFace.values) face: _buildStickerQuad(face),
  };

  static _LocalFaceQuad _buildStickerQuad(CubeFace face) {
    const h = Cube3dGeometry.stickerSize / 2;
    const o = Cube3dGeometry.stickerOffset + 0.008;
    final basis = switch (face) {
      CubeFace.front => thermion.Matrix3.identity(),
      CubeFace.back => thermion.Matrix3.rotationY(math.pi),
      CubeFace.right => thermion.Matrix3.rotationY(math.pi / 2),
      CubeFace.left => thermion.Matrix3.rotationY(-math.pi / 2),
      CubeFace.up => thermion.Matrix3.rotationX(-math.pi / 2),
      CubeFace.down => thermion.Matrix3.rotationX(math.pi / 2),
    };
    return _LocalFaceQuad(
      normal: basis.transformed(thermion.Vector3(0, 0, 1)),
      corners: [
        basis.transformed(thermion.Vector3(-h, -h, o)),
        basis.transformed(thermion.Vector3(h, -h, o)),
        basis.transformed(thermion.Vector3(h, h, o)),
        basis.transformed(thermion.Vector3(-h, h, o)),
      ],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final focal = math.min(size.width, size.height) * 1.18;
    const camDist = 7.4;

    final viewRot = thermion.Matrix3.rotationX(pitch) *
        thermion.Matrix3.rotationY(-yaw);
    final lightDir = thermion.Vector3(-0.45, 0.72, 0.55).normalized();

    final layerQ = activeMove != null
        ? Cube3dGeometry.layerQuaternion(activeMove!, moveProgress)
        : null;
    final layerMat = layerQ?.asRotationMatrix();

    final drawList = <_ProjectedQuad>[];

    thermion.Vector3 transformPoint(
      thermion.Vector3 local,
      thermion.Vector3 cubiePos,
      bool rotateLayer,
    ) {
      var p = local + cubiePos;
      if (rotateLayer && layerMat != null) {
        p = layerMat.transformed(p);
      }
      return viewRot.transformed(p);
    }

    thermion.Vector3 transformNormal(
      thermion.Vector3 normal,
      bool rotateLayer,
    ) {
      var n = normal;
      if (rotateLayer && layerMat != null) {
        n = layerMat.transformed(n);
      }
      return viewRot.transformed(n).normalized();
    }

    Offset project(thermion.Vector3 camPos) {
      final z = camDist - camPos.z;
      final s = focal / z;
      return Offset(center.dx + camPos.x * s, center.dy - camPos.y * s);
    }

    for (final spec in Cube3dGeometry.outerCubies) {
      final cubiePos = spec.worldPosition();
      final isRotating =
          activeMove != null && spec.isInLayer(activeMove!.face);

      // 1. Dark plastic cubie shell faces.
      for (final quad in _cubieBodyQuads) {
        final wn = transformNormal(quad.normal, isRotating);
        if (wn.z <= 0.0) continue; // Back-face culling.

        final pts = <Offset>[];
        var depth = 0.0;
        for (final corner in quad.corners) {
          final cp = transformPoint(corner, cubiePos, isRotating);
          depth += cp.z;
          pts.add(project(cp));
        }

        final ndl = wn.dot(lightDir).clamp(0.0, 1.0);
        final shade = (0.10 + 0.14 * ndl).clamp(0.0, 1.0);
        final channel = (shade * 255).round();
        drawList.add(
          _ProjectedQuad(
            points: pts,
            depth: depth / 4.0,
            fillColor: Color.fromARGB(255, channel, channel, channel + 2),
            borderColor: const Color(0xFF0A0B0D),
            borderWidth: 0.7,
          ),
        );
      }

      // 2. Outward raised sticker plates mapped to CubeState indices.
      for (final entry in spec.stickerIndicesByFace.entries) {
        final face = entry.key;
        final stickerIdx = entry.value;
        final quad = _stickerQuads[face]!;
        final wn = transformNormal(quad.normal, isRotating);
        if (wn.z <= 0.0) continue;

        final pts = <Offset>[];
        var depth = 0.0;
        for (final corner in quad.corners) {
          final cp = transformPoint(corner, cubiePos, isRotating);
          depth += cp.z;
          pts.add(project(cp));
        }

        final baseColor = Color(state[stickerIdx].argb);
        final ndl = wn.dot(lightDir).clamp(0.0, 1.0);
        final lightFactor = 0.76 + 0.28 * ndl;
        final isHighlighted = highlightedIndices.contains(stickerIdx);

        final fill = Color.fromARGB(
          255,
          (baseColor.r * 255 * lightFactor).round().clamp(0, 255),
          (baseColor.g * 255 * lightFactor).round().clamp(0, 255),
          (baseColor.b * 255 * lightFactor).round().clamp(0, 255),
        );

        drawList.add(
          _ProjectedQuad(
            points: pts,
            depth: (depth / 4.0) + 0.015, // Always sit crisp above cubie face.
            fillColor: fill,
            borderColor: isHighlighted
                ? Color.lerp(
                    const Color(0xFF0D9488),
                    const Color(0xFF5EEAD4),
                    pulse,
                  )!
                : Colors.black38,
            borderWidth: isHighlighted ? 2.4 : 0.6,
            glow: isHighlighted ? 0.25 + 0.45 * pulse : 0.0,
          ),
        );
      }
    }

    // Painter's algorithm: farthest first.
    drawList.sort((a, b) => a.depth.compareTo(b.depth));

    for (final q in drawList) {
      final path = Path()..addPolygon(q.points, true);
      canvas.drawPath(
        path,
        Paint()
          ..color = q.fillColor
          ..style = PaintingStyle.fill,
      );
      if (q.glow > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFF2DD4BF).withValues(alpha: q.glow * 0.35)
            ..style = PaintingStyle.fill,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = q.borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = q.borderWidth
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Animated26CubiePainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.highlightedIndices != highlightedIndices ||
        oldDelegate.activeMove != activeMove ||
        oldDelegate.moveProgress != moveProgress ||
        oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch ||
        oldDelegate.pulse != pulse;
  }
}

class _LocalFaceQuad {
  const _LocalFaceQuad({required this.normal, required this.corners});

  final thermion.Vector3 normal;
  final List<thermion.Vector3> corners;
}

class _ProjectedQuad {
  const _ProjectedQuad({
    required this.points,
    required this.depth,
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
    this.glow = 0.0,
  });

  final List<Offset> points;
  final double depth;
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final double glow;
}
