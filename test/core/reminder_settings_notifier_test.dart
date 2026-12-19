import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/notifications/reminder_service.dart';
import 'package:keyread/core/notifications/reminder_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Fake ─────────────────────────────────────────────────────────────────────

class FakeReminderService extends ReminderService {
  FakeReminderService({this.permissionGranted = true});

  final bool permissionGranted;
  int requestPermissionCallCount = 0;
  int scheduleCallCount = 0;
  int cancelCallCount = 0;
  TimeOfDay? lastScheduledTime;

  @override
  Future<bool> requestPermission() async {
    requestPermissionCallCount++;
    return permissionGranted;
  }

  @override
  Future<void> schedule(TimeOfDay time) async {
    scheduleCallCount++;
    lastScheduledTime = time;
  }

  @override
  Future<void> cancel() async {
    cancelCallCount++;
  }
}

// ── Helper ───────────────────────────────────────────────────────────────────

ProviderContainer makeContainer(FakeReminderService service) {
  return ProviderContainer(
    overrides: [
      reminderServiceProvider.overrideWithValue(service),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('initial state is enabled at 9:00 AM', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    final settings = await container.read(reminderSettingsProvider.future);

    expect(settings.enabled, true);
    expect(settings.time, const TimeOfDay(hour: 9, minute: 0));
  });

  test('enable schedules notification when previously disabled', () async {
    SharedPreferences.setMockInitialValues({'reminder_enabled': false});
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    final result =
        await container.read(reminderSettingsProvider.notifier).enable();

    expect(result, true);
    expect(fake.scheduleCallCount, 1);
    expect(fake.lastScheduledTime, const TimeOfDay(hour: 9, minute: 0));
    expect(container.read(reminderSettingsProvider).requireValue.enabled, true);
  });

  test('disable cancels notification', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container.read(reminderSettingsProvider.notifier).disable();

    expect(fake.cancelCallCount, 1);
    expect(
      container.read(reminderSettingsProvider).requireValue.enabled,
      false,
    );
  });

  test('setTime updates time and reschedules when enabled', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container
        .read(reminderSettingsProvider.notifier)
        .setTime(const TimeOfDay(hour: 8, minute: 30));

    expect(fake.lastScheduledTime, const TimeOfDay(hour: 8, minute: 30));
    expect(fake.scheduleCallCount, 1);
  });

  test('setTime updates time without scheduling when disabled', () async {
    SharedPreferences.setMockInitialValues({'reminder_enabled': false});
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container
        .read(reminderSettingsProvider.notifier)
        .setTime(const TimeOfDay(hour: 7, minute: 45));

    expect(fake.scheduleCallCount, 0);
    final settings = container.read(reminderSettingsProvider).requireValue;
    expect(settings.enabled, false);
    expect(settings.time, const TimeOfDay(hour: 7, minute: 45));
  });

  test(
      'syncDefaultReminder requests permission, schedules 9:00 AM, and only runs once',
      () async {
    final fake = FakeReminderService(permissionGranted: true);
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    final notifier = container.read(reminderSettingsProvider.notifier);
    await notifier.syncDefaultReminder();
    await notifier.syncDefaultReminder();

    expect(fake.requestPermissionCallCount, 1);
    expect(fake.scheduleCallCount, 1);
    expect(fake.lastScheduledTime, const TimeOfDay(hour: 9, minute: 0));
    final settings = await container.read(reminderSettingsProvider.future);
    expect(settings.enabled, true);
    expect(settings.time, const TimeOfDay(hour: 9, minute: 0));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), true);
  });

  test(
      'syncDefaultReminder persists disabled when permission is denied and does not re-prompt',
      () async {
    final fake = FakeReminderService(permissionGranted: false);
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    final notifier = container.read(reminderSettingsProvider.notifier);
    await notifier.syncDefaultReminder();
    await notifier.syncDefaultReminder();

    expect(fake.requestPermissionCallCount, 1);
    expect(fake.scheduleCallCount, 0);
    final settings = await container.read(reminderSettingsProvider.future);
    expect(settings.enabled, false);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), false);
  });

  test('state persists across notifier restarts including disabled override',
      () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container
        .read(reminderSettingsProvider.notifier)
        .setTime(const TimeOfDay(hour: 8, minute: 30));
    await container.read(reminderSettingsProvider.notifier).disable();

    // New container reading same SharedPreferences mock instance
    final container2 = makeContainer(fake);
    addTearDown(container2.dispose);

    final settings2 = await container2.read(reminderSettingsProvider.future);

    expect(settings2.enabled, false);
    expect(settings2.time, const TimeOfDay(hour: 8, minute: 30));
  });
}
