# AGENTS.md — Adult Literacy Phonics App (Android / Flutter)

## Scope & Hard Constraints
- **Platform:** Android only (minSdk 24+). Do not add iOS/web/desktop boilerplate.
- **100% Offline:** Zero network calls at runtime. All database queries, TTS synthesis, and voice search ASR must run locally on-device.
- **Database Integrity:** `assets/db/words.db` is strictly **read-only**. Never alter its schema or write user data into it. Store all user state (bookmarks, recent history) in a separate `user_data.db`.
- **TTS Rule:** Do NOT use `espeak-ng`, `flutter_tts`, or cloud TTS. Synthesize audio strictly by feeding precomputed IPA strings from `words.db` into the bundled Piper ONNX model via `onnxruntime`.
- **UI Source of Truth:** Visual layout, spacing, colors, and typography are defined in `docs/design/`. Follow those exports strictly.
- **Aesthetic:** Mature, high-contrast, light-mode-first, non-gamified (no streaks, XP, mascots, or confetti).
- **State Management:** Use `flutter_riverpod`. Keep business logic out of widgets.

## Project Structure
- `assets/db/words.db` — Prebuilt read-only phonics database.
- `assets/tts/` — Piper `.onnx` and `.onnx.json` voice files (`en_US-lessac-*`).
- `assets/asr/` — `sherpa_onnx` streaming English int8 model files.
- `docs/design/` — UI/UX visual exports (reference only; do not bundle in `pubspec.yaml`).
- `docs/specs/` — Phased implementation specs (`01_data.md` through `04_ui.md`).
- `lib/core/` — Theme, audio/TTS engine, offline ASR engine.
- `lib/data/` — SQLite repositories and immutable Dart models.
- `lib/features/` — Feature-sliced UI (`word_breakdown`, `voice_search`, `bookmarks`).

## Definition of Done (Per Phase)
- `flutter analyze` passes with 0 errors and 0 warnings.
- Unit/widget tests for the current phase pass (`flutter test`).
- No hardcoded mock data left in production code paths.