import 'phonics_chunk.dart';

/// A dictionary entry describing one pronunciation of a word.
///
/// Heteronyms (words such as "read" that share a spelling but differ in
/// pronunciation and meaning) are stored as separate rows sharing the same
/// [word] and distinguished by [heteronymLabel].
class WordEntry {
  WordEntry({
    required this.id,
    required this.word,
    required this.heteronymLabel,
    required this.fullIpa,
    required this.simpleMeaning,
    required this.meaningIpa,
    List<PhonicsChunk> chunks = const [],
  }) : chunks = List.unmodifiable(chunks);

  /// Builds a [WordEntry] from an `entries` table row plus its ordered chunks.
  factory WordEntry.fromMap(
    Map<String, Object?> map, {
    List<PhonicsChunk> chunks = const [],
  }) {
    return WordEntry(
      id: map['id'] as int,
      word: map['word'] as String,
      heteronymLabel: map['heteronym_label'] as String?,
      fullIpa: map['full_ipa'] as String,
      simpleMeaning: map['simple_meaning'] as String,
      meaningIpa: map['meaning_ipa'] as String,
      chunks: chunks,
    );
  }

  /// Primary key in the `entries` table.
  final int id;

  /// The dictionary headword (always lowercase).
  final String word;

  /// Human-readable label distinguishing a heteronym, or `null` when the word
  /// has only one pronunciation.
  final String? heteronymLabel;

  /// IPA pronunciation of the full word.
  final String fullIpa;

  /// Plain-language definition of this pronunciation.
  final String simpleMeaning;

  /// IPA pronunciation of [simpleMeaning].
  final String meaningIpa;

  /// Ordered phonics chunks (by `chunk_order` ascending).
  final List<PhonicsChunk> chunks;

  @override
  bool operator ==(Object other) {
    if (other is! WordEntry) return false;
    if (other.id != id ||
        other.word != word ||
        other.heteronymLabel != heteronymLabel ||
        other.fullIpa != fullIpa ||
        other.simpleMeaning != simpleMeaning ||
        other.meaningIpa != meaningIpa) {
      return false;
    }
    if (other.chunks.length != chunks.length) return false;
    for (var i = 0; i < chunks.length; i++) {
      if (other.chunks[i] != chunks[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        id,
        word,
        heteronymLabel,
        fullIpa,
        simpleMeaning,
        meaningIpa,
        Object.hashAll(chunks),
      );

  @override
  String toString() =>
      'WordEntry($word${heteronymLabel == null ? '' : ' [$heteronymLabel]'})';
}
