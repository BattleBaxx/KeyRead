import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late UserDatabase userDb;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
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
    userDb = UserDatabase(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  group('bookmarks', () {
    test('toggleBookmark adds then removes a bookmark', () async {
      expect(await userDb.isBookmarked('read'), isFalse);

      expect(await userDb.toggleBookmark('read'), isTrue);
      expect(await userDb.isBookmarked('read'), isTrue);

      expect(await userDb.toggleBookmark('read'), isFalse);
      expect(await userDb.isBookmarked('read'), isFalse);
    });

    test('getBookmarks returns words most-recently-bookmarked first', () async {
      await db.insert(UserDatabase.bookmarksTable, {
        'word': 'one',
        'created_at': 1000,
      });
      await db.insert(UserDatabase.bookmarksTable, {
        'word': 'two',
        'created_at': 2000,
      });
      await db.insert(UserDatabase.bookmarksTable, {
        'word': 'three',
        'created_at': 3000,
      });

      expect(await userDb.getBookmarks(), ['three', 'two', 'one']);
    });
  });

  group('history', () {
    test('getRecentHistory returns newest first and respects limit', () async {
      await db.insert(UserDatabase.historyTable, {
        'word': 'a',
        'last_viewed_at': 1000,
      });
      await db.insert(UserDatabase.historyTable, {
        'word': 'b',
        'last_viewed_at': 3000,
      });
      await db.insert(UserDatabase.historyTable, {
        'word': 'c',
        'last_viewed_at': 2000,
      });

      expect(await userDb.getRecentHistory(), ['b', 'c', 'a']);
      expect(await userDb.getRecentHistory(limit: 2), ['b', 'c']);
    });

    test('recordHistory upserts a word without duplicating it', () async {
      // Seed deterministic timestamps far in the past so that recordHistory's
      // "now" always wins the ordering.
      await db.insert(UserDatabase.historyTable, {
        'word': 'read',
        'last_viewed_at': 1000,
      });
      await db.insert(UserDatabase.historyTable, {
        'word': 'wind',
        'last_viewed_at': 2000,
      });

      // Re-viewing "read" updates its timestamp and moves it to the top
      // without inserting a duplicate row.
      await userDb.recordHistory('read');

      final history = await userDb.getRecentHistory();
      expect(history, ['read', 'wind']);
      expect(history, hasLength(2));
    });
  });

  group('clear', () {
    test('clearHistory deletes all history rows', () async {
      await db.insert(UserDatabase.historyTable,
          {'word': 'apple', 'last_viewed_at': 1000});
      await db.insert(UserDatabase.historyTable,
          {'word': 'banana', 'last_viewed_at': 2000});

      expect(await userDb.getRecentHistory(), hasLength(2));
      await userDb.clearHistory();
      expect(await userDb.getRecentHistory(), isEmpty);
    });

    test('clearBookmarks deletes all bookmark rows', () async {
      await db.insert(UserDatabase.bookmarksTable,
          {'word': 'apple', 'created_at': 1000});
      await db.insert(UserDatabase.bookmarksTable,
          {'word': 'banana', 'created_at': 2000});

      expect(await userDb.getBookmarks(), hasLength(2));
      await userDb.clearBookmarks();
      expect(await userDb.getBookmarks(), isEmpty);
    });
  });

  group('count methods', () {
    test('getHistoryCount returns 0 for empty table', () async {
      expect(await userDb.getHistoryCount(), 0);
    });

    test('getHistoryCount returns correct count', () async {
      await userDb.recordHistory('apple');
      await userDb.recordHistory('banana');
      await userDb.recordHistory('cherry');
      expect(await userDb.getHistoryCount(), 3);
    });

    test('getHistoryCount deduplicates re-viewed words', () async {
      await userDb.recordHistory('apple');
      await userDb.recordHistory('apple'); // same word again
      expect(await userDb.getHistoryCount(), 1);
    });

    test('getBookmarkCount returns 0 for empty table', () async {
      expect(await userDb.getBookmarkCount(), 0);
    });

    test('getBookmarkCount returns correct count', () async {
      await userDb.toggleBookmark('apple');
      await userDb.toggleBookmark('banana');
      expect(await userDb.getBookmarkCount(), 2);
    });

    test('getBookmarkCount decreases after unbookmark', () async {
      await userDb.toggleBookmark('apple');
      await userDb.toggleBookmark('banana');
      await userDb.toggleBookmark('apple'); // un-bookmark
      expect(await userDb.getBookmarkCount(), 1);
    });
  });

  group('practice progress (SRS & mastery)', () {
    test('recordPracticeResult follows 1d, 3d, 7d, 14d intervals', () async {
      final t0 = DateTime.utc(2026, 5, 1, 12);

      // Streak 1 -> +1 day
      await userDb.recordPracticeResult('  Island ', gotIt: true, now: t0);
      var rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['island'],
      );
      expect(rows, hasLength(1));
      expect(rows.first['correct_count'], 1);
      expect(rows.first['miss_count'], 0);
      expect(rows.first['streak'], 1);
      expect(
        rows.first['next_review_at'],
        t0.add(const Duration(days: 1)).millisecondsSinceEpoch,
      );
      expect(rows.first['last_reviewed_at'], t0.millisecondsSinceEpoch);

      // Streak 2 -> +3 days
      final t1 = t0.add(const Duration(days: 1));
      await userDb.recordPracticeResult('island', gotIt: true, now: t1);
      rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['island'],
      );
      expect(rows.first['correct_count'], 2);
      expect(rows.first['streak'], 2);
      expect(
        rows.first['next_review_at'],
        t1.add(const Duration(days: 3)).millisecondsSinceEpoch,
      );

      // Streak 3 -> +7 days
      final t2 = t1.add(const Duration(days: 3));
      await userDb.recordPracticeResult('island', gotIt: true, now: t2);
      rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['island'],
      );
      expect(rows.first['correct_count'], 3);
      expect(rows.first['streak'], 3);
      expect(
        rows.first['next_review_at'],
        t2.add(const Duration(days: 7)).millisecondsSinceEpoch,
      );

      // Streak 4 -> +14 days
      final t3 = t2.add(const Duration(days: 7));
      await userDb.recordPracticeResult('island', gotIt: true, now: t3);
      rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['island'],
      );
      expect(rows.first['correct_count'], 4);
      expect(rows.first['streak'], 4);
      expect(
        rows.first['next_review_at'],
        t3.add(const Duration(days: 14)).millisecondsSinceEpoch,
      );

      // Streak 5 -> still +14 days
      final t4 = t3.add(const Duration(days: 14));
      await userDb.recordPracticeResult('island', gotIt: true, now: t4);
      rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['island'],
      );
      expect(rows.first['correct_count'], 5);
      expect(rows.first['streak'], 5);
      expect(
        rows.first['next_review_at'],
        t4.add(const Duration(days: 14)).millisecondsSinceEpoch,
      );
    });

    test('recordPracticeResult miss resets streak to 0 and makes word due now',
        () async {
      final t0 = DateTime.utc(2026, 5, 1, 12);
      await userDb.recordPracticeResult('castle', gotIt: true, now: t0);
      await userDb.recordPracticeResult('castle', gotIt: true, now: t0);

      final tMiss = t0.add(const Duration(hours: 1));
      await userDb.recordPracticeResult('castle', gotIt: false, now: tMiss);

      final rows = await db.query(
        UserDatabase.practiceProgressTable,
        where: 'word = ?',
        whereArgs: ['castle'],
      );
      expect(rows.first['correct_count'], 2);
      expect(rows.first['miss_count'], 1);
      expect(rows.first['streak'], 0);
      expect(rows.first['next_review_at'], tMiss.millisecondsSinceEpoch);
      expect(rows.first['last_reviewed_at'], tMiss.millisecondsSinceEpoch);
      expect(await userDb.getDueReviewWords(now: tMiss), ['castle']);
    });

    test('recordPracticeResult ignores empty or whitespace-only words',
        () async {
      await userDb.recordPracticeResult('   ', gotIt: true);
      final rows = await db.query(UserDatabase.practiceProgressTable);
      expect(rows, isEmpty);
    });

    test('getDueReviewWords orders by next_review_at ASC then miss_count DESC',
        () async {
      final now = DateTime.utc(2026, 5, 10, 12);
      final dueEarly = now.subtract(const Duration(days: 2));
      final dueNow = now;
      final dueFuture = now.add(const Duration(days: 1));

      await db.insert(UserDatabase.practiceProgressTable, {
        'word': 'low_miss',
        'correct_count': 0,
        'miss_count': 1,
        'streak': 0,
        'next_review_at': dueNow.millisecondsSinceEpoch,
        'last_reviewed_at': dueNow.millisecondsSinceEpoch,
      });
      await db.insert(UserDatabase.practiceProgressTable, {
        'word': 'high_miss',
        'correct_count': 0,
        'miss_count': 4,
        'streak': 0,
        'next_review_at': dueNow.millisecondsSinceEpoch,
        'last_reviewed_at': dueNow.millisecondsSinceEpoch,
      });
      await db.insert(UserDatabase.practiceProgressTable, {
        'word': 'oldest',
        'correct_count': 1,
        'miss_count': 0,
        'streak': 1,
        'next_review_at': dueEarly.millisecondsSinceEpoch,
        'last_reviewed_at': dueEarly.millisecondsSinceEpoch,
      });
      await db.insert(UserDatabase.practiceProgressTable, {
        'word': 'future',
        'correct_count': 2,
        'miss_count': 0,
        'streak': 2,
        'next_review_at': dueFuture.millisecondsSinceEpoch,
        'last_reviewed_at': now.millisecondsSinceEpoch,
      });

      expect(
        await userDb.getDueReviewWords(now: now),
        ['oldest', 'high_miss', 'low_miss'],
      );
      expect(
        await userDb.getDueReviewWords(limit: 2, now: now),
        ['oldest', 'high_miss'],
      );
    });

    test('getMasteredCount counts only words with streak >= 2', () async {
      final now = DateTime.utc(2026, 5, 1, 12);
      expect(await userDb.getMasteredCount(), 0);

      // streak 1 -> not mastered
      await userDb.recordPracticeResult('one', gotIt: true, now: now);
      // streak 2 -> mastered
      await userDb.recordPracticeResult('two', gotIt: true, now: now);
      await userDb.recordPracticeResult('two', gotIt: true, now: now);
      // streak 3 -> mastered
      await userDb.recordPracticeResult('three', gotIt: true, now: now);
      await userDb.recordPracticeResult('three', gotIt: true, now: now);
      await userDb.recordPracticeResult('three', gotIt: true, now: now);
      // streak 0 after miss -> not mastered
      await userDb.recordPracticeResult('missed', gotIt: false, now: now);

      expect(await userDb.getMasteredCount(), 2);
    });
  });
}
