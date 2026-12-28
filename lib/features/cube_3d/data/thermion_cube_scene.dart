import 'dart:math' as math;

import 'package:thermion_flutter/thermion_flutter.dart';

import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_3d_geometry.dart';

/// Builds and animates the 27-slot (1 internal core + 26 outer cubies +
/// 54 raised sticker plates) Rubik's Cube inside Google Filament via
/// `thermion_flutter`.
class ThermionCubeScene {
  ThermionCubeScene(this.viewer);

  final ThermionViewer viewer;

  final List<ThermionAsset> _cubieAssets = [];
  final Map<int, ThermionAsset> _stickerAssetsByIndex = {};
  final Map<CubeColor, MaterialInstance> _colorMaterials = {};
  final Map<CubeColor, MaterialInstance> _highlightMaterials = {};
  final List<MaterialInstance> _allMaterials = [];

  ThermionAsset? _coreAsset;

  bool _isBuilt = false;
  bool get isBuilt => _isBuilt;

  double _yaw = Cube3dGeometry.defaultCameraYaw;
  double _pitch = Cube3dGeometry.defaultCameraPitch;
  double _distance = Cube3dGeometry.defaultCameraDistance;

  /// Linear-space PBR base colors tuned for vibrant speedcube readability under
  /// Filament tone mapping.
  static const Map<CubeColor, (double, double, double)> _linearColors = {
    CubeColor.white: (0.88, 0.90, 0.92),
    CubeColor.red: (0.72, 0.04, 0.03),
    CubeColor.green: (0.02, 0.44, 0.10),
    CubeColor.yellow: (0.94, 0.72, 0.02),
    CubeColor.orange: (0.90, 0.24, 0.02),
    CubeColor.blue: (0.03, 0.16, 0.78),
  };

