import 'dart:typed_data';

/// Parsed configuration for a bundled Piper voice model (`.onnx.json`).
///
/// This is a pure-Dart value object so that tokenization and audio conversion
/// can be unit-tested without loading the ONNX runtime.
class PiperModelConfig {
  const PiperModelConfig({
    required this.sampleRate,
    required this.noiseScale,
    required this.lengthScale,
    required this.noiseW,
    required this.phonemeIdMap,
  });

  /// Parses a Piper `.onnx.json` document.
  factory PiperModelConfig.fromJson(Map<String, dynamic> json) {
    final audioRaw = json['audio'];
    if (audioRaw is! Map<String, dynamic>) {
      throw FormatException(
        'PiperModelConfig: "audio" must be a JSON object, got ${audioRaw.runtimeType}',
      );
    }
    final inferenceRaw = json['inference'];
    if (inferenceRaw is! Map<String, dynamic>) {
      throw FormatException(
        'PiperModelConfig: "inference" must be a JSON object, got ${inferenceRaw.runtimeType}',
      );
    }
    final phonemeMapRaw = json['phoneme_id_map'];
    if (phonemeMapRaw is! Map<String, dynamic>) {
      throw FormatException(
        'PiperModelConfig: "phoneme_id_map" must be a JSON object, got ${phonemeMapRaw.runtimeType}',
      );
    }

    final phonemeIdMap = <String, List<int>>{};
    for (final entry in phonemeMapRaw.entries) {
      final entryValue = entry.value;
      if (entryValue is! List) {
        throw FormatException(
          'PiperModelConfig: phoneme_id_map["${entry.key}"] must be a list, '
          'got ${entryValue.runtimeType}',
        );
      }
      phonemeIdMap[entry.key] = entryValue.cast<int>();
    }

    return PiperModelConfig(
      sampleRate: (audioRaw['sample_rate'] as num).toInt(),
      noiseScale: (inferenceRaw['noise_scale'] as num).toDouble(),
      lengthScale: (inferenceRaw['length_scale'] as num).toDouble(),
      noiseW: (inferenceRaw['noise_w'] as num).toDouble(),
      phonemeIdMap: phonemeIdMap,
    );
  }

  /// Audio sample rate in Hz (typically `22050`).
  final int sampleRate;

  /// Inference `noise_scale` (typically `0.667`).
  final double noiseScale;

  /// Inference `length_scale` (typically `1.0`).
  final double lengthScale;

  /// Inference `noise_w` (typically `0.8`).
  final double noiseW;

  /// Maps a phoneme string to its model token ids.
  final Map<String, List<int>> phonemeIdMap;

  /// Looks up a required special phoneme ID, throwing [StateError] with a
  /// clear message if the symbol is absent or its id list is empty.
  int _requireSymbol(String symbol) {
    final ids = phonemeIdMap[symbol];
    if (ids == null || ids.isEmpty) {
      throw StateError(
        'PiperModelConfig: phoneme_id_map has no entry for "$symbol"',
      );
    }
    return ids.first;
  }

  /// ID of the BOS symbol (`^`).
  int get bosId => _requireSymbol('^');

  /// ID of the PAD symbol (`_`).
  int get padId => _requireSymbol('_');

  /// ID of the EOS symbol (`$`).
  int get eosId => _requireSymbol('\$');

  /// Tokenizes [ipa] into the flat `Int64List` sequence consumed by Piper:
  ///
  /// `[BOS, PAD, id_1, PAD, id_2, ..., PAD, EOS]`
  ///
  /// Iterates over Unicode code points. Phonemes absent from [phonemeIdMap]
  /// are skipped and reported through [onMissing].
  Int64List tokenizeIpa(String ipa, {void Function(String phoneme)? onMissing}) {
    final ids = <int>[bosId];
    for (final rune in ipa.runes) {
      final phoneme = String.fromCharCode(rune);
      final mapped = phonemeIdMap[phoneme];
      if (mapped == null) {
        onMissing?.call(phoneme);
        continue;
      }
      ids.add(padId);
      ids.addAll(mapped);
    }
    ids.add(padId);
    ids.add(eosId);
    return Int64List.fromList(ids);
  }
}

/// Converts float32 audio samples in `[-1.0, 1.0]` to signed 16-bit PCM.
///
/// Values outside `[-1.0, 1.0]` are clamped. `NaN` samples are treated as
/// silence (0) since they have no meaningful numeric value.
Int16List float32ToPcm16(Float32List samples) {
  final pcm = Int16List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    final sample = samples[i];
    final clamped = sample.isNaN ? 0.0 : sample.clamp(-1.0, 1.0);
    pcm[i] = (clamped * 32767.0).round();
  }
  return pcm;
}

/// Converts a duration in milliseconds to a whole number of samples.
int _msToSamples(int milliseconds, int sampleRate) {
  if (milliseconds <= 0) return 0;
  return (sampleRate * milliseconds / 1000).round();
}

/// Returns [pcm] with silent (zero) samples prepended and appended.
///
/// Piper clips start and stop abruptly. A short run of silence at both ends
/// stops the first phoneme from being clipped by audio-buffer scheduling and
/// gives the ear a clean onset/offset (see [leadingSilenceMs] /
/// [trailingSilenceMs] on `PiperTtsService` for the tuned defaults).
///
/// [pcm] is never mutated; a new buffer of
/// `leading + pcm.length + trailing` samples is returned.
Int16List padPcm16WithSilence(
  Int16List pcm, {
  required int sampleRate,
  required int leadingSilenceMs,
  required int trailingSilenceMs,
}) {
  final leadingSamples = _msToSamples(leadingSilenceMs, sampleRate);
  final trailingSamples = _msToSamples(trailingSilenceMs, sampleRate);
  final padded = Int16List(leadingSamples + pcm.length + trailingSamples);
  // Int16List is zero-filled, so the padding regions are already silence.
  padded.setRange(leadingSamples, leadingSamples + pcm.length, pcm);
  return padded;
}

/// Playback length of [samples] PCM16 samples at [sampleRate].
Duration pcm16DurationOfSampleCount(int samples, int sampleRate) {
  if (sampleRate <= 0 || samples <= 0) return Duration.zero;
  return Duration(microseconds: (samples * 1000000 / sampleRate).round());
}

/// Playback length of the PCM16 buffer [pcm] at [sampleRate].
Duration pcm16Duration(Int16List pcm, int sampleRate) =>
    pcm16DurationOfSampleCount(pcm.length, sampleRate);

/// Encodes signed 16-bit PCM samples as little-endian bytes.
Uint8List pcm16ToLittleEndianBytes(Int16List pcm) {
  final bytes = Uint8List(pcm.length * 2);
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < pcm.length; i++) {
    data.setInt16(i * 2, pcm[i], Endian.little);
  }
  return bytes;
}
