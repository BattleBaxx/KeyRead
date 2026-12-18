import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/onboarding/onboarding_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('onboardingCompletedProvider', () {
    test('returns false when key is absent', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final result = await container.read(onboardingCompletedProvider.future);
      expect(result, isFalse);
    });

    test('returns true when key is set to true', () async {
      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final result = await container.read(onboardingCompletedProvider.future);
      expect(result, isTrue);
    });
  });

  group('completeOnboarding', () {
    test('sets onboarding_completed to true', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await completeOnboarding();

      expect(prefs.getBool('onboarding_completed'), isTrue);
    });
  });
}
