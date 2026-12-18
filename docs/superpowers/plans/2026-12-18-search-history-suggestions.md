# Search History Suggestions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Surface recently looked-up words in the `InstantSearchBar` dropdown — as a full recent list when focused and empty, and as top-ranked matches blended above dictionary autocomplete when typing.

**Architecture:** Single file change to `lib/features/word_breakdown/widgets/instant_search_bar.dart`. Replace the single `_suggestions` list with two lists (`_historyMatches` / `_dictSuggestions`), load history from `userDatabaseProvider` on focus, filter in-memory on each keystroke, and render two visually distinct sections with a 2 px divider.

**Tech Stack:** Flutter (ConsumerStatefulWidget, OverlayPortal), Riverpod (userDatabaseProvider, wordsRepositoryProvider), sqflite (UserDatabase.getRecentHistory — already exists, no schema changes)

---

## File Map

| Action | Path | Responsibility |
|---|---|---|
| Modify | `lib/features/word_breakdown/widgets/instant_search_bar.dart` | All behaviour + rendering changes |
| Create | `test/features/search_history_suggestions_test.dart` | Widget tests |

---

## Task 1: Create feature branch

**Files:** None (git only)

- [ ] **Step 1: Create and check out the branch**

```bash
git checkout -b feat/search-history-suggestions
```

Expected: `Switched to a new branch 'feat/search-history-suggestions'`

---

## Task 2: Write failing tests

**Files:**
- Create: `test/features/search_history_suggestions_test.dart`

Before writing any implementation, write the full test file so every test fails with "widget not found" or similar.

