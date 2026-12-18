import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/word_breakdown/widgets/instant_search_bar.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Stubs
// ---------------------------------------------------------------------------

class _StubUserDatabase extends UserDatabase {
  _StubUserDatabase(this._history);

  final List<String> _history;

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async =>
      _history.take(limit).toList();

  @override
  Future<void> recordAppOpen() async {}
  @override
  Future<Set<String>> getAllActivityDates() async => {};
  @override
  Future<List<String>> getBookmarks() async => [];
  @override
  Future<bool> toggleBookmark(String word) async => false;
  @override
  Future<void> recordHistory(String word) async {}
  @override
  Future<bool> isBookmarked(String word) async => false;
}

class _StubUserDatabaseNotifier extends UserDatabaseNotifier {
  _StubUserDatabaseNotifier(this._db);

  final UserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
}

class _StubWordsRepository implements WordsRepository {
  _StubWordsRepository(this._words, {this.throwOnSearch = false});

  final List<String> _words;
  final bool throwOnSearch;
  final List<String> searchedPrefixes = [];

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async {
    searchedPrefixes.add(prefix);
    if (throwOnSearch) {
      throw StateError('Simulated SQLite search failure');
    }
    return _words
        .where((w) => w.toLowerCase().startsWith(prefix.toLowerCase()))
        .take(limit)
        .toList();
  }

  @override
  Future<List<WordEntry>> getWord(String word) async => [];
  @override
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async => {};
  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => [];
  @override
  Future<int> getFilteredWordCount() async => 0;
  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;
  @override
  Future<WordEntry?> getWordById(int id) async => null;
  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async => [];
  @override
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      [];
  @override
  Future<List<WordEntry>> getRandomTrickyWords(int count) async => [];
  @override
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async =>
      [];
  @override
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async =>
      [];
}

class _StubWordsRepositoryNotifier extends WordsRepositoryNotifier {
  _StubWordsRepositoryNotifier(this._repo);

  final WordsRepository _repo;

  @override
  Future<WordsRepository> build() async => _repo;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

void _noop(String _) {}

Widget _wrap({
  required List<String> history,
  required List<String> dictWords,
}) =>
    ProviderScope(
      overrides: [
        userDatabaseProvider.overrideWith(
          () => _StubUserDatabaseNotifier(
            _StubUserDatabase(history),
          ),
        ),
        wordsRepositoryProvider.overrideWith(
          () => _StubWordsRepositoryNotifier(
            _StubWordsRepository(dictWords),
          ),
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: InstantSearchBar(onWordSelected: _noop),
        ),
      ),
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('InstantSearchBar — search history suggestions', () {
    testWidgets('empty field focused shows recent history rows', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['pharmacy', 'knight', 'breath'],
        dictWords: [],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_knight')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_breath')),
        findsOneWidget,
      );
      // Each history row has a clock icon
      expect(find.byIcon(Icons.access_time), findsNWidgets(3));
    });

    testWidgets('typing prefix shows history matches above dict results',
        (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['phantom', 'phase'],
        dictWords: ['phantom', 'phrase', 'phone'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle(); // let history load before typing
      await tester.enterText(find.byType(TextField), 'ph');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // History matches shown with clock icon
      expect(
        find.byKey(const ValueKey('history_suggestion_phantom')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_phase')),
        findsOneWidget,
      );
      // Dict results shown (without clock icon)
      expect(
        find.byKey(const ValueKey('suggestion_phrase')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('suggestion_phone')),
        findsOneWidget,
      );
      // Section divider between history and dict
      expect(find.byKey(const Key('history_dict_divider')), findsOneWidget);
    });

    testWidgets('typing prefix with no history match shows only dict results',
        (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['apple'],
        dictWords: ['zebra', 'zero'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle(); // let history load before typing
      await tester.enterText(find.byType(TextField), 'ze');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // No clock icons
      expect(find.byIcon(Icons.access_time), findsNothing);
      // No section divider
      expect(find.byKey(const Key('history_dict_divider')), findsNothing);
      // Dict results shown
      expect(find.byKey(const ValueKey('suggestion_zebra')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggestion_zero')), findsOneWidget);
    });

    testWidgets('history match is not duplicated in dict section', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['phrase'],
        dictWords: ['phrase', 'phone', 'photo'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle(); // let history load before typing
      await tester.enterText(find.byType(TextField), 'ph');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 'phrase' appears exactly once — in history section
      expect(
        find.byKey(const ValueKey('history_suggestion_phrase')),
        findsOneWidget,
      );
      // 'phrase' does NOT appear in dict section
      expect(
        find.byKey(const ValueKey('suggestion_phrase')),
        findsNothing,
      );
      // Other dict results still present
      expect(find.byKey(const ValueKey('suggestion_phone')), findsOneWidget);
    });

    testWidgets('tapping history item calls onWordSelected', (tester) async {
      String? selected;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(
                _StubUserDatabase(['phantom']),
              ),
            ),
            wordsRepositoryProvider.overrideWith(
              () => _StubWordsRepositoryNotifier(
                _StubWordsRepository([]),
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: InstantSearchBar(
                onWordSelected: (w) => selected = w,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('history_suggestion_phantom')),
      );
      await tester.pumpAndSettle();

      expect(selected, 'phantom');
    });

    testWidgets('unfocusing hides the dropdown', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['pharmacy'],
        dictWords: [],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsOneWidget,
      );

      // Tap below the search bar (which is 56px tall) — fires onTapOutside
      await tester.tapAt(const Offset(400, 400));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsNothing,
      );
    });

    testWidgets('debounces rapid typing into a single prefix query (CR-12)',
        (tester) async {
      final repo = _StubWordsRepository(['pharmacy', 'phantom', 'phone']);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(_StubUserDatabase([])),
            ),
            wordsRepositoryProvider.overrideWith(
              () => _StubWordsRepositoryNotifier(repo),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: InstantSearchBar(onWordSelected: _noop),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'p');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), 'ph');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), 'pha');

      // Nothing fired yet while user is still typing.
      expect(repo.searchedPrefixes, isEmpty);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(repo.searchedPrefixes, ['pha']);
      expect(find.byKey(const ValueKey('suggestion_pharmacy')), findsOneWidget);
    });

    testWidgets(
        'clear button appears immediately, has >=48dp touch target, and clears input (CR-12 / CR-17)',
        (tester) async {
      await tester.pumpWidget(_wrap(history: [], dictWords: ['pharmacy']));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('clear_search_button')), findsNothing);

      // Typing immediately shows the clear button before debounce fires.
      await tester.enterText(find.byType(TextField), 'p');
      await tester.pump();

      final clearBtn = find.byKey(const Key('clear_search_button'));
      expect(clearBtn, findsOneWidget);
      final size = tester.getSize(clearBtn);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('Clear search'), findsOneWidget);

      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(clearBtn, findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, isEmpty);
    });

    testWidgets('handles search errors gracefully without crashing (CR-12)',
        (tester) async {
      final repo = _StubWordsRepository([], throwOnSearch: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(_StubUserDatabase([])),
            ),
            wordsRepositoryProvider.overrideWith(
              () => _StubWordsRepositoryNotifier(repo),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: InstantSearchBar(onWordSelected: _noop),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'test');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
