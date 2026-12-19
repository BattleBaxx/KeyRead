import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/ads/interstitial_ad_service.dart';
import 'package:keyread/core/audio/piper_config.dart';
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

class _TestPiperTtsServiceNotifier extends PiperTtsServiceNotifier {
  _TestPiperTtsServiceNotifier(this._service);

  final PiperTtsService _service;

  @override
  Future<PiperTtsService> build() async => _service;
}

PiperModelConfig _testPiperConfig() {
  return PiperModelConfig.fromJson(const {
    'audio': {'sample_rate': 22050},
    'inference': {'noise_scale': 0.667, 'length_scale': 1.0, 'noise_w': 0.8},
    'phoneme_id_map': {
      '_': [0],
      '^': [1],
      r'$': [2],
    },
  });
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
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async {
    final result = <String, List<WordEntry>>{};
    for (final w in words) {
      final lower = w.trim().toLowerCase();
      final entries = _entriesByWord[lower];
      if (entries != null && entries.isNotEmpty) {
        result[lower] = entries;
      }
    }
    return result;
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

    testWidgets(
      'read-only PhonicsTile (onTap: null) lets taps propagate to parent (CR-14)',
      (tester) async {
        const chunk = PhonicsChunk(
          id: 1,
          entryId: 1,
          chunkOrder: 0,
          written: 're',
          display: 're',
          ipa: 'ɹᵻ',
          isTricky: false,
        );

        var parentTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Center(
                child: InkWell(
                  onTap: () => parentTapped = true,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: PhonicsTile(chunk: chunk),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byType(PhonicsTile));
        await tester.pump();

        expect(parentTapped, isTrue);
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

    testWidgets(
      'non-existent word does not record history and hides bookmark button (CR-13)',
      (tester) async {
        await tester.pumpWidget(buildHarness('notarealword'));
        await tester.pumpAndSettle();

        expect(find.text('Word not found'), findsOneWidget);
        expect(find.byKey(const Key('bookmark_toggle_button')), findsNothing);
        expect(await userDatabase.getRecentHistory(), isEmpty);
      },
    );

    testWidgets(
      'found word records history once (CR-13)',
      (tester) async {
        await tester.pumpWidget(buildHarness('receipt'));
        await tester.pumpAndSettle();

        expect(await userDatabase.getRecentHistory(), ['receipt']);
      },
    );

    testWidgets(
      'stops TTS on heteronym switch and dispose (CR-13)',
      (tester) async {
        var releaseCalls = 0;
        final tts = PiperTtsService.forTesting(
          config: _testPiperConfig(),
          pcmSetup: ({required sampleRate, required channelCount}) async {},
          pcmFeed: (_) async {},
          pcmRelease: () async => releaseCalls++,
          synthesizer: (ipa, {required slow}) async => Float32List(2205),
        );
        addTearDown(tts.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              wordsRepositoryProvider.overrideWith(
                () => _TestWordsRepositoryNotifier(wordsRepository),
              ),
              userDatabaseProvider.overrideWith(
                () => _TestUserDatabaseNotifier(userDatabase),
              ),
              piperTtsServiceProvider.overrideWith(
                () => _TestPiperTtsServiceNotifier(tts),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WordBreakdownScreen(word: 'present'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('play_word_button')));
        await tester.pump();

        // Switching heteronym stops TTS immediately.
        await tester.tap(find.byKey(const ValueKey('heteronym_pill_1')));
        await tester.pump();
        expect(releaseCalls, 1);

        // Disposing screen stops TTS as well.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle(const Duration(seconds: 2));
        expect(releaseCalls, 2);
      },
    );

    testWidgets(
      'single-chunk tile tap does not collide with full-word Play activeId (CR-16)',
      (tester) async {
        final singleChunkRepo = _InMemoryWordsRepository({
          'wind': [
            WordEntry(
              id: 99,
              word: 'wind',
              heteronymLabel: null,
              fullIpa: 'wˈɪnd',
              simpleMeaning: 'Moving air.',
              meaningIpa: 'mˈuːvɪŋ ˈɛɹ',
              chunks: [
                PhonicsChunk(
                  id: 99,
                  entryId: 99,
                  chunkOrder: 0,
                  written: 'wind',
                  display: 'wind',
                  ipa: 'wˈɪnd',
                  isTricky: false,
                ),
              ],
            ),
          ],
        });

        final tts = PiperTtsService.forTesting(
          config: _testPiperConfig(),
          pcmSetup: ({required sampleRate, required channelCount}) async {},
          pcmFeed: (_) async {},
          pcmRelease: () async {},
          synthesizer: (ipa, {required slow}) async => Float32List(2205),
        );
        addTearDown(tts.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              wordsRepositoryProvider.overrideWith(
                () => _TestWordsRepositoryNotifier(singleChunkRepo),
              ),
              userDatabaseProvider.overrideWith(
                () => _TestUserDatabaseNotifier(userDatabase),
              ),
              piperTtsServiceProvider.overrideWith(
                () => _TestPiperTtsServiceNotifier(tts),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WordBreakdownScreen(word: 'wind'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tapping the single chunk sets chunk activeId, NOT word activeId.
        await tester.tap(find.byKey(const ValueKey('phonics_tile_0')));
        await tester.pump();

        expect(tts.activeId, 'chunk_99_0');
        // Play button stays "Play" (does not falsely switch to "Playing").
        expect(find.text('Play'), findsOneWidget);
        expect(find.text('Playing'), findsNothing);

        // Drain the scheduled clip-clear timer before ending test.
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'clears highlight immediately when TTS is unavailable (CR-16)',
      (tester) async {
        await tester.pumpWidget(buildHarness('receipt'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('phonics_tile_0')));
        await tester.pump();

        // No pending highlight timer should keep the tile in cobalt highlight.
        final tile = tester.widget<PhonicsTile>(
          find.byKey(const ValueKey('phonics_tile_0')),
        );
        expect(tile.highlight, PhonicsTileHighlight.none);
      },
    );

    testWidgets(
      'tip and meaning playback cancel active tile highlight (CR-16)',
      (tester) async {
        final tts = PiperTtsService.forTesting(
          config: _testPiperConfig(),
          pcmSetup: ({required sampleRate, required channelCount}) async {},
          pcmFeed: (_) async {},
          pcmRelease: () async {},
          synthesizer: (ipa, {required slow}) async => Float32List(22050),
        );
        addTearDown(tts.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              wordsRepositoryProvider.overrideWith(
                () => _TestWordsRepositoryNotifier(wordsRepository),
              ),
              userDatabaseProvider.overrideWith(
                () => _TestUserDatabaseNotifier(userDatabase),
              ),
              piperTtsServiceProvider.overrideWith(
                () => _TestPiperTtsServiceNotifier(tts),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WordBreakdownScreen(word: 'receipt'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap a tile to start cobalt highlight.
        await tester.tap(find.byKey(const ValueKey('phonics_tile_0')));
        await tester.pump();
        expect(
          tester
              .widget<PhonicsTile>(find.byKey(const ValueKey('phonics_tile_0')))
              .highlight,
          PhonicsTileHighlight.cobalt,
        );

        // Tap meaning speak button -> clears tile highlight immediately.
        await tester.tap(find.byKey(const Key('meaning_speak_button')));
        await tester.pump();
        expect(
          tester
              .widget<PhonicsTile>(find.byKey(const ValueKey('phonics_tile_0')))
              .highlight,
          PhonicsTileHighlight.none,
        );

        // Drain scheduled TTS playback-clear timers.
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('Homophones strip & homophonesProvider', () {
    late _InMemoryUserDatabase userDatabase;

    setUp(() {
      userDatabase = _InMemoryUserDatabase();
    });

    Widget buildHomophonesHarness({
      required WordsRepository repository,
      required String word,
      ValueChanged<String>? onNavigateToWord,
    }) {
      return ProviderScope(
        overrides: [
          wordsRepositoryProvider.overrideWith(
            () => _TestWordsRepositoryNotifier(repository),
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
          home: WordBreakdownScreen(
            word: word,
            onNavigateToWord: onNavigateToWord,
          ),
        ),
      );
    }

    WordsRepository buildHomophoneRepo() {
      return _InMemoryWordsRepository({
        ..._buildTestEntries(),
        'blue': [
          WordEntry(
            id: 10,
            word: 'blue',
            heteronymLabel: null,
            fullIpa: 'blˈuː',
            simpleMeaning: 'The color of the sky on a clear day.',
            meaningIpa: 'ðə kˈʌlɚ ʌv ðə skˈaɪ',
            chunks: const [
              PhonicsChunk(
                id: 10,
                entryId: 10,
                chunkOrder: 0,
                written: 'bl',
                display: 'bl',
                ipa: 'bl',
                isTricky: false,
              ),
              PhonicsChunk(
                id: 11,
                entryId: 10,
                chunkOrder: 1,
                written: 'ue',
                display: 'ue',
                ipa: 'ˈuː',
                isTricky: false,
              ),
            ],
          ),
          // Self-duplicate with different casing to verify exclusion.
          WordEntry(
            id: 11,
            word: 'Blue',
            heteronymLabel: 'alternate',
            fullIpa: 'blˈuː',
            simpleMeaning: 'Duplicate entry for blue.',
            meaningIpa: 'dˈuːplɪkət',
            chunks: const [],
          ),
        ],
        'blew': [
          WordEntry(
            id: 12,
            word: 'blew',
            heteronymLabel: null,
            fullIpa: 'blˈuː',
            simpleMeaning: 'Past tense of blow.',
            meaningIpa: 'pˈæst tˈɛns ʌv blˈoʊ',
            chunks: const [
              PhonicsChunk(
                id: 12,
                entryId: 12,
                chunkOrder: 0,
                written: 'bl',
                display: 'bl',
                ipa: 'bl',
                isTricky: false,
              ),
              PhonicsChunk(
                id: 13,
                entryId: 12,
                chunkOrder: 1,
                written: 'ew',
                display: 'ew',
                ipa: 'ˈuː',
                isTricky: false,
              ),
            ],
          ),
          // Duplicate homophone with different casing to verify deduplication.
          WordEntry(
            id: 13,
            word: 'Blew',
            heteronymLabel: 'variant',
            fullIpa: 'blˈuː',
            simpleMeaning: 'Duplicate entry for blew.',
            meaningIpa: 'dˈuːplɪkət',
            chunks: const [],
          ),
        ],
      });
    }

    test('homophonesProvider excludes current word and deduplicates matches',
        () async {
      final repo = buildHomophoneRepo();
      final container = ProviderContainer(
        overrides: [
          wordsRepositoryProvider.overrideWith(
            () => _TestWordsRepositoryNotifier(repo),
          ),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(
        homophonesProvider((word: 'blue', fullIpa: 'blˈuː')).future,
      );

      expect(result.map((e) => e.word).toList(), ['blew']);
    });

    testWidgets('shows homophones strip when other words share fullIpa',
        (tester) async {
      final repo = buildHomophoneRepo();
      await tester.pumpWidget(
        buildHomophonesHarness(repository: repo, word: 'blue'),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('homophones_strip')), findsOneWidget);
      expect(find.text('SOUNDS LIKE'), findsOneWidget);
      expect(find.byKey(const ValueKey('homophone_chip_blew')), findsOneWidget);
      expect(find.byKey(const ValueKey('homophone_chip_blue')), findsNothing);
      expect(find.byKey(const ValueKey('homophone_chip_Blue')), findsNothing);
      expect(find.byKey(const ValueKey('homophone_chip_Blew')), findsNothing);
    });

    testWidgets('tapping a homophone chip triggers onNavigateToWord',
        (tester) async {
      String? navigatedWord;
      final repo = buildHomophoneRepo();
      await tester.pumpWidget(
        buildHomophonesHarness(
          repository: repo,
          word: 'blue',
          onNavigateToWord: (w) => navigatedWord = w,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('homophone_chip_blew')));
      await tester.pump();

      expect(navigatedWord, 'blew');
    });

    testWidgets('hides homophones strip when no other words share fullIpa',
        (tester) async {
      final repo = buildHomophoneRepo();
      await tester.pumpWidget(
        buildHomophonesHarness(repository: repo, word: 'receipt'),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('homophones_strip')), findsNothing);
      expect(find.text('SOUNDS LIKE'), findsNothing);
    });
  });

  group('Interstitial ad tracking on WordBreakdownScreen', () {
    testWidgets(
        'notifies InterstitialAdService once on open unless skipInterstitial is true',
        (tester) async {
      final userDatabase = _InMemoryUserDatabase();
      final repo = _InMemoryWordsRepository(_buildTestEntries());
      final spy = _SpyInterstitialAdService();
      addTearDown(spy.dispose);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('normal_open'),
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _TestWordsRepositoryNotifier(repo),
            ),
            userDatabaseProvider.overrideWith(
              () => _TestUserDatabaseNotifier(userDatabase),
            ),
            piperTtsServiceProvider.overrideWith(
              _NoOpPiperTtsServiceNotifier.new,
            ),
            interstitialAdServiceProvider.overrideWithValue(spy),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WordBreakdownScreen(word: 'receipt'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(spy.openedWords, ['receipt']);

      spy.openedWords.clear();
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('skipped_open'),
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _TestWordsRepositoryNotifier(repo),
            ),
            userDatabaseProvider.overrideWith(
              () => _TestUserDatabaseNotifier(userDatabase),
            ),
            piperTtsServiceProvider.overrideWith(
              _NoOpPiperTtsServiceNotifier.new,
            ),
            interstitialAdServiceProvider.overrideWithValue(spy),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WordBreakdownScreen(
              word: 'receipt',
              skipInterstitial: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(spy.openedWords, isEmpty);
    });
  });
}

class _SpyInterstitialAdService extends InterstitialAdService {
  _SpyInterstitialAdService() : super(isSupported: false);

  final List<String> openedWords = [];

  @override
  Future<bool> onWordOpened(String word) async {
    openedWords.add(word);
    return false;
  }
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
