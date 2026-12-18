import '../../data/models/word_entry.dart';

/// Holds in-memory state for a single flashcard practice session.
///
/// Pure class — no database access, no Riverpod, no Flutter imports.
class PracticeSession {
  PracticeSession(this.words);

  final List<WordEntry> words;
  int _index = 0;
  final List<bool> _results = [];

  /// The card currently being shown to the user.
  ///
  /// Throws [StateError] if the session is complete or was constructed with
  /// an empty word list.
  WordEntry get current {
    if (_index >= words.length) {
      throw StateError(
        'PracticeSession.current accessed when session is complete or empty '
        '(index: $_index, length: ${words.length})',
      );
    }
    return words[_index];
  }

  /// 1-based position of the current card (for display: "3 / 10").
  int get cardNumber => _index + 1;

  /// Total number of cards in this session.
  int get totalCards => words.length;

  /// True when all cards have been answered.
  bool get isComplete => _index >= words.length;

  /// Number of cards the user marked "Got it".
  int get gotItCount => _results.where((r) => r).length;

  /// Ordered results (true = got it, false = didn't).
  List<bool> get results => List.unmodifiable(_results);

  /// Records [gotIt] for the current card and advances to the next.
  /// No-op if [isComplete] is already true.
  void advance(bool gotIt) {
    if (isComplete) return;
    _results.add(gotIt);
    _index++;
  }
}
