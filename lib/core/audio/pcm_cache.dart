import 'dart:collection';
import 'dart:typed_data';

/// Fixed-capacity least-recently-used cache of final PCM16 clip buffers.
///
/// Learners re-tap the same keycap far more often than they introduce new IPA
/// strings, so keeping the most recent clips in memory lets repeat taps skip
/// ONNX synthesis entirely and play immediately.
///
/// Pure Dart (no plugin imports) so eviction behaviour is unit-testable.
/// Buffers are handed out by reference and must be treated as immutable by
/// callers; playback encodes a fresh byte copy per utterance.
class PcmBufferCache {
  PcmBufferCache({required this.capacity})
      : assert(capacity > 0, 'capacity must be positive');

  /// Maximum number of buffers retained before the least recently used one is
  /// evicted.
  final int capacity;

  /// Insertion order doubles as recency order: the first key is the coldest.
  final LinkedHashMap<String, Int16List> _entries =
      LinkedHashMap<String, Int16List>();

  /// Builds the cache key for [ipa] at a given [slow] speed setting.
  static String keyFor(String ipa, {required bool slow}) => '$ipa|$slow';

  /// Number of buffers currently cached.
  int get length => _entries.length;

  /// Whether [key] is currently cached (without changing recency).
  bool containsKey(String key) => _entries.containsKey(key);

  /// Returns the buffer for [key], marking it as most recently used, or `null`
  /// on a miss.
  Int16List? operator [](String key) {
    final cached = _entries.remove(key);
    if (cached == null) return null;
    // Re-insert at the warm end to record the hit.
    _entries[key] = cached;
    return cached;
  }

  /// Stores [pcm] under [key], evicting the least recently used entry when the
  /// cache is full.
  void put(String key, Int16List pcm) {
    _entries.remove(key);
    _entries[key] = pcm;
    while (_entries.length > capacity) {
      _entries.remove(_entries.keys.first);
    }
  }

  /// Drops every cached buffer.
  void clear() => _entries.clear();
}
