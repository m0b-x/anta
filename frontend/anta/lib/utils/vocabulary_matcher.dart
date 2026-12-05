/// Ranking of vocabulary terms against what the user has typed so far.
///
/// Pure and allocation-light: the editor calls this on every keystroke while a
/// suggestion session is open, over a candidate list held in memory by the
/// `Vocabularies` facade.
///
/// Folding goes through [normalizeForSearch], the app's single diacritic/case
/// table — "împins" matches "impins", "Bench" matches "bench". Terms are stored
/// and shown verbatim and only ever *matched* folded, the canonicalization
/// policy the tag roadmap sets for user-authored strings.
///
/// The result is sorted by class first, never by one blended score
/// (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.1, D5): a pill's place
/// has to be one a person can explain to themselves — a prefix is always ahead
/// of initials, initials ahead of a slip — and the list's own order decides
/// inside a class.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../services/folder_search_service.dart';

/// A word of folded text is a maximal run of these: `0-9`, `a-z` and every
/// code unit above `0x7F`. It is `FuzzyRank`'s rule, written out here because
/// the matcher no longer calls into `FuzzyRank`, whose tiers other surfaces
/// read as numbers (D19).
bool _isWordChar(int c) =>
    (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x7A) || c > 0x7F;

List<int> _wordStartsOf(String folded) {
  var count = 0;
  var inWord = false;
  for (var i = 0; i < folded.length; i++) {
    final word = _isWordChar(folded.codeUnitAt(i));
    if (word && !inWord) count++;
    inWord = word;
  }
  final starts = Int32List(count);
  count = 0;
  inWord = false;
  for (var i = 0; i < folded.length; i++) {
    final word = _isWordChar(folded.codeUnitAt(i));
    if (word && !inWord) starts[count++] = i;
    inWord = word;
  }
  return starts.asUnmodifiableView();
}

/// A search keyword of a term (`Bench Press ;; bp, flat bench`): matched like
/// the term, never shown and never inserted.
@immutable
class VocabularyKeyword {
  final String folded;

  /// Where each word of [folded] starts, recorded once so a keystroke never
  /// scans for them.
  final List<int> wordStarts;

  const VocabularyKeyword._(this.folded, this.wordStarts);

  factory VocabularyKeyword.of(String text) {
    final folded = normalizeForSearch(text);
    return VocabularyKeyword._(folded, _wordStartsOf(folded));
  }
}

/// One term, pre-folded, with everything the suggestion bar needs to render it.
///
/// Built only through [VocabularyCandidate.of], once when a facade publishes
/// its cache, so the fold and the word starts are never computed per
/// keystroke.
class VocabularyCandidate {
  final String term;
  final String foldedTerm;

  /// Where each word of [foldedTerm] starts.
  final List<int> wordStarts;

  /// Other names the term is found by; empty for most terms.
  final List<VocabularyKeyword> keywords;

  final String vocabularyId;
  final String vocabularyName;
  final int vocabularySortOrder;
  final int itemSortOrder;

  const VocabularyCandidate._({
    required this.term,
    required this.foldedTerm,
    required this.wordStarts,
    required this.keywords,
    required this.vocabularyId,
    required this.vocabularyName,
    required this.vocabularySortOrder,
    required this.itemSortOrder,
  });

  factory VocabularyCandidate.of({
    required String term,
    required String vocabularyId,
    required String vocabularyName,
    required int vocabularySortOrder,
    required int itemSortOrder,
    Iterable<String> keywords = const [],
  }) {
    final folded = normalizeForSearch(term);
    return VocabularyCandidate._(
      term: term,
      foldedTerm: folded,
      wordStarts: _wordStartsOf(folded),
      keywords: keywords.isEmpty
          ? const []
          : List.unmodifiable([
              for (final keyword in keywords) VocabularyKeyword.of(keyword),
            ]),
      vocabularyId: vocabularyId,
      vocabularyName: vocabularyName,
      vocabularySortOrder: vocabularySortOrder,
      itemSortOrder: itemSortOrder,
    );
  }
}

/// How forgiving the matcher is.
enum VocabularyMatching {
  /// Only the term's start or the starts of its words (classes 0–3).
  starts,

  /// Every class, scattered letters only when they read as an abbreviation of
  /// a word: the default.
  smart,

  /// Every class, scattered letters wherever they stand in order — the most
  /// offered, the most noise.
  loose,
}

