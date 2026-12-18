# Practice Mode Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a flashcard-style practice session accessible from the home screen where users are shown 10 random words, self-rate each one, and see a session score summary.

**Architecture:** A new `getRandomFilteredWords` method on `WordsRepository` picks unique random words from the filtered pool using `dart:math`. A pure `PracticeSession` class tracks in-memory card state. `PracticeCard` owns reveal state (front/back toggle). `PracticeScreen` wires everything together as a `ConsumerStatefulWidget`. A Practice pill added to `BookmarksScreen._buildListHeader()` pushes the screen via `MaterialPageRoute`.

**Tech Stack:** Flutter (StatefulWidget, AnimatedSwitcher), Riverpod (wordsRepositoryProvider), sqflite (WordsRepository), dart:math (Random)

---

## File Map

| Action | Path | Responsibility |
|--------|------|----------------|
| Create | `lib/features/practice/practice_session.dart` | Pure in-memory session state |
| Create | `lib/features/practice/widgets/practice_card.dart` | Stateful card: front/back reveal + rating buttons |
| Create | `lib/features/practice/practice_screen.dart` | ConsumerStatefulWidget: load → practice → summary |
| Create | `test/features/practice/practice_session_test.dart` | Unit tests for PracticeSession |
| Create | `test/data/words_repository_practice_test.dart` | Integration tests for getRandomFilteredWords |
| Modify | `lib/data/repositories/words_repository.dart` | Add getRandomFilteredWords method |
| Modify | `lib/features/bookmarks/bookmarks_screen.dart` | Add Practice pill + _openPractice() |

---

## Task 1: Create feature branch

**Files:**
- None (git only)

- [ ] **Step 1: Create and check out the branch**

```bash
git checkout -b feat/practice-mode
```

Expected output: `Switched to a new branch 'feat/practice-mode'`

---

## Task 2: `getRandomFilteredWords` repository method

**Files:**
- Modify: `lib/data/repositories/words_repository.dart` (after line 139, after `getWordById`)
- Create: `test/data/words_repository_practice_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/data/words_repository_practice_test.dart`:

```dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/repositories/words_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const createEntriesSql = '''
    CREATE TABLE entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word TEXT NOT NULL,
      heteronym_label TEXT,
      full_ipa TEXT NOT NULL,
      simple_meaning TEXT NOT NULL,
      meaning_ipa TEXT NOT NULL
    )
  ''';
  const createChunksSql = '''
    CREATE TABLE chunks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      entry_id INTEGER NOT NULL REFERENCES entries(id),
      chunk_order INTEGER NOT NULL,
      written TEXT NOT NULL,
      display TEXT NOT NULL,
      ipa TEXT NOT NULL,
      is_tricky INTEGER NOT NULL DEFAULT 0,
      tip TEXT,
      tip_ipa TEXT
    )
  ''';

  late Database db;
  late WordsRepository repository;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          await database.execute(createEntriesSql);
          await database.execute(createChunksSql);
        },
      ),
    );
    // Seed 5 words that pass the filtered query (length 5-12, no hyphens, no spaces).
    for (final word in ['apple', 'mango', 'grape', 'peach', 'melon']) {
      await db.insert('entries', {
        'word': word,
        'heteronym_label': null,
        'full_ipa': word,
        'simple_meaning': 'a $word',
        'meaning_ipa': word,
      });
    }
    repository = WordsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('getRandomFilteredWords', () {
    test('returns exactly count entries when pool is large enough', () async {
      final results = await repository.getRandomFilteredWords(3);
      expect(results, hasLength(3));
    });

    test('returns no duplicate words', () async {
      final results = await repository.getRandomFilteredWords(5);
      final words = results.map((e) => e.word).toList();
      expect(words.toSet().length, words.length);
    });

    test('returns at most pool size when count exceeds pool', () async {
      final results = await repository.getRandomFilteredWords(100);
      expect(results.length, lessThanOrEqualTo(5));
    });

    test('returns empty list for empty pool', () async {
      await db.delete('entries');
      final results = await repository.getRandomFilteredWords(3);
      expect(results, isEmpty);
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

```bash
cd /c/Users/Sanketh/AndroidStudioProjects/KeyRead
flutter test test/data/words_repository_practice_test.dart
```

Expected: FAIL — `getRandomFilteredWords` not found on `WordsRepository`.

- [ ] **Step 3: Implement `getRandomFilteredWords`**

In `lib/data/repositories/words_repository.dart`, add this method after `getWordById` (after line 139, before the closing `}`):

```dart
  /// Returns up to [count] distinct random [WordEntry] objects from the
  /// filtered word pool (5–12 chars, no hyphens, no spaces).
  ///
  /// May return fewer than [count] entries if the pool is smaller than [count].
  Future<List<WordEntry>> getRandomFilteredWords(int count) async {
    final total = await getFilteredWordCount();
    if (total == 0) return [];
    final random = Random();
    final offsets = <int>{};
    while (offsets.length < count && offsets.length < total) {
      offsets.add(random.nextInt(total));
    }
    final entries = <WordEntry>[];
    for (final offset in offsets) {
      final entry = await getFilteredWordAtOffset(offset);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }
```

Also add `import 'dart:math';` at the top of the file (after the existing imports).

- [ ] **Step 4: Run tests to verify they pass**

```bash
flutter test test/data/words_repository_practice_test.dart
```

Expected: All 4 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/repositories/words_repository.dart test/data/words_repository_practice_test.dart
git commit -m "feat: add getRandomFilteredWords to WordsRepository"
```

---

## Task 3: `PracticeSession` pure class

**Files:**
- Create: `lib/features/practice/practice_session.dart`
- Create: `test/features/practice/practice_session_test.dart`

- [ ] **Step 1: Write the failing test**

Create the directory and test file `test/features/practice/practice_session_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/features/practice/practice_session.dart';

WordEntry _makeEntry(String word) => WordEntry(
      id: 1,
      word: word,
      heteronymLabel: null,
      fullIpa: word,
      simpleMeaning: 'a $word',
      meaningIpa: word,
      chunks: const [],
    );

void main() {
  final words = [
    _makeEntry('apple'),
    _makeEntry('mango'),
    _makeEntry('grape'),
  ];

  group('PracticeSession', () {
    test('current returns first word initially', () {
      final session = PracticeSession(words);
      expect(session.current.word, 'apple');
    });

    test('cardNumber is 1-based', () {
      final session = PracticeSession(words);
      expect(session.cardNumber, 1);
      expect(session.totalCards, 3);
    });

    test('advance(true) increments index and records true result', () {
      final session = PracticeSession(words);
      session.advance(true);
      expect(session.current.word, 'mango');
      expect(session.cardNumber, 2);
      expect(session.results, [true]);
    });

    test('advance(false) records false result', () {
      final session = PracticeSession(words);
      session.advance(false);
      expect(session.results, [false]);
    });

    test('isComplete is false before all cards answered', () {
      final session = PracticeSession(words);
      expect(session.isComplete, isFalse);
      session.advance(true);
      expect(session.isComplete, isFalse);
    });

    test('isComplete is true after all cards answered', () {
      final session = PracticeSession(words);
      session.advance(true);
      session.advance(false);
      session.advance(true);
      expect(session.isComplete, isTrue);
    });

    test('gotItCount counts true results', () {
      final session = PracticeSession(words);
      session.advance(true);
      session.advance(false);
      session.advance(true);
      expect(session.gotItCount, 2);
    });

    test('results list is unmodifiable', () {
      final session = PracticeSession(words);
      session.advance(true);
      expect(() => (session.results as List<bool>).add(false), throwsUnsupportedError);
    });

    test('advance after isComplete is a no-op', () {
      final session = PracticeSession(words);
      session.advance(true);
      session.advance(true);
      session.advance(true);
      // isComplete is now true
      session.advance(false); // should be a no-op
      expect(session.results, [true, true, true]);
      expect(session.gotItCount, 3);
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

```bash
flutter test test/features/practice/practice_session_test.dart
```

Expected: FAIL — `practice_session.dart` not found.

- [ ] **Step 3: Create `PracticeSession`**

Create `lib/features/practice/practice_session.dart`:

```dart
import '../../data/models/word_entry.dart';

/// Holds in-memory state for a single flashcard practice session.
///
/// Pure class — no database access, no Riverpod, no Flutter imports.
class PracticeSession {
  PracticeSession(this.words);

  final List<WordEntry> words;
  int _index = 0;
  final List<bool> _results = [];

  /// The card currently being shown to the user.
  WordEntry get current => words[_index];

  /// 1-based position of the current card (for display: "3 / 10").
  int get cardNumber => _index + 1;

  /// Total number of cards in this session.
  int get totalCards => words.length;

  /// True when all cards have been answered.
  bool get isComplete => _index >= words.length;

  /// Number of cards the user marked "Got it".
  int get gotItCount => _results.where((r) => r).length;

  /// Ordered results (true = got it, false = didn't).
  List<bool> get results => List.unmodifiable(_results);

  /// Records [gotIt] for the current card and advances to the next.
  /// No-op if [isComplete] is already true.
  void advance(bool gotIt) {
    if (isComplete) return;
    _results.add(gotIt);
    _index++;
  }
}
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
flutter test test/features/practice/practice_session_test.dart
```

Expected: All 9 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/practice/practice_session.dart test/features/practice/practice_session_test.dart
git commit -m "feat: add PracticeSession pure state class"
```

---

## Task 4: `PracticeCard` widget

**Files:**
- Create: `lib/features/practice/widgets/practice_card.dart`

No unit tests for this widget — it has no logic beyond toggling `_revealed`. Visual correctness is verified manually.

- [ ] **Step 1: Create `lib/features/practice/widgets/practice_card.dart`**

```dart
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/keycap_button.dart';
import '../../../data/models/word_entry.dart';
import '../../word_breakdown/widgets/phonics_tile.dart';

/// Flashcard widget for a practice session.
///
/// Shows the word on the front face. Tapping reveals the phonics breakdown,
/// definition, and two rating buttons (Got it / Didn't get it).
class PracticeCard extends StatefulWidget {
  const PracticeCard({
    super.key,
    required this.entry,
    required this.onGotIt,
    required this.onDidntGetIt,
  });

  final WordEntry entry;
  final VoidCallback onGotIt;
  final VoidCallback onDidntGetIt;

  @override
  State<PracticeCard> createState() => _PracticeCardState();
}

class _PracticeCardState extends State<PracticeCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: _revealed ? _buildBack() : _buildFront(),
    );
  }

  Widget _buildFront() {
    return Material(
      key: const ValueKey('practice_card_front'),
      color: AppColors.lightSurfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.cobaltElectric, width: 2),
      ),
      child: InkWell(
        key: const Key('practice_card_tap'),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: () => setState(() => _revealed = true),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutterLg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.entry.word,
                style: AppTypography.headlineSm,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.gutterSm),
              Text(
                'Tap to reveal',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.lightOnSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBack() {
    return Material(
      key: const ValueKey('practice_card_back'),
      color: AppColors.lightSurfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.cobaltElectric, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutterLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.entry.word,
              style: AppTypography.headlineSm,
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Wrap(
              spacing: AppSpacing.gutterSm,
              runSpacing: AppSpacing.gutterSm,
              children: [
                for (final chunk in widget.entry.chunks)
                  PhonicsTile(
                    chunk: chunk,
                    onTap: () {},
                    compact: true,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            const Divider(
              color: AppColors.lightSurfaceContainer,
              thickness: 1,
              height: 1,
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Text(
              widget.entry.simpleMeaning,
              style: AppTypography.bodyMd.copyWith(
                fontStyle: FontStyle.italic,
                color: AppColors.lightOnSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.gutterLg),
            Row(
              children: [
                Expanded(
                  child: KeycapButton(
                    key: const Key('practice_got_it'),
                    variant: KeycapVariant.cobalt,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterMd,
                      vertical: AppSpacing.gutterSm,
                    ),
                    semanticLabel: 'Got it',
                    onTap: widget.onGotIt,
                    child: Text(
                      '✓  Got it',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.lightOnPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.gutterSm),
                Expanded(
                  child: KeycapButton(
                    key: const Key('practice_didnt_get_it'),
                    variant: KeycapVariant.neutral,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterMd,
                      vertical: AppSpacing.gutterSm,
                    ),
                    semanticLabel: "Didn't get it",
                    onTap: widget.onDidntGetIt,
                    child: Text(
                      '✗  Didn\'t get it',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.lightOnSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: Run all tests to confirm nothing broke**

```bash
flutter test
```

Expected: All existing tests PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/features/practice/widgets/practice_card.dart
git commit -m "feat: add PracticeCard widget with reveal animation"
```

---

## Task 5: `PracticeScreen`

**Files:**
- Create: `lib/features/practice/practice_screen.dart`

- [ ] **Step 1: Create `lib/features/practice/practice_screen.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/repositories/words_repository.dart';
import 'practice_session.dart';
import 'widgets/practice_card.dart';

const int _kSessionSize = 10;

/// Full-screen flashcard practice session.
///
/// Loads [_kSessionSize] random words, renders a [PracticeCard] per word,
/// and shows a score summary when the session is complete.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  PracticeSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSession());
  }

  Future<void> _loadSession() async {
    final repo = await ref.read(wordsRepositoryProvider.future);
    final words = await repo.getRandomFilteredWords(_kSessionSize);
    if (mounted) {
      setState(() {
        _session = words.isEmpty ? null : PracticeSession(words);
        _loading = false;
      });
    }
  }

  void _advance(bool gotIt) {
    setState(() => _session!.advance(gotIt));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      appBar: AppBar(
        backgroundColor: AppColors.lightSurface,
        elevation: 0,
        title: Text('Practice', style: AppTypography.titleMd),
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.lightOnSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.gutterXl,
              ),
              child: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.cobaltElectric),
      );
    }

    final session = _session;
    if (session == null) {
      return _buildError();
    }

    if (session.isComplete) {
      return _buildSummary(session);
    }

    return _buildPracticing(session);
  }

  Widget _buildPracticing(PracticeSession session) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Progress row
        Row(
          children: [
            Text(
              '${session.cardNumber} / ${session.totalCards}',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.lightOnSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterSm),
            Expanded(
              child: LinearProgressIndicator(
                value: (session.cardNumber - 1) / session.totalCards,
                backgroundColor: AppColors.lightSurfaceContainer,
                color: AppColors.cobaltElectric,
                minHeight: 4,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Expanded(
          child: PracticeCard(
            key: ValueKey(session.cardNumber),
            entry: session.current,
            onGotIt: () => _advance(true),
            onDidntGetIt: () => _advance(false),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(PracticeSession session) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${session.gotItCount} / ${session.totalCards}',
          style: AppTypography.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          'words you got right',
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.lightOnSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        // Result icons row
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.gutterSm,
          runSpacing: AppSpacing.gutterSm,
          children: [
            for (final gotIt in session.results)
              Icon(
                gotIt ? Icons.check_circle : Icons.cancel,
                color: gotIt
                    ? AppColors.cobaltElectric
                    : AppColors.lightOnSurfaceVariant,
                size: 28,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        KeycapButton(
          key: const Key('practice_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'No words available',
          style: AppTypography.titleMd,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        KeycapButton(
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 2: Run all tests to confirm nothing broke**

```bash
flutter test
```

Expected: All existing tests PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/features/practice/practice_screen.dart
git commit -m "feat: add PracticeScreen with loading, card, and summary states"
```

---

## Task 6: Wire Practice pill into `BookmarksScreen`

**Files:**
- Modify: `lib/features/bookmarks/bookmarks_screen.dart`

- [ ] **Step 1: Add import and wire up Practice pill**

In `lib/features/bookmarks/bookmarks_screen.dart`:

**a) Add the import** at the top alongside the existing imports:

```dart
import '../practice/practice_screen.dart';
```

**b) In the existing `_buildListHeader()` method**, the Container's inner Row currently ends after the Saved tab. Add the Practice pill as the third child of that Row. The final Row children list becomes:

```dart
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFilterTab(
                    key: const Key('tab_recent'),
                    label: 'Recent',
                    selected: _filter == WordListFilter.recent,
                    onTap: () => setState(() => _filter = WordListFilter.recent),
                  ),
                  const SizedBox(width: AppSpacing.gutterXs),
                  _buildFilterTab(
                    key: const Key('tab_saved'),
                    label: 'Saved',
                    selected: _filter == WordListFilter.saved,
                    onTap: () => setState(() => _filter = WordListFilter.saved),
                  ),
                  const SizedBox(width: AppSpacing.gutterXs),
                  _buildPracticePill(),
                ],
              ),
```

**c) Add `_buildPracticePill()` and `_openPractice()` methods** anywhere in `_BookmarksScreenState` (e.g. after `_buildFilterTab`):

```dart
  Widget _buildPracticePill() {
    return GestureDetector(
      key: const Key('tab_practice'),
      behavior: HitTestBehavior.opaque,
      onTap: _openPractice,
      child: AnimatedContainer(
        duration: AppSpacing.keycapPressDuration,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterMd,
          vertical: AppSpacing.gutterXs,
        ),
        decoration: BoxDecoration(
          color: AppColors.cobaltElectric,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        ),
        child: Text(
          '▶ Practice',
          style: AppTypography.labelSm.copyWith(
            color: AppColors.lightOnPrimary,
          ),
        ),
      ),
    );
  }

  void _openPractice() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PracticeScreen(),
      ),
    );
  }
```

