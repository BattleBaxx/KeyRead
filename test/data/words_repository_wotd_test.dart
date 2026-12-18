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

  tearDown(() async => db.close());

  group('getFilteredWordCount', () {
    test('excludes short words (< 5 chars)', () async {
      // "bat" (3 chars) and "read" (4 chars) are excluded
      final count = await repository.getFilteredWordCount();
      expect(count, equals(2)); // only "planet" and "simple" pass
    });

    test('excludes hyphenated words', () async {
      final count = await repository.getFilteredWordCount();
      expect(count, equals(2)); // "well-done" is excluded
    });

    test('excludes words with spaces', () async {
      final count = await repository.getFilteredWordCount();
      expect(count, equals(2)); // "ice cream" is excluded
    });
  });

  group('getFilteredWordAtOffset', () {
    test('returns the word at offset 0', () async {
      final entry = await repository.getFilteredWordAtOffset(0);
      expect(entry, isNotNull);
      expect(['planet', 'simple'], contains(entry!.word));
    });

    test('returns the word at offset 1', () async {
      final entry = await repository.getFilteredWordAtOffset(1);
      expect(entry, isNotNull);
      expect(['planet', 'simple'], contains(entry!.word));
    });

    test('offset 0 and 1 return different words', () async {
      final a = await repository.getFilteredWordAtOffset(0);
      final b = await repository.getFilteredWordAtOffset(1);
      expect(a!.word, isNot(equals(b!.word)));
    });

    test('returns null for out-of-range offset', () async {
      final entry = await repository.getFilteredWordAtOffset(9999);
      expect(entry, isNull);
    });

    test('includes chunks for the returned entry', () async {
      final entry = await repository.getFilteredWordAtOffset(0);
      expect(entry!.chunks, isNotEmpty);
    });
  });

  group('getWordById', () {
    test('returns the matching entry with chunks', () async {
      final id = await db.insert('entries', {
        'word': 'castle',
        'heteronym_label': null,
        'full_ipa': 'ˈkæsəl',
        'simple_meaning': 'a large medieval building',
        'meaning_ipa': 'ə lɑːrdʒ ˌmiːdiːɪvəl ˈbɪldɪŋ',
      });
      await db.insert('chunks', {
        'entry_id': id,
        'chunk_order': 0,
        'written': 'cas',
        'display': 'cas',
        'ipa': 'kæ',
        'is_tricky': 0,
      });
      await db.insert('chunks', {
        'entry_id': id,
        'chunk_order': 1,
        'written': 'tle',
        'display': 't[le]',
        'ipa': 'əl',
        'is_tricky': 1,
        'tip': 'silent le',
        'tip_ipa': 'əl',
      });

      final entry = await repository.getWordById(id);

      expect(entry, isNotNull);
      expect(entry!.word, equals('castle'));
      expect(entry.chunks, hasLength(2));
      expect(entry.chunks.map((c) => c.written).toList(), ['cas', 'tle']);
    });

    test('returns null for a non-existent id', () async {
      expect(await repository.getWordById(999999), isNull);
    });
  });
}

Future<void> _seed(Database db) async {
  // Passes filter: 6 chars, no hyphen, no space
  final planetId = await db.insert('entries', {
    'word': 'planet',
    'heteronym_label': null,
    'full_ipa': 'ˈplænɪt',
    'simple_meaning': 'a large body orbiting a star',
    'meaning_ipa': 'ə lɑːrdʒ ˈbɒdi ˈɔːrbɪtɪŋ ə stɑːr',
  });
  await db.insert('chunks', {
    'entry_id': planetId,
    'chunk_order': 0,
    'written': 'plan',
    'display': 'plan',
    'ipa': 'plæn',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': planetId,
    'chunk_order': 1,
    'written': 'et',
    'display': 'et',
    'ipa': 'ɪt',
    'is_tricky': 0,
  });

  // Passes filter: 6 chars, no hyphen, no space
  final simpleId = await db.insert('entries', {
    'word': 'simple',
    'heteronym_label': null,
    'full_ipa': 'ˈsɪmpəl',
    'simple_meaning': 'easy to understand',
    'meaning_ipa': 'ˈiːzi tuː ˌʌndərˈstænd',
  });
  await db.insert('chunks', {
    'entry_id': simpleId,
    'chunk_order': 0,
    'written': 'sim',
    'display': 'sim',
    'ipa': 'sɪm',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': simpleId,
    'chunk_order': 1,
    'written': 'ple',
    'display': 'p[le]',
    'ipa': 'pəl',
    'is_tricky': 0,
  });

  // Excluded: 3 chars (too short)
  await db.insert('entries', {
    'word': 'bat',
    'heteronym_label': null,
    'full_ipa': 'bæt',
    'simple_meaning': 'a flying mammal',
    'meaning_ipa': 'ə ˈflaɪɪŋ ˈmæməl',
  });

  // Excluded: 4 chars (too short)
  await db.insert('entries', {
    'word': 'read',
    'heteronym_label': null,
    'full_ipa': 'riːd',
    'simple_meaning': 'to look at words',
    'meaning_ipa': 'tuː lʊk æt wɜːrdz',
  });

  // Excluded: contains hyphen
  await db.insert('entries', {
    'word': 'well-done',
    'heteronym_label': null,
    'full_ipa': 'wɛl dʌn',
    'simple_meaning': 'cooked thoroughly',
    'meaning_ipa': 'kʊkt ˈθʌrəli',
  });

  // Excluded: contains space
  await db.insert('entries', {
    'word': 'ice cream',
    'heteronym_label': null,
    'full_ipa': 'aɪs kriːm',
    'simple_meaning': 'a frozen dessert',
    'meaning_ipa': 'ə ˈfrəʊzən dɪˈzɜːrt',
  });
}
