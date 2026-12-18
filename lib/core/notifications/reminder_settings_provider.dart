import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminder_service.dart';

/// Persisted settings for the daily practice reminder.
class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.time});
  final bool enabled;
  final TimeOfDay time;
}

/// Provides the [ReminderService] singleton; override in tests with a
/// [FakeReminderService] to avoid touching platform channels.
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

/// Manages [ReminderSettings] backed by SharedPreferences.
final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);

class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  static const String _enabledKey = 'reminder_enabled';
  static const String _hourKey = 'reminder_hour';
  static const String _minuteKey = 'reminder_minute';

  @override
  Future<ReminderSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_enabledKey) ?? false;
    final hour = prefs.getInt(_hourKey) ?? 9;
    final minute = prefs.getInt(_minuteKey) ?? 0;
    return ReminderSettings(
      enabled: enabled,
      time: TimeOfDay(hour: hour, minute: minute),
    );
  }

  /// Requests notification permission, schedules the daily notification, and
  /// persists the enabled state.
  ///
  /// Returns `true` if permission was granted and the reminder was scheduled.
  /// Returns `false` if the user denied permission; state is left unchanged.
  Future<bool> enable() async {
    final service = ref.read(reminderServiceProvider);
    final granted = await service.requestPermission();
    if (!granted) return false;

    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt(_hourKey) ?? 9;
    final minute = prefs.getInt(_minuteKey) ?? 0;
    final time = TimeOfDay(hour: hour, minute: minute);

    await prefs.setBool(_enabledKey, true);
    await service.schedule(time);

    state = AsyncData(ReminderSettings(enabled: true, time: time));
    return true;
  }

  /// Cancels the scheduled notification and persists the disabled state.
  Future<void> disable() async {
    final service = ref.read(reminderServiceProvider);
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_enabledKey, false);
    await service.cancel();

    final hour = prefs.getInt(_hourKey) ?? 9;
    final minute = prefs.getInt(_minuteKey) ?? 0;
    state = AsyncData(
      ReminderSettings(
        enabled: false,
        time: TimeOfDay(hour: hour, minute: minute),
      ),
    );
  }

  /// Updates the reminder time, persists it, and reschedules if enabled.
  Future<void> setTime(TimeOfDay time) async {
    final service = ref.read(reminderServiceProvider);
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(_hourKey, time.hour);
    await prefs.setInt(_minuteKey, time.minute);

    final enabled = prefs.getBool(_enabledKey) ?? false;
    if (enabled) {
      await service.schedule(time);
    }

    state = AsyncData(ReminderSettings(enabled: enabled, time: time));
  }
}
