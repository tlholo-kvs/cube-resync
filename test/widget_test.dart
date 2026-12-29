import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rubiks_cube_solver/app.dart';
import 'package:rubiks_cube_solver/features/tutorial/application/cube_session_controller.dart';

void main() {
  testWidgets('0.5x autoplay waits 1.3 seconds before advancing', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SizedBox.shrink(),
      ),
    );
    final controller = container.read(cubeSessionProvider.notifier);
    controller.setPlaybackSpeed(0.5);
    controller.play();

    await tester.pump(const Duration(milliseconds: 1299));
    expect(container.read(cubeSessionProvider).lastMoveAnimation, isNull);

    await tester.pump(const Duration(milliseconds: 1));
    expect(container.read(cubeSessionProvider).lastMoveAnimation, isNotNull);
  });

  testWidgets(
    'TutorialScreen renders core controls, 3D Cube, and speed slider',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: CubeResyncApp()));
      await tester.pumpAndSettle();

      // Header and signature anytime-rescan CTA are present.
      expect(find.text('CubeResync'), findsOneWidget);
      expect(find.text('Rescan Cube'), findsOneWidget);

      // Both mode toggles and viewport switches are visible.
      expect(find.text('Quick Solve (Kociemba)'), findsOneWidget);
      expect(find.text('Beginner Tutorial (LBL)'), findsOneWidget);
      expect(find.text('2D Net'), findsOneWidget);
      expect(find.text('3D Cube'), findsOneWidget);

      // Playback controls & speed slider are present.
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Scramble Cube'), findsOneWidget);
      expect(find.text('Reset Cube'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('1.0x'), findsOneWidget);

      // Switch to 3D Cube viewport and verify orbit + Reset Camera Angle button.
      await tester.tap(find.text('3D Cube'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('Reset Camera Angle'), findsOneWidget);
      expect(find.textContaining('Drag to orbit'), findsOneWidget);

      // Trigger a move animation on the 3D cube and let it finish cleanly.
      await tester.tap(find.byTooltip('Next Step'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Switch to Quick Solve (Kociemba).
      await tester.tap(find.text('Quick Solve (Kociemba)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Optimal Kociemba Solution'), findsOneWidget);

      // Open Rescan Cube sheet at any point mid-solve.
      await tester.tap(find.text('Rescan Cube'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Rescan Cube & Re-Sync'), findsOneWidget);
      expect(find.text('Apply & Re-Solve'), findsOneWidget);
    },
  );
}
