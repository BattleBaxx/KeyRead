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

  group('getHeteronymGroups', () {
    test('groups entries by lowercase spelling shortest-first with chunks',
        () async {
      final groups = await repository.getHeteronymGroups();

      expect(groups, hasLength(3));
      // Shortest word first, then alphabetical: 'blue' (4), 'read' (4), 'present' (7).
      expect(groups[0].map((e) => e.word.toLowerCase()).toList(), [
        'blue',
        'blue',
      ]);
      expect(groups[1].map((e) => e.word.toLowerCase()).toList(), [
        'read',
        'read',
      ]);
      expect(groups[1].map((e) => e.heteronymLabel).toList(), [
        'present tense',
        'past tense',
      ]);
      expect(groups[1][0].chunks.map((c) => c.written).toList(), ['r', 'ead']);
      expect(groups[1][1].chunks.map((c) => c.written).toList(), ['r', 'ead']);

      expect(groups[2].map((e) => e.word.toLowerCase()).toList(), [
        'present',
        'present',
      ]);
    });

    test('skips words with only a single entry', () async {
      final groups = await repository.getHeteronymGroups();
      final words = groups.expand((g) => g.map((e) => e.word.toLowerCase()));
      expect(words, isNot(contains('cat')));
      expect(words, isNot(contains('blew')));
      expect(words, isNot(contains('to')));
      expect(words, isNot(contains('two')));
      expect(words, isNot(contains('too')));
    });

    test('respects limit and returns empty for limit <= 0', () async {
      expect(await repository.getHeteronymGroups(limit: 1), hasLength(1));
      expect(await repository.getHeteronymGroups(limit: 0), isEmpty);
      expect(await repository.getHeteronymGroups(limit: -3), isEmpty);
    });
  });

  group('getHomophoneGroups', () {
    test('groups distinct spellings sharing full_ipa shortest-first with chunks',
        () async {
      final groups = await repository.getHomophoneGroups();

      expect(groups, hasLength(2));
      // Shortest min word length first: 'to'/'two'/'too' (2) before 'blue'/'blew' (4).
      expect(groups[0].map((e) => e.word).toList(), ['to', 'two', 'too']);
      expect(groups[1].map((e) => e.word).toList(), ['blue', 'blew']);
      expect(groups[1][0].chunks.map((c) => c.written).toList(), ['bl', 'ue']);
      expect(groups[1][1].chunks.map((c) => c.written).toList(), ['bl', 'ew']);
    });

    test('deduplicates repeated spellings within a group keeping first entry',
        () async {
      final groups = await repository.getHomophoneGroups();
      final blueGroup = groups.firstWhere(
        (g) => g.any((e) => e.word.toLowerCase() == 'blue'),
      );

      expect(blueGroup, hasLength(2));
      expect(blueGroup.first.simpleMeaning, 'color of the sky');
    });

    test('skips IPAs with only a single distinct spelling', () async {
      final groups = await repository.getHomophoneGroups();
      final allWords =
          groups.expand((g) => g.map((e) => e.word.toLowerCase())).toSet();
      // 'cat' is unique; 'present' only duplicates itself with same spelling.
      expect(allWords, isNot(contains('cat')));
      expect(allWords, isNot(contains('present')));
    });

    test('respects limit and returns empty for limit <= 0', () async {
      expect(await repository.getHomophoneGroups(limit: 1), hasLength(1));
      expect(await repository.getHomophoneGroups(limit: 0), isEmpty);
      expect(await repository.getHomophoneGroups(limit: -1), isEmpty);
    });
  });
}

