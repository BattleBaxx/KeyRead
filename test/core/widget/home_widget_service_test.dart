import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/widget/home_widget_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(HomeWidgetService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('HomeWidgetService', () {
    test('sends updateWotdWidget with exact payload map', () async {
      MethodCall? capturedCall;
      messenger.setMockMethodCallHandler(channel, (call) async {
        capturedCall = call;
        return null;
      });

      final service = HomeWidgetService(channel: channel);
      await service.updateWotdWidget(
        word: 'receipt',
        chunks: 're · ceipt',
        meaning: 'Written proof of payment',
        streak: 5,
      );

      expect(capturedCall, isNotNull);
      expect(capturedCall!.method, 'updateWotdWidget');
      expect(capturedCall!.arguments, <String, Object>{
        'word': 'receipt',
        'chunks': 're · ceipt',
        'meaning': 'Written proof of payment',
        'streak': 5,
      });
    });

    test('swallows MissingPluginException silently', () async {
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw MissingPluginException('No implementation found');
      });

      final service = HomeWidgetService(channel: channel);
      await expectLater(
        service.updateWotdWidget(
          word: 'colonel',
          chunks: 'co · lo · nel',
          meaning: 'A senior army officer',
          streak: 0,
        ),
        completes,
      );
    });

    test('swallows PlatformException silently', () async {
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(code: 'WIDGET_ERROR', message: 'boom');
      });

      final service = HomeWidgetService(channel: channel);
      await expectLater(
        service.updateWotdWidget(
          word: 'pharaoh',
          chunks: 'pha · raoh',
          meaning: 'Ruler of ancient Egypt',
          streak: 12,
        ),
        completes,
      );
    });
  });
}
