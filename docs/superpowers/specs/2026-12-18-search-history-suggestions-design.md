# Search History Suggestions Implementation Design

**Goal:** Surface recently looked-up words inside the existing `InstantSearchBar` dropdown — as a full recent list when the field is empty, and as top-ranked matches blended above dictionary autocomplete when the user types.

**Architecture:** Single file change to `InstantSearchBar`. Replace the single `_suggestions` list with two lists (`_historyMatches` / `_dictSuggestions`). Read `userDatabaseProvider` alongside the existing `wordsRepositoryProvider`. History filtering runs in-memory (no new DB methods). The dropdown renders one or two sections depending on which lists are populated.

**Tech Stack:** Flutter (ConsumerStatefulWidget, OverlayPortal), Riverpod (userDatabaseProvider, wordsRepositoryProvider), sqflite (UserDatabase.getRecentHistory — already exists)

---

## Behaviour

### Empty field + focused
- Load `userDatabase.getRecentHistory(limit: 5)`
- Show all 5 (or fewer) as a single list — clock icon on each row, same northeast-arrow affordance on the right
- If history is empty, dropdown stays hidden (same as today)

### Typing (non-empty field)
1. Filter the full recent history in-memory: keep words that start with the current prefix (case-insensitive). Take the first 2 matches.
2. Call `wordsRepository.searchPrefix(query, limit: 5)` for dictionary results.
3. Deduplicate: remove any dictionary result whose word appears in the history matches list.
4. Render: history rows (clock icon) first → 2 px divider (only when both sections are non-empty) → dictionary rows (no clock icon).

### Unfocus / clear
- Both lists reset to empty; dropdown hides.

### Caps
| State | History matches shown | Dictionary results shown |
|---|---|---|
| Empty + focused | up to 5 | — |
| Typing, history matches | up to 2 | up to 5 |
| Typing, no history matches | — | up to 6 (existing default) |

---

## Row Appearance

**History row:**
- Left: `Icons.access_time` in `AppColors.cobaltElectric`, size 18
- Centre: word text (`AppTypography.titleMd`)
- Right: `Icons.north_west` in `AppColors.cobaltElectric`, size 18 (same as existing dict rows)

**Dictionary row:** unchanged from today.

**Section divider:** `Divider` with `thickness: 2`, `height: 2`, `color: AppColors.lightSurfaceContainer` — only rendered when both `_historyMatches` and `_dictSuggestions` are non-empty.

---

## Code Changes

**File:** `lib/features/word_breakdown/widgets/instant_search_bar.dart`

### State

```dart
List<String> _historyMatches = const [];
List<String> _dictSuggestions = const [];   // replaces _suggestions
List<String> _fullHistory = const [];        // cached on focus for fast in-memory filtering
```

### `_handleFocusChange`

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

### `_loadHistoryIfEmpty` (new)

Called when focused and `_controller.text.isEmpty`:

```dart
Future<void> _loadHistoryIfEmpty() async {
  if (_controller.text.isNotEmpty) return;
  final db = await ref.read(userDatabaseProvider.future);
  final history = await db.getRecentHistory(limit: 20);
  if (!mounted) return;
  _fullHistory = history;
  _setLists(history.take(5).toList(), const []);
}
```

### `_handleTextChanged`

```dart
Future<void> _handleTextChanged() async {
  final query = _controller.text.trim();
  final gen = ++_queryGeneration;

  if (query.isEmpty) {
    if (mounted) {
      _setLists(_fullHistory.take(5).toList(), const []);
    }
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

  final limit = historyMatches.isEmpty ? 6 : 5;
  final dictResults = await repo.searchPrefix(query, limit: limit + historyMatches.length);
  if (!mounted || gen != _queryGeneration) return;

  final historySet = historyMatches.toSet();
  final dedupedDict = dictResults.where((w) => !historySet.contains(w)).take(limit).toList();

  _setLists(historyMatches, dedupedDict);
}
```

### `_setLists` (replaces `_setSuggestions`)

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
```

### `_clearSuggestions` (new)

```dart
void _clearSuggestions() {
  _fullHistory = const [];
  _setLists(const [], const []);
}
```

### Clear button (× icon) — existing handler update

The existing clear button calls `_setSuggestions(const [])` after `_controller.clear()`. This must be updated to remove that call entirely — `_controller.clear()` already triggers `_handleTextChanged`, which calls `_setLists(_fullHistory.take(5).toList(), const [])` (restoring the history view). The direct `_setSuggestions` call would race against this and must be removed:

```dart
// Before:
onTap: () {
  _controller.clear();
  _setSuggestions(const []);   // remove this line
},

// After:
onTap: () {
  _controller.clear();
  // _handleTextChanged fires automatically via _controller listener
},
```

### `_buildDropdown`

The existing `ListView.separated` is replaced with a column of two sections:

```dart
// History section
...ListView of _historyMatches rows (clock icon)...

// Divider (only when both non-empty)
if (_historyMatches.isNotEmpty && _dictSuggestions.isNotEmpty)
  const Divider(thickness: 2, height: 2, color: AppColors.lightSurfaceContainer),

// Dictionary section
...ListView of _dictSuggestions rows (no clock icon)...
```

Both sections use `shrinkWrap: true` inside a `SingleChildScrollView` capped at `_maxDropdownHeight`.

---

## Testing

**File:** `test/features/search_history_suggestions_test.dart`

Uses `ProviderScope` overrides for both `wordsRepositoryProvider` and `userDatabaseProvider` (same pattern as `test/widget_test.dart`).

Tests:

1. **Empty field + focused → history shown** — tap the search field with 3 words in history, expect 3 clock-icon rows in the dropdown.
2. **Typing prefix → history matches above dict** — seed history with `['phantom', 'phase']`, type `"ph"`, expect `phantom` and `phase` rows before dictionary rows.
3. **No history match for prefix → dict only, no divider** — type `"zz"` with history containing `['apple']`, expect no clock-icon rows and no divider.
4. **Deduplication** — history has `['phrase']`, `searchPrefix('ph')` also returns `['phrase', 'phone']`, expect `phrase` appears exactly once (in history section) and not in dict section.
5. **Tapping history item calls onWordSelected** — tap a history row, expect `onWordSelected('phantom')`.
6. **Unfocusing hides dropdown** — tap outside, expect dropdown gone.
