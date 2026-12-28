import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_face.dart';
import '../../../core/models/cube_move.dart';
import '../../../core/models/cube_state.dart';
import '../domain/cube_solver.dart';
import '../domain/solver_step.dart';

/// Clockwise order of side faces around `D` (Yellow) when looking directly at
/// the Yellow face (which matches viewer `F -> L -> B -> R` when Yellow is held
/// on top after a `z2` flip).
const List<CubeFace> _sideFacesCWFromD = [
  CubeFace.front, // 0: Green
  CubeFace.right, // 1: Red   (viewer's Left when holding Green + Yellow-up)
  CubeFace.back,  // 2: Blue
  CubeFace.left,  // 3: Orange (viewer's Right when holding Green + Yellow-up)
];

/// Returns the `D` turn needed to align a piece from [fromFace] to [toFace].
List<CubeMove> _alignDownFace(CubeFace fromFace, CubeFace toFace) {
  final fromIdx = _sideFacesCWFromD.indexOf(fromFace);
  final toIdx = _sideFacesCWFromD.indexOf(toFace);
  final diff = (toIdx - fromIdx + 4) % 4;
  return _downTurns(diff);
}

List<CubeMove> _downTurns(int quarterTurnsCW) {
  return switch (quarterTurnsCW % 4) {
    1 => const [CubeMove(CubeFace.down, MoveModifier.clockwise)],
    2 => const [CubeMove(CubeFace.down, MoveModifier.halfTurn)],
    3 => const [CubeMove(CubeFace.down, MoveModifier.counterClockwise)],
    _ => const [],
  };
}

/// Returns the face immediately to the right when looking straight at [face]
/// with `U` (White) on top.
CubeFace _rightNeighborWhiteUp(CubeFace face) {
  return switch (face) {
    CubeFace.front => CubeFace.right,
    CubeFace.right => CubeFace.back,
    CubeFace.back => CubeFace.left,
    CubeFace.left => CubeFace.front,
    _ => throw ArgumentError('Expected a side face, got $face'),
  };
}

/// Maps classic Yellow-on-top (`U`=Yellow, `D`=White) Singmaster algorithms
/// into exact `CubeState` (`U`=White, `D`=Yellow) outer-face moves.
///
/// A `z2` flip (180° around Front-Back) is a proper 3D rotation (`det = +1`),
/// so clockwise quarter-turns remain clockwise on every mapped physical face.
abstract final class _YellowUpFrame {
  /// Yellow-layer edges in clockwise order (`F`, `L`, `B`, `R` from Yellow-up).
  static const List<EdgeSlot> edgesCW = [
    EdgeSlot('DF', 28, 25, CubeFace.down, CubeFace.front),
    EdgeSlot('DR', 32, 16, CubeFace.down, CubeFace.right),
    EdgeSlot('DB', 34, 52, CubeFace.down, CubeFace.back),
    EdgeSlot('DL', 30, 43, CubeFace.down, CubeFace.left),
  ];

  /// Yellow-layer corners in clockwise order around Yellow:
  /// between side `i` and side `(i + 1) % 4`.
  static const List<CornerSlot> cornersCW = [
    CornerSlot('DFR', 29, 26, 15, CubeFace.down, CubeFace.front, CubeFace.right),
    CornerSlot('DBR', 35, 17, 51, CubeFace.down, CubeFace.right, CubeFace.back),
    CornerSlot('DBL', 33, 53, 42, CubeFace.down, CubeFace.back, CubeFace.left),
    CornerSlot('DFL', 27, 44, 24, CubeFace.down, CubeFace.left, CubeFace.front),
  ];

  /// Middle-layer edges in clockwise order between side `i` and side `(i + 1) % 4`.
  static const List<EdgeSlot> middleEdgesCW = [
    EdgeSlot('FR', 23, 12, CubeFace.front, CubeFace.right),
    EdgeSlot('BR', 48, 14, CubeFace.back, CubeFace.right),
    EdgeSlot('BL', 50, 39, CubeFace.back, CubeFace.left),
    EdgeSlot('FL', 21, 41, CubeFace.front, CubeFace.left),
  ];

  /// Viewer's `UFL` corner index for a given [yRot] (`0..3`).
  static CornerSlot cornerUFL(int yRot) => cornersCW[yRot % 4];

  /// Viewer's `UBL` corner index for a given [yRot] (`0..3`).
  static CornerSlot cornerUBL(int yRot) => cornersCW[(yRot + 1) % 4];

  /// Viewer's `UBR` corner index for a given [yRot] (`0..3`).
  static CornerSlot cornerUBR(int yRot) => cornersCW[(yRot + 2) % 4];

  /// Viewer's `UFR` corner index for a given [yRot] (`0..3`).
  static CornerSlot cornerUFR(int yRot) => cornersCW[(yRot + 3) % 4];

  /// Viewer's `UF` edge for a given [yRot] (`0..3`).
  static EdgeSlot edgeUF(int yRot) => edgesCW[yRot % 4];

  /// Viewer's `UL` edge for a given [yRot] (`0..3`).
  static EdgeSlot edgeUL(int yRot) => edgesCW[(yRot + 1) % 4];

