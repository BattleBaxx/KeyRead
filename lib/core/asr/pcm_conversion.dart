import 'dart:typed_data';

/// Converts little-endian signed 16-bit PCM bytes to float32 samples
/// normalized to `[-1.0, 1.0]`.
///
/// The `record` plugin delivers PCM16 chunks in little-endian byte order on
/// Android. Samples are scaled by `32768` so the full int16 range maps onto
/// `[-1.0, 1.0]` (`-32768` -> `-1.0`, `32767` -> just under `1.0`). Byte order
/// is read explicitly, independent of the host platform's endianness.
///
/// A trailing odd byte (an incomplete sample split across chunks) is ignored.
Float32List pcm16BytesToFloat32(Uint8List bytes) {
  final sampleCount = bytes.length ~/ 2;
  final samples = Float32List(sampleCount);
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < sampleCount; i++) {
    samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return samples;
}