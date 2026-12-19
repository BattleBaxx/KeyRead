import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/progress/progress_provider.dart';
import 'package:keyread/features/shell/app_shell.dart';
import 'package:material_ui/material_ui.dart';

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

void main() {
  const testStats = ProgressStats(
    wordsExplored: 15,
    wordsSaved: 4,
    currentStreak: 3,
    totalActiveDays: 9,
    weekActivity: [true, true, true, false, false, false, false],
    wordsMastered: 2,
    bestStreak: 5,
  );

  Widget buildApp({
    ThemeData? theme,
    Future<ProgressStats> Function(Ref ref)? statsBuilder,
  }) {
    return ProviderScope(
      overrides: [
        userDatabaseProvider.overrideWith(_StubUserDatabaseNotifier.new),
        streakProvider.overrideWith((_) async => 3),
        wotdProvider.overrideWith((_) async => null),
        wordSummariesProvider.overrideWith((_, _) async => const []),
        progressStatsProvider.overrideWith(
          statsBuilder ?? (_) async => testStats,
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: const AppShell(),
      ),
    );
  }

  group('AppShell', () {
    testWidgets(
        'defaults to Home without redundant progress button or tools strip',
        (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nav_home')), findsOneWidget);
      expect(find.byKey(const Key('nav_learn')), findsOneWidget);
      expect(find.byKey(const Key('nav_progress')), findsOneWidget);

      expect(find.text('KeyRead'), findsOneWidget);
      expect(find.byKey(const Key('progress_button')), findsNothing);
      expect(find.byKey(const Key('home_tools_strip')), findsNothing);
    });

    testWidgets('switching to Learn tab shows all five learning tool cards',
        (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_learn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('learn_card_practice')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_listen_spell')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_patterns')), findsOneWidget);
      expect(find.byKey(const Key('learn_card_tricky_pairs')), findsOneWidget);
      expect(
        find.byKey(const Key('learn_card_phrase_reader')),
        findsOneWidget,
      );
    });

    testWidgets(
        'switching to Progress tab hides back button and refreshes on revisit',
        (tester) async {
      var loadCount = 0;
      await tester.pumpWidget(
        buildApp(
          statsBuilder: (_) async {
            loadCount++;
            return testStats;
          },
        ),
      );
      await tester.pumpAndSettle();
      // ProgressScreen is not mounted until the Progress tab is selected.
      expect(loadCount, 0);

      await tester.tap(find.byKey(const Key('nav_progress')));
      await tester.pumpAndSettle();

      expect(loadCount, 1);
      expect(find.text('Words Explored'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byKey(const Key('progress_settings_button')), findsOneWidget);

      // Navigate away and back — autoDispose reloads fresh stats.
      await tester.tap(find.byKey(const Key('nav_home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nav_progress')));
      await tester.pumpAndSettle();

      expect(loadCount, 2);
    });

    testWidgets('renders cleanly in dark mode on 412x915 viewport',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp(theme: AppTheme.dark));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('nav_learn')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('nav_progress')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
