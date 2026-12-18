import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import 'phonics_pattern.dart';

/// Loads dictionary entries matching a given [PhonicsPattern].
final patternWordsProvider = FutureProvider.autoDispose
    .family<List<WordEntry>, PhonicsPattern>((ref, pattern) async {
  final repo = await ref.watch(wordsRepositoryProvider.future);
  return repo.getWordsByPattern(pattern.whereClause);
});
