import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/notifications/reminder_service.dart';
import 'package:keyread/core/notifications/reminder_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Fake ─────────────────────────────────────────────────────────────────────

class FakeReminderService extends ReminderService {
  int scheduleCallCount = 0;
  int cancelCallCount = 0;
  TimeOfDay? lastScheduledTime;

  @override
  Future<bool> requestPermission() async => true;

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

  test('initial state is disabled at 9:00 AM', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    final settings = await container.read(reminderSettingsProvider.future);

    expect(settings.enabled, false);
    expect(settings.time, const TimeOfDay(hour: 9, minute: 0));
  });

  test('enable schedules notification', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container.read(reminderSettingsProvider.notifier).enable();

    expect(fake.scheduleCallCount, 1);
    expect(fake.lastScheduledTime, const TimeOfDay(hour: 9, minute: 0));
  });

  test('disable cancels notification', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container.read(reminderSettingsProvider.notifier).enable();
    await container.read(reminderSettingsProvider.notifier).disable();

    expect(fake.cancelCallCount, 1);
  });

  test('setTime updates time and reschedules', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container.read(reminderSettingsProvider.notifier).enable();
    await container
        .read(reminderSettingsProvider.notifier)
        .setTime(const TimeOfDay(hour: 8, minute: 30));

    expect(fake.lastScheduledTime, const TimeOfDay(hour: 8, minute: 30));
    // schedule called once for enable, once for setTime
    expect(fake.scheduleCallCount, 2);
  });

  test('state persists across notifier restarts', () async {
    final fake = FakeReminderService();
    final container = makeContainer(fake);
    addTearDown(container.dispose);

    await container.read(reminderSettingsProvider.future);
    await container.read(reminderSettingsProvider.notifier).enable();
    await container
        .read(reminderSettingsProvider.notifier)
        .setTime(const TimeOfDay(hour: 8, minute: 30));

    // New container reading same SharedPreferences mock instance
    final container2 = makeContainer(fake);
    addTearDown(container2.dispose);

    final settings2 = await container2.read(reminderSettingsProvider.future);

    expect(settings2.enabled, true);
    expect(settings2.time, const TimeOfDay(hour: 8, minute: 30));
  });
}
