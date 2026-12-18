# Onboarding Tutorial Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a 4-screen educational onboarding tutorial gated on first launch, with a "Replay tutorial" option in Settings.

**Architecture:** A `PageView`-based `StatefulWidget` with a SharedPreferences flag (`onboarding_completed`) exposed via a Riverpod `FutureProvider`. `main.dart` checks the flag after initialization to route to `OnboardingScreen` or `BookmarksScreen`. Settings gets a "Replay tutorial" row.

**Tech Stack:** Flutter (StatefulWidget, PageController, PageView), Riverpod (FutureProvider), SharedPreferences (existing dependency).

**Spec:** `docs/superpowers/specs/2026-12-18-onboarding-tutorial-design.md`

---

## File Map

| Action | Path | Responsibility |
|--------|------|----------------|
| Create | `lib/features/onboarding/onboarding_provider.dart` | `onboardingCompletedProvider` + `completeOnboarding()` helper |
| Create | `lib/features/onboarding/onboarding_screen.dart` | PageView with 4 pages, dot indicator, Skip/Next/Get Started |
| Modify | `lib/main.dart:54-59` | Route to OnboardingScreen when flag is false |
| Modify | `lib/features/settings/settings_screen.dart:194-201` | Add "Replay tutorial" row in About section |
| Create | `test/features/onboarding/onboarding_provider_test.dart` | Unit tests for the flag provider |
| Create | `test/features/onboarding/onboarding_screen_test.dart` | Widget tests for onboarding flow |

---

### Task 1: Onboarding provider (TDD)

**Files:**
- Create: `lib/features/onboarding/onboarding_provider.dart`
- Create: `test/features/onboarding/onboarding_provider_test.dart`

- [ ] **Step 1: Write failing tests**

Create `test/features/onboarding/onboarding_provider_test.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/onboarding/onboarding_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('onboardingCompletedProvider', () {
    test('returns false when key is absent', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final result = await container.read(onboardingCompletedProvider.future);
      expect(result, isFalse);
    });

    test('returns true when key is set to true', () async {
      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final result = await container.read(onboardingCompletedProvider.future);
      expect(result, isTrue);
    });
  });

  group('completeOnboarding', () {
    test('sets onboarding_completed to true', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await completeOnboarding();

      expect(prefs.getBool('onboarding_completed'), isTrue);
    });
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/onboarding/onboarding_provider_test.dart`
Expected: FAIL — cannot find `onboarding_provider.dart`

- [ ] **Step 3: Implement the provider**

Create `lib/features/onboarding/onboarding_provider.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Key used in [SharedPreferences] to track whether the user has seen the
/// onboarding tutorial.
const String _onboardingKey = 'onboarding_completed';

/// Whether the onboarding tutorial has been completed (or skipped).
///
/// Returns `false` on first launch. Watched by `KeyReadApp` to decide whether
/// to show [OnboardingScreen] or [BookmarksScreen].
final onboardingCompletedProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_onboardingKey) ?? false;
});

/// Marks the onboarding as completed in [SharedPreferences].
///
/// Called from [OnboardingScreen] on "Get Started" or "Skip".
Future<void> completeOnboarding() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_onboardingKey, true);
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/onboarding/onboarding_provider_test.dart`
Expected: 3 tests PASS

- [ ] **Step 5: Commit**

```bash
git add lib/features/onboarding/onboarding_provider.dart test/features/onboarding/onboarding_provider_test.dart
git commit -m "feat: add onboarding completed provider and helper"
```

---

### Task 2: Onboarding screen UI

**Files:**
- Create: `lib/features/onboarding/onboarding_screen.dart`

- [ ] **Step 1: Create the onboarding screen**

