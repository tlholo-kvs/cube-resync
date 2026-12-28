import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';

/// Descriptor for one cubie in the 3x3x3 assembly.
///
/// The 3x3x3 grid has 27 integer coordinates `(x, y, z)` in `{-1, 0, +1}^3`:
/// - `(0, 0, 0)` is the hidden internal core sphere/block.
/// - The remaining 26 coordinates are the outer visible cubies (6 centers,
///   12 edges, 8 corners).
class CubieSpec {
  const CubieSpec({
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    required this.stickerIndicesByFace,
  });

  /// Zero-based index among all 26 outer cubies (or `-1` for the internal core).
  final int id;
  final int x;
  final int y;
  final int z;

  /// Maps each outward-facing [CubeFace] on this cubie to its exact global
  /// sticker index (`0..53`) in `CubeState`.
  final Map<CubeFace, int> stickerIndicesByFace;

  bool get isCore => x == 0 && y == 0 && z == 0;
  bool get isCenter => (x.abs() + y.abs() + z.abs()) == 1;
  bool get isEdge => (x.abs() + y.abs() + z.abs()) == 2;
  bool get isCorner => (x.abs() + y.abs() + z.abs()) == 3;

  /// World-space translation vector scaled by [spacing].
  Vector3 worldPosition([double spacing = Cube3dGeometry.cubieSpacing]) =>
      Vector3(x * spacing, y * spacing, z * spacing);

  /// True if this cubie belongs to the outer layer rotated by [face].
  bool isInLayer(CubeFace face) {
    return switch (face) {
      CubeFace.up => y == 1,
      CubeFace.down => y == -1,
      CubeFace.right => x == 1,
      CubeFace.left => x == -1,
      CubeFace.front => z == 1,
      CubeFace.back => z == -1,
    };
  }
}

/// Raw triangle-mesh buffers ready to upload into Google Filament via
/// `thermion_dart`'s `Geometry`.
class ProceduralMeshData {
  const ProceduralMeshData({
    required this.vertices,
    required this.normals,
    required this.uvs,
    required this.indices,
  });

  final Float32List vertices;
  final Float32List normals;
  final Float32List uvs;
  final List<int> indices;
}

/// Pure-Dart geometry and quaternion kinematics shared by both the live
/// `thermion_flutter` Filament renderer and the animated software 3D fallback.
abstract final class Cube3dGeometry {
  /// Side length of each individual beveled cubie mesh.
  static const double cubieSize = 0.94;

  /// Center-to-center distance between neighboring cubies in world units.
  static const double cubieSpacing = 1.0;

  /// Slight offset placing each sticker plate proud of the dark cubie surface
  /// to avoid z-fighting.
  static const double stickerOffset = cubieSize / 2 + 0.012;

  /// Thickness of each raised sticker plate.
  static const double stickerThickness = 0.018;

  /// Width/height of each sticker plate relative to its cubie face.
  static const double stickerSize = 0.80;

  /// Default isometric orbit yaw (radians) showing Top (`U`), Front (`F`), Right (`R`).
  static const double defaultCameraYaw = 0.68;

  /// Default isometric orbit pitch (radians).
  static const double defaultCameraPitch = 0.56;

  /// Default orbit distance in world units.
  static const double defaultCameraDistance = 8.4;

  /// Canonical 1 internal core coordinate.
  static const CubieSpec coreCubie = CubieSpec(
    id: -1,
    x: 0,
    y: 0,
    z: 0,
    stickerIndicesByFace: {},
  );

  /// All 26 outer cubies with exact 54-sticker mapping matching `CubeState`.
  static final List<CubieSpec> outerCubies = List<CubieSpec>.unmodifiable(
    _buildOuterCubies(),
  );

