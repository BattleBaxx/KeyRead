import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ads/ad_banner.dart';
import '../../core/ads/interstitial_ad_service.dart';
import '../../core/audio/piper_tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/models/phonics_chunk.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import '../bookmarks/bookmarks_provider.dart';
import 'playback_timeline.dart';
import 'widgets/instant_search_bar.dart';
import 'widgets/phonics_tile.dart';

/// Looks up all heteronym [WordEntry] rows for a given headword.
final wordEntriesProvider =
    FutureProvider.family<List<WordEntry>, String>((ref, word) async {
  final repo = await ref.watch(wordsRepositoryProvider.future);
  return repo.getWord(word.trim().toLowerCase());
});

/// Looks up distinct homophones sharing the same `fullIpa`, excluding `word`.
final homophonesProvider = FutureProvider.family<
    List<WordEntry>, ({String word, String fullIpa})>((ref, arg) async {
  final repo = await ref.watch(wordsRepositoryProvider.future);
  final matches = await repo.getHomophonesByIpa(arg.fullIpa);
  final currentLower = arg.word.trim().toLowerCase();
  final seen = <String>{currentLower};
  return [
    for (final entry in matches)
      if (seen.add(entry.word.trim().toLowerCase())) entry,
  ];
});

/// Zero-scroll Word Breakdown screen matching `docs/design/word_breakdown` and
/// `docs/design/word_breakdown_two_meanings`.
class WordBreakdownScreen extends ConsumerStatefulWidget {
  const WordBreakdownScreen({
    super.key,
    required this.word,
    this.onNavigateToHome,
    this.onNavigateToWord,
    this.skipInterstitial = false,
  });

  final String word;

  /// Optional override when tapping Back / Bookmarks button.
  final VoidCallback? onNavigateToHome;

  /// Optional override when picking a new word via search.
  final ValueChanged<String>? onNavigateToWord;

  /// When `true`, skips counting this open toward the interstitial ad trigger
  /// (used for onboarding's first sample word).
  final bool skipInterstitial;

  @override
  ConsumerState<WordBreakdownScreen> createState() =>
      _WordBreakdownScreenState();
}

class _WordBreakdownScreenState extends ConsumerState<WordBreakdownScreen> {
  int _activeVariantIndex = 0;
  int? _selectedChunkOrder;
  int? _activeHighlightChunkOrder;
  PhonicsTileHighlight _activeHighlightMode = PhonicsTileHighlight.none;
  bool _slowMode = false;
  bool _isSearchExpanded = false;

  /// Pending keycap highlights for the current utterance. A highlight sequence
  /// is timed from the real synthesized clip length, never a fixed guess.
  final List<Timer> _highlightTimers = <Timer>[];

  /// Bumped whenever a sequence is cancelled so stale async work cannot
  /// restart a highlight that has already been superseded.
  int _highlightGeneration = 0;

  /// Normalized word already recorded in recent history for this screen
  /// instance, so history is recorded once and only after entries resolve.
  String? _recordedWord;

  /// Cached reference to the active TTS service so [dispose] can stop audio
  /// safely without reading providers after unmount.
  PiperTtsService? _ttsService;

