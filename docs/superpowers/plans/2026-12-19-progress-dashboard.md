# Progress Dashboard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a progress stats screen showing words explored, words saved, current streak, active days, and weekly activity — accessible from the home screen header.

**Architecture:** Two new count methods on `UserDatabase`, a `ProgressStats` model + `FutureProvider`, a `ProgressScreen` widget with stat cards and weekly activity row, and a new icon button in the `BookmarksScreen` header. No new DB tables.

**Tech Stack:** Flutter, Riverpod (`FutureProvider`), existing `UserDatabase` + `StreakService`, `sqflite_common_ffi` for tests.

---

### Task 1: Add count methods to UserDatabase (TDD)

**Files:**
- Modify: `lib/data/database/user_database.dart`
- Test: `test/data/user_database_test.dart`

- [ ] **Step 1: Write failing tests**

Open `test/data/user_database_test.dart` and add the following test group at the end of the file, inside the existing top-level `group('UserDatabase', ...)` block (before its closing `});`):

```dart
group('count methods', () {
  test('getHistoryCount returns 0 for empty table', () async {
    expect(await db.getHistoryCount(), 0);
  });

  test('getHistoryCount returns correct count', () async {
    await db.recordHistory('apple');
    await db.recordHistory('banana');
    await db.recordHistory('cherry');
    expect(await db.getHistoryCount(), 3);
  });

  test('getHistoryCount deduplicates re-viewed words', () async {
    await db.recordHistory('apple');
    await db.recordHistory('apple'); // same word again
    expect(await db.getHistoryCount(), 1);
  });

  test('getBookmarkCount returns 0 for empty table', () async {
    expect(await db.getBookmarkCount(), 0);
  });

  test('getBookmarkCount returns correct count', () async {
    await db.toggleBookmark('apple');
    await db.toggleBookmark('banana');
    expect(await db.getBookmarkCount(), 2);
  });

  test('getBookmarkCount decreases after unbookmark', () async {
    await db.toggleBookmark('apple');
    await db.toggleBookmark('banana');
    await db.toggleBookmark('apple'); // un-bookmark
    expect(await db.getBookmarkCount(), 1);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/data/user_database_test.dart`
Expected: FAIL — `getHistoryCount` and `getBookmarkCount` are not defined on `UserDatabase`.

- [ ] **Step 3: Implement count methods**

In `lib/data/database/user_database.dart`, add these two methods after the existing `clearBookmarks()` method (before the `_todayKey()` static method):

```dart
/// Total number of unique words the user has looked up.
Future<int> getHistoryCount() async {
  final db = await open();
  final result = await db.rawQuery(
    'SELECT COUNT(*) as c FROM $historyTable',
  );
  return Sqflite.firstIntValue(result) ?? 0;
}

/// Total number of bookmarked words.
Future<int> getBookmarkCount() async {
  final db = await open();
  final result = await db.rawQuery(
    'SELECT COUNT(*) as c FROM $bookmarksTable',
  );
  return Sqflite.firstIntValue(result) ?? 0;
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/data/user_database_test.dart`
Expected: ALL PASS

- [ ] **Step 5: Commit**

```bash
git add lib/data/database/user_database.dart test/data/user_database_test.dart
git commit -m "feat: add getHistoryCount and getBookmarkCount to UserDatabase"
```

---

### Task 2: Create ProgressStats model and provider (TDD)

**Files:**
- Create: `lib/features/progress/progress_provider.dart`
- Create: `test/features/progress/progress_provider_test.dart`

- [ ] **Step 1: Write failing tests**

