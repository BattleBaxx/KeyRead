import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/word_breakdown/widgets/phonics_tile.dart';
import 'package:keyread/features/word_breakdown/word_breakdown_screen.dart';
import 'package:material_ui/material_ui.dart';

class _TestWordsRepositoryNotifier extends WordsRepositoryNotifier {
  _TestWordsRepositoryNotifier(this._repository);

  final WordsRepository _repository;

  @override
  Future<WordsRepository> build() async => _repository;
}

class _TestUserDatabaseNotifier extends UserDatabaseNotifier {
  _TestUserDatabaseNotifier(this._userDatabase);

  final UserDatabase _userDatabase;

  @override
  Future<UserDatabase> build() async => _userDatabase;
}

class _NoOpPiperTtsServiceNotifier extends PiperTtsServiceNotifier {
  @override
  Future<PiperTtsService> build() async {
    throw UnsupportedError('TTS disabled in widget unit tests');
  }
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
  Future<bool> isBookmarked(String word) async {
    return _bookmarks.contains(word.trim().toLowerCase());
  }

  @override
  Future<List<String>> getBookmarks() async {
    return _bookmarks.toList();
  }

  @override
  Future<void> recordHistory(String word) async {
    final normalized = word.trim().toLowerCase();
    _history.remove(normalized);
    _history.insert(0, normalized);
  }

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async {
    return _history.take(limit).toList();
  }
}

class _InMemoryWordsRepository implements WordsRepository {
  _InMemoryWordsRepository(this._entriesByWord);

  final Map<String, List<WordEntry>> _entriesByWord;

  @override
  Future<List<WordEntry>> getWord(String word) async {
    return _entriesByWord[word.trim().toLowerCase()] ?? const [];
  }

  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async {
    final results = <WordEntry>[];
    for (final list in _entriesByWord.values) {
      for (final entry in list) {
        if (entry.fullIpa == fullIpa) {
          results.add(entry);
        }
      }
    }
    return results;
  }

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async {
    final lower = prefix.trim().toLowerCase();
    return _entriesByWord.keys
        .where((w) => w.startsWith(lower))
        .take(limit)
        .toList();
  }

  @override
  Future<int> getFilteredWordCount() async => 0;

  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;

  @override
  Future<WordEntry?> getWordById(int id) async => null;

  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async => [];
}

