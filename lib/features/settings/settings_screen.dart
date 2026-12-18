import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/reminder_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/user_database.dart';
import '../bookmarks/bookmarks_provider.dart';
import '../onboarding/onboarding_screen.dart';

/// iOS-style grouped settings screen. Pushed from [BookmarksScreen._buildHeader]
/// via a [MaterialPageRoute]. All changes are applied immediately — no save
/// button needed.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Handles the toggle switch. If enabling and permission is denied, Riverpod
  /// state stays at `enabled: false`, so the Switch naturally reverts.
  Future<void> _handleToggle(bool on) async {
    final notifier = ref.read(reminderSettingsProvider.notifier);
    if (on) {
      await notifier.enable();
    } else {
      await notifier.disable();
    }
  }

  Future<void> _pickTime(TimeOfDay current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
    );
    if (picked != null && mounted) {
      await ref.read(reminderSettingsProvider.notifier).setTime(picked);
    }
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear recent history?'),
        content: const Text(
          'This will remove all words from your recent list. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.lightError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final db = await ref.read(userDatabaseProvider.future);
      await db.clearHistory();
      if (mounted) ref.invalidate(bookmarksProvider);
    }
  }

  Future<void> _confirmClearBookmarks() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear bookmarks?'),
        content: const Text(
          'This will remove all your saved words. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.lightError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final db = await ref.read(userDatabaseProvider.future);
      await db.clearBookmarks();
      if (mounted) ref.invalidate(bookmarksProvider);
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(reminderSettingsProvider);
    final settings = settingsAsync.asData?.value;
    final enabled = settings?.enabled ?? false;
    final time = settings?.time ?? const TimeOfDay(hour: 9, minute: 0);

    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterSm,
                vertical: AppSpacing.gutterXs,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    color: AppColors.lightOnSurface,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text('Settings', style: AppTypography.headlineSm),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageMargin,
                ),
                children: [
                  const SizedBox(height: AppSpacing.gutterMd),

                  // ── Section 1: Notifications ──────────────────────────────
                  const _SectionLabel('Notifications'),
                  const SizedBox(height: AppSpacing.gutterXs),
                  _GroupCard(
                    children: [
                      _ToggleRow(
                        label: 'Daily reminder',
                        subtitle: enabled ? _formatTime(time) : 'Off',
                        value: enabled,
                        toggleKey: const Key('reminder_toggle'),
                        onChanged: _handleToggle,
                      ),
                      if (enabled) ...[
                        const _RowDivider(),
                        _TapRow(
                          key: const Key('reminder_time_row'),
                          label: 'Reminder time',
                          value: _formatTime(time),
                          onTap: () => unawaited(_pickTime(time)),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: AppSpacing.section),

                  // ── Section 2: Data ───────────────────────────────────────
                  const _SectionLabel('Data'),
                  const SizedBox(height: AppSpacing.gutterXs),
                  _GroupCard(
                    children: [
                      _DestructiveRow(
                        key: const Key('clear_history_row'),
                        label: 'Clear recent history',
                        onTap: () => unawaited(_confirmClearHistory()),
                      ),
                      const _RowDivider(),
                      _DestructiveRow(
                        key: const Key('clear_bookmarks_row'),
                        label: 'Clear bookmarks',
                        onTap: () => unawaited(_confirmClearBookmarks()),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.section),

                  // ── Section 3: About ──────────────────────────────────────
                  const _SectionLabel('About'),
                  const SizedBox(height: AppSpacing.gutterXs),
                  _GroupCard(
                    children: [
                      _TapRow(
                        key: const Key('replay_tutorial_row'),
                        label: 'Replay tutorial',
                        value: '',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const OnboardingScreen(isReplay: true),
                            ),
                          );
                        },
                      ),
                      const _RowDivider(),
                      const _InfoRow(label: 'Version', value: '1.0.0'),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.section),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Private helper widgets ────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.gutterXs),
      child: Text(
        text.toUpperCase(),
        style: AppTypography.labelSm.copyWith(
          color: AppColors.lightOnSurfaceVariant,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightSurfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(
          color: AppColors.lightSurfaceContainer,
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: AppSpacing.gutterLg,
      endIndent: AppSpacing.gutterLg,
      color: AppColors.lightSurfaceContainer,
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.toggleKey,
    required this.onChanged,
  });

  final String label;
  final String subtitle;
  final bool value;
  final Key toggleKey;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterLg,
        vertical: AppSpacing.gutterMd,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.bodyMd),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.lightOnSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: toggleKey,
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.cobaltElectric,
          ),
        ],
      ),
    );
  }
}

class _TapRow extends StatelessWidget {
  const _TapRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterLg,
          vertical: AppSpacing.gutterMd,
        ),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTypography.bodyMd)),
            Text(
              value,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.cobaltElectric,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterXs),
            const Icon(
              Icons.chevron_right,
              color: AppColors.cobaltElectric,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _DestructiveRow extends StatelessWidget {
  const _DestructiveRow({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterLg,
          vertical: AppSpacing.gutterMd,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.lightError,
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterLg,
        vertical: AppSpacing.gutterMd,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.bodyMd)),
          Text(
            value,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.lightOnSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
