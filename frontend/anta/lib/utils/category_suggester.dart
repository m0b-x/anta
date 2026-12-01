import 'dart:math' as math;

import '../constants/category_suggestion_metrics.dart';
import '../constants/title_stop_words.dart';
import '../services/folder_search_service.dart' show searchTokens;

/// A category the model may suggest, with every name a title may call it
/// by — its stored name, and for a built-in its label in each language the
/// app speaks. A category passed with no names is still learned from the
/// person's own filings; it only starts without an example.
typedef SuggestibleCategory = ({String id, List<String> names});

/// The category a title most likely belongs to, and the share of the vote
/// it holds.
class CategorySuggestion {
  final String categoryId;

  /// Between [CategorySuggestionMetrics.minConfidence] and 1.
  final double confidence;

  const CategorySuggestion({
    required this.categoryId,
    required this.confidence,
  });
}

/// Learns which category a title belongs to from the person's own events,
/// oldest first, and hands out the finished [CategorySuggester].
///
/// The model is a naive Bayes classifier over the title's words with four
/// departures, each for a failure the plain form has on a personal
/// calendar:
///
/// - **A word remembers its last uses, not all of them.** Each new use
///   scales the word's earlier filings by
///   [CategorySuggestionMetrics.recency], so a changed habit is followed
///   within a few events and the weight a word can carry is bounded — which
///   is what keeps a name's head start and the prior's pull meaningful on a
///   calendar of any size.
/// - **A category's name is an example before any event is.** A title that
///   holds the name is suggested from the first day
///   ([CategorySuggestionMetrics.nameStrength]). The name takes effect where
///   the category came to be in the replay — its creation time when the
///   caller knows it, its first event otherwise — and fades what the word
///   was filed under before: those titles could not have chosen it. What
///   is filed elsewhere after that wears the name down like any habit.
/// - **A word the model never saw says nothing.** Its share is shrunk all
///   the way to the prior, so a person's name in a title moves no category;
///   Laplace smoothing would let every unknown word favour the categories
///   with the fewest events.
/// - **Within one title a word speaks as far as its filings agree.** A
///   friend's name filed under four categories would vote four ways against
///   the one word that says what the event is; [CategorySuggester.suggest]
///   weighs each word against the title's most decisive one.
///
/// Learn in one go, or in slices with a yield between them — the model is
/// only read once [build] has returned.
class CategorySuggesterBuilder {
  final List<String> _ids = [];
  final Map<String, int> _slotOf = {};
  final List<int> _counts = [];
  final List<bool> _born = [];
  final List<List<String>> _nameKeys = [];

  /// Every category that answers to a name, by the word it is counted as.
  final Map<String, List<int>> _answering = {};

  /// The categories whose creation time is known and has not come yet in
  /// the replay, oldest first, and how far into them the replay is.
  final List<int> _awaited = [];
  final List<DateTime?> _since = [];
  int _arrived = 0;

  final Map<String, _Filings> _words = {};
  final Map<String, _Filings> _titles = {};
  final _Lexicon _lexicon = _Lexicon();
  bool _built = false;

  /// [categories] are all that may ever be suggested; an id listed twice
  /// counts once.
  ///
  /// [since] says when a category came to be, by id. With it, a category's
  /// name counts from that moment in the replay — so what was filed
  /// elsewhere afterwards, while the category was there to choose, wears
  /// the name down even if nothing was ever filed under it. A category
  /// missing from it counts from its first event, or from the end of the
  /// replay when it has none: the earliest it is known to have existed.
  CategorySuggesterBuilder(
    Iterable<SuggestibleCategory> categories, {
    Map<String, DateTime> since = const {},
  }) {
    for (final category in categories) {
      if (_slotOf.containsKey(category.id)) continue;
      final slot = _ids.length;
      _slotOf[category.id] = slot;
      _ids.add(category.id);
      _counts.add(0);
      _born.add(false);
      _since.add(since[category.id]);
      if (_since[slot] != null) _awaited.add(slot);
      final keys = <String>[];
      for (final name in category.names) {
        final key = _lexicon.addName(searchTokens(name));
        if (key == null || keys.contains(key)) continue;
        keys.add(key);
        (_answering[key] ??= []).add(slot);
      }
      _nameKeys.add(keys);
    }
    _awaited.sort((a, b) {
      final order = _since[a]!.compareTo(_since[b]!);
      return order != 0 ? order : a.compareTo(b);
    });
  }

