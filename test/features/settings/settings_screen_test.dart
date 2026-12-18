import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/notifications/reminder_settings_provider.dart';
import 'package:keyread/core/theme/theme_mode_provider.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Stubs ────────────────────────────────────────────────────────────────────

class _TrackingUserDatabase extends UserDatabase {
  int clearHistoryCallCount = 0;
  int clearBookmarksCallCount = 0;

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
  @override
  Future<void> clearHistory() async => clearHistoryCallCount++;
  @override
  Future<void> clearBookmarks() async => clearBookmarksCallCount++;
}

class _TrackingUserDatabaseNotifier extends UserDatabaseNotifier {
  _TrackingUserDatabaseNotifier(this._db);
  final _TrackingUserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
}

class _StubReminderNotifier extends ReminderSettingsNotifier {
  _StubReminderNotifier({required bool initialEnabled})
      : _enabled = initialEnabled;
  bool _enabled;

  @override
  Future<ReminderSettings> build() async => ReminderSettings(
        enabled: _enabled,
        time: const TimeOfDay(hour: 9, minute: 0),
      );

  @override
  Future<bool> enable() async {
    _enabled = true;
    state = const AsyncData(
      ReminderSettings(enabled: true, time: TimeOfDay(hour: 9, minute: 0)),
    );
    return true;
  }

  @override
  Future<void> disable() async {
    _enabled = false;
    state = const AsyncData(
      ReminderSettings(enabled: false, time: TimeOfDay(hour: 9, minute: 0)),
    );
  }

  @override
  Future<void> setTime(TimeOfDay time) async {}
}

// ── Helper ───────────────────────────────────────────────────────────────────

Widget _buildSettingsScreen({
  required _TrackingUserDatabase db,
  required bool reminderEnabled,
}) {
  return ProviderScope(
    overrides: [
      userDatabaseProvider.overrideWith(
        () => _TrackingUserDatabaseNotifier(db),
      ),
      reminderSettingsProvider.overrideWith(
        () => _StubReminderNotifier(initialEnabled: reminderEnabled),
      ),
    ],
    child: const MaterialApp(home: SettingsScreen()),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  testWidgets('renders all three sections', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    expect(find.text('Daily reminder'), findsOneWidget);
    expect(find.text('Clear recent history'), findsOneWidget);
    expect(find.text('Clear bookmarks'), findsOneWidget);
    expect(find.text('Version'), findsOneWidget);
  });

  testWidgets('toggle on shows reminder time row', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder_time_row')), findsNothing);

    await tester.tap(find.byKey(const Key('reminder_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder_time_row')), findsOneWidget);
  });

  testWidgets('toggle off hides reminder time row', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: true));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder_time_row')), findsOneWidget);

    await tester.tap(find.byKey(const Key('reminder_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder_time_row')), findsNothing);
  });

  testWidgets('clear history shows confirmation dialog', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('clear_history_row')));
    await tester.pumpAndSettle();

    expect(find.text('Clear recent history?'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
  });

  testWidgets('confirming clear history calls clearHistory', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('clear_history_row')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(db.clearHistoryCallCount, 1);
  });

  testWidgets('confirming clear bookmarks calls clearBookmarks',
      (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('clear_bookmarks_row')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(db.clearBookmarksCallCount, 1);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('cancelling dialog does not call clearHistory', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
        _buildSettingsScreen(db: db, reminderEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('clear_history_row')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(db.clearHistoryCallCount, 0);
  });

  testWidgets('theme row opens dialog and selecting Dark persists ThemeMode.dark',
      (tester) async {
    final db = _TrackingUserDatabase();
    final container = ProviderContainer(
      overrides: [
        userDatabaseProvider.overrideWith(
          () => _TrackingUserDatabaseNotifier(db),
        ),
        reminderSettingsProvider.overrideWith(
          () => _StubReminderNotifier(initialEnabled: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('theme_mode_row')), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);

    await tester.tap(find.byKey(const Key('theme_mode_row')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('theme_option_light')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme_option_dark')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme_option_system')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('theme_option_dark')));
    await tester.pumpAndSettle();

    expect(find.text('Dark'), findsOneWidget);
    expect(container.read(themeModeProvider).value, ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });
}
