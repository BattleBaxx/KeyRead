import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bridges Dart Word of the Day + streak updates to the native Android
/// home screen widget via a [MethodChannel].
class HomeWidgetService {
  static const String channelName = 'com.battlebaxx.keyread/widget';
  static const String updateMethod = 'updateWotdWidget';

  final MethodChannel _channel;

  HomeWidgetService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// Saves the latest Word of the Day data and refreshes all Android home
  /// screen widget instances. Silently returns on unsupported platforms or
  /// when the platform channel is unavailable.
  Future<void> updateWotdWidget({
    required String word,
    required String chunks,
    required String meaning,
    required int streak,
  }) async {
    try {
      await _channel.invokeMethod<void>(updateMethod, <String, Object>{
        'word': word,
        'chunks': chunks,
        'meaning': meaning,
        'streak': streak,
      });
    } on MissingPluginException {
      // Unsupported platform or test environment without channel handler.
    } on PlatformException {
      // Ignore transient platform failures when refreshing the widget.
    }
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (ref) => HomeWidgetService(),
);
