# Code Review Tracker

Full code review of the KeyRead codebase. Each CR item is an independent fix with its own branch and PR.

## Status

| CR | Status | PR | Summary |
|----|--------|-----|---------|
| CR-01 | Done | #6 | PiperTtsService dispose: graceful isolate shutdown, FlutterPcmSound.release, double-dispose guard |
| CR-02 | Done | #6 | ASR stream leak fix, false final transcript on error (file later deleted in CR-05) |
| CR-03 | Done | #6 | NaN crash in float32ToPcm16, PiperModelConfig JSON validation |
| CR-04 | Done | #6 | SQL LIKE wildcard injection in searchPrefix, ORDER BY in getFilteredWordAtOffset |
| CR-05 | Done | #7 | Remove voice search/ASR permanently, fix release signing, clean Gradle onnxruntime exclusion |
| CR-06 | Done | #6 | PracticeScreen error handling, PracticeCard overflow, PracticeSession bounds check |
| CR-07 | Done | #8 | Eliminate N+1 SQLite queries with _attachChunks and batch getWords |
| CR-08 | Done | #9 | Prevent concurrent open() race, wrap toggleBookmark in transaction |
| CR-09 | TODO | — | Non-atomic asset writes on first launch; ONNX model version checks |
| CR-10 | TODO | — | speakIpa() calls FlutterPcmSound.setup() on every utterance |
| CR-11 | TODO | — | DST bugs in StreakService/WotdService; stale WOTD cache; no midnight refresh |
| CR-12 | TODO | — | Unhandled async TTS error on WOTD play; unthrottled search queries; clear button lag |
| CR-13 | TODO | — | Non-existent words recorded in history/bookmarks; TTS not stopped on dispose |
| CR-14 | TODO | — | Non-nullable PhonicsTile.onTap forces dummy callbacks; haptics on read-only tiles |
| CR-15 | TODO | — | Docs/code drift (offline claims, ads, mic button); unreachable ASR code |
| CR-16 | TODO | — | Highlight timers run on null speakIpa; activeId collision; redundant setState |
| CR-17 | TODO | — | Missing Semantics on custom controls; undersized touch target on search clear |
| CR-18 | TODO | — | _InitializationErrorScreen discards error; AdBanner fixed size, no offline recovery |
| CR-19 | TODO | — | Missing widget/unit tests; repo hygiene (unused deps, boilerplate pubspec) |

## CR Details

### CR-09 — Non-atomic asset writes; missing ONNX version checks
**Files:** `lib/core/audio/piper_tts_service.dart`, `lib/data/database/words_database.dart`
**Problem:** `WordsDatabase._syncAsset()` writes the DB file then sets the version pref — if the app is killed mid-write, the next launch finds a corrupt partial file and the version pref says it's current. Same pattern exists for ONNX model files. No version tracking for model updates.
**Fix:** Write to a `.tmp` file, then atomically rename. Add version check for ONNX models similar to `words_db_version`.

### CR-10 — Redundant FlutterPcmSound.setup() per utterance
**Files:** `lib/core/audio/piper_tts_service.dart`
**Problem:** `speakIpa()` calls `FlutterPcmSound.setup(sampleRate, channelCount)` before every single utterance. This reinitializes the platform audio session unnecessarily.
**Fix:** Track whether setup has been called and skip if already initialized with the same parameters. Reset the flag on `release()`.

### CR-11 — DST bugs in streak/WOTD; stale cache; no midnight refresh
**Files:** `lib/core/streak/streak_service.dart`, `lib/core/wotd/wotd_service.dart`, `lib/features/bookmarks/bookmarks_screen.dart`
**Problem:** `StreakService` and `WotdService` use `DateTime.now()` for date calculations, which can break across DST transitions (a 23-hour "day" can skip a date). WOTD cache can return `null` after DB updates. Neither streak nor WOTD refresh when the app resumes after midnight.
**Fix:** Use UTC-normalized dates for streak/WOTD calculations. Add `WidgetsBindingObserver` to `BookmarksScreen` to invalidate providers on `AppLifecycleState.resumed`.

