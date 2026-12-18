import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/onboarding/onboarding_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubUserDatabase extends UserDatabase {
  @override
  Future<void> recordAppOpen() async {}

  @override
  Future<Set<String>> getAllActivityDates() async => {};

  @override
  Future<List<String>> getBookmarks() async => [];

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async => [];

  @override
  Future<bool> toggleBookmark(String word) async => false;

  @override
  Future<void> recordHistory(String word) async {}
}

class _StubUserDatabaseNotifier extends UserDatabaseNotifier {
  @override
  Future<UserDatabase> build() async => _StubUserDatabase();
}

class _StubWordsRepository implements WordsRepository {
  static final _receipt = WordEntry(
    id: 1,
    word: 'receipt',
    heteronymLabel: null,
    fullIpa: 'ɹᵻsˈiːt',
    simpleMeaning: 'A paper or message showing what you paid for.',
    meaningIpa: 'ɐ pˈeɪpɚ',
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
      ),
    ],
  );

  @override
  Future<List<WordEntry>> getWord(String word) async =>
      word.trim().toLowerCase() == 'receipt' ? [_receipt] : const [];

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
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async =>
      const [];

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

class _StubWordsRepositoryNotifier extends WordsRepositoryNotifier {
  @override
  Future<WordsRepository> build() async => _StubWordsRepository();
}

class _NoOpPiperTtsServiceNotifier extends PiperTtsServiceNotifier {
  @override
  Future<PiperTtsService> build() async {
    throw UnsupportedError('TTS disabled in widget unit tests');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp({bool isReplay = false}) {
    return ProviderScope(
      overrides: [
        userDatabaseProvider.overrideWith(_StubUserDatabaseNotifier.new),
        wordsRepositoryProvider.overrideWith(_StubWordsRepositoryNotifier.new),
        piperTtsServiceProvider.overrideWith(_NoOpPiperTtsServiceNotifier.new),
        streakProvider.overrideWith((ref) async => 0),
        wotdProvider.overrideWith((ref) async => null),
        wordSummariesProvider.overrideWith((ref, filter) async => const []),
      ],
      child: MaterialApp(
        home: OnboardingScreen(isReplay: isReplay),
      ),
    );
  }

  testWidgets('renders first page with welcome text and skip button',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to KeyRead'), findsOneWidget);
    expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // 4 dots visible
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(Key('dot_$i')), findsOneWidget);
    }
  });

  testWidgets('Next button advances to page 2', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_action')));
    await tester.pumpAndSettle();

    expect(find.text('See how words break down'), findsOneWidget);
  });

  testWidgets('page 4 shows Get Started button', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Advance through 3 pages
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('onboarding_action')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Ready? Try your first word'), findsOneWidget);
  });

  testWidgets('Skip sets onboarding_completed flag', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_completed'), isTrue);
  });

  testWidgets('Get Started sets onboarding_completed flag', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Advance to page 4
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('onboarding_action')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('onboarding_action')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_completed'), isTrue);
  });

  testWidgets('replay mode pops on finish instead of push replacement',
      (tester) async {
    var popped = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const OnboardingScreen(isReplay: true),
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

    // Open the onboarding screen in replay mode
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to KeyRead'), findsOneWidget);

    // Skip it
    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();

    // Should have popped back
    expect(popped, isTrue);
    expect(find.text('Open'), findsOneWidget);
  });
}
