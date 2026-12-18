/// A segment of text produced by [tokenizePhrase].
///
/// Word tokens carry a normalized [lookupWord] suitable for querying
/// `WordsRepository.getWords`. Non-word tokens (whitespace, punctuation,
/// digits, newlines) have `lookupWord == null`.
class PhraseToken {
  const PhraseToken({
    required this.raw,
    this.lookupWord,
  });

  /// Exact slice from the original input string.
  final String raw;

  /// Lowercase dictionary lookup form with curly apostrophes normalized to
  /// straight apostrophes, or `null` for non-word tokens.
  final String? lookupWord;

  /// Whether this token represents a word that can be looked up.
  bool get isWord => lookupWord != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PhraseToken &&
          other.raw == raw &&
          other.lookupWord == lookupWord;

  @override
  int get hashCode => Object.hash(raw, lookupWord);

  @override
  String toString() => isWord
      ? 'PhraseToken.word($raw -> $lookupWord)'
      : 'PhraseToken.other($raw)';
}

final RegExp _wordPattern = RegExp(r"[A-Za-z]+(?:['’\-][A-Za-z]+)*");

/// Splits [text] into alternating word and non-word [PhraseToken]s.
///
/// Concatenating `token.raw` for every returned token always equals [text]
/// exactly.
List<PhraseToken> tokenizePhrase(String text) {
  if (text.isEmpty) return const [];

  final tokens = <PhraseToken>[];
  var cursor = 0;

  for (final match in _wordPattern.allMatches(text)) {
    if (match.start > cursor) {
      tokens.add(PhraseToken(raw: text.substring(cursor, match.start)));
    }
    final raw = match.group(0)!;
    tokens.add(
      PhraseToken(
        raw: raw,
        lookupWord: raw.replaceAll('’', "'").toLowerCase(),
      ),
    );
    cursor = match.end;
  }

  if (cursor < text.length) {
    tokens.add(PhraseToken(raw: text.substring(cursor)));
  }

  return tokens;
}
