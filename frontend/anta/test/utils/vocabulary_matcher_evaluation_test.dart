import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/vocabulary_learning.dart';
import 'package:anta/models/vocabulary_usage.dart';
import 'package:anta/utils/vocabulary_matcher.dart';

/// The matcher judged the way it is used: a person with a few lists reaches
/// for one term and types as little of it as a phone keyboard in the middle
/// of a set allows — its first letters, its initials, the starts of two of
/// its words, the same with a slip of the thumb.
///
/// The lists are synthetic — nobody's notes are in the tree — but shaped like
/// the ones the feature was built for: a training list of some sixty
/// exercises under section headings, full of terms that share a word
/// ("Bench Press", "Incline Bench Press", "Close-Grip Bench Press", five
/// kinds of curl), a meals list, a short list of people, and Romanian and
/// German terms that are typed without their diacritics.
///
/// Three kinds of figure:
/// - **per way of reaching** — for each [_Reach], over every term it applies
///   to: how often the term meant is the first pill, among the first three
///   (what a 360-wide phone shows without scrolling the strip), and offered
///   at all;
/// - **letters to the pill** — typing a term from its start, how many letters
///   it takes until that term is among the first three pills, and until it is
///   the first. This is the feature's whole value: a completion has to cost
///   less than the word;
/// - **the replay** — one person logging sessions, every pick taught to the
///   editor, and their next picks measured with "most used" against the same
///   person with nothing learned. The two figures above read no usage, so
///   they are the "as listed" figures and do not move with it.
///
/// The floors are what was measured rounded down to two decimals, the
/// ceilings rounded up, and a floor only moves up; so a change to the
/// ranking fails here with the new figures in the message rather than
/// passing unnoticed. To measure again after such a change, run this file
/// with `--dart-define=VOCABULARY_EVALUATION_PRINT=true`: every figure is
/// printed, the ones above their floors too.
void main() {
  final lists = _Lists.build();

  if (const bool.fromEnvironment('VOCABULARY_EVALUATION_PRINT')) {
    setUpAll(() {
      for (final seed in [7, 1, 2, 3, 5, 8, 13]) {
        _measure(lists, seed: seed).forEach((reach, figures) {
          // ignore: avoid_print
          print('seed $seed, ${reach.name}: $figures');
        });
      }
      // ignore: avoid_print
      print(_lettersToPill(lists));
      // ignore: avoid_print
      print(_noise(lists));
      // ignore: avoid_print
      print('keyword initials: ${_keywordInitials()}');
      for (final seed in [7, 1, 2, 3]) {
        // ignore: avoid_print
        print('seed $seed, ${_replay(lists, seed: seed)}');
      }
    });
  }

  test('the lists are the size the figures were measured on', () {
    expect(lists.candidates, hasLength(114));
  });

  group('per way of reaching', () {
    final measured = _measure(lists, seed: 7);

    void floors(
      _Reach reach, {
      required double first,
      required double firstThree,
      required double offered,
    }) {
      final figures = measured[reach]!;
      final reason = '${reach.name}: $figures';
      expect(figures.first, greaterThanOrEqualTo(first), reason: reason);
      expect(
        figures.firstThree,
        greaterThanOrEqualTo(firstThree),
        reason: reason,
      );
      expect(figures.offered, greaterThanOrEqualTo(offered), reason: reason);
    }

    // Measured 2026-12-05 on the ten-class matcher (the rework's §4.1 with
    // D22–D25 and the fix pass after its review, Smart, as listed); the
    // four-tier matcher before it in brackets. Each floor is the figure
    // rounded down to two decimals.

    test('the start of a later word', () {
      // Measured: first 0.576 (53 of 92), first three 0.880, offered 1.000
      // [0.587, 0.880, 1.000]. Several terms share most such words, and the
      // list's order decides among them; `brow` now goes to Barbell Row,
      // whose whole initials it is.
      floors(_Reach.laterWord, first: 0.57, firstThree: 0.88, offered: 1.00);
    });

    test('the initials of its words', () {
      // Measured: first 0.739 (68 of 92), first three 0.989, offered 1.000
      // [0.250, 0.424, 0.696]. What still misses is a prefix, which comes
      // first (`le`, `tr`, `be` → Bench Press), or two terms with the same
      // initials, where the list's order decides (`lp`: Lat Pulldown, Leg
      // Press).
      floors(_Reach.initials, first: 0.73, firstThree: 0.98, offered: 1.00);
    });

    test('the initials of its first two words, words left over', () {
      // Measured: first 0.591 (13 of 22), first three 0.773, offered 0.955.
      // Two letters are the whole initials of many shorter terms, which
      // come first (D22).
      floors(_Reach.initialsHead, first: 0.59, firstThree: 0.77, offered: 0.95);
    });

    test('the initials of its last two words', () {
      // Measured: first 0.455 (10 of 22), first three 0.864, offered 1.000.
      // Loose initials come after every reading that starts at the first
      // word.
      floors(_Reach.initialsTail, first: 0.45, firstThree: 0.86, offered: 1.00);
    });

    test('the starts of two of its words', () {
      // Measured: first 0.988 (83 of 84), first three 1.000, offered 1.000
      // [0.913, 0.957, 0.957, over 92 with the plain prefixes].
      floors(_Reach.twoWords, first: 0.98, firstThree: 1.00, offered: 1.00);
    });

    test('the same two starts the other way round', () {
      // Measured: first 0.967 (89 of 92), first three 1.000, offered 1.000
      // [nothing reached].
      floors(_Reach.swapped, first: 0.96, firstThree: 1.00, offered: 1.00);
    });

    test('its first word without the vowels', () {
      // Measured: first 0.853 (81 of 95), first three 0.989, offered 1.000
      // [0.726, 0.926, 1.000]. A skeleton is a near miss, and three are also
      // the whole initials of another term — `cls` (Client Site beside
      // Close-Grip Bench Press), `psh` (Protein Shake beside Push-up), `str`
      // (Ștefan Radu beside Stair Climber). Both readings are offered: an
      // abbreviation hides no near miss (D23), or these three would be lost.
      floors(_Reach.skeleton, first: 0.85, firstThree: 0.98, offered: 1.00);
    });

    test('a slip of the thumb in its first letters', () {
      // Measured: first 0.913 (397 of 435), first three 0.977, offered
      // 0.977 [0.241, 0.279, 0.283, over 456 with the plain prefixes].
      // What is not offered is outside a slip by design — a slip in a later
      // word cut to one or two letters (`leg rp`) — or hidden by a term the
      // slipped letters still start.
      floors(_Reach.slip, first: 0.91, firstThree: 0.97, offered: 0.97);
    });
  });

  test('letters to the pill, typing a term from its start', () {
    // Measured 2026-12-05: 1.614 letters until the term is among the first
    // three pills, 2.693 until it is the first, over 114 terms whose folded
    // form averages 11.9 letters — the same on both matchers. Each ceiling
    // is the figure rounded up to two decimals.
    final cost = _lettersToPill(lists);
    final reason = '$cost';
    expect(cost.toFirstThree, lessThanOrEqualTo(1.62), reason: reason);
    expect(cost.toFirst, lessThanOrEqualTo(2.70), reason: reason);
  });

  test('a word that is no term is offered little', () {
    // The other side of forgiving a slip: a word of the note that names
    // nothing in the lists should not fill the bar. Measured 2026-12-05 on
    // the ten-class matcher: 0.152 of 46 words offered something, one
    // pill each (six read as a slip — `knee` → Kniebeuge — and `right` as
    // inside Upright Row), 0.152 pills a word; the four-tier matcher
    // offered 0.109, 0.11 pills a word. The rework's bar is 0.20 and 0.35;
    // each ceiling here is the figure rounded up to two decimals.
    final noise = _noise(lists);
    final reason = '$noise';
    expect(noise.share, lessThanOrEqualTo(0.16), reason: reason);
    expect(noise.pills, lessThanOrEqualTo(0.16), reason: reason);
  });

  test('initials written as a keyword reach their term', () {
    // Measured 2026-12-05 with each term of two words or more given its
    // initials (`Bench Press ;; bp`): first 0.848 (78 of 92), first three
    // 1.000, offered 1.000 — against 0.739 for the same initials with no
    // keyword. A keyword typed whole is an exact match and stands before a
    // term's prefix; what is left is two terms with the same initials.
    final figures = _keywordInitials();
    final reason = 'keyword initials: $figures';
    expect(figures.first, greaterThanOrEqualTo(0.84), reason: reason);
    expect(figures.firstThree, greaterThanOrEqualTo(1.00), reason: reason);
    expect(figures.offered, greaterThanOrEqualTo(1.00), reason: reason);
  });

  test('a person\'s picks shorten the way to their next terms', () {
    // Measured 2026-12-05, seed 7: after 60 sessions of eight picks (85
    // terms learned, 65 pairs), over the next 200 picks — 2.745 letters to
    // the first pill with nothing learned, 1.495 with "most used"; the bare
    // trigger offers the next term first 0.005 → 0.285, among the first
    // three 0.100 → 0.435, on the bar 0.125 → 0.620. Each floor is the
    // figure rounded down, each ceiling rounded up.
    final replay = _replay(lists, seed: 7);
    final reason = '$replay';
    expect(replay.lettersNone, lessThanOrEqualTo(2.75), reason: reason);
    expect(replay.lettersLearned, lessThanOrEqualTo(1.50), reason: reason);
    expect(
      replay.bareLearned.first,
      greaterThanOrEqualTo(0.28),
      reason: reason,
    );
    expect(
      replay.bareLearned.firstThree,
      greaterThanOrEqualTo(0.43),
      reason: reason,
    );
    expect(
      replay.bareLearned.offered,
      greaterThanOrEqualTo(0.62),
      reason: reason,
    );
  });

  test('other people gain as much', () {
    // Measured: 0.745 to 0.970 letters fewer to the first pill over seeds 1,
    // 2 and 3, and the bare trigger's first pill the next term 0.205 to
    // 0.275 of the time.
    for (final seed in [1, 2, 3]) {
      final replay = _replay(lists, seed: seed);
      final reason = 'seed $seed, $replay';
      expect(
        replay.lettersNone - replay.lettersLearned,
        greaterThanOrEqualTo(0.74),
        reason: reason,
      );
      expect(
        replay.bareLearned.first,
        greaterThanOrEqualTo(0.20),
        reason: reason,
      );
    }
  });

  test('other seeds slip differently and hold a floor', () {
    // Measured: offered 0.965 to 0.982 over the six seeds, the plain
    // prefixes left out [0.289 to 0.305].
    for (final seed in [1, 2, 3, 5, 8, 13]) {
      final figures = _measure(lists, seed: seed)[_Reach.slip]!;
      expect(
        figures.offered,
        greaterThanOrEqualTo(0.96),
        reason: 'seed $seed: $figures',
      );
    }
  });
}

