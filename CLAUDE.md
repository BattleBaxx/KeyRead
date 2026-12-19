# KeyRead

A Flutter phonics dictionary Android app that helps users learn word pronunciation through chunked breakdowns, IPA transcriptions, and text-to-speech.

> **Progress log:** Read [docs/PROGRESS.md](docs/PROGRESS.md) at the start of a session for current status, merged PRs, product decisions, and remaining backlog — and update it whenever a PR is merged or decisions/test counts change.

## Tech Stack

- **Framework:** Flutter (Dart), Android-only target
- **UI:** `material_ui: ^1.1.0` (`package:material_ui/material_ui.dart`; `package:flutter/material.dart` is deprecated on Flutter 3.47+ — always use `material_ui`)
- **State management:** Riverpod 3.5.x (`AsyncNotifierProvider`, `FutureProvider.family`, `FutureProvider.autoDispose`)
- **Databases:** sqflite — two separate DBs:
  - `words.db` — bundled read-only phonics dictionary (`entries` + `chunks` tables)
  - `user_data.db` (v3) — user bookmarks, history, activity streaks, and spaced-repetition `practice_progress`
- **TTS:** Piper ONNX model running in a background Dart isolate (`piper_tts_service.dart`), default 1.0x speed
- **Audio:** `flutter_pcm_sound` for PCM playback
- **Notifications:** `flutter_local_notifications` + `timezone` for daily reminders
- **Ads:** `google_mobile_ads` (production App/Banner/Interstitial IDs active in `kReleaseMode`; debug/profile builds use Google test ad units)
- **CI:** GitHub Actions (`.github/workflows/ci.yml`) running `flutter analyze` and `flutter test` on pushes/PRs to `main`
- **Testing:** `flutter_test` + `sqflite_common_ffi` for in-memory DB tests

## Project Structure

```
lib/
  core/
    ads/           — AdBanner widget (anchored adaptive + retry), InterstitialAdService (every 2 words, 60s cooldown), ConsentService (Google UMP GDPR consent)
    audio/         — PiperTtsService, PiperConfig, PcmBufferCache
    notifications/ — ReminderService, reminder settings provider
    platform/      — WordIntentService (Android PROCESS_TEXT / extra_word MethodChannel)
    preferences/   — ReadingPreferences, ReadingTextScale, AppHaptics
    streak/        — StreakService (pure computation, longest streak, 30-day activity)
    theme/         — AppColors, AppPalette, AppSpacing, AppTypography, KeycapStyle, AppTheme, themeModeProvider
    widget/        — HomeWidgetService (Android WOTD home screen widget MethodChannel)
    widgets/       — KeycapButton
    wotd/          — WotdService (word of the day)
  data/
    database/      — UserDatabase (v3), WordsDatabase
    models/        — WordEntry, PhonicsChunk
    repositories/  — WordsRepository (read-only queries, homophones, heteronyms, tricky words, patterns)
  features/
    bookmarks/     — Home screen (search, WOTD, bookmarks/recent lists, providers; embedded in AppShell)
    learn/         — Dedicated Learn tab with full-width tactile 3D keycap cards for all 5 tools
    listen_spell/  — Listen & Spell audio quiz mode (SRS-integrated)
    onboarding/    — First-launch 4-page onboarding tutorial
    patterns/      — Tricky phonics patterns guide (10 rules + word lists)
    phrase_reader/ — Paste-a-phrase tokenizer with tappable word lookup chips
    practice/      — Practice mode (Random / Due / Saved / Tricky decks, SRS, card audio)
    progress/      — Progress dashboard (stats, Words Mastered, Best Streak, weekly row, 30-day heatmap; standalone or embedded)
    settings/      — Settings screen (appearance/theme, reading comfort, haptics, reminders, data, replay tutorial, Privacy Policy & Privacy options), PrivacyPolicyScreen
    shell/         — AppShell 3-tab bottom navigation bar (Home · Learn · Progress) with docked AdBanner
    tricky_pairs/  — Same Spelling (heteronyms) and Same Sound (homophones) explorer
    word_breakdown/ — Word detail screen, phonics tiles, homophones strip, search bar
```

## Conventions

