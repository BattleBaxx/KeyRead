import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/asr/pcm_conversion.dart';

/// Encodes [samples] as little-endian PCM16 bytes (the format `record`
/// delivers on Android).
Uint8List _pcm16Bytes(List<int> samples) {
  final bytes = Uint8List(samples.length * 2);
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  return bytes;
}

void main() {
  group('pcm16BytesToFloat32', () {
    test('maps zero to 0.0', () {
      final samples = pcm16BytesToFloat32(_pcm16Bytes([0, 0]));
      expect(samples, Float32List.fromList([0.0, 0.0]));
    });

    test('maps the int16 minimum (-32768) to -1.0', () {
      final samples = pcm16BytesToFloat32(_pcm16Bytes([-32768]));
      expect(samples[0], -1.0);
    });

    test('maps the int16 maximum (32767) to just under 1.0', () {
      final samples = pcm16BytesToFloat32(_pcm16Bytes([32767]));
      expect(samples[0], closeTo(32767 / 32768, 1e-7));
      expect(samples[0], lessThan(1.0));
    });

    test('reads little-endian byte order regardless of host endianness', () {
      // 0x1234 stored little-endian is [0x34, 0x12]. A big-endian read would
      // yield 0x3412 (13330) instead of 0x1234 (4660).
      final samples = pcm16BytesToFloat32(Uint8List.fromList([0x34, 0x12]));
      expect(samples[0], closeTo(4660 / 32768, 1e-7));
    });

    test('decodes negative samples as signed two\'s complement', () {
      // -2 stored little-endian is [0xFE, 0xFF].
      final samples = pcm16BytesToFloat32(Uint8List.fromList([0xFE, 0xFF]));
      expect(samples[0], closeTo(-2 / 32768, 1e-7));
    });

    test('converts a mixed chunk sample-by-sample', () {
      final samples = pcm16BytesToFloat32(
        _pcm16Bytes([0, 16384, -16384, 32767, -32768]),
      );

      expect(samples.length, 5);
      expect(samples[0], 0.0);
      expect(samples[1], closeTo(0.5, 1e-7));
      expect(samples[2], closeTo(-0.5, 1e-7));
      expect(samples[3], closeTo(32767 / 32768, 1e-7));
      expect(samples[4], -1.0);
    });

    test('keeps every sample within [-1.0, 1.0]', () {
      final samples = pcm16BytesToFloat32(
        _pcm16Bytes([-32768, -1, 0, 1, 32767]),
      );
      for (final sample in samples) {
        expect(sample, greaterThanOrEqualTo(-1.0));
        expect(sample, lessThanOrEqualTo(1.0));
      }
    });

    test('ignores a trailing odd byte (incomplete sample)', () {
      final bytes = Uint8List.fromList([0x00, 0x00, 0x34, 0x12, 0xFF]);
      final samples = pcm16BytesToFloat32(bytes);

      expect(samples.length, 2);
      expect(samples[0], 0.0);
      expect(samples[1], closeTo(4660 / 32768, 1e-7));
    });

    test('returns an empty list for empty input', () {
      expect(pcm16BytesToFloat32(Uint8List(0)), isEmpty);
    });

    test('returns an empty list for a single stray byte', () {
      expect(pcm16BytesToFloat32(Uint8List.fromList([0x42])), isEmpty);
    });
  });
}