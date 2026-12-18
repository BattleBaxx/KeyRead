import 'dart:math' as math;

/// One interval during which a phonics chunk keycap is highlighted while the
/// synthesized word is being spoken.
class ChunkHighlightStep {
  const ChunkHighlightStep({
    required this.chunkOrder,
    required this.start,
    required this.end,
  });

  /// `PhonicsChunk.chunkOrder` highlighted during this interval.
  final int chunkOrder;

  /// Offset from playback start at which the highlight turns on.
  final Duration start;

  /// Offset from playback start at which the highlight turns off.
  final Duration end;

  /// How long the keycap stays highlighted.
  Duration get duration => end - start;
}

/// IPA characters that carry a vowel nucleus. Vowels take noticeably longer to
/// articulate than consonants, which matters when splitting a word's spoken
/// time between its chunks.
const Set<String> _ipaVowelPhonemes = <String>{
  'a', 'e', 'i', 'o', 'u', 'y',
  'æ', 'ɑ', 'ɒ', 'ɔ', 'ə', 'ɚ', 'ɛ', 'ɜ', 'ɝ', 'ɪ', 'ɨ', 'ᵻ', 'ʊ', 'ʌ',
  'ɐ', 'ɘ', 'ɵ', 'ɞ', 'ɤ', 'ɯ', 'ʉ', 'œ', 'ø', 'ɶ',
};

/// IPA stress marks; they do not add a sound but lengthen the syllable.
const Set<String> _ipaStressMarks = <String>{'ˈ', 'ˌ'};

/// Relative speaking weight (in arbitrary milliseconds) for a chunk's [ipa].
///
/// Piper exposes no phoneme timings, and a chunk synthesized in isolation is
/// spoken much slower than the same chunk inside the whole word, so measuring
/// separate clips would badly skew the proportions. Counting articulatory
/// segments (vowels > consonants, length marks > plain segments) tracks the
/// word-level pacing far more closely.
Duration estimateChunkSpeechWeight(String ipa) {
  var units = 0;
  for (final rune in ipa.runes) {
    final phoneme = String.fromCharCode(rune);
    if (_ipaStressMarks.contains(phoneme)) {
      units += 3;
    } else if (phoneme == 'ː') {
      units += 6;
    } else if (_ipaVowelPhonemes.contains(phoneme)) {
      units += 18;
    } else if (phoneme.trim().isNotEmpty) {
      units += 10;
    }
  }
  return Duration(milliseconds: units);
}

/// Maps per-chunk speech weights onto the real playback length of a word clip.
///
/// Piper emits one audio buffer for the whole word, so the only timings we can
/// know exactly are the clip's start, its end, and the silence this app pads
/// each side with. The spoken portion (`clipDuration - leading - trailing`) is
/// divided between [chunkOrders] in proportion to [weights], so the highlight
/// sequence starts when speech starts and finishes when the audio ends, with
/// no drift accumulating at the tail (the last chunk absorbs rounding).
///
/// Weights are typically [estimateChunkSpeechWeight] values. Equal shares are
/// used when none of them is positive.
List<ChunkHighlightStep> buildChunkHighlightTimeline({
  required List<int> chunkOrders,
  required List<Duration> weights,
  required Duration clipDuration,
  int leadingSilenceMs = 300,
  int trailingSilenceMs = 300,
}) {
  assert(
    chunkOrders.length == weights.length,
    'each chunk needs a speech weight',
  );
  if (chunkOrders.isEmpty) return const <ChunkHighlightStep>[];

  final leadingMicros =
      Duration(milliseconds: math.max(0, leadingSilenceMs)).inMicroseconds;
  final trailingMicros =
      Duration(milliseconds: math.max(0, trailingSilenceMs)).inMicroseconds;
  final speechMicros = math.max(
    0,
    clipDuration.inMicroseconds - leadingMicros - trailingMicros,
  );

  final positiveWeights = <int>[
    for (final weight in weights) math.max(0, weight.inMicroseconds),
  ];
  final measuredTotal = positiveWeights.fold<int>(0, (sum, w) => sum + w);
  // Fall back to equal shares when no chunk has a usable measurement.
  final totalWeight =
      measuredTotal > 0 ? measuredTotal : chunkOrders.length;
  final useEqualWeights = measuredTotal == 0;

  final steps = <ChunkHighlightStep>[];
  var cursorMicros = leadingMicros;
  var assignedMicros = 0;
  for (var i = 0; i < chunkOrders.length; i++) {
    final isLast = i == chunkOrders.length - 1;
    final weight = useEqualWeights ? 1 : positiveWeights[i];
    // The last chunk takes the remainder so the sequence ends exactly with
    // the spoken audio instead of accumulating rounding drift.
    final stepMicros = isLast
        ? speechMicros - assignedMicros
        : (speechMicros * weight / totalWeight).round();
    final safeStepMicros = math.max(0, stepMicros);
    final endMicros = cursorMicros + safeStepMicros;

    steps.add(
      ChunkHighlightStep(
        chunkOrder: chunkOrders[i],
        start: Duration(microseconds: cursorMicros),
        end: Duration(microseconds: endMicros),
      ),
    );

    cursorMicros = endMicros;
    assignedMicros += safeStepMicros;
  }
  return steps;
}
