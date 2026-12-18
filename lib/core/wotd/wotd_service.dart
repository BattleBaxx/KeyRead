import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';

/// Selects and caches the Word of the Day.
///
/// On the first access each calendar day: queries [WordsRepository] for a
/// filtered count, picks `hash(date) % count` as a SQLite OFFSET, and stores
/// the resulting entry ID in [SharedPreferences]. Subsequent accesses on the
/// same day skip the OFFSET query and fetch by ID directly.
class WotdService {
  WotdService(
    this._repository,
    this._prefs, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _keyDate = 'wotd_date';
  static const _keyWordId = 'wotd_word_id';

  final WordsRepository _repository;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  Future<WordEntry?> getWordOfTheDay() async {
    final now = _clock();
    final utcDate = DateTime.utc(now.year, now.month, now.day);
    final today = _formatDateKey(utcDate);
    final cachedDate = _prefs.getString(_keyDate);

    if (cachedDate == today) {
      final cachedId = _prefs.getInt(_keyWordId);
      if (cachedId != null) {
        final cachedEntry = await _repository.getWordById(cachedId);
        // If the DB was updated and the cached ID no longer exists, fall
        // through and pick a fresh word instead of returning null all day.
        if (cachedEntry != null) return cachedEntry;
      }
    }

    final count = await _repository.getFilteredWordCount();
    if (count == 0) return null;

    final offset = _dateHash(utcDate) % count;
    final entry = await _repository.getFilteredWordAtOffset(offset);
    if (entry == null) return null;

    await _prefs.setString(_keyDate, today);
    await _prefs.setInt(_keyWordId, entry.id);

    return entry;
  }

  /// Returns `YYYY-MM-DD` for [utcDate].
  String _formatDateKey(DateTime utcDate) {
    final m = utcDate.month.toString().padLeft(2, '0');
    final d = utcDate.day.toString().padLeft(2, '0');
    return '${utcDate.year}-$m-$d';
  }

  /// Stable hash for [utcDate]: different across years even on the same
  /// calendar day, and computed in UTC so DST transitions never shift
  /// day-of-year arithmetic.
  int _dateHash(DateTime utcDate) {
    return utcDate.year * 366 + dayOfYear(utcDate);
  }

  /// 1-based UTC day-of-year for [date], immune to local DST shifts.
  static int dayOfYear(DateTime date) {
    final utcDate = DateTime.utc(date.year, date.month, date.day);
    return utcDate.difference(DateTime.utc(date.year)).inDays + 1;
  }
}
