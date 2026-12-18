import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/ads/ad_banner.dart';
import 'core/audio/piper_tts_service.dart';
import 'core/notifications/reminder_service.dart';
import 'core/notifications/reminder_settings_provider.dart';
import 'core/theme/app_theme.dart';
import 'data/database/user_database.dart';
import 'data/repositories/words_repository.dart';
import 'features/bookmarks/bookmarks_screen.dart';
import 'features/onboarding/onboarding_provider.dart';
import 'features/onboarding/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Start the ads SDK in the background; it never blocks app startup.
  AdConfig.initialize().ignore();

  // Initialise the notification channel once using the same service instance
  // that reminderServiceProvider will expose to the rest of the app.
  final reminderService = ReminderService();
  await reminderService.init();

  runApp(
    ProviderScope(
      overrides: [
        reminderServiceProvider.overrideWithValue(reminderService),
      ],
      child: const KeyReadApp(),
    ),
  );
}

/// Coordinates first-launch initialization of the bundled phonics database,
/// user bookmarks/history database, and offline Piper TTS voice session.
final appInitializationProvider = FutureProvider<void>((ref) async {
  await Future.wait<Object?>([
    ref.watch(wordsRepositoryProvider.future),
    ref.watch(userDatabaseProvider.future),
    ref.watch(piperTtsServiceProvider.future),
  ]);
});

class KeyReadApp extends ConsumerWidget {
  const KeyReadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initAsync = ref.watch(appInitializationProvider);

    return MaterialApp(
      title: 'KeyRead',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: initAsync.when(
        loading: () => const _InitializationLoadingScreen(),
        error: (error, _) => _InitializationErrorScreen(
          error: error,
          onRetry: () => ref.invalidate(appInitializationProvider),
        ),
        data: (_) => const _OnboardingGate(),
      ),
    );
  }
}

/// Checks whether onboarding has been completed and routes accordingly.
class _OnboardingGate extends ConsumerWidget {
  const _OnboardingGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingAsync = ref.watch(onboardingCompletedProvider);
    return onboardingAsync.when(
      loading: () => const _InitializationLoadingScreen(),
      error: (_, _) => const BookmarksScreen(),
      data: (completed) =>
          completed ? const BookmarksScreen() : const OnboardingScreen(),
    );
  }
}

class _InitializationLoadingScreen extends StatelessWidget {
  const _InitializationLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: KeycapStyle.cobalt(
                    borderRadius: AppSpacing.radiusDefault,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'K',
                    style: AppTypography.headlineSm.copyWith(
                      color: AppColors.lightOnPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.gutterLg),
                Text(
                  'KeyRead',
                  style: AppTypography.headlineSm,
                ),
                const SizedBox(height: AppSpacing.gutterSm),
                Text(
                  'Preparing offline dictionary and voice...',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.lightOnSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.section),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.cobaltElectric,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InitializationErrorScreen extends StatelessWidget {
  const _InitializationErrorScreen({
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.lightError,
                  size: 40,
                ),
                const SizedBox(height: AppSpacing.gutterMd),
                Text(
                  'Could not initialize offline data',
                  style: AppTypography.titleLg,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.gutterSm),
                Text(
                  '$error',
                  key: const Key('init_error_details'),
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.lightOnSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.gutterLg),
                ElevatedButton(
                  onPressed: onRetry,
                  child: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
