import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../shell/app_shell.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import 'onboarding_provider.dart';

/// A 4-screen PageView tutorial shown on first launch.
///
/// When [isReplay] is `false` (first launch), finishing navigates to
/// [BookmarksScreen] with [WordBreakdownScreen] pushed on top for "receipt".
/// When [isReplay] is `true` (from Settings), finishing pops back.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  static const _pageCount = 4;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await completeOnboarding();

    if (!mounted) return;

    if (widget.isReplay) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AppShell()),
      );
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const WordBreakdownScreen(
            word: 'receipt',
            skipInterstitial: true,
          ),
        ),
      );
    }
  }

  void _next() {
    if (_currentPage < _pageCount - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.gutterSm,
                  right: AppSpacing.gutterSm,
                ),
                child: TextButton(
                  key: const Key('onboarding_skip'),
                  onPressed: _finish,
                  child: Text(
                    'Skip',
                    style: AppTypography.bodyMd.copyWith(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: const [
                  _WelcomePage(),
                  _BreakdownPage(),
                  _ListenPage(),
                  _TryItPage(),
                ],
              ),
            ),

            // Dot indicator + button
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.section,
                right: AppSpacing.section,
                bottom: AppSpacing.section,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_pageCount, (i) {
                      return Container(
                        key: Key('dot_$i'),
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _currentPage
                              ? palette.cobalt
                              : palette.surfaceContainer,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: AppSpacing.gutterLg),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const Key('onboarding_action'),
                      onPressed:
                          _currentPage == _pageCount - 1 ? _finish : _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.cobalt,
                        foregroundColor: palette.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.gutterMd,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                      ),
                      child: Text(
                        _currentPage == _pageCount - 1
                            ? 'Get Started'
                            : 'Next',
                        style: AppTypography.titleMd.copyWith(
                          color: palette.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Page widgets ─────────────────────────────────────────────────────────────

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _PageLayout(
      icon: Container(
        width: 80,
        height: 80,
        decoration: KeycapStyle.cobalt(
          backgroundColor: palette.cobalt,
          borderColor: palette.cobaltLip,
          lipColor: palette.cobaltLip,
          borderRadius: AppSpacing.radiusDefault,
        ),
        alignment: Alignment.center,
        child: Text(
          'K',
          style: AppTypography.headlineLg.copyWith(
            color: palette.onPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: 'Welcome to KeyRead',
      subtitle:
          'Learn how any English word is really pronounced — chunk by chunk.',
    );
  }
}

class _BreakdownPage extends StatelessWidget {
  const _BreakdownPage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _PageLayout(
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _ChunkChip(text: 're', isTricky: false),
          const SizedBox(width: 8),
          Text(
            '·',
            style: TextStyle(fontSize: 24, color: palette.onSurface),
          ),
          const SizedBox(width: 8),
          const _ChunkChip(text: 'ceipt', isTricky: true),
        ],
      ),
      title: 'See how words break down',
      subtitle:
          'Every word is split into phonics chunks. Tricky sounds are highlighted so you know what to watch for.',
    );
  }
}

class _ListenPage extends StatelessWidget {
  const _ListenPage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _PageLayout(
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.volume_up_rounded, size: 48, color: palette.cobalt),
          const SizedBox(width: 16),
          Icon(Icons.style_rounded, size: 48, color: palette.cobalt),
        ],
      ),
      title: 'Listen and practice',
      subtitle:
          'Tap any chunk to hear it spoken. Use Practice mode to test yourself with flashcards.',
    );
  }
}

class _TryItPage extends StatelessWidget {
  const _TryItPage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return _PageLayout(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: palette.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: palette.surfaceContainer,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search, color: palette.onSurfaceVariant),
            const SizedBox(width: 8),
            Text(
              'receipt',
              style: AppTypography.bodyLg.copyWith(
                color: palette.onSurface,
              ),
            ),
          ],
        ),
      ),
      title: 'Ready? Try your first word',
      subtitle:
          "We'll look up 'receipt' for you — tap the chunks to hear how they sound.",
    );
  }
}

// ── Shared layout ────────────────────────────────────────────────────────────

class _PageLayout extends StatelessWidget {
  const _PageLayout({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Widget icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.section),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          icon,
          const SizedBox(height: AppSpacing.section),
          Text(
            title,
            style: AppTypography.headlineSm.copyWith(
              color: palette.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.gutterMd),
          Text(
            subtitle,
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const Spacer(flex: 3),
        ],
      ),
    );
  }
}

class _ChunkChip extends StatelessWidget {
  const _ChunkChip({required this.text, required this.isTricky});

  final String text;
  final bool isTricky;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isTricky
            ? (isDark
                ? palette.primaryContainer
                : palette.cobalt.withValues(alpha: 0.1))
            : palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isTricky ? palette.cobalt : palette.surfaceContainer,
          width: 2,
        ),
      ),
      child: Text(
        text,
        style: AppTypography.titleLg.copyWith(
          color: isTricky
              ? (isDark ? palette.onPrimaryContainer : palette.cobalt)
              : palette.onSurface,
          fontWeight: isTricky ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