/// The ways a person reaches for a term without typing it out.
enum _Reach {
  /// The first letters of a word that is not the first: `pres` for "Bench
  /// Press". Several terms share most such words, so the list's order
  /// decides among them and the term meant is often not the first.
  laterWord,

  /// One letter per word: `bp`, `ibp`.
  initials,

  /// The initials of the first two words of a term of three words or more,
  /// words left over: `aw` for "Ab Wheel Rollout" (class 5).
  initialsHead,

  /// The initials of its last two words: `wr` for "Ab Wheel Rollout"
  /// (class 6).
  initialsTail,

  /// Three letters of the first word, a space, two of the second: `ben pr`.
  twoWords,

  /// The same two starts in the other order: `pr ben`.
  swapped,

  /// The first word with the vowels after its first letter dropped: `bnch`.
  skeleton,

  /// The first letters of the term with one slip: two letters swapped, a
  /// neighbouring key, a letter dropped or doubled.
  slip,
}

class _Figures {
  int asked = 0;
  int hitFirst = 0;
  int hitFirstThree = 0;
  int hitOffered = 0;

  double get first => asked == 0 ? 1 : hitFirst / asked;
  double get firstThree => asked == 0 ? 1 : hitFirstThree / asked;
  double get offered => asked == 0 ? 1 : hitOffered / asked;

