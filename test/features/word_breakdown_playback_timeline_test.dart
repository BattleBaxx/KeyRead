import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/word_breakdown/playback_timeline.dart';

void main() {
  group('buildChunkHighlightTimeline', () {
    test('spans exactly the spoken part of the clip', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [0, 1, 2],
        weights: const [
          Duration(milliseconds: 200),
          Duration(milliseconds: 200),
          Duration(milliseconds: 200),
        ],
        clipDuration: const Duration(milliseconds: 1200),
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      // 300 ms leading silence is skipped and the 300 ms trailing silence is
      // never highlighted: 1200 - 600 = 600 ms of speech.
      expect(steps.first.start, const Duration(milliseconds: 300));
      expect(steps.last.end, const Duration(milliseconds: 900));
      expect(steps[0].duration, const Duration(milliseconds: 200));
    });

    test('divides speech time in proportion to the weights', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [0, 1, 2],
        weights: const [
          Duration(milliseconds: 100),
          Duration(milliseconds: 200),
          Duration(milliseconds: 300),
        ],
        clipDuration: const Duration(milliseconds: 1000),
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      // 400 ms of speech split 1:2:3.
      expect(steps[0].duration.inMilliseconds, closeTo(67, 2));
      expect(steps[1].duration.inMilliseconds, closeTo(133, 2));
      expect(steps[2].duration.inMilliseconds, closeTo(200, 2));
      expect(steps.last.end, const Duration(milliseconds: 700));
    });

    test('steps are contiguous with no gaps or overlaps', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [4, 7, 9, 12],
        weights: const [
          Duration(milliseconds: 90),
          Duration(milliseconds: 410),
          Duration(milliseconds: 30),
          Duration(milliseconds: 260),
        ],
        clipDuration: const Duration(milliseconds: 1500),
      );

      for (var i = 1; i < steps.length; i++) {
        expect(steps[i].start, steps[i - 1].end);
      }
      expect(steps.first.start, const Duration(milliseconds: 300));
      expect(steps.last.end, const Duration(milliseconds: 1200));
      expect(
        steps.map((s) => s.chunkOrder),
        [4, 7, 9, 12],
        reason: 'chunk order must be preserved',
      );
    });

    test('falls back to equal shares when every weight is zero', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [0, 1],
        weights: const [Duration.zero, Duration.zero],
        clipDuration: const Duration(milliseconds: 800),
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      expect(steps[0].start, const Duration(milliseconds: 300));
      expect(steps[0].duration, const Duration(milliseconds: 100));
      expect(steps[1].duration, const Duration(milliseconds: 100));
      expect(steps[1].end, const Duration(milliseconds: 500));
    });

    test('clamps to zero when the clip is shorter than the padding', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [0, 1],
        weights: const [
          Duration(milliseconds: 100),
          Duration(milliseconds: 100),
        ],
        clipDuration: const Duration(milliseconds: 400),
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      for (final step in steps) {
        expect(step.duration, Duration.zero);
        expect(step.start, const Duration(milliseconds: 300));
        expect(step.end, const Duration(milliseconds: 300));
      }
    });

    test('last chunk absorbs rounding so the tail never drifts', () {
      final steps = buildChunkHighlightTimeline(
        chunkOrders: const [0, 1, 2],
        weights: const [
          Duration(microseconds: 1),
          Duration(microseconds: 1),
          Duration(microseconds: 1),
        ],
        clipDuration: const Duration(milliseconds: 1000),
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      final tail = steps.last.end - steps.last.start;
      expect(tail, isNot(Duration.zero));
      expect(steps.last.end, const Duration(milliseconds: 700));
    });

    test('returns no steps for a word without chunks', () {
      expect(
        buildChunkHighlightTimeline(
          chunkOrders: const [],
          weights: const [],
          clipDuration: const Duration(milliseconds: 500),
        ),
        isEmpty,
      );
    });
  });

  group('estimateChunkSpeechWeight', () {
    test('vowels weigh more than consonants of the same count', () {
      expect(
        estimateChunkSpeechWeight('mə'),
        greaterThan(estimateChunkSpeechWeight('mm')),
      );
    });

    test('longer chunks weigh more than shorter ones', () {
      final short = estimateChunkSpeechWeight('s');
      final long = estimateChunkSpeechWeight('sˈiːt');

      expect(long, greaterThan(short));
    });

    test('length and stress marks add speaking time', () {
      expect(
        estimateChunkSpeechWeight('iː'),
        greaterThan(estimateChunkSpeechWeight('i')),
      );
      expect(
        estimateChunkSpeechWeight('ˈa'),
        greaterThan(estimateChunkSpeechWeight('a')),
      );
    });

    test('returns zero for an empty IPA string', () {
      expect(estimateChunkSpeechWeight(''), Duration.zero);
      expect(estimateChunkSpeechWeight(' '), Duration.zero);
    });

    test('keeps the stressed syllable of "receipt" longer than "re"', () {
      // ɹᵻ = two segments; sˈiːt = s + stress + i + length + t.
      expect(
        estimateChunkSpeechWeight('sˈiːt'),
        greaterThan(estimateChunkSpeechWeight('ɹᵻ')),
      );
    });
  });
}
