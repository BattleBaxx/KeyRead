import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/progress/progress_provider.dart';
import 'package:keyread/features/progress/progress_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const testStats = ProgressStats(
    wordsExplored: 42,
    wordsSaved: 12,
    currentStreak: 5,
    totalActiveDays: 18,
    weekActivity: [true, true, false, true, false, false, false],
    wordsMastered: 7,
  );

  Widget buildApp({ProgressStats stats = testStats}) {
    return ProviderScope(
      overrides: [
        progressStatsProvider.overrideWith((_) async => stats),
      ],
      child: const MaterialApp(home: ProgressScreen()),
    );
  }

  testWidgets('renders all five stat labels', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Words Explored'), findsOneWidget);
    expect(find.text('Words Saved'), findsOneWidget);
    expect(find.text('Day Streak'), findsOneWidget);
    expect(find.text('Active Days'), findsOneWidget);
    expect(find.text('Words Mastered'), findsOneWidget);
  });

  testWidgets('displays correct stat values', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('renders 7 day labels for weekly activity', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('renders Progress title', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Progress'), findsOneWidget);
  });

  testWidgets('back button pops screen', (tester) async {
    var popped = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressStatsProvider.overrideWith((_) async => testStats),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProgressScreen(),
                        ),
                      )
                      .then((_) => popped = true);
                },
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(popped, isTrue);
  });

  testWidgets('shows zero stats without errors', (tester) async {
    const zeroStats = ProgressStats(
      wordsExplored: 0,
      wordsSaved: 0,
      currentStreak: 0,
      totalActiveDays: 0,
      weekActivity: [false, false, false, false, false, false, false],
    );
    await tester.pumpWidget(buildApp(stats: zeroStats));
    await tester.pumpAndSettle();

    expect(find.text('Words Mastered'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(5));
  });
}
