import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ads/ad_banner.dart';
import '../../core/audio/piper_tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../patterns/patterns_screen.dart';
import '../practice/practice_screen.dart';
import '../progress/progress_screen.dart';
import '../word_breakdown/widgets/instant_search_bar.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import '../../data/database/user_database.dart';
import '../settings/settings_screen.dart';
import 'bookmarks_provider.dart';
import 'widgets/streak_badge.dart';
import 'widgets/wotd_card.dart';

/// Home & Bookmarks screen matching `docs/design/home_lookup/code.html`.
///
/// Features:
/// - Minimal Top Header with 3D `K` cobalt keycap badge + `KeyRead` title.
/// - Prominent Instant Search Bar with prefix autocomplete.
/// - Tappable Word List with `Recent | Saved` segmented pill toggle showing
///   saved bookmarks and recent lookup history from `UserDatabase`.
class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({
    super.key,
    this.initialFilter = WordListFilter.recent,
    this.onWordSelected,
  });

  final WordListFilter initialFilter;
  final ValueChanged<String>? onWordSelected;

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen>
    with WidgetsBindingObserver {
  late WordListFilter _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _recordOpen());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh WOTD and streak on resume so midnight rollovers take effect.
      ref.invalidate(wotdProvider);
      _recordOpen();
    }
  }

  Future<void> _recordOpen() async {
    try {
      final db = await ref.read(userDatabaseProvider.future);
      await db.recordAppOpen();
      if (mounted) ref.invalidate(streakProvider);
    } catch (_) {
      // Ignore if database was closed while an unawaited _recordOpen was in flight.
    }
  }

  void _openWord(String word) {
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty) return;

    final callback = widget.onWordSelected;
    if (callback != null) {
      callback(normalized);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordBreakdownScreen(word: normalized),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summariesAsync = ref.watch(wordSummariesProvider(_filter));

    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.gutterXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Minimal Top Header
                  _buildHeader(),
                  const SizedBox(height: AppSpacing.section),

                  // Prominent Search Bar
                  InstantSearchBar(onWordSelected: _openWord),
                  const SizedBox(height: AppSpacing.section),

                  // Word of the Day
                  _buildWotdCard(),

                  // Tappable Word List Header with Recent | Saved Toggle
                  _buildListHeader(),
                  const SizedBox(height: AppSpacing.gutterMd),

                  // Word List Cards
                  Expanded(
                    child: summariesAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.cobaltElectric,
                        ),
                      ),
                      error: (err, _) => Center(
                        child: Text(
                          'Could not load words.',
                          style: AppTypography.bodyMd,
                        ),
                      ),
                      data: (summaries) {
                        if (summaries.isEmpty) {
                          return _buildEmptyState();
                        }
                        return ListView.separated(
                          key: const Key('word_list_cards'),
                          itemCount: summaries.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.gutterSm),
                          itemBuilder: (context, index) {
                            final item = summaries[index];
                            return _WordSummaryCard(
                              summary: item,
                              onTap: () => _openWord(item.word),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWotdCard() {
    final wotdAsync = ref.watch(wotdProvider);
    return wotdAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (entry) {
        if (entry == null) return const SizedBox.shrink();
        return Column(
          children: [
            WotdCard(
              entry: entry,
              onTap: () => _openWord(entry.word),
              onPlay: () async {
                final tts = ref.read(piperTtsServiceProvider).value;
                if (tts == null) return;
                try {
                  await tts.speakIpa(entry.fullIpa);
                } catch (error) {
                  debugPrint('BookmarksScreen: WOTD TTS failed: $error');
                }
              },
            ),
            const SizedBox(height: AppSpacing.section),
          ],
        );
      },
    );
  }

  Widget _buildHeader() {
    final streakAsync = ref.watch(streakProvider);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.gutterXs),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: KeycapStyle.cobalt(
              borderRadius: AppSpacing.radiusSm,
            ),
            alignment: Alignment.center,
            child: Text(
              'K',
              style: AppTypography.titleMd.copyWith(
                color: AppColors.lightOnPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.gutterSm),
          Text(
            'KeyRead',
            style: AppTypography.headlineSm,
          ),
          const Spacer(),
          streakAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (streak) => StreakBadge(streak: streak),
          ),
          const SizedBox(width: AppSpacing.gutterXs),
          IconButton(
            key: const Key('progress_button'),
            tooltip: 'Progress',
            icon: const Icon(Icons.bar_chart),
            color: AppColors.lightOnSurfaceVariant,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ProgressScreen(),
              ),
            ),
          ),
          IconButton(
            key: const Key('settings_button'),
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            color: AppColors.lightOnSurfaceVariant,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListHeader() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.gutterXs,
      runSpacing: AppSpacing.gutterXs,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutterXs),
          child: Text(
            'WORDS',
            style: AppTypography.labelSm.copyWith(letterSpacing: 0.8),
          ),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.gutterXs,
          runSpacing: AppSpacing.gutterXs,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.gutterXs),
              decoration: BoxDecoration(
                color: AppColors.lightSurfaceContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(
                  color: AppColors.lightOutlineVariant,
                  width: 2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFilterTab(
                    key: const Key('tab_recent'),
                    label: 'Recent',
                    selected: _filter == WordListFilter.recent,
                    onTap: () => setState(() => _filter = WordListFilter.recent),
                  ),
                  const SizedBox(width: AppSpacing.gutterXs),
                  _buildFilterTab(
                    key: const Key('tab_saved'),
                    label: 'Saved',
                    selected: _filter == WordListFilter.saved,
                    onTap: () => setState(() => _filter = WordListFilter.saved),
                  ),
                ],
              ),
            ),
            _buildPracticePill(),
            _buildPatternsPill(),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterTab({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label words',
      excludeSemantics: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppSpacing.keycapPressDuration,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterMd,
            vertical: AppSpacing.gutterXs,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.cobaltElectric : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: selected
                  ? AppColors.lightOnPrimary
                  : AppColors.lightOnSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPracticePill() {
    return Semantics(
      button: true,
      label: 'Start practice',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('tab_practice'),
        behavior: HitTestBehavior.opaque,
        onTap: _openPractice,
        child: AnimatedContainer(
          duration: AppSpacing.keycapPressDuration,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterMd,
            vertical: AppSpacing.gutterXs,
          ),
          decoration: BoxDecoration(
            color: AppColors.cobaltElectric,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Text(
            '▶ Practice',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPatternsPill() {
    return Semantics(
      button: true,
      label: 'Browse phonics patterns',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('tab_patterns'),
        behavior: HitTestBehavior.opaque,
        onTap: _openPatterns,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterMd,
            vertical: AppSpacing.gutterXs,
          ),
          decoration: BoxDecoration(
            color: AppColors.lightSurfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: AppColors.cobaltElectric,
              width: 1.5,
            ),
          ),
          child: Text(
            'Patterns',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.cobaltElectric,
            ),
          ),
        ),
      ),
    );
  }

  void _openPatterns() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PatternsScreen(),
      ),
    );
  }

  void _openPractice() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PracticeScreen(),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSavedTab = _filter == WordListFilter.saved;
    return Center(
      key: const Key('bookmarks_empty_state'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.gutterXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSavedTab ? Icons.bookmark_border : Icons.history,
              size: 36,
              color: AppColors.lightOnSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Text(
              isSavedTab ? 'No saved words yet' : 'No recent words yet',
              style: AppTypography.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.gutterXs),
            Text(
              isSavedTab
                  ? 'Tap the bookmark icon on any word to save it here for quick practice.'
                  : 'Look up a word above to see it here.',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.lightOnSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _WordSummaryCard extends StatelessWidget {
  const _WordSummaryCard({
    required this.summary,
    required this.onTap,
  });

  final WordListSummary summary;
  final VoidCallback onTap;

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
      child: InkWell(
        key: ValueKey('word_card_${summary.word}'),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.word,
                      style: AppTypography.titleLg,
                    ),
                    const SizedBox(height: AppSpacing.gutterXs),
                    Text(
                      summary.chunksPreview,
                      style: AppTypography.labelSm,
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (summary.pronunciationCount > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutterMd,
                        vertical: AppSpacing.gutterXs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightPrimaryContainer,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusFull),
                      ),
                      child: Text(
                        '${summary.pronunciationCount} sounds',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.lightOnPrimaryContainer,
                        ),
                      ),
                    )
                  else if (summary.hasTrickyChunk)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutterMd,
                        vertical: AppSpacing.gutterXs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.coralTint,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusFull),
                      ),
                      child: Text(
                        'Tricky',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.lightOnSecondaryContainer,
                        ),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.cobaltElectric,
                    size: 22,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