- **Branching:** `feat/<name>` for features, `fix/<name>` for bugfixes. PRs merge to `main`.
- **Testing:** TDD preferred. Tests use in-memory sqflite via `sqflite_common_ffi`.
- **Commits:** No `Co-Authored-By` lines. Short imperative messages.
- **Code style:** Follow existing patterns. Riverpod providers at bottom of file. Private helpers prefixed with `_`.
- **Material imports:** Always import `package:material_ui/material_ui.dart` (never `package:flutter/material.dart`).
- **Theming:** Always read colors from `context.palette` (`AppPalette` `ThemeExtension`), never hardcoded `AppColors.*` inside widgets, so Light and Dark modes stay consistent. `context.palette` defaults to `AppPalette.light` when no extension is registered (e.g. plain `MaterialApp()` in widget tests).
- **Unused parameters:** Use single underscores `(_, _)` (avoid `unnecessary_underscores`).
- **Accessibility:** Wrap custom `GestureDetector` controls in `Semantics`; maintain ≥48×48dp touch targets.
- **Theme tokens:** `AppTypography` tokens are `displayLg`, `displayLgMobile`, `headlineLg`, `headlineLgMobile`, `headlineSm`, `titleLg`, `titleMd`, `bodyLg`, `bodyMd`, `labelLg`, `labelSm`, `monoMd` (no `titleSm`).
- **Models & tests:** `WordEntry` is NOT a `const` constructor. In `test/data/user_database_test.dart`, the wrapper variable is `userDb` (`db` is the raw `sqflite` `Database`). `InstantSearchBar` debounces queries by 300ms (pump 300ms in widget tests).

## Key Patterns

- **Atomic asset writes & versioning:** `WordsDatabase.syncAsset()` (`words_db_version`) and `PiperTtsService.syncModelAssets()` (`piper_model_version`) write to `.tmp` with `flush: true`, atomically rename into place, clean up `.tmp` on failure, and only persist the version key after success.
- **Batch queries:** `WordsRepository` uses `_attachChunks()` to batch-fetch chunks in a single `IN (?)` query; `getWords()` fetches multiple headwords in one round-trip; `getRandomTrickyWords()` and `getWordsByPattern()` filter on `chunks` and attach chunks in batch.
- **DB concurrency & atomicity:** `UserDatabase` and `WordsDatabase` use `Future<Database>? _openFuture` to prevent concurrent open races; `toggleBookmark()` and `recordPracticeResult()` run inside SQLite transactions.
- **Spaced repetition (v3):** `UserDatabase.practice_progress` tracks `correct_count`, `miss_count`, `streak`, `next_review_at`, and `last_reviewed_at`. Intervals on correct answer: streak 1 → 1d, 2 → 3d, 3 → 7d, 4+ → 14d; miss resets streak to 0 and schedules immediate review. Mastered = `streak >= 2`.
- **PiperTtsService:** Keeps `1.0x` default speed. Guards `FlutterPcmSound.setup()` so repeated utterances skip redundant platform re-init until `stop()`/`dispose()`. Accepts optional `activeId` (`word_<id>`, `chunk_<id>_<order>`, `tip_...`, `meaning_...`) to avoid single-chunk collisions. Exposes `PiperTtsService.forTesting(...)` for unit/widget tests. `dispose()` uses a 500ms delayed force-kill after graceful shutdown.
- **DST-safe dates:** Normalize calendar dates to `DateTime.utc(d.year, d.month, d.day)` before stepping/diffing (`StreakService`, `WotdService`, `buildProgressStats`). `StreakService` also exposes `computeLongestStreak()` and `buildRecentActivity(days: 30)` for the Progress dashboard's `Best Streak` card and 3×10 heatmap. `BookmarksScreen` uses `WidgetsBindingObserver` to refresh WOTD and streak on `AppLifecycleState.resumed`.
- **Android intents (`PROCESS_TEXT`):** `WordIntentService` (`com.battlebaxx.keyread/intent`) receives `getInitialWord` and `onWordIntent` from `MainActivity.kt` for `ACTION_PROCESS_TEXT` and `"extra_word"`, normalizes via `extractLookupWord()`, and routes through `KeyReadApp`'s navigator key.
- **Android home widget:** `HomeWidgetService` (`com.battlebaxx.keyread/widget`) sends deduplicated `updateWotdWidget` payloads (`word`, `chunks`, `meaning`, `streak`) to `MainActivity.kt` / `KeyReadWotdWidgetProvider.kt`.
- **Reading comfort & haptics:** `readingPreferencesProvider` persists `ReadingTextScale` (`standard` 1.0x / `large` 1.15x / `extraLarge` 1.30x), `extraLetterSpacing`, and `hapticsEnabled`; applied in `KeyReadApp` via `MaterialApp.builder` and synced to `AppHaptics.enabled` so leaf widgets call `AppHaptics.lightImpact()` synchronously without provider subscriptions.
- **Android Gradle script:** `android/app/build.gradle.kts` imports `java.util.Properties` at the top because `android {}` DSL shadows `java`.
- **Read-only phonics tiles:** `PhonicsTile.onTap` is nullable (`VoidCallback?`); omit `onTap` on read-only tiles (`WotdCard`, `PracticeCard`) so parent taps propagate without haptics.
- **Fresh stats & patterns:** `progressStatsProvider` and `patternWordsProvider` use `FutureProvider.autoDispose` so data reloads fresh on every visit.
- **Homophones:** `homophonesProvider` on `WordBreakdownScreen` queries `WordsRepository.getHomophonesByIpa()`, excludes the current word, deduplicates by lowercase spelling, and renders a horizontal `SOUNDS LIKE` chip strip.
- **Theme mode:** `themeModeProvider` persists `theme_mode` (`light` | `dark` | `system`, defaulting to `ThemeMode.light`). `KeyReadApp` passes `theme: AppTheme.light`, `darkTheme: AppTheme.dark`, and `themeMode`.
- **First-launch routing & reminders:** `KeyReadApp` → `_OnboardingGate` (`onboarding_completed` pref) → `OnboardingScreen` (first launch replaces with `AppShell` + pushes `WordBreakdownScreen(word: 'receipt')`; Settings replay uses `isReplay: true`). `AppShell` hosts **Home · Learn · Progress** with `AdBanner(safeArea: false)` docked above the bar and mounts `ProgressScreen` only when selected so `progressStatsProvider` refreshes on every visit. Daily reminder defaults to ON at 9:00 AM via `ReminderSettingsNotifier.syncDefaultReminder()` (runs once on first launch after initialization; persists `false` if OS permission is denied).
- **Adaptive, interstitial & consent ads:** `ConsentService` gathers Google UMP consent at startup (`main.dart`) before `AdConfig.initialize()`, `AdBanner`, or `InterstitialAdService` request ads, and surfaces Settings → **Privacy options** when `PrivacyOptionsRequirementStatus.required`. `AdBanner` uses `AdSize.getLargeAnchoredAdaptiveBannerAdSize(width)` with exponential backoff retries and `WidgetsBindingObserver` resume recovery. `InterstitialAdService` triggers on `WordBreakdownScreen` open every 2 words with a 60-second cooldown, skips onboarding's sample word (`skipInterstitial: true`) and Practice / Listen & Spell rounds, retries offline loads with `30s / 60s / 120s` backoff, and never creates timers on unsupported platforms (e.g. widget tests).
- **Privacy Policy:** `PRIVACY_POLICY.md` at repo root is mirrored offline in `PrivacyPolicyScreen` (Settings → About), using native `com.battlebaxx.keyread/browser` (`openUrl`, `https://` only) with clipboard fallback.

