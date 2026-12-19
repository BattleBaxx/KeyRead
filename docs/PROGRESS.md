# KeyRead Progress Log

Running status and decision log so any agent or contributor (including Claude) can pick up right where the last session left off.

> **Keep this file updated** whenever a PR is merged, a schema/asset version changes, a product decision is made, or baseline test/analyze counts change.

## Current Status (as of 2026-12-19)

- **Branch:** `main`
- **`flutter analyze`:** 0 issues (repo-wide)
- **`flutter test`:** 342/342 passed
- **Android Kotlin build:** `android/gradlew.bat :app:compileDebugKotlin` — `BUILD SUCCESSFUL`
- **Signed release AAB:** `flutter build appbundle --release` — built `build/app/outputs/bundle/release/app-release.aab` (`133.19 MB`, signed by `CN=KeyRead, OU=Mobile, O=BattleBaxx`)
- **Open PRs:** none
- **Database & asset versions:**
  - `words.db`: v1 (`words_db_version`, read-only bundled dictionary, atomic `.tmp` + rename sync)
  - `user_data.db`: v3 (`bookmarks`, `history`, `activity_days`, `practice_progress`)
  - Piper ONNX voice model: v1 (`piper_model_version`, atomic `.tmp` + rename sync)
- **CI:** GitHub Actions (`.github/workflows/ci.yml`) runs `flutter pub get`, `flutter analyze`, and `flutter test` on pushes and PRs to `main`.

## Completed PRs & Features

| PR | Merge Commit | Summary |
|----|--------------|---------|
| #6–#10 | `d64e6ae` (PR #10) | All code review fixes **CR-01 through CR-19** complete — see `docs/CODE_REVIEW_TRACKER.md`. |
| #11 | `b350185` | First-launch 4-page onboarding tutorial (`onboarding_completed` flag) + Settings → Replay tutorial. |
| #12 | `7f1dd31` | Progress dashboard (`Words Explored`, `Words Saved`, `Day Streak`, `Active Days`, UTC-safe M–S weekly activity row). |
| #13 | `0081727` | Zero-issue `flutter analyze` cleanup + GitHub Actions CI workflow (`.github/workflows/ci.yml`). |
| #14 | `5f7bb05` | Homophones (`SOUNDS LIKE` horizontal chip strip on `WordBreakdownScreen` using `WordsRepository.getHomophonesByIpa()`). |
| #15 | `34fc0bd` | Tricky Phonics Patterns guide (10 verified rules + `Patterns` pill on Home + `WordsRepository.getWordsByPattern()`). |
| #16 | `9283f01` | Practice decks (`Random`, `Due`, `Saved`, `Tricky`), SQLite v3 SRS/mastery tracking (`practice_progress`, 1d/3d/7d/14d intervals, mastered = `streak >= 2`), `PracticeCard` back-face audio button, `Words Mastered` card on `ProgressScreen`. |
| #17 | `8e4f938` | Dark Mode theme (`AppPalette` `ThemeExtension`, `context.palette`, `AppTheme.dark`, `themeModeProvider`, Appearance → Theme selector in Settings). Zero remaining hardcoded `AppColors` refs outside `app_theme.dart`. |
| #18 | `0872bef` | Android `PROCESS_TEXT` ("KeyRead") intent filter & `com.battlebaxx.keyread/intent` MethodChannel (`WordIntentService`, `extractLookupWord`, `KeyReadApp` navigator key for deep-link lookup of `ACTION_PROCESS_TEXT` and `"extra_word"`). |
| #19 | `808ffd3` | Progress dashboard `Best Streak` card + `LAST 30 DAYS` 3×10 activity heatmap (`StreakService.computeLongestStreak()`, `buildRecentActivity(days: 30)`, UTC DST-safe). |
| #20 | `cece203` | Android home screen widget (`KeyReadWotdWidgetProvider`, XML layout/drawables/receiver) + `com.battlebaxx.keyread/widget` MethodChannel (`HomeWidgetService`) for Word of the Day and streak. |
| #21 | `5a1b37b` | Phrase Reader (`lib/features/phrase_reader/`): `tokenizePhrase` exact round-trip tokenizer + debounced batch lookup with tappable word chips, tricky highlight, and muted unknown words. |
| #22 | `d1eea83` | Listen & Spell audio quiz (`lib/features/listen_spell/`): tricky-word round with random fallback, `1.0x` auto-play, `0.75x Slow`, hint, read-only `PhonicsTile` reveal, non-blocking SRS write, and score summary. |
| #23 | `51876b8` | Reading Comfort & Haptics (`lib/core/preferences/reading_preferences_provider.dart`): Standard `1.0x` / Large `1.15x` / Extra Large `1.30x` text scale, extra letter spacing, `AppHaptics.lightImpact()` toggle wired into Settings → Appearance. |
| #24 | `33cb1c9` | Tricky Pairs explorer (`lib/features/tricky_pairs/`): `Same Spelling` (heteronyms) and `Same Sound` (homophones) toggle with `1.0x` TTS playback and tap-to-open breakdown (`WordsRepository.getHeteronymGroups()`, `getHomophoneGroups()`). |
| #25 | `08e6b03` | Home `Tools` hub strip (`BookmarksScreen`: Practice, Listen & Spell, Patterns, Tricky Pairs, Read Phrase), deduplicated `HomeWidgetService.updateWotdWidget(...)` sync, and `android/app/build.gradle.kts` `import java.util.Properties` fix. |
| — | `90a5cf2` | Enable core library desugaring (`com.android.tools:desugar_jdk_libs:2.1.4`) in `android/app/build.gradle.kts` for `flutter_local_notifications`. |
| #26 | `ba8a423` | Fix `PracticeCard` tall/narrow layout bug (`Center` + `ConstrainedBox(minWidth: double.infinity, minHeight: 280)` + `MainAxisSize.min`), bump back-face play/rating touch targets to ≥48dp, and add portrait & compact `1.30x` text-scale regression tests. |
| #27 | `a18c96d` | Add **Home · Learn · Progress** bottom navigation bar (`AppShell`), dedicated **Learn** tab (`LearnScreen`) with full-width tactile 3D keycap cards for all 5 learning tools, clean up `BookmarksScreen` (removed horizontal tools strip), add `embedded` support on `BookmarksScreen`/`ProgressScreen` and `safeArea` on `AdBanner`, and fix `ListenSpellScreen` `0.75x Slow` / `Hint` button overflow. |
| #28 | `8cddf84` | Enable **Daily reminder** by default at 9:00 AM (`reminderSettingsProvider` + `SettingsScreen`) with one-time first-launch OS permission/schedule sync (`syncDefaultReminder()`). |
| #29 | `d008f99` | Fix Home (`BookmarksScreen`) bottom overflow when soft keyboard is open by moving everything below `InstantSearchBar` into a single `CustomScrollView`, remove nested empty-state scroll view, wrap header title in `Expanded` with ellipsis for `1.30x` text scale, and add keyboard-open regression tests. |
| #30 | `53474ee` | Add offline-safe AdMob full-page interstitial ads (`InterstitialAdService`) triggered after every **2 words opened** (`WordBreakdownScreen`) with a **60s minimum cooldown**, excluding onboarding's first sample word (`skipInterstitial: true`) and Practice / Listen & Spell rounds, using Google's official Android test interstitial unit ID. |
| #31 | `ee58532` | Configure KeyRead's production AdMob App ID (`AndroidManifest.xml`), Banner Unit ID, and Interstitial Unit ID (`AdConfig`), keeping Google test ad units active outside release mode via `kReleaseMode`. |
| #32 | `7c9f531` | Add public `PRIVACY_POLICY.md` (GitHub Issues contact), offline-readable `PrivacyPolicyScreen` with native HTTPS browser channel (`com.battlebaxx.keyread/browser`) + clipboard fallback, and Settings → About **Privacy Policy** row. |
| #33 | `3a46f9c` | Add Google UMP GDPR consent flow (`ConsentService`), idempotent `AdConfig.initialize()`, consent gating on `AdBanner` / `InterstitialAdService`, and conditional Settings → About **Privacy options** row. |

