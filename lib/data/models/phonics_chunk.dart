/// A single phonics chunk within a [WordEntry].
///
/// Each chunk represents one pronounceable unit of a word (a grapheme or a
/// small group of letters) and is read back in [chunkOrder] order to sound
/// out the whole word.
class PhonicsChunk {
  const PhonicsChunk({
    required this.id,
    required this.entryId,
    required this.chunkOrder,
    required this.written,
    required this.display,
    required this.ipa,
    required this.isTricky,
    this.tip,
    this.tipIpa,
  });

  /// Builds a [PhonicsChunk] from a `chunks` table row.
  ///
  /// [isTricky] is mapped from the SQLite `0`/`1` integer column.
  factory PhonicsChunk.fromMap(Map<String, Object?> map) {
    return PhonicsChunk(
      id: map['id'] as int,
      entryId: map['entry_id'] as int,
      chunkOrder: map['chunk_order'] as int,
      written: map['written'] as String,
      display: map['display'] as String,
      ipa: map['ipa'] as String,
      isTricky: (map['is_tricky'] as int) != 0,
      tip: map['tip'] as String?,
      tipIpa: map['tip_ipa'] as String?,
    );
  }

  /// Primary key in the `chunks` table.
  final int id;

  /// Foreign key referencing `entries.id`.
  final int entryId;

  /// Zero-based ordering index within its [WordEntry].
  final int chunkOrder;

  /// The letters as they appear in the word (e.g. `igh`).
  final String written;

  /// How the chunk is displayed, with silent letters bracketed (e.g. `i[gh]`).
  final String display;

  /// IPA pronunciation of this chunk.
  final String ipa;

  /// Whether this chunk has a tricky/non-obvious pronunciation.
  final bool isTricky;

  /// Optional plain-language explanation of the tricky sound.
  final String? tip;

  /// Optional IPA pronunciation of [tip].
  final String? tipIpa;

  @override
  bool operator ==(Object other) {
    return other is PhonicsChunk &&
        other.id == id &&
        other.entryId == entryId &&
        other.chunkOrder == chunkOrder &&
        other.written == written &&
        other.display == display &&
        other.ipa == ipa &&
        other.isTricky == isTricky &&
        other.tip == tip &&
        other.tipIpa == tipIpa;
  }

  @override
  int get hashCode => Object.hash(
        id,
        entryId,
        chunkOrder,
        written,
        display,
        ipa,
        isTricky,
        tip,
        tipIpa,
      );

  @override
  String toString() =>
      'PhonicsChunk($chunkOrder: $written -> $ipa${isTricky ? ' [tricky]' : ''})';
}
