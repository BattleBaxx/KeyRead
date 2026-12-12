# Phase 3: Offline Voice Search (`sherpa_onnx`)

## Goal
Implement a fully offline, low-latency streaming speech-to-text service for the Voice Search overlay.

## Dependencies
- `sherpa_onnx`, `record`, `permission_handler`

## Technical Specification (`lib/core/asr/offline_asr_service.dart`)
1. **Model Assets (`assets/asr/`):**
    - Bundle a compact English int8 streaming Zipformer checkpoint (e.g., `sherpa-onnx-streaming-zipformer-en-20M-2023-02-17`: `encoder`, `decoder`, `joiner` `.int8.onnx` + `tokens.txt`).
    - Copy assets to app support directory on first launch.
2. **Audio Capture & Streaming:**
    - Request `Permission.microphone` cleanly; handle denied/permanently-denied states without crashing.
    - Record 16 kHz, 16-bit mono PCM stream via `record`.
    - Convert PCM16 chunks to `Float32List` normalized to `[-1.0, 1.0]` and feed directly into `sherpa_onnx` `OnlineRecognizer` / `OnlineStream`.
3. **Transcript Handling:**
    - Emit live partial transcripts via a `Stream<String>` or Riverpod `Notifier` for the Voice Search overlay.
    - Support endpoint detection (auto-stop after silence) plus manual stop button.
    - Normalize final transcript (trim, lowercase, strip punctuation) and resolve against `WordsRepository.getWord()` (fallback to `searchPrefix()` if exact match fails).

## Verification
- Android device test with Airplane Mode enabled: tap mic, speak a word, verify live partial text appears and navigates to the matching Word Breakdown screen.