Create `lib/features/onboarding/onboarding_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import 'onboarding_provider.dart';

/// A 4-screen PageView tutorial shown on first launch.
///
/// When [isReplay] is `false` (first launch), finishing navigates to
/// [BookmarksScreen] with [WordBreakdownScreen] pushed on top for "receipt".
/// When [isReplay] is `true` (from Settings), finishing pops back.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  static const _pageCount = 4;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await completeOnboarding();

    if (!mounted) return;

    if (widget.isReplay) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const BookmarksScreen()),
      );
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const WordBreakdownScreen(word: 'receipt'),
        ),
      );
    }
  }

  void _next() {
    if (_currentPage < _pageCount - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.gutterSm,
                  right: AppSpacing.gutterSm,
                ),
                child: TextButton(
                  key: const Key('onboarding_skip'),
                  onPressed: _finish,
                  child: Text(
                    'Skip',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.lightOnSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: const [
                  _WelcomePage(),
                  _BreakdownPage(),
                  _ListenPage(),
                  _TryItPage(),
                ],
              ),
            ),

            // Dot indicator + button
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.section,
                right: AppSpacing.section,
                bottom: AppSpacing.section,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_pageCount, (i) {
                      return Container(
                        key: Key('dot_$i'),
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _currentPage
                              ? AppColors.cobaltElectric
                              : AppColors.lightSurfaceContainer,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: AppSpacing.gutterLg),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const Key('onboarding_action'),
                      onPressed:
                          _currentPage == _pageCount - 1 ? _finish : _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cobaltElectric,
                        foregroundColor: AppColors.lightOnPrimary,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.gutterMd,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                      ),
                      child: Text(
                        _currentPage == _pageCount - 1
                            ? 'Get Started'
                            : 'Next',
                        style: AppTypography.titleSm.copyWith(
                          color: AppColors.lightOnPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Page widgets ─────────────────────────────────────────────────────────────

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return _PageLayout(
      icon: Container(
        width: 80,
        height: 80,
        decoration: KeycapStyle.cobalt(
          borderRadius: AppSpacing.radiusDefault,
        ),
        alignment: Alignment.center,
        child: Text(
          'K',
          style: AppTypography.headlineLg.copyWith(
            color: AppColors.lightOnPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: 'Welcome to KeyRead',
      subtitle:
          'Learn how any English word is really pronounced — chunk by chunk.',
    );
  }
}

class _BreakdownPage extends StatelessWidget {
  const _BreakdownPage();

  @override
  Widget build(BuildContext context) {
    return _PageLayout(
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ChunkChip(text: 're', isTricky: false),
          const SizedBox(width: 8),
          const Text('·', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 8),
          _ChunkChip(text: 'ceipt', isTricky: true),
        ],
      ),
      title: 'See how words break down',
      subtitle:
          'Every word is split into phonics chunks. Tricky sounds are highlighted so you know what to watch for.',
    );
  }
}

class _ListenPage extends StatelessWidget {
  const _ListenPage();

  @override
  Widget build(BuildContext context) {
    return _PageLayout(
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.volume_up_rounded,
              size: 48, color: AppColors.cobaltElectric),
          const SizedBox(width: 16),
          Icon(Icons.style_rounded,
              size: 48, color: AppColors.cobaltElectric),
        ],
      ),
      title: 'Listen and practice',
      subtitle:
          'Tap any chunk to hear it spoken. Use Practice mode to test yourself with flashcards.',
    );
  }
}

class _TryItPage extends StatelessWidget {
  const _TryItPage();

  @override
  Widget build(BuildContext context) {
    return _PageLayout(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.lightSurfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: AppColors.lightSurfaceContainer,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search, color: AppColors.lightOnSurfaceVariant),
            const SizedBox(width: 8),
            Text(
              'receipt',
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.lightOnSurface,
              ),
            ),
          ],
        ),
      ),
      title: 'Ready? Try your first word',
      subtitle:
          "We'll look up 'receipt' for you — tap the chunks to hear how they sound.",
    );
  }
}

// ── Shared layout ────────────────────────────────────────────────────────────

class _PageLayout extends StatelessWidget {
  const _PageLayout({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Widget icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.section),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          icon,
          const SizedBox(height: AppSpacing.section),
          Text(
            title,
            style: AppTypography.headlineSm,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.gutterMd),
          Text(
            subtitle,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.lightOnSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const Spacer(flex: 3),
        ],
      ),
    );
  }
}

class _ChunkChip extends StatelessWidget {
  const _ChunkChip({required this.text, required this.isTricky});

  final String text;
  final bool isTricky;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isTricky
            ? AppColors.cobaltElectric.withValues(alpha: 0.1)
            : AppColors.lightSurfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isTricky
              ? AppColors.cobaltElectric
              : AppColors.lightSurfaceContainer,
          width: 2,
        ),
      ),
      child: Text(
        text,
        style: AppTypography.titleLg.copyWith(
          color: isTricky ? AppColors.cobaltElectric : AppColors.lightOnSurface,
          fontWeight: isTricky ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: Verify it compiles**

Run: `flutter analyze lib/features/onboarding/onboarding_screen.dart`
Expected: No issues found

- [ ] **Step 3: Commit**

```bash
git add lib/features/onboarding/onboarding_screen.dart
git commit -m "feat: add onboarding screen with 4-page tutorial flow"
```

---

### Task 3: Wire onboarding gate into main.dart

**Files:**
- Modify: `lib/main.dart:1-63`

- [ ] **Step 1: Add import and modify the data callback**

In `lib/main.dart`, add the import at the top (after line 11):

```dart
import 'features/onboarding/onboarding_provider.dart';
import 'features/onboarding/onboarding_screen.dart';
```

Then change `KeyReadApp.build` so the `data` callback checks the onboarding flag. Replace lines 43-63 with:

```dart
class KeyReadApp extends ConsumerWidget {
  const KeyReadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initAsync = ref.watch(appInitializationProvider);

    return MaterialApp(
      title: 'KeyRead',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: initAsync.when(
        loading: () => const _InitializationLoadingScreen(),
        error: (error, _) => _InitializationErrorScreen(
          onRetry: () => ref.invalidate(appInitializationProvider),
        ),
        data: (_) => const _OnboardingGate(),
      ),
    );
  }
}