- [ ] **Step 1: Create `test/features/search_history_suggestions_test.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/database/user_database.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:keyread/features/word_breakdown/widgets/instant_search_bar.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Stubs
// ---------------------------------------------------------------------------

class _StubUserDatabase extends UserDatabase {
  _StubUserDatabase(this._history);

  final List<String> _history;

  @override
  Future<List<String>> getRecentHistory({int limit = 20}) async =>
      _history.take(limit).toList();

  @override
  Future<void> recordAppOpen() async {}
  @override
  Future<Set<String>> getAllActivityDates() async => {};
  @override
  Future<List<String>> getBookmarks() async => [];
  @override
  Future<bool> toggleBookmark(String word) async => false;
  @override
  Future<void> recordHistory(String word) async {}
  @override
  Future<bool> isBookmarked(String word) async => false;
}

class _StubUserDatabaseNotifier extends UserDatabaseNotifier {
  _StubUserDatabaseNotifier(this._db);

  final UserDatabase _db;

  @override
  Future<UserDatabase> build() async => _db;
}

class _StubWordsRepository implements WordsRepository {
  _StubWordsRepository(this._words);

  final List<String> _words;

  @override
  Future<List<String>> searchPrefix(String prefix, {int limit = 15}) async =>
      _words
          .where((w) => w.toLowerCase().startsWith(prefix.toLowerCase()))
          .take(limit)
          .toList();

  @override
  Future<List<WordEntry>> getWord(String word) async => [];
  @override
  Future<List<WordEntry>> getHomophonesByIpa(String fullIpa) async => [];
  @override
  Future<int> getFilteredWordCount() async => 0;
  @override
  Future<WordEntry?> getFilteredWordAtOffset(int offset) async => null;
  @override
  Future<WordEntry?> getWordById(int id) async => null;
  @override
  Future<List<WordEntry>> getRandomFilteredWords(int count) async => [];
}

class _StubWordsRepositoryNotifier extends WordsRepositoryNotifier {
  _StubWordsRepositoryNotifier(this._repo);

  final WordsRepository _repo;

  @override
  Future<WordsRepository> build() async => _repo;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

void _noop(String _) {}

Widget _wrap({
  required List<String> history,
  required List<String> dictWords,
}) =>
    ProviderScope(
      overrides: [
        userDatabaseProvider.overrideWith(
          () => _StubUserDatabaseNotifier(
            _StubUserDatabase(history),
          ),
        ),
        wordsRepositoryProvider.overrideWith(
          () => _StubWordsRepositoryNotifier(
            _StubWordsRepository(dictWords),
          ),
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: InstantSearchBar(onWordSelected: _noop),
        ),
      ),
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('InstantSearchBar — search history suggestions', () {
    testWidgets('empty field focused shows recent history rows', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['pharmacy', 'knight', 'breath'],
        dictWords: [],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_knight')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_breath')),
        findsOneWidget,
      );
      // Each history row has a clock icon
      expect(find.byIcon(Icons.access_time), findsNWidgets(3));
    });

    testWidgets('typing prefix shows history matches above dict results',
        (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['phantom', 'phase'],
        dictWords: ['phantom', 'phrase', 'phone'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'ph');
      await tester.pumpAndSettle();

      // History matches shown with clock icon
      expect(
        find.byKey(const ValueKey('history_suggestion_phantom')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_suggestion_phase')),
        findsOneWidget,
      );
      // Dict results shown (without clock icon)
      expect(
        find.byKey(const ValueKey('suggestion_phrase')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('suggestion_phone')),
        findsOneWidget,
      );
      // Divider between sections
      expect(find.byType(Divider), findsOneWidget);
    });

    testWidgets('typing prefix with no history match shows only dict results',
        (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['apple'],
        dictWords: ['zebra', 'zero'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'ze');
      await tester.pumpAndSettle();

      // No clock icons
      expect(find.byIcon(Icons.access_time), findsNothing);
      // No divider
      expect(find.byType(Divider), findsNothing);
      // Dict results shown
      expect(find.byKey(const ValueKey('suggestion_zebra')), findsOneWidget);
      expect(find.byKey(const ValueKey('suggestion_zero')), findsOneWidget);
    });

    testWidgets('history match is not duplicated in dict section', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['phrase'],
        dictWords: ['phrase', 'phone', 'photo'],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'ph');
      await tester.pumpAndSettle();

      // 'phrase' appears exactly once — in history section
      expect(
        find.byKey(const ValueKey('history_suggestion_phrase')),
        findsOneWidget,
      );
      // 'phrase' does NOT appear in dict section
      expect(
        find.byKey(const ValueKey('suggestion_phrase')),
        findsNothing,
      );
      // Other dict results still present
      expect(find.byKey(const ValueKey('suggestion_phone')), findsOneWidget);
    });

    testWidgets('tapping history item calls onWordSelected', (tester) async {
      String? selected;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userDatabaseProvider.overrideWith(
              () => _StubUserDatabaseNotifier(
                _StubUserDatabase(['phantom']),
              ),
            ),
            wordsRepositoryProvider.overrideWith(
              () => _StubWordsRepositoryNotifier(
                _StubWordsRepository([]),
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: InstantSearchBar(
                onWordSelected: (w) => selected = w,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('history_suggestion_phantom')),
      );
      await tester.pumpAndSettle();

      expect(selected, 'phantom');
    });

    testWidgets('unfocusing hides the dropdown', (tester) async {
      await tester.pumpWidget(_wrap(
        history: ['pharmacy'],
        dictWords: [],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsOneWidget,
      );

      // Tap outside — the bar's TapRegion onTapOutside unfocuses
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('history_suggestion_pharmacy')),
        findsNothing,
      );
    });
  });
}
```

- [ ] **Step 2: Run tests to verify they all fail**

```bash
flutter test test/features/search_history_suggestions_test.dart
```

Expected: All 6 tests FAIL — history keys not found, Icons.access_time not found, Divider not found.

- [ ] **Step 3: Commit the failing tests**

```bash
git add test/features/search_history_suggestions_test.dart
git commit -m "test: add failing widget tests for search history suggestions"
```

---

## Task 3: Implement history suggestions in `InstantSearchBar`

**Files:**
- Modify: `lib/features/word_breakdown/widgets/instant_search_bar.dart`

Read the file first. Then apply the changes below in order.

