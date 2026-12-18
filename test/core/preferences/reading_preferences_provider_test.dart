import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/preferences/reading_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppHaptics.enabled = true;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    AppHaptics.enabled = true;
  });

  test('defaults to standard text scale, normal spacing, haptics enabled',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final prefs = await container.read(readingPreferencesProvider.future);
    expect(prefs, const ReadingPreferences());
    expect(prefs.textScale, ReadingTextScale.standard);
    expect(prefs.textScale.factor, 1.0);
    expect(prefs.textScale.label, 'Standard');
    expect(prefs.extraLetterSpacing, isFalse);
    expect(prefs.hapticsEnabled, isTrue);
    expect(AppHaptics.enabled, isTrue);
  });

  test('persists preferences across provider container restarts', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(readingPreferencesProvider.future);
    final notifier = container.read(readingPreferencesProvider.notifier);

    await notifier.setTextScale(ReadingTextScale.extraLarge);
    await notifier.setExtraLetterSpacing(true);
    await notifier.setHapticsEnabled(false);

    expect(
      container.read(readingPreferencesProvider).value,
      const ReadingPreferences(
        textScale: ReadingTextScale.extraLarge,
        extraLetterSpacing: true,
        hapticsEnabled: false,
      ),
    );
    expect(AppHaptics.enabled, isFalse);

    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('reading_text_scale'), 'extraLarge');
    expect(sp.getBool('reading_extra_spacing'), isTrue);
    expect(sp.getBool('haptics_enabled'), isFalse);

    // Simulate app restart with a fresh ProviderContainer.
    AppHaptics.enabled = true;
    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);

    final restored = await restarted.read(readingPreferencesProvider.future);
    expect(restored.textScale, ReadingTextScale.extraLarge);
    expect(restored.textScale.factor, 1.30);
    expect(restored.textScale.label, 'Extra Large');
    expect(restored.extraLetterSpacing, isTrue);
    expect(restored.hapticsEnabled, isFalse);
    expect(AppHaptics.enabled, isFalse);
  });

  test('reads persisted large text scale', () async {
    SharedPreferences.setMockInitialValues({'reading_text_scale': 'large'});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final prefs = await container.read(readingPreferencesProvider.future);
    expect(prefs.textScale, ReadingTextScale.large);
    expect(prefs.textScale.factor, 1.15);
    expect(prefs.textScale.label, 'Large');
  });

  test('setHapticsEnabled syncs AppHaptics.enabled immediately and gates feedback',
      () async {
    var hapticCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        hapticCalls++;
      }
      return null;
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(readingPreferencesProvider.future);
    AppHaptics.lightImpact();
    expect(hapticCalls, 1);

    final disableFuture = container
        .read(readingPreferencesProvider.notifier)
        .setHapticsEnabled(false);
    // Synced synchronously before awaiting SharedPreferences.
    expect(AppHaptics.enabled, isFalse);
    await disableFuture;

    AppHaptics.lightImpact();
    expect(hapticCalls, 1);

    await container
        .read(readingPreferencesProvider.notifier)
        .setHapticsEnabled(true);
    expect(AppHaptics.enabled, isTrue);
    AppHaptics.lightImpact();
    expect(hapticCalls, 2);
  });
}
