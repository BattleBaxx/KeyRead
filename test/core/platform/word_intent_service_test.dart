import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/platform/word_intent_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.battlebaxx.keyread/intent');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('extractLookupWord', () {
    test('returns lowercase plain word', () {
      expect(extractLookupWord('receipt'), 'receipt');
    });

    test('lowercases mixed-case word', () {
      expect(extractLookupWord('PhOnIcS'), 'phonics');
    });

    test('strips surrounding punctuation and whitespace', () {
      expect(extractLookupWord('  "Receipt!"  '), 'receipt');
      expect(extractLookupWord('(schedule).'), 'schedule');
    });

    test('extracts first word from multi-word sentence', () {
      expect(extractLookupWord('Look up Colonel today'), 'look');
    });

    test('preserves apostrophes and normalizes curly apostrophe', () {
      expect(extractLookupWord("don't"), "don't");
      expect(extractLookupWord("Don\u2019t stop"), "don't");
    });

    test('preserves hyphenated words', () {
      expect(extractLookupWord('Well-known!'), 'well-known');
    });

    test('returns null for null, blank, or digits/punctuation only', () {
      expect(extractLookupWord(null), isNull);
      expect(extractLookupWord(''), isNull);
      expect(extractLookupWord('   \t\n  '), isNull);
      expect(extractLookupWord('12345'), isNull);
      expect(extractLookupWord('!!! ---'), isNull);
    });
  });

  group('WordIntentService', () {
    test('getInitialWord returns normalized word from channel', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getInitialWord');
        return '  "Colonel!"  ';
      });

      final service = WordIntentService(channel: channel);
      addTearDown(service.dispose);

      expect(await service.getInitialWord(), 'colonel');
    });

    test('getInitialWord returns null when plugin is missing', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw MissingPluginException('No implementation');
      });

      final service = WordIntentService(channel: channel);
      addTearDown(service.dispose);

      expect(await service.getInitialWord(), isNull);
    });

    test('wordStream emits normalized words on onWordIntent callback',
        () async {
      final service = WordIntentService(channel: channel);
      addTearDown(service.dispose);

      final emitted = <String>[];
      final sub = service.wordStream.listen(emitted.add);
      addTearDown(sub.cancel);

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const codec = StandardMethodCodec();

      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(const MethodCall('onWordIntent', '  Well-Known! ')),
        (_) {},
      );
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(const MethodCall('onWordIntent', '   ')),
        (_) {},
      );
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(const MethodCall('onWordIntent', "Don\u2019t")),
        (_) {},
      );

      await pumpEventQueue();
      expect(emitted, ['well-known', "don't"]);
    });
  });
}
