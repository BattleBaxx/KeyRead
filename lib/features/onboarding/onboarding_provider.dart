import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Key used in [SharedPreferences] to track whether the user has seen the
/// onboarding tutorial.
const String _onboardingKey = 'onboarding_completed';

/// Marks the onboarding as completed in [SharedPreferences].
///
/// Called from [OnboardingScreen] on "Get Started" or "Skip".
Future<void> completeOnboarding() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_onboardingKey, true);
}

/// Whether the onboarding tutorial has been completed (or skipped).
///
/// Returns `false` on first launch. Watched by `KeyReadApp` to decide whether
/// to show [OnboardingScreen] or [BookmarksScreen].
final onboardingCompletedProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_onboardingKey) ?? false;
});
