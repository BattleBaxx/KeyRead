import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/piper_tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/database/user_database.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import 'practice_session.dart';
import 'widgets/practice_card.dart';

const int _kSessionSize = 10;

/// Available flashcard decks on [PracticeScreen].
enum PracticeDeck { random, dueReview, saved, tricky }

String _deckLabel(PracticeDeck deck) {
  switch (deck) {
    case PracticeDeck.random:
      return 'Random';
    case PracticeDeck.dueReview:
      return 'Due';
    case PracticeDeck.saved:
      return 'Saved';
    case PracticeDeck.tricky:
      return 'Tricky';
  }
}

String _deckEmptyMessage(PracticeDeck deck) {
  switch (deck) {
    case PracticeDeck.random:
      return 'No words available';
    case PracticeDeck.dueReview:
      return 'No words due for review';
    case PracticeDeck.saved:
      return 'No saved words yet';
    case PracticeDeck.tricky:
      return 'No tricky words available';
  }
}

/// Full-screen flashcard practice session.
///
/// Loads up to [_kSessionSize] words from the selected [PracticeDeck], renders
/// a [PracticeCard] per word with audio playback, records spaced-repetition
/// results, and shows a score summary when the session is complete.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  PracticeDeck _deck = PracticeDeck.random;
  PracticeSession? _session;
  bool _loading = true;
  bool _loadError = false;
  int _loadGeneration = 0;
  PiperTtsService? _ttsService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSession());
  }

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
        debugPrint('PracticeScreen: failed to stop TTS: $error');
      }),
    );
  }

  Future<void> _speakWord(WordEntry entry) async {
    try {
      var tts = _ttsService;
      if (tts == null) {
        final loaded = await ref.read(piperTtsServiceProvider.future);
        _ttsService = loaded;
        tts = loaded;
      }
      if (!mounted) return;
      await tts.speakIpa(entry.fullIpa, activeId: 'practice_${entry.id}');
    } catch (error) {
      debugPrint('PracticeScreen: failed to speak "${entry.word}": $error');
    }
  }

  void _selectDeck(PracticeDeck deck) {
    if (_deck == deck) return;
    _stopTts();
    setState(() {
      _deck = deck;
      _session = null;
      _loading = true;
      _loadError = false;
    });
    unawaited(_loadSession());
  }

  Future<void> _loadSession() async {
    final generation = ++_loadGeneration;
    final deck = _deck;
    try {
      final repo = await ref.read(wordsRepositoryProvider.future);
      final List<WordEntry> words;
      switch (deck) {
        case PracticeDeck.random:
          words = await repo.getRandomFilteredWords(_kSessionSize);
        case PracticeDeck.tricky:
          words = await repo.getRandomTrickyWords(_kSessionSize);
        case PracticeDeck.saved:
          final userDb = await ref.read(userDatabaseProvider.future);
          final bookmarks = await userDb.getBookmarks();
          words = await _resolveOrderedEntries(repo, bookmarks);
        case PracticeDeck.dueReview:
          final userDb = await ref.read(userDatabaseProvider.future);
          final dueWords =
              await userDb.getDueReviewWords(limit: _kSessionSize);
          words = await _resolveOrderedEntries(repo, dueWords);
      }
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _session = words.isEmpty ? null : PracticeSession(words);
        _loadError = false;
        _loading = false;
      });
    } catch (error) {
      debugPrint('PracticeScreen: failed to load session: $error');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _session = null;
        _loadError = true;
        _loading = false;
      });
    }
  }

  Future<List<WordEntry>> _resolveOrderedEntries(
    WordsRepository repo,
    List<String> requestedWords,
  ) async {
    if (requestedWords.isEmpty) return const [];
    final entriesByWord = await repo.getWords(requestedWords);
    final result = <WordEntry>[];
    for (final rawWord in requestedWords) {
      final entries = entriesByWord[rawWord.toLowerCase()];
      if (entries != null && entries.isNotEmpty) {
        result.add(entries.first);
        if (result.length >= _kSessionSize) break;
      }
    }
    return result;
  }

  Future<void> _recordResult(String word, {required bool gotIt}) async {
    try {
      final userDb = await ref.read(userDatabaseProvider.future);
      await userDb.recordPracticeResult(word, gotIt: gotIt);
    } catch (error) {
      debugPrint(
        'PracticeScreen: failed to record practice result for "$word": $error',
      );
    }
  }

  void _advance(bool gotIt) {
    final session = _session;
    if (session == null || session.isComplete) return;
    final word = session.current.word;
    _stopTts();
    unawaited(_recordResult(word, gotIt: gotIt));
    setState(() => session.advance(gotIt));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Text(
          'Practice',
          style: AppTypography.titleMd.copyWith(color: palette.onSurface),
        ),
        leading: IconButton(
          icon: Icon(Icons.close, color: palette.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.gutterMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDeckSelector(),
                  const SizedBox(height: AppSpacing.gutterMd),
                  Expanded(child: _buildBody(palette)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeckSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < PracticeDeck.values.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.gutterSm),
            _DeckChip(
              deck: PracticeDeck.values[i],
              selected: _deck == PracticeDeck.values[i],
              onTap: () => _selectDeck(PracticeDeck.values[i]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.cobalt),
      );
    }

    final session = _session;
    if (session == null) {
      return _buildError(palette, isError: _loadError);
    }

    if (session.isComplete) {
      return _buildSummary(palette, session);
    }

    return _buildPracticing(palette, session);
  }

  Widget _buildPracticing(AppPalette palette, PracticeSession session) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${session.cardNumber} / ${session.totalCards}',
              style: AppTypography.labelSm.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterSm),
            Expanded(
              child: LinearProgressIndicator(
                value: (session.cardNumber - 1) / session.totalCards,
                backgroundColor: palette.surfaceContainer,
                color: palette.cobalt,
                minHeight: 4,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Expanded(
          child: PracticeCard(
            key: ValueKey('${_deck.name}_${session.cardNumber}'),
            entry: session.current,
            onGotIt: () => _advance(true),
            onDidntGetIt: () => _advance(false),
            onPlay: () => _speakWord(session.current),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(AppPalette palette, PracticeSession session) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${session.gotItCount} / ${session.totalCards}',
          style: AppTypography.headlineSm.copyWith(
            color: palette.onSurface,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          'words you got right',
          style: AppTypography.bodyMd.copyWith(
            color: palette.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.gutterSm,
          runSpacing: AppSpacing.gutterSm,
          children: [
            for (final gotIt in session.results)
              Icon(
                gotIt ? Icons.check_circle : Icons.cancel,
                color: gotIt ? palette.cobalt : palette.onSurfaceVariant,
                size: 28,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        KeycapButton(
          key: const Key('practice_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: palette.onPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(AppPalette palette, {bool isError = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isError
              ? 'Could not load practice words'
              : _deckEmptyMessage(_deck),
          style: AppTypography.titleMd.copyWith(
            color: palette.onSurface,
          ),
          textAlign: TextAlign.center,
        ),
        if (isError) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Text(
            'Please try again later.',
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSpacing.gutterLg),
        KeycapButton(
          key: const Key('practice_error_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: palette.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DeckChip extends StatelessWidget {
  const _DeckChip({
    required this.deck,
    required this.selected,
    required this.onTap,
  });

  final PracticeDeck deck;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final label = _deckLabel(deck);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('practice_deck_${deck.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            child: AnimatedContainer(
              duration: AppSpacing.keycapPressDuration,
              curve: AppSpacing.keycapPressCurve,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterMd,
                vertical: AppSpacing.gutterSm,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? palette.cobalt
                    : palette.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(
                  color: selected ? palette.cobaltLip : palette.outlineVariant,
                  width: 2,
                ),
              ),
              child: Text(
                label,
                style: AppTypography.labelSm.copyWith(
                  color: selected ? palette.onPrimary : palette.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
