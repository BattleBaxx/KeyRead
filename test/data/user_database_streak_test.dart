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

  tearDown(() async => db.close());

  group('UserDatabase streak', () {
    test('recordAppOpen inserts today\'s date', () async {
      await userDb.recordAppOpen();
      final dates = await userDb.getAllActivityDates();
      expect(dates.length, 1);
    });

    test('recordAppOpen twice on the same day does not duplicate', () async {
      await userDb.recordAppOpen();
      await userDb.recordAppOpen();
      final dates = await userDb.getAllActivityDates();
      expect(dates.length, 1);
    });

    test('getAllActivityDates returns all stored dates', () async {
      await db.insert(UserDatabase.activityDaysTable, {'date': '2026-01-01'});
      await db.insert(UserDatabase.activityDaysTable, {'date': '2026-01-02'});
      final dates = await userDb.getAllActivityDates();
      expect(dates, containsAll(['2026-01-01', '2026-01-02']));
      expect(dates.length, 2);
    });

    test('getAllActivityDates returns empty set when table is empty', () async {
      final dates = await userDb.getAllActivityDates();
      expect(dates, isEmpty);
    });
  });
}
