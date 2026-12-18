import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/streak/streak_service.dart';
import '../../core/wotd/wotd_service.dart';
import '../../data/database/user_database.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';

/// Filter tab on the Home & Bookmarks view (`docs/design/home_lookup`).
enum WordListFilter { recent, saved }

/// Default starter words from `docs/design/home_lookup` shown when recent
/// history is empty on first launch.
const List<String> defaultStarterWords = [
  'receipt',
  'present',
  'pharmacy',
  'schedule',
  'island',
  'enough',
];

/// Summary item rendered in the Home / Bookmarks word list.
class WordListSummary {
  const WordListSummary({
    required this.word,
    required this.chunksPreview,
    required this.hasTrickyChunk,
    required this.pronunciationCount,
    required this.isSaved,
  });

  final String word;

  /// Dot-separated written chunks (e.g. `re · ceipt` or `phar · ma · cy`).
  final String chunksPreview;

  /// Whether any chunk in the first entry is marked tricky.
  final bool hasTrickyChunk;

  /// Number of heteronym entries for [word].
  final int pronunciationCount;

  /// Whether [word] is saved in user bookmarks.
  final bool isSaved;
}

/// Manages bookmarks and recent lookup history backed by [UserDatabase].
class BookmarksState {
  const BookmarksState({
    this.bookmarkedWords = const [],
    this.recentWords = const [],
  });

  final List<String> bookmarkedWords;
  final List<String> recentWords;

  bool isBookmarked(String word) {
    final lower = word.toLowerCase();
    return bookmarkedWords.any((w) => w.toLowerCase() == lower);
  }
}

final bookmarksProvider =
    AsyncNotifierProvider<BookmarksNotifier, BookmarksState>(
  BookmarksNotifier.new,
);

class BookmarksNotifier extends AsyncNotifier<BookmarksState> {
  @override
  Future<BookmarksState> build() async {
    final userDb = await ref.watch(userDatabaseProvider.future);
    final bookmarks = await userDb.getBookmarks();
    final recent = await userDb.getRecentHistory();
    return BookmarksState(
      bookmarkedWords: bookmarks,
      recentWords: recent,
    );
  }

  /// Toggles the bookmark status of [word] in `user_data.db` and refreshes
  /// state.
  Future<bool> toggleBookmark(String word) async {
    final normalized = word.trim().toLowerCase();
    final userDb = await ref.read(userDatabaseProvider.future);
    final nowBookmarked = await userDb.toggleBookmark(normalized);
    final bookmarks = await userDb.getBookmarks();
    final recent = await userDb.getRecentHistory();
    if (ref.mounted) {
      state = AsyncData(
        BookmarksState(
          bookmarkedWords: bookmarks,
          recentWords: recent,
        ),
      );
    }
    return nowBookmarked;
  }

  /// Records [word] in recent history in `user_data.db` and refreshes state.
  Future<void> recordView(String word) async {
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty) return;
    try {
      final userDb = await ref.read(userDatabaseProvider.future);
      await userDb.recordHistory(normalized);
      final bookmarks = await userDb.getBookmarks();
      final recent = await userDb.getRecentHistory();
      if (ref.mounted) {
        state = AsyncData(
          BookmarksState(
            bookmarkedWords: bookmarks,
            recentWords: recent,
          ),
        );
      }
    } catch (_) {
      // Ignore if database was closed while an unawaited recordView was in flight.
    }
  }
}

/// Builds a [WordListSummary] from the resolved [entries] for a headword.
WordListSummary buildWordSummary(
  String word,
  List<WordEntry> entries, {
  required bool isSaved,
}) {
  if (entries.isEmpty) {
    return WordListSummary(
      word: word,
      chunksPreview: word,
      hasTrickyChunk: false,
      pronunciationCount: 1,
      isSaved: isSaved,
    );
  }

  final primary = entries.first;
  final preview = primary.chunks.isEmpty
      ? primary.word
      : primary.chunks.map((c) => c.written).join(' · ');
  final hasTricky = primary.chunks.any((c) => c.isTricky);

  return WordListSummary(
    word: primary.word,
    chunksPreview: preview,
    hasTrickyChunk: hasTricky,
    pronunciationCount: entries.length,
    isSaved: isSaved,
  );
}

/// Resolves today's Word of the Day entry.
///
/// Returns `null` if the database is empty or the selection fails.
final wotdProvider = FutureProvider<WordEntry?>((ref) async {
  final repository = await ref.watch(wordsRepositoryProvider.future);
  final prefs = await SharedPreferences.getInstance();
  return WotdService(repository, prefs).getWordOfTheDay();
});

/// Resolves [WordListSummary] cards for the Home & Bookmarks list.
final wordSummariesProvider =
    FutureProvider.family<List<WordListSummary>, WordListFilter>(
  (ref, filter) async {
    final bookmarksState = await ref.watch(bookmarksProvider.future);
    final repository = await ref.watch(wordsRepositoryProvider.future);

    final List<String> words;
    if (filter == WordListFilter.saved) {
      words = bookmarksState.bookmarkedWords;
    } else {
      words = bookmarksState.recentWords.isNotEmpty
          ? bookmarksState.recentWords
          : defaultStarterWords;
    }

    if (words.isEmpty) return [];

    final entriesByWord = await repository.getWords(words);
    return words.map((word) {
      final entries = entriesByWord[word.toLowerCase()] ?? [];
      return buildWordSummary(
        word,
        entries,
        isSaved: bookmarksState.isBookmarked(word),
      );
    }).toList();
  },
);

/// Resolves the current daily-open streak.
///
/// Returns 0 when no activity has been recorded yet.
final streakProvider = FutureProvider<int>((ref) async {
  final db = await ref.watch(userDatabaseProvider.future);
  final dates = await db.getAllActivityDates();
  return StreakService.computeStreak(dates, today: DateTime.now());
});
