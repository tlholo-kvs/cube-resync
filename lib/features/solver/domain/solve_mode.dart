/// Which solving strategy is active in the tutorial UI.
enum SolveMode {
  optimal(
    label: 'Quick Solve (Kociemba)',
    shortLabel: 'Quick Solve',
    description: 'Near-optimal two-phase Kociemba solution (typically ≤ 20 moves).',
  ),
  beginner(
    label: 'Beginner Tutorial (Step-by-Step)',
    shortLabel: 'Beginner LBL',
    description: 'Guided 7-stage Layer-by-Layer tutorial with plain-English coaching.',
  );

  const SolveMode({
    required this.label,
    required this.shortLabel,
    required this.description,
  });

  final String label;
  final String shortLabel;
  final String description;
}
