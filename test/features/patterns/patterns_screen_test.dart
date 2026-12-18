import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/patterns/patterns_screen.dart';
import 'package:keyread/features/patterns/phonics_pattern.dart';
import 'package:material_ui/material_ui.dart';

class _FakePatternWordsRepository implements WordsRepository {
  _FakePatternWordsRepository(this._results);

  final List<WordEntry> _results;

  @override
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      _results.take(limit).toList();

  @override
  Future<List<WordEntry>> getWord(String word) async => const [];

  @override
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async =>
      const {};

  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => const [];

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
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async =>
      const [];

  @override
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async =>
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

final _sampleEntries = [
  WordEntry(
    id: 1,
    word: 'know',
    heteronymLabel: null,
    fullIpa: 'noʊ',
    simpleMeaning: 'To be aware of.',
    meaningIpa: 'noʊ',
    chunks: const [
      PhonicsChunk(
        id: 1,
        entryId: 1,
        chunkOrder: 0,
        written: 'kn',
        display: '[k]n',
        ipa: 'n',
        isTricky: true,
      ),
      PhonicsChunk(
        id: 2,
        entryId: 1,
        chunkOrder: 1,
        written: 'ow',
        display: 'ow',
        ipa: 'oʊ',
        isTricky: false,
      ),
    ],
  ),
  WordEntry(
    id: 2,
    word: 'knight',
    heteronymLabel: null,
    fullIpa: 'naɪt',
    simpleMeaning: 'A soldier in armor.',
    meaningIpa: 'naɪt',
    chunks: const [
      PhonicsChunk(
        id: 3,
        entryId: 2,
        chunkOrder: 0,
        written: 'kn',
        display: '[k]n',
        ipa: 'n',
        isTricky: true,
      ),
      PhonicsChunk(
        id: 4,
        entryId: 2,
        chunkOrder: 1,
        written: 'ight',
        display: 'i[gh]t',
        ipa: 'aɪt',
        isTricky: true,
      ),
    ],
  ),
];

void main() {
  group('PatternsScreen', () {
    testWidgets('lists curated patterns and navigates to matching words',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePatternWordsRepository(_sampleEntries),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PatternsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Patterns'), findsOneWidget);
      expect(find.byKey(const ValueKey('pattern_card_silent_k')), findsOneWidget);
      expect(find.text('Silent K'), findsOneWidget);
      expect(find.text('e.g. know'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pattern_card_silent_k')));
      await tester.pumpAndSettle();

      expect(find.byType(PatternWordsScreen), findsOneWidget);
      expect(find.text('Silent K'), findsOneWidget);
      expect(find.text('know'), findsOneWidget);
      expect(find.text('kn · ow'), findsOneWidget);
      expect(find.text('knight'), findsOneWidget);
      expect(find.text('kn · ight'), findsOneWidget);
    });

    testWidgets('handles empty state on PatternWordsScreen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePatternWordsRepository(const []),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: PatternWordsScreen(pattern: kPhonicsPatterns.first),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No matching words found'), findsOneWidget);
    });
  });
}
