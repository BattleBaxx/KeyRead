import 'package:sqflite/sqflite.dart';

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

  /// Distinct words starting with [prefix] (case-insensitive) for
  /// autocomplete, ordered by length then alphabetically.
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async {
    final rows = await _database.query(
      entriesTable,
      distinct: true,
      columns: ['word'],
      where: "LOWER(word) LIKE LOWER(?) || '%'",
      whereArgs: [prefix],
      orderBy: 'LENGTH(word) ASC, LOWER(word) ASC',
      limit: limit,
    );
    return rows.map((row) => row['word'] as String).toList();
  }
}