  /// Viewer's `UB` edge for a given [yRot] (`0..3`).
  static EdgeSlot edgeUB(int yRot) => edgesCW[(yRot + 2) % 4];

  /// Viewer's `UR` edge for a given [yRot] (`0..3`).
  static EdgeSlot edgeUR(int yRot) => edgesCW[(yRot + 3) % 4];

  /// Translates a textbook Yellow-up algorithm string (e.g. `F R U R' U' F'`)
  /// held with `_sideFacesCWFromD[yRot]` facing you into physical [CubeMove]s.
  static List<CubeMove> mapAlgorithm(String yellowUpNotation, {int yRot = 0}) {
    final rot = yRot % 4;
    final parsed = CubeMove.parseSequence(yellowUpNotation);
    return parsed.map((move) {
      final mappedFace = switch (move.face) {
        CubeFace.up => CubeFace.down, // Yellow
        CubeFace.down => CubeFace.up, // White
        CubeFace.front => _sideFacesCWFromD[rot],
        CubeFace.left => _sideFacesCWFromD[(rot + 1) % 4],
        CubeFace.back => _sideFacesCWFromD[(rot + 2) % 4],
        CubeFace.right => _sideFacesCWFromD[(rot + 3) % 4],
      };
      return CubeMove(mappedFace, move.modifier);
    }).toList(growable: false);
  }
}

/// Stage 1: Builds the White Cross on the `U` face with every side edge color
/// matching its adjacent center.
class WhiteCrossStage implements BeginnerSolverStage {
  const WhiteCrossStage();

  @override
  TutorialStage get stage => TutorialStage.whiteCross;

  @override
  bool get isImplemented => true;

  static const _targets = [
    EdgeSlot('UF', 7, 19, CubeFace.up, CubeFace.front),
    EdgeSlot('UR', 5, 10, CubeFace.up, CubeFace.right),
    EdgeSlot('UB', 1, 46, CubeFace.up, CubeFace.back),
    EdgeSlot('UL', 3, 37, CubeFace.up, CubeFace.left),
  ];

  static const _downSlotForFace = {
    CubeFace.front: EdgeSlot('DF', 28, 25, CubeFace.down, CubeFace.front),
    CubeFace.right: EdgeSlot('DR', 32, 16, CubeFace.down, CubeFace.right),
    CubeFace.back: EdgeSlot('DB', 34, 52, CubeFace.down, CubeFace.back),
    CubeFace.left: EdgeSlot('DL', 30, 43, CubeFace.down, CubeFace.left),
  };

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;
    final white = state.centerColor(CubeFace.up);

    for (final targetSlot in _targets) {
      final sideColor = state.centerColor(targetSlot.faceB);
      if (state[targetSlot.indexA] == white &&
          state[targetSlot.indexB] == sideColor) {
        continue;
      }

      final startState = state;
      final moves = <CubeMove>[];

      var currentSlot = _findEdge(state, white, sideColor);
      final targetIndices = <int>{...currentSlot.indices, ...targetSlot.indices};
      final reason = StringBuffer(
        'We need the White–${sideColor.label} edge in the top cross so its '
        'White sticker joins the ${targetSlot.faceB.label} side of the cross '
        'and its ${sideColor.label} sticker matches the ${targetSlot.faceB.label} center. ',
      );

      if (currentSlot.faceA == CubeFace.up) {
        final drop = CubeMove(currentSlot.faceB, MoveModifier.halfTurn);
        moves.add(drop);
        state = state.applyMove(drop);
        reason.write(
          'First, turn ${currentSlot.faceB.label} twice (${drop.notation}) to '
          'drop it down to the bottom layer safely. ',
        );
      } else if (currentSlot.faceA != CubeFace.down) {
        final extract = _extractMiddleEdge(currentSlot.name);
        moves.addAll(extract);
        state = state.applyMoves(extract);
        reason.write(
          'First, pop it from the middle layer into the bottom layer while '
          'protecting finished cross pieces (${CubeMove.formatSequence(extract)}). ',
        );
      }

      currentSlot = _findEdge(state, white, sideColor);
      final align = _alignDownFace(currentSlot.faceB, targetSlot.faceB);
      if (align.isNotEmpty) {
        moves.addAll(align);
        state = state.applyMoves(align);
        reason.write(
          'Line it up under the ${targetSlot.faceB.label} center '
          '(${CubeMove.formatSequence(align)}). ',
        );
      }

      final downSlot = _downSlotForFace[targetSlot.faceB]!;
      if (state[downSlot.indexA] == white) {
        final lift = CubeMove(targetSlot.faceB, MoveModifier.halfTurn);
        moves.add(lift);
        state = state.applyMove(lift);
        reason.write(
          'Since White faces down, flip it straight up with ${lift.notation}!',
        );
      } else {
        final right = _rightNeighborWhiteUp(targetSlot.faceB);
        final flipInsert = [
          CubeMove(targetSlot.faceB, MoveModifier.counterClockwise),
          const CubeMove(CubeFace.up, MoveModifier.counterClockwise),
          CubeMove(right, MoveModifier.clockwise),
          const CubeMove(CubeFace.up, MoveModifier.clockwise),
        ];
        moves.addAll(flipInsert);
        state = state.applyMoves(flipInsert);
        reason.write(
          'Since White faces outward (flipped), use the 4-move flip insert '
          '(${CubeMove.formatSequence(flipInsert)}) to orient and seat it '
          'without disturbing finished cross edges.',
        );
      }

      steps.add(
        SolverStep(
          stage: stage,
          title: 'Place White–${sideColor.label} Edge (${targetSlot.name})',
          explanation: reason.toString().trim(),
          targetStickerIndices: targetIndices.toList(growable: false),
          moves: CubeMove.simplify(moves),
          startState: startState,
        ),
      );
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'White Cross Already Complete',
          explanation:
              'All four White edges match their side center colors. Move on to '
              'Stage 2 to finish the White corners.',
          targetStickerIndices: const [1, 3, 5, 7, 10, 19, 37, 46],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }

