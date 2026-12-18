import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/phrase_reader/phrase_reader_screen.dart';
import 'package:keyread/features/word_breakdown/word_breakdown_screen.dart';
import 'package:material_ui/material_ui.dart';

class _FakeWordsRepository implements WordsRepository {
  _FakeWordsRepository({
    this.entries = const {},
    this.onGetWords,
  });

  final Map<String, List<WordEntry>> entries;
  final Future<Map<String, List<WordEntry>>> Function(List<String> words)?
      onGetWords;
  final List<List<String>> recordedBatches = [];

  @override
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async {
    recordedBatches.add(List<String>.from(words));
    if (onGetWords != null) {
      return onGetWords!(words);
    }
    return {
      for (final word in words)
        if (entries.containsKey(word.toLowerCase()))
          word.toLowerCase(): entries[word.toLowerCase()]!,
    };
  }

  @override
  Future<List<WordEntry>> getWord(String word) async =>
      entries[word.toLowerCase()] ?? const [];

  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => const [];

  @override
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async =>
      const [];

  @override
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async =>
      const [];

  @override
  Future<int> getFilteredWordCount() async => 0;

  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;

  @override
  Future<WordEntry?> getWordById(int id) async => null;

  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async => const [];

  @override
  Future<List<WordEntry>> getRandomTrickyWords(int count) async => const [];

  @override
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      const [];

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async =>
      const [];
}

class _FakeWordsRepositoryNotifier extends WordsRepositoryNotifier {
  _FakeWordsRepositoryNotifier(this._repo);

  final WordsRepository _repo;

  @override
  Future<WordsRepository> build() async => _repo;
}

class _InMemoryUserDatabase extends UserDatabase {
  final Set<String> _bookmarks = <String>{};
  final List<String> _history = <String>[];

  @override
  Future<bool> toggleBookmark(String word) async {
    final normalized = word.trim().toLowerCase();
    if (_bookmarks.contains(normalized)) {
      _bookmarks.remove(normalized);
      return false;
    }
    _bookmarks.add(normalized);
    return true;
  }

  @override
  Future<bool> isBookmarked(String word) async =>
      _bookmarks.contains(word.trim().toLowerCase());

  @override
  Future<List<String>> getBookmarks() async => _bookmarks.toList();

  @override
  Future<void> recordHistory(String word) async {
    final normalized = word.trim().toLowerCase();
    _history.remove(normalized);
    _history.insert(0, normalized);
  }

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async =>
      _history.take(limit).toList();
}

class _FakeUserDatabaseNotifier extends UserDatabaseNotifier {
  _FakeUserDatabaseNotifier(this._db);

  final UserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
}

class _DisabledPiperTtsServiceNotifier extends PiperTtsServiceNotifier {
  @override
  Future<PiperTtsService> build() async {
    throw UnsupportedError('TTS disabled in widget tests');
  }
}

WordEntry _entry({
  required int id,
  required String word,
  required bool isTricky,
}) {
  return WordEntry(
    id: id,
    word: word,
    heteronymLabel: null,
    fullIpa: 'test',
    simpleMeaning: 'Meaning of $word.',
    meaningIpa: 'test',
    chunks: [
      PhonicsChunk(
        id: id * 10,
        entryId: id,
        chunkOrder: 0,
        written: word,
        display: word,
        ipa: 'test',
        isTricky: isTricky,
        tip: isTricky ? 'Watch out for this sound.' : null,
      ),
    ],
  );
}

Map<String, List<WordEntry>> _sampleDict() => {
      'please': [_entry(id: 1, word: 'please', isTricky: false)],
      'check': [_entry(id: 2, word: 'check', isTricky: false)],
      'the': [_entry(id: 3, word: 'the', isTricky: false)],
      'receipt': [_entry(id: 4, word: 'receipt', isTricky: true)],
      'pharmacy': [_entry(id: 5, word: 'pharmacy', isTricky: true)],
      'wednesday': [_entry(id: 6, word: 'wednesday', isTricky: true)],
    };

Widget _buildApp({
  required WordsRepository repo,
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: [
      wordsRepositoryProvider.overrideWith(
        () => _FakeWordsRepositoryNotifier(repo),
      ),
      userDatabaseProvider.overrideWith(
        () => _FakeUserDatabaseNotifier(_InMemoryUserDatabase()),
      ),
      piperTtsServiceProvider.overrideWith(
        _DisabledPiperTtsServiceNotifier.new,
      ),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: const PhraseReaderScreen(),
    ),
  );
}

