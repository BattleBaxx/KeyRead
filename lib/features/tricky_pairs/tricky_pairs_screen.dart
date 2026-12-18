import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/piper_tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/models/word_entry.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import 'tricky_pairs_provider.dart';

enum _PairsTab { heteronyms, homophones }

/// Side-by-side browser comparing heteronyms ("Same Spelling") and homophones
/// ("Same Sound") with 1.0x TTS playback.
class TrickyPairsScreen extends ConsumerStatefulWidget {
  const TrickyPairsScreen({super.key});

  @override
  ConsumerState<TrickyPairsScreen> createState() => _TrickyPairsScreenState();
}

class _TrickyPairsScreenState extends ConsumerState<TrickyPairsScreen> {
  _PairsTab _tab = _PairsTab.heteronyms;
  PiperTtsService? _ttsService;

  @override
  void dispose() {
    _stopTts();
    super.dispose();
  }

  void _stopTts() {
    final tts = _ttsService;
    if (tts == null) return;
    unawaited(
      tts.stop().catchError((Object error) {
        debugPrint('TrickyPairsScreen: failed to stop TTS: $error');
      }),
    );
  }

  void _selectTab(_PairsTab tab) {
    if (_tab == tab) return;
    _stopTts();
    setState(() => _tab = tab);
  }

  Future<void> _speakEntry(WordEntry entry) async {
    try {
      var tts = _ttsService;
      if (tts == null) {
        final loaded = await ref.read(piperTtsServiceProvider.future);
        _ttsService = loaded;
        tts = loaded;
      }
      if (!mounted) return;
      await tts.speakIpa(entry.fullIpa, activeId: 'pair_${entry.id}');
    } catch (error) {
      debugPrint('TrickyPairsScreen: failed to speak "${entry.word}": $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isHeteronyms = _tab == _PairsTab.heteronyms;
    final groupsAsync = isHeteronyms
        ? ref.watch(heteronymGroupsProvider)
        : ref.watch(homophoneGroupsProvider);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.gutterXs,
                    AppSpacing.pageMargin,
                    AppSpacing.gutterSm,
                  ),
                  child: _buildSegmentedToggle(palette),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: groupsAsync.when(
                    loading: () => Center(
                      child: CircularProgressIndicator(
                        color: palette.cobalt,
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.gutterXl),
                        child: Text(
                          'Could not load tricky pairs.',
                          style: AppTypography.bodyMd.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    data: (groups) {
                      if (groups.isEmpty) {
                        return _buildEmptyState(palette, isHeteronyms);
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.pageMargin,
                          vertical: AppSpacing.gutterMd,
                        ),
                        itemCount: groups.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.gutterMd),
                        itemBuilder: (context, index) {
                          return _PairGroupCard(
                            group: groups[index],
                            showHeteronymLabel: isHeteronyms,
                            onPlay: _speakEntry,
                            onOpenEntry: (entry) => Navigator.of(context).push(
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

  Widget _buildHeader(BuildContext context) {
    final palette = context.palette;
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
            color: palette.onSurface,
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Text(
              'Tricky Pairs',
              style: AppTypography.headlineSm.copyWith(
                color: palette.onSurface,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedToggle(AppPalette palette) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterXs),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: palette.surfaceContainer, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              key: const Key('pairs_tab_heteronyms'),
              label: 'Same Spelling',
              selected: _tab == _PairsTab.heteronyms,
              onTap: () => _selectTab(_PairsTab.heteronyms),
            ),
          ),
          const SizedBox(width: AppSpacing.gutterXs),
          Expanded(
            child: _SegmentButton(
              key: const Key('pairs_tab_homophones'),
              label: 'Same Sound',
              selected: _tab == _PairsTab.homophones,
              onTap: () => _selectTab(_PairsTab.homophones),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppPalette palette, bool isHeteronyms) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutterXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.compare_arrows_rounded,
              size: 36,
              color: palette.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Text(
              isHeteronyms
                  ? 'No heteronym pairs found'
                  : 'No homophone pairs found',
              style: AppTypography.titleMd.copyWith(
                color: palette.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? palette.cobalt : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterMd,
              vertical: AppSpacing.gutterSm,
            ),
            child: Text(
              label,
              style: AppTypography.labelLg.copyWith(
                color: selected ? palette.onPrimary : palette.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

class _PairGroupCard extends StatelessWidget {
  const _PairGroupCard({
    required this.group,
    required this.showHeteronymLabel,
    required this.onPlay,
    required this.onOpenEntry,
  });

  final List<WordEntry> group;
  final bool showHeteronymLabel;
  final ValueChanged<WordEntry> onPlay;
  final ValueChanged<WordEntry> onOpenEntry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: palette.surfaceContainer, width: 2),
      ),
      padding: const EdgeInsets.all(AppSpacing.gutterMd),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useSideBySide =
              group.length == 2 && constraints.maxWidth >= 280;
          if (useSideBySide) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _PairEntryTile(
                      entry: group[0],
                      showHeteronymLabel: showHeteronymLabel,
                      onPlay: () => onPlay(group[0]),
                      onTap: () => onOpenEntry(group[0]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterSm,
                    ),
                    child: VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: palette.surfaceContainer,
                    ),
                  ),
                  Expanded(
                    child: _PairEntryTile(
                      entry: group[1],
                      showHeteronymLabel: showHeteronymLabel,
                      onPlay: () => onPlay(group[1]),
                      onTap: () => onOpenEntry(group[1]),
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < group.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.gutterSm,
                    ),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: palette.surfaceContainer,
                    ),
                  ),
                _PairEntryTile(
                  entry: group[i],
                  showHeteronymLabel: showHeteronymLabel,
                  onPlay: () => onPlay(group[i]),
                  onTap: () => onOpenEntry(group[i]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PairEntryTile extends StatelessWidget {
  const _PairEntryTile({
    required this.entry,
    required this.showHeteronymLabel,
    required this.onPlay,
    required this.onTap,
  });

  final WordEntry entry;
  final bool showHeteronymLabel;
  final VoidCallback onPlay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final preview = entry.chunks.map((c) => c.written).join(' · ');
    final label = showHeteronymLabel ? entry.heteronymLabel?.trim() : null;
    final entrySemanticLabel =
        label != null && label.isNotEmpty ? '${entry.word}, $label' : entry.word;

    return Stack(
      children: [
        Semantics(
          button: true,
          label: entrySemanticLabel,
          child: InkWell(
            key: ValueKey('pair_entry_${entry.id}'),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.gutterXs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 48),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.word,
                          style: AppTypography.titleLg.copyWith(
                            color: palette.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (label != null && label.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.gutterXs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.gutterSm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.primaryContainer,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusFull),
                            ),
                            child: Text(
                              label,
                              style: AppTypography.labelSm.copyWith(
                                color: isDark
                                    ? palette.onPrimaryContainer
                                    : palette.cobalt,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (preview.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.gutterSm),
                    Text(
                      preview,
                      style: AppTypography.labelSm.copyWith(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (entry.simpleMeaning.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.gutterXs),
                    Text(
                      entry.simpleMeaning,
                      style: AppTypography.bodyMd.copyWith(
                        color: palette.onSurfaceVariant,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: AppSpacing.gutterXs,
          right: AppSpacing.gutterXs,
          child: KeycapButton(
            key: ValueKey('pair_play_${entry.id}'),
            variant: KeycapVariant.cobalt,
            width: 40,
            height: 40,
            semanticLabel: 'Play ${entry.word}',
            onTap: onPlay,
            child: Icon(
              Icons.volume_up_rounded,
              color: palette.onPrimary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}
