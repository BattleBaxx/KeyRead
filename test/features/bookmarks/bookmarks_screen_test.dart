import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_config.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/core/widget/home_widget_service.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/bookmarks/bookmarks_screen.dart';
import 'package:keyread/features/word_breakdown/widgets/phonics_tile.dart';
import 'package:material_ui/material_ui.dart';

class _StubUserDatabase extends UserDatabase {
  _StubUserDatabase({this.recentHistory = const []});

  final List<String> recentHistory;
  int recordAppOpenCalls = 0;

  @override
  Future<void> recordAppOpen() async {
    recordAppOpenCalls++;
  }

  @override
  Future<Set<String>> getAllActivityDates() async => {};

  @override
  Future<List<String>> getBookmarks() async => [];

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async =>
      recentHistory.take(limit).toList();

  @override
  Future<bool> toggleBookmark(String word) async => false;

  @override
  Future<void> recordHistory(String word) async {}
}

class _StubUserDatabaseNotifier extends UserDatabaseNotifier {
  _StubUserDatabaseNotifier(this._db);

  final UserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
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

final _wotdEntry = WordEntry(
  id: 10,
  word: 'castle',
  heteronymLabel: null,
  fullIpa: 'kˈæsəl',
  simpleMeaning: 'A large strong building with thick walls.',
  meaningIpa: 'ɐ lˈɑːɹdʒ stɹˈɔːŋ bˈɪldɪŋ',
  chunks: [
    PhonicsChunk(
      id: 10,
      entryId: 10,
      chunkOrder: 0,
      written: 'cas',
      display: 'cas',
      ipa: 'kˈæs',
      isTricky: false,
    ),
    PhonicsChunk(
      id: 11,
      entryId: 10,
      chunkOrder: 1,
      written: 'tle',
      display: '[t]le',
      ipa: 'əl',
      isTricky: true,
      tip: 'T is silent here.',
    ),
  ],
);

void main() {
  group('BookmarksScreen', () {
    testWidgets('switches between Recent and Saved tabs and renders empty state',
        (tester) async {
      final db = _StubUserDatabase();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 3),
            wotdProvider.overrideWith((ref) async => null),
            wordSummariesProvider.overrideWith((ref, filter) async {
              if (filter == WordListFilter.saved) return const [];
              return [
                buildWordSummary('castle', [_wotdEntry], isSaved: false),
              ];
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Recent tab shows word and streak badge semantics.
      expect(find.text('castle'), findsOneWidget);
      expect(find.bySemanticsLabel('3 day streak'), findsOneWidget);
      expect(find.bySemanticsLabel('Recent words'), findsOneWidget);
      expect(find.bySemanticsLabel('Saved words'), findsOneWidget);
      expect(find.byKey(const Key('home_tools_strip')), findsNothing);

      // Switch to Saved tab -> shows saved empty state.
      await tester.tap(find.byKey(const Key('tab_saved')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('bookmarks_empty_state')), findsOneWidget);
      expect(find.text('No saved words yet'), findsOneWidget);
    });

    testWidgets(
        'tapping a read-only PhonicsTile on WotdCard opens the word (CR-14)',
        (tester) async {
      String? openedWord;
      final db = _StubUserDatabase();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 0),
            wotdProvider.overrideWith((ref) async => _wotdEntry),
            wordSummariesProvider.overrideWith((ref, filter) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: BookmarksScreen(
              onWordSelected: (word) => openedWord = word,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('wotd_card')), findsOneWidget);
      // Tap directly on the PhonicsTile inside WotdCard — tap must propagate.
      await tester.tap(find.byType(PhonicsTile).first);
      await tester.pumpAndSettle();

      expect(openedWord, 'castle');
    });

    testWidgets('handles WOTD TTS error gracefully without throwing (CR-12)',
        (tester) async {
      final db = _StubUserDatabase();
      final failingTts = PiperTtsService.forTesting(
        config: _testPiperConfig(),
        pcmSetup: ({required sampleRate, required channelCount}) async {
          throw StateError('Audio device unavailable');
        },
        pcmFeed: (_) async {},
        pcmRelease: () async {},
        synthesizer: (ipa, {required slow}) async => Float32List(10),
      );
      addTearDown(failingTts.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 0),
            wotdProvider.overrideWith((ref) async => _wotdEntry),
            wordSummariesProvider.overrideWith((ref, filter) async => const []),
            piperTtsServiceProvider.overrideWith(
              () => _StubPiperTtsNotifier(failingTts),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('wotd_play_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('invalidates WOTD and refreshes streak on app resume (CR-11)',
        (tester) async {
      final db = _StubUserDatabase();
      var wotdLoads = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 1),
            wotdProvider.overrideWith((ref) async {
              wotdLoads++;
              return _wotdEntry;
            }),
            wordSummariesProvider.overrideWith((ref, filter) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(wotdLoads, 1);
      expect(db.recordAppOpenCalls, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(wotdLoads, 2);
      expect(db.recordAppOpenCalls, 2);
    });

    testWidgets('syncs WOTD and streak to home widget service when loaded',
        (tester) async {
      final db = _StubUserDatabase();
      final recordedCalls = <Map<String, Object>>[];
      final fakeWidgetService = _FakeHomeWidgetService(recordedCalls);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 4),
            wotdProvider.overrideWith((ref) async => _wotdEntry),
            wordSummariesProvider.overrideWith((ref, filter) async => const []),
            homeWidgetServiceProvider.overrideWithValue(fakeWidgetService),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(recordedCalls, isNotEmpty);
      expect(recordedCalls.last, {
        'word': 'castle',
        'chunks': 'cas · tle',
        'meaning': _wotdEntry.simpleMeaning,
        'streak': 4,
      });
    });

    testWidgets(
        'does not overflow with soft keyboard open and recent suggestions shown',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 380);
      addTearDown(tester.view.reset);

      final db = _StubUserDatabase(
        recentHistory: const [
          'antagonist',
          'tap',
          'receipt',
          'pharmacy',
          'pseudonym',
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 1),
            wotdProvider.overrideWith((ref) async => _wotdEntry),
            wordSummariesProvider.overrideWith((ref, filter) async {
              return [
                buildWordSummary('castle', [_wotdEntry], isSaved: false),
              ];
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('word_search_input')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('prefix_suggestions_list')), findsOneWidget);
    });

    testWidgets(
        'does not overflow with soft keyboard, 1.30x text scale, and empty list',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 380);
      addTearDown(tester.view.reset);

      final db = _StubUserDatabase();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(db),
            ),
            streakProvider.overrideWith((ref) async => 1),
            wotdProvider.overrideWith((ref) async => _wotdEntry),
            wordSummariesProvider.overrideWith((ref, filter) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.30),
              ),
              child: child!,
            ),
            home: const BookmarksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

class _FakeHomeWidgetService extends HomeWidgetService {
  _FakeHomeWidgetService(this._calls);

  final List<Map<String, Object>> _calls;

  @override
  Future<void> updateWotdWidget({
    required String word,
    required String chunks,
    required String meaning,
    required int streak,
  }) async {
    _calls.add({
      'word': word,
      'chunks': chunks,
      'meaning': meaning,
      'streak': streak,
    });
  }
}
