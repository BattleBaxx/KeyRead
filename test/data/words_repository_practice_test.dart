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

  group('getRandomTrickyWords', () {
    setUp(() async {
      final rows = await db.query('entries', columns: ['id', 'word']);
      final idByWord = {
        for (final row in rows) row['word'] as String: row['id'] as int,
      };
      // 'apple' has 2 tricky chunks (tests distinct entry results) and 1 normal chunk.
      await db.insert('chunks', {
        'entry_id': idByWord['apple'],
        'chunk_order': 0,
        'written': 'ap',
        'display': 'ap',
        'ipa': 'æp',
        'is_tricky': 1,
      });
      await db.insert('chunks', {
        'entry_id': idByWord['apple'],
        'chunk_order': 1,
        'written': 'p',
        'display': '[p]',
        'ipa': '',
        'is_tricky': 1,
      });
      await db.insert('chunks', {
        'entry_id': idByWord['apple'],
        'chunk_order': 2,
        'written': 'le',
        'display': 'le',
        'ipa': 'əl',
        'is_tricky': 0,
      });
      // 'mango' has 1 tricky chunk.
      await db.insert('chunks', {
        'entry_id': idByWord['mango'],
        'chunk_order': 0,
        'written': 'man',
        'display': 'man',
        'ipa': 'mæn',
        'is_tricky': 1,
      });
      // 'grape' has only non-tricky chunks.
      await db.insert('chunks', {
        'entry_id': idByWord['grape'],
        'chunk_order': 0,
        'written': 'grape',
        'display': 'grape',
        'ipa': 'ɡɹeɪp',
        'is_tricky': 0,
      });
      // Short tricky word (< 5 chars) must be filtered out.
      final shortId = await db.insert('entries', {
        'word': 'cat',
        'heteronym_label': null,
        'full_ipa': 'kæt',
        'simple_meaning': 'a cat',
        'meaning_ipa': 'kæt',
      });
      await db.insert('chunks', {
        'entry_id': shortId,
        'chunk_order': 0,
        'written': 'cat',
        'display': 'cat',
        'ipa': 'kæt',
        'is_tricky': 1,
      });
      // Hyphenated tricky word must be filtered out.
      final hyphenId = await db.insert('entries', {
        'word': 'co-op',
        'heteronym_label': null,
        'full_ipa': 'koʊɑp',
        'simple_meaning': 'a co-op',
        'meaning_ipa': 'koʊɑp',
      });
      await db.insert('chunks', {
        'entry_id': hyphenId,
        'chunk_order': 0,
        'written': 'co-op',
        'display': 'co-op',
        'ipa': 'koʊɑp',
        'is_tricky': 1,
      });
    });

    test('returns only distinct filtered words with at least one tricky chunk',
        () async {
      final results = await repository.getRandomTrickyWords(10);
      final words = results.map((e) => e.word).toSet();
      expect(results, hasLength(2));
      expect(words, {'apple', 'mango'});

      final apple = results.firstWhere((e) => e.word == 'apple');
      expect(apple.chunks, hasLength(3));
      expect(apple.chunks.any((c) => c.isTricky), isTrue);
    });

    test('respects count limit and returns empty for non-positive count',
        () async {
      expect(await repository.getRandomTrickyWords(0), isEmpty);
      expect(await repository.getRandomTrickyWords(-2), isEmpty);
      expect(await repository.getRandomTrickyWords(1), hasLength(1));
    });

    test('returns empty list when no tricky chunks exist', () async {
      await db.delete('chunks');
      final results = await repository.getRandomTrickyWords(5);
      expect(results, isEmpty);
    });
  });
}