Create `test/features/progress/progress_provider_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/features/progress/progress_provider.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late UserDatabase db;

  setUp(() async {
    final raw = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute(UserDatabase.createBookmarksTableSql);
          await db.execute(UserDatabase.createHistoryTableSql);
          await db.execute(UserDatabase.createActivityDaysTableSql);
        },
      ),
    );
    db = UserDatabase(database: raw);
  });

  tearDown(() async {
    await db.close();
  });

  group('buildProgressStats', () {
    test('returns all zeros for empty database', () async {
      final stats = await buildProgressStats(db);
      expect(stats.wordsExplored, 0);
      expect(stats.wordsSaved, 0);
      expect(stats.currentStreak, 0);
      expect(stats.totalActiveDays, 0);
      expect(stats.weekActivity, hasLength(7));
      expect(stats.weekActivity.every((v) => v == false), isTrue);
    });

    test('counts history entries', () async {
      await db.recordHistory('apple');
      await db.recordHistory('banana');
      await db.recordHistory('cherry');
      final stats = await buildProgressStats(db);
      expect(stats.wordsExplored, 3);
    });

    test('counts bookmarks', () async {
      await db.toggleBookmark('apple');
      await db.toggleBookmark('banana');
      final stats = await buildProgressStats(db);
      expect(stats.wordsSaved, 2);
    });

    test('computes streak from activity_days', () async {
      await db.recordAppOpen(); // today
      final stats = await buildProgressStats(db);
      expect(stats.currentStreak, 1);
    });

    test('counts total active days', () async {
      await db.recordAppOpen();
      final stats = await buildProgressStats(db);
      expect(stats.totalActiveDays, 1);
    });

    test('weekActivity has 7 elements', () async {
      final stats = await buildProgressStats(db);
      expect(stats.weekActivity, hasLength(7));
    });

    test('weekActivity marks today as active after recordAppOpen', () async {
      await db.recordAppOpen();
      final stats = await buildProgressStats(db);
      final todayIndex = DateTime.now().weekday - 1; // Monday=0
      expect(stats.weekActivity[todayIndex], isTrue);
    });
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/progress/progress_provider_test.dart`
Expected: FAIL — file `progress_provider.dart` does not exist.

- [ ] **Step 3: Create progress_provider.dart**

Create `lib/features/progress/progress_provider.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/streak/streak_service.dart';
import '../../data/database/user_database.dart';

/// Snapshot of the user's learning progress.
class ProgressStats {
  const ProgressStats({
    required this.wordsExplored,
    required this.wordsSaved,
    required this.currentStreak,
    required this.totalActiveDays,
    required this.weekActivity,
  });

  /// Total unique words looked up (history table count).
  final int wordsExplored;

  /// Total bookmarked words.
  final int wordsSaved;

  /// Consecutive days ending today with app opens.
  final int currentStreak;

  /// Total number of distinct days the app was opened.
  final int totalActiveDays;

  /// 7-element list for the current week (Monday=index 0 … Sunday=index 6).
  /// `true` means the user was active that day.
  final List<bool> weekActivity;
}

/// Builds [ProgressStats] from the given [UserDatabase].
///
/// Extracted as a top-level function so unit tests can call it directly
/// without needing a Riverpod container.
Future<ProgressStats> buildProgressStats(UserDatabase db) async {
  final historyCount = await db.getHistoryCount();
  final bookmarkCount = await db.getBookmarkCount();
  final allDates = await db.getAllActivityDates();
  final now = DateTime.now();
  final streak = StreakService.computeStreak(allDates, today: now);

  // Build week activity (Mon=0 … Sun=6) for the current week.
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));
  final weekActivity = List.generate(7, (i) {
    final day = monday.add(Duration(days: i));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return allDates.contains(key);
  });

  return ProgressStats(
    wordsExplored: historyCount,
    wordsSaved: bookmarkCount,
    currentStreak: streak,
    totalActiveDays: allDates.length,
    weekActivity: weekActivity,
  );
}

/// Fetches [ProgressStats] by reading from [UserDatabase].
final progressStatsProvider = FutureProvider<ProgressStats>((ref) async {
  final db = await ref.watch(userDatabaseProvider.future);
  return buildProgressStats(db);
});
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/progress/progress_provider_test.dart`
Expected: ALL PASS

- [ ] **Step 5: Commit**

```bash
git add lib/features/progress/progress_provider.dart test/features/progress/progress_provider_test.dart
git commit -m "feat: add ProgressStats model and provider"
```

---

### Task 3: Create ProgressScreen widget (TDD)

**Files:**
- Create: `lib/features/progress/progress_screen.dart`
- Create: `test/features/progress/progress_screen_test.dart`

- [ ] **Step 1: Write failing widget tests**

