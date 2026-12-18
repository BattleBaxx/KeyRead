import '../../data/models/word_entry.dart';

/// Holds in-memory state for a single Listen & Spell audio quiz session.
///
/// Pure Dart class — no database access, no Riverpod, no Flutter imports.
class ListenSpellSession {
  ListenSpellSession(List<WordEntry> words) : words = List.unmodifiable(words);

  final List<WordEntry> words;
  int _index = 0;
  bool _hasSubmittedCurrent = false;
  bool? _lastAnswerCorrect;
  final List<bool> _results = [];

  /// The word currently being quizzed.
  ///
  /// Throws [StateError] if the session is complete or was constructed with
  /// an empty word list.
  WordEntry get current {
    if (_index >= words.length) {
      throw StateError(
        'ListenSpellSession.current accessed when session is complete or empty '
        '(index: $_index, length: ${words.length})',
      );
    }
    return words[_index];
  }

  /// 1-based position of the current card (for display: "3 / 10").
  int get cardNumber => _index + 1;

  /// Total number of cards in this session.
  int get totalCards => words.length;

  /// True when all cards have been answered and advanced past.
  bool get isComplete => _index >= words.length;

  /// Whether an answer has already been submitted for the current card.
  bool get hasSubmittedCurrent => _hasSubmittedCurrent;

  /// Whether the submitted answer for the current card was correct, or `null`
  /// if no answer has been submitted yet.
  bool? get lastAnswerCorrect => _lastAnswerCorrect;

  /// Ordered results (`true` = spelled correctly, `false` = missed).
  List<bool> get results => List.unmodifiable(_results);

  /// Number of words spelled correctly so far.
  int get correctCount => _results.where((r) => r).length;

  /// Checks [input] against [current]'s spelling (case-insensitive, trimmed),
  /// records the result once for the current card, and returns whether it
  /// matched.
  ///
  /// Does NOT advance to the next card so the UI can display feedback first.
  /// Calling this again before [next] returns [lastAnswerCorrect] without
  /// recording a duplicate result.
  ///
  /// Throws [StateError] if the session is empty or already complete.
  bool submitAnswer(String input) {
    final entry = current;
    if (_hasSubmittedCurrent) {
      return _lastAnswerCorrect!;
    }
    final normalizedInput = input.trim().toLowerCase();
    final normalizedTarget = entry.word.trim().toLowerCase();
    final isCorrect = normalizedInput == normalizedTarget;

    _results.add(isCorrect);
    _hasSubmittedCurrent = true;
    _lastAnswerCorrect = isCorrect;
    return isCorrect;
  }

  /// Advances to the next card and resets per-card submission state.
  ///
  /// No-op if the session is already complete or the current card has not yet
  /// been submitted.
  void next() {
    if (isComplete || !_hasSubmittedCurrent) return;
    _index++;
    _hasSubmittedCurrent = false;
    _lastAnswerCorrect = null;
  }

  /// Builds a progressive hint string for the current word containing:
  /// - the first letter followed by masked underscores (e.g. `r _ _ _ _ _ _`),
  /// - the phonics chunk count (e.g. `2 parts`), and
  /// - the first tricky chunk tip if present.
  ///
  /// Throws [StateError] if the session is empty or already complete.
  String hintForCurrent() {
    final entry = current;
    final trimmedWord = entry.word.trim();
    final parts = <String>[];

    if (trimmedWord.isNotEmpty) {
      final masked = <String>[trimmedWord[0]];
      for (var i = 1; i < trimmedWord.length; i++) {
        final ch = trimmedWord[i];
        masked.add(ch == ' ' || ch == '-' ? ch : '_');
      }
      parts.add(masked.join(' '));
    }

    if (entry.chunks.isNotEmpty) {
      final count = entry.chunks.length;
      parts.add('$count ${count == 1 ? 'part' : 'parts'}');
    }

    for (final chunk in entry.chunks) {
      final tip = chunk.tip?.trim();
      if (chunk.isTricky && tip != null && tip.isNotEmpty) {
        parts.add(tip);
        break;
      }
    }

    return parts.join(' • ');
  }
}