## Notes

- All code review items **CR-01 through CR-19** are complete (`docs/CODE_REVIEW_TRACKER.md`, PRs #6–#10).
- Merged feature PRs on `main`: Onboarding (PR #11), Progress Dashboard (PR #12), Zero-Analyze + CI (PR #13), Homophones (PR #14), Tricky Phonics Patterns Guide (PR #15), Practice Decks + SRS + Card Audio (PR #16), Dark Mode Theme + Appearance Setting (PR #17), Android `PROCESS_TEXT` (PR #18), Progress Best Streak + 30-day Heatmap (PR #19), Android Home Screen Widget (PR #20), Phrase Reader (PR #21), Listen & Spell (PR #22), Reading Comfort & Haptics (PR #23), Tricky Pairs (PR #24), Home Tools Hub + Widget Sync + Gradle fix (PR #25), `PracticeCard` layout fix (PR #26), Home/Learn/Progress Bottom Navigation & Tactile Learn Tab (PR #27), Default-On Daily Reminder (PR #28), Home Keyboard Overflow Fix (PR #29), Interstitial Word Ads (PR #30), Production AdMob IDs (PR #31), Privacy Policy & Settings Link (PR #32), Google UMP GDPR Consent Flow (PR #33).
- Baseline verification on `main`: **0 `flutter analyze` issues**, **342 passing tests** (`flutter test`), `android/gradlew.bat :app:compileDebugKotlin` **BUILD SUCCESSFUL**, signed `flutter build appbundle --release` **133.19 MB**.
- Unused `cupertino_icons` and `permission_handler` were removed (notifications use `flutter_local_notifications`'s built-in permission API).
- Voice search / ASR was permanently removed (CR-05). No `sherpa_onnx` dependency. `assets/asr/` directory no longer exists.
- All code-side pre-release items are complete (production AdMob IDs, `PRIVACY_POLICY.md` + Settings link, Google UMP GDPR consent, local release keystore + verified signed `.aab`). Next step is uploading `app-release.aab` and completing declarations in Google Play Console.
- `.gitignore` ignores `docs/design/` and `docs/superpowers/` (while `docs/CODE_REVIEW_TRACKER.md` and explicitly tracked specs/plans remain tracked in git).