  /// Initializes lighting, dark plastic PBR base, 6 sticker PBR materials
  /// (plus emissive highlight variants), internal core, 26 beveled outer
  /// cubies, and 54 raised sticker plates.
  Future<void> build({
    required CubeState initialState,
    Set<int> highlightedIndices = const {},
  }) async {
    if (_isBuilt) return;

    final app = FilamentApp.instance;
    if (app == null) {
      throw StateError('FilamentApp.instance is not initialized.');
    }

    // Soft studio background matching our Material 3 theme aesthetic.
    await viewer.setBackgroundColor(0.08, 0.10, 0.12, 1.0);
    await viewer.setAntiAliasing(true, true, false);
    await viewer.setBloom(true, 0.12);

    // Three-point studio lighting so beveled cubie edges read crisply.
    await viewer.addDirectLight(
      DirectLight.sun(
        intensity: 85000,
        castShadows: false,
        direction: Vector3(-0.55, -0.75, -0.50).normalized(),
      ),
    );
    await viewer.addDirectLight(
      DirectLight.point(
        intensity: 140000,
        position: Vector3(-6.0, 5.0, 6.0),
        falloffRadius: 24.0,
      ),
    );
    await viewer.addDirectLight(
      DirectLight.point(
        intensity: 95000,
        position: Vector3(6.0, -4.0, -6.0),
        falloffRadius: 24.0,
      ),
    );

    // 1. Dark plastic PBR base material (#1A1A1A, low roughness + subtle clearcoat).
    final darkMi = await app.createUbershaderMaterialInstance();
    final darkUber = UbershaderMaterialInstance(darkMi);
    await darkUber.setBaseColorFactor(0.012, 0.012, 0.012, 1.0);
    await darkUber.setMetallicFactor(0.04);
    await darkUber.setRoughnessFactor(0.24);
    await darkUber.setClearCoatFactor(0.55);
    await darkUber.setClearCoatRoughnessFactor(0.18);
    _allMaterials.add(darkMi);

    // 2. Six vibrant sticker PBR materials + matching emissive highlight materials.
    for (final color in CubeColor.values) {
      final (r, g, b) = _linearColors[color]!;

      final baseMi = await app.createUbershaderMaterialInstance();
      final baseUber = UbershaderMaterialInstance(baseMi);
      await baseUber.setBaseColorFactor(r, g, b, 1.0);
      await baseUber.setMetallicFactor(0.02);
      await baseUber.setRoughnessFactor(0.18);
      await baseUber.setClearCoatFactor(0.85);
      await baseUber.setClearCoatRoughnessFactor(0.10);
      _colorMaterials[color] = baseMi;
      _allMaterials.add(baseMi);

      final glowMi = await app.createUbershaderMaterialInstance();
      final glowUber = UbershaderMaterialInstance(glowMi);
      await glowUber.setBaseColorFactor(r, g, b, 1.0);
      await glowUber.setMetallicFactor(0.02);
      await glowUber.setRoughnessFactor(0.15);
      await glowUber.setClearCoatFactor(0.90);
      await glowUber.setClearCoatRoughnessFactor(0.08);
      await glowUber.setEmissiveFactor(
        (r * 0.55 + 0.06).clamp(0.0, 1.0),
        (g * 0.55 + 0.35).clamp(0.0, 1.0),
        (b * 0.55 + 0.32).clamp(0.0, 1.0),
        1.0,
      );
      _highlightMaterials[color] = glowMi;
      _allMaterials.add(glowMi);
    }

    // 3. Internal core (1 hidden center block at 0,0,0 -> completes 27-slot assembly).
    final coreMesh = Cube3dGeometry.buildBeveledBox(size: 1.8, bevel: 0.12);
    _coreAsset = await viewer.createGeometry(
      Geometry(
        coreMesh.vertices,
        coreMesh.indices,
        normals: coreMesh.normals,
        uvs: coreMesh.uvs,
      ),
      materialInstances: [darkMi],
    );

    // 4. Shared beveled cubie mesh + 6 face-oriented sticker plate meshes.
    final cubieMesh = Cube3dGeometry.buildBeveledBox();
    final stickerMeshes = {
      for (final face in CubeFace.values)
        face: Cube3dGeometry.buildStickerPlate(face),
    };

    // 5. Instantiate 26 outer cubies and parent their raised sticker plates.
    final transformManager = app.transformManager;
    for (final spec in Cube3dGeometry.outerCubies) {
      final cubieAsset = await viewer.createGeometry(
        Geometry(
          cubieMesh.vertices,
          cubieMesh.indices,
          normals: cubieMesh.normals,
          uvs: cubieMesh.uvs,
        ),
        materialInstances: [darkMi],
      );
      transformManager.setTransform(
        cubieAsset.entity,
        Matrix4.translation(spec.worldPosition()),
      );
      _cubieAssets.add(cubieAsset);

      for (final entry in spec.stickerIndicesByFace.entries) {
        final face = entry.key;
        final stickerIdx = entry.value;
        final plateMesh = stickerMeshes[face]!;
        final initialColor = initialState[stickerIdx];
        final isHighlighted = highlightedIndices.contains(stickerIdx);
        final mi = isHighlighted
            ? _highlightMaterials[initialColor]!
            : _colorMaterials[initialColor]!;

        final stickerAsset = await viewer.createGeometry(
          Geometry(
            plateMesh.vertices,
            plateMesh.indices,
            normals: plateMesh.normals,
            uvs: plateMesh.uvs,
          ),
          materialInstances: [mi],
        );
        await transformManager.setParent(
          stickerAsset.entity,
          cubieAsset.entity,
        );
        _stickerAssetsByIndex[stickerIdx] = stickerAsset;
      }
    }

    _isBuilt = true;
    await updateCamera();
  }

  /// Updates all 54 sticker plate materials to match [state] and applies the
  /// emissive highlight material on [highlightedIndices].
  Future<void> syncStickers(
    CubeState state, {
    Set<int> highlightedIndices = const {},
  }) async {
    if (!_isBuilt) return;
    for (final entry in _stickerAssetsByIndex.entries) {
      final idx = entry.key;
      final asset = entry.value;
      final color = state[idx];
      final mi = highlightedIndices.contains(idx)
          ? _highlightMaterials[color]!
          : _colorMaterials[color]!;
      await asset.setMaterialInstanceAt(mi);
    }
  }