  /// Takes one event of the person's own. Call oldest first: the order is
  /// what "recent" means to the model. An event in a category that is not
  /// suggestible teaches nothing — it was no choice among these.
  ///
  /// [at] is when the event was filed; it is what lets a category whose
  /// creation time is known start counting between two events.
  void learn(String title, String categoryId, {DateTime? at}) {
    if (_built) throw StateError('a built model is never taught again');
    if (at != null) _bearUntil(at);
    final slot = _slotOf[categoryId];
    if (slot == null) return;
    // An event filed under it proves it existed, whatever its record says.
    if (!_born[slot]) _bear(slot);
    _counts[slot]++;
    final tokens = searchTokens(title);
    if (tokens.isEmpty) return;
    for (final word in _lexicon.wordsOf(tokens)) {
      (_words[word] ??= _Filings()).observe(slot);
    }
    (_titles[tokens.join(' ')] ??= _Filings()).observe(slot);
  }

  /// Brings in every category created at or before [at].
  void _bearUntil(DateTime at) {
    while (_arrived < _awaited.length) {
      final slot = _awaited[_arrived];
      if (_since[slot]!.isAfter(at)) return;
      _arrived++;
      if (!_born[slot]) _bear(slot);
    }
  }

  /// The category exists from here on: its names start counting, over
  /// whatever their words were filed under until now — but for the filings
  /// of a category that answers to the same name, which were choices of
  /// that name and not against this one. Two categories of one name then
  /// stand level until the person's filings tell them apart.
  void _bear(int slot) {
    _born[slot] = true;
    for (final key in _nameKeys[slot]) {
      (_words[key] ??= _Filings()).takeName(slot, sparing: _answering[key]!);
    }
  }

  /// The finished model. The builder is spent: the model reads its tables.
  CategorySuggester build() {
    if (_built) throw StateError('a builder hands out one model');
    _built = true;
    // A category that has not come to be by now — created after the newest
    // event, or of no known age and with nothing filed under it — is the
    // newest thing the model knows: nothing learned was a choice against it.
    for (var slot = 0; slot < _ids.length; slot++) {
      if (!_born[slot]) _bear(slot);
    }
    var total = 0;
    for (final count in _counts) {
      total += count;
    }
    const smoothing = CategorySuggestionMetrics.priorSmoothing;
    final denominator = total + smoothing * _ids.length;
    final priors = [
      for (final count in _counts) (count + smoothing) / denominator,
    ];
    final vocabulary = [
      for (final word in _words.keys)
        if (word.length >= CategorySuggestionMetrics.minSharedPrefix &&
            !word.contains(' '))
          word,
    ]..sort();
    // The same words read from their last letter, so the word a slip near
    // the start was meant to be is found by its ending. Copies, because a
    // list of strings sorts natively and a comparator would be called
    // thirteen times a word; the shortest a slip may come from is one
    // letter under the shortest it may be taken for.
    final endings = [
      for (final word in vocabulary)
        if (word.length >= CategorySuggestionMetrics.minStandInLength - 1)
          _backwards(word),
    ]..sort();
    return CategorySuggester._(
      ids: _ids,
      priors: priors,
      words: _words,
      titles: _titles,
      lexicon: _lexicon,
      vocabulary: vocabulary,
      endings: endings,
    );
  }
}

/// Answers which category a title most likely belongs to, or nothing when
/// the title does not say. Immutable once built. A read costs by the words
/// of the title and by the categories those words were filed under — never
/// by how many events were learned, nor by how many categories there are.
class CategorySuggester {
  final List<String> _ids;
  final List<double> _priors;
  final Map<String, _Filings> _words;
  final Map<String, _Filings> _titles;
  final _Lexicon _lexicon;

  /// The single words the model knows, sorted, so a word it does not know
  /// finds the ones that start as it does by a binary search.
  final List<String> _vocabulary;

