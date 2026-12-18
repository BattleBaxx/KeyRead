import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/wotd/wotd_service.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const createEntriesSql = '''
    CREATE TABLE entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word TEXT NOT NULL,
      heteronym_label TEXT,
      full_ipa TEXT NOT NULL,
      simple_meaning TEXT NOT NULL,
      meaning_ipa TEXT NOT NULL
    )
  ''';
  const createChunksSql = '''
    CREATE TABLE chunks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      entry_id INTEGER NOT NULL REFERENCES entries(id),
      chunk_order INTEGER NOT NULL,
      written TEXT NOT NULL,
      display TEXT NOT NULL,
      ipa TEXT NOT NULL,
      is_tricky INTEGER NOT NULL DEFAULT 0,
      tip TEXT,
      tip_ipa TEXT
    )
  ''';

  late Database db;
  late WordsRepository repository;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          await database.execute(createEntriesSql);
          await database.execute(createChunksSql);
        },
      ),
    );
    // Seed three words that pass the filter (5–12 chars, no hyphen/space).
    for (final word in ['planet', 'simple', 'castle']) {
      final id = await db.insert('entries', {
        'word': word,
        'heteronym_label': null,
        'full_ipa': word,
        'simple_meaning': 'a $word meaning',
        'meaning_ipa': word,
      });
      await db.insert('chunks', {
        'entry_id': id,
        'chunk_order': 0,
        'written': word,
        'display': word,
        'ipa': word,
        'is_tricky': 0,
      });
    }
    repository = WordsRepository(db);
  });

  tearDown(() async => db.close());

  group('WotdService.getWordOfTheDay', () {
    test('returns a non-null entry on first call', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = WotdService(repository, prefs);

      final entry = await service.getWordOfTheDay();

      expect(entry, isNotNull);
    });

    test('returns the same entry on a second call (cache hit)', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = WotdService(repository, prefs);

      final first = await service.getWordOfTheDay();
      final second = await service.getWordOfTheDay();

      expect(second?.id, equals(first?.id));
    });

    test('writes wotd_date and wotd_word_id to prefs after first call', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = WotdService(repository, prefs);

      final entry = await service.getWordOfTheDay();

      expect(prefs.getString('wotd_date'), isNotNull);
      expect(prefs.getInt('wotd_word_id'), equals(entry?.id));
    });

    test('re-picks when cached date is stale', () async {
      SharedPreferences.setMockInitialValues({
        'wotd_date': '2000-01-01',
        'wotd_word_id': 999999,
      });
      final prefs = await SharedPreferences.getInstance();
      final service = WotdService(repository, prefs);

      final entry = await service.getWordOfTheDay();

      expect(entry, isNotNull);
      expect(prefs.getString('wotd_date'), isNot(equals('2000-01-01')));
    });

    test('returns null when the database is empty', () async {
      await db.delete('chunks');
      await db.delete('entries');
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = WotdService(repository, prefs);

      final entry = await service.getWordOfTheDay();

      expect(entry, isNull);
    });
  });
}
