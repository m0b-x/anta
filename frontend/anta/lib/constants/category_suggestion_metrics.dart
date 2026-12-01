/// The category suggester's numbers (`docs/calendar-events-feature.md`,
/// the 2026-12-01 addendum). Plain Dart values only: the model in
/// `lib/utils/category_suggester.dart` and its service read this file, and
/// neither carries a literal of its own. Every value here was set against
/// the replay in `test/utils/category_suggester_evaluation_test.dart` —
/// change one and that suite says what it cost.
abstract final class CategorySuggestionMetrics {
  /// What one newer use of a word leaves of every older one: a word's
  /// memory is its last `1 / (1 - recency)` uses, about seven here. Driven
  /// by uses rather than by time, so a habit that changed is followed
  /// within eight events while a word typed once a year is not forgotten in
  /// between. Higher follows a changed habit later (ten events at 0.9 in
  /// the replay's test); lower lets one stray filing weigh more against a
  /// steady habit.
  static const double recency = 0.85;

  /// How many uses of a word the prior is worth against what that word has
  /// shown: two consistent uses reach the threshold, one never does.
  static const double priorStrength = 1;

  /// The share of a word's filings its first category has to hold before
  /// the word has a say beside a more decisive one: a word with no majority
  /// — a friend's name, filed under four categories — decides nothing.
  static const double decisiveFloor = 0.5;

  /// The events a category's own name stands for: a title that holds the
  /// name is suggested from the first day, and a handful of filings
  /// elsewhere after the category came into use silence it.
  static const double nameStrength = 8;

  /// What is left of a word's earlier filings once a category takes that
  /// word for its name. Titles written before the category existed could
  /// not have chosen it, so they must not outvote it.
  static const double nameBirthFade = 0.25;

  /// The share the winner has to hold before it is shown. Below it the
  /// model stays silent: a wrong chip costs more attention than none.
  static const double minConfidence = 0.6;

  /// The weight a category needs on one of the title's words before a
  /// suggestion counts as backed: more than a single filing can give, so
  /// two events — or the category's name — stand behind every chip.
  static const double minSupport = 1.5;

  /// The weight the same title, filed before, needs for a suggestion to
  /// count as backed: one repeat of an exact title is enough.
  static const double minTitleSupport = 0.5;

  /// Added to every category's count before the shares are taken, so a
  /// category without events still has one.
  static const double priorSmoothing = 1;

  /// The shortest stretch two words must share from their start before one
  /// may stand in for the other ("reminders" for "reminder", "birthd" for
  /// "birthday"): under four letters, unrelated words share a start.
  static const int minSharedPrefix = 4;

  /// The shortest the longer of two such words may be, for a shared start
  /// and for a slip alike: "plan" is not "plane", and the shorter two words
  /// are, the likelier one letter's difference is another word.
  static const int minStandInLength = 6;

  /// The weight a known word needs before a word one slip away is read as
  /// it: a category's name, or a word of about six recent uses. Longer
  /// words too have neighbours that are words of their own ("shipping" and
  /// "shopping", "planting" and "planning"), and only against a word the
  /// person keeps typing is the typo the likelier reading. Such a neighbour
  /// still borrows that word's category the first time it is typed — once,
  /// since from then on the model knows it; the evaluation suite counts
  /// what that costs.
  static const double minSlipWeight = 4;

  /// The share of the longer word the shared start has to cover.
  static const double minSharedShare = 0.6;

  /// The letters a mistyped word must still share with the word it was
  /// meant to be, from its start or from its end, for the search to reach
  /// it. One slip in a word of [minStandInLength] letters or more leaves
  /// at least this many intact on one side — but for two letters swapped
  /// in the very middle of a six-letter word, which is not found.
  static const int minSlipAnchor = 3;

  /// Neighbours read on each side of where an unknown word would stand,
  /// among the sorted words and again among their endings: the stretch
  /// shared can only shrink away from that place, so the best stand-in is
  /// among the nearest, and the cap is what bounds a read on a vocabulary
  /// where hundreds of words start alike.
  static const int standInWindow = 24;

  /// The most recent events a model learns from. Older uses of a word have
  /// faded to nothing by then, and the cap is what keeps the build bounded
  /// on a calendar of any size.
  static const int maxTrainingEvents = 5000;

  /// The most events a model is built from on the UI isolate. A build costs
  /// about ten microseconds an event on a desktop and a few times that on a
  /// phone, so past this it would cost a frame and leaves for an isolate of
  /// its own; under it, starting one would take longer than the build.
  static const int inlineBuildEvents = 300;

  /// How long the title rests before the suggestion is read again, so the
  /// chip does not change under every keystroke of a word.
  static const Duration typingPause = Duration(milliseconds: 160);
}