### CR-12 — Unhandled TTS error; unthrottled search; clear button lag
**Files:** `lib/features/bookmarks/bookmarks_screen.dart`, `lib/features/word_breakdown/widgets/instant_search_bar.dart`
**Problem:** WOTD play button awaits TTS with no try/catch. `InstantSearchBar` fires a SQLite query on every keystroke with no debounce or error handling. Clear button visibility state lags behind text field content.
**Fix:** Wrap TTS call in try/catch. Add ~300ms debounce to search queries with try/catch. Sync clear button visibility with `onChanged`.

### CR-13 — Non-existent words pollute history/bookmarks; TTS not stopped
**Files:** `lib/features/word_breakdown/word_breakdown_screen.dart`
**Problem:** When a user looks up a word that doesn't exist, `recordView` is still called, adding it to recent history. The not-found state also shows a bookmark button. TTS audio continues playing when navigating away or switching heteronyms.
**Fix:** Only call `recordView` when entries are found. Remove bookmark button from not-found state. Cancel TTS in `dispose()` and on heteronym switch.

### CR-14 — Non-nullable PhonicsTile.onTap; haptics on read-only tiles
**Files:** `lib/features/word_breakdown/widgets/phonics_tile.dart`, `lib/features/bookmarks/widgets/wotd_card.dart`, `lib/features/practice/widgets/practice_card.dart`
**Problem:** `PhonicsTile.onTap` is `VoidCallback` (non-nullable), forcing callers to pass `() {}` for read-only tiles. The tile still triggers haptic feedback and ink splash on these no-op taps. `WotdCard` card-level tap is swallowed by the inner tile `GestureDetector`.
**Fix:** Make `onTap` nullable (`VoidCallback?`). When null, skip `InkWell`/haptic wrapping. On `WotdCard`, let card-level tap propagate.

### CR-15 — Docs/code drift; unreachable ASR code
**Files:** `README.md`, `pubspec.yaml`, `lib/main.dart`, `lib/features/voice_search/voice_search_overlay.dart`, `lib/core/asr/*`
**Problem:** README and code comments still reference offline voice search and mic button (removed in CR-05). `VoiceSearchOverlay` and `lib/core/asr/` are dead code. ONNX ASR models (~120MB) may still be in `assets/asr/`.
**Fix:** Delete `lib/core/asr/`, `lib/features/voice_search/`, and `assets/asr/`. Update README. Remove any remaining voice search references in code comments.

### CR-16 — Highlight timer bugs; activeId collision; redundant setState
**Files:** `lib/features/word_breakdown/word_breakdown_screen.dart`
**Problem:** Highlight timers run even when `_speakIpa()` returns null (no audio). `activeId` uses chunk index which collides on single-chunk words. Tip/meaning playback doesn't cancel active tile highlights. `didUpdateWidget` has redundant `setState`.
**Fix:** Only start highlight timer when `speakIpa` returns non-null. Use entry_id + chunk_order for unique activeId. Cancel highlight on tip/meaning play. Remove redundant setState.

### CR-17 — Missing Semantics; undersized touch targets
**Files:** `phonics_tile.dart`, `bookmarks_screen.dart`, `streak_badge.dart`, `instant_search_bar.dart`, `word_breakdown_screen.dart`, `voice_search_overlay.dart`
**Problem:** Custom `GestureDetector` controls and `StreakBadge` lack `Semantics` wrappers for screen readers. Search clear icon is 18x18dp — below Material's 48dp minimum touch target.
**Fix:** Add `Semantics` to interactive custom widgets. Increase clear button touch target to 48dp.

### CR-18 — Error screen discards error; AdBanner fixed size
**Files:** `lib/main.dart`, `lib/core/ads/ad_banner.dart`
**Problem:** `_InitializationErrorScreen` doesn't display the actual error. `AdBanner` uses hardcoded 320x50 banner size regardless of screen width. Ad loading doesn't retry if the initial load fails (e.g., offline launch).
**Fix:** Show error message on error screen. Use adaptive banner size. Add retry logic for ad loading.

### CR-19 — Missing tests; repo hygiene
**Files:** `test/`, `pubspec.yaml`, `.gitignore`
**Problem:** No widget/unit tests for `BookmarksScreen`, `PracticeScreen`/`PracticeCard`, `InstantSearchBar`, `VoiceSearchOverlay`, or `OfflineAsrService` error paths. `docs/` tracked despite `.gitignore`. Unused `cupertino_icons` dependency. Boilerplate pubspec description.
**Fix:** Add widget tests for untested screens. Remove unused deps. Update pubspec description. Fix .gitignore if needed.
