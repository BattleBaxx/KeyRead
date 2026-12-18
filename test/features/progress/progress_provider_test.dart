import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/features/progress/progress_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Database raw;
  late UserDatabase db;

  setUp(() async {
    raw = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (database, version) async {
          await database.execute(UserDatabase.createBookmarksTableSql);
          await database.execute(UserDatabase.createHistoryTableSql);
          await database.execute(UserDatabase.createActivityDaysTableSql);
          await database.execute(UserDatabase.createPracticeProgressTableSql);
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
      expect(stats.wordsMastered, 0);
      expect(stats.currentStreak, 0);
      expect(stats.bestStreak, 0);
      expect(stats.totalActiveDays, 0);
      expect(stats.weekActivity, hasLength(7));
      expect(stats.weekActivity.every((v) => v == false), isTrue);
      expect(stats.last30Days, hasLength(30));
      expect(stats.last30Days.every((v) => v == false), isTrue);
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

    test('counts mastered words with streak >= 2', () async {
      await db.recordPracticeResult('island', gotIt: true);
      await db.recordPracticeResult('castle', gotIt: true);
      await db.recordPracticeResult('castle', gotIt: true);
      await db.recordPracticeResult('receipt', gotIt: true);
      await db.recordPracticeResult('receipt', gotIt: true);
      await db.recordPracticeResult('receipt', gotIt: true);

      final stats = await buildProgressStats(db);
      expect(stats.wordsMastered, 2);

      // Missing a mastered word resets its streak and drops mastered count.
      await db.recordPracticeResult('castle', gotIt: false);
      final updated = await buildProgressStats(db);
      expect(updated.wordsMastered, 1);
    });

    test('computes weekActivity cleanly across DST spring-forward boundary',
        () async {
      // 2026-03-10 is Tuesday; Monday is 2026-03-09 (after US DST on 2026-03-08).
      await raw.insert(UserDatabase.activityDaysTable, {'date': '2026-03-08'});
      await raw.insert(UserDatabase.activityDaysTable, {'date': '2026-03-09'});
      await raw.insert(UserDatabase.activityDaysTable, {'date': '2026-03-10'});

      final stats = await buildProgressStats(
        db,
        today: DateTime(2026, 3, 10, 0, 30),
      );

      expect(stats.currentStreak, 3);
      expect(stats.bestStreak, 3);
      expect(stats.totalActiveDays, 3);
      expect(
        stats.weekActivity,
        [true, true, false, false, false, false, false],
      );
      expect(stats.last30Days, hasLength(30));
      expect(stats.last30Days.sublist(27), [true, true, true]);
      expect(stats.last30Days.sublist(0, 27).every((v) => !v), isTrue);
    });

    test('computes bestStreak across historical runs and builds last30Days',
        () async {
      // Earlier 5-day run (outside current streak)
      for (final d in [
        '2026-02-15',
        '2026-02-16',
        '2026-02-17',
        '2026-02-18',
        '2026-02-19',
      ]) {
        await raw.insert(UserDatabase.activityDaysTable, {'date': d});
      }
      // Recent 2-day run ending today (2026-03-10)
      await raw.insert(UserDatabase.activityDaysTable, {'date': '2026-03-09'});
      await raw.insert(UserDatabase.activityDaysTable, {'date': '2026-03-10'});

      final stats = await buildProgressStats(
        db,
        today: DateTime(2026, 3, 10),
      );

      expect(stats.currentStreak, 2);
      expect(stats.bestStreak, 5);
      expect(stats.totalActiveDays, 7);
      expect(stats.last30Days, hasLength(30));
      expect(stats.last30Days[29], isTrue); // 2026-03-10
      expect(stats.last30Days[28], isTrue); // 2026-03-09
      expect(stats.last30Days.where((active) => active).length, 7);
    });
  });
}