  /// [_vocabulary]'s longer words spelled backwards and sorted, for the
  /// ones that end as it does.
  final List<String> _endings;

  CategorySuggester._({
    required List<String> ids,
    required List<double> priors,
    required Map<String, _Filings> words,
    required Map<String, _Filings> titles,
    required _Lexicon lexicon,
    required List<String> vocabulary,
    required List<String> endings,
  }) : _ids = ids,
       _priors = priors,
       _words = words,
       _titles = titles,
       _lexicon = lexicon,
       _vocabulary = vocabulary,
       _endings = endings;

  /// A model that knows no category and suggests nothing.
  static final CategorySuggester empty = CategorySuggesterBuilder(
    const [],
  ).build();

  /// The category [title] most likely belongs to, or null when no category
  /// holds [CategorySuggestionMetrics.minConfidence] of the vote or the
  /// winner has too little behind it: its own name in the title, the same
  /// title filed under it before, or a word seen under it more than once.
  ///
  /// Each word multiplies a category's prior odds by
  /// `1 + filings / (priorStrength × prior)`, raised to how much of a say
  /// the word has beside the title's most decisive one; a category the
  /// title's words were never filed under keeps its prior, so all of those
  /// are summed as one remainder and only the categories with evidence are
  /// walked.
  CategorySuggestion? suggest(String title) {
    if (_ids.isEmpty) return null;
    final tokens = searchTokens(title);
    if (tokens.isEmpty) return null;

    final evidence = <_Filings>[];
    final weights = <double>[];
    void admit(_Filings filings, double weight) {
      // One table votes once, however many of the title's words lead to
      // it ("reminder" beside "reminders").
      for (var i = 0; i < evidence.length; i++) {
        if (identical(evidence[i], filings)) {
          if (weight > weights[i]) weights[i] = weight;
          return;
        }
      }
      evidence.add(filings);
      weights.add(weight);
    }

    for (final word in _lexicon.wordsOf(tokens)) {
      final known = _words[word];
      if (known != null) {
        admit(known, 1);
      } else {
        _admitStandIn(word, admit);
      }
    }
    // A name of several words whose last one is still being typed, or was
    // mistyped, on the terms a single word gets from its stand-in.
    _lexicon.unfinishedNames(tokens, (name, expected) {
      final filings = _words[name];
      if (filings == null) return;
      final typed = tokens.last;
      final fit = _fit(
        typed,
        expected,
        _sharedStart(typed, expected),
        slips: _takesSlips(filings),
      );
      if (fit > 0) admit(filings, fit);
    });
    final wordSources = evidence.length;
    final sameTitle = _titles[tokens.join(' ')];
    if (sameTitle != null) {
      evidence.add(sameTitle);
      weights.add(1);
    }
    if (evidence.isEmpty) return null;

    const strength = CategorySuggestionMetrics.priorStrength;
    // What share of its filings each word's first category holds, and the
    // most any word of this title reaches. A word speaks as far as it comes
    // to the title's most decisive one; the same title, filed before,
    // always speaks.
    final say = List<double>.filled(evidence.length, 1);
    var mostAgreed = 0.0;
    for (var i = 0; i < wordSources; i++) {
      final filings = evidence[i];
      var top = 0.0;
      for (final filed in filings.weights) {
        if (filed > top) top = filed;
      }
      final scale = weights[i];
      say[i] = scale * top / (scale * filings.total + strength);
      if (say[i] > mostAgreed) mostAgreed = say[i];
    }
    const floor = CategorySuggestionMetrics.decisiveFloor;
    for (var i = 0; i < wordSources; i++) {
      // With no decisive word in the title, every word speaks in full and
      // the threshold judges what they add up to.
      say[i] = mostAgreed > floor
          ? ((say[i] - floor) / (mostAgreed - floor)).clamp(0.0, 1.0)
          : 1;
    }

    final logOdds = <int, double>{};
    for (var i = 0; i < evidence.length; i++) {
      if (say[i] == 0) continue;
      final filings = evidence[i];
      for (var j = 0; j < filings.slots.length; j++) {
        final slot = filings.slots[j];
        final gain = math.log(
          1 + weights[i] * filings.weights[j] / (strength * _priors[slot]),
        );
        logOdds[slot] = (logOdds[slot] ?? 0) + say[i] * gain;
      }
    }

    // No order settles a tie: two categories level at the top hold half
    // the vote each at most, which is under the threshold.
    var best = -1;
    var bestScore = double.negativeInfinity;
    var seenPrior = 0.0;
    final scores = <double>[];
    logOdds.forEach((slot, odds) {
      final score = math.log(_priors[slot]) + odds;
      scores.add(score);
      seenPrior += _priors[slot];
      if (score > bestScore) {
        best = slot;
        bestScore = score;
      }
    });
    if (best < 0) return null;
    // Relative to the winner, so no product of odds is ever formed.
    var total = math.max(0.0, 1 - seenPrior) * math.exp(-bestScore);
    for (final score in scores) {
      total += math.exp(score - bestScore);
    }
    final confidence = 1 / total;
    if (confidence < CategorySuggestionMetrics.minConfidence) return null;

    var backed =
        sameTitle != null &&
        sameTitle.of(best) >= CategorySuggestionMetrics.minTitleSupport;
    // Asked of the filings as they stand: how well a stand-in fits its
    // word is already in the confidence, and is no measure of how many
    // events are behind it.
    for (var i = 0; i < wordSources && !backed; i++) {
      backed =
          say[i] > 0 &&
          evidence[i].of(best) >= CategorySuggestionMetrics.minSupport;
    }
    if (!backed) return null;
    return CategorySuggestion(categoryId: _ids[best], confidence: confidence);
  }

