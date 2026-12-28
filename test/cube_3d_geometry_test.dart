import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/core/models/cube_face.dart';
import 'package:rubiks_cube_solver/core/models/cube_move.dart';
import 'package:rubiks_cube_solver/core/models/cube_state.dart';
import 'package:rubiks_cube_solver/features/cube_3d/domain/cube_3d_geometry.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  group('Cube3dGeometry', () {
    test('assembles 1 core + 26 outer cubies (6 centers, 12 edges, 8 corners)',
        () {
      expect(Cube3dGeometry.coreCubie.isCore, isTrue);
      expect(Cube3dGeometry.outerCubies.length, 26);
      expect(Cube3dGeometry.outerCubies.where((c) => c.isCenter).length, 6);
      expect(Cube3dGeometry.outerCubies.where((c) => c.isEdge).length, 12);
      expect(Cube3dGeometry.outerCubies.where((c) => c.isCorner).length, 8);
    });

    test('maps every single one of the 54 stickers uniquely and accurately', () {
      final seen = <int>{};
      for (final cubie in Cube3dGeometry.outerCubies) {
        for (final idx in cubie.stickerIndicesByFace.values) {
          expect(seen.add(idx), isTrue, reason: 'Duplicate sticker index $idx');
        }
      }
      expect(seen.length, 54);
      expect(seen.reduce((a, b) => a < b ? a : b), 0);
      expect(seen.reduce((a, b) => a > b ? a : b), 53);

      // Verify exact corner matches against CubeState.cornerSlots.
      final ufr = Cube3dGeometry.outerCubies
          .firstWhere((c) => c.x == 1 && c.y == 1 && c.z == 1);
      expect(ufr.stickerIndicesByFace[CubeFace.up], 8);
      expect(ufr.stickerIndicesByFace[CubeFace.front], 20);
      expect(ufr.stickerIndicesByFace[CubeFace.right], 9);

      final ubl = Cube3dGeometry.outerCubies
          .firstWhere((c) => c.x == -1 && c.y == 1 && c.z == -1);
      expect(ubl.stickerIndicesByFace[CubeFace.up], 0);
      expect(ubl.stickerIndicesByFace[CubeFace.back], 47);
      expect(ubl.stickerIndicesByFace[CubeFace.left], 36);

      // Cross-check every CubeState corner slot exists on one exact cubie.
      for (final slot in CubeState.cornerSlots) {
        final matching = Cube3dGeometry.outerCubies.where((c) {
          final indices = c.stickerIndicesByFace.values.toSet();
          return indices.containsAll(slot.indices);
        }).toList();
        expect(matching.length, 1, reason: 'Corner ${slot.name} mismatch');
      }
    });

    test('each outer face layer selects exactly 9 cubies', () {
      for (final face in CubeFace.values) {
        expect(
          Cube3dGeometry.cubiesInLayer(face).length,
          9,
          reason: 'Layer $face must contain 9 cubies',
        );
      }
    });

    test('quaternion layer turns match right-hand-rule clockwise moves', () {
      // U clockwise rotates UFR (1, 1, 1) -> UFL (-1, 1, 1).
      final uRot = Cube3dGeometry.layerQuaternion(
        const CubeMove(CubeFace.up, MoveModifier.clockwise),
        1.0,
      );
      final uResult = uRot.rotated(Vector3(1, 1, 1));
      expect(uResult.x, closeTo(-1, 1e-6));
      expect(uResult.y, closeTo(1, 1e-6));
      expect(uResult.z, closeTo(1, 1e-6));

      // R clockwise rotates UFR (1, 1, 1) -> UBR (1, 1, -1).
      final rRot = Cube3dGeometry.layerQuaternion(
        const CubeMove(CubeFace.right, MoveModifier.clockwise),
        1.0,
      );
      final rResult = rRot.rotated(Vector3(1, 1, 1));
      expect(rResult.x, closeTo(1, 1e-6));
      expect(rResult.y, closeTo(1, 1e-6));
      expect(rResult.z, closeTo(-1, 1e-6));

      // F clockwise rotates UFR (1, 1, 1) -> DFR (1, -1, 1).
      final fRot = Cube3dGeometry.layerQuaternion(
        const CubeMove(CubeFace.front, MoveModifier.clockwise),
        1.0,
      );
      final fResult = fRot.rotated(Vector3(1, 1, 1));
      expect(fResult.x, closeTo(1, 1e-6));
      expect(fResult.y, closeTo(-1, 1e-6));
      expect(fResult.z, closeTo(1, 1e-6));
    });

    test('procedural beveled box and raised sticker plate meshes are valid', () {
      final box = Cube3dGeometry.buildBeveledBox();
      expect(box.vertices.length % 3, 0);
      expect(box.normals.length, box.vertices.length);
      expect(box.uvs.length, (box.vertices.length ~/ 3) * 2);
      expect(box.indices.length % 3, 0);
      expect(box.indices, isNotEmpty);

      for (final face in CubeFace.values) {
        final plate = Cube3dGeometry.buildStickerPlate(face);
        expect(plate.vertices.length % 3, 0);
        expect(plate.normals.length, plate.vertices.length);
        expect(plate.indices.length % 3, 0);
        expect(plate.indices, isNotEmpty);
      }
    });
  });
}