  List<CubeMove> _extractMiddleEdge(String slotName) {
    return switch (slotName) {
      'FR' => const [
          CubeMove(CubeFace.front, MoveModifier.clockwise),
          CubeMove(CubeFace.down, MoveModifier.clockwise),
          CubeMove(CubeFace.front, MoveModifier.counterClockwise),
        ],
      'FL' => const [
          CubeMove(CubeFace.front, MoveModifier.counterClockwise),
          CubeMove(CubeFace.down, MoveModifier.counterClockwise),
          CubeMove(CubeFace.front, MoveModifier.clockwise),
        ],
      'BR' => const [
          CubeMove(CubeFace.back, MoveModifier.counterClockwise),
          CubeMove(CubeFace.down, MoveModifier.counterClockwise),
          CubeMove(CubeFace.back, MoveModifier.clockwise),
        ],
      'BL' => const [
          CubeMove(CubeFace.back, MoveModifier.clockwise),
          CubeMove(CubeFace.down, MoveModifier.clockwise),
          CubeMove(CubeFace.back, MoveModifier.counterClockwise),
        ],
      _ => const [],
    };
  }
}

/// Stage 2: Solves all four White corners on the `U` layer using the beginner
/// right-hand trigger (`R' D' R D` / `D' R' D R`).
class WhiteCornersStage implements BeginnerSolverStage {
  const WhiteCornersStage();

  @override
  TutorialStage get stage => TutorialStage.whiteCorners;

  @override
  bool get isImplemented => true;

  static const _targets = [
    (
      uSlot: CornerSlot('UFR', 8, 20, 9, CubeFace.up, CubeFace.front, CubeFace.right),
      dSlot: CornerSlot('DFR', 29, 26, 15, CubeFace.down, CubeFace.front, CubeFace.right),
    ),
    (
      uSlot: CornerSlot('UBR', 2, 11, 45, CubeFace.up, CubeFace.right, CubeFace.back),
      dSlot: CornerSlot('DBR', 35, 17, 51, CubeFace.down, CubeFace.right, CubeFace.back),
    ),
    (
      uSlot: CornerSlot('UBL', 0, 47, 36, CubeFace.up, CubeFace.back, CubeFace.left),
      dSlot: CornerSlot('DBL', 33, 53, 42, CubeFace.down, CubeFace.back, CubeFace.left),
    ),
    (
      uSlot: CornerSlot('UFL', 6, 38, 18, CubeFace.up, CubeFace.left, CubeFace.front),
      dSlot: CornerSlot('DFL', 27, 44, 24, CubeFace.down, CubeFace.left, CubeFace.front),
    ),
  ];

  static const _downCornerByName = {
    'DFR': CornerSlot('DFR', 29, 26, 15, CubeFace.down, CubeFace.front, CubeFace.right),
    'DBR': CornerSlot('DBR', 35, 17, 51, CubeFace.down, CubeFace.right, CubeFace.back),
    'DBL': CornerSlot('DBL', 33, 53, 42, CubeFace.down, CubeFace.back, CubeFace.left),
    'DFL': CornerSlot('DFL', 27, 44, 24, CubeFace.down, CubeFace.left, CubeFace.front),
  };

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;
    final white = state.centerColor(CubeFace.up);

