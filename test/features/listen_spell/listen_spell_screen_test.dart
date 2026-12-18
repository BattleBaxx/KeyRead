import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_config.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/listen_spell/listen_spell_screen.dart';
import 'package:keyread/features/word_breakdown/widgets/phonics_tile.dart';
import 'package:material_ui/material_ui.dart';

class _FakeWordsRepository implements WordsRepository {
  _FakeWordsRepository({
    this.trickyWords = const [],
    this.filteredWords = const [],
    this.shouldThrow = false,
  });

  final List<WordEntry> trickyWords;
  final List<WordEntry> filteredWords;
  final bool shouldThrow;

  @override
  Future<List<WordEntry>> getRandomTrickyWords(int count) async {
    if (shouldThrow) throw StateError('Database error');
    return trickyWords.take(count).toList();
  }

  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async {
    if (shouldThrow) throw StateError('Database error');
    return filteredWords.take(count).toList();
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
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async =>
      const {};

  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => const [];

  @override
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async =>
      const [];

  @override
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async =>
      const [];

  @override
  Future<int> getFilteredWordCount() async => filteredWords.length;

  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;

  @override
  Future<WordEntry?> getWordById(int id) async => null;

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async =>
      const [];
}

class _FakeUserDatabase extends UserDatabase {
  final List<({String word, bool gotIt})> recorded = [];

  @override
  Future<void> recordPracticeResult(
    String word, {
    required bool gotIt,
    DateTime? now,
  }) async {
    recorded.add((word: word, gotIt: gotIt));
  }
}

class _FakeWordsRepositoryNotifier extends WordsRepositoryNotifier {
  _FakeWordsRepositoryNotifier(this._repo);

  final WordsRepository _repo;

  @override
  Future<WordsRepository> build() async => _repo;
}

class _FakeUserDatabaseNotifier extends UserDatabaseNotifier {
  _FakeUserDatabaseNotifier(this._db);

  final UserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
}

class _FakeTtsNotifier extends PiperTtsServiceNotifier {
  _FakeTtsNotifier(this._service);

  final PiperTtsService _service;

  @override
  Future<PiperTtsService> build() async {
    ref.onDispose(_service.dispose);
    return _service;
  }
}

class _FailingTtsNotifier extends PiperTtsServiceNotifier {
  @override
  Future<PiperTtsService> build() async {
    throw StateError('TTS unavailable');
  }
}

const _testConfig = PiperModelConfig(
  sampleRate: 22050,
  noiseScale: 0.667,
  lengthScale: 1.0,
  noiseW: 0.8,
  phonemeIdMap: {'^': [1], '_': [0], r'$': [2]},
);

PiperTtsService _createFakeTts(List<({String ipa, bool slow})> calls) {
  return PiperTtsService.forTesting(
    config: _testConfig,
    pcmSetup: ({required int sampleRate, required int channelCount}) async {},
    pcmFeed: (_) async {},
    pcmRelease: () async {},
    synthesizer: (ipa, {required bool slow}) async {
      calls.add((ipa: ipa, slow: slow));
      return Float32List(0);
    },
  );
}

final _sampleWords = [
  WordEntry(
    id: 1,
    word: 'receipt',
    heteronymLabel: null,
    fullIpa: 'ɹᵻsˈiːt',
    simpleMeaning: 'Proof of payment.',
    meaningIpa: 'pɹuːf',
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
        tip: 'The p is silent.',
      ),
    ],
  ),
  WordEntry(
    id: 2,
    word: 'island',
    heteronymLabel: null,
    fullIpa: 'ˈaɪlənd',
    simpleMeaning: 'Land surrounded by water.',
    meaningIpa: 'lænd',
    chunks: const [
      PhonicsChunk(
        id: 3,
        entryId: 2,
        chunkOrder: 0,
        written: 'is',
        display: 'i[s]',
        ipa: 'aɪ',
        isTricky: true,
        tip: 'S is silent.',
      ),
      PhonicsChunk(
        id: 4,
        entryId: 2,
        chunkOrder: 1,
        written: 'land',
        display: 'land',
        ipa: 'lənd',
        isTricky: false,
      ),
    ],
  ),
];