Create `test/features/progress/progress_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:keyread/features/progress/progress_provider.dart';
import 'package:keyread/features/progress/progress_screen.dart';

void main() {
  const testStats = ProgressStats(
    wordsExplored: 42,
    wordsSaved: 12,
    currentStreak: 5,
    totalActiveDays: 18,
    weekActivity: [true, true, false, true, false, false, false],
  );

  Widget buildApp({ProgressStats stats = testStats}) {
    return ProviderScope(
      overrides: [
        progressStatsProvider.overrideWith((_) async => stats),
      ],
      child: const MaterialApp(home: ProgressScreen()),
    );
  }

  testWidgets('renders all four stat labels', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Words Explored'), findsOneWidget);
    expect(find.text('Words Saved'), findsOneWidget);
    expect(find.text('Day Streak'), findsOneWidget);
    expect(find.text('Active Days'), findsOneWidget);
  });

  testWidgets('displays correct stat values', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
  });

  testWidgets('renders 7 day labels for weekly activity', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('renders Progress title', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Progress'), findsOneWidget);
  });

  testWidgets('back button pops screen', (tester) async {
    var popped = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressStatsProvider.overrideWith((_) async => testStats),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProgressScreen(),
                    ),
                  ).then((_) => popped = true);
                },
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(popped, isTrue);
  });

  testWidgets('shows zero stats without errors', (tester) async {
    const zeroStats = ProgressStats(
      wordsExplored: 0,
      wordsSaved: 0,
      currentStreak: 0,
      totalActiveDays: 0,
      weekActivity: [false, false, false, false, false, false, false],
    );
    await tester.pumpWidget(buildApp(stats: zeroStats));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsNWidgets(4));
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/progress/progress_screen_test.dart`
Expected: FAIL — `progress_screen.dart` does not exist.

- [ ] **Step 3: Create progress_screen.dart**

Create `lib/features/progress/progress_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'progress_provider.dart';

/// Full-screen progress dashboard showing learning stats.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(progressStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterSm,
                vertical: AppSpacing.gutterXs,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    color: AppColors.lightOnSurface,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text('Progress', style: AppTypography.headlineSm),
                ],
              ),
            ),
            // Body
            Expanded(
              child: statsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.cobaltElectric,
                  ),
                ),
                error: (err, _) => Center(
                  child: Text(
                    'Could not load stats.',
                    style: AppTypography.bodyMd,
                  ),
                ),
                data: (stats) => _ProgressBody(stats: stats),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBody extends StatelessWidget {
  const _ProgressBody({required this.stats});

  final ProgressStats stats;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageMargin,
        vertical: AppSpacing.gutterXl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2x2 stat grid
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      value: stats.wordsExplored,
                      label: 'Words Explored',
                      icon: Icons.search,
                      iconColor: AppColors.cobaltElectric,
                      iconBgColor: AppColors.lightPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: _StatCard(
                      value: stats.wordsSaved,
                      label: 'Words Saved',
                      icon: Icons.bookmark,
                      iconColor: AppColors.emeraldActive,
                      iconBgColor: AppColors.emeraldTint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gutterMd),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      value: stats.currentStreak,
                      label: 'Day Streak',
                      icon: Icons.local_fire_department,
                      iconColor: AppColors.coralBright,
                      iconBgColor: AppColors.coralTint,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterMd),
                  Expanded(
                    child: _StatCard(
                      value: stats.totalActiveDays,
                      label: 'Active Days',
                      icon: Icons.calendar_today,
                      iconColor: AppColors.cobaltElectric,
                      iconBgColor: AppColors.lightPrimaryContainer,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.section),

              // Weekly activity
              _WeeklyActivitySection(weekActivity: stats.weekActivity),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
  });

  final int value;
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: AppColors.lightSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: AppColors.lightSurfaceContainer,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$value',
                style: AppTypography.headlineLg,
              ),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gutterXs),
          Text(
            label,
            style: AppTypography.labelSm,
          ),
        ],
      ),
    );
  }
}

class _WeeklyActivitySection extends StatelessWidget {
  const _WeeklyActivitySection({required this.weekActivity});

  final List<bool> weekActivity;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final todayIndex = DateTime.now().weekday - 1; // Monday=0

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: AppColors.lightSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: AppColors.lightSurfaceContainer,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'THIS WEEK',
            style: AppTypography.labelSm.copyWith(letterSpacing: 0.8),
          ),
          const SizedBox(height: AppSpacing.gutterLg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (i) {
              final isActive = i < weekActivity.length && weekActivity[i];
              final isToday = i == todayIndex;
              return Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.cobaltElectric
                          : AppColors.lightSurfaceContainer,
                      shape: BoxShape.circle,
                      border: isToday
                          ? Border.all(
                              color: AppColors.cobaltElectric,
                              width: 2,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gutterXs),
                  Text(
                    _dayLabels[i],
                    style: AppTypography.labelSm.copyWith(
                      color: isToday
                          ? AppColors.lightOnSurface
                          : AppColors.lightOnSurfaceVariant,
                      fontWeight:
                          isToday ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/progress/progress_screen_test.dart`