/// Checks whether onboarding has been completed and routes accordingly.
class _OnboardingGate extends ConsumerWidget {
  const _OnboardingGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingAsync = ref.watch(onboardingCompletedProvider);
    return onboardingAsync.when(
      loading: () => const _InitializationLoadingScreen(),
      error: (_, __) => const BookmarksScreen(),
      data: (completed) =>
          completed ? const BookmarksScreen() : const OnboardingScreen(),
    );
  }
}
```

- [ ] **Step 2: Verify it compiles**

Run: `flutter analyze lib/main.dart`
Expected: No issues found

- [ ] **Step 3: Commit**

```bash
git add lib/main.dart
git commit -m "feat: gate first launch on onboarding completed flag"
```

---

### Task 4: Add "Replay tutorial" to Settings

**Files:**
- Modify: `lib/features/settings/settings_screen.dart:194-201`

- [ ] **Step 1: Add import**

Add at the top of `lib/features/settings/settings_screen.dart` (after line 9):

```dart
import '../onboarding/onboarding_screen.dart';
```

- [ ] **Step 2: Add the replay row**

Replace the About section (lines 194-201) with:

```dart
                  // ── Section 3: About ──────────────────────────────────────
                  const _SectionLabel('About'),
                  const SizedBox(height: AppSpacing.gutterXs),
                  _GroupCard(
                    children: [
                      _TapRow(
                        key: const Key('replay_tutorial_row'),
                        label: 'Replay tutorial',
                        value: '',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const OnboardingScreen(isReplay: true),
                            ),
                          );
                        },
                      ),
                      const _RowDivider(),
                      const _InfoRow(label: 'Version', value: '1.0.0'),
                    ],
                  ),
```

- [ ] **Step 3: Verify it compiles**

Run: `flutter analyze lib/features/settings/settings_screen.dart`
Expected: No issues found

- [ ] **Step 4: Commit**

```bash
git add lib/features/settings/settings_screen.dart
git commit -m "feat: add replay tutorial row to settings"
```

---

### Task 5: Widget tests for OnboardingScreen

**Files:**
- Create: `test/features/onboarding/onboarding_screen_test.dart`

- [ ] **Step 1: Write widget tests**

Create `test/features/onboarding/onboarding_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/onboarding/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp({bool isReplay = false}) {
    return ProviderScope(
      child: MaterialApp(
        home: OnboardingScreen(isReplay: isReplay),
      ),
    );
  }

  testWidgets('renders first page with welcome text and skip button',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to KeyRead'), findsOneWidget);
    expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // 4 dots visible
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(Key('dot_$i')), findsOneWidget);
    }
  });

  testWidgets('Next button advances to page 2', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_action')));
    await tester.pumpAndSettle();

    expect(find.text('See how words break down'), findsOneWidget);
  });

  testWidgets('page 4 shows Get Started button', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Advance through 3 pages
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('onboarding_action')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text("Ready? Try your first word"), findsOneWidget);
  });

  testWidgets('Skip sets onboarding_completed flag', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_completed'), isTrue);
  });

  testWidgets('Get Started sets onboarding_completed flag', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Advance to page 4
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('onboarding_action')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('onboarding_action')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_completed'), isTrue);
  });

  testWidgets('replay mode pops on finish instead of push replacement',
      (tester) async {
    var popped = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const OnboardingScreen(isReplay: true),
                      ),
                    )
                    .then((_) => popped = true);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    // Open the onboarding screen in replay mode
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to KeyRead'), findsOneWidget);

    // Skip it
    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();

    // Should have popped back
    expect(popped, isTrue);
    expect(find.text('Open'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run tests**

Run: `flutter test test/features/onboarding/`
Expected: All 9 tests PASS (3 provider + 6 widget)

- [ ] **Step 3: Commit**

```bash
git add test/features/onboarding/onboarding_screen_test.dart
git commit -m "test: add widget tests for onboarding screen"
```

---

### Task 6: Push branch and open PR

- [ ] **Step 1: Run all tests**

Run: `flutter test`
Expected: All tests pass

- [ ] **Step 2: Push and create PR**

```bash
git push -u origin feat/onboarding-tutorial
gh pr create --title "feat: add onboarding tutorial for first-time users" --body "$(cat <<'EOF'
## Summary

- 4-screen PageView onboarding tutorial (Welcome, Phonics Breakdown, Listen & Practice, Try It)
- Gated on first launch via `onboarding_completed` SharedPreferences flag
- Skip button on every page, Get Started on final page
- Finishing navigates to BookmarksScreen + pushes WordBreakdownScreen with "receipt"
- "Replay tutorial" row added to Settings > About section
- 9 tests (3 provider unit + 6 widget)

## Test Plan
- [ ] `flutter test test/features/onboarding/` — all 9 pass
- [ ] Fresh install: onboarding shows, Get Started opens "receipt" breakdown, back lands on home
- [ ] Second launch: goes straight to home
- [ ] Settings > Replay tutorial: opens onboarding, Skip returns to Settings
EOF
)"
```
