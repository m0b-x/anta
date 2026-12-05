import 'package:flutter/foundation.dart';

import '../constants/settings_keys.dart';

/// How forgiving the matcher is.
enum VocabularyMatching {
  /// Every token typed starts the term or one of its words; nothing is read
  /// as an abbreviation or a slip.
  starts,

  /// Every class, scattered letters only when they read as an abbreviation of
  /// a word, and a near miss — a slip, scattered letters — only when nothing
  /// starts with what was typed: the default (D23).
  smart,

  /// Every class, scattered letters wherever they stand in order, the near
  /// misses always listed last — the most offered, the most noise.
  loose,
}

/// What decides between suggestions the match itself leaves equal.
///
/// Picks are recorded under either order, so switching to [mostUsed] has
/// something to show from the first keystroke (record §4.4).
enum VocabularyOrder {
  /// The lists' own order: nothing learned is read.
  listed('listed'),

  /// The terms picked most, decayed by age, first among equals; the bare
  /// trigger offers them; the term picked last for the letters typed leads.
  mostUsed('most_used');

  const VocabularyOrder(this.storedName);

  /// The value `SettingsKeys.vocabularyOrder` holds: snake case, as the
  /// record names it, so it is not the enum's [name].
  final String storedName;
}

/// The engine's options, one value the editor's settings snapshot hands over;
/// value-equal, so an unchanged snapshot changes nothing downstream.
@immutable
class VocabularyMatchOptions {
  final VocabularyMatching matching;

  /// How many pills the bar shows.
  final int limit;

  final VocabularyOrder order;

  /// The pill counts a person can choose (D20): what a 360-wide strip shows
  /// without scrolling, up to a strip worth scrolling.
  static const List<int> limitChoices = [4, 6, 8, 12];

  const VocabularyMatchOptions({
    this.matching = VocabularyMatching.smart,
    this.limit = SettingsKeys.defaultVocabularyMaxSuggestions,
    this.order = VocabularyOrder.mostUsed,
  });

  @override
  bool operator ==(Object other) =>
      other is VocabularyMatchOptions &&
      other.matching == matching &&
      other.limit == limit &&
      other.order == order;

  @override
  int get hashCode => Object.hash(matching, limit, order);
}
