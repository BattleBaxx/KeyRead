import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/streak/streak_service.dart';

void main() {
  group('StreakService.computeStreak', () {
    test('returns 0 for empty set', () {
      expect(StreakService.computeStreak({}, today: DateTime(2026, 1, 10)), 0);
    });

    test('returns 1 when only today is present', () {
      expect(
        StreakService.computeStreak({'2026-01-10'}, today: DateTime(2026, 1, 10)),
        1,
      );
    });

    test('returns 7 for a full consecutive week ending today', () {
      final dates = {
        '2026-01-04',
        '2026-01-05',
        '2026-01-06',
        '2026-01-07',
        '2026-01-08',
        '2026-01-09',
        '2026-01-10',
      };
      expect(StreakService.computeStreak(dates, today: DateTime(2026, 1, 10)), 7);
    });

    test('stops at gap — returns 3 when there is a gap 4 days ago', () {
      // dates: 10, 9, 8 present — 7 missing — 4, 5, 6 present
      final dates = {
        '2026-01-04',
        '2026-01-05',
        '2026-01-06',
        '2026-01-08',
        '2026-01-09',
        '2026-01-10',
      };
      expect(StreakService.computeStreak(dates, today: DateTime(2026, 1, 10)), 3);
    });

    test('returns 0 when today is missing', () {
      expect(
        StreakService.computeStreak({'2026-01-09'}, today: DateTime(2026, 1, 10)),
        0,
      );
    });

    test('future date in set does not break streak — only today and future date present', () {
      // dates: today (2026-01-10) + future date (2026-01-15)
      // since we only walk backward, the future date is never visited
      final dates = {
        '2026-01-10',
        '2026-01-15',
      };
      expect(
        StreakService.computeStreak(dates, today: DateTime(2026, 1, 10)),
        1,
      );
    });
  });
}