  @override
  void didUpdateWidget(covariant WordBreakdownScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.word.toLowerCase() != widget.word.toLowerCase()) {
      _cancelHighlightSequence();
      _stopTts();
      _activeVariantIndex = 0;
      _selectedChunkOrder = null;
      _activeHighlightChunkOrder = null;
      _activeHighlightMode = PhonicsTileHighlight.none;
      _isSearchExpanded = false;
      _recordedWord = null;
    }
  }

  @override
  void dispose() {
    _cancelHighlightSequence();
    _stopTts();
    super.dispose();
  }

  void _stopTts() {
    _ttsService?.stop().ignore();
  }

  void _scheduleRecordHistoryIfNeeded(String word) {
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty || _recordedWord == normalized) return;
    _recordedWord = normalized;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _recordHistory(normalized);
    });
  }

  void _recordHistory(String word) {
    final notifier = ref.read(bookmarksProvider.notifier);
    unawaited(notifier.recordView(word));
    if (!widget.skipInterstitial) {
      unawaited(
        ref.read(interstitialAdServiceProvider).onWordOpened(word),
      );
    }
  }

  String _wordActiveId(WordEntry entry) => 'word_${entry.id}';

  String _chunkActiveId(WordEntry entry, PhonicsChunk chunk) =>
      'chunk_${entry.id}_${chunk.chunkOrder}';

  String _tipActiveId(WordEntry entry, PhonicsChunk chunk) =>
      'tip_${entry.id}_${chunk.chunkOrder}';

  String _meaningActiveId(WordEntry entry) => 'meaning_${entry.id}';

  /// Cancels every pending highlight and invalidates in-flight scheduling.
  void _cancelHighlightSequence() {
    _highlightGeneration++;
    for (final timer in _highlightTimers) {
      timer.cancel();
    }
    _highlightTimers.clear();
  }

  /// Runs [action] after [delay] unless the sequence was cancelled first.
  void _scheduleHighlight(Duration delay, VoidCallback action) {
    final generation = _highlightGeneration;
    _highlightTimers.add(
      Timer(delay, () {
        if (!mounted || generation != _highlightGeneration) return;
        action();
      }),
    );
  }

  void _showChunkHighlight(int chunkOrder, PhonicsTileHighlight mode) {
    setState(() {
      _activeHighlightChunkOrder = chunkOrder;
      _activeHighlightMode = mode;
    });
  }

  void _clearChunkHighlight() {
    setState(() {
      _activeHighlightChunkOrder = null;
      _activeHighlightMode = PhonicsTileHighlight.none;
    });
  }

  /// Speaks [ipa] and returns the real playback length of the clip (silence
  /// padding included), or `null` when TTS is unavailable/failed or a newer
  /// utterance replaced this one.
  Future<Duration?> _speakIpa(
    String ipa, {
    bool? slowOverride,
    String? activeId,
  }) async {
    final ttsAsync = ref.read(piperTtsServiceProvider);
    final tts = ttsAsync.value;
    if (tts == null) return null;
    _ttsService = tts;
    try {
      return await tts.speakIpa(
        ipa,
        slow: slowOverride ?? _slowMode,
        activeId: activeId,
      );
    } catch (_) {
      // Audio playback errors should not crash the UI.
      return null;
    }
  }

  Future<void> _onSpeakAuxiliary(String ipa, {required String activeId}) async {
    _cancelHighlightSequence();
    _clearChunkHighlight();
    await _speakIpa(ipa, activeId: activeId);
  }

  Future<void> _onTileTapped(WordEntry entry, PhonicsChunk chunk) async {
    _cancelHighlightSequence();
    final generation = _highlightGeneration;
    setState(() {
      _selectedChunkOrder = chunk.chunkOrder;
      _activeHighlightChunkOrder = chunk.chunkOrder;
      _activeHighlightMode = PhonicsTileHighlight.cobalt;
    });

    // Hold the keycap highlight for exactly as long as its sound plays.
    final clipDuration = await _speakIpa(
      chunk.ipa,
      activeId: _chunkActiveId(entry, chunk),
    );
    if (!mounted || generation != _highlightGeneration) return;
    if (clipDuration == null) {
      _clearChunkHighlight();
      return;
    }
    _scheduleHighlight(clipDuration, _clearChunkHighlight);
  }

  Future<void> _onPlayFullWord(WordEntry entry) async {
    _cancelHighlightSequence();
    final generation = _highlightGeneration;
    final chunks = entry.chunks;

    // Relative speaking time of each chunk. The word clip's real length (which
    // includes the silence padding) anchors the total, so the last highlight
    // always ends exactly when the audio ends.
    final weights = <Duration>[
      for (final chunk in chunks) estimateChunkSpeechWeight(chunk.ipa),
    ];

    final clipDuration = await _speakIpa(
      entry.fullIpa,
      activeId: _wordActiveId(entry),
    );
    if (!mounted || generation != _highlightGeneration) return;

    if (clipDuration == null || chunks.isEmpty) {
      _clearChunkHighlight();
      return;
    }

    final steps = buildChunkHighlightTimeline(
      chunkOrders: [for (final chunk in chunks) chunk.chunkOrder],
      weights: weights,
      clipDuration: clipDuration,
      leadingSilenceMs: PiperTtsService.leadingSilenceMs,
      trailingSilenceMs: PiperTtsService.trailingSilenceMs,
    );

    for (final step in steps) {
      _scheduleHighlight(
        step.start,
        () => _showChunkHighlight(step.chunkOrder, PhonicsTileHighlight.emerald),
      );
    }
    if (steps.isNotEmpty) {
      _scheduleHighlight(steps.last.end, _clearChunkHighlight);
    }
  }

  void _onToggleSlowMode(WordEntry entry) {
    setState(() {
      _slowMode = !_slowMode;
    });
  }

  void _handleWordSelected(String selectedWord) {
    setState(() => _isSearchExpanded = false);
    final callback = widget.onNavigateToWord;
    if (callback != null) {
      callback(selectedWord);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => WordBreakdownScreen(word: selectedWord),
        ),
      );
    }
  }

  void _handleBackOrHome() {
    final callback = widget.onNavigateToHome;
    if (callback != null) {
      callback();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  PhonicsChunk? _resolveActiveTipChunk(WordEntry entry) {
    if (_selectedChunkOrder != null) {
      for (final chunk in entry.chunks) {
        if (chunk.chunkOrder == _selectedChunkOrder &&
            chunk.tip != null &&
            chunk.tip!.trim().isNotEmpty) {
          return chunk;
        }
      }
    }
    for (final chunk in entry.chunks) {
      if (chunk.isTricky && chunk.tip != null && chunk.tip!.trim().isNotEmpty) {
        return chunk;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final entriesAsync = ref.watch(wordEntriesProvider(widget.word));
    final bookmarksAsync = ref.watch(bookmarksProvider);
    final isBookmarked =
        bookmarksAsync.value?.isBookmarked(widget.word) ?? false;

    return Scaffold(
      backgroundColor: palette.surface,
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: const AdBanner(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.gutterLg,
              ),
              child: entriesAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                    color: palette.cobalt,
                  ),
                ),
                error: (err, _) => Center(
                  child: Text(
                    'Could not load "${widget.word}".',
                    style: AppTypography.bodyLg.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return _buildNotFoundState(palette);
                  }

                  _scheduleRecordHistoryIfNeeded(widget.word);

                  final safeIndex = _activeVariantIndex.clamp(
                    0,
                    entries.length - 1,
                  );
                  final currentEntry = entries[safeIndex];
                  final activeTipChunk = _resolveActiveTipChunk(currentEntry);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Compact Top Bar
                      _buildTopBar(palette, isBookmarked: isBookmarked),
                      if (_isSearchExpanded) ...[
                        const SizedBox(height: AppSpacing.gutterMd),
                        InstantSearchBar(
                          autofocus: true,
                          showHelperText: false,
                          onWordSelected: _handleWordSelected,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.gutterMd),

                      // Word Header + Audio Controls
                      _buildWordHeader(palette, currentEntry),

                      // Heteronym Switcher (shown ONLY when > 1 entry)
                      if (entries.length > 1) ...[
                        const SizedBox(height: AppSpacing.gutterMd),
                        _buildHeteronymSwitcher(palette, entries, safeIndex),
                      ],

                      const SizedBox(height: AppSpacing.gutterLg),

                      // Center Hero: Interactive 3D Syllable Tiles + Inline Tip Strip
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.gutterXs,
                              ),
                              child: Text(
                                'TAP EACH PART TO HEAR IT',
                                style: AppTypography.labelSm.copyWith(
                                  color: palette.onSurfaceVariant,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.gutterSm),
                            Flexible(
                              child: _buildTilesSection(
                                currentEntry,
                                activeTipChunk: activeTipChunk,
                              ),
                            ),
                            if (activeTipChunk != null) ...[
                              const SizedBox(height: AppSpacing.gutterMd),
                              _buildPhonicsTipStrip(
                                palette,
                                currentEntry,
                                activeTipChunk,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.gutterMd),

                      // Homophones strip (hidden when loading, error, or empty)
                      _buildHomophonesStrip(palette, currentEntry),

                      // Bottom Anchored Simple Meaning Card
                      _buildMeaningCard(palette, currentEntry),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    AppPalette palette, {
    required bool isBookmarked,
    bool showBookmark = true,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        KeycapButton(
          key: const Key('back_home_button'),
          semanticLabel: 'Back to Home',
          variant: KeycapVariant.neutral,
          width: 44,
          height: 44,
          onTap: _handleBackOrHome,
          child: Icon(
            Icons.arrow_back,
            size: 20,
            color: palette.onSurface,
          ),
        ),
        Row(
          children: [
            if (showBookmark) ...[
              KeycapButton(
                key: const Key('bookmark_toggle_button'),
                semanticLabel:
                    isBookmarked ? 'Remove saved word' : 'Save word',
                variant: KeycapVariant.neutral,
                isActive: isBookmarked,
                width: 44,
                height: 44,
                backgroundColor: isBookmarked
                    ? palette.primaryContainer
                    : palette.surfaceContainerLowest,
                borderColor:
                    isBookmarked ? palette.cobalt : palette.outlineVariant,
                onTap: () {
                  ref
                      .read(bookmarksProvider.notifier)
                      .toggleBookmark(widget.word);
                },
                child: Icon(
                  isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                  size: 20,
                  color: isBookmarked
                      ? palette.onPrimaryContainer
                      : palette.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.gutterSm),
            ],
            KeycapButton(
              key: const Key('quick_search_toggle_button'),
              semanticLabel: 'Quick search',
              variant: KeycapVariant.neutral,
              isActive: _isSearchExpanded,
              width: 44,
              height: 44,
              onTap: () {
                setState(() => _isSearchExpanded = !_isSearchExpanded);
              },
              child: Icon(
                _isSearchExpanded ? Icons.close : Icons.search,
                size: 20,
                color: palette.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWordHeader(AppPalette palette, WordEntry entry) {
    final ttsAsync = ref.watch(piperTtsServiceProvider);
    final tts = ttsAsync.value;
    if (tts != null) _ttsService = tts;
    final playbackListenable = tts?.playbackState;
    final fullWordActiveId = _wordActiveId(entry);

    Widget buildPlayControls(PiperPlaybackState playback) {
      final isPlayingFullWord =
          playback.isSpeaking && playback.activeId == fullWordActiveId;

      return Row(
        children: [
          Expanded(
            child: KeycapButton(
              key: const Key('play_word_button'),
              semanticLabel: 'Play full word',
              variant: isPlayingFullWord
                  ? KeycapVariant.emerald
                  : KeycapVariant.cobalt,
              isActive: isPlayingFullWord,
              height: 48,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterXl,
              ),
              onTap: () => _onPlayFullWord(entry),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isPlayingFullWord ? Icons.graphic_eq : Icons.volume_up,
                    size: 20,
                    color: isPlayingFullWord
                        ? palette.onTertiary
                        : palette.onPrimary,
                  ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  Text(
                    isPlayingFullWord ? 'Playing' : 'Play',
                    style: AppTypography.labelLg.copyWith(
                      color: isPlayingFullWord
                          ? palette.onTertiary
                          : palette.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.gutterSm),
          KeycapButton(
            key: const Key('slow_mode_toggle_button'),
            semanticLabel: 'Toggle slow speed',
            variant: _slowMode ? KeycapVariant.emerald : KeycapVariant.neutral,
            isActive: _slowMode,
            height: 48,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterLg,
            ),
            onTap: () => _onToggleSlowMode(entry),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.speed,
                  size: 18,
                  color: _slowMode ? palette.onTertiary : palette.onSurface,
                ),
                const SizedBox(width: AppSpacing.gutterXs),
                Text(
                  '0.75x Slow',
                  style: AppTypography.labelLg.copyWith(
                    color: _slowMode ? palette.onTertiary : palette.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          entry.word,
          key: const Key('word_title_text'),
          style: AppTypography.displayLgMobile.copyWith(
            color: palette.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.gutterMd),
        if (playbackListenable != null)
          ValueListenableBuilder<PiperPlaybackState>(
            valueListenable: playbackListenable,
            builder: (context, playback, _) => buildPlayControls(playback),
          )
        else
          buildPlayControls(const PiperPlaybackState()),
      ],
    );
  }

  Widget _buildHeteronymSwitcher(
    AppPalette palette,
    List<WordEntry> entries,
    int activeIndex,
  ) {
    return SingleChildScrollView(
      key: const Key('heteronym_switcher'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.gutterSm),
            _buildHeteronymPill(
              palette: palette,
              index: i,
              label: entries[i].heteronymLabel ?? 'Pronunciation ${i + 1}',
              isSelected: i == activeIndex,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeteronymPill({
    required AppPalette palette,
    required int index,
    required String label,
    required bool isSelected,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('heteronym_pill_$index'),
        onTap: () {
          _cancelHighlightSequence();
          _stopTts();
          setState(() {
            _activeVariantIndex = index;
            _selectedChunkOrder = null;
            _activeHighlightChunkOrder = null;
            _activeHighlightMode = PhonicsTileHighlight.none;
          });
        },
        child: AnimatedContainer(
          duration: AppSpacing.keycapPressDuration,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterSm,
          ),
          decoration: BoxDecoration(
            color:
                isSelected ? palette.cobalt : palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: isSelected ? palette.cobaltLip : palette.outlineVariant,
              width: 2,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: isSelected ? palette.onPrimary : palette.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTilesSection(
    WordEntry entry, {
    required PhonicsChunk? activeTipChunk,
  }) {
    final chunks = entry.chunks;
    if (chunks.isEmpty) {
      return const SizedBox.shrink();
    }

    final isLongWord = chunks.length >= 5;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!isLongWord) {
          return Row(
            key: const Key('phonics_tiles_row'),
            children: [
              for (var i = 0; i < chunks.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.gutterMd),
                Expanded(
                  child: PhonicsTile(
                    key: ValueKey('phonics_tile_${chunks[i].chunkOrder}'),
                    chunk: chunks[i],
                    isSelected:
                        activeTipChunk?.chunkOrder == chunks[i].chunkOrder,
                    highlight:
                        _activeHighlightChunkOrder == chunks[i].chunkOrder
                            ? _activeHighlightMode
                            : PhonicsTileHighlight.none,
                    onTap: () => _onTileTapped(entry, chunks[i]),
                  ),
                ),
              ],
            ],
          );
        }

        // For 5+ chunks, wrap gracefully across two compact rows so all tiles
        // remain large, legible, and fit without vertical scrolling.
        final columns = (chunks.length / 2).ceil().clamp(3, 4);
        final spacing = AppSpacing.gutterSm;
        final tileWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          key: const Key('phonics_tiles_wrap'),
          spacing: spacing,
          runSpacing: AppSpacing.gutterMd,
          children: [
            for (final chunk in chunks)
              SizedBox(
                width: tileWidth,
                child: PhonicsTile(
                  key: ValueKey('phonics_tile_${chunk.chunkOrder}'),
                  chunk: chunk,
                  compact: true,
                  isSelected: activeTipChunk?.chunkOrder == chunk.chunkOrder,
                  highlight: _activeHighlightChunkOrder == chunk.chunkOrder
                      ? _activeHighlightMode
                      : PhonicsTileHighlight.none,
                  onTap: () => _onTileTapped(entry, chunk),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPhonicsTipStrip(
    AppPalette palette,
    WordEntry entry,
    PhonicsChunk chunk,
  ) {
    final tip = chunk.tip ?? '';
    final tipIpa = chunk.tipIpa;

    return Container(
      key: const Key('phonics_tip_strip'),
      padding: const EdgeInsets.all(AppSpacing.gutterMd),
      decoration: BoxDecoration(
        color: palette.coralTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: palette.coral, width: 2),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb,
            color: palette.secondary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'TRICKY SPELLING',
                  style: AppTypography.labelSm.copyWith(
                    color: palette.secondary,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  tip,
                  key: const Key('phonics_tip_text'),
                  style: AppTypography.titleMd.copyWith(
                    color: palette.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
          if (tipIpa != null && tipIpa.trim().isNotEmpty) ...[
            const SizedBox(width: AppSpacing.gutterMd),
            KeycapButton(
              key: const Key('tip_speak_button'),
              semanticLabel: 'Hear phonics tip read aloud',
              variant: KeycapVariant.coral,
              width: 44,
              height: 44,
              onTap: () => _onSpeakAuxiliary(
                tipIpa,
                activeId: _tipActiveId(entry, chunk),
              ),
              child: Icon(
                Icons.volume_up,
                color: palette.onSecondary,
                size: 20,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHomophonesStrip(AppPalette palette, WordEntry entry) {
    final homophonesAsync = ref.watch(
      homophonesProvider((word: entry.word, fullIpa: entry.fullIpa)),
    );
    return homophonesAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (homophones) {
        if (homophones.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.gutterMd),
          child: Row(
            key: const Key('homophones_strip'),
            children: [
              Text(
                'SOUNDS LIKE',
                style: AppTypography.labelSm.copyWith(
                  color: palette.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: AppSpacing.gutterSm),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < homophones.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.gutterSm),
                        _buildHomophoneChip(palette, homophones[i]),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomophoneChip(AppPalette palette, WordEntry entry) {
    return Semantics(
      button: true,
      label: 'Sounds like ${entry.word}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('homophone_chip_${entry.word}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleWordSelected(entry.word),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterMd,
            vertical: AppSpacing.gutterSm,
          ),
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: palette.outlineVariant,
              width: 2,
            ),
          ),
          child: Text(
            entry.word,
            style: AppTypography.labelSm.copyWith(
              color: palette.cobalt,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMeaningCard(AppPalette palette, WordEntry entry) {
    return Container(
      key: const Key('meaning_card'),
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MEANING',
                  style: AppTypography.labelSm.copyWith(
                    color: palette.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: AppSpacing.gutterXs),
                Text(
                  entry.simpleMeaning,
                  key: const Key('meaning_text'),
                  style: AppTypography.bodyMd.copyWith(
                    color: palette.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gutterMd),
          KeycapButton(
            key: const Key('meaning_speak_button'),
            semanticLabel: 'Hear meaning read aloud',
            variant: KeycapVariant.cobalt,
            width: 48,
            height: 48,
            onTap: () => _onSpeakAuxiliary(
              entry.meaningIpa,
              activeId: _meaningActiveId(entry),
            ),
            child: Icon(
              Icons.volume_up,
              color: palette.onPrimary,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotFoundState(AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBar(palette, isBookmarked: false, showBookmark: false),
        const SizedBox(height: AppSpacing.gutterLg),
        InstantSearchBar(
          autofocus: false,
          onWordSelected: _handleWordSelected,
        ),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Word not found',
                  style: AppTypography.headlineSm.copyWith(
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.gutterSm),
                Text(
                  '“${widget.word}” is not in the offline phonics dictionary.',
                  style: AppTypography.bodyMd.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
