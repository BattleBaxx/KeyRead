# Phase 1: Data Layer (`words.db` + `user_data.db`)

## Goal
Implement immutable Dart models and SQLite repositories for reading the bundled `words.db` and persisting user bookmarks/history in `user_data.db`.

## Dependencies
- `sqflite`, `path`, `path_provider`, `flutter_riverpod`

## Bundled Schema (`assets/db/words.db` — Read-Only)
```sql
CREATE TABLE entries (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    word TEXT NOT NULL,
    heteronym_label TEXT,
    full_ipa TEXT NOT NULL,
    simple_meaning TEXT NOT NULL,
    meaning_ipa TEXT NOT NULL
);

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
);

CREATE INDEX idx_entries_word ON entries(word);
CREATE INDEX idx_chunks_entry ON chunks(entry_id);
```

## Requirements
1. **Asset Copy (`WordsDatabase`):**
    - On first launch, copy `assets/db/words.db` to `<databasesPath>/words.db`.
    - Open with `readOnly: true`.
    - Include a lightweight version check (e.g., via `SharedPreferences` or asset metadata) so future app updates can replace `words.db` without touching `user_data.db`.
2. **Models (`lib/data/models/word_entry.dart`):**
    - `PhonicsChunk`: `id`, `entryId`, `chunkOrder`, `written`, `display`, `ipa`, `isTricky` (`bool` mapped from `0`/`1`), `tip` (`String?`), `tipIpa` (`String?`).
    - `WordEntry`: `id`, `word`, `heteronymLabel` (`String?`), `fullIpa`, `simpleMeaning`, `meaningIpa`, `chunks` (`List<PhonicsChunk>` ordered by `chunk_order ASC`).
3. **Read Queries (`WordsRepository`):**
    - `Future<List<WordEntry>> getWord(String word)` — Exact case-insensitive match (`LOWER(word) = LOWER(?)`), returning all heteronym entries with their ordered chunks.
    - `Future<List<String>> searchPrefix(String prefix, {int limit = 15})` — Distinct `word` matches for autocomplete (`word LIKE ? || '%'`), ordered by length then alphabetically.
4. **User Database (`UserDatabase` — `user_data.db`):**
    - Table `bookmarks (word TEXT PRIMARY KEY, created_at INTEGER NOT NULL)`.
    - Table `history (word TEXT PRIMARY KEY, last_viewed_at INTEGER NOT NULL)`.
    - Methods: `toggleBookmark(String word)`, `isBookmarked(String word)`, `getBookmarks()`, `recordHistory(String word)`, `getRecentHistory({int limit = 20})`.

## Verification
- Unit tests using `sqflite_common_ffi` verifying heteronym lookup (2 entries for one word), chunk ordering, prefix search, and bookmark toggle persistence.