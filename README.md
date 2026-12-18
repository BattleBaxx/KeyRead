<h1 align="center">KeyRead</h1>

<p align="center">
  <b>An offline phonics dictionary for adult readers.</b>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android%207.0%2B-3ddc84?style=flat-square&logo=android&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/dart-3.14%2B-02569B?style=flat-square&logo=dart&logoColor=white">
  <img alt="Offline" src="https://img.shields.io/badge/network-none-2d9d4f?style=flat-square">
  <img alt="State management" src="https://img.shields.io/badge/state-riverpod-1f6feb?style=flat-square">
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#using-the-app">Using the app</a> ·
  <a href="#the-dictionary">The dictionary</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#development">Development</a>
</p>

<p align="center">
  <img src="media/word-breakdown.png" alt="The word breakdown screen for 'receipt'" width="360">
</p>

## Introduction

KeyRead is an offline phonics dictionary for adults learning to read English. Type a word or say it out loud, and it appears as a row of keycaps, one per spoken part. Tap a keycap to hear that part alone; play the word to hear it whole, each keycap lighting up as it is spoken. Silent letters are dimmed, and tricky parts carry a plain-language tip you can hear too.

Everything runs on the device. The dictionary is a prebuilt SQLite database opened read-only, speech is synthesized from its IPA strings by a bundled Piper voice through onnxruntime, and voice search is a streaming Zipformer recognizer from sherpa-onnx. The whole app works in airplane mode from the first launch.

The interface is light, high-contrast and quiet, written for adults. Nothing is gamified. Bookmarks and history live in their own database, separate from the dictionary, so they survive app updates.

## Features

<table>
  <tr>
    <td width="60%"><img src="media/pharmacy.png" alt="'pharmacy' split into three keycap tiles" width="100%"></td>
    <td width="40%">
      <h3>Word breakdown</h3>
      Each word splits into 3D keycap tiles that depress on tap with a light haptic click. Tap a tile to hear that part alone, or play the word and watch the tiles light up in time with the speech.
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="40%">
      <h3>Heteronyms</h3>
      Words with more than one pronunciation switch through a segmented toggle. Each pronunciation carries its own parts and its own meaning.
    </td>
    <td width="60%"><img src="media/heteronym.png" alt="'present' with its pronunciation switcher" width="100%"></td>
  </tr>
</table>

<table>
  <tr>
    <td width="60%"><img src="media/voice-search.png" alt="The voice search overlay listening for a word" width="100%"></td>
    <td width="40%">
      <h3>Voice search</h3>
      Tap the mic and say a word. The transcript appears live while you speak, and the recognizer stops on its own when you finish. Words that share a pronunciation, like night and knight, are offered as candidates.
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="40%">
      <h3>Instant search</h3>
      The search bar autocompletes from the first letters, shortest matches first. The home list keeps everything you look at, plus one-tap bookmarks.
    </td>
    <td width="60%"><img src="media/home.png" alt="The home screen with recent words" width="100%"></td>
  </tr>
</table>

## Getting started

### Prerequisites

- The [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3.14 or later)
- An Android device or emulator running Android 7.0 (API 24) or later

### Installation

The repository bundles the dictionary, the Piper voice and the recognizer models with the code, so a clone is large (~120 MB) but needs nothing else.

```sh
git clone https://github.com/BattleBaxx/KeyRead.git
cd keyread
flutter pub get
flutter run
```

On first launch the app copies the database and models out of its asset bundle. Grant the microphone permission when you first tap the mic.

## Using the app

1. Type a word and pick a suggestion, or tap the mic and say it out loud.
2. Tap keycaps to hear single parts. Tricky parts wear a `!` badge and open a tip strip with its own speak button.
3. Play the word to hear it whole. `0.75x Slow` stretches it without changing the pitch.
4. Switch pronunciations with the segmented toggle when a word has more than one.
5. The meaning card at the bottom carries a plain-language definition you can hear.
6. The bookmark button files the word under Saved; everything you open lands in Recent.

## The dictionary

Every entry in the bundled `words.db` carries its full IPA, a meaning written for adult readers (with its own IPA, so it can be spoken too), and an ordered list of parts. Bracketed letters in a part's display are silent and render dimmed. `receipt`:

| Part | Spoken | Tip |
|---|---|---|
| `re` | ɹᵻ | |
| `cei[p]t` | sˈiːt | P is silent here. |

The database holds 25,000 headwords — 25,202 entries once heteronym pronunciations are counted — with 59,291 parts, and 16,906 words contain at least one tricky part. `words.db` is read-only at runtime. Bookmarks and history live in a separate `user_data.db`, so a dictionary update never touches your data.

## Architecture

```mermaid
flowchart LR
    U[Flutter UI] --> P[Riverpod providers]
    P --> R[Words repository] --> D1[(words.db · read-only)]
    P --> B[User database] --> D2[(user_data.db)]
    P --> T[Piper TTS engine] --> O[onnxruntime]
    P --> A[Voice search] --> S[sherpa-onnx]
```

| Directory | Description |
|---|---|
| `lib/core/audio` | The Piper engine: voice config parsing, IPA-to-ID tokenization, ONNX inference in a background isolate, PCM playback and clip caching. |
| `lib/core/asr` | The streaming recognizer, PCM conversion, and transcript resolution against the dictionary. |
| `lib/core/theme` | Colors, typography and keycap styles. |
| `lib/data` | SQLite databases, repositories and immutable models. |
| `lib/features` | The screens: word breakdown, the voice search overlay, and the home list. |

## Development

```sh
flutter analyze    # expected to pass with 0 errors and 0 warnings
flutter test       # unit and widget tests
```