- [ ] **Step 2: Run all tests**

```bash
flutter test
```

Expected: All existing tests PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/features/bookmarks/bookmarks_screen.dart
git commit -m "feat: wire Practice pill into BookmarksScreen"
```

---

## Task 7: Push branch and open PR

**Files:**
- None (git only)

- [ ] **Step 1: Run the full test suite one final time**

```bash
flutter test
```

Expected: All tests PASS.

- [ ] **Step 2: Push the branch**

```bash
git push -u origin feat/practice-mode
```

- [ ] **Step 3: Open pull request**

```bash
gh pr create \
  --title "feat: add flashcard practice mode" \
  --body "$(cat <<'EOF'
## Summary
- Adds `getRandomFilteredWords(int count)` to `WordsRepository` — picks N unique random words from the filtered pool using `dart:math`
- Adds `PracticeSession` pure class for in-memory session state (index, results, gotItCount)
- Adds `PracticeCard` stateful widget with front/back reveal via `AnimatedSwitcher` and Got it / Didn't get it `KeycapButton` actions
- Adds `PracticeScreen` (`ConsumerStatefulWidget`) with loading, practicing, and summary states
- Adds `▶ Practice` pill to `BookmarksScreen._buildListHeader()` that pushes `PracticeScreen`

## Test plan
- [ ] All existing unit and integration tests pass (`flutter test`)
- [ ] New `test/data/words_repository_practice_test.dart` — 4 tests covering count, uniqueness, pool-too-small, empty pool
- [ ] New `test/features/practice/practice_session_test.dart` — 9 tests covering current, cardNumber, advance, isComplete, gotItCount, results unmodifiable, advance-after-complete no-op
- [ ] Manually: tap `▶ Practice` → screen pushes
- [ ] Manually: 10 cards show, each reveals on tap, Got it / Didn't get it advance to next
- [ ] Manually: after last card, summary shows correct score and ✓/✗ icons
- [ ] Manually: Done button returns to home screen
EOF
)"
```

Expected: PR URL printed to terminal.