void main() {
  group('Silent-letter parsing & PhonicsTile rendering', () {
    test(
      'parseSilentLetterSegments parses [l]ow[e]d into muted l/e and normal ow/d with zero brackets',
      () {
        final segments = parseSilentLetterSegments('[l]ow[e]d');

        expect(segments, const [
          DisplaySegment(text: 'l', isSilent: true),
          DisplaySegment(text: 'ow', isSilent: false),
          DisplaySegment(text: 'e', isSilent: true),
          DisplaySegment(text: 'd', isSilent: false),
        ]);

        final silentChars =
            segments.where((s) => s.isSilent).map((s) => s.text).join();
        final normalChars =
            segments.where((s) => !s.isSilent).map((s) => s.text).join();
        final allRendered = segments.map((s) => s.text).join();

        expect(silentChars, 'le');
        expect(normalChars, 'owd');
        expect(allRendered, 'lowed');
        expect(allRendered.contains('['), isFalse);
        expect(allRendered.contains(']'), isFalse);
      },
    );

    testWidgets(
      'PhonicsTile renders [l]ow[e]d with muted l & e, normal ow & d, and no raw brackets',
      (tester) async {
        const chunk = PhonicsChunk(
          id: 1,
          entryId: 1,
          chunkOrder: 0,
          written: 'lowed',
          display: '[l]ow[e]d',
          ipa: 'oʊd',
          isTricky: true,
          tip: 'l and e are silent',
          tipIpa: 'ɛl ænd iː ɑːɹ saɪlənt',
        );

        var tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Center(
                child: PhonicsTile(
                  chunk: chunk,
                  onTap: () => tapped = true,
                ),
              ),
            ),
          ),
        );

        final richTextFinder =
            find.byKey(const ValueKey('phonics_tile_text_0'));
        expect(richTextFinder, findsOneWidget);

        final richText = tester.widget<RichText>(richTextFinder);
        final rootSpan = richText.text as TextSpan;
        final plainText = rootSpan.toPlainText();

        // Zero raw brackets rendered.
        expect(plainText, 'lowed');
        expect(plainText.contains('['), isFalse);
        expect(plainText.contains(']'), isFalse);

        // Verify child spans: muted `l` and `e`, normal `ow` and `d`.
        final children = rootSpan.children!.cast<TextSpan>();
        expect(children, hasLength(4));

        expect(children[0].text, 'l');
        expect(children[0].style?.color, AppColors.silentInk);
        expect(children[0].style?.decoration, TextDecoration.underline);

        expect(children[1].text, 'ow');
        expect(children[1].style?.color, AppColors.lightOnSurface);

        expect(children[2].text, 'e');
        expect(children[2].style?.color, AppColors.silentInk);
        expect(children[2].style?.decoration, TextDecoration.underline);

        expect(children[3].text, 'd');
        expect(children[3].style?.color, AppColors.lightOnSurface);

        // Verify tricky badge is rendered when isTricky == true.
        expect(find.byKey(const ValueKey('tricky_badge_0')), findsOneWidget);

        // Verify tap interaction fires callback.
        await tester.tap(find.byType(PhonicsTile));
        await tester.pump();
        expect(tapped, isTrue);
      },
    );
  });

  group('WordBreakdownScreen heteronym switcher & bookmark toggle', () {
    late WordsRepository wordsRepository;
    late _InMemoryUserDatabase userDatabase;

    setUp(() {
      wordsRepository = _InMemoryWordsRepository(_buildTestEntries());
      userDatabase = _InMemoryUserDatabase();
    });

    Widget buildHarness(String word) {
      return ProviderScope(
        overrides: [
          wordsRepositoryProvider.overrideWith(
            () => _TestWordsRepositoryNotifier(wordsRepository),
          ),
          userDatabaseProvider.overrideWith(
            () => _TestUserDatabaseNotifier(userDatabase),
          ),
          piperTtsServiceProvider.overrideWith(
            _NoOpPiperTtsServiceNotifier.new,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: WordBreakdownScreen(word: word),
        ),
      );
    }

    testWidgets('heteronym switcher is hidden when word has 1 entry',
        (tester) async {
      await tester.pumpWidget(buildHarness('receipt'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('word_title_text')), findsOneWidget);
      expect(find.text('receipt'), findsOneWidget);
      expect(find.byKey(const Key('heteronym_switcher')), findsNothing);
    });

    testWidgets(
      'heteronym switcher is shown for 2 entries and switches meanings',
      (tester) async {
        await tester.pumpWidget(buildHarness('present'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('heteronym_switcher')), findsOneWidget);
        expect(find.text('a gift (noun)'), findsOneWidget);
        expect(find.text('to show (verb)'), findsOneWidget);
        expect(
          find.text('Something given to someone as a gift.'),
          findsOneWidget,
        );

        // Tap the second heteronym pill and verify the meaning updates.
        await tester.tap(find.byKey(const ValueKey('heteronym_pill_1')));
        await tester.pumpAndSettle();

        expect(
          find.text('To show or give something to someone.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'bookmark toggle button updates UI state and persists in UserDatabase',
      (tester) async {
        await tester.pumpWidget(buildHarness('receipt'));
        await tester.pumpAndSettle();

        final bookmarkBtn = find.byKey(const Key('bookmark_toggle_button'));
        expect(bookmarkBtn, findsOneWidget);
        expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
        expect(find.byIcon(Icons.bookmark), findsNothing);
        expect(await userDatabase.isBookmarked('receipt'), isFalse);

        // Toggle ON
        await tester.tap(bookmarkBtn);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.bookmark), findsOneWidget);
        expect(find.byIcon(Icons.bookmark_border), findsNothing);
        expect(await userDatabase.isBookmarked('receipt'), isTrue);

        // Toggle OFF
        await tester.tap(bookmarkBtn);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
        expect(find.byIcon(Icons.bookmark), findsNothing);
        expect(await userDatabase.isBookmarked('receipt'), isFalse);
      },
    );

    test(
      'WordEntry equality and bookmarks provider integration stay consistent',
      () async {
        final container = ProviderContainer(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _TestWordsRepositoryNotifier(wordsRepository),
            ),
            userDatabaseProvider.overrideWith(
              () => _TestUserDatabaseNotifier(userDatabase),
            ),
          ],
        );
        addTearDown(container.dispose);

        final initial = await container.read(bookmarksProvider.future);
        expect(initial.isBookmarked('present'), isFalse);

        final added = await container
            .read(bookmarksProvider.notifier)
            .toggleBookmark('present');
        expect(added, isTrue);

        final afterAdd = await container.read(bookmarksProvider.future);
        expect(afterAdd.isBookmarked('present'), isTrue);
        expect(afterAdd.bookmarkedWords, contains('present'));

        final entries = await wordsRepository.getWord('present');
        expect(entries, hasLength(2));
        expect(entries.first, isA<WordEntry>());
      },
    );
  });
}

