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
        version: 2,
        onCreate: (database, version) async {
          await database.execute(UserDatabase.createBookmarksTableSql);
          await database.execute(UserDatabase.createHistoryTableSql);
          await database.execute(UserDatabase.createActivityDaysTableSql);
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
}
