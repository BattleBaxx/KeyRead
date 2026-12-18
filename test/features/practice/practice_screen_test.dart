import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/practice/practice_screen.dart';
import 'package:keyread/features/practice/widgets/practice_card.dart';
import 'package:keyread/features/word_breakdown/widgets/phonics_tile.dart';
import 'package:material_ui/material_ui.dart';

class _FakePracticeWordsRepository implements WordsRepository {
  _FakePracticeWordsRepository(this._words, {this.shouldThrow = false});

  final List<WordEntry> _words;
  final bool shouldThrow;

  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async {
    if (shouldThrow) throw StateError('Database error');
    return _words.take(count).toList();
  }

  @override
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      const [];

  @override
  Future<List<WordEntry>> getWord(String word) async => const [];
  @override
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async => {};
  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => const [];
  @override
  Future<int> getFilteredWordCount() async => _words.length;
  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;
  @override
  Future<WordEntry?> getWordById(int id) async => null;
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

final _sampleWords = [
  WordEntry(
    id: 1,
    word: 'island',
    heteronymLabel: null,
    fullIpa: 'ˈaɪlənd',
    simpleMeaning: 'Land surrounded by water.',
    meaningIpa: 'lænd sɚˈaʊndɪd baɪ wˈɔːtɚ',
    chunks: [
      PhonicsChunk(
        id: 1,
        entryId: 1,
        chunkOrder: 0,
        written: 'is',
        display: 'i[s]',
        ipa: 'aɪ',
        isTricky: true,
        tip: 'S is silent.',
      ),
      PhonicsChunk(
        id: 2,
        entryId: 1,
        chunkOrder: 1,
        written: 'land',
        display: 'land',
        ipa: 'lənd',
        isTricky: false,
      ),
    ],
  ),
  WordEntry(
    id: 2,
    word: 'castle',
    heteronymLabel: null,
    fullIpa: 'kˈæsəl',
    simpleMeaning: 'A large strong building with thick walls.',
    meaningIpa: 'ɐ lˈɑːɹdʒ stɹˈɔːŋ bˈɪldɪŋ',
    chunks: [
      PhonicsChunk(
        id: 3,
        entryId: 2,
        chunkOrder: 0,
        written: 'cas',
        display: 'cas',
        ipa: 'kˈæs',
        isTricky: false,
      ),
      PhonicsChunk(
        id: 4,
        entryId: 2,
        chunkOrder: 1,
        written: 'tle',
        display: '[t]le',
        ipa: 'əl',
        isTricky: true,
      ),
    ],
  ),
];

void main() {
  group('PracticeCard', () {
    testWidgets('flips from front to back with read-only PhonicsTiles and fires rating callbacks',
        (tester) async {
      var gotItCount = 0;
      var didntGetItCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PracticeCard(
              entry: _sampleWords.first,
              onGotIt: () => gotItCount++,
              onDidntGetIt: () => didntGetItCount++,
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('practice_card_front')), findsOneWidget);
      expect(find.text('island'), findsOneWidget);
      expect(find.text('Tap to reveal'), findsOneWidget);

      await tester.tap(find.byKey(const Key('practice_card_tap')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('practice_card_back')), findsOneWidget);
      expect(find.text('Land surrounded by water.'), findsOneWidget);

      // All PhonicsTiles on PracticeCard must be read-only (onTap == null).
      final tiles = tester.widgetList<PhonicsTile>(find.byType(PhonicsTile));
      expect(tiles, hasLength(2));
      for (final tile in tiles) {
        expect(tile.onTap, isNull);
      }

      await tester.tap(find.byKey(const Key('practice_got_it')));
      await tester.pump();
      expect(gotItCount, 1);

      await tester.tap(find.byKey(const Key('practice_didnt_get_it')));
      await tester.pump();
      expect(didntGetItCount, 1);
    });
  });

  group('PracticeScreen', () {
    testWidgets('runs full flashcard session and shows score summary',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePracticeWordsRepository(_sampleWords),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PracticeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Card 1 of 2: "island" -> reveal -> Got it.
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('island'), findsOneWidget);
      await tester.tap(find.byKey(const Key('practice_card_tap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('practice_got_it')));
      await tester.pumpAndSettle();

      // Card 2 of 2: "castle" -> reveal -> Didn't get it.
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('castle'), findsOneWidget);
      await tester.tap(find.byKey(const Key('practice_card_tap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('practice_didnt_get_it')));
      await tester.pumpAndSettle();

      // Summary screen shows 1 / 2 and Done button.
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('words you got right'), findsOneWidget);
      expect(find.byKey(const Key('practice_done')), findsOneWidget);
    });

    testWidgets('shows empty state when no words are available', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePracticeWordsRepository(const []),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PracticeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No words available'), findsOneWidget);
      expect(find.byKey(const Key('practice_error_done')), findsOneWidget);
    });

    testWidgets('shows error state when loading practice words fails',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePracticeWordsRepository(const [], shouldThrow: true),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PracticeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load practice words'), findsOneWidget);
      expect(find.text('Please try again later.'), findsOneWidget);
      expect(find.byKey(const Key('practice_error_done')), findsOneWidget);
    });
  });
}
