import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

const String kPrivacyPolicyUrl =
    'https://github.com/BattleBaxx/KeyRead/blob/main/PRIVACY_POLICY.md';

const MethodChannel _browserChannel =
    MethodChannel('com.battlebaxx.keyread/browser');

Future<bool> _defaultOpenUrl(String url) async {
  try {
    final opened = await _browserChannel.invokeMethod<bool>(
      'openUrl',
      <String, Object>{'url': url},
    );
    return opened ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// Offline-readable Privacy Policy summary screen with an action to open the
/// full hosted policy in the system browser (falling back to copying the URL).
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({
    super.key,
    this.openUrlOverride,
  });

  final Future<bool> Function(String url)? openUrlOverride;

  Future<void> _openOnline(BuildContext context) async {
    final opener = openUrlOverride ?? _defaultOpenUrl;
    final opened = await opener(kPrivacyPolicyUrl);
    if (opened || !context.mounted) return;
    await Clipboard.setData(const ClipboardData(text: kPrivacyPolicyUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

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
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back),
                    color: palette.onSurface,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text(
                    'Privacy Policy',
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageMargin,
                  vertical: AppSpacing.gutterMd,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Effective date: December 19, 2026',
                          style: AppTypography.labelSm.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.gutterMd),
                        const _PolicyCard(
                          title: 'On-device storage',
                          body:
                              'Bookmarks, lookup history, daily streaks, practice progress, and preferences are stored on your device. KeyRead does not require an account or upload your reading history.',
                        ),
                        const SizedBox(height: AppSpacing.gutterMd),
                        const _PolicyCard(
                          title: 'Offline dictionary & speech',
                          body:
                              'Dictionary lookups and text-to-speech run 100% locally on your device. KeyRead does not access your microphone or record audio.',
                        ),
                        const SizedBox(height: AppSpacing.gutterMd),
                        const _PolicyCard(
                          title: 'Advertising via Google AdMob',
                          body:
                              'When online, KeyRead shows banner and interstitial ads served by Google AdMob. Google may collect device identifiers (including Advertising ID), coarse location, diagnostics, and ad interaction data under Google\'s Privacy Policy. Where required, manage consent anytime in Settings > Privacy options.',
                        ),
                        const SizedBox(height: AppSpacing.gutterMd),
                        const _PolicyCard(
                          title: 'Deleting your data',
                          body:
                              'Clear recent history and bookmarks anytime in Settings > Data, or uninstall KeyRead to remove all locally stored data.',
                        ),
                        const SizedBox(height: AppSpacing.gutterMd),
                        const _PolicyCard(
                          title: 'Contact',
                          body:
                              'Questions about this policy can be submitted via GitHub Issues at https://github.com/BattleBaxx/KeyRead/issues',
                        ),
                        const SizedBox(height: AppSpacing.section),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const Key('privacy_policy_open_online'),
                            onPressed: () => _openOnline(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: palette.cobalt,
                              foregroundColor: palette.onPrimary,
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.gutterMd,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusMd,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: Text(
                              'Open online',
                              style: AppTypography.titleMd.copyWith(
                                color: palette.onPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.section),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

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
            title,
            style: AppTypography.titleMd.copyWith(
              color: palette.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.gutterXs),
          Text(
            body,
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