    for (final target in _targets) {
      final uSlot = target.uSlot;
      final dSlot = target.dSlot;
      final colorA = state.centerColor(uSlot.faceB);
      final colorB = state.centerColor(uSlot.faceC);

      if (_isCornerSolved(state, uSlot, white, colorA, colorB)) {
        continue;
      }

      final startState = state;
      final moves = <CubeMove>[];
      var currentSlot = _findCorner(state, white, colorA, colorB);
      final targetIndices = <int>{...currentSlot.indices, ...uSlot.indices};
      final reason = StringBuffer(
        'Now we place the White–${colorA.label}–${colorB.label} corner into '
        'slot ${uSlot.name} to finish that corner of the first layer. ',
      );

      if (currentSlot.faceA == CubeFace.up) {
        final rightFace = _rightFaceOfUpCorner(currentSlot.name);
        final pop = [
          CubeMove(rightFace, MoveModifier.counterClockwise),
          const CubeMove(CubeFace.down, MoveModifier.counterClockwise),
          CubeMove(rightFace, MoveModifier.clockwise),
          const CubeMove(CubeFace.down, MoveModifier.clockwise),
        ];
        moves.addAll(pop);
        state = state.applyMoves(pop);
        reason.write(
          'It is stuck in the top layer (${currentSlot.name}), so we kick it '
          'out with ${CubeMove.formatSequence(pop)}. ',
        );
      }

      currentSlot = _findCorner(state, white, colorA, colorB);
      final alignedD = _downCornerByName[currentSlot.name]!;
      final align = _alignDownFace(alignedD.faceB, uSlot.faceB);
      if (align.isNotEmpty) {
        moves.addAll(align);
        state = state.applyMoves(align);
        reason.write(
          'Turn the bottom layer (${CubeMove.formatSequence(align)}) to park '
          'it directly below ${uSlot.name}. ',
        );
      }

      final rightFace = uSlot.faceC;
      if (state[dSlot.indexB] == white) {
        final shortcut = [
          const CubeMove(CubeFace.down, MoveModifier.counterClockwise),
          CubeMove(rightFace, MoveModifier.counterClockwise),
          const CubeMove(CubeFace.down, MoveModifier.clockwise),
          CubeMove(rightFace, MoveModifier.clockwise),
        ];
        moves.addAll(shortcut);
        state = state.applyMoves(shortcut);
        reason.write(
          'White faces the front side, so ${CubeMove.formatSequence(shortcut)} '
          'slides it straight home in 4 moves!',
        );
      } else {
        final trigger = [
          CubeMove(rightFace, MoveModifier.counterClockwise),
          const CubeMove(CubeFace.down, MoveModifier.counterClockwise),
          CubeMove(rightFace, MoveModifier.clockwise),
          const CubeMove(CubeFace.down, MoveModifier.clockwise),
        ];
        var reps = 0;
        while (!_isCornerSolved(state, uSlot, white, colorA, colorB) &&
            reps < 5) {
          moves.addAll(trigger);
          state = state.applyMoves(trigger);
          reps++;
        }
        reason.write(
          'Repeat the beginner trigger (${CubeMove.formatSequence(trigger)}) '
          '$reps ${reps == 1 ? 'time' : 'times'} until White faces up and all '
          'side colors match.',
        );
      }

      steps.add(
        SolverStep(
          stage: stage,
          title: 'Insert White–${colorA.label}–${colorB.label} Corner (${uSlot.name})',
          explanation: reason.toString().trim(),
          targetStickerIndices: targetIndices.toList(growable: false),
          moves: CubeMove.simplify(moves),
          startState: startState,
        ),
      );
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'White Layer Complete',
          explanation:
              'All four White corners and the White cross are solved. Flip the '
              'cube mentally so Yellow (`D` face in the net) is on top for '
              'Stages 3–7.',
          targetStickerIndices: const [0, 2, 6, 8, 9, 11, 18, 20, 36, 38, 45, 47],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }

  CubeFace _rightFaceOfUpCorner(String slotName) {
    return switch (slotName) {
      'UFR' => CubeFace.right,
      'UBR' => CubeFace.back,
      'UBL' => CubeFace.left,
      'UFL' => CubeFace.front,
      _ => throw ArgumentError('Unexpected up corner slot: $slotName'),
    };
  }

  bool _isCornerSolved(
    CubeState state,
    CornerSlot slot,
    CubeColor uColor,
    CubeColor aColor,
    CubeColor bColor,
  ) {
    return state[slot.indexA] == uColor &&
        state[slot.indexB] == aColor &&
        state[slot.indexC] == bColor;
  }
}

/// Stage 3: Inserts the four non-Yellow middle-layer edges using the standard
/// Left (`U' L' U L U F U' F'`) and Right (`U R U' R' U' F' U F`) algorithms
/// in the Yellow-on-top frame.
class MiddleLayerStage implements BeginnerSolverStage {
  const MiddleLayerStage();

  @override
  TutorialStage get stage => TutorialStage.middleLayer;

  @override
  bool get isImplemented => true;

  static const _leftInsertAlg = "U' L' U L U F U' F'";
  static const _rightInsertAlg = "U R U' R' U' F' U F";

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;
    final yellow = state.centerColor(CubeFace.down);

