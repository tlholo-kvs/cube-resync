import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/cube_color.dart';
import '../../../core/models/cube_state.dart';
import '../../cube_3d/presentation/cube_2d_net_widget.dart';
import '../../solver/application/solver_providers.dart';
import '../data/mock_cube_scanner_service.dart';
import '../data/opencv_scanner_service.dart';
import '../domain/cube_scanner_service.dart';

/// Modal bottom sheet enabling the app's signature "Rescan Anytime" workflow.
///
/// Users can open this at any moment during a solve if they accidentally made
/// a wrong turn or skipped a move. It supports:
/// - Editing individual stickers via a manual color-picker fallback
/// - Triggering the mock/simulated scanner (standing in for Android OpenCV)
/// - Live validation against both sticker counts and `cuber` solvability
class RescanSheet extends ConsumerStatefulWidget {
  const RescanSheet({
    super.key,
    required this.currentState,
  });

  final CubeState currentState;

  static Future<CubeState?> show(
    BuildContext context, {
    required CubeState currentState,
  }) {
    return showModalBottomSheet<CubeState>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => RescanSheet(currentState: currentState),
    );
  }

  @override
  ConsumerState<RescanSheet> createState() => _RescanSheetState();
}

class _RescanSheetState extends ConsumerState<RescanSheet> {
  late CubeState _draft;
  CubeColor _selectedColor = CubeColor.white;
  late final CubeScannerService _scanner;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _draft = widget.currentState;
    final openCv = OpenCvScannerService();
    _scanner = openCv.supportsLiveCamera
        ? openCv
        : MockCubeScannerService(referenceState: _draft);
  }

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _onStickerTap(int index) {
    // Prevent accidental center-sticker changes unless user intentionally
    // wants to re-orient — keeping center colors distinct avoids confusion.
    if (index % 9 == 4) {
      setState(() {
        _statusMessage =
            'Center stickers stay fixed to keep the face orientation valid.';
      });
      return;
    }
    setState(() {
      _draft = _draft.withSticker(index, _selectedColor);
      _statusMessage = null;
    });
  }

  void _simulateFreshScan() {
    final scrambled = CubeState.generateScramble(moveCount: 12).state;
    setState(() {
      _draft = scrambled;
      _statusMessage =
          'Simulated OpenCV scan complete. Tap any sticker below to fine-tune.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final solver = ref.watch(kociembaSolverProvider);
    final error = solver.verifySolvability(_draft);
    final isValid = error == null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.document_scanner_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rescan Cube & Re-Sync',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        'Backend: ${_scanner.backendName}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Made a wrong turn? Pick a color below and tap any sticker on '
              'your cube to match what you see, or trigger a fresh scan.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            // Live interactive 2D net for sticker editing
            Container(
              height: 220,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Cube2dNetWidget(
                state: _draft,
                onStickerTap: _onStickerTap,
              ),
            ),
            const SizedBox(height: 12),
            // 6-color manual picker bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final color in CubeColor.values)
                  _ColorSwatchButton(
                    color: color,
                    isSelected: _selectedColor == color,
                    onTap: () => setState(() => _selectedColor = color),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Live validation feedback banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isValid
                    ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                    : scheme.errorContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    isValid
                        ? Icons.verified_rounded
                        : Icons.warning_amber_rounded,
                    size: 18,
                    color: isValid
                        ? const Color(0xFF15803D)
                        : scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isValid
                          ? (_statusMessage ??
                              'Valid solvable cube! Ready to recalculate.')
                          : error,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isValid
                                ? const Color(0xFF166534)
                                : scheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _simulateFreshScan,
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text(
                      _scanner.supportsLiveCamera
                          ? 'Scan Face'
                          : 'Simulate Scan',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isValid
                        ? () => Navigator.of(context).pop(_draft)
                        : null,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Apply & Re-Solve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final CubeColor color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: color.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Color(color.argb),
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? scheme.primary : Colors.black26,
              width: isSelected ? 3.5 : 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.35),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          child: isSelected
              ? Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: Color(color.onColorArgb),
                )
              : null,
        ),
      ),
    );
  }
}
