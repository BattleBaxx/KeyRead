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

  group('getWord', () {
    test('returns all heteronym entries with ordered chunks', () async {
      final results = await repository.getWord('read');

      expect(results, hasLength(2));
      expect(
        results.map((e) => e.heteronymLabel).toList(),
        ['present tense', 'past tense'],
      );

      final present = results.firstWhere((e) => e.heteronymLabel == 'present tense');
      expect(present.fullIpa, 'riːd');
      expect(present.chunks.map((c) => c.written).toList(), ['r', 'ea', 'd']);
    });

    test('is case-insensitive', () async {
      final results = await repository.getWord('READ');
      expect(results, hasLength(2));
    });

    test('returns an empty list for an unknown word', () async {
      expect(await repository.getWord('zzzz'), isEmpty);
    });
  });

  group('chunk ordering and mapping', () {
    test('chunks are ordered by chunk_order ascending', () async {
      final results = await repository.getWord('read');
      final present = results.firstWhere((e) => e.heteronymLabel == 'present tense');

      // Seeded out of order (2, 0, 1); must come back as 0, 1, 2.
      expect(present.chunks.map((c) => c.chunkOrder).toList(), [0, 1, 2]);
      expect(present.chunks.map((c) => c.written).toList(), ['r', 'ea', 'd']);
    });

    test('maps is_tricky, tip and tip_ipa from the row', () async {
      final results = await repository.getWord('read');
      final present = results.firstWhere((e) => e.heteronymLabel == 'present tense');

      final r = present.chunks[0];
      final ea = present.chunks[1];
      final d = present.chunks[2];

      expect(r.isTricky, isFalse);
      expect(r.tip, isNull);
      expect(r.tipIpa, isNull);

      expect(ea.isTricky, isTrue);
      expect(ea.tip, 'long e sound');
      expect(ea.tipIpa, 'iː');

      expect(d.isTricky, isFalse);
    });
  });

  group('searchPrefix', () {
    test('returns distinct words ordered by length then alphabetically', () async {
      expect(
        await repository.searchPrefix('ba'),
        ['bat', 'back', 'ball', 'bath'],
      );
    });

    test('respects the limit argument', () async {
      expect(await repository.searchPrefix('ba', limit: 2), ['bat', 'back']);
    });

    test('deduplicates heteronym words', () async {
      expect(await repository.searchPrefix('re'), ['read']);
    });

    test('is case-insensitive', () async {
      expect(
        await repository.searchPrefix('BA'),
        ['bat', 'back', 'ball', 'bath'],
      );
    });
  });

  group('getWords (batch)', () {
    test('returns entries for all requested words', () async {
      final result = await repository.getWords(['read', 'bat']);
      expect(result.keys, containsAll(['read', 'bat']));
      expect(result['read'], hasLength(2));
      expect(result['bat'], hasLength(1));
    });

    test('is case-insensitive — keys are always lowercase', () async {
      final result = await repository.getWords(['READ', 'Bat']);
      expect(result.containsKey('read'), isTrue);
      expect(result.containsKey('bat'), isTrue);
    });

    test('omits unknown words from result map', () async {
      final result = await repository.getWords(['read', 'zzzz']);
      expect(result.containsKey('zzzz'), isFalse);
      expect(result['read'], hasLength(2));
    });

    test('returns empty map for empty input', () async {
      expect(await repository.getWords([]), isEmpty);
    });

    test('chunks are present and ordered', () async {
      final result = await repository.getWords(['read']);
      final entries = result['read']!;
      final present = entries.firstWhere((e) => e.heteronymLabel == 'present tense');
      expect(present.chunks.map((c) => c.chunkOrder).toList(), [0, 1, 2]);
    });
  });

  group('getRandomFilteredWords', () {
    test('returns entries from the filtered pool with their chunks', () async {
      // "island" (6 chars, no hyphen/space) passes the 5-12 filter.
      final results = await repository.getRandomFilteredWords(5);
      expect(results, hasLength(1));
      expect(results.first.word, 'island');
      expect(results.first.chunks.map((c) => c.written).toList(), ['is', 'land']);
    });

    test('returns at most count entries when pool is smaller than count', () async {
      // Only "island" passes the filter, so asking for 10 returns 1.
      final results = await repository.getRandomFilteredWords(10);
      expect(results, hasLength(1));
    });

    test('returns empty list for count <= 0', () async {
      expect(await repository.getRandomFilteredWords(0), isEmpty);
    });
  });
}

Future<void> _seed(Database db) async {
  final readPresentId = await db.insert('entries', {
    'word': 'read',
    'heteronym_label': 'present tense',
    'full_ipa': 'riːd',
    'simple_meaning': 'to look at and understand words',
    'meaning_ipa': 'tuː lʊk æt ænd ˌʌndərˈstænd wɜːrdz',
  });
  final readPastId = await db.insert('entries', {
    'word': 'read',
    'heteronym_label': 'past tense',
    'full_ipa': 'rɛd',
    'simple_meaning': 'looked at and understood words',
    'meaning_ipa': 'lʊkt æt ænd ˌʌndərˈstʊd wɜːrdz',
  });

  // "read" (present) chunks inserted out of order (2, 0, 1) on purpose.
  await db.insert('chunks', {
    'entry_id': readPresentId,
    'chunk_order': 2,
    'written': 'd',
    'display': 'd',
    'ipa': 'd',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': readPresentId,
    'chunk_order': 0,
    'written': 'r',
    'display': 'r',
    'ipa': 'r',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': readPresentId,
    'chunk_order': 1,
    'written': 'ea',
    'display': 'ea',
    'ipa': 'iː',
    'is_tricky': 1,
    'tip': 'long e sound',
    'tip_ipa': 'iː',
  });

  // "read" (past) chunks in order.
  await db.insert('chunks', {
    'entry_id': readPastId,
    'chunk_order': 0,
    'written': 'r',
    'display': 'r',
    'ipa': 'r',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': readPastId,
    'chunk_order': 1,
    'written': 'ea',
    'display': 'ea',
    'ipa': 'ɛ',
    'is_tricky': 1,
    'tip': 'short e sound',
    'tip_ipa': 'ɛ',
  });
  await db.insert('chunks', {
    'entry_id': readPastId,
    'chunk_order': 2,
    'written': 'd',
    'display': 'd',
    'ipa': 'd',
    'is_tricky': 0,
  });

  // Prefix-search words (no chunks required).
  for (final word in ['bat', 'back', 'ball', 'bath']) {
    await db.insert('entries', {
      'word': word,
      'heteronym_label': null,
      'full_ipa': word,
      'simple_meaning': 'a $word meaning',
      'meaning_ipa': word,
    });
  }

  // "island" — 6 chars, passes the 5-12 filter used by getRandomFilteredWords.
  final islandId = await db.insert('entries', {
    'word': 'island',
    'heteronym_label': null,
    'full_ipa': 'ˈaɪlənd',
    'simple_meaning': 'land surrounded by water',
    'meaning_ipa': 'lænd səˈraʊndɪd baɪ ˈwɔːtər',
  });
  await db.insert('chunks', {
    'entry_id': islandId,
    'chunk_order': 0,
    'written': 'is',
    'display': 'is',
    'ipa': 'aɪ',
    'is_tricky': 1,
    'tip': 'silent s',
    'tip_ipa': null,
  });
  await db.insert('chunks', {
    'entry_id': islandId,
    'chunk_order': 1,
    'written': 'land',
    'display': 'land',
    'ipa': 'lənd',
    'is_tricky': 0,
  });
}
