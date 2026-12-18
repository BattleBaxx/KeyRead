import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/word_entry.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import 'patterns_provider.dart';
import 'phonics_pattern.dart';

/// Browsable guide to tricky English spelling and pronunciation patterns.
class PatternsScreen extends StatelessWidget {
  const PatternsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, title: 'Patterns'),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageMargin,
                      vertical: AppSpacing.gutterMd,
                    ),
                    itemCount: kPhonicsPatterns.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.gutterSm),
                    itemBuilder: (context, index) {
                      final pattern = kPhonicsPatterns[index];
                      return _PatternCard(
                        pattern: pattern,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PatternWordsScreen(pattern: pattern),
                          ),
                        ),
                      );
                    },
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

/// Lists words from `words.db` matching a selected [PhonicsPattern].
class PatternWordsScreen extends ConsumerWidget {
  const PatternWordsScreen({super.key, required this.pattern});

  final PhonicsPattern pattern;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wordsAsync = ref.watch(patternWordsProvider(pattern));

    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, title: pattern.title),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: wordsAsync.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.cobaltElectric,
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.gutterXl),
                        child: Text(
                          'Could not load words.',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.lightOnSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    data: (entries) {
                      if (entries.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.gutterXl),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.menu_book_outlined,
                                  size: 36,
                                  color: AppColors.lightOnSurfaceVariant,
                                ),
                                const SizedBox(height: AppSpacing.gutterSm),
                                Text(
                                  'No matching words found',
                                  style: AppTypography.titleMd,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.pageMargin,
                          vertical: AppSpacing.gutterMd,
                        ),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.gutterSm),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return _PatternWordCard(
                            entry: entry,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    WordBreakdownScreen(word: entry.word),
                              ),
                            ),
                          );
                        },
                      );
                    },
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

Widget _buildHeader(BuildContext context, {required String title}) {
  return Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.gutterSm,
      vertical: AppSpacing.gutterXs,
    ),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          color: AppColors.lightOnSurface,
          onPressed: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: Text(
            title,
            style: AppTypography.headlineSm,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({
    required this.pattern,
    required this.onTap,
  });

  final PhonicsPattern pattern;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${pattern.title}, ${pattern.subtitle}, e.g. ${pattern.exampleWord}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.lightSurfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: const BorderSide(
            color: AppColors.lightSurfaceContainer,
            width: 2,
          ),
        ),
        child: InkWell(
          key: ValueKey('pattern_card_${pattern.id}'),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterLg,
              vertical: AppSpacing.gutterMd,
            ),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutterSm,
                    vertical: AppSpacing.gutterXs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightPrimaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    pattern.badge,
                    style: AppTypography.titleMd.copyWith(
                      color: AppColors.cobaltElectric,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pattern.title,
                        style: AppTypography.titleMd,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pattern.subtitle,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.lightOnSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'e.g. ${pattern.exampleWord}',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.cobaltElectric,
                        ),
                      ),
                    ],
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
          ),
        ),
      ),
    );
  }
}

class _PatternWordCard extends StatelessWidget {
  const _PatternWordCard({
    required this.entry,
    required this.onTap,
  });

  final WordEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = entry.chunks.map((c) => c.written).join(' · ');

    return Semantics(
      button: true,
      label: entry.word,
      excludeSemantics: true,
      child: Material(
        color: AppColors.lightSurfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: const BorderSide(
            color: AppColors.lightSurfaceContainer,
            width: 2,
          ),
        ),
        child: InkWell(
          key: ValueKey('pattern_word_card_${entry.id}'),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          onTap: onTap,
          child: Padding(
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
                        entry.word,
                        style: AppTypography.titleLg,
                      ),
                      if (preview.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.gutterXs),
                        Text(
                          preview,
                          style: AppTypography.labelSm,
                        ),
                      ],
                    ],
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
          ),
        ),
      ),
    );
  }
}