## Key Product & Technical Decisions

- **Default speech speed stays `1.0x`** — do NOT change `0.75x Slow` to be the default (explicitly confirmed by user).
- **Daily reminder defaults to ON (9:00 AM)** — `ReminderSettingsNotifier.syncDefaultReminder()` requests OS notification permission once on first launch and schedules 9:00 AM (or persists `false` if denied so Settings accurately reflects Off and won't re-prompt).
- **Voice search / ASR permanently removed** (CR-05) — no `sherpa_onnx` dependency and no `assets/asr/` directory.
- **UI & theming:** Always import `package:material_ui/material_ui.dart` (never `package:flutter/material.dart`) and read colors from `context.palette` (`AppPalette`).
- **Date handling:** All calendar, streak, WOTD, and weekly activity arithmetic normalizes to UTC midnight (`DateTime.utc`) to prevent DST bugs.
- **Testability:** `WordsDatabase.syncAsset()`, `PiperTtsService.syncModelAssets()`, `PiperTtsService.forTesting(...)`, `buildProgressStats(db, {today})`, and `AppPaletteContext` fallback to `AppPalette.light` keep unit/widget tests fast and isolated from platform channels.
- **Repo hygiene:** Unused `cupertino_icons` and `permission_handler` dependencies removed. `.gitignore` ignores `docs/design/` and `docs/superpowers/`, while `docs/PROGRESS.md` and `docs/CODE_REVIEW_TRACKER.md` stay tracked.

## Remaining Pre-Release Backlog

These items require the repo owner's own accounts/credentials:

- [x] Replace Google test AdMob App ID (`android/app/src/main/AndroidManifest.xml`), Banner Unit ID (`AdConfig.bannerAdUnitId`), and Interstitial Unit ID (`AdConfig.interstitialAdUnitId` in `lib/core/ads/ad_banner.dart`) with production IDs (done in PR #31; debug/profile still use test ad units via `kReleaseMode`)
- [x] Add GDPR/UMP consent flow if distributing in EU/UK (done in PR #33)
- [x] Add Privacy Policy URL/link in Settings → About (done in PR #32: `PRIVACY_POLICY.md` + `PrivacyPolicyScreen`)
- [x] Configure `android/key.properties` release keystore and verify signed `flutter build appbundle --release` (done: `C:\Users\Sanketh\keystores\keyread-release.jks`, `app-release.aab` `133.19 MB`, SHA-1 `88:FC:E0:D5:D3:68:FE:F5:8D:5D:02:0C:26:3C:3A:86:6A:01:F4:16`)
