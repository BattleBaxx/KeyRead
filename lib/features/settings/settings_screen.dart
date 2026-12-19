import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ads/ad_banner.dart';
import '../../core/ads/consent_service.dart';
import '../../core/ads/interstitial_ad_service.dart';
import '../../core/notifications/reminder_settings_provider.dart';
import '../../core/preferences/reading_preferences_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../data/database/user_database.dart';
import '../bookmarks/bookmarks_provider.dart';
import '../onboarding/onboarding_screen.dart';
import 'privacy_policy_screen.dart';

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

  Future<void> _pickThemeMode(ThemeMode current) async {
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) {
        final dialogPalette = ctx.palette;
        Widget option(ThemeMode mode, String label, Key key) {
          final isSelected = mode == current;
          return SimpleDialogOption(
            key: key,
            onPressed: () => Navigator.of(ctx).pop(mode),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.bodyMd.copyWith(
                      color: isSelected
                          ? dialogPalette.cobalt
                          : dialogPalette.onSurface,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(Icons.check, color: dialogPalette.cobalt, size: 20),
              ],
            ),
          );
        }

        return SimpleDialog(
          title: Text(
            'Theme',
            style: AppTypography.titleLg.copyWith(
              color: dialogPalette.onSurface,
            ),
          ),
          children: [
            option(
              ThemeMode.light,
              'Light',
              const ValueKey('theme_option_light'),
            ),
            option(
              ThemeMode.dark,
              'Dark',
              const ValueKey('theme_option_dark'),
            ),
            option(
              ThemeMode.system,
              'System',
              const ValueKey('theme_option_system'),
            ),
          ],
        );
      },
    );
    if (selected != null && mounted) {
      await ref.read(themeModeProvider.notifier).setThemeMode(selected);
    }
  }

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  Future<void> _pickTextScale(ReadingTextScale current) async {
    final selected = await showDialog<ReadingTextScale>(
      context: context,
      builder: (ctx) {
        final dialogPalette = ctx.palette;
        Widget option(ReadingTextScale scale, Key key) {
          final isSelected = scale == current;
          return SimpleDialogOption(
            key: key,
            onPressed: () => Navigator.of(ctx).pop(scale),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    scale.label,
                    style: AppTypography.bodyMd.copyWith(
                      color: isSelected
                          ? dialogPalette.cobalt
                          : dialogPalette.onSurface,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(Icons.check, color: dialogPalette.cobalt, size: 20),
              ],
            ),
          );
        }

        return SimpleDialog(
          title: Text(
            'Text size',
            style: AppTypography.titleLg.copyWith(
              color: dialogPalette.onSurface,
            ),
          ),
          children: [
            option(
              ReadingTextScale.standard,
              const ValueKey('text_size_option_standard'),
            ),
            option(
              ReadingTextScale.large,
              const ValueKey('text_size_option_large'),
            ),
            option(
              ReadingTextScale.extraLarge,
              const ValueKey('text_size_option_extraLarge'),
            ),
          ],
        );
      },
    );
    if (selected != null && mounted) {
      await ref.read(readingPreferencesProvider.notifier).setTextScale(selected);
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
              foregroundColor: ctx.palette.error,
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
              foregroundColor: ctx.palette.error,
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
    final palette = context.palette;
    final settingsAsync = ref.watch(reminderSettingsProvider);
    final settings = settingsAsync.asData?.value;
    final enabled = settings?.enabled ?? true;
    final time = settings?.time ?? const TimeOfDay(hour: 9, minute: 0);
    final themeMode = ref.watch(themeModeProvider).asData?.value ?? ThemeMode.light;
    final readingPrefs =
        ref.watch(readingPreferencesProvider).asData?.value ??
        const ReadingPreferences();

    return Scaffold(
      backgroundColor: palette.surface,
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
                    color: palette.onSurface,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text(
                    'Settings',
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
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

                  // ── Section 1: Appearance ─────────────────────────────────
                  const _SectionLabel('Appearance'),
                  const SizedBox(height: AppSpacing.gutterXs),
                  _GroupCard(
                    children: [
                      _TapRow(
                        key: const Key('theme_mode_row'),
                        label: 'Theme',
                        value: _themeModeLabel(themeMode),
                        onTap: () => unawaited(_pickThemeMode(themeMode)),
                      ),
                      const _RowDivider(),
                      _TapRow(
                        key: const Key('text_size_row'),
                        label: 'Text size',
                        value: readingPrefs.textScale.label,
                        onTap: () =>
                            unawaited(_pickTextScale(readingPrefs.textScale)),
                      ),
                      const _RowDivider(),
                      _ToggleRow(
                        toggleKey: const Key('letter_spacing_toggle'),
                        label: 'Extra letter spacing',
                        subtitle:
                            'Wider spacing between letters for easier reading',
                        value: readingPrefs.extraLetterSpacing,
                        onChanged: (enabled) => unawaited(
                          ref
                              .read(readingPreferencesProvider.notifier)
                              .setExtraLetterSpacing(enabled),
                        ),
                      ),
                      const _RowDivider(),
                      _ToggleRow(
                        toggleKey: const Key('haptics_toggle'),
                        label: 'Keycap haptics',
                        subtitle: 'Gentle vibration when tapping sound tiles',
                        value: readingPrefs.hapticsEnabled,
                        onChanged: (enabled) => unawaited(
                          ref
                              .read(readingPreferencesProvider.notifier)
                              .setHapticsEnabled(enabled),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.section),

                  // ── Section 2: Notifications ──────────────────────────────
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
                      _TapRow(
                        key: const Key('privacy_policy_row'),
                        label: 'Privacy Policy',
                        value: '',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PrivacyPolicyScreen(),
                            ),
                          );
                        },
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: ref
                            .watch(consentServiceProvider)
                            .privacyOptionsRequiredNotifier,
                        builder: (context, required, _) {
                          if (!required) return const SizedBox.shrink();
                          return Column(
                            children: [
                              const _RowDivider(),
                              _TapRow(
                                key: const Key('privacy_options_row'),
                                label: 'Privacy options',
                                value: '',
                                onTap: () => unawaited(
                                  ref
                                      .read(consentServiceProvider)
                                      .showPrivacyOptionsForm(
                                        onCanRequestAds: () async {
                                          await AdConfig.initialize();
                                          await ref
                                              .read(
                                                interstitialAdServiceProvider,
                                              )
                                              .preload();
                                        },
                                      ),
                                ),
                              ),
                            ],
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
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.gutterXs),
      child: Text(
        text.toUpperCase(),
        style: AppTypography.labelSm.copyWith(
          color: palette.onSurfaceVariant,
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
    final palette = context.palette;
    return Material(
      color: palette.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(
          color: palette.surfaceContainer,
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
    return Divider(
      height: 1,
      thickness: 1,
      indent: AppSpacing.gutterLg,
      endIndent: AppSpacing.gutterLg,
      color: context.palette.surfaceContainer,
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
    final palette = context.palette;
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
                Text(
                  label,
                  style: AppTypography.bodyMd.copyWith(
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.labelSm.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: toggleKey,
            value: value,
            onChanged: onChanged,
            activeThumbColor: palette.cobalt,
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
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterLg,
          vertical: AppSpacing.gutterMd,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyMd.copyWith(
                  color: palette.onSurface,
                ),
              ),
            ),
            Text(
              value,
              style: AppTypography.bodyMd.copyWith(
                color: palette.cobalt,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterXs),
            Icon(
              Icons.chevron_right,
              color: palette.cobalt,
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
    final palette = context.palette;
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
              color: palette.error,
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
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterLg,
        vertical: AppSpacing.gutterMd,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(
                color: palette.onSurface,
              ),
            ),
          ),
          Text(
            value,
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