  /// Lets the known word nearest to [word] speak for it, at a discount: a
  /// plural or an inflected form ("reminders", "dentistul"), a word still
  /// being typed ("birthd"), or one with a slip in it ("biryhday").
  ///
  /// Whatever [word] was meant to be starts or ends as it does, and in a
  /// sorted list the words sharing the longest start stand next to where
  /// [word] would — so two short walks, one through the words and one
  /// through their endings, reach every candidate without reading the
  /// vocabulary.
  void _admitStandIn(
    String word,
    void Function(_Filings filings, double weight) admit,
  ) {
    if (word.length < CategorySuggestionMetrics.minSharedPrefix ||
        word.contains(' ')) {
      return;
    }
    _Filings? nearest;
    var nearestFit = 0.0;
    void consider(String known, int sharedStart) {
      final filings = _words[known];
      if (filings == null) return;
      final fit = _fit(word, known, sharedStart, slips: _takesSlips(filings));
      if (fit == 0) return;
      final held = nearest;
      if (held == null ||
          fit > nearestFit ||
          (fit == nearestFit && filings.total > held.total)) {
        nearest = filings;
        nearestFit = fit;
      }
    }

    _eachNeighbour(_vocabulary, word, consider);
    if (word.length >= CategorySuggestionMetrics.minStandInLength - 1) {
      final first = word.codeUnitAt(0);
      _eachNeighbour(_endings, _backwards(word), (ending, _) {
        // Only a slip is looked for here, and a slip keeps the length
        // within a letter and — as people mistype — the first letter.
        if ((ending.length - word.length).abs() > 1) return;
        if (ending.codeUnitAt(ending.length - 1) != first) return;
        final known = _backwards(ending);
        consider(known, _sharedStart(word, known));
      });
    }
    final standIn = nearest;
    if (standIn != null) admit(standIn, nearestFit);
  }

  /// Visits the entries of [sorted] around where [word] would stand, on
  /// both sides, for as long as they share its start: the shared start can
  /// only shrink away from that place.
  static void _eachNeighbour(
    List<String> sorted,
    String word,
    void Function(String entry, int sharedStart) visit,
  ) {
    var low = 0;
    var high = sorted.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (sorted[mid].compareTo(word) < 0) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    const anchor = CategorySuggestionMetrics.minSlipAnchor;
    const window = CategorySuggestionMetrics.standInWindow;
    for (var i = low; i < sorted.length && i < low + window; i++) {
      final shared = _sharedStart(word, sorted[i]);
      if (shared < anchor) break;
      visit(sorted[i], shared);
    }
    for (var i = low - 1; i >= 0 && i >= low - window; i--) {
      final shared = _sharedStart(word, sorted[i]);
      if (shared < anchor) break;
      visit(sorted[i], shared);
    }
  }

