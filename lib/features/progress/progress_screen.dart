import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../settings/settings_screen.dart';
import 'progress_provider.dart';

/// Full-screen progress dashboard showing learning stats.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final statsAsync = ref.watch(progressStatsProvider);

    final header = embedded
        ? Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageMargin,
                  vertical: AppSpacing.gutterMd,
                ),
                child: Row(
                  children: [
                    Text(
                      'Progress',
                      style: AppTypography.headlineSm.copyWith(
                        color: palette.onSurface,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      key: const Key('progress_settings_button'),
                      tooltip: 'Settings',
                      icon: const Icon(Icons.settings),
                      color: palette.onSurfaceVariant,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : Padding(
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
          );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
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
    );

    if (embedded) {
      return SafeArea(
        bottom: false,
        child: body,
      );
    }

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(child: body),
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
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      value: stats.wordsMastered,
                      label: 'Words Mastered',
                      icon: Icons.school,
                      iconColor: palette.emerald,
                      iconBgColor: palette.emeraldTint,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: _StatCard(
                      key: const Key('best_streak_card'),
                      value: stats.bestStreak,
                      label: 'Best Streak',
                      icon: Icons.emoji_events,
                      iconColor: palette.coral,
                      iconBgColor: palette.coralTint,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.section),

              // Weekly activity
              _WeeklyActivitySection(weekActivity: stats.weekActivity),

              const SizedBox(height: AppSpacing.gutterMd),

              // 30-day activity heatmap
              _ActivityHeatmapSection(
                key: const Key('activity_heatmap'),
                last30Days: stats.last30Days,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    super.key,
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

class _ActivityHeatmapSection extends StatelessWidget {
  const _ActivityHeatmapSection({
    super.key,
    required this.last30Days,
  });

  final List<bool> last30Days;

  static const int _totalDays = 30;
  static const int _columns = 10;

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
          Text(
            'LAST 30 DAYS',
            style: AppTypography.labelSm.copyWith(
              color: palette.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.gutterLg),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _totalDays,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (_, i) {
              final isActive = i < last30Days.length && last30Days[i];
              final isToday = i == _totalDays - 1;
              final daysAgo = _totalDays - 1 - i;
              final dayLabel = daysAgo == 0
                  ? 'Today'
                  : daysAgo == 1
                      ? '1 day ago'
                      : '$daysAgo days ago';

              return Semantics(
                label: '$dayLabel, ${isActive ? 'active' : 'inactive'}',
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color:
                        isActive ? palette.cobalt : palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: isToday
                        ? Border.all(
                            color: palette.cobalt,
                            width: 2,
                          )
                        : null,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.gutterSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '30 days ago',
                style: AppTypography.labelSm.copyWith(
                  color: palette.onSurfaceVariant,
                ),
              ),
              Text(
                'Today',
                style: AppTypography.labelSm.copyWith(
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