- [ ] **Step 1: Add `user_database.dart` import**

After the existing imports at the top of the file, add:

```dart
import '../../../data/database/user_database.dart';
```

The imports section should now be:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/database/user_database.dart';
import '../../../data/repositories/words_repository.dart';
```

- [ ] **Step 2: Replace state variables**

Replace:

```dart
  List<String> _suggestions = const [];
  bool _hasFocus = false;
  int _queryGeneration = 0;
```

With:

```dart
  List<String> _historyMatches = const [];
  List<String> _dictSuggestions = const [];
  List<String> _fullHistory = const [];
  bool _hasFocus = false;
  int _queryGeneration = 0;
```

- [ ] **Step 3: Replace `_handleFocusChange`**

Replace the existing `_handleFocusChange` method with:

```dart
  void _handleFocusChange() {
    if (!mounted) return;
    setState(() => _hasFocus = _focusNode.hasFocus);
    if (_focusNode.hasFocus) {
      _loadHistoryIfEmpty();
    } else {
      _clearSuggestions();
    }
  }
```

- [ ] **Step 4: Replace `_setSuggestions` with `_setLists` and add `_clearSuggestions` / `_loadHistoryIfEmpty`**

Replace the entire `_setSuggestions` method with these three methods:

```dart
  void _setLists(List<String> history, List<String> dict) {
    setState(() {
      _historyMatches = history;
      _dictSuggestions = dict;
    });
    if (history.isEmpty && dict.isEmpty) {
      _dropdownController.hide();
    } else {
      _dropdownController.show();
    }
  }

  void _clearSuggestions() {
    _fullHistory = const [];
    _setLists(const [], const []);
  }

  Future<void> _loadHistoryIfEmpty() async {
    if (_controller.text.isNotEmpty) return;
    final db = await ref.read(userDatabaseProvider.future);
    final history = await db.getRecentHistory(limit: 20);
    if (!mounted) return;
    _fullHistory = history;
    _setLists(history.take(5).toList(), const []);
  }
```

- [ ] **Step 5: Replace `_handleTextChanged`**

Replace the existing `_handleTextChanged` method with:

```dart
  Future<void> _handleTextChanged() async {
    final query = _controller.text.trim();
    final gen = ++_queryGeneration;

    if (query.isEmpty) {
      if (mounted) _setLists(_fullHistory.take(5).toList(), const []);
      return;
    }

    final lower = query.toLowerCase();
    final historyMatches = _fullHistory
        .where((w) => w.startsWith(lower))
        .take(2)
        .toList();

    final repoAsync = ref.read(wordsRepositoryProvider);
    final repo = repoAsync.value;
    if (repo == null) return;

    final dictLimit = historyMatches.isEmpty ? 6 : 5;
    final fetchLimit = dictLimit + historyMatches.length;
    final dictResults = await repo.searchPrefix(query, limit: fetchLimit);
    if (!mounted || gen != _queryGeneration) return;

    final historySet = historyMatches.toSet();
    final dedupedDict = dictResults
        .where((w) => !historySet.contains(w))
        .take(dictLimit)
        .toList();

    _setLists(historyMatches, dedupedDict);
  }
```

- [ ] **Step 6: Fix the clear button**

Find the existing clear (×) button's `onTap` handler:

```dart
    onTap: () {
      _controller.clear();
      _setSuggestions(const []);
    },
```

Replace it with:

```dart
    onTap: () {
      _controller.clear();
    },
