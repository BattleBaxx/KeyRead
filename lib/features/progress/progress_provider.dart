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
    this.wordsMastered = 0,
    this.bestStreak = 0,
    this.last30Days = const [],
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

  /// Total practiced words with a correct streak of 2 or more.
  final int wordsMastered;

  /// Longest consecutive daily streak recorded across all activity dates.
  final int bestStreak;

  /// 30-element list ordered oldest (`today - 29`) to newest (`today`).
  /// `true` means the user was active that day.
  final List<bool> last30Days;
}

/// Builds [ProgressStats] from the given [UserDatabase].
///
/// Extracted as a top-level function so unit tests can call it directly
/// without needing a Riverpod container.
Future<ProgressStats> buildProgressStats(
  UserDatabase db, {
  DateTime? today,
}) async {
  final historyCount = await db.getHistoryCount();
  final bookmarkCount = await db.getBookmarkCount();
  final masteredCount = await db.getMasteredCount();
  final allDates = await db.getAllActivityDates();
  final refDate = today ?? DateTime.now();
  final streak = StreakService.computeStreak(allDates, today: refDate);
  final bestStreak = StreakService.computeLongestStreak(allDates);
  final last30Days = StreakService.buildRecentActivity(
    allDates,
    today: refDate,
    days: 30,
  );

  // Normalize to UTC midnight so stepping across Monday–Sunday is immune to
  // local DST transitions (23-hour / 25-hour days).
  final utcToday = DateTime.utc(refDate.year, refDate.month, refDate.day);
  final monday = utcToday.subtract(Duration(days: utcToday.weekday - 1));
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
    wordsMastered: masteredCount,
    bestStreak: bestStreak,
    last30Days: last30Days,
  );
}

/// Fetches fresh [ProgressStats] from [UserDatabase] whenever watched.
final progressStatsProvider =
    FutureProvider.autoDispose<ProgressStats>((ref) async {
  final db = await ref.watch(userDatabaseProvider.future);
  return buildProgressStats(db);
});