    for (final slot in _YellowUpFrame.middleEdgesCW) {
      final colorA = state.centerColor(slot.faceA);
      final colorB = state.centerColor(slot.faceB);
      if (state[slot.indexA] == colorA && state[slot.indexB] == colorB) {
        continue;
      }

      final startState = state;
      final moves = <CubeMove>[];
      var currentSlot = _findEdge(state, colorA, colorB);
      final targetIndices = <int>{...currentSlot.indices, ...slot.indices};
      final reason = StringBuffer(
        'With Yellow (`D`) on top, place the ${colorA.label}–${colorB.label} '
        'edge into the middle layer between the ${colorA.label} and '
        '${colorB.label} centers. ',
      );

      // Edge case: if the target edge is stuck flipped or in the wrong middle
      // slot, eject it up into the Yellow layer first using Right Insert.
      if (currentSlot.faceA != CubeFace.down) {
        final midIdx = _YellowUpFrame.middleEdgesCW.indexOf(currentSlot);
        // Right slot relative to viewer yRot is middleEdgesCW[(yRot + 3) % 4].
        final yRot = (midIdx + 1) % 4;
        final eject = _YellowUpFrame.mapAlgorithm(_rightInsertAlg, yRot: yRot);
        moves.addAll(eject);
        state = state.applyMoves(eject);
        reason.write(
          'It was stuck in the middle layer (${currentSlot.name}), so we first '
          'eject it to the Yellow layer using the Right Insert algorithm. ',
        );
      }

      // Now the target edge is guaranteed to be in the Yellow layer.
      currentSlot = _findEdge(state, colorA, colorB);
      final sideColor = state[currentSlot.indexB];
      final targetFace =
          sideColor == colorA ? slot.faceA : slot.faceB;
      final otherColor = sideColor == colorA ? colorB : colorA;
      final otherFace = sideColor == colorA ? slot.faceB : slot.faceA;

      final align = _alignDownFace(currentSlot.faceB, targetFace);
      if (align.isNotEmpty) {
        moves.addAll(align);
        state = state.applyMoves(align);
        reason.write(
          'Align its ${sideColor.label} sticker with the ${targetFace.label} '
          'center (${CubeMove.formatSequence(align)}). ',
        );
      }

      // Determine whether the destination center sits to the viewer's Left
      // (yRot + 1) or Right (yRot + 3) when facing targetFace.
      final yRot = _sideFacesCWFromD.indexOf(targetFace);
      final leftFace = _sideFacesCWFromD[(yRot + 1) % 4];
      final goLeft = otherFace == leftFace;

      final insert = _YellowUpFrame.mapAlgorithm(
        goLeft ? _leftInsertAlg : _rightInsertAlg,
        yRot: yRot,
      );
      moves.addAll(insert);
      state = state.applyMoves(insert);
      reason.write(
        'Since its ${otherColor.label} top sticker needs to go '
        '${goLeft ? 'left' : 'right'}, run the '
        '${goLeft ? "Left Insert (`$_leftInsertAlg`)" : "Right Insert (`$_rightInsertAlg`)"} '
        'from the ${targetFace.label} face.',
      );

      // Keep lint clean if yellow is inspected via edge logic later.
      assert(state.centerColor(CubeFace.down) == yellow);

      steps.add(
        SolverStep(
          stage: stage,
          title: 'Insert ${colorA.label}–${colorB.label} Middle Edge',
          explanation: reason.toString().trim(),
          targetStickerIndices: targetIndices.toList(growable: false),
          moves: CubeMove.simplify(moves),
          startState: startState,
        ),
      );
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'Middle Layer Complete',
          explanation:
              'All four middle-layer edges match their adjacent centers. Next, '
              'we build the Yellow cross on top.',
          targetStickerIndices: const [12, 14, 21, 23, 39, 41, 48, 50],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }
}

/// Stage 4: Forms the Yellow Cross on the Yellow (`D` / top-when-flipped) face
/// using `F R U R' U' F'` for Dot, L-shape (9 & 12 o'clock), and Line patterns.
class YellowCrossStage implements BeginnerSolverStage {
  const YellowCrossStage();

  @override
  TutorialStage get stage => TutorialStage.yellowCross;

  @override
  bool get isImplemented => true;

  static const _crossAlg = "F R U R' U' F'";

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;
    final yellow = state.centerColor(CubeFace.down);

    var iterations = 0;
    while (!_isYellowCrossFormed(state, yellow) && iterations < 4) {
      iterations++;
      final startState = state;
      final oriented = [
        for (final slot in _YellowUpFrame.edgesCW) state[slot.indexA] == yellow,
      ];
      final count = oriented.where((ok) => ok).length;

      final String pattern;
      final int setupTurns;
      final String guidance;

      if (count == 0) {
        pattern = 'Dot';
        setupTurns = 0;
        guidance =
            'No Yellow edge stickers face outward yet (Dot pattern). Run '
            '`$_crossAlg` from any angle to turn the Dot into an L-shape.';
      } else if (count == 2 &&
          ((oriented[0] && oriented[2]) || (oriented[1] && oriented[3]))) {
        pattern = 'Line';
        // Need horizontal line across viewer's Left(1) & Right(3).
        setupTurns = (oriented[0] && oriented[2]) ? 1 : 0;
        guidance =
            'You have a straight Yellow Line. Hold it horizontally (9 & 3 '
            'o\'clock) and apply `$_crossAlg` once to complete the Yellow cross!';
      } else {
        pattern = 'L-Shape';
        // Need L-shape at viewer's Left (1) & Back (2) = 9 & 12 o'clock.
        var best = 0;
        for (var t = 0; t < 4; t++) {
          final isLeftBack =
              oriented[(1 - t + 4) % 4] && oriented[(2 - t + 4) % 4];
          if (isLeftBack) {
            best = t;
            break;
          }
        }
        setupTurns = best;
        guidance =
            'You have a Yellow L-shape. Rotate the Yellow layer so the L sits '
            'at 9 & 12 o\'clock (Back-Left), then apply `$_crossAlg` to turn '
            'it into a horizontal Line.';
      }

      final moves = <CubeMove>[
        ..._downTurns(setupTurns),
        ..._YellowUpFrame.mapAlgorithm(_crossAlg, yRot: 0),
      ];
      state = state.applyMoves(moves);

      steps.add(
        SolverStep(
          stage: stage,
          title: 'Yellow Cross: $pattern Pattern',
          explanation: guidance,
          targetStickerIndices: const [28, 30, 31, 32, 34],
          moves: CubeMove.simplify(moves),
          startState: startState,
        ),
      );
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'Yellow Cross Complete',
          explanation:
              'All four Yellow edges point outward to form a Yellow plus-sign. '
              'Next, we align them with the side center colors.',
          targetStickerIndices: const [28, 30, 31, 32, 34],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }

