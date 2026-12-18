import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String _intentChannelName = 'com.battlebaxx.keyread/intent';
final RegExp _lookupWordPattern = RegExp(r"[A-Za-z]+(?:['’\-][A-Za-z]+)*");

/// Extracts and normalizes the first lookup word token from [raw] intent text.
///
/// Handles punctuation, multi-word selections, contractions, and hyphenated
/// words. Curly apostrophes are normalized to ASCII `'` and the result is
/// lowercased. Returns `null` when no valid word token is present.
String? extractLookupWord(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final match = _lookupWordPattern.firstMatch(trimmed);
  if (match == null) return null;
  return match.group(0)!.replaceAll('’', "'").toLowerCase();
}

/// Bridges Android `PROCESS_TEXT` and `"extra_word"` deep-link intents into
/// the Flutter layer.
class WordIntentService {
  WordIntentService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_intentChannelName) {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel _channel;
  final StreamController<String> _wordController =
      StreamController<String>.broadcast();
  bool _disposed = false;

  /// Broadcast stream of normalized words delivered while the app is running.
  Stream<String> get wordStream => _wordController.stream;

  /// Returns the normalized launch intent word if any, clearing it on native.
  Future<String?> getInitialWord() async {
    try {
      final raw = await _channel.invokeMethod<String>('getInitialWord');
      return extractLookupWord(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onWordIntent' || _disposed) return;
    final args = call.arguments;
    final word = extractLookupWord(args is String ? args : null);
    if (word != null && !_wordController.isClosed) {
      _wordController.add(word);
    }
  }

  /// Releases the method channel handler and closes [wordStream].
  /// Safe to call multiple times.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _channel.setMethodCallHandler(null);
    _wordController.close();
  }
}

final wordIntentServiceProvider = Provider<WordIntentService>((ref) {
  final service = WordIntentService();
  ref.onDispose(service.dispose);
  return service;
});
