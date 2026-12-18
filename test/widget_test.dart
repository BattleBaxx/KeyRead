import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/theme/app_theme.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/features/bookmarks/bookmarks_provider.dart';
import 'package:keyread/features/bookmarks/bookmarks_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('KeyReadApp shell renders Home & Bookmarks screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wordSummariesProvider.overrideWith((ref, filter) async {
            return [
              buildWordSummary(
                'receipt',
                [
                  WordEntry(
                    id: 1,
                    word: 'receipt',
                    heteronymLabel: null,
                    fullIpa: 'ɹᵻsˈiːt',
                    simpleMeaning: 'A paper showing what you paid.',
                    meaningIpa: 'ɐ pˈeɪpɚ',
                    chunks: const [
                      PhonicsChunk(
                        id: 1,
                        entryId: 1,
                        chunkOrder: 0,
                        written: 're',
                        display: 're',
                        ipa: 'ɹᵻ',
                        isTricky: false,
                      ),
                      PhonicsChunk(
                        id: 2,
                        entryId: 1,
                        chunkOrder: 1,
                        written: 'ceipt',
                        display: 'cei[p]t',
                        ipa: 'sˈiːt',
                        isTricky: true,
                      ),
                    ],
                  ),
                ],
                isSaved: true,
              ),
            ];
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BookmarksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KeyRead'), findsOneWidget);
    expect(find.text('receipt'), findsOneWidget);
    expect(find.text('re · ceipt'), findsOneWidget);
  });
}