  void record(int rank) {
    asked++;
    if (rank < 0) return;
    hitOffered++;
    if (rank < 3) hitFirstThree++;
    if (rank == 0) hitFirst++;
  }

  @override
  String toString() =>
      'first ${first.toStringAsFixed(3)} ($hitFirst of $asked), '
      'first three ${firstThree.toStringAsFixed(3)}, '
      'offered ${offered.toStringAsFixed(3)}';
}

class _Cost {
  final double toFirstThree;
  final double toFirst;
  final double length;
  final int terms;

  const _Cost(this.toFirstThree, this.toFirst, this.length, this.terms);

  @override
  String toString() =>
      '${toFirstThree.toStringAsFixed(3)} letters to the first three, '
      '${toFirst.toStringAsFixed(3)} to the first, over $terms terms of '
      '${length.toStringAsFixed(1)} letters';
}

/// Where [candidate] stands among the pills offered for [query], or -1.
int _rankOf(_Lists lists, String query, VocabularyCandidate candidate) {
  final offered = VocabularyMatcher.match(lists.candidates, query);
  for (var i = 0; i < offered.length; i++) {
    if (identical(offered[i], candidate)) return i;
  }
  return -1;
}

Map<_Reach, _Figures> _measure(_Lists lists, {required int seed}) {
  final random = Random(seed);
  final measured = {for (final reach in _Reach.values) reach: _Figures()};

  for (final candidate in lists.candidates) {
    final words = candidate.foldedTerm
        .split(_separators)
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.length >= 2) {
      final last = words.last;
      measured[_Reach.laterWord]!.record(
        _rankOf(lists, _head(last, 4), candidate),
      );
      measured[_Reach.initials]!.record(
        _rankOf(lists, [for (final word in words) word[0]].join(), candidate),
      );
      final first = _head(words[0], 3);
      final second = _head(words[1], 2);
      // A first word of three letters or less makes the two starts a plain
      // prefix (`leg pr`), which is the first letters' reach, not this one.
      final twoWords = '$first $second';
      if (!candidate.foldedTerm.startsWith(twoWords)) {
        measured[_Reach.twoWords]!.record(_rankOf(lists, twoWords, candidate));
      }
      measured[_Reach.swapped]!.record(
        _rankOf(lists, '$second $first', candidate),
      );
    }

    if (words.length >= 3) {
      measured[_Reach.initialsHead]!.record(
        _rankOf(lists, '${words[0][0]}${words[1][0]}', candidate),
      );
      final n = words.length;
      measured[_Reach.initialsTail]!.record(
        _rankOf(lists, '${words[n - 2][0]}${words[n - 1][0]}', candidate),
      );
    }

    final skeleton = _skeleton(words[0]);
    if (skeleton.length >= 3 && skeleton != words[0]) {
      measured[_Reach.skeleton]!.record(_rankOf(lists, skeleton, candidate));
    }

    // Four slips per term: each kind once, at a place the seed picks. A
    // dropped or doubled last letter can leave a plain prefix of the term
    // (`benc`), which is no slip to reach and is not counted.
    final typed = _head(candidate.foldedTerm, 6);
    if (typed.length >= 4) {
      for (final kind in _Slip.values) {
        final slipped = _slip(typed, kind, random);
        if (candidate.foldedTerm.startsWith(slipped)) continue;
        measured[_Reach.slip]!.record(_rankOf(lists, slipped, candidate));
      }
    }
  }
  return measured;
}

