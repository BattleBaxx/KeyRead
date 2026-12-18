# KeyRead Progress Log

Running status and decision log so any agent or contributor (including Claude) can pick up right where the last session left off.

> **Keep this file updated** whenever a PR is merged, a schema/asset version changes, a product decision is made, or baseline test/analyze counts change.

## Current Status (as of 2026-12-19)

- **Branch:** `main`
- **`flutter analyze`:** 0 issues (repo-wide)
- **`flutter test`:** 228/228 passed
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

## Key Product & Technical Decisions

- **Default speech speed stays `1.0x`** — do NOT change `0.75x Slow` to be the default (explicitly confirmed by user).
- **Voice search / ASR permanently removed** (CR-05) — no `sherpa_onnx` dependency and no `assets/asr/` directory.
- **UI & theming:** Always import `package:material_ui/material_ui.dart` (never `package:flutter/material.dart`) and read colors from `context.palette` (`AppPalette`).
- **Date handling:** All calendar, streak, WOTD, and weekly activity arithmetic normalizes to UTC midnight (`DateTime.utc`) to prevent DST bugs.
- **Testability:** `WordsDatabase.syncAsset()`, `PiperTtsService.syncModelAssets()`, `PiperTtsService.forTesting(...)`, `buildProgressStats(db, {today})`, and `AppPaletteContext` fallback to `AppPalette.light` keep unit/widget tests fast and isolated from platform channels.
- **Repo hygiene:** Unused `cupertino_icons` and `permission_handler` dependencies removed. `.gitignore` ignores `docs/design/` and `docs/superpowers/`, while `docs/PROGRESS.md` and `docs/CODE_REVIEW_TRACKER.md` stay tracked.

## Remaining Pre-Release Backlog

These items require the repo owner's own accounts/credentials:

- [ ] Replace Google test AdMob App ID (`android/app/src/main/AndroidManifest.xml`) and Banner Unit ID (`lib/core/ads/ad_banner.dart`) with production IDs
- [ ] Add GDPR/UMP consent flow if distributing in EU/UK
- [ ] Add Privacy Policy URL/link in Settings → About
- [ ] Configure `android/key.properties` release keystore and verify signed `flutter build appbundle --release`
