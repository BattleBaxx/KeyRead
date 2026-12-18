import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_config.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/tricky_pairs/tricky_pairs_screen.dart';
import 'package:material_ui/material_ui.dart';

class _FakePairsWordsRepository implements WordsRepository {
  _FakePairsWordsRepository({
    this.heteronyms = const [],
    this.homophones = const [],
  });

  final List<List<WordEntry>> heteronyms;
  final List<List<WordEntry>> homophones;

  @override
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async =>
      heteronyms.take(limit).toList();

  @override
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async =>
      homophones.take(limit).toList();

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

final _heteronymSample = [
  [
    WordEntry(
      id: 1,
      word: 'read',
      heteronymLabel: 'present tense',
      fullIpa: 'ɹˈiːd',
      simpleMeaning: 'To look at written words.',
      meaningIpa: 'tə lʊk',
      chunks: const [
        PhonicsChunk(
          id: 1,
          entryId: 1,
          chunkOrder: 0,
          written: 'r',
          display: 'r',
          ipa: 'ɹ',
          isTricky: false,
        ),
        PhonicsChunk(
          id: 2,
          entryId: 1,
          chunkOrder: 1,
          written: 'ead',
          display: 'ead',
          ipa: 'iːd',
          isTricky: false,
        ),
      ],
    ),
    WordEntry(
      id: 2,
      word: 'read',
      heteronymLabel: 'past tense',
      fullIpa: 'ɹˈɛd',
      simpleMeaning: 'Looked at written words before.',
      meaningIpa: 'lʊkt',
      chunks: const [
        PhonicsChunk(
          id: 3,
          entryId: 2,
          chunkOrder: 0,
          written: 'r',
          display: 'r',
          ipa: 'ɹ',
          isTricky: false,
        ),
        PhonicsChunk(
          id: 4,
          entryId: 2,
          chunkOrder: 1,
          written: 'ead',
          display: 'e[a]d',
          ipa: 'ɛd',
          isTricky: true,
        ),
      ],
    ),
  ],
];

final _homophoneSample = [
  [
    WordEntry(
      id: 10,
      word: 'blue',
      heteronymLabel: null,
      fullIpa: 'blˈuː',
      simpleMeaning: 'The color of a clear sky.',
      meaningIpa: 'kʌlɚ',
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
          ipa: 'uː',
          isTricky: false,
        ),
      ],
    ),
    WordEntry(
      id: 11,
      word: 'blew',
      heteronymLabel: null,
      fullIpa: 'blˈuː',
      simpleMeaning: 'Past tense of blow.',
      meaningIpa: 'pæst',
      chunks: const [
        PhonicsChunk(
          id: 12,
          entryId: 11,
          chunkOrder: 0,
          written: 'bl',
          display: 'bl',
          ipa: 'bl',
          isTricky: false,
        ),
        PhonicsChunk(
          id: 13,
          entryId: 11,
          chunkOrder: 1,
          written: 'ew',
          display: 'ew',
          ipa: 'uː',
          isTricky: false,
        ),
      ],
    ),
  ],
];

void main() {
  group('TrickyPairsScreen', () {
    testWidgets('renders heteronyms by default and switches to homophones tab',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePairsWordsRepository(
                  heteronyms: _heteronymSample,
                  homophones: _homophoneSample,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TrickyPairsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tricky Pairs'), findsOneWidget);
      expect(find.text('Same Spelling'), findsOneWidget);
      expect(find.text('Same Sound'), findsOneWidget);
      expect(find.text('read'), findsNWidgets(2));
      expect(find.text('present tense'), findsOneWidget);
      expect(find.text('past tense'), findsOneWidget);
      expect(find.text('r · ead'), findsNWidgets(2));

      await tester.tap(find.byKey(const Key('pairs_tab_homophones')));
      await tester.pumpAndSettle();

      expect(find.text('blue'), findsOneWidget);
      expect(find.text('blew'), findsOneWidget);
      expect(find.text('bl · ue'), findsOneWidget);
      expect(find.text('bl · ew'), findsOneWidget);
      expect(find.text('The color of a clear sky.'), findsOneWidget);
      expect(find.text('Past tense of blow.'), findsOneWidget);
    });

    testWidgets('tapping play invokes TTS at 1.0x speed (slow: false)',
        (tester) async {
      final calls = <({String ipa, bool slow})>[];
      final tts = PiperTtsService.forTesting(
        config: _testPiperConfig(),
        pcmSetup: ({required sampleRate, required channelCount}) async {},
        pcmFeed: (_) async {},
        pcmRelease: () async {},
        synthesizer: (ipa, {required slow}) async {
          calls.add((ipa: ipa, slow: slow));
          return Float32List(2205);
        },
      );
      addTearDown(tts.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(
                _FakePairsWordsRepository(
                  heteronyms: _heteronymSample,
                  homophones: _homophoneSample,
                ),
              ),
            ),
            piperTtsServiceProvider.overrideWith(
              () => _TestPiperTtsServiceNotifier(tts),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TrickyPairsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('pair_play_1')));
      await tester.pump();

      expect(calls, [(ipa: 'ɹˈiːd', slow: false)]);

      // Drain the scheduled playback-clear timer.
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('shows empty state when no pairs exist', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(_FakePairsWordsRepository()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TrickyPairsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No heteronym pairs found'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pairs_tab_homophones')));
      await tester.pumpAndSettle();

      expect(find.text('No homophone pairs found'), findsOneWidget);
    });

    testWidgets('back button pops the screen', (tester) async {
      var popped = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wordsRepositoryProvider.overrideWith(
              () => _FakeWordsRepositoryNotifier(_FakePairsWordsRepository()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TrickyPairsScreen(),
                        ),
                      )
                      .then((_) => popped = true);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Tricky Pairs'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(popped, isTrue);
      expect(find.text('Open'), findsOneWidget);
    });
  });
}
