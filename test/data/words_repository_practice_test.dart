import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/repositories/words_repository.dart';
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
    // Seed 5 words that pass the filtered query (length 5-12, no hyphens, no spaces).
    for (final word in ['apple', 'mango', 'grape', 'peach', 'melon']) {
      await db.insert('entries', {
        'word': word,
        'heteronym_label': null,
        'full_ipa': word,
        'simple_meaning': 'a $word',
        'meaning_ipa': word,
      });
    }
    repository = WordsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('getRandomFilteredWords', () {
    test('returns exactly count entries when pool is large enough', () async {
      final results = await repository.getRandomFilteredWords(3);
      expect(results, hasLength(3));
    });

    test('returns no duplicate words', () async {
      final results = await repository.getRandomFilteredWords(5);
      final words = results.map((e) => e.word).toList();
      expect(words.toSet().length, words.length);
    });

    test('returns at most pool size when count exceeds pool', () async {
      final results = await repository.getRandomFilteredWords(100);
      expect(results.length, lessThanOrEqualTo(5));
    });

    test('returns empty list for empty pool', () async {
      await db.delete('entries');
      final results = await repository.getRandomFilteredWords(3);
      expect(results, isEmpty);
    });
  });
}