/// Each term of two words or more reached by its initials written as its
/// keyword.
_Figures _keywordInitials() {
  final keyed = _Lists.build(initialsAsKeywords: true);
  final figures = _Figures();
  for (final candidate in keyed.candidates) {
    if (candidate.keywords.isEmpty) continue;
    figures.record(_rankOf(keyed, candidate.keywords.single.folded, candidate));
  }
  return figures;
}

_Cost _lettersToPill(_Lists lists) {
  var toFirstThree = 0;
  var toFirst = 0;
  var length = 0;

  for (final candidate in lists.candidates) {
    final term = candidate.foldedTerm;
    length += term.length;
    // A term never offered first even when typed whole costs its length
    // and one more: the person typed it all and still had to look.
    var first = term.length + 1;
    var firstThree = term.length + 1;
    for (var typed = 1; typed <= term.length; typed++) {
      final rank = _rankOf(lists, term.substring(0, typed), candidate);
      if (rank < 0) continue;
      if (rank < 3 && typed < firstThree) firstThree = typed;
      if (rank == 0 && typed < first) first = typed;
      if (first <= typed) break;
    }
    toFirstThree += firstThree;
    toFirst += first;
  }

  final terms = lists.candidates.length;
  return _Cost(toFirstThree / terms, toFirst / terms, length / terms, terms);
}

/// The sessions the replayed person logs before the figures are taken, and
/// the terms each session logs.
const int _replaySessions = 60;
const int _replayPicksPerSession = 8;

/// The picks the figures are taken over, after the sessions.
const int _replayMeasuredPicks = 200;

/// One person and their next picks, measured with what their sessions taught
/// the editor and with nothing learned.
class _Replay {
  /// Letters typed until the term is the first pill, from the bare trigger
  /// on (zero when the bare trigger already offers it first).
  final double lettersLearned;
  final double lettersNone;