Map<String, List<WordEntry>> _buildTestEntries() {
  return {
    'receipt': [
      WordEntry(
        id: 1,
        word: 'receipt',
        heteronymLabel: null,
        fullIpa: 'ɹᵻsˈiːt',
        simpleMeaning: 'A paper or message showing what you paid for.',
        meaningIpa: 'ɐ pˈeɪpɚ ɔːɹ mˈɛsɪdʒ ʃˈoʊɪŋ wʌt juː pˈeɪd fɔːɹ.',
        chunks: const [
          PhonicsChunk(
            id: 1,
            entryId: 1,
            chunkOrder: 0,
            written: 're',
            display: 're',
            ipa: 'ɹᵻ',
            isTricky: false,
          ),
          PhonicsChunk(
            id: 2,
            entryId: 1,
            chunkOrder: 1,
            written: 'ceipt',
            display: 'cei[p]t',
            ipa: 'sˈiːt',
            isTricky: true,
            tip: 'P is silent here.',
            tipIpa: 'pˈiːʲ ɪz sˈaɪlənt hˈɪɹ.',
          ),
        ],
      ),
    ],
    'present': [
      WordEntry(
        id: 2,
        word: 'present',
        heteronymLabel: 'a gift (noun)',
        fullIpa: 'pɹˈɛzənt',
        simpleMeaning: 'Something given to someone as a gift.',
        meaningIpa: 'sˈʌmθɪŋ ɡˈɪvən tə sˈʌmwʌn æz ɐ ɡˈɪft.',
        chunks: const [
          PhonicsChunk(
            id: 3,
            entryId: 2,
            chunkOrder: 0,
            written: 'pre',
            display: 'pre',
            ipa: 'pɹˈɛ',
            isTricky: false,
          ),
          PhonicsChunk(
            id: 4,
            entryId: 2,
            chunkOrder: 1,
            written: 'sent',
            display: 'sent',
            ipa: 'zənt',
            isTricky: true,
            tip: 's sounds like z',
            tipIpa: 'ˈɛs sˈaʊndz lˈaɪk zˈiː',
          ),
        ],
      ),
      WordEntry(
        id: 3,
        word: 'present',
        heteronymLabel: 'to show (verb)',
        fullIpa: 'pɹɪzˈɛnt',
        simpleMeaning: 'To show or give something to someone.',
        meaningIpa: 'tə ʃˈoʊ ɔːɹ ɡˈɪv sˈʌmθɪŋ tə sˈʌmwʌn.',
        chunks: const [
          PhonicsChunk(
            id: 5,
            entryId: 3,
            chunkOrder: 0,
            written: 'pre',
            display: 'pre',
            ipa: 'pɹɪ',
            isTricky: false,
          ),
          PhonicsChunk(
            id: 6,
            entryId: 3,
            chunkOrder: 1,
            written: 'sent',
            display: 'sent',
            ipa: 'zˈɛnt',
            isTricky: true,
            tip: 's sounds like z',
            tipIpa: 'ˈɛs sˈaʊndz lˈaɪk zˈiː',
          ),
        ],
      ),
    ],
  };
}