Widget _wrap({
  required WordsRepository repo,
  UserDatabase? userDb,
  PiperTtsService? tts,
  bool failTts = false,
}) {
  return ProviderScope(
    overrides: [
      wordsRepositoryProvider.overrideWith(
        () => _FakeWordsRepositoryNotifier(repo),
      ),
      userDatabaseProvider.overrideWith(
        () => _FakeUserDatabaseNotifier(userDb ?? _FakeUserDatabase()),
      ),
      if (failTts)
        piperTtsServiceProvider.overrideWith(_FailingTtsNotifier.new)
      else if (tts != null)
        piperTtsServiceProvider.overrideWith(() => _FakeTtsNotifier(tts)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const ListenSpellScreen(),
    ),
  );
}

void main() {
  group('ListenSpellScreen', () {
    testWidgets('loads tricky words, auto-plays at 1.0x, and supports play, slow, and hint',
        (tester) async {
      final ttsCalls = <({String ipa, bool slow})>[];
      final tts = _createFakeTts(ttsCalls);

      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(trickyWords: _sampleWords),
          tts: tts,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Listen & Spell'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);

      // Spelling and meaning are hidden before submission.
      expect(find.text('receipt'), findsNothing);
      expect(find.text('Proof of payment.'), findsNothing);
      expect(find.byType(PhonicsTile), findsNothing);

      // Auto-played once at default 1.0x (slow: false).
      expect(ttsCalls, [(ipa: 'ɹᵻsˈiːt', slow: false)]);

      // Tap Listen button -> replays at 1.0x (served from PCM cache, no new synthesis).
      await tester.tap(find.byKey(const Key('listen_spell_play')));
      await tester.pump();
      expect(tts.activeId, 'listen_spell_1');

      // Tap 0.75x Slow button -> synthesizes with slow: true.
      await tester.tap(find.byKey(const Key('listen_spell_play_slow')));
      await tester.pump();
      expect(ttsCalls, [
        (ipa: 'ɹᵻsˈiːt', slow: false),
        (ipa: 'ɹᵻsˈiːt', slow: true),
      ]);

      // Tap Hint button -> shows progressive hint strip.
      expect(find.byKey(const Key('listen_spell_hint_text')), findsNothing);
      await tester.tap(find.byKey(const Key('listen_spell_hint')));
      await tester.pump();
      expect(find.byKey(const Key('listen_spell_hint_text')), findsOneWidget);
      expect(
        find.text('r _ _ _ _ _ _ • 2 parts • The p is silent.'),
        findsOneWidget,
      );

      // Drain delayed playback-clear timer from PiperTtsService and dispose timer.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('falls back to random filtered words when tricky list is empty',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(
            trickyWords: const [],
            filteredWords: [_sampleWords.last],
          ),
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 / 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('listen_spell_hint')));
      await tester.pump();
      expect(
        find.text('i _ _ _ _ _ • 2 parts • S is silent.'),
        findsOneWidget,
      );
    });

    testWidgets('correct answer shows emerald feedback, read-only tiles, meaning, and records SRS',
        (tester) async {
      final userDb = _FakeUserDatabase();

      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(trickyWords: _sampleWords),
          userDb: userDb,
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('listen_spell_input')),
        '  ReCeIpT ',
      );
      await tester.tap(find.byKey(const Key('listen_spell_check')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('listen_spell_feedback')), findsOneWidget);
      expect(find.text('Correct!'), findsOneWidget);
      expect(find.text('Proof of payment.'), findsOneWidget);

      final tiles = tester.widgetList<PhonicsTile>(find.byType(PhonicsTile));
      expect(tiles, hasLength(2));
      for (final tile in tiles) {
        expect(tile.onTap, isNull);
      }

      // Input is disabled after submission.
      final input =
          tester.widget<TextField>(find.byKey(const Key('listen_spell_input')));
      expect(input.enabled, isFalse);

      // SRS mastery recorded.
      expect(userDb.recorded, [(word: 'receipt', gotIt: true)]);

      // Next button shown.
      expect(find.byKey(const Key('listen_spell_next')), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('incorrect answer reveals correct spelling and records miss in SRS',
        (tester) async {
      final userDb = _FakeUserDatabase();

      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(trickyWords: _sampleWords),
          userDb: userDb,
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('listen_spell_input')),
        'reciept',
      );
      await tester.tap(find.byKey(const Key('listen_spell_check')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('listen_spell_feedback')), findsOneWidget);
      expect(find.text('Correct spelling: receipt'), findsOneWidget);
      expect(find.text('Proof of payment.'), findsOneWidget);
      expect(userDb.recorded, [(word: 'receipt', gotIt: false)]);
    });

    testWidgets('completes full session and displays summary screen',
        (tester) async {
      final userDb = _FakeUserDatabase();

      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(trickyWords: _sampleWords),
          userDb: userDb,
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      // Card 1: correct
      await tester.enterText(
        find.byKey(const Key('listen_spell_input')),
        'receipt',
      );
      await tester.tap(find.byKey(const Key('listen_spell_check')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('listen_spell_next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listen_spell_next')));
      await tester.pumpAndSettle();

      // Card 2: incorrect -> last card button says 'See Results'
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.byKey(const Key('listen_spell_hint_text')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('listen_spell_input')),
        'iland',
      );
      await tester.tap(find.byKey(const Key('listen_spell_check')));
      await tester.pumpAndSettle();
      expect(find.text('See Results'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('listen_spell_next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listen_spell_next')));
      await tester.pumpAndSettle();

      // Summary screen
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('words spelled correctly'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.byKey(const Key('listen_spell_done')), findsOneWidget);

      expect(userDb.recorded, [
        (word: 'receipt', gotIt: true),
        (word: 'island', gotIt: false),
      ]);
    });

    testWidgets('shows empty state when both tricky and fallback queries are empty',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(),
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No words available'), findsOneWidget);
      expect(find.byKey(const Key('listen_spell_done')), findsOneWidget);
    });

    testWidgets('shows error state when loading quiz words fails',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          repo: _FakeWordsRepository(shouldThrow: true),
          failTts: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load quiz words'), findsOneWidget);
      expect(find.text('Please try again later.'), findsOneWidget);
      expect(find.byKey(const Key('listen_spell_done')), findsOneWidget);
    });
  });
}
