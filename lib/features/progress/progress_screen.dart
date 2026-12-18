import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'progress_provider.dart';

/// Full-screen progress dashboard showing learning stats.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final statsAsync = ref.watch(progressStatsProvider);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterSm,
                vertical: AppSpacing.gutterXs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back),
                    color: palette.onSurface,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text(
                    'Progress',
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            // Body
            Expanded(
              child: statsAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                    color: palette.cobalt,
                  ),
                ),
                error: (err, _) => Center(
                  child: Text(
                    'Could not load stats.',
                    style: AppTypography.bodyMd.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ),
                data: (stats) => _ProgressBody(stats: stats),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBody extends StatelessWidget {
  const _ProgressBody({required this.stats});

  final ProgressStats stats;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageMargin,
        vertical: AppSpacing.gutterXl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2x2 stat grid
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      value: stats.wordsExplored,
                      label: 'Words Explored',
                      icon: Icons.search,
                      iconColor: palette.cobalt,
                      iconBgColor: palette.primaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: _StatCard(
                      value: stats.wordsSaved,
                      label: 'Words Saved',
                      icon: Icons.bookmark,
                      iconColor: palette.emerald,
                      iconBgColor: palette.emeraldTint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gutterMd),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      value: stats.currentStreak,
                      label: 'Day Streak',
                      icon: Icons.local_fire_department,
                      iconColor: palette.coral,
                      iconBgColor: palette.coralTint,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: _StatCard(
                      value: stats.totalActiveDays,
                      label: 'Active Days',
                      icon: Icons.calendar_today,
                      iconColor: palette.cobalt,
                      iconBgColor: palette.primaryContainer,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.gutterMd),
              _StatCard(
                value: stats.wordsMastered,
                label: 'Words Mastered',
                icon: Icons.school,
                iconColor: palette.emerald,
                iconBgColor: palette.emeraldTint,
              ),

              const SizedBox(height: AppSpacing.section),

              // Weekly activity
              _WeeklyActivitySection(weekActivity: stats.weekActivity),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
  });

  final int value;
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: palette.surfaceContainer,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$value',
                style: AppTypography.headlineLg.copyWith(
                  color: palette.onSurface,
                ),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gutterXs),
          Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: palette.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyActivitySection extends StatelessWidget {
  const _WeeklyActivitySection({required this.weekActivity});

  final List<bool> weekActivity;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final todayIndex = DateTime.now().weekday - 1; // Monday=0

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: palette.surfaceContainer,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'THIS WEEK',
            style: AppTypography.labelSm.copyWith(
              color: palette.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.gutterLg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (i) {
              final isActive = i < weekActivity.length && weekActivity[i];
              final isToday = i == todayIndex;
              return Semantics(
                label: '${_dayNames[i]}, ${isActive ? 'active' : 'inactive'}',
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isActive
                            ? palette.cobalt
                            : palette.surfaceContainer,
                        shape: BoxShape.circle,
                        border: isToday
                            ? Border.all(
                                color: palette.cobalt,
                                width: 2,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gutterXs),
                    Text(
                      _dayLabels[i],
                      style: AppTypography.labelSm.copyWith(
                        color: isToday
                            ? palette.onSurface
                            : palette.onSurfaceVariant,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
