import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

/// What the editor has learned from the terms a person picks: a decayed use
/// per term, and the term picked last for each run of letters typed
/// (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.4).
///
/// Every string is already folded (`normalizeForSearch`); this class never
/// folds, so the matcher's candidates and the learning cannot disagree about
/// what one term is.
///
/// A term's use is kept as one number `K`: the day, as a real number since
/// the epoch, on which its decayed use would fall to one. Use decays by
/// halves every [halfLifeDays], so the use on any day `T` is `2^((K − T)/h)`
/// and two terms compare by `K` alone on every day — the ranking never
/// recomputes anything while the person types.
class VocabularyLearning {
  /// Thirty days: a pick a season old weighs an eighth of one made today, so
  /// a changed habit is followed within weeks, and a term picked once is not
  /// forgotten by the next session.
  static const double halfLifeDays = 30;

  /// More terms than a person's lists usually hold, so eviction only ever
  /// takes terms long out of use; and a value small enough to write whole
  /// on every pick.
  static const int maxTerms = 500;

  /// The remembered picks: enough for every abbreviation a person uses, few
  /// enough that one stale pair costs nothing.
  static const int maxPicks = 300;

  /// How far ahead of a pick's day picking can put a `K`: fifteen half-lives,
  /// a decayed count of 32,768, which picking alone reaches only with some
  /// 750 picks of one term a day, every day. A `K` further ahead was stamped
  /// by a clock that was wrong ([record]). Ten half-lives would not do: 24
  /// picks of one term a day, kept up for two months, reach it — a trainer
  /// logging for clients.
  static const double maxLeadDays = halfLifeDays * 15;

  /// The value's format; any other reads as nothing learned.
  static const int version = 1;

  final Map<String, double> _terms;

  /// Folded query → folded term, the most recent last.
  final LinkedHashMap<String, String> _picks;

  VocabularyLearning()
    : _terms = <String, double>{},
      _picks = LinkedHashMap<String, String>();

  bool get isEmpty => _terms.isEmpty && _picks.isEmpty;

  /// Every learned term with its `K`.
  Map<String, double> get terms => UnmodifiableMapView(_terms);

  /// Every remembered pick, the oldest first.
  Map<String, String> get picks => UnmodifiableMapView(_picks);

  /// `K` of [foldedTerm], null when it was never picked.
  double? keyOf(String foldedTerm) => _terms[foldedTerm];

  /// The term picked last for exactly [foldedQuery].
  String? pickFor(String foldedQuery) => _picks[foldedQuery];

  /// [time] as a real number of days since the epoch: the unit of `K`.
  static double dayOf(DateTime time) =>
      time.millisecondsSinceEpoch / Duration.millisecondsPerDay;

  /// One pick of [foldedTerm] reached by [foldedQuery] at [now].
  ///
  /// An empty query (the bare trigger, a placeholder that names a list)
  /// counts the term and remembers no pair: no letters were typed to mean it.
  ///
  /// The day is never below 1: the usage view reads 0 as "never picked", so
  /// a pick dated at or before the epoch — a clock reset to 1970 — would rank
  /// under the terms never picked.
  void record(String foldedQuery, String foldedTerm, DateTime now) {
    if (foldedTerm.isEmpty) return;
    final day = math.max<double>(dayOf(now), 1);
    _healWrongClock(day);
    final previous = _terms[foldedTerm];
    _terms[foldedTerm] = previous == null ? day : _accumulate(previous, day);
    if (previous == null && _terms.length > maxTerms) {
      _evictLowest(except: foldedTerm);
    }
    if (foldedQuery.isEmpty) return;
    _remember(foldedQuery, foldedTerm);
  }

  /// One pick under a clock years ahead gives its term a `K` no honest use
  /// could pass, heading its class for years with "Forget" the only way out.
  /// The pick's own day judges it, against the population: terms more than
  /// [maxLeadDays] ahead of [day] are a wrong clock's artifacts while they
  /// are fewer than half of the learned terms, and each is read as picked
  /// once, on [day]. When half or more are that far ahead it is today's
  /// clock that is behind — a phone that booted in 2000 — and clamping to it
  /// would flatten every honest `K`: nothing is touched.
  void _healWrongClock(double day) {
    final limit = day + maxLeadDays;
    final ahead = [
      for (final entry in _terms.entries)
        if (entry.value > limit) entry.key,
    ];
    if (ahead.isEmpty || ahead.length * 2 >= _terms.length) return;
    for (final term in ahead) {
      _terms[term] = day;
    }
  }

  /// `K' = t + h · log2(2^((K − t)/h) + 1)`, written from the larger of the
  /// two so a `K` far from [day] neither overflows nor loses the smaller one.
  static double _accumulate(double key, double day) {
    final high = math.max(key, day);
    final gap = (key - day).abs() / halfLifeDays;
    return high + halfLifeDays * math.log(1 + math.pow(2, -gap)) / math.ln2;
  }

  /// The term just picked is never the one evicted: a person whose 500
  /// terms are all in heavy use could otherwise never teach a new one.
  void _evictLowest({required String except}) {
    String? lowest;
    var lowestKey = double.infinity;
    _terms.forEach((term, key) {
      if (term != except && key < lowestKey) {
        lowest = term;
        lowestKey = key;
      }
    });
    if (lowest != null) _terms.remove(lowest);
  }

  /// Replaces any pair for [foldedQuery] and moves it last.
  void _remember(String foldedQuery, String foldedTerm) {
    _picks.remove(foldedQuery);
    _picks[foldedQuery] = foldedTerm;
    if (_picks.length > maxPicks) _picks.remove(_picks.keys.first);
  }

  /// `{"v":1,"terms":{term: K, …},"picks":[[query, term], …]}`.
  String encode() => jsonEncode({
    'v': version,
    'terms': _terms,
    'picks': [
      for (final pick in _picks.entries) [pick.key, pick.value],
    ],
  });

  /// Anything that does not read — not JSON, another version, the wrong
  /// shape — reads as nothing learned; inside a readable value a bad term or
  /// a bad pair costs only itself. The caps hold over a decoded value too.
  /// A `K` not above 0 is a bad term: the usage view keeps 0 for "never
  /// picked", and a picked term must not rank under those.
  static VocabularyLearning decode(String? raw) {
    final learning = VocabularyLearning();
    if (raw == null || raw.isEmpty) return learning;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return learning;
    }
    if (decoded is! Map || decoded['v'] != version) return learning;
    final terms = decoded['terms'];
    if (terms is Map) {
      final read = <MapEntry<String, double>>[];
      terms.forEach((term, key) {
        if (term is String && term.isNotEmpty && key is num) {
          final value = key.toDouble();
          if (value.isFinite && value > 0) read.add(MapEntry(term, value));
        }
      });
      if (read.length > maxTerms) {
        read.sort((a, b) => b.value.compareTo(a.value));
        read.length = maxTerms;
      }
      learning._terms.addEntries(read);
    }
    final picks = decoded['picks'];
    if (picks is List) {
      for (final pick in picks) {
        if (pick case [
          String query,
          String term,
        ] when query.isNotEmpty && term.isNotEmpty) {
          learning._remember(query, term);
        }
      }
    }
    return learning;
  }
}