  /// Where the bare trigger offers the next term: first, among the first
  /// three, on the bar at all.
  final _Figures bareLearned;
  final _Figures bareNone;

  final int terms;
  final int pairs;

  const _Replay({
    required this.lettersLearned,
    required this.lettersNone,
    required this.bareLearned,
    required this.bareNone,
    required this.terms,
    required this.pairs,
  });

  @override
  String toString() =>
      'replay after $_replaySessions sessions of $_replayPicksPerSession '
      'picks ($terms terms learned, $pairs pairs), over the next '
      '$_replayMeasuredPicks picks:\n'
      '  nothing learned: ${lettersNone.toStringAsFixed(3)} letters to the '
      'first pill; bare trigger $bareNone\n'
      '  most used:       ${lettersLearned.toStringAsFixed(3)} letters to the '
      'first pill; bare trigger $bareLearned';
}

/// Where [candidate] stands among the pills for [query] with [usage], or -1.
int _rankWith(
  _Lists lists,
  String query,
  VocabularyCandidate candidate,
  VocabularyUsage? usage,
) {
  final offered = VocabularyMatcher.match(
    lists.candidates,
    query,
    usage: usage,
  );
  for (var i = 0; i < offered.length; i++) {
    if (identical(offered[i], candidate)) return i;
  }
  return -1;
}

/// A person who logs a few terms most days and the rest now and then — a
/// Zipf draw over the lists in an order of their own — replayed through
/// [_replaySessions] sessions, one day apart. Each pick is recorded with the
/// letters that reached it: typed from the trigger on until the term stands
/// among the first three pills, the whole term when it never does.
_Replay _replay(_Lists lists, {required int seed}) {
  final random = Random(seed);
  final candidates = lists.candidates;
  final habit = [...candidates]..shuffle(random);
  final weights = [
    for (var rank = 0; rank < habit.length; rank++) 1 / pow(rank + 1, 1.1),
  ];
  final total = weights.fold<double>(0, (sum, w) => sum + w);
  VocabularyCandidate draw() {
    var left = random.nextDouble() * total;
    for (var i = 0; i < habit.length; i++) {
      left -= weights[i];
      if (left <= 0) return habit[i];
    }
    return habit.last;
  }

  final folded = [for (final candidate in candidates) candidate.foldedTerm];
  final learning = VocabularyLearning();
  var day = DateTime.utc(2026, 1, 1);
  for (var session = 0; session < _replaySessions; session++) {
    for (var pick = 0; pick < _replayPicksPerSession; pick++) {
      // Republished after every pick, as the facade does.
      final usage = VocabularyUsage.of(folded, learning);
      final term = draw();
      final text = term.foldedTerm;
      var query = text;
      for (var typed = 0; typed <= text.length; typed++) {
        final rank = _rankWith(lists, text.substring(0, typed), term, usage);
        if (rank >= 0 && rank < 3) {
          query = text.substring(0, typed);
          break;
        }
      }
      learning.record(VocabularyMatcher.foldQuery(query), text, day);
    }
    day = day.add(const Duration(days: 1));
  }

  final usage = VocabularyUsage.of(folded, learning);
  int lettersToFirst(VocabularyCandidate term, VocabularyUsage? usage) {
    final text = term.foldedTerm;
    for (var typed = 0; typed <= text.length; typed++) {
      if (_rankWith(lists, text.substring(0, typed), term, usage) == 0) {
        return typed;
      }
    }
    return text.length + 1;
  }

  var lettersLearned = 0;
  var lettersNone = 0;
  final bareLearned = _Figures();
  final bareNone = _Figures();
  for (var i = 0; i < _replayMeasuredPicks; i++) {
    final term = draw();
    lettersLearned += lettersToFirst(term, usage);
    lettersNone += lettersToFirst(term, null);
    bareLearned.record(_rankWith(lists, '', term, usage));
    bareNone.record(_rankWith(lists, '', term, null));
  }
  return _Replay(
    lettersLearned: lettersLearned / _replayMeasuredPicks,
    lettersNone: lettersNone / _replayMeasuredPicks,
    bareLearned: bareLearned,
    bareNone: bareNone,
    terms: learning.terms.length,
    pairs: learning.picks.length,
  );
}

class _Noise {
  /// The share of [_strangers] that are offered at least one pill.
  final double share;