Expected: ALL PASS

- [ ] **Step 5: Commit**

```bash
git add lib/features/progress/progress_screen.dart test/features/progress/progress_screen_test.dart
git commit -m "feat: add ProgressScreen with stat cards and weekly activity"
```

---

### Task 4: Wire stats icon into BookmarksScreen header

**Files:**
- Modify: `lib/features/bookmarks/bookmarks_screen.dart`

- [ ] **Step 1: Add import**

At the top of `lib/features/bookmarks/bookmarks_screen.dart`, add this import alongside the existing ones:

```dart
import '../progress/progress_screen.dart';
```

- [ ] **Step 2: Add stats icon button to header**

In the `_buildHeader()` method, add a stats `IconButton` between the streak badge and the settings `IconButton`. Find this section:

```dart
          streakAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (streak) => StreakBadge(streak: streak),
          ),
          const SizedBox(width: AppSpacing.gutterXs),
          IconButton(
            key: const Key('settings_button'),
```

Replace it with:

```dart
          streakAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (streak) => StreakBadge(streak: streak),
          ),
          const SizedBox(width: AppSpacing.gutterXs),
          IconButton(
            key: const Key('progress_button'),
            tooltip: 'Progress',
            icon: const Icon(Icons.bar_chart),
            color: AppColors.lightOnSurfaceVariant,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ProgressScreen(),
              ),
            ),
          ),
          IconButton(
            key: const Key('settings_button'),
```

- [ ] **Step 3: Run all tests**

Run: `flutter test`
Expected: ALL PASS

- [ ] **Step 4: Commit**

```bash
git add lib/features/bookmarks/bookmarks_screen.dart
git commit -m "feat: add progress stats button to home screen header"
```

---

### Task 5: Update CLAUDE.md project structure

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Add progress feature to directory listing**

In `CLAUDE.md`, find the project structure section and add the progress entry. Find:

```
    practice/      — Practice mode (flashcard quiz)
```

Add below it:

```
    progress/      — Progress dashboard (stats + weekly activity)
```

- [ ] **Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: add progress feature to project structure"
```

---

### Task 6: Push branch and open PR

- [ ] **Step 1: Create feature branch (if not already on one)**

```bash
git checkout -b feat/progress-dashboard
```

If the branch already exists from earlier tasks, skip this step.

- [ ] **Step 2: Push branch**

```bash
git push -u origin feat/progress-dashboard
```

- [ ] **Step 3: Create PR**

```bash
gh pr create --title "feat: add progress dashboard" --body "$(cat <<'EOF'
## Summary
- Add Progress screen with 4 stat cards (words explored, words saved, streak, active days) and weekly activity row
- Add `getHistoryCount()` and `getBookmarkCount()` to UserDatabase
- Add `ProgressStats` model + `progressStatsProvider`
- Wire stats icon button into home screen header

## Test Plan
- [ ] Unit tests for UserDatabase count methods
- [ ] Unit tests for `buildProgressStats`
- [ ] Widget tests for ProgressScreen rendering and navigation
- [ ] Manual: tap bar chart icon on home → see stats → tap back
EOF
)"
```
