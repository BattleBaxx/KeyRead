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
import 'package:keyread/features/learn/learn_screen.dart';
import 'package:keyread/features/listen_spell/listen_spell_screen.dart';
import 'package:keyread/features/patterns/patterns_screen.dart';
import 'package:keyread/features/phrase_reader/phrase_reader_screen.dart';
import 'package:keyread/features/practice/practice_screen.dart';
import 'package:keyread/features/tricky_pairs/tricky_pairs_screen.dart';
import 'package:material_ui/material_ui.dart';

class _StubWordsRepository implements WordsRepository {
  static final _sample = WordEntry(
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
        tip: 'P is silent.',
      ),
    ],
  );

  @override
  Future<List<WordEntry>> getWord(String word) async => [_sample];

  @override
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async =>
      const {};

  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => const [];

  @override
  Future<int> getFilteredWordCount() async => 1;

  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => _sample;

  @override
  Future<WordEntry?> getWordById(int id) async => _sample;

  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async => [_sample];

  @override
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      [_sample];

  @override
  Future<List<WordEntry>> getRandomTrickyWords(int count) async => [_sample];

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

class _StubWordsRepositoryNotifier extends WordsRepositoryNotifier {
  @override
  Future<WordsRepository> build() async => _StubWordsRepository();
}

class _StubUserDatabase extends UserDatabase {
  @override
  Future<List<String>> getBookmarks() async => const [];

  @override
  Future<List<String>> getDueReviewWords({
    int limit = 10,
    DateTime? now,
  }) async =>
      const [];

  @override
  Future<void> recordPracticeResult(
    String word, {
    required bool gotIt,
    DateTime? now,
  }) async {}
}

class _StubUserDatabaseNotifier extends UserDatabaseNotifier {
  @override
  Future<UserDatabase> build() async => _StubUserDatabase();
}

class _StubPiperTtsNotifier extends PiperTtsServiceNotifier {
  _StubPiperTtsNotifier(this._service);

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

void main() {
  group('LearnScreen', () {
    Widget buildApp({Key? scopeKey, ThemeData? theme}) {
      final tts = PiperTtsService.forTesting(
        config: _testPiperConfig(),
        pcmSetup: ({required sampleRate, required channelCount}) async {},
        pcmFeed: (_) async {},
        pcmRelease: () async {},
        synthesizer: (ipa, {required slow}) async => Float32List(10),
      );
      addTearDown(tts.dispose);

      return ProviderScope(
        key: scopeKey,
        overrides: [
          wordsRepositoryProvider
              .overrideWith(_StubWordsRepositoryNotifier.new),
          userDatabaseProvider.overrideWith(_StubUserDatabaseNotifier.new),
          piperTtsServiceProvider.overrideWith(() => _StubPiperTtsNotifier(tts)),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          home: const LearnScreen(),
        ),
      );
    }

    testWidgets('renders all five learning tool cards with titles and hints',
        (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Learn'), findsOneWidget);
      expect(find.byKey(const Key('learn_card_practice')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_listen_spell')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_patterns')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_tricky_pairs')), findsOneWidget);
      expect(
        find.byKey(const Key('learn_card_phrase_reader')),
        findsOneWidget,
      );

      expect(find.text('Practice'), findsOneWidget);
      expect(
        find.text('Flashcards for saved, due, and tricky words'),
        findsOneWidget,
      );
      expect(find.text('Listen & Spell'), findsOneWidget);
      expect(
        find.text('Hear a word and type its spelling'),
        findsOneWidget,
      );
      expect(find.text('Patterns'), findsOneWidget);
      expect(
        find.text('Silent letters and tricky spelling rules'),
        findsOneWidget,
      );
      expect(find.text('Tricky Pairs'), findsOneWidget);
      expect(find.text('Words that look or sound alike'), findsOneWidget);
      expect(find.text('Read Phrase'), findsOneWidget);
      expect(
        find.text('Paste any sentence and tap words to hear them'),
        findsOneWidget,
      );
    });

    testWidgets('all five cards fit visibly on a 412x915 portrait viewport',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final key in const [
        Key('learn_card_practice'),
        Key('learn_card_listen_spell'),
        Key('learn_card_patterns'),
        Key('learn_card_tricky_pairs'),
        Key('learn_card_phrase_reader'),
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(915));
      }
    });

    testWidgets(
        'does not overflow on compact 360x460 viewport with 1.30x text scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 460);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final tts = PiperTtsService.forTesting(
        config: _testPiperConfig(),
        pcmSetup: ({required sampleRate, required channelCount}) async {},
        pcmFeed: (_) async {},
        pcmRelease: () async {},
        synthesizer: (ipa, {required slow}) async => Float32List(10),
      );
      addTearDown(tts.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider
                .overrideWith(_StubWordsRepositoryNotifier.new),
            userDatabaseProvider.overrideWith(_StubUserDatabaseNotifier.new),
            piperTtsServiceProvider
                .overrideWith(() => _StubPiperTtsNotifier(tts)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.30),
              ),
              child: child!,
            ),
            home: const LearnScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders cleanly in dark mode', (tester) async {
      await tester.pumpWidget(buildApp(theme: AppTheme.dark));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final scaffoldContext = tester.element(find.byType(Scaffold));
      expect(scaffoldContext.palette.surface, AppPalette.dark.surface);
    });

    testWidgets('each card navigates to its target screen', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cases = <(Key, Type)>[
        (const Key('learn_card_practice'), PracticeScreen),
        (const Key('learn_card_listen_spell'), ListenSpellScreen),
        (const Key('learn_card_patterns'), PatternsScreen),
        (const Key('learn_card_tricky_pairs'), TrickyPairsScreen),
        (const Key('learn_card_phrase_reader'), PhraseReaderScreen),
      ];

      for (final (cardKey, targetType) in cases) {
        await tester.pumpWidget(buildApp(scopeKey: ValueKey(cardKey)));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(cardKey));
        await tester.pumpAndSettle();

        expect(find.byType(targetType), findsOneWidget);
      }
    });
  });
}