  /// The pills offered per stranger, on average.
  final double pills;

  const _Noise(this.share, this.pills);

  @override
  String toString() =>
      '${share.toStringAsFixed(3)} of ${_strangers.length} words offered '
      'something, ${pills.toStringAsFixed(3)} pills a word';
}

_Noise _noise(_Lists lists) {
  var offered = 0;
  var pills = 0;
  for (final word in _strangers) {
    final count = VocabularyMatcher.match(lists.candidates, word).length;
    if (count > 0) offered++;
    pills += count;
  }
  return _Noise(offered / _strangers.length, pills / _strangers.length);
}

/// Words a training note holds that start no word of any term in [_lists],
/// in the three languages, written as a phone types them.
const List<String> _strangers = [
  'today',
  'felt',
  'great',
  'tired',
  'minutes',
  'after',
  'work',
  'heavy',
  'light',
  'again',
  'tomorrow',
  'morning',
  'evening',
  'week',
  'better',
  'slow',
  'fast',
  'pain',
  'left',
  'right',
  'knee',
  'sleep',
  'water',
  'notes',
  'easy',
  'hard',
  'long',
  'short',
  'warm',
  'cold',
  'weight',
  'heute',
  'morgen',
  'mude',
  'schwer',
  'woche',
  'langsam',
  'schnell',
  'azi',
  'obosit',
  'bine',
  'greu',
  'durere',
  'somn',
  'incet',
  'repede',
];

final RegExp _separators = RegExp(r'[\s\-]+');

String _initialsOf(String folded) => [
  for (final word in folded.split(_separators))
    if (word.isNotEmpty) word[0],
].join();

String _head(String text, int length) =>
    text.length <= length ? text : text.substring(0, length);

String _skeleton(String word) {
  final buffer = StringBuffer(word[0]);
  for (var i = 1; i < word.length; i++) {
    if (!'aeiou'.contains(word[i])) buffer.write(word[i]);
  }
  return buffer.toString();
}

enum _Slip { swapped, neighbour, dropped, doubled }

/// Keys beside each letter on a QWERTY phone keyboard, the same row only: a
/// thumb lands left or right of its key far more often than above it.
const Map<String, String> _neighbours = {
  'q': 'w',
  'w': 'qe',
  'e': 'wr',
  'r': 'et',
  't': 'ry',
  'y': 'tu',
  'u': 'yi',
  'i': 'uo',
  'o': 'ip',
  'p': 'o',
  'a': 's',
  's': 'ad',
  'd': 'sf',
  'f': 'dg',
  'g': 'fh',
  'h': 'gj',
  'j': 'hk',
  'k': 'jl',
  'l': 'k',
  'z': 'x',
  'x': 'zc',
  'c': 'xv',
  'v': 'cb',
  'b': 'vn',
  'n': 'bm',
  'm': 'n',
};

/// [typed] with one slip of [kind], never on its first letter: the first
/// key of a word is the one a person looks at.
String _slip(String typed, _Slip kind, Random random) {
  final letters = <int>[
    for (var i = 1; i < typed.length; i++)
      if (_neighbours.containsKey(typed[i])) i,
  ];
  if (letters.isEmpty) return typed;
  final at = letters[random.nextInt(letters.length)];

  switch (kind) {
    case _Slip.swapped:
      // With the letter before it; a pair of the same letter swaps to
      // itself, so the pair after is tried instead.
      for (final i in [at, ...letters]) {
        if (typed[i] != typed[i - 1] && typed[i - 1] != ' ') {
          return typed.substring(0, i - 1) +
              typed[i] +
              typed[i - 1] +
              typed.substring(i + 1);
        }
      }
      return typed;
    case _Slip.neighbour:
      final beside = _neighbours[typed[at]]!;
      return typed.substring(0, at) +
          beside[random.nextInt(beside.length)] +
          typed.substring(at + 1);
    case _Slip.dropped:
      return typed.substring(0, at) + typed.substring(at + 1);
    case _Slip.doubled:
      return typed.substring(0, at) + typed[at] + typed.substring(at);
  }
}

/// A person's lists as the facade publishes them: every term folded once,
/// in the order of the lists and of the lines inside each.
class _Lists {
  final List<VocabularyCandidate> candidates;

  const _Lists(this.candidates);

