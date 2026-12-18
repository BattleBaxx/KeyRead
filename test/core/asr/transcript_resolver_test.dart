import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/asr/transcript_resolver.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory repository that counts lookups so tests can assert the
/// exact-match-first / prefix-fallback contract.
class _CountingWordsRepository extends WordsRepository {
  _CountingWordsRepository(super.database);

  int getWordCalls = 0;
  int searchPrefixCalls = 0;

  @override
  Future<List<WordEntry>> getWord(String word) {
    getWordCalls++;
    return super.getWord(word);
  }

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) {
    searchPrefixCalls++;
    return super.searchPrefix(prefix, limit: limit);
  }
}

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

  group('normalizeTranscript', () {
    test('trims, lowercases, and strips punctuation', () {
      expect(normalizeTranscript('  Hello, WORLD!  '), 'hello world');
    });

    test('strips punctuation inside words', () {
      expect(normalizeTranscript("What's this?"), 'whats this');
      expect(normalizeTranscript('ice-cream.'), 'icecream');
    });

    test('collapses repeated and mixed whitespace', () {
      expect(normalizeTranscript('a   b\t\tc\n d '), 'a b c d');
    });

    test('leaves an already-clean transcript unchanged', () {
      expect(normalizeTranscript('read'), 'read');
    });

    test('returns an empty string for empty or punctuation-only input', () {
      expect(normalizeTranscript(''), '');
      expect(normalizeTranscript('   '), '');
      expect(normalizeTranscript('?!.,'), '');
    });
  });

  group('TranscriptResolver', () {
    late Database db;
    late _CountingWordsRepository repository;
    late TranscriptResolver resolver;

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
      repository = _CountingWordsRepository(db);
      resolver = TranscriptResolver(repository);
    });

    tearDown(() async {
      await db.close();
    });

    test('resolves an exact match with all heteronym entries', () async {
      final result = await resolver.resolve('READ!');

      expect(result.normalizedTranscript, 'read');
      expect(result.hasExactMatch, isTrue);
      expect(result.exactMatches, hasLength(2));
      expect(
        result.exactMatches.map((e) => e.heteronymLabel).toList(),
        ['present tense', 'past tense'],
      );
      expect(result.prefixSuggestions, isEmpty);
    });

    test('does not query searchPrefix when an exact match exists', () async {
      await resolver.resolve('read');

      expect(repository.getWordCalls, 1);
      expect(repository.searchPrefixCalls, 0);
    });

    test('normalizes before lookup (casing, punctuation, whitespace)',
        () async {
      final result = await resolver.resolve('  Read, ');

      expect(result.normalizedTranscript, 'read');
      expect(result.hasExactMatch, isTrue);
    });

    test('falls back to searchPrefix when no exact match exists', () async {
      final result = await resolver.resolve('ba');

      expect(result.normalizedTranscript, 'ba');
      expect(result.hasExactMatch, isFalse);
      expect(result.exactMatches, isEmpty);
      expect(result.prefixSuggestions, ['bat', 'back', 'ball', 'bath']);
      expect(repository.getWordCalls, 1);
      expect(repository.searchPrefixCalls, 1);
    });

    test('prefix fallback handles a partially heard word', () async {
      final result = await resolver.resolve('Rea...');

      expect(result.normalizedTranscript, 'rea');
      expect(result.hasExactMatch, isFalse);
      expect(result.prefixSuggestions, ['read']);
    });

    test('returns an empty resolution when nothing matches', () async {
      final result = await resolver.resolve('zzzz');

      expect(result.hasExactMatch, isFalse);
      expect(result.exactMatches, isEmpty);
      expect(result.prefixSuggestions, isEmpty);
    });

    test('resolves empty transcripts without touching the database', () async {
      for (final raw in ['', '   ', '?!.,']) {
        final result = await resolver.resolve(raw);

        expect(result.normalizedTranscript, '');
        expect(result.hasExactMatch, isFalse);
        expect(result.exactMatches, isEmpty);
        expect(result.prefixSuggestions, isEmpty);
      }
      expect(repository.getWordCalls, 0);
      expect(repository.searchPrefixCalls, 0);
    });
  });
}

Future<void> _seed(Database db) async {
  // "read" as two heteronyms sharing a spelling.
  for (final label in ['present tense', 'past tense']) {
    await db.insert('entries', {
      'word': 'read',
      'heteronym_label': label,
      'full_ipa': label == 'present tense' ? 'riːd' : 'rɛd',
      'simple_meaning': 'a read meaning ($label)',
      'meaning_ipa': ' IPA ',
    });
  }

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
}