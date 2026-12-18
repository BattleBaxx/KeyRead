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

  /// Returns the length of the longest consecutive daily run in [dates].
  ///
  /// Valid `YYYY-MM-DD` entries are parsed as UTC midnight dates so day
  /// differences are immune to local DST transitions. Malformed entries are
  /// safely ignored. Returns 0 when no valid dates exist.
  static int computeLongestStreak(Set<String> dates) {
    if (dates.isEmpty) return 0;

    final parsed = <DateTime>{};
    for (final raw in dates) {
      final date = _parseDateKey(raw);
      if (date != null) {
        parsed.add(date);
      }
    }
    if (parsed.isEmpty) return 0;

    final sorted = parsed.toList()..sort();
    var longest = 1;
    var currentRun = 1;

    for (var i = 1; i < sorted.length; i++) {
      final diffDays = sorted[i].difference(sorted[i - 1]).inDays;
      if (diffDays == 1) {
        currentRun++;
        if (currentRun > longest) {
          longest = currentRun;
        }
      } else {
        currentRun = 1;
      }
    }

    return longest;
  }

  /// Returns a [days]-element list ordered oldest (`today - (days - 1)`) to
  /// newest ([today]), where each entry is `true` if that day is in [dates].
  ///
  /// The time component of [today] is ignored. Returns an empty list when
  /// [days] is less than or equal to 0.
  static List<bool> buildRecentActivity(
    Set<String> dates, {
    required DateTime today,
    int days = 30,
  }) {
    if (days <= 0) return <bool>[];
    final utcToday = DateTime.utc(today.year, today.month, today.day);
    final start = utcToday.subtract(Duration(days: days - 1));
    return List.generate(days, (i) {
      final day = start.add(Duration(days: i));
      return dates.contains(_dateKey(day));
    });
  }

  static final RegExp _dateKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Parses a strict `YYYY-MM-DD` string into UTC midnight, returning `null`
  /// for malformed or out-of-range calendar dates.
  static DateTime? _parseDateKey(String value) {
    final match = _dateKeyPattern.firstMatch(value);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);

    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  /// Formats [date] to YYYY-MM-DD string; zero-padding is required for string-based set lookup reliability.
  static String _dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