  /// [initialsAsKeywords]: each term of two words or more carries its
  /// initials as a keyword, as `Bench Press ;; bp` would.
  static _Lists build({bool initialsAsKeywords = false}) {
    final candidates = <VocabularyCandidate>[];
    for (final (listIndex, list) in _lists.indexed) {
      for (final (itemIndex, term) in list.terms.indexed) {
        final initials = _initialsOf(VocabularyMatcher.foldQuery(term));
        candidates.add(
          VocabularyCandidate.of(
            term: term,
            vocabularyId: 'list-$listIndex',
            vocabularyName: list.name,
            vocabularySortOrder: listIndex,
            itemSortOrder: itemIndex,
            keywords: initialsAsKeywords && initials.length >= 2
                ? [initials]
                : const [],
          ),
        );
      }
    }
    return _Lists(List.unmodifiable(candidates));
  }
}

typedef _List = ({String name, List<String> terms});

const List<_List> _lists = [
  (
    name: 'Exercises',
    terms: [
      // Chest
      'Bench Press',
      'Incline Bench Press',
      'Decline Bench Press',
      'Dumbbell Fly',
      'Cable Crossover',
      'Push-up',
      'Chest Dip',
      // Back
      'Deadlift',
      'Pull-up',
      'Chin-up',
      'Barbell Row',
      'Dumbbell Row',
      'Lat Pulldown',
      'Seated Cable Row',
      'Face Pull',
      'Back Extension',
      // Legs
      'Squat',
      'Front Squat',
      'Goblet Squat',
      'Bulgarian Split Squat',
      'Leg Press',
      'Leg Extension',
      'Leg Curl',
      'Romanian Deadlift',
      'Hip Thrust',
      'Walking Lunge',
      'Calf Raise',
      // Shoulders
      'Overhead Press',
      'Arnold Press',
      'Lateral Raise',
      'Rear Delt Fly',
      'Upright Row',
      'Shrug',
      // Arms
      'Barbell Curl',
      'Hammer Curl',
      'Preacher Curl',
      'Triceps Pushdown',
      'Skull Crusher',
      'Close-Grip Bench Press',
      'Dips',
      // Core
      'Plank',
      'Hanging Leg Raise',
      'Cable Crunch',
      'Russian Twist',
      'Ab Wheel Rollout',
      // Cardio
      'Treadmill Run',
      'Rowing Machine',
      'Assault Bike',
      'Jump Rope',
      'Stair Climber',
      // As a Romanian and a German speaker would list them.
      'Împins la piept',
      'Genuflexiuni',
      'Îndreptări',
      'Tracțiuni la bară',
      'Fandări',
      'Ramat cu haltera',
      'Kniebeuge',
      'Kreuzheben',
      'Klimmzüge',
      'Bankdrücken',
      'Überzüge',
      'Rudern am Kabel',
    ],
  ),
  (
    name: 'Meals',
    terms: [
      'Oatmeal',
      'Greek Yogurt',
      'Scrambled Eggs',
      'Chicken Breast',
      'Chicken Salad',
      'Rice and Beans',
      'Protein Shake',
      'Protein Bar',
      'Tuna Salad',
      'Peanut Butter Toast',
      'Avocado Toast',
      'Cottage Cheese',
      'Banana',
      'Salmon and Rice',
      'Pasta Bolognese',
      'Beef Stir Fry',
      'Lentil Soup',
      'Omelette',
      'Trail Mix',
      'Black Coffee',
      'Ciorbă de pui',
      'Mămăligă cu brânză',
      'Sarmale',
      'Salată de vinete',
      'Papanași',
      'Rührei',
      'Käsebrot',
      'Müsli mit Joghurt',
      'Hähnchen mit Reis',
      'Quark',
    ],
  ),
  (
    name: 'People',
    terms: [
      'Andrei Popescu',
      'Maria Ionescu',
      'Bogdan Stan',
      'Ana Dumitru',
      'Ștefan Radu',
      'Ioana Marin',
      'Paul Becker',
      'Petra Schmidt',
      'Stefan Müller',
      'Jürgen Kraus',
      'Sarah Brown',
      'Sam Parker',
    ],
  ),
  (
    name: 'Places',
    terms: [
      'Main Gym',
      'Home Gym',
      'Hotel Gym',
      'Park Run Loop',
      'Swimming Pool',
      'Climbing Hall',
      'Office',
      'Client Site',
      'Parcul Herăstrău',
      'Sala Polivalentă',
    ],
  ),
];