  /// Whether a word one slip away may be read as this one: only a word the
  /// person keeps using, or a category's name, is likelier mistyped than
  /// another word altogether ("shipping" beside a "shopping" typed twice is
  /// a new word; beside one typed every week it is still a guess, and the
  /// evaluation suite counts what that guess costs).
  static bool _takesSlips(_Filings filings) =>
      filings.total >= CategorySuggestionMetrics.minSlipWeight;

  /// How much of [known]'s weight [typed] may borrow, 0 for none: the
  /// square of the share of the longer word the two have in common — its
  /// shared start, or, where [slips] are taken, all but one letter when
  /// they are one slip apart. A word three quarters typed carries a little
  /// over half the weight, a plural nearly all of it, and under
  /// [CategorySuggestionMetrics.minSharedShare] nothing.
  static double _fit(
    String typed,
    String known,
    int sharedStart, {
    required bool slips,
  }) {
    final longer = math.max(typed.length, known.length);
    if (longer < CategorySuggestionMetrics.minStandInLength) return 0;
    var share = sharedStart >= CategorySuggestionMetrics.minSharedPrefix
        ? sharedStart / longer
        : 0.0;
    final slipShare = (longer - 1) / longer;
    if (slips &&
        share < slipShare &&
        sharedStart >= 1 &&
        _oneSlipApart(typed, known, sharedStart)) {
      share = slipShare;
    }
    if (share < CategorySuggestionMetrics.minSharedShare) return 0;
    return share * share;
  }

  /// Whether one letter replaced, dropped, added or swapped with its
  /// neighbour turns [a] into [b], given they agree for [sharedStart]
  /// letters and no further.
  static bool _oneSlipApart(String a, String b, int sharedStart) {
    if (a.length == b.length) {
      if (sharedStart >= a.length) return false;
      if (_sameFrom(a, sharedStart + 1, b, sharedStart + 1)) return true;
      return sharedStart + 1 < a.length &&
          a.codeUnitAt(sharedStart) == b.codeUnitAt(sharedStart + 1) &&
          a.codeUnitAt(sharedStart + 1) == b.codeUnitAt(sharedStart) &&
          _sameFrom(a, sharedStart + 2, b, sharedStart + 2);
    }
    if ((a.length - b.length).abs() != 1) return false;
    final shorter = a.length < b.length ? a : b;
    final longer = a.length < b.length ? b : a;
    return _sameFrom(shorter, sharedStart, longer, sharedStart + 1);
  }

  static bool _sameFrom(String a, int fromA, String b, int fromB) {
    if (a.length - fromA != b.length - fromB) return false;
    for (var i = fromA, j = fromB; i < a.length; i++, j++) {
      if (a.codeUnitAt(i) != b.codeUnitAt(j)) return false;
    }
    return true;
  }

  static int _sharedStart(String a, String b) {
    final length = math.min(a.length, b.length);
    var i = 0;
    while (i < length && a.codeUnitAt(i) == b.codeUnitAt(i)) {
      i++;
    }
    return i;
  }
}

/// [word] from its last code unit to its first — a sort key and nothing
/// else, turned back the same way before it is read.
String _backwards(String word) => String.fromCharCodes(word.codeUnits.reversed);

/// Where a word, a name or a whole title was filed: a weight per category,
/// the newest filings weighing most.
class _Filings {
  final List<int> slots = [];
  final List<double> weights = [];
  double total = 0;

  void observe(int slot) {
    _scale(CategorySuggestionMetrics.recency);
    _add(slot, 1);
  }

  /// The category in [slot] takes this word for its name from here on.
  /// What the word was filed under before fades, except under the
  /// categories in [sparing] — the ones that answer to it too.
  void takeName(int slot, {required List<int> sparing}) {
    total = 0;
    for (var i = 0; i < weights.length; i++) {
      if (!sparing.contains(slots[i])) {
        weights[i] *= CategorySuggestionMetrics.nameBirthFade;
      }
      total += weights[i];
    }
    _add(slot, CategorySuggestionMetrics.nameStrength);
  }

