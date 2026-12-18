import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';

/// Normalizes a raw ASR transcript for dictionary lookup: lowercases, strips
/// punctuation, collapses repeated whitespace, and trims the result.
///
/// Only letters, digits, and whitespace survive, so `"  Hello, WORLD!  "`
/// becomes `"hello world"`.
String normalizeTranscript(String raw) {
  final stripped = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '');
  return stripped.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Outcome of resolving a voice-search transcript against the phonics database.
///
/// Either [exactMatches] is non-empty (the transcript is a known headword,
/// possibly with several heteronym pronunciations) or [prefixSuggestions]
/// holds autocomplete candidates; both are empty when nothing matched.
class TranscriptResolution {
  TranscriptResolution({
    required this.normalizedTranscript,
    List<WordEntry> exactMatches = const [],
    List<String> prefixSuggestions = const [],
  })  : exactMatches = List.unmodifiable(exactMatches),
        prefixSuggestions = List.unmodifiable(prefixSuggestions);

  /// The trimmed, lowercased, punctuation-free transcript.
  final String normalizedTranscript;

  /// Every dictionary entry whose headword equals [normalizedTranscript].
  final List<WordEntry> exactMatches;

  /// Distinct headwords starting with [normalizedTranscript], used only when
  /// no exact match exists.
  final List<String> prefixSuggestions;

  /// Whether the transcript resolved to at least one dictionary entry.
  bool get hasExactMatch => exactMatches.isNotEmpty;
}

/// Resolves voice-search transcripts against the read-only words database.
class TranscriptResolver {
  TranscriptResolver(this._repository);

  final WordsRepository _repository;

  /// Normalizes [rawTranscript] and queries [WordsRepository.getWord], falling
  /// back to [WordsRepository.searchPrefix] when no exact match exists.
  ///
  /// An empty (or punctuation-only) transcript resolves to an empty result
  /// without touching the database.
  Future<TranscriptResolution> resolve(String rawTranscript) async {
    final normalized = normalizeTranscript(rawTranscript);
    if (normalized.isEmpty) {
      return TranscriptResolution(normalizedTranscript: '');
    }

    final exactMatches = await _repository.getWord(normalized);
    if (exactMatches.isNotEmpty) {
      return TranscriptResolution(
        normalizedTranscript: normalized,
        exactMatches: exactMatches,
      );
    }

    final suggestions = await _repository.searchPrefix(normalized);
    return TranscriptResolution(
      normalizedTranscript: normalized,
      prefixSuggestions: suggestions,
    );
  }
}