/// The engine's options, one value the editor's settings snapshot hands over;
/// value-equal, so an unchanged snapshot changes nothing downstream.
@immutable
class VocabularyMatchOptions {
  final VocabularyMatching matching;

  /// How many pills the bar shows.
  final int limit;

  const VocabularyMatchOptions({
    this.matching = VocabularyMatching.smart,
    this.limit = VocabularyMatcher.maxResults,
  });

  @override
  bool operator ==(Object other) =>
      other is VocabularyMatchOptions &&
      other.matching == matching &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(matching, limit);
}

/// What was typed, prepared once per call: folded and trimmed ([text]), its
/// words ([tokens]) and those words joined ([compact]).
class _Query {
  final String text;
  final List<String> tokens;

  /// Indices into [tokens], longest first: the order in which tokens take
  /// words when their order is free.
  final List<int> longestFirst;
  final String compact;

  /// Scratch rows for the initials classes, sized to the one token.
  final Int32List rowA;
  final Int32List rowB;

  const _Query._(
    this.text,
    this.tokens,
    this.longestFirst,
    this.compact,
    this.rowA,
    this.rowB,
  );

  factory _Query(String query) {
    final text = normalizeForSearch(query).trim();
    final tokens = <String>[];
    var start = -1;
    for (var i = 0; i <= text.length; i++) {
      final word = i < text.length && _isWordChar(text.codeUnitAt(i));
      if (word && start < 0) {
        start = i;
      } else if (!word && start >= 0) {
        tokens.add(text.substring(start, i));
        start = -1;
      }
    }
    final longestFirst = [for (var i = 0; i < tokens.length; i++) i]
      ..sort((a, b) {
        final longer = tokens[b].length - tokens[a].length;
        return longer != 0 ? longer : a - b;
      });
    final row = tokens.length == 1 ? tokens[0].length + 1 : 0;
    return _Query._(
      text,
      tokens,
      longestFirst,
      tokens.join(),
      Int32List(row),
      Int32List(row),
    );
  }
}

class VocabularyMatcher {
  VocabularyMatcher._();

  /// How many pills the bar shows by default. Beyond this the user is better
  /// served by typing another character than by scrolling.
  static const int maxResults = 8;

  static const int _exact = 0;
  static const int _prefix = 1;
  static const int _words = 2;
  static const int _anyOrder = 3;
  static const int _initials = 4;
  static const int _looseInitials = 5;
  static const int _inside = 6;
  static const int _slip = 7;
  static const int _scattered = 8;

  /// The initials of a whole term come first: the words left after the last
  /// one an initial used cost one each, up to this.
  static const int _initialsPenaltyCap = 3;

  /// A penalty fills eight bits of the sort key.
  static const int _penaltyCap = 0xFF;

  /// Word assignments are tracked in one integer's bits; a term's words past
  /// this many take no part in the classes that assign tokens freely.
  static const int _assignableWords = 62;

  static const int _none = 1 << 30;

  /// Ranks [candidates] against [query].
  ///
  /// An empty [query] — the state right after the trigger character, or a ghost
  /// that has just been engaged — returns the head of the list unfiltered, so
  /// the bar always has something to show.
  ///
  /// [vocabularyIds] scopes the result to those lists — how an engaged
  /// `{{exercise}}` ghost narrows itself to the Exercises vocabulary, and how a
  /// `@exercises,meals:oat` trigger narrows itself to the two it names. `null`
  /// is unscoped; an empty set matches nothing, since a caller that resolved a
  /// scope to nothing must not silently search everything.
  ///
  /// [candidates] arrive in the published order — the lists' order, then the
  /// lines' — and that order breaks every tie. The scan never stops early: an
  /// exact match may stand after a full row of prefixes.
  static List<VocabularyCandidate> match(
    List<VocabularyCandidate> candidates,
    String query, {
    Set<String>? vocabularyIds,
    VocabularyMatchOptions options = const VocabularyMatchOptions(),
  }) {
    final limit = options.limit;
    if (limit <= 0 || candidates.isEmpty) return const [];
    if (vocabularyIds != null && vocabularyIds.isEmpty) return const [];

    final prepared = _Query(query);
    if (prepared.text.isEmpty) {
      final head = <VocabularyCandidate>[];
      for (final candidate in candidates) {
        if (vocabularyIds != null &&
            !vocabularyIds.contains(candidate.vocabularyId)) {
          continue;
        }
        head.add(candidate);
        if (head.length == limit) break;
      }
      return head;
    }

    final admitted = _admitted(options.matching);
    final gated = options.matching == VocabularyMatching.smart;
    final keys = Int32List(limit);
    final picks = Int32List(limit);
    var count = 0;

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (vocabularyIds != null &&
          !vocabularyIds.contains(candidate.vocabularyId)) {
        continue;
      }
      // A full buffer only takes a candidate that beats its last entry, so
      // the classes past that entry's are not worth testing.
      var maxClass = admitted;
      if (count == limit) {
        final worst = keys[limit - 1] >> 9;
        if (worst < maxClass) maxClass = worst;
      }
      final key = _keyOf(candidate, prepared, maxClass, gated);
      if (key < 0) continue;
      if (count == limit && key >= keys[limit - 1]) continue;

      var at = count < limit ? count++ : limit - 1;
      while (at > 0 && keys[at - 1] > key) {
        keys[at] = keys[at - 1];
        picks[at] = picks[at - 1];
        at--;
      }
      keys[at] = key;
      picks[at] = i;
    }

