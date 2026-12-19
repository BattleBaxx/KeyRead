<h1 align="center">KeyRead</h1>

<p align="center">
  <b>An offline-first phonics dictionary for adult readers.</b>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android%207.0%2B-3ddc84?style=flat-square&logo=android&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/dart-3.14%2B-02569B?style=flat-square&logo=dart&logoColor=white">
  <img alt="Offline" src="https://img.shields.io/badge/dictionary%20%26%20tts-offline-2d9d4f?style=flat-square">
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

KeyRead is an offline-first phonics dictionary for adults learning to read English. Type a word and it appears as a row of keycaps, one per spoken part. Tap a keycap to hear that part alone; play the word to hear it whole, each keycap lighting up as it is spoken. Silent letters are dimmed, and tricky parts carry a plain-language tip you can hear too.

All dictionary lookups and speech synthesis run locally on the device. The dictionary is a prebuilt SQLite database opened read-only, and speech is synthesized from its IPA strings by a bundled Piper voice through onnxruntime. The entire dictionary, TTS playback, Word of the Day, practice flashcards, and streaks work in airplane mode from the first launch (optional AdMob banner ads load only when connected and stay hidden offline).

The interface is light, high-contrast and quiet, written for adults. Bookmarks, lookup history, and daily streaks live in their own database, separate from the dictionary, so they survive app updates.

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
    <td width="40%">
      <h3>Instant search &amp; daily practice</h3>
      The search bar autocompletes from the first letters, shortest matches first, with recent history surfaced at the top. The home screen includes Word of the Day, daily streaks, saved bookmarks, and flashcard practice.
    </td>
    <td width="60%"><img src="media/home.png" alt="The home screen with recent words" width="100%"></td>
  </tr>
</table>

## Getting started

### Prerequisites

- The [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3.14 or later)
- An Android device or emulator running Android 7.0 (API 24) or later

### Installation

The repository bundles the dictionary and the Piper voice model with the code, so nothing needs to be downloaded separately.

```sh
git clone https://github.com/BattleBaxx/KeyRead.git
cd keyread
flutter pub get
flutter run
```

On first launch the app atomically copies the database and voice model out of its asset bundle.

## Using the app

1. Type a word and pick a suggestion from the instant search bar.
2. Tap keycaps to hear single parts. Tricky parts wear a `!` badge and open a tip strip with its own speak button.
3. Play the word to hear it whole. `0.75x Slow` stretches it without changing the pitch.
4. Switch pronunciations with the segmented toggle when a word has more than one.
5. The meaning card at the bottom carries a plain-language definition you can hear.
6. The bookmark button files the word under Saved; everything you open lands in Recent.
7. Open the **Learn** tab in the bottom navigation bar (**Home · Learn · Progress**) for large tactile keycap cards launching **Practice** (*Random*, *Due*, *Saved*, or *Tricky* flashcard decks with spaced-repetition mastery and card audio), **Listen & Spell** (audio quiz with `1.0x` playback, `0.75x Slow`, and hints), **Patterns** (tricky spelling rules such as silent K/W/GH/B/E, PH → F, soft C/G, TION → SH, S → Z), **Tricky Pairs** (*Same Spelling* heteronyms and *Same Sound* homophones), and **Read Phrase** (paste text to tap words for breakdown).
8. Open the **Progress** tab in the bottom navigation bar for stats, *Words Mastered*, *Best Streak*, weekly activity, and the 30-day heatmap.
9. In **Settings**, customize **Theme** (Light / Dark / System), reading comfort (**Text Size**, **Extra Letter Spacing**, and **Haptics**), daily reminders (on by default at 9:00 AM), and tutorial replay.
10. On Android, select a word in any app and choose **KeyRead** (`PROCESS_TEXT`) to jump straight to its breakdown, or add the **KeyRead Word of the Day** widget to your home screen to see the daily word and streak.

## The dictionary

Every entry in the bundled `words.db` carries its full IPA, a meaning written for adult readers (with its own IPA, so it can be spoken too), and an ordered list of parts. Bracketed letters in a part's display are silent and render dimmed. `receipt`:

| Part | Spoken | Tip |
|---|---|---|
| `re` | ɹᵻ | |
| `cei[p]t` | sˈiːt | P is silent here. |

The database holds 25,000 headwords — 25,202 entries once heteronym pronunciations are counted — with 59,291 parts, and 16,906 words contain at least one tricky part. `words.db` is read-only at runtime. Bookmarks, history, and streaks live in a separate `user_data.db`, so a dictionary update never touches your data.

## Architecture

```mermaid
flowchart LR
    U[Flutter UI] --> P[Riverpod providers]
    P --> R[Words repository] --> D1[(words.db · read-only)]
    P --> B[User database] --> D2[(user_data.db)]
    P --> T[Piper TTS engine] --> O[onnxruntime]
```

| Directory | Description |
|---|---|
| `lib/core/ads` | Adaptive AdMob banner widget and offline-safe interstitial ad service (`InterstitialAdService`, every 2 words opened with a 60s cooldown). |
| `lib/core/audio` | The Piper engine: voice config parsing, IPA-to-ID tokenization, ONNX inference in a background isolate, PCM playback and clip caching. |
| `lib/core/notifications` | Daily local reminder scheduling and settings state. |
| `lib/core/platform` | Android `PROCESS_TEXT` and deep-link word intent bridge (`WordIntentService`). |
| `lib/core/preferences` | Reading comfort (text scale, extra letter spacing) and haptic feedback settings (`AppHaptics`). |
| `lib/core/streak` | Pure daily-open streak computation, longest streak, and 30-day activity history. |
| `lib/core/theme` | Light & dark color palettes (`AppPalette`), theme mode persistence, typography, and keycap styles. |
| `lib/core/widget` | Native Android Word of the Day + streak home screen widget sync (`HomeWidgetService`). |
| `lib/core/widgets` | Shared UI components such as `KeycapButton`. |
| `lib/core/wotd` | Word of the Day selection and caching. |
| `lib/data` | SQLite databases (`words.db`, `user_data.db` v3), repositories and immutable models. |
| `lib/features` | The screens: **Home · Learn · Progress** bottom navigation shell (`AppShell`), home & bookmarks, dedicated **Learn** tab with tactile tool cards, onboarding tutorial, tricky phonics patterns, tricky pairs (heteronyms & homophones), phrase reader, listen & spell quiz, word breakdown (with homophones), practice flashcards (with SRS decks), progress dashboard (with 30-day heatmap), and settings. |

## Development

```sh
flutter analyze    # expected to pass with 0 errors and 0 warnings
flutter test       # unit and widget tests
```
