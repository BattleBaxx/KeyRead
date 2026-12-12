import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/piper_config.dart';

void main() {
  // `tokenizeIpa` lives on the pure-Dart PiperModelConfig so it can be verified
  // against the real bundled model without loading the ONNX runtime. It is
  // delegated to by PiperTtsService.tokenizeIpa.
  late PiperModelConfig config;

  setUpAll(() {
    final file = File('assets/tts/en_US-lessac-medium.onnx.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    config = PiperModelConfig.fromJson(json);
  });

  group('PiperModelConfig', () {
    test('parses sample rate and inference scales from the bundled json', () {
      expect(config.sampleRate, 22050);
      expect(config.noiseScale, closeTo(0.667, 1e-9));
      expect(config.lengthScale, closeTo(1.0, 1e-9));
      expect(config.noiseW, closeTo(0.8, 1e-9));
    });

    test('derives BOS/PAD/EOS ids from the phoneme map', () {
      expect(config.bosId, 1); // "^"
      expect(config.padId, 0); // "_"
      expect(config.eosId, 2); // r"$"
    });
  });

  group('tokenizeIpa', () {
    test('wraps phoneme ids with BOS, interleaved PAD, and trailing EOS', () {
      // "hi" -> h = 20, i = 21.
      expect(
        config.tokenizeIpa('hi'),
        Int64List.fromList([1, 0, 20, 0, 21, 0, 2]),
      );
    });

    test('tokenizes a realistic IPA string with stress and vowel length', () {
      // "wˈɪnd" -> w=35, ˈ=120, ɪ=74, n=26, d=17.
      expect(
        config.tokenizeIpa('wˈɪnd'),
        Int64List.fromList([1, 0, 35, 0, 120, 0, 74, 0, 26, 0, 17, 0, 2]),
      );
    });

    test('skips unknown characters and reports them', () {
      final missing = <String>[];
      final ids = config.tokenizeIpa('h€i', onMissing: missing.add);

      expect(missing, ['€']);
      expect(ids, Int64List.fromList([1, 0, 20, 0, 21, 0, 2]));
    });

    test('returns BOS + PAD + EOS for an empty string', () {
      expect(config.tokenizeIpa(''), Int64List.fromList([1, 0, 2]));
    });
  });

  group('float32-to-PCM16 conversion', () {
    test('scales samples to Int16 and clamps out-of-range values', () {
      final pcm = float32ToPcm16(
        Float32List.fromList([0.0, 1.0, -1.0, 0.5, 2.0, -2.0]),
      );

      expect(pcm[0], 0);
      expect(pcm[1], 32767);
      expect(pcm[2], -32767);
      expect(pcm[3], 16384); // 0.5 * 32767 = 16383.5 -> round half away
      expect(pcm[4], 32767); // clamped
      expect(pcm[5], -32767); // clamped
    });

    test('encodes PCM16 as little-endian bytes', () {
      final bytes = pcm16ToLittleEndianBytes(
        Int16List.fromList([1, 0x1234, -2]),
      );

      expect(bytes, [0x01, 0x00, 0x34, 0x12, 0xFE, 0xFF]);
    });
  });
}
