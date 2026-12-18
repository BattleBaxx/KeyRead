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
    await _seed(db);
    repository = WordsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('getWordsByPattern', () {
    test('returns matching entries with ordered chunks', () async {
      final results = await repository.getWordsByPattern(
        "chunks.display LIKE '%[k]%' AND LOWER(chunks.written) LIKE 'kn%'",
      );

      expect(results.map((e) => e.word).toList(), ['know', 'knight']);
      final know = results.first;
      expect(know.chunks.map((c) => c.chunkOrder).toList(), [0, 1]);
      expect(know.chunks.map((c) => c.written).toList(), ['kn', 'ow']);
    });

    test('deduplicates entries with multiple matching chunks', () async {
      final results = await repository.getWordsByPattern(
        "LOWER(chunks.tip) LIKE '%p h sounds like f%'",
      );

      // 'photograph' has two matching PH chunks but must appear only once.
      expect(results.map((e) => e.word).toList(), ['phone', 'photograph']);
    });

    test('orders shortest word first then by id', () async {
      final results = await repository.getWordsByPattern(
        "chunks.display LIKE '%[k]%' AND LOWER(chunks.written) LIKE 'kn%'",
      );

      expect(results.first.word.length, lessThanOrEqualTo(results.last.word.length));
      expect(results.map((e) => e.word).toList(), ['know', 'knight']);
    });

    test('respects limit', () async {
      final results = await repository.getWordsByPattern(
        "chunks.display LIKE '%[k]%' AND LOWER(chunks.written) LIKE 'kn%'",
        limit: 1,
      );

      expect(results, hasLength(1));
      expect(results.first.word, 'know');
    });

    test('returns empty list for limit <= 0', () async {
      expect(
        await repository.getWordsByPattern('chunks.is_tricky = 1', limit: 0),
        isEmpty,
      );
      expect(
        await repository.getWordsByPattern('chunks.is_tricky = 1', limit: -5),
        isEmpty,
      );
    });
  });
}

Future<void> _seed(Database db) async {
  // 'knight' inserted before 'know' to verify shortest-first ordering.
  final knightId = await db.insert('entries', {
    'word': 'knight',
    'heteronym_label': null,
    'full_ipa': 'naɪt',
    'simple_meaning': 'a soldier in armor',
    'meaning_ipa': 'naɪt',
  });
  await db.insert('chunks', {
    'entry_id': knightId,
    'chunk_order': 1,
    'written': 'ight',
    'display': 'i[gh]t',
    'ipa': 'aɪt',
    'is_tricky': 1,
  });
  await db.insert('chunks', {
    'entry_id': knightId,
    'chunk_order': 0,
    'written': 'kn',
    'display': '[k]n',
    'ipa': 'n',
    'is_tricky': 1,
  });

  final knowId = await db.insert('entries', {
    'word': 'know',
    'heteronym_label': null,
    'full_ipa': 'noʊ',
    'simple_meaning': 'to be aware of',
    'meaning_ipa': 'noʊ',
  });
  // Insert chunks out of order to verify ORDER BY chunk_order ASC.
  await db.insert('chunks', {
    'entry_id': knowId,
    'chunk_order': 1,
    'written': 'ow',
    'display': 'ow',
    'ipa': 'oʊ',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': knowId,
    'chunk_order': 0,
    'written': 'kn',
    'display': '[k]n',
    'ipa': 'n',
    'is_tricky': 1,
  });

  // 'photograph' with two PH chunks matching the same clause.
  final photoId = await db.insert('entries', {
    'word': 'photograph',
    'heteronym_label': null,
    'full_ipa': 'ˈfoʊtəɡræf',
    'simple_meaning': 'a picture made by a camera',
    'meaning_ipa': 'ˈfoʊtəɡræf',
  });
  await db.insert('chunks', {
    'entry_id': photoId,
    'chunk_order': 0,
    'written': 'ph',
    'display': 'ph',
    'ipa': 'f',
    'is_tricky': 1,
    'tip': 'P H sounds like F',
  });
  await db.insert('chunks', {
    'entry_id': photoId,
    'chunk_order': 1,
    'written': 'otogra',
    'display': 'otogra',
    'ipa': 'oʊtəɡræ',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': photoId,
    'chunk_order': 2,
    'written': 'ph',
    'display': 'ph',
    'ipa': 'f',
    'is_tricky': 1,
    'tip': 'P H sounds like F',
  });

  final phoneId = await db.insert('entries', {
    'word': 'phone',
    'heteronym_label': null,
    'full_ipa': 'foʊn',
    'simple_meaning': 'a device for calling people',
    'meaning_ipa': 'foʊn',
  });
  await db.insert('chunks', {
    'entry_id': phoneId,
    'chunk_order': 0,
    'written': 'ph',
    'display': 'ph',
    'ipa': 'f',
    'is_tricky': 1,
    'tip': 'P H sounds like F',
  });
  await db.insert('chunks', {
    'entry_id': phoneId,
    'chunk_order': 1,
    'written': 'one',
    'display': 'one',
    'ipa': 'oʊn',
    'is_tricky': 0,
  });

  // Unrelated entry that should not match either clause.
  final catId = await db.insert('entries', {
    'word': 'cat',
    'heteronym_label': null,
    'full_ipa': 'kæt',
    'simple_meaning': 'a small animal',
    'meaning_ipa': 'kæt',
  });
  await db.insert('chunks', {
    'entry_id': catId,
    'chunk_order': 0,
    'written': 'cat',
    'display': 'cat',
    'ipa': 'kæt',
    'is_tricky': 0,
  });
}
