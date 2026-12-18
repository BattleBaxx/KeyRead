# KeyRead

A Flutter phonics dictionary Android app that helps users learn word pronunciation through chunked breakdowns, IPA transcriptions, and text-to-speech.

## Tech Stack

- **Framework:** Flutter (Dart), Android-only target
- **UI:** `material_ui: ^1.1.0` (`package:material_ui/material_ui.dart`; `package:flutter/material.dart` is deprecated on Flutter 3.47+ — always use `material_ui`)
- **State management:** Riverpod 3.5.x (`AsyncNotifierProvider`, `FutureProvider.family`, `FutureProvider.autoDispose`)
- **Databases:** sqflite — two separate DBs:
  - `words.db` — bundled read-only phonics dictionary (`entries` + `chunks` tables)
  - `user_data.db` — user bookmarks, history, activity streaks
- **TTS:** Piper ONNX model running in a background Dart isolate (`piper_tts_service.dart`)
- **Audio:** `flutter_pcm_sound` for PCM playback
- **Notifications:** `flutter_local_notifications` + `timezone` for daily reminders
- **Ads:** `google_mobile_ads` (currently using test IDs)
- **Testing:** `flutter_test` + `sqflite_common_ffi` for in-memory DB tests

## Project Structure

```
lib/
  core/
    ads/           — AdBanner widget (anchored adaptive + retry)
    audio/         — PiperTtsService, PiperConfig, PcmBufferCache
    notifications/ — ReminderService, reminder settings provider
    streak/        — StreakService (pure computation)
    theme/         — AppColors, AppSpacing, AppTypography, KeycapStyle, AppTheme
    widgets/       — KeycapButton
    wotd/          — WotdService (word of the day)
  data/
    database/      — UserDatabase, WordsDatabase
    models/        — WordEntry, PhonicsChunk
    repositories/  — WordsRepository (read-only queries)
  features/
    bookmarks/     — Home screen, bookmarks/recent lists, providers
    onboarding/    — First-launch 4-page onboarding tutorial
    practice/      — Practice mode (flashcard quiz)
    progress/      — Progress dashboard (stats + weekly activity)
    settings/      — Settings screen + reminder toggle + replay tutorial
    word_breakdown/ — Word detail screen, phonics tiles, search bar
```

## Conventions

- **Branching:** `feat/<name>` for features, `fix/<name>` for bugfixes. PRs merge to `main`.
- **Testing:** TDD preferred. Tests use in-memory sqflite via `sqflite_common_ffi`.
- **Commits:** No `Co-Authored-By` lines. Short imperative messages.
- **Code style:** Follow existing patterns. Riverpod providers at bottom of file. Private helpers prefixed with `_`.
- **Material imports:** Always import `package:material_ui/material_ui.dart` (never `package:flutter/material.dart`).
- **Unused parameters:** Use single underscores `(_, _)` (avoid `unnecessary_underscores`).
- **Accessibility:** Wrap custom `GestureDetector` controls in `Semantics`; maintain ≥48×48dp touch targets.
- **Theme tokens:** `AppTypography` tokens are `displayLg`, `displayLgMobile`, `headlineLg`, `headlineLgMobile`, `headlineSm`, `titleLg`, `titleMd`, `bodyLg`, `bodyMd`, `labelLg`, `labelSm`, `monoMd` (no `titleSm`).
- **Models & tests:** `WordEntry` is NOT a `const` constructor. In `test/data/user_database_test.dart`, the wrapper variable is `userDb` (`db` is the raw `sqflite` `Database`). `InstantSearchBar` debounces queries by 300ms (pump 300ms in widget tests).

## Key Patterns

- **Atomic asset writes & versioning:** `WordsDatabase.syncAsset()` (`words_db_version`) and `PiperTtsService.syncModelAssets()` (`piper_model_version`) write to `.tmp` with `flush: true`, atomically rename into place, clean up `.tmp` on failure, and only persist the version key after success.
- **Batch queries:** `WordsRepository` uses `_attachChunks()` to batch-fetch chunks in a single `IN (?)` query; `getWords()` fetches multiple headwords in one round-trip.
- **DB concurrency & atomicity:** `UserDatabase` and `WordsDatabase` use `Future<Database>? _openFuture` to prevent concurrent open races; `toggleBookmark()` is wrapped in a SQLite transaction.
- **PiperTtsService:** Guards `FlutterPcmSound.setup()` so repeated utterances skip redundant platform re-init until `stop()`/`dispose()`. Accepts optional `activeId` (`word_<id>`, `chunk_<id>_<order>`, `tip_...`, `meaning_...`) to avoid single-chunk collisions. Exposes `PiperTtsService.forTesting(...)` for unit/widget tests. `dispose()` uses a 500ms delayed force-kill after graceful shutdown.
- **DST-safe dates:** Normalize calendar dates to `DateTime.utc(d.year, d.month, d.day)` before stepping/diffing (`StreakService`, `WotdService`, `buildProgressStats`). `BookmarksScreen` uses `WidgetsBindingObserver` to refresh WOTD and streak on `AppLifecycleState.resumed`.
- **Read-only phonics tiles:** `PhonicsTile.onTap` is nullable (`VoidCallback?`); omit `onTap` on read-only tiles (`WotdCard`, `PracticeCard`) so parent taps propagate without haptics.
- **Fresh stats:** `progressStatsProvider` uses `FutureProvider.autoDispose` so stats reload fresh on every visit to `ProgressScreen`.
- **First-launch routing:** `KeyReadApp` → `_OnboardingGate` (`onboarding_completed` pref) → `OnboardingScreen` (first launch replaces with `BookmarksScreen` + pushes `WordBreakdownScreen(word: 'receipt')`; Settings replay uses `isReplay: true`).
- **Adaptive ads:** `AdBanner` uses `AdSize.getLargeAnchoredAdaptiveBannerAdSize(width)` with exponential backoff retries and `WidgetsBindingObserver` resume recovery.

## Notes

- All code review items **CR-01 through CR-19** are complete (`docs/CODE_REVIEW_TRACKER.md`, PRs #6–#10). Onboarding (PR #11) and Progress Dashboard (PR #12) are merged on `main`.
- Baseline test suite: **199 passing tests** (`flutter test`).
- Unused `cupertino_icons` and `permission_handler` were removed (notifications use `flutter_local_notifications`'s built-in permission API).
- Voice search / ASR was permanently removed (CR-05). No `sherpa_onnx` dependency. `assets/asr/` directory no longer exists.
- AdMob IDs are still test IDs — real IDs pending (`lib/core/ads/ad_banner.dart` & `android/app/src/main/AndroidManifest.xml`).
- `.gitignore` ignores `docs/design/` and `docs/superpowers/` (while `docs/CODE_REVIEW_TRACKER.md` and explicitly tracked specs/plans remain tracked in git).
