import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/models/phonics_chunk.dart';
import 'package:keyread/data/models/word_entry.dart';
import 'package:keyread/features/listen_spell/listen_spell_session.dart';

WordEntry _makeEntry(
  String word, {
  int id = 1,
  List<PhonicsChunk> chunks = const [],
}) =>
    WordEntry(
      id: id,
      word: word,
      heteronymLabel: null,
      fullIpa: word,
      simpleMeaning: 'meaning of $word',
      meaningIpa: word,
      chunks: chunks,
    );

void main() {
  final receipt = _makeEntry(
    'receipt',
    id: 1,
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
        tip: 'The p is silent.',
      ),
    ],
  );
  final island = _makeEntry(
    'island',
    id: 2,
    chunks: const [
      PhonicsChunk(
        id: 3,
        entryId: 2,
        chunkOrder: 0,
        written: 'is',
        display: 'i[s]',
        ipa: 'aɪ',
        isTricky: true,
        tip: 'S is silent.',
      ),
      PhonicsChunk(
        id: 4,
        entryId: 2,
        chunkOrder: 1,
        written: 'land',
        display: 'land',
        ipa: 'lənd',
        isTricky: false,
      ),
    ],
  );

  group('ListenSpellSession', () {
    test('initial state exposes first word and 1-based cardNumber', () {
      final session = ListenSpellSession([receipt, island]);

      expect(session.current.word, 'receipt');
      expect(session.cardNumber, 1);
      expect(session.totalCards, 2);
      expect(session.isComplete, isFalse);
      expect(session.hasSubmittedCurrent, isFalse);
      expect(session.lastAnswerCorrect, isNull);
      expect(session.results, isEmpty);
      expect(session.correctCount, 0);
    });

    test('submitAnswer normalizes whitespace and case without advancing', () {
      final session = ListenSpellSession([receipt, island]);

      final isCorrect = session.submitAnswer('  ReCeIpT  ');

      expect(isCorrect, isTrue);
      expect(session.current.word, 'receipt');
      expect(session.cardNumber, 1);
      expect(session.hasSubmittedCurrent, isTrue);
      expect(session.lastAnswerCorrect, isTrue);
      expect(session.results, [true]);
      expect(session.correctCount, 1);
    });

    test('submitAnswer records false when spelling does not match', () {
      final session = ListenSpellSession([receipt, island]);

      final isCorrect = session.submitAnswer('reciept');

      expect(isCorrect, isFalse);
      expect(session.hasSubmittedCurrent, isTrue);
      expect(session.lastAnswerCorrect, isFalse);
      expect(session.results, [false]);
      expect(session.correctCount, 0);
    });

    test('duplicate submitAnswer returns previous result without re-recording',
        () {
      final session = ListenSpellSession([receipt, island]);

      expect(session.submitAnswer('wrong'), isFalse);
      expect(session.submitAnswer('receipt'), isFalse);
      expect(session.results, [false]);
      expect(session.correctCount, 0);
    });

    test('next is a no-op before current card is submitted', () {
      final session = ListenSpellSession([receipt, island]);

      session.next();

      expect(session.current.word, 'receipt');
      expect(session.cardNumber, 1);
      expect(session.results, isEmpty);
    });

    test('next advances card and resets submission state', () {
      final session = ListenSpellSession([receipt, island]);

      session.submitAnswer('receipt');
      session.next();

      expect(session.current.word, 'island');
      expect(session.cardNumber, 2);
      expect(session.hasSubmittedCurrent, isFalse);
      expect(session.lastAnswerCorrect, isNull);
      expect(session.results, [true]);
      expect(session.isComplete, isFalse);
    });

    test('completes session after last card is submitted and advanced', () {
      final session = ListenSpellSession([receipt, island]);

      session.submitAnswer('receipt');
      session.next();
      session.submitAnswer('iland');
      session.next();

      expect(session.isComplete, isTrue);
      expect(session.correctCount, 1);
      expect(session.results, [true, false]);

      // Extra next() after complete is a no-op.
      session.next();
      expect(session.isComplete, isTrue);
      expect(session.results, [true, false]);
    });

    test('results list is unmodifiable', () {
      final session = ListenSpellSession([receipt]);
      session.submitAnswer('receipt');

      expect(() => session.results.add(false), throwsUnsupportedError);
    });

    test('hintForCurrent masks letters, shows chunk count, and includes first tricky tip',
        () {
      final session = ListenSpellSession([receipt]);

      expect(
        session.hintForCurrent(),
        'r _ _ _ _ _ _ • 2 parts • The p is silent.',
      );
    });

    test('hintForCurrent handles single chunk and missing tricky tip', () {
      final singleChunk = _makeEntry(
        'cat',
        chunks: const [
          PhonicsChunk(
            id: 10,
            entryId: 1,
            chunkOrder: 0,
            written: 'cat',
            display: 'cat',
            ipa: 'kæt',
            isTricky: false,
          ),
        ],
      );
      final session = ListenSpellSession([singleChunk]);

      expect(session.hintForCurrent(), 'c _ _ • 1 part');
    });

    test('hintForCurrent handles word without chunks and preserves spaces/hyphens',
        () {
      final hyphenated = _makeEntry('well-known');
      final session = ListenSpellSession([hyphenated]);

      expect(session.hintForCurrent(), 'w _ _ _ - _ _ _ _ _');
    });
  });

  group('bounds', () {
    test('empty session throws StateError on current, submitAnswer, and hintForCurrent',
        () {
      final session = ListenSpellSession(const []);

      expect(session.isComplete, isTrue);
      expect(session.totalCards, 0);
      expect(() => session.current, throwsStateError);
      expect(() => session.submitAnswer('test'), throwsStateError);
      expect(() => session.hintForCurrent(), throwsStateError);
    });

    test('completed session throws StateError on current, submitAnswer, and hintForCurrent',
        () {
      final session = ListenSpellSession([receipt]);
      session.submitAnswer('receipt');
      session.next();

      expect(session.isComplete, isTrue);
      expect(() => session.current, throwsStateError);
      expect(() => session.submitAnswer('receipt'), throwsStateError);
      expect(() => session.hintForCurrent(), throwsStateError);
    });
  });
}
