# Settings Screen & Daily Reminder Design

**Goal:** Add a Settings screen (gear icon in home header) containing a daily practice reminder (local notification), clear-history, clear-bookmarks, and app version.

**Architecture:** Two new files (`ReminderService`, `SettingsScreen`), two new `UserDatabase` methods, one new Riverpod notifier (`ReminderSettingsNotifier`). New packages: `flutter_local_notifications`, `timezone`.

**Tech Stack:** Flutter (ConsumerStatefulWidget), Riverpod (AsyncNotifierProvider), SharedPreferences (reminder persistence), flutter_local_notifications + timezone (daily notification scheduling), sqflite (clear history/bookmarks).

---

## Behaviour

### Entry point
A gear `IconButton` (`Icons.settings`) is added to `_buildHeader` in `BookmarksScreen`, placed after `StreakBadge` on the right side of the header row. Tapping it pushes `SettingsScreen` via `MaterialPageRoute`.

### Settings screen — three grouped sections

**Section 1 — Notifications**
- Row 1: "Daily reminder" with a toggle switch on the right. Subtitle shows "9:00 AM" (or current time) when enabled, "Off" when disabled.
- Row 2 (visible only when toggle is ON): "Reminder time" with the current time on the right (`HH:mm AM/PM`). Tapping opens Flutter's `showTimePicker`. Selecting a new time saves it and reschedules the notification.
- On first enable: request notification permission (`flutter_local_notifications` handles this for both platforms). If the user denies permission, the toggle reverts to off.

**Section 2 — Data**
- Row 1: "Clear recent history" in red. Tapping shows an `AlertDialog`:
  - Title: "Clear recent history?"
  - Body: "This will remove all words from your recent list. This cannot be undone."
  - Buttons: Cancel (neutral) / Clear (red destructive)
  - On confirm: calls `UserDatabase.clearHistory()`. Riverpod auto-refreshes the home word list.
- Row 2: "Clear bookmarks" in red. Same pattern with title "Clear bookmarks?" and body "This will remove all your saved words. This cannot be undone."

**Section 3 — About**
- Row 1: "Version" label on left, "1.0.0" value on right. Read-only.

### Notification
- Channel ID: `daily_reminder`
- Title: `"Time to practice! 📖"`
- Body: `"Keep your streak going — look up a word today."`
- Schedule: repeats daily at the user-selected time using `zonedSchedule` with `DateTimeComponents.time`.
- Tapping the notification opens the app to the home screen.

### Unfocus / dismiss
Back button or swipe-back returns to the home screen. No unsaved state — all changes apply immediately.

---

## State

### `ReminderSettings` (data class)
```dart
class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.time});
  final bool enabled;
  final TimeOfDay time;
}
```

### `ReminderSettingsNotifier` (AsyncNotifier)
- Reads/writes `SharedPreferences` keys:
  - `reminder_enabled` (bool, default `false`)
  - `reminder_hour` (int, default `9`)
  - `reminder_minute` (int, default `0`)
- Methods: `enable()`, `disable()`, `setTime(TimeOfDay)`
- Calls `ReminderService.schedule(time)` on enable or time change; `ReminderService.cancel()` on disable.

### `ReminderService`
Stateless class. Initialised once at app startup via `ReminderService.init()` which creates the Android notification channel (`daily_reminder`, importance: high) and calls `flutterLocalNotificationsPlugin.initialize(...)`. Two scheduling methods:
- `schedule(TimeOfDay time)` — cancels ID 0, then schedules a new daily `zonedSchedule` notification at `time`.
- `cancel()` — cancels notification ID 0.

No Riverpod dependency — constructed directly by the notifier. `init()` is called from `main.dart` before `runApp`.

---

## New `UserDatabase` Methods

```dart
Future<void> clearHistory() async {
  final db = await _database;
  await db.delete(_historyTable);
}

Future<void> clearBookmarks() async {
  final db = await _database;
  await db.delete(_bookmarksTable);
}
```

---

## File Map

| Action | Path | Responsibility |
|---|---|---|
| Add packages | `pubspec.yaml` | `flutter_local_notifications`, `timezone` |
| Create | `lib/core/notifications/reminder_service.dart` | Schedule / cancel daily notification |
| Create | `lib/features/settings/settings_screen.dart` | Settings UI — 3 grouped sections |
| Modify | `lib/data/database/user_database.dart` | Add `clearHistory`, `clearBookmarks` |
| Modify | `lib/features/bookmarks/bookmarks_screen.dart` | Add gear icon to header |
| Create | `test/features/settings/settings_screen_test.dart` | 7 widget tests |
| Create | `test/core/reminder_settings_notifier_test.dart` | 5 unit tests |

---

## Testing

### `test/features/settings/settings_screen_test.dart`

Stubs: `_StubUserDatabase` (tracks `clearHistory`/`clearBookmarks` call counts), `_StubReminderSettingsNotifier` (in-memory state, no real `SharedPreferences` or `ReminderService`).

1. **Renders all three sections** — open `SettingsScreen`, expect "Daily reminder", "Clear recent history", "Clear bookmarks", "Version" rows.
2. **Toggle on shows reminder time row** — start with `enabled = false`, tap toggle, expect "Reminder time" row appears.
3. **Toggle off hides reminder time row** — start with `enabled = true`, tap toggle, expect "Reminder time" row disappears.
4. **Clear history shows confirmation dialog** — tap "Clear recent history", expect `AlertDialog` with "Clear" button.
5. **Confirming clear history calls clearHistory** — tap "Clear recent history" → "Clear", expect stub `clearHistoryCallCount == 1`.
6. **Confirming clear bookmarks calls clearBookmarks** — tap "Clear bookmarks" → "Clear", expect stub `clearBookmarksCallCount == 1`.
7. **Cancelling dialog does not call clear** — tap "Clear recent history" → "Cancel", expect stub `clearHistoryCallCount == 0`.

### `test/core/reminder_settings_notifier_test.dart`

Uses `SharedPreferences.setMockInitialValues({})` and a `FakeReminderService` (tracks `schedule`/`cancel` calls).

1. **Initial state is disabled at 9:00 AM** — expect `enabled = false`, `time = TimeOfDay(9, 0)`.
2. **Enable schedules notification** — call `enable()`, expect `fakeService.scheduleCallCount == 1` and `fakeService.lastScheduledTime == TimeOfDay(9, 0)`.
3. **Disable cancels notification** — call `disable()`, expect `fakeService.cancelCallCount == 1`.
4. **setTime updates time and reschedules** — enable, then `setTime(TimeOfDay(8, 30))`, expect `schedule` called with `TimeOfDay(8, 30)`.
5. **State persists across notifier restarts** — enable + setTime(8:30), recreate notifier with same prefs instance, expect `enabled = true`, `time = TimeOfDay(8, 30)`.