  static List<CubieSpec> _buildOuterCubies() {
    final result = <CubieSpec>[];
    var id = 0;
    for (var y = -1; y <= 1; y++) {
      for (var z = -1; z <= 1; z++) {
        for (var x = -1; x <= 1; x++) {
          if (x == 0 && y == 0 && z == 0) continue;
          final stickers = <CubeFace, int>{};
          if (y == 1) {
            stickers[CubeFace.up] = CubeFace.up.stickerIndex(z + 1, x + 1);
          }
          if (y == -1) {
            stickers[CubeFace.down] = CubeFace.down.stickerIndex(1 - z, x + 1);
          }
          if (z == 1) {
            stickers[CubeFace.front] =
                CubeFace.front.stickerIndex(1 - y, x + 1);
          }
          if (z == -1) {
            stickers[CubeFace.back] = CubeFace.back.stickerIndex(1 - y, 1 - x);
          }
          if (x == 1) {
            stickers[CubeFace.right] =
                CubeFace.right.stickerIndex(1 - y, 1 - z);
          }
          if (x == -1) {
            stickers[CubeFace.left] = CubeFace.left.stickerIndex(1 - y, z + 1);
          }
          result.add(
            CubieSpec(
              id: id++,
              x: x,
              y: y,
              z: z,
              stickerIndicesByFace: Map<CubeFace, int>.unmodifiable(stickers),
            ),
          );
        }
      }
    }
    return result;
  }

  /// Returns the outward unit normal vector for [face].
  static Vector3 outwardNormal(CubeFace face) {
    return switch (face) {
      CubeFace.up => Vector3(0, 1, 0),
      CubeFace.down => Vector3(0, -1, 0),
      CubeFace.right => Vector3(1, 0, 0),
      CubeFace.left => Vector3(-1, 0, 0),
      CubeFace.front => Vector3(0, 0, 1),
      CubeFace.back => Vector3(0, 0, -1),
    };
  }

  /// Returns the world rotation axis corresponding to [face]'s outer layer.
  static Vector3 rotationAxis(CubeFace face) {
    return switch (face) {
      CubeFace.up || CubeFace.down => Vector3(0, 1, 0),
      CubeFace.right || CubeFace.left => Vector3(1, 0, 0),
      CubeFace.front || CubeFace.back => Vector3(0, 0, 1),
    };
  }

  /// Signed rotation angle (in radians) around [rotationAxis] for [move].
  ///
  /// Verified against the right-hand rule so looking directly at [move.face]
  /// from outside the cube turns clockwise for [MoveModifier.clockwise].
  static double rotationAngle(CubeMove move) {
    final baseSign = switch (move.face) {
      CubeFace.up => -1.0, // CW looking down from +Y
      CubeFace.down => 1.0, // CW looking up from -Y
      CubeFace.right => -1.0, // CW looking from +X
      CubeFace.left => 1.0, // CW looking from -X
      CubeFace.front => -1.0, // CW looking from +Z
      CubeFace.back => 1.0, // CW looking from -Z
    };
    final magnitude = switch (move.modifier) {
      MoveModifier.clockwise => math.pi / 2,
      MoveModifier.counterClockwise => -math.pi / 2,
      MoveModifier.halfTurn => math.pi,
    };
    return baseSign * magnitude;
  }

  /// Computes a rotation quaternion around [move.face] scaled by normalized
  /// progress [t] (`0.0..1.0`).
  static Quaternion layerQuaternion(CubeMove move, double t) {
    final axis = rotationAxis(move.face);
    final angle = rotationAngle(move) * t;
    return Quaternion.axisAngle(axis, angle);
  }

  /// Returns the exact 9 outer cubies belonging to [face]'s layer.
  static List<CubieSpec> cubiesInLayer(CubeFace face) =>
      outerCubies.where((c) => c.isInLayer(face)).toList(growable: false);