  bool _isYellowCrossFormed(CubeState state, CubeColor yellow) {
    return _YellowUpFrame.edgesCW.every((e) => state[e.indexA] == yellow);
  }
}

/// Stage 5: Aligns all four Yellow cross edges with their matching side centers
/// using Sune (`R U R' U R U2 R' U`).
class YellowEdgesStage implements BeginnerSolverStage {
  const YellowEdgesStage();

  @override
  TutorialStage get stage => TutorialStage.yellowEdges;

  @override
  bool get isImplemented => true;

  static const _suneAlg = "R U R' U R U2 R' U";

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;

    // Step 1: Rotate Yellow layer to see if all 4 already match directly.
    final quickAlign = _findAlignTurnForCount(state, targetCount: 4);
    if (quickAlign != null) {
      if (quickAlign > 0) {
        final alignMoves = _downTurns(quickAlign);
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Align All Four Yellow Edges',
            explanation:
                'All four Yellow edges are already in the right relative order! '
                'Simply turn the Yellow layer to line them up with their side centers.',
            targetStickerIndices: const [16, 25, 43, 52],
            moves: alignMoves,
            startState: state,
          ),
        );
      } else {
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Yellow Edges Already Aligned',
            explanation:
                'All four Yellow cross edges already match their side centers.',
            targetStickerIndices: const [16, 25, 43, 52],
            moves: const [],
            startState: state,
          ),
        );
      }
      return steps;
    }

    var safety = 0;
    while (!_allYellowEdgesMatch(state) && safety < 4) {
      safety++;
      final startState = state;
      final moves = <CubeMove>[];

      // Rotate Yellow layer until at least 2 edges match their centers.
      final alignTwo = _findAlignTurnForCount(state, targetCount: 2) ?? 0;
      if (alignTwo > 0) {
        final alignMoves = _downTurns(alignTwo);
        moves.addAll(alignMoves);
        state = state.applyMoves(alignMoves);
      }

      final matching = [
        for (var i = 0; i < 4; i++)
          state[_YellowUpFrame.edgesCW[i].indexB] ==
              state.centerColor(_YellowUpFrame.edgesCW[i].faceB),
      ];

      final areOpposite =
          (matching[0] && matching[2]) || (matching[1] && matching[3]);

      if (areOpposite) {
        final sune = _YellowUpFrame.mapAlgorithm(_suneAlg, yRot: 0);
        moves.addAll(sune);
        state = state.applyMoves(sune);
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Swap Opposite Yellow Edges (Sune)',
            explanation:
                'Two opposite edges match their centers. Apply Sune '
                '(`$_suneAlg`) from any angle to convert this into two '
                'adjacent matching edges.',
            targetStickerIndices: const [16, 25, 43, 52],
            moves: CubeMove.simplify(moves),
            startState: startState,
          ),
        );
      } else {
        // Adjacent matching edges: pick yRot so matching edges sit at Back
        // (yRot + 2) and Right (yRot + 3).
        var yRot = 0;
        for (var r = 0; r < 4; r++) {
          if (matching[(r + 2) % 4] && matching[(r + 3) % 4]) {
            yRot = r;
            break;
          }
        }
        final sune = _YellowUpFrame.mapAlgorithm(_suneAlg, yRot: yRot);
        moves.addAll(sune);
        state = state.applyMoves(sune);

        // If Sune left the layer offset, align all 4 directly after the swap.
        final finalAlign = _findAlignTurnForCount(state, targetCount: 4);
        if (finalAlign != null && finalAlign > 0) {
          final aMoves = _downTurns(finalAlign);
          moves.addAll(aMoves);
          state = state.applyMoves(aMoves);
        }

        final frontFace = _sideFacesCWFromD[yRot];
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Align Adjacent Yellow Edges (Sune)',
            explanation:
                'Hold the two matching edges at the Back and Right (facing '
                '${frontFace.label}) and apply Sune (`$_suneAlg`) to swap the '
                'remaining two edges into place.',
            targetStickerIndices: [
              _YellowUpFrame.edgeUF(yRot).indexB,
              _YellowUpFrame.edgeUL(yRot).indexB,
              _YellowUpFrame.edgeUB(yRot).indexB,
              _YellowUpFrame.edgeUR(yRot).indexB,
            ],
            moves: CubeMove.simplify(moves),
            startState: startState,
          ),
        );
      }
    }

    return steps;
  }

  int? _findAlignTurnForCount(CubeState state, {required int targetCount}) {
    for (var t = 0; t < 4; t++) {
      final candidate = state.applyMoves(_downTurns(t));
      var matches = 0;
      for (final edge in _YellowUpFrame.edgesCW) {
        if (candidate[edge.indexB] == candidate.centerColor(edge.faceB)) {
          matches++;
        }
      }
      if (matches >= targetCount) return t;
    }
    return null;
  }

  bool _allYellowEdgesMatch(CubeState state) {
    return _YellowUpFrame.edgesCW.every(
      (e) => state[e.indexB] == state.centerColor(e.faceB),
    );
  }
}

