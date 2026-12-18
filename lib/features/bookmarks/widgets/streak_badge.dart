import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Flame pill badge showing the current daily-open streak.
///
/// Returns [SizedBox.shrink] when [streak] is 0 so the header layout
/// is unaffected on first launch.
class StreakBadge extends StatelessWidget {
  const StreakBadge({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    if (streak == 0) return const SizedBox.shrink();
    final palette = context.palette;
    final label = streak == 1 ? '1 day streak' : '$streak day streak';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterMd,
          vertical: AppSpacing.gutterXs,
        ),
        decoration: BoxDecoration(
          color: palette.coralTint,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🔥',
                style: TextStyle(fontSize: AppTypography.labelSm.fontSize)),
            const SizedBox(width: 3),
            Text(
              '$streak',
              style: AppTypography.labelSm.copyWith(
                color: palette.onSecondaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
