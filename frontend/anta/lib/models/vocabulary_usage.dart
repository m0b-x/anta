import 'package:flutter/foundation.dart';

import 'vocabulary_learning.dart';

/// What the matcher reads of [VocabularyLearning], laid out for one publish
/// of the candidates: a `K` per candidate in the published order, and the
/// remembered picks.
///
/// Built when the candidates or the learning change, never while typing, so
/// a keystroke reads one array slot per candidate and allocates nothing for
/// it. A view built for another publish has another length, and the matcher
/// reads it as nothing learned rather than lay one list's use over another.
@immutable
class VocabularyUsage {
  /// `K` of each candidate, aligned with the published candidates; 0 for a
  /// term never picked, which sorts below every real `K` (a day since the
  /// epoch).
  final Float64List keys;

  final Map<String, String> _picks;

  /// Whether any candidate was picked or any pick is remembered.
  final bool isEmpty;

  VocabularyUsage({
    required Float64List keys,
    Map<String, String> picks = const {},
  }) : keys = keys.asUnmodifiableView(),
       _picks = Map.unmodifiable(picks),
       isEmpty = picks.isEmpty && !keys.any((key) => key != 0);

  /// [learning] aligned with [foldedTerms], the candidates' folded terms in
  /// their published order.
  factory VocabularyUsage.of(
    List<String> foldedTerms,
    VocabularyLearning learning,
  ) {
    final keys = Float64List(foldedTerms.length);
    for (var i = 0; i < foldedTerms.length; i++) {
      keys[i] = learning.keyOf(foldedTerms[i]) ?? 0;
    }
    return VocabularyUsage(keys: keys, picks: learning.picks);
  }

  /// The folded term picked last for exactly [foldedQuery].
  String? pickFor(String foldedQuery) => _picks[foldedQuery];
}