void main() {
  group('PhraseReaderScreen', () {
    testWidgets('shows empty helper prompt and hides clear button initially',
        (tester) async {
      final repo = _FakeWordsRepository(entries: _sampleDict());
      await tester.pumpWidget(_buildApp(repo: repo));

      expect(find.text('Read a Phrase'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byKey(const Key('phrase_input')), findsOneWidget);
      expect(find.byKey(const Key('phrase_sample_button')), findsOneWidget);
      expect(find.byKey(const Key('phrase_clear_button')), findsNothing);
      expect(find.byKey(const Key('phrase_tokens_view')), findsNothing);
      expect(
        find.text('Tap any highlighted word below to see its sounds.'),
        findsOneWidget,
      );
      expect(repo.recordedBatches, isEmpty);
    });

    testWidgets('sample button fills text and runs debounced batch lookup',
        (tester) async {
      final repo = _FakeWordsRepository(entries: _sampleDict());
      await tester.pumpWidget(_buildApp(repo: repo));

      await tester.tap(find.byKey(const Key('phrase_sample_button')));
      await tester.pump();

      final field = tester.widget<TextField>(
        find.byKey(const Key('phrase_input')),
      );
      expect(
        field.controller?.text,
        'Please check the receipt at the pharmacy on Wednesday.',
      );

      // Should not query before 250ms debounce elapses.
      await tester.pump(const Duration(milliseconds: 200));
      expect(repo.recordedBatches, isEmpty);

      // After debounce, runs a single deduplicated batch query.
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(repo.recordedBatches, hasLength(1));
      expect(
        repo.recordedBatches.single,
        [
          'please',
          'check',
          'the',
          'receipt',
          'at',
          'pharmacy',
          'on',
          'wednesday',
        ],
      );

      // Found normal word has chip, no tricky dot.
      expect(find.byKey(const ValueKey('phrase_word_please_0')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('phrase_tricky_dot_please_0')),
        findsNothing,
      );

      // Found tricky word has chip and coral tricky dot.
      expect(
        find.byKey(const ValueKey('phrase_word_receipt_6')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('phrase_tricky_dot_receipt_6')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('phrase_word_pharmacy_12')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('phrase_tricky_dot_pharmacy_12')),
        findsOneWidget,
      );

      // Unknown words render as plain muted text, not tappable chips.
      expect(find.text('at'), findsOneWidget);
      expect(find.text('on'), findsOneWidget);
      expect(find.byKey(const ValueKey('phrase_word_at_8')), findsNothing);
      expect(find.byKey(const ValueKey('phrase_word_on_14')), findsNothing);

      // Legend is visible.
      expect(find.byKey(const Key('phrase_legend_row')), findsOneWidget);
    });

    testWidgets('clear button has >=48dp touch target and resets view',
        (tester) async {
      final repo = _FakeWordsRepository(entries: _sampleDict());
      await tester.pumpWidget(_buildApp(repo: repo));

      await tester.enterText(
        find.byKey(const Key('phrase_input')),
        'Please check',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      final clearFinder = find.byKey(const Key('phrase_clear_button'));
      expect(clearFinder, findsOneWidget);
      final clearSize = tester.getSize(clearFinder);
      expect(clearSize.width, greaterThanOrEqualTo(48));
      expect(clearSize.height, greaterThanOrEqualTo(48));

      await tester.tap(clearFinder);
      await tester.pumpAndSettle();

      expect(clearFinder, findsNothing);
      expect(find.byKey(const Key('phrase_tokens_view')), findsNothing);
      expect(
        find.text('Tap any highlighted word below to see its sounds.'),
        findsOneWidget,
      );
    });

    testWidgets('tapping found word chip opens WordBreakdownScreen',
        (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        final repo = _FakeWordsRepository(entries: _sampleDict());
        await tester.pumpWidget(_buildApp(repo: repo));

        await tester.tap(find.byKey(const Key('phrase_sample_button')));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        final receiptChip = find.byKey(const ValueKey('phrase_word_receipt_6'));
        expect(receiptChip, findsOneWidget);
        expect(find.bySemanticsLabel('Inspect receipt'), findsOneWidget);

        await tester.tap(receiptChip);
        await tester.pumpAndSettle();

        expect(find.byType(WordBreakdownScreen), findsOneWidget);
        expect(find.byKey(const Key('word_title_text')), findsOneWidget);
        expect(find.text('receipt'), findsOneWidget);
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('shows friendly error message when lookup fails',
        (tester) async {
      final repo = _FakeWordsRepository(
        onGetWords: (_) async => throw Exception('db error'),
      );
      await tester.pumpWidget(_buildApp(repo: repo));

      await tester.enterText(
        find.byKey(const Key('phrase_input')),
        'Please check',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('phrase_error_text')), findsOneWidget);
      expect(
        find.text('Could not look up words right now. Please try again.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('phrase_legend_row')), findsNothing);
    });

    testWidgets('ignores stale lookup responses from earlier queries',
        (tester) async {
      final firstCompleter = Completer<Map<String, List<WordEntry>>>();
      var callCount = 0;

      final repo = _FakeWordsRepository(
        onGetWords: (words) {
          callCount++;
          if (callCount == 1) {
            return firstCompleter.future;
          }
          return Future.value({
            'receipt': [_entry(id: 4, word: 'receipt', isTricky: true)],
          });
        },
      );
      await tester.pumpWidget(_buildApp(repo: repo));

      // First query starts and hangs.
      await tester.enterText(find.byKey(const Key('phrase_input')), 'please');
      await tester.pump(const Duration(milliseconds: 250));
      expect(callCount, 1);

      // Second query completes immediately.
      await tester.enterText(find.byKey(const Key('phrase_input')), 'receipt');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(callCount, 2);
      expect(
        find.byKey(const ValueKey('phrase_word_receipt_0')),
        findsOneWidget,
      );

      // Stale first response resolves and must be ignored.
      firstCompleter.complete({
        'please': [_entry(id: 1, word: 'please', isTricky: false)],
      });
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('phrase_word_receipt_0')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('phrase_word_please_0')), findsNothing);
    });

    testWidgets('normalizes curly apostrophes for lookup and display',
        (tester) async {
      final repo = _FakeWordsRepository(
        entries: {
          "don't": [_entry(id: 9, word: "don't", isTricky: false)],
        },
      );
      await tester.pumpWidget(_buildApp(repo: repo, theme: AppTheme.dark));

      await tester.enterText(find.byKey(const Key('phrase_input')), 'Don’t');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(repo.recordedBatches.single, ["don't"]);
      final chip = find.byKey(const ValueKey("phrase_word_don't_0"));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(of: chip, matching: find.text('Don’t')),
        findsOneWidget,
      );
    });
  });
}
