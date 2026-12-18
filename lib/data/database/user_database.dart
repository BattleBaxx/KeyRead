import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Persists user bookmarks, recent history, and daily activity in a dedicated
/// `user_data.db`.
///
/// This is kept separate from the read-only bundled `words.db` so that app
/// updates can replace `words.db` without ever touching user state.
class UserDatabase {
  /// Creates a [UserDatabase].
  ///
  /// When [database] is supplied it is used directly (useful for tests);
  /// otherwise [open] provisions a new `user_data.db` in the app databases
  /// directory.
  UserDatabase({Database? database})
      : _openFuture = database != null ? Future<Database>.value(database) : null;

  /// File name used on disk (`<databasesPath>/user_data.db`).
  static const String fileName = 'user_data.db';

  /// Name of the bookmarks table.
  static const String bookmarksTable = 'bookmarks';

  /// Name of the history table.
  static const String historyTable = 'history';

  /// Name of the activity days table.
  static const String activityDaysTable = 'activity_days';

  /// DDL for the bookmarks table.
  static const String createBookmarksTableSql =
      'CREATE TABLE bookmarks (word TEXT PRIMARY KEY, created_at INTEGER NOT NULL)';

  /// DDL for the history table.
  static const String createHistoryTableSql =
      'CREATE TABLE history (word TEXT PRIMARY KEY, last_viewed_at INTEGER NOT NULL)';

  /// DDL for the activity days table.
  static const String createActivityDaysTableSql =
      'CREATE TABLE activity_days (date TEXT PRIMARY KEY)';

  Future<Database>? _openFuture;

  /// Opens the user database, creating its tables on first run.
  ///
  /// Concurrent callers all await the same [Future], preventing duplicate
  /// database instances from being opened and leaked.
  ///
  /// Version history:
  /// - v1: bookmarks, history
  /// - v2: added activity_days
  Future<Database> open() => _openFuture ??= _open();

  Future<Database> _open() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, fileName);
    return openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(createBookmarksTableSql);
        await db.execute(createHistoryTableSql);
        await db.execute(createActivityDaysTableSql);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(createActivityDaysTableSql);
        }
      },
    );
  }

  /// Closes the underlying database if it is open.
  Future<void> close() async {
    final future = _openFuture;
    _openFuture = null;
    if (future == null) return;
    final database = await future;
    await database.close();
  }

  /// Toggles [word]'s bookmark state.
  ///
  /// Returns the new state: `true` when the word is now bookmarked, `false`
  /// when it was removed.
  ///
  /// The delete-then-insert pair is wrapped in a transaction so concurrent
  /// toggles for the same word cannot both see `removed == 0` and double-
  /// insert.
  Future<bool> toggleBookmark(String word) async {
    final db = await open();
    return db.transaction<bool>((txn) async {
      final removed = await txn.delete(
        bookmarksTable,
        where: 'word = ?',
        whereArgs: [word],
      );
      if (removed > 0) return false;

      await txn.insert(
        bookmarksTable,
        {'word': word, 'created_at': DateTime.now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return true;
    });
  }

  /// Whether [word] is currently bookmarked.
  Future<bool> isBookmarked(String word) async {
    final db = await open();
    final rows = await db.query(
      bookmarksTable,
      columns: ['word'],
      where: 'word = ?',
      whereArgs: [word],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// All bookmarked words, most recently bookmarked first.
  Future<List<String>> getBookmarks() async {
    final db = await open();
    final rows = await db.query(
      bookmarksTable,
      columns: ['word'],
      orderBy: 'created_at DESC',
    );
    return rows.map((row) => row['word'] as String).toList();
  }

  /// Records that [word] was viewed, creating or refreshing its history entry.
  Future<void> recordHistory(String word) async {
    final db = await open();
    await db.insert(
      historyTable,
      {'word': word, 'last_viewed_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Most recently viewed words, newest first, up to [limit] entries.
  Future<List<String>> getRecentHistory({int limit = 20}) async {
    final db = await open();
    final rows = await db.query(
      historyTable,
      columns: ['word'],
      orderBy: 'last_viewed_at DESC',
      limit: limit,
    );
    return rows.map((row) => row['word'] as String).toList();
  }

  /// Records that the app was opened today.
  ///
  /// Uses INSERT OR IGNORE so calling this multiple times on the same day
  /// is a safe no-op.
  Future<void> recordAppOpen() async {
    final db = await open();
    final today = _todayKey();
    await db.rawInsert(
      'INSERT OR IGNORE INTO $activityDaysTable (date) VALUES (?)',
      [today],
    );
  }

  /// Returns all stored activity dates as a set of YYYY-MM-DD strings.
  Future<Set<String>> getAllActivityDates() async {
    final db = await open();
    final rows = await db.query(activityDaysTable, columns: ['date']);
    return rows.map((row) => row['date'] as String).toSet();
  }

  /// Removes all entries from the history table.
  Future<void> clearHistory() async {
    final db = await open();
    await db.delete(historyTable);
  }

  /// Removes all entries from the bookmarks table.
  Future<void> clearBookmarks() async {
    final db = await open();
    await db.delete(bookmarksTable);
  }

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

  static String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }
}

/// Opens `user_data.db` and keeps the [UserDatabase] alive for the app's
/// lifetime.
final userDatabaseProvider =
    AsyncNotifierProvider<UserDatabaseNotifier, UserDatabase>(
  UserDatabaseNotifier.new,
);

/// Riverpod notifier that owns the singleton [UserDatabase].
class UserDatabaseNotifier extends AsyncNotifier<UserDatabase> {
  @override
  Future<UserDatabase> build() async {
    final userDatabase = UserDatabase();
    await userDatabase.open();
    ref.onDispose(userDatabase.close);
    return userDatabase;
  }
}