/// Stage 6: Positions all four Yellow corners into their matching 3-color home
/// slots (even if twisted) using Niklas (`U R U' L' U R' U' L`).
class YellowCornersPositionStage implements BeginnerSolverStage {
  const YellowCornersPositionStage();

  @override
  TutorialStage get stage => TutorialStage.yellowCornersPosition;

  @override
  bool get isImplemented => true;

  static const _niklasAlg = "U R U' L' U R' U' L";

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;

    var safety = 0;
    while (!_allCornersInHomeSlot(state) && safety < 5) {
      safety++;
      final startState = state;
      final correctIdx = _findFirstCorrectCornerIndex(state);

      if (correctIdx == null) {
        final niklas = _YellowUpFrame.mapAlgorithm(_niklasAlg, yRot: 0);
        state = state.applyMoves(niklas);
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Create a Home Yellow Corner (Niklas)',
            explanation:
                'No Yellow corner is in its matching 3-color intersection yet. '
                'Run Niklas (`$_niklasAlg`) from any angle to bring at least '
                'one corner into its home slot.',
            targetStickerIndices: const [27, 29, 33, 35],
            moves: CubeMove.simplify(niklas),
            startState: startState,
          ),
        );
      } else {
        // Place the correctly positioned corner at viewer's UFR:
        // cornerUFR(yRot) = cornersCW[(yRot + 3) % 4], so yRot = (correctIdx + 1) % 4.
        final yRot = (correctIdx + 1) % 4;
        final homeCorner = _YellowUpFrame.cornerUFR(yRot);
        final niklas = _YellowUpFrame.mapAlgorithm(_niklasAlg, yRot: yRot);
        state = state.applyMoves(niklas);

        final frontFace = _sideFacesCWFromD[yRot];
        steps.add(
          SolverStep(
            stage: stage,
            title: 'Cycle Yellow Corners Around ${homeCorner.name} (Niklas)',
            explanation:
                'Keep the already-positioned corner at Front-Right-Up (facing '
                '${frontFace.label} with Yellow on top) and apply Niklas '
                '(`$_niklasAlg`) to cycle the other three corners into their '
                'home intersections.',
            targetStickerIndices: [
              ...homeCorner.indices,
              _YellowUpFrame.cornerUFL(yRot).indexA,
              _YellowUpFrame.cornerUBL(yRot).indexA,
              _YellowUpFrame.cornerUBR(yRot).indexA,
            ],
            moves: CubeMove.simplify(niklas),
            startState: startState,
          ),
        );
      }
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'Yellow Corners Positioned',
          explanation:
              'Every Yellow corner is already in its correct 3-color slot. '
              'Only twisting them Yellow-side-up remains!',
          targetStickerIndices: const [27, 29, 33, 35],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }

  int? _findFirstCorrectCornerIndex(CubeState state) {
    for (var i = 0; i < 4; i++) {
      if (_isCornerInHomeSlot(state, _YellowUpFrame.cornersCW[i])) {
        return i;
      }
    }
    return null;
  }

  bool _allCornersInHomeSlot(CubeState state) {
    return _YellowUpFrame.cornersCW.every(
      (slot) => _isCornerInHomeSlot(state, slot),
    );
  }

  bool _isCornerInHomeSlot(CubeState state, CornerSlot slot) {
    final actual = {state[slot.indexA], state[slot.indexB], state[slot.indexC]};
    final expected = {
      state.centerColor(slot.faceA),
      state.centerColor(slot.faceB),
      state.centerColor(slot.faceC),
    };
    return actual.length == 3 && actual.containsAll(expected);
  }
}

/// Stage 7: Orients all remaining Yellow corners at the fixed Front-Right-Up
/// (`FRU`) slot using repeated `R' D' R D` triggers, rotating only the Yellow
/// (`U`) layer between corners so the bottom two layers snap back intact.
class YellowCornersOrientationStage implements BeginnerSolverStage {
  const YellowCornersOrientationStage();

  @override
  TutorialStage get stage => TutorialStage.yellowCornersOrientation;

  @override
  bool get isImplemented => true;

  static const _twistAlg = "R' D' R D";

