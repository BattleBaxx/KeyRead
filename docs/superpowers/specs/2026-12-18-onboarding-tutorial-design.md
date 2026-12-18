# Onboarding Tutorial Design

**Goal:** Add a 4-screen educational onboarding flow that teaches first-time users what KeyRead does, then drops them into a sample word breakdown.

**Architecture:** A `PageView`-based `StatefulWidget` gated by a SharedPreferences flag, with a Riverpod provider for the flag and a "Replay tutorial" option in Settings.

**Tech Stack:** Flutter (StatefulWidget + PageController), Riverpod (FutureProvider), SharedPreferences (onboarding flag). No new packages.

---

## Behaviour

### First launch gate

On app start, after initialization completes, `main.dart` checks the `onboarding_completed` SharedPreferences flag (bool, default `false`). If `false`, the app shows `OnboardingScreen`. If `true`, the app shows `BookmarksScreen` (home).

### The four screens

All screens share a common layout: illustration area (top ~40%), title, subtitle, and a bottom section with a dot indicator and action button. A "Skip" text button is visible in the top-right corner on every screen.

**Screen 1 — Welcome**
- Illustration: App keycap "K" icon, large and centered
- Title: "Welcome to KeyRead"
- Subtitle: "Learn how any English word is really pronounced — chunk by chunk."
- Button: "Next"

**Screen 2 — Phonics Breakdown**
- Illustration: A mock word card showing "re · ceipt" with chunks visually split (tricky chunk highlighted in a distinct color)
- Title: "See how words break down"
- Subtitle: "Every word is split into phonics chunks. Tricky sounds are highlighted so you know what to watch for."
- Button: "Next"

**Screen 3 — Listen & Practice**
- Illustration: A speaker icon with sound waves and a practice flashcard icon
- Title: "Listen and practice"
- Subtitle: "Tap any chunk to hear it spoken. Use Practice mode to test yourself with flashcards."
- Button: "Next"

**Screen 4 — Try It**
- Illustration: A search bar graphic with "receipt" typed in
- Title: "Ready? Try your first word"
- Subtitle: "We'll look up 'receipt' for you — tap the chunks to hear how they sound."
- Button: "Get Started"

### Navigation

**"Get Started" (Screen 4):**
1. Sets `onboarding_completed = true` in SharedPreferences
2. Navigates to `WordBreakdownScreen` with word "receipt" using `Navigator.pushReplacement` (so back button does not return to onboarding)

**"Skip" (any screen):**
Same as "Get Started" — sets the flag and navigates to `WordBreakdownScreen` with "receipt" via `pushReplacement`.

**Back button during onboarding:**
Pages 2-4: animates to previous page. Page 1: default Android behaviour (exits app).

**After word breakdown:**
When the user presses back from the "receipt" `WordBreakdownScreen`, they land on `BookmarksScreen` (home). This requires pushing home onto the stack before the word breakdown. The sequence is:
1. `Navigator.pushReplacement` → `BookmarksScreen`
2. Immediately `Navigator.push` → `WordBreakdownScreen(word: 'receipt')`

This way back from word breakdown returns to home naturally.

### Replay from Settings

A new row "Replay tutorial" is added to Settings Section 3 (About), above the Version row. Tapping it pushes `OnboardingScreen` via `Navigator.push`. When the tutorial finishes (Get Started or Skip), it pops back to Settings rather than navigating to the word breakdown — since the user is already onboarded, the finish action when replaying simply calls `Navigator.pop`.

The `OnboardingScreen` accepts an optional `isReplay` parameter (default `false`) that controls the finish behaviour:
- `isReplay: false` (first launch): pushReplacement to home + push word breakdown
- `isReplay: true` (from Settings): pop back to Settings

---

## State

### `onboardingCompletedProvider`

```dart
final onboardingCompletedProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('onboarding_completed') ?? false;
});
```

### `completeOnboarding()` helper

```dart
Future<void> completeOnboarding(WidgetRef ref) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('onboarding_completed', true);
  ref.invalidate(onboardingCompletedProvider);
}
```

This is called from `OnboardingScreen` on "Get Started" or "Skip".

---

## File Map

| Action | Path | Responsibility |
|--------|------|----------------|
| Create | `lib/features/onboarding/onboarding_screen.dart` | PageView with 4 pages, dot indicator, Skip/Next/Get Started |
| Create | `lib/features/onboarding/onboarding_provider.dart` | `onboardingCompletedProvider` + `completeOnboarding()` helper |
| Modify | `lib/main.dart` | Check onboarding flag after initialization to route to OnboardingScreen or BookmarksScreen |
| Modify | `lib/features/settings/settings_screen.dart` | Add "Replay tutorial" row in About section |
| Create | `test/features/onboarding/onboarding_screen_test.dart` | Widget tests |
| Create | `test/features/onboarding/onboarding_provider_test.dart` | Unit tests for the flag provider |

---

## Testing

### `test/features/onboarding/onboarding_screen_test.dart`

1. **Renders first page on launch** — expect "Welcome to KeyRead" text, dot indicator with 4 dots, "Skip" button visible.
2. **Next button advances to page 2** — tap "Next", expect "See how words break down" title.
3. **Skip on any page calls completeOnboarding** — tap "Skip" on page 1, verify the flag is set.
4. **Get Started on page 4 calls completeOnboarding** — swipe to page 4, tap "Get Started", verify the flag is set.
5. **Back button on page 2 returns to page 1** — advance to page 2, simulate back, expect page 1 visible.
6. **Replay mode pops instead of pushReplacement** — open with `isReplay: true`, tap Skip, verify Navigator.pop called.

### `test/features/onboarding/onboarding_provider_test.dart`

1. **Returns false when key is absent** — fresh SharedPreferences, expect `false`.
2. **Returns true after completeOnboarding** — call helper, re-read, expect `true`.
