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

  group('bounds', () {
    test('current throws StateError when session is complete', () {
      final session = PracticeSession([_makeEntry('solo')]);
      session.advance(true);
      expect(session.isComplete, isTrue);
      expect(
        () => session.current,
        throwsA(isA<StateError>()),
      );
    });

    test('current throws StateError when constructed with empty word list', () {
      final session = PracticeSession([]);
      expect(
        () => session.current,
        throwsA(isA<StateError>()),
      );
    });
  });
}
