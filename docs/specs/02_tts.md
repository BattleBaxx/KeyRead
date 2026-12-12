# Phase 2: Direct Offline Piper TTS Engine

## Goal
Synthesize and play speech directly from IPA strings stored in `words.db` using `onnxruntime` and the bundled Piper VITS model (`en_US-lessac-*` in `assets/tts/`). No `espeak-ng`.

## Dependencies
- `onnxruntime` (Flutter FFI)
- `flutter_pcm_sound` or `just_audio` (for low-latency PCM/WAV playback)

## Technical Specification (`lib/core/audio/piper_tts_service.dart`)
1. **Initialization:**
    - Copy `.onnx` and `.onnx.json` from `assets/tts/` to app support directory on first run (verify exact `en_US-lessac-*.onnx` filename in `assets/tts/`).
    - Parse `.onnx.json` for:
        - `audio.sample_rate` (typically `22050`)
        - `inference.noise_scale` (default `0.667`)
        - `inference.length_scale` (default `1.0`)
        - `inference.noise_w` (default `0.8`)
        - `phoneme_id_map` (`Map<String, List<int>>`)
    - Initialize `OrtSession` once and keep it alive via a Riverpod provider; release on dispose.
2. **IPA-to-ID Tokenization:**
    - Given an IPA `String`, iterate over Unicode runes/characters.
    - Map each character via `phoneme_id_map` (skip unknown characters safely with a debug log).
    - Build the `Int64List` sequence: `[BOS_ID, PAD_ID, id_1, PAD_ID, id_2, PAD_ID, ..., EOS_ID]` where `BOS = "^"`, `EOS = "$"`, `PAD = "_"`.
3. **ONNX Inference (Run in a background Isolate if UI frame drops occur):**
    - Input tensors:
        - `input`: `int64`, shape `[1, N]`
        - `input_lengths`: `int64`, shape `[1]` (`[N]`)
        - `scales`: `float32`, shape `[3]` (`[noise_scale, effective_length_scale, noise_w]`)
    - **Slow Mode:** When `slow: true`, multiply `length_scale` by `1.35` (pitch-preserved slower articulation).
4. **Audio Output & Playback:**
    - Extract `float32` output tensor, clamp to `[-1.0, 1.0]`, convert to 16-bit signed little-endian PCM (`Int16List`).
    - Cancel any currently playing audio before starting a new utterance so rapid keycap taps feel responsive.
    - Public API:
        - `Future<void> speakIpa(String ipa, {bool slow = false})`
        - `Future<void> stop()`
        - Expose playback state (`isSpeaking`, `activeId`) for UI highlight sync.

## Verification
- Unit test verifying `tokenizeIpa()` produces the exact expected `Int64List` with BOS/PAD/EOS against the bundled `.onnx.json`.
- Manual Android device test playing `entry.fullIpa`, `chunk.ipa`, `entry.meaningIpa`, and `chunk.tipIpa` in both normal and slow mode.