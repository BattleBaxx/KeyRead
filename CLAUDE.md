# KeyRead

A Flutter phonics dictionary Android app that helps users learn word pronunciation through chunked breakdowns, IPA transcriptions, and text-to-speech.

## Tech Stack

- **Framework:** Flutter (Dart), Android-only target
- **State management:** Riverpod 3.5.x (`AsyncNotifierProvider`, `FutureProvider.family`)
- **Databases:** sqflite — two separate DBs:
  - `words.db` — bundled read-only phonics dictionary (entries + chunks tables)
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
    ads/           — AdBanner widget
    audio/         — PiperTtsService, PiperConfig
    notifications/ — ReminderService
    streak/        — StreakService (pure computation)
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
    settings/      — Settings screen + reminder toggle
    word_breakdown/ — Word detail screen, phonics tiles, search bar
```

## Conventions

- **Branching:** `feat/<name>` for features, `fix/<name>` for bugfixes. PRs merge to `main`.
- **Testing:** TDD preferred. Tests use in-memory sqflite via `sqflite_common_ffi`.
- **Commits:** No `Co-Authored-By` lines. Short imperative messages.
- **Code style:** Follow existing patterns. Riverpod providers at bottom of file. Private helpers prefixed with `_`.

## Key Patterns

- `WordsRepository` uses `_attachChunks()` to batch-fetch chunks in a single `IN (?)` query
- `UserDatabase` and `WordsDatabase` use `Future<Database>? _openFuture` pattern to prevent concurrent open races
- `toggleBookmark()` is wrapped in a SQLite transaction
- `PiperTtsService.dispose()` uses a 500ms delayed force-kill after sending graceful shutdown

## Notes

- Voice search / ASR was permanently removed (CR-05). No `sherpa_onnx` dependency.
- AdMob IDs are still test IDs — real IDs pending.
- `assets/asr/` directory no longer exists.
