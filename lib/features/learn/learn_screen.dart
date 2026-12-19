import 'package:material_ui/material_ui.dart';

import '../../core/preferences/reading_preferences_provider.dart';
import '../../core/theme/app_theme.dart';
import '../listen_spell/listen_spell_screen.dart';
import '../patterns/patterns_screen.dart';
import '../phrase_reader/phrase_reader_screen.dart';
import '../practice/practice_screen.dart';
import '../settings/settings_screen.dart';
import '../tricky_pairs/tricky_pairs_screen.dart';

/// Hub screen displaying all five learning tools as full-width tactile
/// 3D keycap cards with icons and plain-language descriptions.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, this.embedded = false});

  final bool embedded;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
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
                    'Learn',
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('learn_settings_button'),
                    tooltip: 'Settings',
                    icon: const Icon(Icons.settings),
                    color: palette.onSurfaceVariant,
                    onPressed: () => _open(context, const SettingsScreen()),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.gutterXs,
                    AppSpacing.pageMargin,
                    AppSpacing.section,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LearnToolCard(
                        key: const Key('learn_card_practice'),
                        title: 'Practice',
                        subtitle:
                            'Flashcards for saved, due, and tricky words',
                        icon: Icons.style_rounded,
                        featured: true,
                        onTap: () => _open(context, const PracticeScreen()),
                      ),
                      const SizedBox(height: AppSpacing.gutterMd),
                      _LearnToolCard(
                        key: const Key('learn_card_listen_spell'),
                        title: 'Listen & Spell',
                        subtitle: 'Hear a word and type its spelling',
                        icon: Icons.hearing_rounded,
                        iconBgColor: palette.emeraldTint,
                        iconColor: palette.emerald,
                        onTap: () => _open(context, const ListenSpellScreen()),
                      ),
                      const SizedBox(height: AppSpacing.gutterMd),
                      _LearnToolCard(
                        key: const Key('learn_card_patterns'),
                        title: 'Patterns',
                        subtitle: 'Silent letters and tricky spelling rules',
                        icon: Icons.lightbulb_rounded,
                        iconBgColor: palette.coralTint,
                        iconColor: palette.coral,
                        onTap: () => _open(context, const PatternsScreen()),
                      ),
                      const SizedBox(height: AppSpacing.gutterMd),
                      _LearnToolCard(
                        key: const Key('learn_card_tricky_pairs'),
                        title: 'Tricky Pairs',
                        subtitle: 'Words that look or sound alike',
                        icon: Icons.compare_arrows_rounded,
                        iconBgColor: palette.primaryContainer,
                        iconColor: palette.onPrimaryContainer,
                        onTap: () => _open(context, const TrickyPairsScreen()),
                      ),
                      const SizedBox(height: AppSpacing.gutterMd),
                      _LearnToolCard(
                        key: const Key('learn_card_phrase_reader'),
                        title: 'Read Phrase',
                        subtitle:
                            'Paste any sentence and tap words to hear them',
                        icon: Icons.article_rounded,
                        iconBgColor: palette.emeraldTint,
                        iconColor: palette.emerald,
                        onTap: () => _open(context, const PhraseReaderScreen()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    if (embedded) {
      return SafeArea(
        bottom: false,
        child: content,
      );
    }

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(child: content),
    );
  }
}

class _LearnToolCard extends StatefulWidget {
  const _LearnToolCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.featured = false,
    this.iconBgColor,
    this.iconColor,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool featured;
  final Color? iconBgColor;
  final Color? iconColor;

  @override
  State<_LearnToolCard> createState() => _LearnToolCardState();
}

class _LearnToolCardState extends State<_LearnToolCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final featured = widget.featured;

    final bg = featured ? palette.cobalt : palette.surfaceContainerLowest;
    final borderColor =
        featured ? palette.cobaltLip : palette.outlineVariant;
    final lipColor = featured ? palette.cobaltLip : palette.keycapLip;
    final restShadow = featured ? 5.0 : 4.0;
    final pressTranslate = featured ? 4.0 : 3.0;

    final titleColor = featured ? palette.onPrimary : palette.onSurface;
    final subtitleColor = featured
        ? palette.onPrimary.withValues(alpha: 0.9)
        : palette.onSurfaceVariant;
    final chevronColor = featured ? palette.onPrimary : palette.cobalt;
    final iconBg = featured
        ? palette.onPrimary.withValues(alpha: 0.18)
        : (widget.iconBgColor ?? palette.primaryContainer);
    final iconFg = featured
        ? palette.onPrimary
        : (widget.iconColor ?? palette.onPrimaryContainer);

    final translateY = _isPressed ? pressTranslate : 0.0;
    final shadowHeight = _isPressed ? 1.0 : restShadow;

    return Semantics(
      button: true,
      label: '${widget.title}. ${widget.subtitle}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: () {
          AppHaptics.lightImpact();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: AppSpacing.keycapPressDuration,
          curve: AppSpacing.keycapPressCurve,
          transform: Matrix4.translationValues(0, translateY, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: borderColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: lipColor,
                offset: Offset(0, shadowHeight),
                blurRadius: 0,
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterLg,
                vertical: AppSpacing.gutterMd,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    alignment: Alignment.center,
                    child: Icon(widget.icon, color: iconFg, size: 24),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: AppTypography.titleLg.copyWith(
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle,
                          style: AppTypography.bodyMd.copyWith(
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: chevronColor,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
