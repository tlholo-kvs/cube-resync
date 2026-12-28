import 'package:material_ui/material_ui.dart';

import '../../../solver/domain/solver_step.dart';

/// Bottom explanation card displaying the active stage name, plain-English
/// coaching ("Why we are doing this"), move progress chips, and a clean badge
/// for Stages 3–7 stubs.
class StageExplanationCard extends StatelessWidget {
  const StageExplanationCard({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.movesAppliedInStep,
    this.errorMessage,
    this.onRescanPressed,
  });

  final SolverStep? step;
  final int stepIndex;
  final int totalSteps;
  final int movesAppliedInStep;
  final String? errorMessage;
  final VoidCallback? onRescanPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (errorMessage != null) {
      return Card(
        margin: EdgeInsets.zero,
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  errorMessage!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
              if (onRescanPressed != null)
                TextButton(
                  onPressed: onRescanPressed,
                  child: const Text('Rescan'),
                ),
            ],
          ),
        ),
      );
    }

    final current = step;
    if (current == null) {
      return const SizedBox.shrink();
    }

    final progressText = totalSteps > 1
        ? 'Step ${stepIndex + 1} of $totalSteps'
        : 'Direct Solve';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: current.isStub
                        ? scheme.secondaryContainer
                        : scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    current.stage.title,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: current.isStub
                              ? scheme.onSecondaryContainer
                              : scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const Spacer(),
                Text(
                  progressText,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              current.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              current.explanation,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
            ),
            if (current.moves.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < current.moves.length; i++)
                    _MoveChip(
                      label: current.moves[i].notation,
                      state: i < movesAppliedInStep
                          ? _MoveChipState.done
                          : i == movesAppliedInStep
                              ? _MoveChipState.active
                              : _MoveChipState.upcoming,
                    ),
                ],
              ),
            ],
            if (current.isStub) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.construction_rounded,
                    size: 14,
                    color: scheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Planned stage stub — switch to Quick Solve (Kociemba) '
                      'anytime to finish solving the rest of the cube.',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _MoveChipState { done, active, upcoming }

class _MoveChip extends StatelessWidget {
  const _MoveChip({required this.label, required this.state});

  final String label;
  final _MoveChipState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, border) = switch (state) {
      _MoveChipState.done => (
          const Color(0xFF16A34A).withValues(alpha: 0.14),
          const Color(0xFF166534),
          const Color(0xFF16A34A).withValues(alpha: 0.35),
        ),
      _MoveChipState.active => (
          scheme.primary,
          scheme.onPrimary,
          scheme.primary,
        ),
      _MoveChipState.upcoming => (
          scheme.surfaceContainerHighest,
          scheme.onSurfaceVariant,
          scheme.outlineVariant,
        ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w800,
          fontSize: 13,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
