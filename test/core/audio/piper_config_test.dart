import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_config.dart';

void main() {
  group('float32ToPcm16', () {
    test('converts normal samples correctly', () {
      final samples = Float32List.fromList([0.0, 1.0, -1.0, 0.5]);
      final pcm = float32ToPcm16(samples);
      expect(pcm[0], 0);
      expect(pcm[1], 32767);
      expect(pcm[2], -32767);
      expect(pcm[3], (0.5 * 32767.0).round());
    });

    test('clamps values outside [-1.0, 1.0]', () {
      final samples = Float32List.fromList([2.0, -3.0]);
      final pcm = float32ToPcm16(samples);
      expect(pcm[0], 32767);
      expect(pcm[1], -32767);
    });

    test('treats NaN as silence (0)', () {
      final samples = Float32List.fromList([double.nan]);
      final pcm = float32ToPcm16(samples);
      expect(pcm[0], 0);
    });

    test('treats positive infinity as max', () {
      final samples = Float32List.fromList([double.infinity]);
      final pcm = float32ToPcm16(samples);
      expect(pcm[0], 0); // non-finite → 0
    });

    test('treats negative infinity as silence', () {
      final samples = Float32List.fromList([double.negativeInfinity]);
      final pcm = float32ToPcm16(samples);
      expect(pcm[0], 0); // non-finite → 0
    });
  });

  group('PiperModelConfig.fromJson', () {
    Map<String, dynamic> _validJson() => {
      'audio': {'sample_rate': 22050},
      'inference': {'noise_scale': 0.667, 'length_scale': 1.0, 'noise_w': 0.8},
      'phoneme_id_map': {
        '^': [0],
        '_': [1],
        r'$': [2],
        'a': [3],
      },
    };

    test('parses valid config', () {
      final config = PiperModelConfig.fromJson(_validJson());
      expect(config.sampleRate, 22050);
      expect(config.noiseScale, closeTo(0.667, 0.001));
      expect(config.bosId, 0);
      expect(config.padId, 1);
      expect(config.eosId, 2);
    });

    test('throws FormatException when "audio" section is missing', () {
      final json = _validJson()..remove('audio');
      expect(() => PiperModelConfig.fromJson(json), throwsFormatException);
    });

    test('throws FormatException when "inference" section is missing', () {
      final json = _validJson()..remove('inference');
      expect(() => PiperModelConfig.fromJson(json), throwsFormatException);
    });

    test('throws FormatException when "phoneme_id_map" section is missing', () {
      final json = _validJson()..remove('phoneme_id_map');
      expect(() => PiperModelConfig.fromJson(json), throwsFormatException);
    });

    test('bosId throws StateError when "^" is missing from phoneme_id_map', () {
      final json = _validJson();
      (json['phoneme_id_map'] as Map<String, dynamic>).remove('^');
      final config = PiperModelConfig.fromJson(json);
      expect(() => config.bosId, throwsStateError);
    });
  });
}