  /// Generates a chamfered / beveled box mesh centered at `(0, 0, 0)` so
  /// Filament PBR highlights gleam cleanly along every cubie edge.
  static ProceduralMeshData buildBeveledBox({
    double size = cubieSize,
    double bevel = 0.08,
  }) {
    final h = size / 2;
    final i = (h - bevel).clamp(0.05, h);
    final verts = <double>[];
    final norms = <double>[];
    final uvs = <double>[];
    final indices = <int>[];

    void addQuad(
      Vector3 a,
      Vector3 b,
      Vector3 c,
      Vector3 d,
      Vector3 normal,
    ) {
      final base = verts.length ~/ 3;
      final n = normal.normalized();
      for (final p in [a, b, c, d]) {
        verts.addAll([p.x, p.y, p.z]);
        norms.addAll([n.x, n.y, n.z]);
      }
      uvs.addAll([0, 0, 1, 0, 1, 1, 0, 1]);
      indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
    }

    void addTri(Vector3 a, Vector3 b, Vector3 c, Vector3 normal) {
      final base = verts.length ~/ 3;
      final n = normal.normalized();
      for (final p in [a, b, c]) {
        verts.addAll([p.x, p.y, p.z]);
        norms.addAll([n.x, n.y, n.z]);
      }
      uvs.addAll([0, 0, 1, 0, 0.5, 1]);
      indices.addAll([base, base + 1, base + 2]);
    }

    // 6 flat inner faces.
    // +Z
    addQuad(Vector3(-i, -i, h), Vector3(i, -i, h), Vector3(i, i, h),
        Vector3(-i, i, h), Vector3(0, 0, 1));
    // -Z
    addQuad(Vector3(i, -i, -h), Vector3(-i, -i, -h), Vector3(-i, i, -h),
        Vector3(i, i, -h), Vector3(0, 0, -1));
    // +X
    addQuad(Vector3(h, -i, i), Vector3(h, -i, -i), Vector3(h, i, -i),
        Vector3(h, i, i), Vector3(1, 0, 0));
    // -X
    addQuad(Vector3(-h, -i, -i), Vector3(-h, -i, i), Vector3(-h, i, i),
        Vector3(-h, i, -i), Vector3(-1, 0, 0));
    // +Y
    addQuad(Vector3(-i, h, i), Vector3(i, h, i), Vector3(i, h, -i),
        Vector3(-i, h, -i), Vector3(0, 1, 0));
    // -Y
    addQuad(Vector3(-i, -h, -i), Vector3(i, -h, -i), Vector3(i, -h, i),
        Vector3(-i, -h, i), Vector3(0, -1, 0));

    // 12 chamfered edge bevel quads.
    // 4 around +Z/+Y/+X...
    addQuad(Vector3(-i, i, h), Vector3(i, i, h), Vector3(i, h, i),
        Vector3(-i, h, i), Vector3(0, 1, 1));
    addQuad(Vector3(i, -i, h), Vector3(-i, -i, h), Vector3(-i, -h, i),
        Vector3(i, -h, i), Vector3(0, -1, 1));
    addQuad(Vector3(i, -i, h), Vector3(i, i, h), Vector3(h, i, i),
        Vector3(h, -i, i), Vector3(1, 0, 1));
    addQuad(Vector3(-i, i, h), Vector3(-i, -i, h), Vector3(-h, -i, i),
        Vector3(-h, i, i), Vector3(-1, 0, 1));

    // 4 around -Z
    addQuad(Vector3(i, i, -h), Vector3(-i, i, -h), Vector3(-i, h, -i),
        Vector3(i, h, -i), Vector3(0, 1, -1));
    addQuad(Vector3(-i, -i, -h), Vector3(i, -i, -h), Vector3(i, -h, -i),
        Vector3(-i, -h, -i), Vector3(0, -1, -1));
    addQuad(Vector3(i, i, -h), Vector3(i, -i, -h), Vector3(h, -i, -i),
        Vector3(h, i, -i), Vector3(1, 0, -1));
    addQuad(Vector3(-i, -i, -h), Vector3(-i, i, -h), Vector3(-h, i, -i),
        Vector3(-h, -i, -i), Vector3(-1, 0, -1));

    // 4 vertical X-Y edges
    addQuad(Vector3(h, i, i), Vector3(h, i, -i), Vector3(i, h, -i),
        Vector3(i, h, i), Vector3(1, 1, 0));
    addQuad(Vector3(-h, i, -i), Vector3(-h, i, i), Vector3(-i, h, i),
        Vector3(-i, h, -i), Vector3(-1, 1, 0));
    addQuad(Vector3(h, -i, -i), Vector3(h, -i, i), Vector3(i, -h, i),
        Vector3(i, -h, -i), Vector3(1, -1, 0));
    addQuad(Vector3(-h, -i, i), Vector3(-h, -i, -i), Vector3(-i, -h, -i),
        Vector3(-i, -h, i), Vector3(-1, -1, 0));

    // 8 chamfered corner triangles.
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        for (final sz in const [-1.0, 1.0]) {
          final px = Vector3(sx * h, sy * i, sz * i);
          final py = Vector3(sx * i, sy * h, sz * i);
          final pz = Vector3(sx * i, sy * i, sz * h);
          final n = Vector3(sx, sy, sz);
          if (sx * sy * sz > 0) {
            addTri(px, py, pz, n);
          } else {
            addTri(px, pz, py, n);
          }
        }
      }
    }

    return ProceduralMeshData(
      vertices: Float32List.fromList(verts),
      normals: Float32List.fromList(norms),
      uvs: Float32List.fromList(uvs),
      indices: indices,
    );
  }

  /// Generates a slightly raised, flat sticker plate oriented flush on [face]
  /// of a cubie centered at `(0, 0, 0)`.
  static ProceduralMeshData buildStickerPlate(
    CubeFace face, {
    double size = stickerSize,
    double thickness = stickerThickness,
    double offset = stickerOffset,
  }) {
    final h = size / 2;
    final zOuter = offset + thickness / 2;
    final zInner = offset - thickness / 2;

    final verts = <double>[];
    final norms = <double>[];
    final uvs = <double>[];
    final indices = <int>[];

    // Rotate from canonical +Z plate orientation onto target [face].
    final basis = switch (face) {
      CubeFace.front => Matrix3.identity(),
      CubeFace.back => Matrix3.rotationY(math.pi),
      CubeFace.right => Matrix3.rotationY(math.pi / 2),
      CubeFace.left => Matrix3.rotationY(-math.pi / 2),
      CubeFace.up => Matrix3.rotationX(-math.pi / 2),
      CubeFace.down => Matrix3.rotationX(math.pi / 2),
    };

    void addQuad(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Vector3 normal) {
      final base = verts.length ~/ 3;
      final n = basis.transformed(normal).normalized();
      for (final p in [a, b, c, d]) {
        final tp = basis.transformed(p);
        verts.addAll([tp.x, tp.y, tp.z]);
        norms.addAll([n.x, n.y, n.z]);
      }
      uvs.addAll([0, 0, 1, 0, 1, 1, 0, 1]);
      indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
    }

    // Outer face
    addQuad(
      Vector3(-h, -h, zOuter),
      Vector3(h, -h, zOuter),
      Vector3(h, h, zOuter),
      Vector3(-h, h, zOuter),
      Vector3(0, 0, 1),
    );
    // 4 raised beveled rim sides
    addQuad(
      Vector3(-h, h, zOuter),
      Vector3(h, h, zOuter),
      Vector3(h, h, zInner),
      Vector3(-h, h, zInner),
      Vector3(0, 1, 0),
    );
    addQuad(
      Vector3(h, -h, zOuter),
      Vector3(-h, -h, zOuter),
      Vector3(-h, -h, zInner),
      Vector3(h, -h, zInner),
      Vector3(0, -1, 0),
    );
    addQuad(
      Vector3(h, -h, zOuter),
      Vector3(h, h, zOuter),
      Vector3(h, h, zInner),
      Vector3(h, -h, zInner),
      Vector3(1, 0, 0),
    );
    addQuad(
      Vector3(-h, h, zOuter),
      Vector3(-h, -h, zOuter),
      Vector3(-h, -h, zInner),
      Vector3(-h, h, zInner),
      Vector3(-1, 0, 0),
    );

    return ProceduralMeshData(
      vertices: Float32List.fromList(verts),
      normals: Float32List.fromList(norms),
      uvs: Float32List.fromList(uvs),
      indices: indices,
    );
  }
}
