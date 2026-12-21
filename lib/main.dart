import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/ads/ad_banner.dart';
import 'core/ads/consent_service.dart';
import 'core/ads/interstitial_ad_service.dart';
import 'core/audio/piper_tts_service.dart';
import 'core/notifications/reminder_service.dart';
import 'core/notifications/reminder_settings_provider.dart';
import 'core/platform/word_intent_service.dart';
import 'core/preferences/reading_preferences_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'data/database/user_database.dart';
import 'data/repositories/words_repository.dart';
import 'features/onboarding/onboarding_provider.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/word_breakdown/word_breakdown_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final consentService = ConsentService();
  final interstitialAdService = InterstitialAdService(
    canRequestAds: () => consentService.canRequestAds,
  );
  // Gather UMP consent and start the ads SDK in the background so startup is
  // never blocked.
  consentService
      .gatherConsent(
        onCanRequestAds: () async {
          await AdConfig.initialize();
          await interstitialAdService.preload();
        },
      )
      .ignore();

  // Initialise the notification channel once using the same service instance
  // that reminderServiceProvider will expose to the rest of the app.
  final reminderService = ReminderService();
  try {
    await reminderService.init();
  } catch (_) {
    // Don't let a notification init failure prevent the app from opening.
  }

  runApp(
    ProviderScope(
      overrides: [
        reminderServiceProvider.overrideWithValue(reminderService),
        consentServiceProvider.overrideWithValue(consentService),
        interstitialAdServiceProvider.overrideWithValue(interstitialAdService),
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

class KeyReadApp extends ConsumerStatefulWidget {
  const KeyReadApp({super.key});

  @override
  ConsumerState<KeyReadApp> createState() => _KeyReadAppState();
}

class _KeyReadAppState extends ConsumerState<KeyReadApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<String>? _intentSub;
  bool _initialIntentChecked = false;
  bool _defaultReminderSynced = false;
  String? _queuedWord;

  @override
  void initState() {
    super.initState();
    final intentService = ref.read(wordIntentServiceProvider);
    _intentSub = intentService.wordStream.listen(_handleIncomingWord);
    if (!_initialIntentChecked) {
      _initialIntentChecked = true;
      intentService.getInitialWord().then((word) {
        if (!mounted || word == null) return;
        _handleIncomingWord(word);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(appInitializationProvider).hasValue) {
        _syncDefaultReminderOnce();
      }
    });
  }

  void _syncDefaultReminderOnce() {
    if (_defaultReminderSynced) return;
    _defaultReminderSynced = true;
    unawaited(
      ref.read(reminderSettingsProvider.notifier).syncDefaultReminder(),
    );
  }

  @override
  void dispose() {
    _intentSub?.cancel();
    super.dispose();
  }

  void _handleIncomingWord(String word) {
    _queuedWord = word;
    if (ref.read(appInitializationProvider).hasValue) {
      _flushQueuedWord();
    }
  }

  void _flushQueuedWord() {
    final word = _queuedWord;
    if (word == null) return;
    _queuedWord = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      if (navigator == null) {
        _queuedWord ??= word;
        return;
      }
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => WordBreakdownScreen(word: word),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<void>>(appInitializationProvider, (_, next) {
      if (next.hasValue) {
        _flushQueuedWord();
        _syncDefaultReminderOnce();
      }
    });

    final initAsync = ref.watch(appInitializationProvider);
    final themeModeAsync = ref.watch(themeModeProvider);
    final readingPrefs =
        ref.watch(readingPreferencesProvider).value ??
        const ReadingPreferences();

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'KeyRead',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeModeAsync.value ?? ThemeMode.light,
      builder: (context, child) {
        var content = child ?? const SizedBox.shrink();
        if (readingPrefs.extraLetterSpacing) {
          content = DefaultTextStyle.merge(
            style: const TextStyle(letterSpacing: 0.8),
            child: content,
          );
        }
        if (readingPrefs.textScale != ReadingTextScale.standard) {
          final media = MediaQuery.of(context);
          content = MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(
                media.textScaler.scale(1.0) * readingPrefs.textScale.factor,
              ),
            ),
            child: content,
          );
        }
        return content;
      },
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
      error: (_, _) => const AppShell(),
      data: (completed) =>
          completed ? const AppShell() : const OnboardingScreen(),
    );
  }
}

class _InitializationLoadingScreen extends StatelessWidget {
  const _InitializationLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.surface,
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
                    backgroundColor: palette.cobalt,
                    borderColor: palette.cobaltLip,
                    lipColor: palette.cobaltLip,
                    borderRadius: AppSpacing.radiusDefault,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'K',
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.gutterLg),
                Text(
                  'KeyRead',
                  style: AppTypography.headlineSm.copyWith(
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.gutterSm),
                Text(
                  'Preparing offline dictionary and voice...',
                  style: AppTypography.bodyMd.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.section),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: palette.cobalt,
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
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  color: palette.error,
                  size: 40,
                ),
                const SizedBox(height: AppSpacing.gutterMd),
                Text(
                  'Could not initialize offline data',
                  style: AppTypography.titleLg.copyWith(
                    color: palette.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.gutterSm),
                Text(
                  '$error',
                  key: const Key('init_error_details'),
                  style: AppTypography.bodyMd.copyWith(
                    color: palette.onSurfaceVariant,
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