Future<void> _seed(Database db) async {
  // Heteronym group 1 (longer, inserted first to verify shortest-first ordering).
  await db.insert('entries', {
    'word': 'present',
    'heteronym_label': 'noun',
    'full_ipa': 'pɹˈɛzənt',
    'simple_meaning': 'a gift',
    'meaning_ipa': 'ɐ ɡɪft',
  });
  await db.insert('entries', {
    'word': 'Present',
    'heteronym_label': 'verb',
    'full_ipa': 'pɹˈɛzənt', // same IPA, same spelling -> not a homophone group
    'simple_meaning': 'to show',
    'meaning_ipa': 'tə ʃoʊ',
  });

  // Heteronym group 2 (shorter, mixed case).
  final read1 = await db.insert('entries', {
    'word': 'read',
    'heteronym_label': 'present tense',
    'full_ipa': 'ɹˈiːd',
    'simple_meaning': 'to look at words',
    'meaning_ipa': 'tə lʊk æt wɝdz',
  });
  await db.insert('chunks', {
    'entry_id': read1,
    'chunk_order': 1,
    'written': 'ead',
    'display': 'ea',
    'ipa': 'iːd',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': read1,
    'chunk_order': 0,
    'written': 'r',
    'display': 'r',
    'ipa': 'ɹ',
    'is_tricky': 0,
  });
  final read2 = await db.insert('entries', {
    'word': 'Read',
    'heteronym_label': 'past tense',
    'full_ipa': 'ɹˈɛd',
    'simple_meaning': 'looked at words',
    'meaning_ipa': 'lʊkt æt wɝdz',
  });
  await db.insert('chunks', {
    'entry_id': read2,
    'chunk_order': 0,
    'written': 'r',
    'display': 'r',
    'ipa': 'ɹ',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': read2,
    'chunk_order': 1,
    'written': 'ead',
    'display': 'e[a]d',
    'ipa': 'ɛd',
    'is_tricky': 1,
  });

  // Homophone group 1 (longer, with duplicate spelling).
  final blue1 = await db.insert('entries', {
    'word': 'blue',
    'heteronym_label': null,
    'full_ipa': 'blˈuː',
    'simple_meaning': 'color of the sky',
    'meaning_ipa': 'kʌlɚ',
  });
  await db.insert('chunks', {
    'entry_id': blue1,
    'chunk_order': 0,
    'written': 'bl',
    'display': 'bl',
    'ipa': 'bl',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': blue1,
    'chunk_order': 1,
    'written': 'ue',
    'display': 'ue',
    'ipa': 'uː',
    'is_tricky': 0,
  });
  // Duplicate spelling for 'blue' sharing the same IPA.
  await db.insert('entries', {
    'word': 'Blue',
    'heteronym_label': 'alt',
    'full_ipa': 'blˈuː',
    'simple_meaning': 'duplicate blue entry',
    'meaning_ipa': 'kʌlɚ',
  });
  final blewId = await db.insert('entries', {
    'word': 'blew',
    'heteronym_label': null,
    'full_ipa': 'blˈuː',
    'simple_meaning': 'past tense of blow',
    'meaning_ipa': 'pæst',
  });
  await db.insert('chunks', {
    'entry_id': blewId,
    'chunk_order': 0,
    'written': 'bl',
    'display': 'bl',
    'ipa': 'bl',
    'is_tricky': 0,
  });
  await db.insert('chunks', {
    'entry_id': blewId,
    'chunk_order': 1,
    'written': 'ew',
    'display': 'ew',
    'ipa': 'uː',
    'is_tricky': 0,
  });

  // Homophone group 2 (shorter, 3 spellings).
  await db.insert('entries', {
    'word': 'to',
    'heteronym_label': null,
    'full_ipa': 'tˈuː',
    'simple_meaning': 'toward something',
    'meaning_ipa': 'tɔɹd',
  });
  await db.insert('entries', {
    'word': 'two',
    'heteronym_label': null,
    'full_ipa': 'tˈuː',
    'simple_meaning': 'the number 2',
    'meaning_ipa': 'nʌmbɚ',
  });
  await db.insert('entries', {
    'word': 'too',
    'heteronym_label': null,
    'full_ipa': 'tˈuː',
    'simple_meaning': 'also or very',
    'meaning_ipa': 'ɔlsoʊ',
  });

  // Non-pair singleton entry.
  await db.insert('entries', {
    'word': 'cat',
    'heteronym_label': null,
    'full_ipa': 'kˈæt',
    'simple_meaning': 'a small animal',
    'meaning_ipa': 'smɔl',
  });
}