  @override
  List<SolverStep> buildSteps(CubeState initialState) {
    final steps = <SolverStep>[];
    var state = initialState;
    final yellow = state.centerColor(CubeFace.down);

    // Fix one viewer front face (`yRot = 0`, Green) for the entire stage so
    // the bottom two layers always stay synchronized.
    const yRot = 0;
    final ufrSlot = _YellowUpFrame.cornerUFR(yRot);
    final twistMoves = _YellowUpFrame.mapAlgorithm(_twistAlg, yRot: yRot);

    var cornerNum = 0;
    var safety = 0;
    while (!_allYellowCornersOriented(state, yellow) && safety < 8) {
      safety++;
      final startState = state;
      final moves = <CubeMove>[];

      // Rotate ONLY the Yellow layer to park the next unoriented corner at UFR.
      var alignTurns = 0;
      for (var t = 0; t < 4; t++) {
        final candidate = state.applyMoves(_downTurns(t));
        if (candidate[ufrSlot.indexA] != yellow) {
          alignTurns = t;
          break;
        }
      }

      if (alignTurns > 0) {
        final alignMoves = _downTurns(alignTurns);
        moves.addAll(alignMoves);
        state = state.applyMoves(alignMoves);
      }

      var reps = 0;
      while (state[ufrSlot.indexA] != yellow && reps < 6) {
        moves.addAll(twistMoves);
        state = state.applyMoves(twistMoves);
        reps++;
      }

      cornerNum++;
      steps.add(
        SolverStep(
          stage: stage,
          title: 'Orient Yellow Corner #$cornerNum (${ufrSlot.name})',
          explanation:
              'Keep holding the cube steady (never rotate the whole cube!). '
              '${alignTurns > 0 ? 'Turn only the Yellow layer to bring the next twisted corner to Front-Right-Up, then repeat ' : 'Repeat '}'
              '`$_twistAlg` $reps times until Yellow faces up. Don\'t worry if '
              'the bottom layers look scrambled—they automatically snap back '
              'when the final corner finishes!',
          targetStickerIndices: ufrSlot.indices,
          moves: CubeMove.simplify(moves),
          startState: startState,
        ),
      );
    }

    // Final Yellow-layer alignment so every side matches its center color.
    if (!state.isSolved) {
      for (var t = 1; t < 4; t++) {
        final alignMoves = _downTurns(t);
        final candidate = state.applyMoves(alignMoves);
        if (candidate.isSolved) {
          steps.add(
            SolverStep(
              stage: stage,
              title: 'Final Top-Layer Alignment — Cube Solved!',
              explanation:
                  'Twist the Yellow layer one last time to match all four side '
                  'colors. Congratulations—you solved the entire Rubik\'s Cube!',
              targetStickerIndices: const [27, 28, 29, 30, 31, 32, 33, 34, 35],
              moves: alignMoves,
              startState: state,
            ),
          );
          break;
        }
      }
    }

    if (steps.isEmpty) {
      steps.add(
        SolverStep(
          stage: stage,
          title: 'Cube Already Solved!',
          explanation:
              'Every Yellow corner is oriented upright and all six faces match '
              'their centers. Congratulations!',
          targetStickerIndices: const [27, 28, 29, 30, 31, 32, 33, 34, 35],
          moves: const [],
          startState: initialState,
        ),
      );
    }

    return steps;
  }

  bool _allYellowCornersOriented(CubeState state, CubeColor yellow) {
    return _YellowUpFrame.cornersCW.every((c) => state[c.indexA] == yellow);
  }
}

EdgeSlot _findEdge(CubeState state, CubeColor a, CubeColor b) {
  for (final slot in CubeState.edgeSlots) {
    final c1 = state[slot.indexA];
    final c2 = state[slot.indexB];
    if ((c1 == a && c2 == b) || (c1 == b && c2 == a)) {
      return slot;
    }
  }
  throw StateError('Edge ($a, $b) not found on cube.');
}

CornerSlot _findCorner(
  CubeState state,
  CubeColor a,
  CubeColor b,
  CubeColor c,
) {
  final target = {a, b, c};
  for (final slot in CubeState.cornerSlots) {
    final colors = {state[slot.indexA], state[slot.indexB], state[slot.indexC]};
    if (colors.length == 3 && colors.containsAll(target)) {
      return slot;
    }
  }
  throw StateError('Corner ($a, $b, $c) not found on cube.');
}

/// Complete 7-stage rule-based Beginner Layer-by-Layer (LBL) tutorial engine.
///
/// Stages 1–2 build the White layer on `U`; Stages 3–7 flip conceptually to
/// Yellow-on-top (`D` face in `CubeState`) while returning exact physical
/// [CubeMove] sequences that solve any valid 3x3 cube from scratch.
class BeginnerLblSolverService implements CubeSolver {
  BeginnerLblSolverService({List<BeginnerSolverStage>? stages})
      : stages = stages ??
            const [
              WhiteCrossStage(),
              WhiteCornersStage(),
              MiddleLayerStage(),
              YellowCrossStage(),
              YellowEdgesStage(),
              YellowCornersPositionStage(),
              YellowCornersOrientationStage(),
            ];

  final List<BeginnerSolverStage> stages;

  @override
  String get name => 'Beginner Layer-by-Layer (LBL) Tutorial Engine';

  @override
  SolveResult solve(CubeState state) {
    final basic = state.validate();
    if (!basic.isValid) {
      return SolveResult.error(basic.errors.first, state);
    }

    final steps = <SolverStep>[];
    var workingState = state;
    var hasStub = false;

    for (final stage in stages) {
      if (!stage.isImplemented) {
        hasStub = true;
      }
      final stageSteps = stage.buildSteps(workingState);
      steps.addAll(stageSteps);
      for (final step in stageSteps) {
        workingState = step.endState;
      }
    }

    return SolveResult(
      steps: steps,
      initialState: state,
      isPartial: hasStub,
    );
  }
}
