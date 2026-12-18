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

    test('handles spring-forward and fall-back DST boundaries without skipping days', () {
      // Covers US spring-forward (2026-03-08) and non-midnight local time.
      final springDates = {
        '2026-03-07',
        '2026-03-08',
        '2026-03-09',
        '2026-03-10',
      };
      expect(
        StreakService.computeStreak(
          springDates,
          today: DateTime(2026, 3, 10, 0, 30),
        ),
        4,
      );

      // Covers US fall-back (2026-11-01) and late-evening local time.
      final fallDates = {
        '2026-10-31',
        '2026-11-01',
        '2026-11-02',
        '2026-11-03',
      };
      expect(
        StreakService.computeStreak(
          fallDates,
          today: DateTime(2026, 11, 3, 23, 45),
        ),
        4,
      );
    });
  });

  group('StreakService.computeLongestStreak', () {
    test('returns 0 for empty set', () {
      expect(StreakService.computeLongestStreak({}), 0);
    });

    test('returns 1 for a single valid date', () {
      expect(StreakService.computeLongestStreak({'2026-01-10'}), 1);
    });

    test('returns max run length across multiple unsorted runs', () {
      final dates = {
        '2026-01-01',
        '2026-01-02',
        // gap
        '2026-01-10',
        '2026-01-08',
        '2026-01-09',
        '2026-01-11',
        // gap
        '2026-01-20',
        '2026-01-21',
        '2026-01-22',
      };
      expect(StreakService.computeLongestStreak(dates), 4);
    });

    test('handles spring-forward and fall-back DST transitions', () {
      final springDates = {
        '2026-03-07',
        '2026-03-08',
        '2026-03-09',
        '2026-03-10',
      };
      expect(StreakService.computeLongestStreak(springDates), 4);

      final fallDates = {
        '2026-10-31',
        '2026-11-01',
        '2026-11-02',
        '2026-11-03',
        '2026-11-04',
      };
      expect(StreakService.computeLongestStreak(fallDates), 5);
    });

    test('ignores malformed and invalid calendar dates safely', () {
      expect(
        StreakService.computeLongestStreak({
          'not-a-date',
          '2026-13-01',
          '2026-02-30',
          '2026-00-10',
          '2026-1-5',
        }),
        0,
      );

      final mixed = {
        'bad-entry',
        '2026-02-31',
        '2026-01-05',
        '2026-01-06',
        '2026-01-07',
      };
      expect(StreakService.computeLongestStreak(mixed), 3);
    });
  });

  group('StreakService.buildRecentActivity', () {
    test('returns empty list when days <= 0', () {
      expect(
        StreakService.buildRecentActivity(
          {'2026-01-10'},
          today: DateTime(2026, 1, 10),
          days: 0,
        ),
        isEmpty,
      );
      expect(
        StreakService.buildRecentActivity(
          {'2026-01-10'},
          today: DateTime(2026, 1, 10),
          days: -5,
        ),
        isEmpty,
      );
    });

    test('returns 30 false entries for empty set', () {
      final result = StreakService.buildRecentActivity(
        {},
        today: DateTime(2026, 1, 30),
      );
      expect(result, hasLength(30));
      expect(result.every((active) => !active), isTrue);
    });

    test('orders oldest to today and excludes dates older than window', () {
      final dates = {
        '2026-01-01', // 30 days ago (excluded for days=30 ending 2026-01-31)
        '2026-01-02', // index 0 (29 days ago)
        '2026-01-15', // index 13
        '2026-01-31', // index 29 (today)
      };
      final result = StreakService.buildRecentActivity(
        dates,
        today: DateTime(2026, 1, 31, 22, 15),
      );
      expect(result, hasLength(30));
      expect(result[0], isTrue);
      expect(result[13], isTrue);
      expect(result[29], isTrue);
      expect(result.where((active) => active).length, 3);
    });

    test('handles DST spring-forward and fall-back transitions cleanly', () {
      final springDates = {'2026-03-07', '2026-03-08', '2026-03-09', '2026-03-10'};
      final spring = StreakService.buildRecentActivity(
        springDates,
        today: DateTime(2026, 3, 10, 0, 30),
        days: 5,
      );
      expect(spring, [false, true, true, true, true]);

      final fallDates = {'2026-10-31', '2026-11-01', '2026-11-02'};
      final fall = StreakService.buildRecentActivity(
        fallDates,
        today: DateTime(2026, 11, 3, 23, 45),
        days: 5,
      );
      expect(fall, [false, true, true, true, false]);
    });
  });
}
