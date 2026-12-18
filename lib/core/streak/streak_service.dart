/// Computes the current daily-open streak from a set of activity dates.
class StreakService {
  StreakService._();

  /// Returns the number of consecutive days ending at [today] that appear
  /// in [dates]. The time component of [today] is ignored.
  ///
  /// [dates] must contain YYYY-MM-DD strings in local time.
  /// Returns 0 if [dates] is empty or if [today] is not in [dates].
  static int computeStreak(Set<String> dates, {required DateTime today}) {
    if (dates.isEmpty) return 0;
    int streak = 0;
    // Normalize to UTC midnight so stepping backward by 1 day is immune to
    // local DST transitions (23-hour / 25-hour days).
    DateTime current = DateTime.utc(today.year, today.month, today.day);
    while (dates.contains(_dateKey(current))) {
      streak++;
      current = current.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Formats [date] to YYYY-MM-DD string; zero-padding is required for string-based set lookup reliability.
  static String _dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
