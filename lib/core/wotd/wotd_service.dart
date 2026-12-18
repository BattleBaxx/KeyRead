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
  WotdService(this._repository, this._prefs);

  static const _keyDate = 'wotd_date';
  static const _keyWordId = 'wotd_word_id';

  final WordsRepository _repository;
  final SharedPreferences _prefs;

  Future<WordEntry?> getWordOfTheDay() async {
    final today = _todayKey();
    final cachedDate = _prefs.getString(_keyDate);

    if (cachedDate == today) {
      final cachedId = _prefs.getInt(_keyWordId);
      if (cachedId != null) {
        return _repository.getWordById(cachedId);
      }
    }

    final count = await _repository.getFilteredWordCount();
    if (count == 0) return null;

    final offset = _dateHash() % count;
    final entry = await _repository.getFilteredWordAtOffset(offset);
    if (entry == null) return null;

    await _prefs.setString(_keyDate, today);
    await _prefs.setInt(_keyWordId, entry.id);

    return entry;
  }

  /// Returns `YYYY-MM-DD` for today's local date.
  String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  /// Stable hash for today: different across years even on the same calendar day.
  int _dateHash() {
    final now = DateTime.now();
    return now.year * 366 + _dayOfYear(now);
  }

  int _dayOfYear(DateTime date) {
    return date.difference(DateTime(date.year)).inDays + 1;
  }
}
