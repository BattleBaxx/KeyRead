import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/preferences/reading_preferences_provider.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/core/theme/theme_mode_provider.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/bookmarks/bookmarks_screen.dart';
import 'package:keyread/main.dart';
import 'package:material_ui/material_ui.dart';

/// Stub [UserDatabase] used in widget tests — all operations are no-ops so
/// the real sqflite driver is never touched.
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

class _DarkThemeModeNotifier extends ThemeModeNotifier {
  @override
  Future<ThemeMode> build() async => ThemeMode.dark;
}

class _ExtraLargeReadingPreferencesNotifier extends ReadingPreferencesNotifier {
  @override
  Future<ReadingPreferences> build() async => const ReadingPreferences(
        textScale: ReadingTextScale.extraLarge,
        extraLetterSpacing: true,
      );
}

void main() {
  testWidgets('KeyReadApp shell renders Home & Bookmarks screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDatabaseProvider.overrideWith(_StubUserDatabaseNotifier.new),
          streakProvider.overrideWith((ref) async => 0),
          wordSummariesProvider.overrideWith((ref, filter) async {
            return [
              buildWordSummary(
                'receipt',
                [
                  WordEntry(
                    id: 1,
                    word: 'receipt',
                    heteronymLabel: null,
                    fullIpa: 'ɹᵻsˈiːt',
                    simpleMeaning: 'A paper showing what you paid.',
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
                      ),
                    ],
                  ),
                ],
                isSaved: true,
              ),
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

    expect(find.text('KeyRead'), findsOneWidget);
    expect(find.text('receipt'), findsOneWidget);
    expect(find.text('re · ceipt'), findsOneWidget);
  });

  testWidgets('KeyReadApp displays initialization error details and retries (CR-18)',
      (WidgetTester tester) async {
    var attempts = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appInitializationProvider.overrideWith((ref) async {
            attempts++;
            throw StateError('Simulated disk full error');
          }),
        ],
        child: const KeyReadApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not initialize offline data'), findsOneWidget);
    expect(find.byKey(const Key('init_error_details')), findsOneWidget);
    expect(find.textContaining('Simulated disk full error'), findsOneWidget);
    expect(attempts, 1);

    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });

  testWidgets('KeyReadApp applies AppTheme.dark when themeModeProvider is dark',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeModeProvider.overrideWith(_DarkThemeModeNotifier.new),
          appInitializationProvider.overrideWith((ref) async {
            throw StateError('Trigger shell screen');
          }),
        ],
        child: const KeyReadApp(),
      ),
    );
    await tester.pumpAndSettle();

    final scaffoldContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffoldContext).brightness, Brightness.dark);
    expect(scaffoldContext.palette.surface, AppPalette.dark.surface);
  });

  testWidgets(
      'KeyReadApp scales MediaQuery textScaler when ReadingTextScale.extraLarge is set',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readingPreferencesProvider
              .overrideWith(_ExtraLargeReadingPreferencesNotifier.new),
          appInitializationProvider.overrideWith((ref) async {
            throw StateError('Trigger shell screen');
          }),
        ],
        child: const KeyReadApp(),
      ),
    );
    await tester.pumpAndSettle();

    final scaffoldContext = tester.element(find.byType(Scaffold));
    expect(
      MediaQuery.textScalerOf(scaffoldContext).scale(1.0),
      closeTo(ReadingTextScale.extraLarge.factor, 0.001),
    );
    expect(DefaultTextStyle.of(scaffoldContext).style.letterSpacing, 0.8);
  });
}