  /// Pulses emissive glow intensity on the highlight materials (`0.0..1.0`).
  Future<void> setHighlightPulse(double pulse) async {
    if (!_isBuilt) return;
    final strength = 0.35 + 0.55 * pulse.clamp(0.0, 1.0);
    for (final color in CubeColor.values) {
      final (r, g, b) = _linearColors[color]!;
      final uber = UbershaderMaterialInstance(_highlightMaterials[color]!);
      await uber.setEmissiveFactor(
        (r * 0.45 + 0.06) * strength,
        (g * 0.45 + 0.45) * strength,
        (b * 0.45 + 0.40) * strength,
        1.0,
      );
    }
  }

  /// Smoothly rotates the 9 cubies belonging to [move.face] by normalized
  /// progress [t] (`0.0..1.0`) around the layer's world axis using a quaternion.
  void applyLayerRotation(CubeMove move, double t) {
    if (!_isBuilt) return;
    final app = FilamentApp.instance;
    if (app == null) return;
    final transformManager = app.transformManager;
    final q = Cube3dGeometry.layerQuaternion(move, t);
    final rotMatrix = Matrix4.compose(Vector3.zero(), q, Vector3.all(1.0));

    for (var i = 0; i < Cube3dGeometry.outerCubies.length; i++) {
      final spec = Cube3dGeometry.outerCubies[i];
      final asset = _cubieAssets[i];
      if (spec.isInLayer(move.face)) {
        final world = rotMatrix.multiplied(Matrix4.translation(spec.worldPosition()));
        transformManager.setTransform(asset.entity, world);
      } else {
        transformManager.setTransform(
          asset.entity,
          Matrix4.translation(spec.worldPosition()),
        );
      }
    }
  }

  /// Snaps all 26 outer cubies back to their canonical grid positions after a
  /// face-turn animation completes and commits [state] sticker materials.
  Future<void> resetLayerTransformsAndCommit(
    CubeState state, {
    Set<int> highlightedIndices = const {},
  }) async {
    if (!_isBuilt) return;
    final app = FilamentApp.instance;
    if (app != null) {
      final transformManager = app.transformManager;
      for (var i = 0; i < Cube3dGeometry.outerCubies.length; i++) {
        final spec = Cube3dGeometry.outerCubies[i];
        transformManager.setTransform(
          _cubieAssets[i].entity,
          Matrix4.translation(spec.worldPosition()),
        );
      }
    }
    await syncStickers(state, highlightedIndices: highlightedIndices);
  }

  /// Orbits the Filament camera around the cube origin.
  Future<void> orbitBy(double deltaYaw, double deltaPitch) async {
    _yaw += deltaYaw;
    _pitch = (_pitch + deltaPitch).clamp(-1.35, 1.35);
    await updateCamera();
  }

  /// Resets the camera back to the default isometric view showing Top (`U`),
  /// Front (`F`), and Right (`R`).
  Future<void> resetCamera() async {
    _yaw = Cube3dGeometry.defaultCameraYaw;
    _pitch = Cube3dGeometry.defaultCameraPitch;
    _distance = Cube3dGeometry.defaultCameraDistance;
    await updateCamera();
  }

  /// Updates the active Filament camera position from `(yaw, pitch, distance)`.
  Future<void> updateCamera() async {
    final camera = await viewer.getActiveCamera();
    final cosPitch = math.cos(_pitch);
    final eye = Vector3(
      _distance * cosPitch * math.sin(_yaw),
      _distance * math.sin(_pitch),
      _distance * cosPitch * math.cos(_yaw),
    );
    await camera.lookAt(eye, focus: Vector3.zero(), up: Vector3(0, 1, 0));
  }

  Future<void> dispose() async {
    _isBuilt = false;
    final core = _coreAsset;
    _coreAsset = null;
    if (core != null) {
      await viewer.destroyAsset(core);
    }
    for (final asset in _cubieAssets) {
      await viewer.destroyAsset(asset);
    }
    _cubieAssets.clear();
    for (final asset in _stickerAssetsByIndex.values) {
      await viewer.destroyAsset(asset);
    }
    _stickerAssetsByIndex.clear();
    _allMaterials.clear();
    _colorMaterials.clear();
    _highlightMaterials.clear();
  }
}
