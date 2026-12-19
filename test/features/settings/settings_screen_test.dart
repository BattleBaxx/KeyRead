import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/ads/consent_service.dart';
import 'package:keyread/core/notifications/reminder_service.dart';
import 'package:keyread/core/notifications/reminder_settings_provider.dart';
import 'package:keyread/core/preferences/reading_preferences_provider.dart';
import 'package:keyread/core/theme/theme_mode_provider.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/features/settings/privacy_policy_screen.dart';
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
    await tester.scrollUntilVisible(
      find.text('Version'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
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
    AppHaptics.enabled = true;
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

  testWidgets('text size row opens dialog and updates label and persists',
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

    expect(find.byKey(const Key('text_size_row')), findsOneWidget);
    expect(find.text('Standard'), findsOneWidget);

    await tester.tap(find.byKey(const Key('text_size_row')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('text_size_option_standard')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('text_size_option_large')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('text_size_option_extraLarge')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('text_size_option_extraLarge')));
    await tester.pumpAndSettle();

    expect(find.text('Extra Large'), findsOneWidget);
    expect(
      container.read(readingPreferencesProvider).value?.textScale,
      ReadingTextScale.extraLarge,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('reading_text_scale'), 'extraLarge');
  });

  testWidgets('extra letter spacing and haptics toggles update state and UI',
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

    final spacingFinder = find.byKey(const Key('letter_spacing_toggle'));
    final hapticsFinder = find.byKey(const Key('haptics_toggle'));

    expect(tester.widget<Switch>(spacingFinder).value, isFalse);
    expect(tester.widget<Switch>(hapticsFinder).value, isTrue);

    await tester.tap(spacingFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(spacingFinder).value, isTrue);
    expect(
      container.read(readingPreferencesProvider).value?.extraLetterSpacing,
      isTrue,
    );

    await tester.tap(hapticsFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(hapticsFinder).value, isFalse);
    expect(
      container.read(readingPreferencesProvider).value?.hapticsEnabled,
      isFalse,
    );
    expect(AppHaptics.enabled, isFalse);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reading_extra_spacing'), isTrue);
    expect(prefs.getBool('haptics_enabled'), isFalse);
  });

  testWidgets('daily reminder defaults to on at 9:00 AM on first launch',
      (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDatabaseProvider.overrideWith(
            () => _TrackingUserDatabaseNotifier(db),
          ),
          reminderServiceProvider.overrideWithValue(_FakeReminderService()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final toggle =
        tester.widget<Switch>(find.byKey(const Key('reminder_toggle')));
    expect(toggle.value, isTrue);
    expect(find.byKey(const Key('reminder_time_row')), findsOneWidget);
    expect(find.text('9:00 AM'), findsWidgets);
  });

  testWidgets('privacy policy row opens PrivacyPolicyScreen', (tester) async {
    final db = _TrackingUserDatabase();
    await tester.pumpWidget(
      _buildSettingsScreen(db: db, reminderEnabled: false),
    );
    await tester.pumpAndSettle();

    final rowFinder = find.byKey(const Key('privacy_policy_row'));
    await tester.scrollUntilVisible(
      rowFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(rowFinder);
    await tester.pumpAndSettle();

    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.textContaining('stored on your device'), findsOneWidget);
    expect(find.text('Advertising via Google AdMob'), findsOneWidget);
  });

  testWidgets(
      'PrivacyPolicyScreen opens online URL or copies link when unavailable',
      (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>;
        copiedText = args['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final openedUrls = <String>[];
    var shouldOpen = true;

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyScreen(
          openUrlOverride: (url) async {
            openedUrls.add(url);
            return shouldOpen;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byKey(const Key('privacy_policy_open_online'));
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(openedUrls, [kPrivacyPolicyUrl]);
    expect(find.text('Link copied to clipboard'), findsNothing);

    shouldOpen = false;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(openedUrls, [kPrivacyPolicyUrl, kPrivacyPolicyUrl]);
    expect(copiedText, kPrivacyPolicyUrl);
    expect(find.text('Link copied to clipboard'), findsOneWidget);
  });

  testWidgets('privacy options row is hidden when not required',
      (tester) async {
    final db = _TrackingUserDatabase();
    final consent = _StubConsentService(required: false);
    addTearDown(consent.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDatabaseProvider.overrideWith(
            () => _TrackingUserDatabaseNotifier(db),
          ),
          reminderSettingsProvider.overrideWith(
            () => _StubReminderNotifier(initialEnabled: false),
          ),
          consentServiceProvider.overrideWithValue(consent),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Version'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('privacy_options_row')), findsNothing);
  });

  testWidgets(
      'privacy options row is visible when required and opens consent form',
      (tester) async {
    final db = _TrackingUserDatabase();
    final consent = _StubConsentService(required: true);
    addTearDown(consent.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDatabaseProvider.overrideWith(
            () => _TrackingUserDatabaseNotifier(db),
          ),
          reminderSettingsProvider.overrideWith(
            () => _StubReminderNotifier(initialEnabled: false),
          ),
          consentServiceProvider.overrideWithValue(consent),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final rowFinder = find.byKey(const Key('privacy_options_row'));
    await tester.scrollUntilVisible(
      rowFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(rowFinder, findsOneWidget);

    await tester.tap(rowFinder);
    await tester.pumpAndSettle();
    expect(consent.showPrivacyOptionsCalls, 1);
  });
}

class _StubConsentService extends ConsentService {
  _StubConsentService({required bool required}) : super(isSupported: false) {
    privacyOptionsRequiredNotifier.value = required;
  }

  int showPrivacyOptionsCalls = 0;

  @override
  Future<void> showPrivacyOptionsForm({
    Future<void> Function()? onCanRequestAds,
  }) async {
    showPrivacyOptionsCalls++;
  }
}

class _FakeReminderService extends ReminderService {
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> schedule(TimeOfDay time) async {}

  @override
  Future<void> cancel() async {}
}
