# Progress Dashboard Design

**Goal:** Add a stats screen showing the user's learning progress — words explored, words saved, current streak, and weekly activity — accessible from the home screen header.

**Architecture:** A single `ProgressScreen` pushed from a new icon button in the `BookmarksScreen` header. Stats are fetched via a Riverpod `FutureProvider` that queries existing `UserDatabase` tables — no new tables or schema changes needed.

**Tech Stack:** Flutter (StatelessWidget for screen, StatelessWidget for stat cards), Riverpod (FutureProvider), existing `UserDatabase` + `StreakService`. No new packages.

---

## Behaviour

### Entry point

A bar-chart icon button is added to the `BookmarksScreen` header, between the streak badge and the settings gear icon. Tapping it pushes `ProgressScreen` via `Navigator.push` with a `MaterialPageRoute`.

### Stats displayed

The screen shows four stat cards in a 2x2 grid:

| Stat | Source | Icon | Label |
|------|--------|------|-------|
| Words Explored | `SELECT COUNT(*) FROM history` | `Icons.search` | "Words Explored" |
| Words Saved | `SELECT COUNT(*) FROM bookmarks` | `Icons.bookmark` | "Words Saved" |
| Current Streak | `StreakService.computeStreak()` | `Icons.local_fire_department` | "Day Streak" |
| Active Days | `SELECT COUNT(*) FROM activity_days` | `Icons.calendar_today` | "Active Days" |

Each card shows:
- A large number (the stat value)
- A label below the number
- An icon in the top-right corner with a tinted background circle

### Weekly activity row

Below the stat cards, a "This Week" section shows the last 7 days as a horizontal row of day indicators. Each day is a small circle:
- **Active day:** filled with `AppColors.cobaltElectric`
- **Inactive day:** filled with `AppColors.lightSurfaceContainer` (empty/grey)

Below each circle is the day's abbreviated label (M, T, W, T, F, S, S). The row always shows Monday through Sunday of the current week, with today highlighted via a subtle ring outline.

### Empty state

If all stats are zero (brand-new user who somehow skipped straight here), the screen still renders normally — zeros are valid values and the weekly row shows all empty circles.

---

## State

### `UserDatabase` additions

Two new count methods on `UserDatabase`:

```dart
/// Total number of unique words the user has looked up.
Future<int> getHistoryCount() async {
  final db = await open();
  final result = await db.rawQuery('SELECT COUNT(*) as c FROM $historyTable');
  return Sqflite.firstIntValue(result) ?? 0;
}

/// Total number of bookmarked words.
Future<int> getBookmarkCount() async {
  final db = await open();
  final result = await db.rawQuery('SELECT COUNT(*) as c FROM $bookmarksTable');
  return Sqflite.firstIntValue(result) ?? 0;
}
```

### `ProgressStats` model

```dart
class ProgressStats {
  const ProgressStats({
    required this.wordsExplored,
    required this.wordsSaved,
    required this.currentStreak,
    required this.totalActiveDays,
    required this.weekActivity,
  });

  final int wordsExplored;
  final int wordsSaved;
  final int currentStreak;
  final int totalActiveDays;

  /// 7-element list (Monday=index 0 through Sunday=index 6).
  /// `true` means the user was active that day.
  final List<bool> weekActivity;
}
```

### `progressStatsProvider`

```dart
final progressStatsProvider = FutureProvider<ProgressStats>((ref) async {
  final db = await ref.watch(userDatabaseProvider.future);
  final historyCount = await db.getHistoryCount();
  final bookmarkCount = await db.getBookmarkCount();
  final allDates = await db.getAllActivityDates();
  final streak = StreakService.computeStreak(allDates, today: DateTime.now());

  // Build week activity (Mon-Sun of current week)
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));
  final weekActivity = List.generate(7, (i) {
    final day = monday.add(Duration(days: i));
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return allDates.contains(key);
  });

  return ProgressStats(
    wordsExplored: historyCount,
    wordsSaved: bookmarkCount,
    currentStreak: streak,
    totalActiveDays: allDates.length,
    weekActivity: weekActivity,
  );
});
```

---

## Screen layout

```
┌─────────────────────────────────┐
│  ← Progress                     │  ← back button + title
│                                 │
│  ┌──────────┐  ┌──────────┐    │
│  │  🔍   42 │  │  🔖   12 │    │
│  │  Words    │  │  Words   │    │
│  │  Explored │  │  Saved   │    │
│  └──────────┘  └──────────┘    │
│                                 │
│  ┌──────────┐  ┌──────────┐    │
│  │  🔥    5 │  │  📅   18 │    │
│  │  Day      │  │  Active  │    │
│  │  Streak   │  │  Days    │    │
│  └──────────┘  └──────────┘    │
│                                 │
│  THIS WEEK                      │
│  ● ● ○ ● ○ ○ ○                │
│  M T W T F S S                  │
│                                 │
└─────────────────────────────────┘
```

Each stat card uses `AppColors.lightSurfaceContainerLowest` background with the standard 2px `lightSurfaceContainer` border (matching `_GroupCard` and `_WordSummaryCard` patterns). The icon sits inside a small tinted circle using the stat's color.

---

## File Map

| Action | Path | Responsibility |
|--------|------|----------------|
| Modify | `lib/data/database/user_database.dart` | Add `getHistoryCount()` and `getBookmarkCount()` |
| Create | `lib/features/progress/progress_provider.dart` | `ProgressStats` model + `progressStatsProvider` |
| Create | `lib/features/progress/progress_screen.dart` | Full progress screen with stat cards + weekly row |
| Modify | `lib/features/bookmarks/bookmarks_screen.dart` | Add stats icon button in header |
| Create | `test/features/progress/progress_provider_test.dart` | Unit tests for provider |
| Create | `test/features/progress/progress_screen_test.dart` | Widget tests for screen |

---

## Testing

### `test/features/progress/progress_provider_test.dart`

1. **Returns zero stats for empty database** — fresh DB, expect all zeros and all-false weekActivity.
2. **Counts history correctly** — insert 3 history entries, expect `wordsExplored == 3`.
3. **Counts bookmarks correctly** — insert 2 bookmarks, expect `wordsSaved == 2`.
4. **Streak computed from activity_days** — insert consecutive dates ending today, verify streak matches.
5. **Weekly activity reflects current week** — insert today's date and yesterday's date into activity_days, verify correct booleans in weekActivity list.

### `test/features/progress/progress_screen_test.dart`

1. **Renders all four stat cards** — expect "Words Explored", "Words Saved", "Day Streak", "Active Days" text.
2. **Displays correct stat values** — provide mock stats, verify numbers rendered.
3. **Renders weekly activity row with 7 day labels** — expect M, T, W, T, F, S, S.
4. **Back button pops screen** — tap back, verify navigation.
