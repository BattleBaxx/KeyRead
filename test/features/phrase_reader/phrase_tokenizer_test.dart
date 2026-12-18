import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/features/phrase_reader/phrase_tokenizer.dart';

void main() {
  String joinTokens(List<PhraseToken> tokens) =>
      tokens.map((t) => t.raw).join();

  group('tokenizePhrase', () {
    test('returns empty list for empty string', () {
      final tokens = tokenizePhrase('');
      expect(tokens, isEmpty);
      expect(joinTokens(tokens), '');
    });

    test('tokenizes simple sentence and preserves exact round-trip', () {
      const input = 'Please check the receipt at the pharmacy on Wednesday.';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(
        tokens.where((t) => t.isWord).map((t) => t.lookupWord).toList(),
        [
          'please',
          'check',
          'the',
          'receipt',
          'at',
          'the',
          'pharmacy',
          'on',
          'wednesday',
        ],
      );
      expect(tokens.last, const PhraseToken(raw: '.'));
      expect(tokens.last.isWord, isFalse);
    });

    test('handles straight apostrophe contractions', () {
      const input = "I don't think we're ready.";
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(
        tokens.where((t) => t.isWord).map((t) => t.lookupWord).toList(),
        ['i', "don't", 'think', "we're", 'ready'],
      );
    });

    test('normalizes curly apostrophes in lookupWord while preserving raw', () {
      const input = 'Don’t stop — it’s working!';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      final words = tokens.where((t) => t.isWord).toList();
      expect(words.map((t) => t.raw).toList(), ['Don’t', 'stop', 'it’s', 'working']);
      expect(
        words.map((t) => t.lookupWord).toList(),
        ["don't", 'stop', "it's", 'working'],
      );
    });

    test('handles hyphenated words as single tokens', () {
      const input = 'A self-made well-known writer.';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(
        tokens.where((t) => t.isWord).map((t) => t.lookupWord).toList(),
        ['a', 'self-made', 'well-known', 'writer'],
      );
    });

    test('keeps leading/trailing punctuation and digits as non-word tokens', () {
      const input = '...2026: "Wait—what?" (42)!!!';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(
        tokens.where((t) => t.isWord).map((t) => t.lookupWord).toList(),
        ['wait', 'what'],
      );
      expect(
        tokens.where((t) => !t.isWord).map((t) => t.raw).toList(),
        ['...2026: "', '—', '?" (42)!!!'],
      );
    });

    test('preserves newlines and multiple spaces', () {
      const input = 'Line one.\n\n  Line   two!\r\nThree';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(
        tokens.where((t) => t.isWord).map((t) => t.lookupWord).toList(),
        ['line', 'one', 'line', 'two', 'three'],
      );
    });

    test('handles input with no words at all', () {
      const input = '12345 !@# \n --';
      final tokens = tokenizePhrase(input);

      expect(joinTokens(tokens), input);
      expect(tokens, hasLength(1));
      expect(tokens.first.isWord, isFalse);
      expect(tokens.first.lookupWord, isNull);
    });

    test('supports equality and toString on PhraseToken', () {
      const a = PhraseToken(raw: 'Hello', lookupWord: 'hello');
      const b = PhraseToken(raw: 'Hello', lookupWord: 'hello');
      const c = PhraseToken(raw: ',');

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.toString(), contains('hello'));
      expect(c.toString(), contains(','));
    });
  });
}
