import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';

/// Loads groups of heteronyms (same spelling, different pronunciations).
final heteronymGroupsProvider =
    FutureProvider.autoDispose<List<List<WordEntry>>>((ref) async {
  final repo = await ref.watch(wordsRepositoryProvider.future);
  return repo.getHeteronymGroups();
});

/// Loads groups of homophones (different spellings, same pronunciation).
final homophoneGroupsProvider =
    FutureProvider.autoDispose<List<List<WordEntry>>>((ref) async {
  final repo = await ref.watch(wordsRepositoryProvider.future);
  return repo.getHomophoneGroups();
});