```

The `_controller.clear()` already triggers `_handleTextChanged` via the controller listener, which restores the history view when the text becomes empty.

- [ ] **Step 7: Replace `_buildDropdown` internals**

The existing dropdown uses a single `ListView.separated` for all items. Replace the `ClipRRect`'s child (the single `ListView.separated`) with a two-section layout.

Find the line:

```dart
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.lightSurfaceContainer,
                  ),
                  itemBuilder: (context, i) {
                    final suggestion = _suggestions[i];
                    return InkWell(
                      key: ValueKey('suggestion_$suggestion'),
                      onTap: () => _submit(suggestion),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gutterLg,
                          vertical: AppSpacing.gutterMd,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                suggestion,
                                style: AppTypography.titleMd,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.gutterSm),
                            const Icon(
                              Icons.north_west,
                              size: 18,
                              color: AppColors.cobaltElectric,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
```

Replace it with:

```dart
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_historyMatches.isNotEmpty)
                        ListView.separated(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _historyMatches.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.lightSurfaceContainer,
                          ),
                          itemBuilder: (context, i) {
                            final word = _historyMatches[i];
                            return InkWell(
                              key: ValueKey('history_suggestion_$word'),
                              onTap: () => _submit(word),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.gutterLg,
                                  vertical: AppSpacing.gutterMd,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.access_time,
                                      size: 18,
                                      color: AppColors.cobaltElectric,
                                    ),
                                    const SizedBox(width: AppSpacing.gutterSm),
                                    Expanded(
                                      child: Text(
                                        word,
                                        style: AppTypography.titleMd,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.gutterSm),
                                    const Icon(
                                      Icons.north_west,
                                      size: 18,
                                      color: AppColors.cobaltElectric,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      if (_historyMatches.isNotEmpty && _dictSuggestions.isNotEmpty)
                        const Divider(
                          height: 2,
                          thickness: 2,
                          color: AppColors.lightSurfaceContainer,
                        ),
                      if (_dictSuggestions.isNotEmpty)
                        ListView.separated(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _dictSuggestions.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.lightSurfaceContainer,
                          ),
                          itemBuilder: (context, i) {
                            final suggestion = _dictSuggestions[i];
                            return InkWell(
                              key: ValueKey('suggestion_$suggestion'),
                              onTap: () => _submit(suggestion),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.gutterLg,
                                  vertical: AppSpacing.gutterMd,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        suggestion,
                                        style: AppTypography.titleMd,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.gutterSm),
                                    const Icon(
                                      Icons.north_west,
                                      size: 18,
                                      color: AppColors.cobaltElectric,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
```

- [ ] **Step 8: Run all tests**

```bash
flutter test
```

Expected: All tests PASS, including the 6 new history suggestion tests and all 113 existing tests.

- [ ] **Step 9: Commit**

```bash
git add lib/features/word_breakdown/widgets/instant_search_bar.dart
git commit -m "feat: blend search history into InstantSearchBar suggestions"
```

---

## Task 4: Push branch and open PR

**Files:** None (git only)

- [ ] **Step 1: Run the full test suite one final time**

```bash
flutter test
```

Expected: All tests PASS.

- [ ] **Step 2: Push the branch**

```bash
git push -u origin feat/search-history-suggestions
```

- [ ] **Step 3: Open pull request**

```bash
gh pr create \
  --title "feat: blend search history into InstantSearchBar suggestions" \
  --body "$(cat <<'EOF'
## Summary
- Modifies `InstantSearchBar` to show recent words from `UserDatabase.getRecentHistory` in the existing overlay dropdown
- Empty field + focused: shows last 5 looked-up words (clock icon on each row)
- Typing: filters history in-memory by prefix, shows up to 2 matches at top with clock icon; deduplicates from dictionary autocomplete results; 2 px divider separates the two sections
- No schema changes, no new files, no new DB methods

## Test plan
- [ ] All tests pass (`flutter test`)
- [ ] `test/features/search_history_suggestions_test.dart` — 6 widget tests covering: empty-focus shows history, typing blends history+dict, no history match shows dict only, deduplication, tap calls onWordSelected, unfocus hides dropdown
- [ ] Manually: tap search bar on a fresh install → no dropdown (empty history)
- [ ] Manually: look up 3 words, return to home, tap search bar → 3 recent words shown
- [ ] Manually: type "ph" after looking up "pharmacy" → "pharmacy" appears at top with clock icon, other "ph" words below
- [ ] Manually: tap a history item → navigates to word breakdown
EOF
)"
```
