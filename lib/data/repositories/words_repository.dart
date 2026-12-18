import 'dart:math';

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

    final entries = <WordEntry>[];
    for (final row in entryRows) {
      final entryId = row['id'] as int;
      final chunkRows = await _database.query(
        chunksTable,
        where: 'entry_id = ?',
        whereArgs: [entryId],
        orderBy: 'chunk_order ASC',
      );
      entries.add(
        WordEntry.fromMap(
          row,
          chunks: chunkRows.map(PhonicsChunk.fromMap).toList(),
        ),
      );
    }
    return entries;
  }

  /// Returns every entry whose `full_ipa` matches [fullIpa], each with its
  /// chunks ordered by `chunk_order` ascending.
  ///
  /// Used to surface homophones (e.g. "night" and "knight") during voice
  /// search.
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async {
    final entryRows = await _database.query(
      entriesTable,
      where: 'full_ipa = ?',
      whereArgs: [fullIpa],
      orderBy: 'id ASC',
    );

    final entries = <WordEntry>[];
    for (final row in entryRows) {
      final entryId = row['id'] as int;
      final chunkRows = await _database.query(
        chunksTable,
        where: 'entry_id = ?',
        whereArgs: [entryId],
        orderBy: 'chunk_order ASC',
      );
      entries.add(
        WordEntry.fromMap(
          row,
          chunks: chunkRows.map(PhonicsChunk.fromMap).toList(),
        ),
      );
    }
    return entries;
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
    final total = await getFilteredWordCount();
    if (total == 0) return [];
    final random = Random();
    final offsets = <int>{};
    while (offsets.length < count && offsets.length < total) {
      offsets.add(random.nextInt(total));
    }
    final entries = <WordEntry>[];
    for (final offset in offsets) {
      final entry = await getFilteredWordAtOffset(offset);
      if (entry != null) entries.add(entry);
    }
    return entries;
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