    return [for (var i = 0; i < count; i++) candidates[picks[i]]];
  }

  /// The class [candidate] takes for [query] — the better of its term's and
  /// its keywords' — or null when it is not offered under [options].
  @visibleForTesting
  static int? classOf(
    VocabularyCandidate candidate,
    String query, [
    VocabularyMatchOptions options = const VocabularyMatchOptions(),
  ]) {
    final prepared = _Query(query);
    if (prepared.text.isEmpty) return null;
    final key = _keyOf(
      candidate,
      prepared,
      _admitted(options.matching),
      options.matching == VocabularyMatching.smart,
    );
    return key < 0 ? null : key >> 9;
  }

  /// Whether [token] is within one edit — one other key, one letter too
  /// many, one missing, or two neighbours swapped (the optimal string
  /// alignment distance) — of a stretch of [text] that starts at [start],
  /// ends by [end] and is one shorter, as long or one longer than [token].
  ///
  /// One pass and no allocation: walk to the first difference, then try the
  /// four ways the rest can line up.
  @visibleForTesting
  static bool withinOneEdit(String text, int start, int end, String token) {
    final n = token.length;
    final room = end - start;
    if (room < n - 1) return false;
    final common = n < room ? n : room;
    var p = 0;
    while (p < common && text.codeUnitAt(start + p) == token.codeUnitAt(p)) {
      p++;
    }
    if (p == n) return true;
    final at = start + p;
    // Another key.
    if (n <= room && _same(token, p + 1, text, at + 1, n - p - 1)) {
      return true;
    }
    // A letter too many.
    if (_same(token, p + 1, text, at, n - p - 1)) return true;
    // A letter missing.
    if (n < room && _same(token, p, text, at + 1, n - p)) return true;
    // Two neighbours swapped.
    return p + 1 < n &&
        n <= room &&
        token.codeUnitAt(p) == text.codeUnitAt(at + 1) &&
        token.codeUnitAt(p + 1) == text.codeUnitAt(at) &&
        _same(token, p + 2, text, at + 2, n - p - 2);
  }

  static int _admitted(VocabularyMatching matching) =>
      matching == VocabularyMatching.starts ? _anyOrder : _scattered;

  /// The sort key of [candidate]: class, then a match on the term before one
  /// on a keyword, then the penalty — `class << 9 | keyword << 8 | penalty`,
  /// or -1 when no class up to [maxClass] holds.
  static int _keyOf(
    VocabularyCandidate candidate,
    _Query query,
    int maxClass,
    bool gated,
  ) {
    final term = _classify(
      candidate.foldedTerm,
      candidate.wordStarts,
      query,
      maxClass,
      gated,
    );
    var best = term < 0 ? -1 : (term >> 8) << 9 | (term & 0xFF);
    final keywords = candidate.keywords;
    if (keywords.isEmpty) return best;

    // At an equal class the term's own match comes first, so a keyword has
    // to do strictly better than the term to count.
    var ceiling = term < 0 ? maxClass : (term >> 8) - 1;
    for (var i = 0; i < keywords.length && ceiling >= 0; i++) {
      final keyword = keywords[i];
      final found = _classify(
        keyword.folded,
        keyword.wordStarts,
        query,
        ceiling,
        gated,
      );
      if (found < 0) continue;
      final key = (found >> 8) << 9 | 1 << 8 | (found & 0xFF);
      if (best < 0 || key < best) {
        best = key;
        ceiling = found >> 8;
      }
    }
    return best;
  }

  /// The best class of [text] for [query] no worse than [maxClass], packed
  /// with its penalty as `class << 8 | penalty`, or -1.
  static int _classify(
    String text,
    List<int> starts,
    _Query query,
    int maxClass,
    bool gated,
  ) {
    final q = query.text;
    // 0 — exact, 1 — prefix: the term as typed.
    if (text.startsWith(q)) {
      return text.length == q.length ? _exact << 8 : _prefix << 8;
    }
    if (maxClass < _words) return -1;

    final tokens = query.tokens;
    if (tokens.isEmpty) {
      return maxClass >= _inside && text.contains(q) ? _inside << 8 : -1;
    }

    // 2 — words: every token starts a word, in the tokens' order.
    if (_inOrder(text, starts, tokens)) return _words << 8;
    if (maxClass < _anyOrder) return -1;

    // 3 — words in any order: `pr ben` → Bench Press.
    if (tokens.length > 1 &&
        _assign(text, starts, tokens, query.longestFirst, -1, 0)) {
      return _anyOrder << 8;
    }
    if (maxClass < _initials) return -1;

    // 4 — initials from the first word on; 5 — from a later word, or
    // skipping words.
    if (tokens.length == 1 && tokens[0].length >= 2) {
      final token = tokens[0];
      final last = _initialsOf(text, starts, token, query, consecutive: true);
      if (last >= 0) {
        final penalty = math.min(starts.length - 1 - last, _initialsPenaltyCap);
        return _initials << 8 | penalty;
      }
      if (maxClass < _looseInitials) return -1;
      final cost = _initialsOf(text, starts, token, query, consecutive: false);
      if (cost >= 0) {
        return _looseInitials << 8 | math.min(cost, _penaltyCap);
      }
    }
    if (maxClass < _inside) return -1;

    // 6 — inside a word.
    if (text.contains(q)) return _inside << 8;
    if (maxClass < _slip) return -1;

    // 7 — one slip of the thumb.
    if (query.compact.length >= 4) {
      final penalty = _slipOf(text, starts, query);
      if (penalty >= 0) return _slip << 8 | penalty;
    }
    if (maxClass < _scattered) return -1;

    // 8 — scattered letters.
    final penalty = _scatteredOf(text, starts, query.compact, gated);
    return penalty < 0 ? -1 : _scattered << 8 | math.min(penalty, _penaltyCap);
  }

  /// Leftmost assignment of each token to a later word it starts.
  static bool _inOrder(String text, List<int> starts, List<String> tokens) {
    var word = 0;
    for (var t = 0; t < tokens.length; t++) {
      final token = tokens[t];
      while (word < starts.length && !text.startsWith(token, starts[word])) {
        word++;
      }
      if (word == starts.length) return false;
      word++;
    }
    return true;
  }

  /// Whether every token but [skip] starts a different word, the words in
  /// [used] already taken. Longest token first, each taking the first free
  /// word it starts: two tokens' sets of words are nested or disjoint, so
  /// this finds an assignment whenever one exists.
  static bool _assign(
    String text,
    List<int> starts,
    List<String> tokens,
    List<int> longestFirst,
    int skip,
    int used,
  ) {
    final words = math.min(starts.length, _assignableWords);
    var taken = used;
    for (final t in longestFirst) {
      if (t == skip) continue;
      final token = tokens[t];
      var word = 0;
      while (word < words &&
          ((taken >> word) & 1 != 0 || !text.startsWith(token, starts[word]))) {
        word++;
      }
      if (word == words) return false;
      taken |= 1 << word;
    }
    return true;
  }

  /// [token] cut into pieces, each a non-empty start of a word, the words in
  /// order.
  ///
  /// [consecutive]: from the first word on, no word skipped — returns the
  /// index of the last word the best cut uses (the more words used, the
  /// better), or -1. Otherwise any start and skips — returns the least first
  /// word's index plus words skipped, or -1.
  ///
  /// A cut into one piece is the words class, settled before this runs.
  static int _initialsOf(
    String text,
    List<int> starts,
    String token,
    _Query query, {
    required bool consecutive,
  }) {
    final n = token.length;
    final first = token.codeUnitAt(0);
    if (consecutive) {
      if (starts.isEmpty || text.codeUnitAt(starts[0]) != first) return -1;
    }
    var row = query.rowA;
    var next = query.rowB;
    for (var i = 0; i <= n; i++) {
      row[i] = _none;
    }
    row[0] = 0;
    var best = -1;

    for (var word = 0; word < starts.length; word++) {
      var alive = false;
      for (var i = 0; i <= n; i++) {
        // Passing a word by costs one, the start included; a finished cut
        // and, when words must follow on, every other state end here.
        next[i] = !consecutive && i < n && row[i] != _none ? row[i] + 1 : _none;
      }
      final at = starts[word];
      for (var i = 0; i < n; i++) {
        final cost = row[i];
        if (cost == _none) continue;
        for (
          var length = 1;
          i + length <= n &&
              at + length <= text.length &&
              text.codeUnitAt(at + length - 1) ==
                  token.codeUnitAt(i + length - 1);
          length++
        ) {
          final j = i + length;
          if (cost < next[j]) next[j] = cost;
          alive = true;
        }
      }
      if (next[n] != _none) {
        if (consecutive) {
          best = word;
        } else if (best < 0 || next[n] < best) {
          best = next[n];
        }
      }
      if (consecutive && !alive) break;
      final swap = row;
      row = next;
      next = swap;
    }
    return best;
  }

  /// The penalty of a slip — 0 when it is in the term's first word, else 1 —
  /// or -1.
  static int _slipOf(String text, List<int> starts, _Query query) {
    final tokens = query.tokens;
    if (tokens.length == 1) {
      final token = tokens[0];
      final first = token.codeUnitAt(0);
      for (var word = 0; word < starts.length; word++) {
        final at = starts[word];
        if (text.codeUnitAt(at) == first &&
            withinOneEdit(text, at, text.length, token)) {
          return word == 0 ? 0 : 1;
        }
      }
      return -1;
    }

    var best = -1;
    final words = math.min(starts.length, _assignableWords);
    for (var t = 0; t < tokens.length; t++) {
      final token = tokens[t];
      if (token.length < 3) continue;
      final first = token.codeUnitAt(0);
      for (var word = 0; word < words; word++) {
        final at = starts[word];
        if (text.codeUnitAt(at) != first) continue;
        var end = at + 1;
        while (end < text.length && _isWordChar(text.codeUnitAt(end))) {
          end++;
        }
        if (!withinOneEdit(text, at, end, token)) continue;
        if (!_assign(text, starts, tokens, query.longestFirst, t, 1 << word)) {
          continue;
        }
        if (word == 0) return 0;
        best = 1;
      }
    }
    return best;
  }

  /// The least `span − letters` over the places [compact]'s letters can be
  /// read in order, or -1.
  ///
  /// [gated]: three letters or more, read from a word start, the span at most
  /// `2 × letters + 2` — an abbreviation of a word (`bnch`), not letters that
  /// happen to stand in order across a term (`ben` in "Barbell Row
  /// Negative").
  static int _scatteredOf(
    String text,
    List<int> starts,
    String compact,
    bool gated,
  ) {
    final letters = compact.length;
    if (letters == 0) return -1;
    final first = compact.codeUnitAt(0);
    var best = -1;
    if (gated) {
      if (letters < 3) return -1;
      final bound = 2 * letters + 2;
      for (var word = 0; word < starts.length; word++) {
        final at = starts[word];
        if (text.codeUnitAt(at) != first) continue;
        final span = _greedySpan(text, at, compact);
        // A reading that fails from here fails from every later start.
        if (span < 0) break;
        if (span <= bound && (best < 0 || span - letters < best)) {
          best = span - letters;
        }
      }
      return best;
    }
    for (var at = 0; at < text.length; at++) {
      if (text.codeUnitAt(at) != first) continue;
      final span = _greedySpan(text, at, compact);
      if (span < 0) break;
      if (best < 0 || span - letters < best) best = span - letters;
    }
    return best;
  }

  /// How far from [start] the letters of [compact] are all read, each at
  /// its first place after the last, or -1.
  static int _greedySpan(String text, int start, String compact) {
    var read = 0;
    var i = start;
    while (i < text.length && read < compact.length) {
      if (text.codeUnitAt(i) == compact.codeUnitAt(read)) read++;
      i++;
    }
    return read < compact.length ? -1 : i - start;
  }

  static bool _same(String a, int aFrom, String b, int bFrom, int length) {
    for (var i = 0; i < length; i++) {
      if (a.codeUnitAt(aFrom + i) != b.codeUnitAt(bFrom + i)) return false;
    }
    return true;
  }
}