  double of(int slot) {
    final index = slots.indexOf(slot);
    return index < 0 ? 0 : weights[index];
  }

  void _scale(double factor) {
    for (var i = 0; i < weights.length; i++) {
      weights[i] *= factor;
    }
    total *= factor;
  }

  void _add(int slot, double weight) {
    final index = slots.indexOf(slot);
    if (index < 0) {
      slots.add(slot);
      weights.add(weight);
    } else {
      weights[index] += weight;
    }
    total += weight;
  }
}

/// A category name of more than one token, and the word it is counted as.
class _Phrase {
  final List<String> tokens;
  final String key;

  _Phrase(this.tokens) : key = tokens.join(' ');
}

/// Turns a title's tokens into the words the model counts: a category's
/// name read as one word wherever it stands whole, then every other token
/// that says something.
class _Lexicon {
  /// The names of more than one token, by their first, longest first — so
  /// "zi de nastere" is taken before a shorter name starting with "zi".
  final Map<String, List<_Phrase>> _phrases = {};

  /// One-token names: counted even where they would be dropped as a
  /// function word or a number, because here they name a category.
  final Set<String> _names = {};

  int _longestPhrase = 0;

  /// Registers a category name and returns the word it is counted as, or
  /// null for a name that folds to no token.
  String? addName(List<String> tokens) {
    if (tokens.isEmpty) return null;
    if (tokens.length == 1) {
      _names.add(tokens.first);
      return tokens.first;
    }
    final phrase = _Phrase(tokens);
    final phrases = _phrases[tokens.first] ??= [];
    if (!phrases.any((known) => known.key == phrase.key)) {
      phrases
        ..add(phrase)
        ..sort((a, b) => b.tokens.length.compareTo(a.tokens.length));
      if (tokens.length > _longestPhrase) _longestPhrase = tokens.length;
    }
    return phrase.key;
  }

  /// The distinct words of [tokens], in the order they first appear.
  List<String> wordsOf(List<String> tokens) {
    final words = <String>[];
    void add(String word) {
      if (!words.contains(word)) words.add(word);
    }

    var i = 0;
    while (i < tokens.length) {
      final token = tokens[i];
      final phrase = _phraseAt(tokens, i);
      if (phrase != null) {
        add(phrase.key);
        i += phrase.tokens.length;
        continue;
      }
      if (_names.contains(token) || _saysSomething(token)) add(token);
      i++;
    }
    return words;
  }

  /// The names of several words [tokens] ends in but for their last word:
  /// every word before it in place, the title's last token something else.
  /// [visit] gets the name and the word the last token would have to be.
  void unfinishedNames(
    List<String> tokens,
    void Function(String name, String expected) visit,
  ) {
    final last = tokens.length - 1;
    for (var start = last - 1; start >= 0; start--) {
      final length = tokens.length - start;
      if (length > _longestPhrase) break;
      final phrases = _phrases[tokens[start]];
      if (phrases == null) continue;
      for (final phrase in phrases) {
        if (phrase.tokens.length != length) continue;
        var matches = phrase.tokens[length - 1] != tokens[last];
        for (var i = 1; i < length - 1 && matches; i++) {
          matches = tokens[start + i] == phrase.tokens[i];
        }
        if (matches) visit(phrase.key, phrase.tokens[length - 1]);
      }
    }
  }

  _Phrase? _phraseAt(List<String> tokens, int start) {
    final phrases = _phrases[tokens[start]];
    if (phrases == null) return null;
    for (final phrase in phrases) {
      final length = phrase.tokens.length;
      if (start + length > tokens.length) continue;
      var matches = true;
      for (var i = 1; i < length && matches; i++) {
        matches = tokens[start + i] == phrase.tokens[i];
      }
      if (matches) return phrase;
    }
    return null;
  }

  /// A date, a time or a count is in every kind of title, and a function
  /// word in every sentence.
  static bool _saysSomething(String token) {
    if (kTitleStopWords.contains(token)) return false;
    for (var i = 0; i < token.length; i++) {
      final unit = token.codeUnitAt(i);
      if (unit < 0x30 || unit > 0x39) return true;
    }
    return false;
  }
}
