import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../database/words_database.dart';
import '../models/phonics_chunk.dart';
import '../models/word_entry.dart';

/// Read-only queries against the bundled `words.db`.
class WordsRepository {
  WordsRepository(this._database);

  static const String entriesTable = 'entries';
  static const String chunksTable = 'chunks';

  final Database _database;

  /// Returns every entry matching [word] (case-insensitive), each with its
  /// chunks ordered by `chunk_order` ascending.
  ///
  /// Heteronyms share a spelling, so this typically returns more than one
  /// [WordEntry] for words such as "read" or "wind".
  Future<List<WordEntry>> getWord(String word) async {
    final entryRows = await _database.query(
      entriesTable,
      where: 'LOWER(word) = LOWER(?)',
      whereArgs: [word],
      orderBy: 'id ASC',
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    return entryRows.map((row) {
      final entryId = row['id'] as int;
      return WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
    }).toList();
  }

  /// Returns every entry whose `full_ipa` matches [fullIpa], each with its
  /// chunks ordered by `chunk_order` ascending.
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async {
    final entryRows = await _database.query(
      entriesTable,
      where: 'full_ipa = ?',
      whereArgs: [fullIpa],
      orderBy: 'id ASC',
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    return entryRows.map((row) {
      final entryId = row['id'] as int;
      return WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
    }).toList();
  }

  /// Returns the count of entries that pass the WOTD filter:
  /// word length 5–12 characters, no hyphens, no spaces.
  Future<int> getFilteredWordCount() async {
    final result = await _database.rawQuery(
      'SELECT COUNT(*) FROM $entriesTable '
      "WHERE LENGTH(word) BETWEEN 5 AND 12 "
      "AND word NOT LIKE '%-%' "
      "AND word NOT LIKE '% %'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Returns the filtered entry at [offset] (WOTD filter applied) with its
  /// chunks, or `null` if [offset] is out of range.
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async {
    final entryRows = await _database.rawQuery(
      'SELECT * FROM $entriesTable '
      "WHERE LENGTH(word) BETWEEN 5 AND 12 "
      "AND word NOT LIKE '%-%' "
      "AND word NOT LIKE '% %' "
      'ORDER BY id ASC '
      'LIMIT 1 OFFSET ?',
      [offset],
    );
    if (entryRows.isEmpty) return null;
    final row = entryRows.first;
    final entryId = row['id'] as int;
    final chunkRows = await _database.query(
      chunksTable,
      where: 'entry_id = ?',
      whereArgs: [entryId],
      orderBy: 'chunk_order ASC',
    );
    return WordEntry.fromMap(
      row,
      chunks: chunkRows.map(PhonicsChunk.fromMap).toList(),
    );
  }

  /// Returns the entry with [id] and its chunks, or `null` if not found.
  Future<WordEntry?> getWordById(int id) async {
    final entryRows = await _database.query(
      entriesTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (entryRows.isEmpty) return null;
    final row = entryRows.first;
    final chunkRows = await _database.query(
      chunksTable,
      where: 'entry_id = ?',
      whereArgs: [id],
      orderBy: 'chunk_order ASC',
    );
    return WordEntry.fromMap(
      row,
      chunks: chunkRows.map(PhonicsChunk.fromMap).toList(),
    );
  }

  /// Returns up to [count] distinct random [WordEntry] objects from the
  /// filtered word pool (5–12 chars, no hyphens, no spaces).
  ///
  /// May return fewer than [count] entries if the pool is smaller than [count].
  Future<List<WordEntry>> getRandomFilteredWords(int count) async {
    if (count <= 0) return [];
    final entryRows = await _database.rawQuery(
      'SELECT * FROM $entriesTable '
      "WHERE LENGTH(word) BETWEEN 5 AND 12 "
      "AND word NOT LIKE '%-%' "
      "AND word NOT LIKE '% %' "
      'ORDER BY RANDOM() LIMIT ?',
      [count],
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    return entryRows.map((row) {
      final entryId = row['id'] as int;
      return WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
    }).toList();
  }

  /// Returns up to [count] distinct random [WordEntry] objects from the
  /// filtered word pool (5–12 chars, no hyphens, no spaces) that contain at
  /// least one tricky phonics chunk (`is_tricky = 1`).
  ///
  /// May return fewer than [count] entries if the pool is smaller than [count].
  Future<List<WordEntry>> getRandomTrickyWords(int count) async {
    if (count <= 0) return [];
    final entryRows = await _database.rawQuery(
      'SELECT * FROM $entriesTable '
      'WHERE LENGTH(word) BETWEEN 5 AND 12 '
      "AND word NOT LIKE '%-%' "
      "AND word NOT LIKE '% %' "
      'AND EXISTS ('
      'SELECT 1 FROM $chunksTable c '
      'WHERE c.entry_id = $entriesTable.id AND c.is_tricky = 1'
      ') '
      'ORDER BY RANDOM() LIMIT ?',
      [count],
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    return entryRows.map((row) {
      final entryId = row['id'] as int;
      return WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
    }).toList();
  }

  /// Returns all entries for each word in [words] in a single round-trip,
  /// keyed by lowercase word spelling.
  ///
  /// Words with no entries in the database are absent from the returned map.
  /// Returns an empty map when [words] is empty.
  Future<Map<String, List<WordEntry>>> getWords(List<String> words) async {
    if (words.isEmpty) return {};
    final lower = words.map((w) => w.toLowerCase()).toList();
    final placeholders = List.filled(lower.length, '?').join(', ');
    final entryRows = await _database.rawQuery(
      'SELECT * FROM $entriesTable '
      'WHERE LOWER(word) IN ($placeholders) '
      'ORDER BY id ASC',
      lower,
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    final result = <String, List<WordEntry>>{};
    for (final row in entryRows) {
      final entryId = row['id'] as int;
      final entry = WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
      result.putIfAbsent(entry.word.toLowerCase(), () => []).add(entry);
    }
    return result;
  }

  /// Returns up to [limit] distinct [WordEntry] objects having at least one
  /// chunk matching [chunkWhereClause], ordered shortest word first then by id.
  ///
  /// Returns an empty list when [limit] is less than or equal to zero.
  Future<List<WordEntry>> getWordsByPattern(
    String chunkWhereClause, {
    int limit = 40,
  }) async {
    if (limit <= 0) return [];
    final entryRows = await _database.rawQuery(
      'SELECT $entriesTable.* FROM $entriesTable '
      'INNER JOIN $chunksTable ON $chunksTable.entry_id = $entriesTable.id '
      'WHERE ($chunkWhereClause) '
      'GROUP BY $entriesTable.id '
      'ORDER BY LENGTH($entriesTable.word) ASC, $entriesTable.id ASC '
      'LIMIT ?',
      [limit],
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    return entryRows.map((row) {
      final entryId = row['id'] as int;
      return WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
    }).toList();
  }

  /// Returns groups of heteronym entries sharing the same lowercase spelling,
  /// ordered shortest word first then alphabetically.
  ///
  /// Each group contains at least two [WordEntry] objects with their chunks
  /// attached. Returns an empty list when [limit] is less than or equal to zero.
  Future<List<List<WordEntry>>> getHeteronymGroups({int limit = 40}) async {
    if (limit <= 0) return [];
    final wordRows = await _database.rawQuery(
      'SELECT LOWER(word) AS w FROM $entriesTable '
      'GROUP BY LOWER(word) '
      'HAVING COUNT(*) > 1 '
      'ORDER BY LENGTH(w) ASC, w ASC '
      'LIMIT ?',
      [limit],
    );
    if (wordRows.isEmpty) return [];
    final words = wordRows.map((row) => row['w'] as String).toList();
    final entriesByWord = await getWords(words);
    final groups = <List<WordEntry>>[];
    for (final w in words) {
      final group = entriesByWord[w];
      if (group != null && group.length >= 2) {
        groups.add(group);
      }
    }
    return groups;
  }

  /// Returns groups of homophone entries sharing the same `full_ipa` across at
  /// least two distinct spellings (case-insensitive), ordered shortest word
  /// first then by `full_ipa`.
  ///
  /// Within each group, entries are deduplicated by lowercase spelling keeping
  /// the first occurrence (by `id ASC`). Returns an empty list when [limit] is
  /// less than or equal to zero.
  Future<List<List<WordEntry>>> getHomophoneGroups({int limit = 40}) async {
    if (limit <= 0) return [];
    final ipaRows = await _database.rawQuery(
      'SELECT full_ipa FROM $entriesTable '
      'GROUP BY full_ipa '
      'HAVING COUNT(DISTINCT LOWER(word)) > 1 '
      'ORDER BY MIN(LENGTH(word)) ASC, full_ipa ASC '
      'LIMIT ?',
      [limit],
    );
    if (ipaRows.isEmpty) return [];
    final ipas = ipaRows.map((row) => row['full_ipa'] as String).toList();
    final placeholders = List.filled(ipas.length, '?').join(', ');
    final entryRows = await _database.rawQuery(
      'SELECT * FROM $entriesTable '
      'WHERE full_ipa IN ($placeholders) '
      'ORDER BY id ASC',
      ipas,
    );
    final chunksByEntryId = await _attachChunks(entryRows);
    final byIpa = <String, List<WordEntry>>{};
    final seenWordsByIpa = <String, Set<String>>{};
    for (final row in entryRows) {
      final entryId = row['id'] as int;
      final entry = WordEntry.fromMap(
        row,
        chunks: chunksByEntryId[entryId] ?? [],
      );
      final seenWords = seenWordsByIpa.putIfAbsent(entry.fullIpa, () => {});
      if (seenWords.add(entry.word.toLowerCase())) {
        byIpa.putIfAbsent(entry.fullIpa, () => []).add(entry);
      }
    }
    final groups = <List<WordEntry>>[];
    for (final ipa in ipas) {
      final group = byIpa[ipa];
      if (group != null && group.length >= 2) {
        groups.add(group);
      }
    }
    return groups;
  }

  /// Fetches all chunks for the given [entryRows] in a single query and groups
  /// them by entry id.
  ///
  /// Returns an empty map when [entryRows] is empty.
  Future<Map<int, List<PhonicsChunk>>> _attachChunks(
    List<Map<String, Object?>> entryRows,
  ) async {
    if (entryRows.isEmpty) return {};
    final ids = entryRows.map((r) => r['id'] as int).toList();
    final placeholders = List.filled(ids.length, '?').join(', ');
    final chunkRows = await _database.rawQuery(
      'SELECT * FROM $chunksTable '
      'WHERE entry_id IN ($placeholders) '
      'ORDER BY entry_id ASC, chunk_order ASC',
      ids,
    );
    final map = <int, List<PhonicsChunk>>{};
    for (final row in chunkRows) {
      final entryId = row['entry_id'] as int;
      map.putIfAbsent(entryId, () => []).add(PhonicsChunk.fromMap(row));
    }
    return map;
  }

  /// Distinct words starting with [prefix] (case-insensitive) for
  /// autocomplete, ordered by length then alphabetically.
  ///
  /// Special LIKE characters (`%`, `_`, `\`) in [prefix] are escaped so they
  /// are matched literally rather than treated as wildcards.
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async {
    // Escape LIKE special characters so the prefix is matched literally.
    // The backslash replacement must come first to avoid double-escaping.
    final escaped = prefix
        .replaceAll('\\', '\\\\') // escape \ → \\ (must come first)
        .replaceAll('%', '\\%') // escape % → \%
        .replaceAll('_', '\\_'); // escape _ → \_
    final rows = await _database.query(
      entriesTable,
      distinct: true,
      columns: ['word'],
      where: "LOWER(word) LIKE LOWER(?) || '%' ESCAPE '\\'",
      whereArgs: [escaped],
      orderBy: 'LENGTH(word) ASC, LOWER(word) ASC',
      limit: limit,
    );
    return rows.map((row) => row['word'] as String).toList();
  }
}

/// Opens the read-only words database and keeps the [WordsRepository] alive
/// for the app's lifetime.
final wordsRepositoryProvider =
    AsyncNotifierProvider<WordsRepositoryNotifier, WordsRepository>(
  WordsRepositoryNotifier.new,
);

/// Riverpod notifier that owns the singleton [WordsRepository].
class WordsRepositoryNotifier extends AsyncNotifier<WordsRepository> {
  @override
  Future<WordsRepository> build() async {
    final wordsDatabase = WordsDatabase();
    final database = await wordsDatabase.open();
    ref.onDispose(wordsDatabase.close);
    return WordsRepository(database);
  }
}
