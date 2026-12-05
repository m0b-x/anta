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
/// of initials, initials ahead of a slip — and, past what was learned of the
/// person's picks when the order is "most used" (§4.4), the list's own order
/// decides inside a class.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../constants/settings_keys.dart';
import '../models/vocabulary_match_options.dart';
import '../models/vocabulary_usage.dart';
import '../services/folder_search_service.dart';

// The options live with the models, where the settings snapshot reads them
// without the engine; every caller of the matcher still finds them here.
export '../models/vocabulary_match_options.dart';

/// A word of folded text is a maximal run of these: `0-9`, `a-z` and every
/// code unit above `0x7F` but the no-break space and the general-punctuation
/// block (U+2000–U+206F). Those are the typographic twins of a space, a
/// hyphen or a quote — what a pasted term or a phone keyboard writes — and
/// [normalizeForSearch] leaves them as they are, so here they separate words
/// as their plain twins do (D29). `FuzzyRank`'s own rule, from which this
/// one started, is not this one and is not changed for it (D19).
bool _isWordChar(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    (c >= 0x61 && c <= 0x7A) ||
    (c > 0x7F && c != 0xA0 && (c < 0x2000 || c > 0x206F));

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

/// One bit for the first letter of each word of [folded], the letters
/// folded into 32 buckets (`c & 31`, `a`–`z` each its own). Every class past
/// the prefix but the inside one and Loose's scattered letters needs a word
/// that starts
/// with a given letter, and one test of this mask refuses a text that has
/// none before any class reads it — most of the texts a keystroke meets. A
/// bucket two characters share only lets a text through to the full test.
int _startLettersOf(String folded, List<int> starts) {
  var mask = 0;
  for (final at in starts) {
    mask |= 1 << (folded.codeUnitAt(at) & 31);
  }
  return mask;
}

/// Whether [mask] may hold a word that starts with [c].
bool _mayStart(int mask, int c) => mask & (1 << (c & 31)) != 0;

/// A search keyword of a term (`Bench Press ;; bp, flat bench`): matched like
/// the term, never shown and never inserted.
@immutable
class VocabularyKeyword {
  final String folded;

  /// Where each word of [folded] starts, recorded once so a keystroke never
  /// scans for them.
  final List<int> wordStarts;

  final int _startLetters;

  const VocabularyKeyword._(this.folded, this.wordStarts, this._startLetters);

  factory VocabularyKeyword.of(String text) {
    final folded = normalizeForSearch(text);
    final starts = _wordStartsOf(folded);
    return VocabularyKeyword._(folded, starts, _startLettersOf(folded, starts));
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

  /// The section the term stands in, a key unique across one publish of the
  /// facade; [noSection] before a list's first heading.
  final int sectionKey;

  /// That section's label; empty with no section.
  final String sectionLabel;

  /// The term's list is offered only when a scope names it or this section.
  final bool byNameOnly;

  final int _startLetters;

  /// [sectionKey] of a term above every heading of its list.
  static const int noSection = -1;

  const VocabularyCandidate._({
    required this.term,
    required this.foldedTerm,
    required this.wordStarts,
    required this.keywords,
    required this.vocabularyId,
    required this.vocabularyName,
    required this.vocabularySortOrder,
    required this.itemSortOrder,
    required this.sectionKey,
    required this.sectionLabel,
    required this.byNameOnly,
    required int startLetters,
  }) : _startLetters = startLetters;

  factory VocabularyCandidate.of({
    required String term,
    required String vocabularyId,
    required String vocabularyName,
    required int vocabularySortOrder,
    required int itemSortOrder,
    Iterable<String> keywords = const [],
    int sectionKey = noSection,
    String sectionLabel = '',
    bool byNameOnly = false,
  }) {
    final folded = normalizeForSearch(term);
    final starts = _wordStartsOf(folded);
    return VocabularyCandidate._(
      term: term,
      foldedTerm: folded,
      wordStarts: starts,
      startLetters: _startLettersOf(folded, starts),
      keywords: keywords.isEmpty
          ? const []
          : List.unmodifiable([
              for (final keyword in keywords) VocabularyKeyword.of(keyword),
            ]),
      vocabularyId: vocabularyId,
      vocabularyName: vocabularyName,
      vocabularySortOrder: vocabularySortOrder,
      itemSortOrder: itemSortOrder,
      sectionKey: sectionKey,
      sectionLabel: sectionLabel,
      byNameOnly: byNameOnly,
    );
  }
}

/// What a scoped session is confined to: whole lists by id, and sections by
/// their [VocabularyCandidate.sectionKey] (D11).
///
/// A scope is also the only way a list offered only by name is offered: it
/// holds such a list's terms when it names the list or their section, and
/// no query outside a scope reaches them (D14).
@immutable
class VocabularyScope {
  final Set<String> listIds;
  final Set<int> sectionKeys;

  const VocabularyScope({this.listIds = const {}, this.sectionKeys = const {}});

  /// A scope that names nothing, which matches nothing: a caller that
  /// resolved its scope to nothing decides upstream, where the raw run is
  /// still at hand, rather than searching everything.
  bool get isEmpty => listIds.isEmpty && sectionKeys.isEmpty;

  bool contains(VocabularyCandidate candidate) =>
      listIds.contains(candidate.vocabularyId) ||
      (candidate.sectionKey != VocabularyCandidate.noSection &&
          sectionKeys.contains(candidate.sectionKey));

  @override
  bool operator ==(Object other) =>
      other is VocabularyScope &&
      setEquals(other.listIds, listIds) &&
      setEquals(other.sectionKeys, sectionKeys);

  // Unordered, as the sets compare.
  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(listIds),
    Object.hashAllUnordered(sectionKeys),
  );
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

  /// The tokens' first letters as [_startLettersOf] buckets them: a text
  /// whose words start with fewer cannot hold every token at a word start.
  final int firstLetters;

  /// Scratch rows for the initials classes, sized to the one token.
  final Int32List rowA;
  final Int32List rowB;

  const _Query._(
    this.text,
    this.tokens,
    this.longestFirst,
    this.compact,
    this.firstLetters,
    this.rowA,
    this.rowB,
  );

  factory _Query(String query) {
    final text = VocabularyMatcher.foldQuery(query);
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
    var firstLetters = 0;
    for (final token in tokens) {
      firstLetters |= 1 << (token.codeUnitAt(0) & 31);
    }
    final row = tokens.length == 1 ? tokens[0].length + 1 : 0;
    return _Query._(
      text,
      tokens,
      longestFirst,
      tokens.join(),
      firstLetters,
      Int32List(row),
      Int32List(row),
    );
  }
}

class VocabularyMatcher {
  VocabularyMatcher._();

  /// How many pills the bar shows by default. Beyond this the user is better
  /// served by typing another character than by scrolling.
  static const int maxResults = SettingsKeys.defaultVocabularyMaxSuggestions;

  static const int _exact = 0;
  static const int _prefix = 1;
  static const int _wholeInitials = 2;
  static const int _words = 3;
  static const int _anyOrder = 4;
  static const int _initials = 5;
  static const int _looseInitials = 6;
  static const int _inside = 7;
  static const int _slip = 8;
  static const int _scattered = 9;

  /// The last class a query can reach by starting the term or its words.
  static const int _lastStart = _anyOrder;

  /// Whether [matchClass] starts with what was typed — the whole term, its
  /// start, or the starts of its words. In Smart one such match hides the
  /// near misses, a slip and scattered letters (D23). The initials of a whole
  /// term sit among these classes and hide nothing: they read what was typed
  /// as an abbreviation, and `psh` is Protein Shake's initials and Push-up
  /// without its vowels alike.
  static bool _startsAsTyped(int matchClass) =>
      matchClass <= _lastStart && matchClass != _wholeInitials;

  /// Whether a candidate whose class is whole initials also starts with
  /// what was typed: a word of its term, or a keyword's whole, start or word
  /// start (`dodo` → "Do Dodo"). Its class names only the better reading,
  /// and the other still hides the near misses. Asked only while nothing in
  /// Smart has started, so the scan pays it at most until something does.
  static bool _startsAWord(VocabularyCandidate candidate, _Query query) {
    final tokens = query.tokens;
    if (_inOrder(candidate.foldedTerm, candidate.wordStarts, tokens)) {
      return true;
    }
    for (final keyword in candidate.keywords) {
      if (_startsAt(keyword.folded, 0, query.text) ||
          _inOrder(keyword.folded, keyword.wordStarts, tokens)) {
        return true;
      }
    }
    return false;
  }

  /// The initials of a whole term come first: the words left after the last
  /// one an initial used cost one each, up to this.
  static const int _initialsPenaltyCap = 3;

  /// A penalty fills eight bits of the sort key.
  static const int _penaltyCap = 0xFF;

  /// Word assignments are tracked in one integer's bits; a term's words past
  /// this many take no part in the classes that assign tokens freely.
  static const int _assignableWords = 62;

  /// The most tokens a query can hold and still be read as a slip with
  /// several tokens.
  static const int _slipTokens = 4;

  static const int _none = 1 << 30;

  /// [query] as the matcher reads it: folded, then trimmed. An empty result
  /// is no query.
  static String foldQuery(String query) => normalizeForSearch(query).trim();

  /// Whether [unit], a code unit of text as written, belongs to a word by
  /// this matcher's rule — read before the fold, which among the units the
  /// rule tells apart only lower-cases the ASCII capitals. The editor finds
  /// the word it completes with it, so that word is the one matched here.
  static bool isWordUnit(int unit) =>
      _isWordChar(unit >= 0x41 && unit <= 0x5A ? unit | 0x20 : unit);

  /// Ranks [candidates] against [query].
  ///
  /// An empty [query] — the state right after the trigger character, or a ghost
  /// that has just been engaged — returns the head of the list unfiltered, so
  /// the bar always has something to show.
  ///
  /// [scope] confines the result to the lists and sections it names — how an
  /// engaged `{{exercise}}` ghost narrows itself to the Exercises vocabulary,
  /// and how `@exercises,meals:oat` or `@exercises/legs:sq` narrow a trigger.
  /// `null` is unscoped and leaves out every list offered only by name; an
  /// empty scope matches nothing, since a caller that resolved a scope to
  /// nothing must not silently search everything.
  ///
  /// [candidates] arrive in the published order — the lists' order, then the
  /// lines' — and that order breaks every tie. The scan never stops early: an
  /// exact match may stand after a full row of prefixes.
  ///
  /// A term that two lists hold is one pill (D35) — both would write the
  /// same letters: the better-placed copy stays, on equal keys the one
  /// scanned first. The scope decides before that, so a scope naming the
  /// second list alone reaches that list's own copy.
  ///
  /// [exceptTerm] is left out before it is classified, compared with
  /// [VocabularyCandidate.term] letter for letter: the tag under the caret,
  /// which offering would change nothing. Removed after the scan it would
  /// already have hidden the near misses as an exact match (D23), and
  /// `#legdy` typed beside `#legday` would offer nothing.
  ///
  /// [usage] is read only when [VocabularyMatchOptions.order] is "most used"
  /// and it was built for these [candidates]: the more used of two equal
  /// keys comes first, never across a class or a penalty; the candidate
  /// whose term was picked last for exactly this query leads whatever its
  /// class, a near miss included — the person has shown what those letters
  /// mean; and no query offers the scope's terms by use, then its head.
  /// Tags pass none (D18).
  ///
  /// [prefixesOnly] admits a candidate only when what was typed is its
  /// term's or a keyword's whole or start — the session that completes an
  /// ordinary word, where every other class would read a slip or an
  /// abbreviation into prose (D15). The remembered pick is still tested in
  /// every class [options] admit: those letters already meant it once.
  static List<VocabularyCandidate> match(
    List<VocabularyCandidate> candidates,
    String query, {
    VocabularyScope? scope,
    VocabularyMatchOptions options = const VocabularyMatchOptions(),
    String? exceptTerm,
    VocabularyUsage? usage,
    bool prefixesOnly = false,
  }) {
    final limit = options.limit;
    if (limit <= 0 || candidates.isEmpty) return const [];
    if (scope != null && scope.isEmpty) return const [];

    final learned =
        options.order == VocabularyOrder.mostUsed &&
            usage != null &&
            !usage.isEmpty &&
            usage.keys.length == candidates.length
        ? usage
        : null;
    final use = learned?.keys;

    final prepared = _Query(query);
    if (prepared.text.isEmpty) {
      if (use != null) {
        return _byUse(candidates, use, scope, exceptTerm, limit);
      }
      final head = <VocabularyCandidate>[];
      for (final candidate in candidates) {
        if (!_inScope(candidate, scope)) continue;
        if (candidate.term == exceptTerm) continue;
        if (_holdsTerm(head, candidate)) continue;
        head.add(candidate);
        if (head.length == limit) break;
      }
      return head;
    }

    final matching = options.matching;
    final smart = matching == VocabularyMatching.smart;
    final keys = Int32List(limit);
    final picks = Int32List(limit);
    var count = 0;
    var started = false;
    final remembered = learned?.pickFor(prepared.text);
    var pickedAt = -1;

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (!_inScope(candidate, scope)) continue;
      if (candidate.term == exceptTerm) continue;
      // The remembered pick is tested in every class the mode admits: it
      // leads whatever its class, so neither cut below may refuse it.
      final isPick =
          pickedAt < 0 &&
          remembered != null &&
          candidate.foldedTerm == remembered;
      // Once something starts with what was typed, Smart keeps no near
      // miss; and a full buffer only takes a candidate that beats its last
      // entry. Either way the classes past that are not worth testing.
      var maxClass = prefixesOnly && !isPick
          ? _prefix
          : started && smart && !isPick
          ? _inside
          : _admitted(matching);
      if (count == limit && !isPick) {
        final worst = keys[limit - 1] >> 9;
        if (worst < maxClass) maxClass = worst;
      }
      final key = _keyOf(candidate, prepared, maxClass, matching);
      if (key < 0) continue;
      if (smart && !started) {
        final matchClass = key >> 9;
        started =
            _startsAsTyped(matchClass) ||
            matchClass == _wholeInitials && _startsAWord(candidate, prepared);
      }
      if (isPick) {
        // No copy of its term is in the buffer: an earlier one that matched
        // would have been the pick.
        pickedAt = i;
        continue;
      }
      final k = use == null ? 0.0 : use[i];
      if (count == limit &&
          !_ahead(key, k, keys[limit - 1], _useAt(use, picks[limit - 1]))) {
        continue;
      }

      // One pill per term (D35), checked only on the way in. The remembered
      // pick stands for its term; of two copies the better placed stays —
      // on equal keys the one scanned first, as twins share their use — and
      // takes its twin's place, so no other candidate leaves for it.
      if (pickedAt >= 0 && candidate.foldedTerm == remembered) continue;
      final twin = _twinIn(candidates, picks, count, candidate);
      if (twin >= 0) {
        if (keys[twin] <= key) continue;
        count--;
        for (var j = twin; j < count; j++) {
          keys[j] = keys[j + 1];
          picks[j] = picks[j + 1];
        }
      }

      var at = count < limit ? count++ : limit - 1;
      while (at > 0 &&
          _ahead(key, k, keys[at - 1], _useAt(use, picks[at - 1]))) {
        keys[at] = keys[at - 1];
        picks[at] = picks[at - 1];
        at--;
      }
      keys[at] = key;
      picks[at] = i;
    }

    // Near misses taken before the first start was met sort last; they go.
    // The remembered pick stands outside the buffer, so it stays.
    if (started && smart) {
      while (count > 0 && keys[count - 1] >> 9 >= _slip) {
        count--;
      }
    }
    if (pickedAt < 0) {
      return [for (var i = 0; i < count; i++) candidates[picks[i]]];
    }
    if (count == limit) count--;
    return [
      candidates[pickedAt],
      for (var i = 0; i < count; i++) candidates[picks[i]],
    ];
  }

  /// Whether a candidate keyed [key] with use [use] sorts before one keyed
  /// [otherKey] with [otherUse]. Equal in both, the one scanned first stays
  /// first: the list's order.
  static bool _ahead(int key, double use, int otherKey, double otherUse) =>
      key < otherKey || key == otherKey && use > otherUse;

  static double _useAt(Float64List? use, int index) =>
      use == null ? 0.0 : use[index];

  /// No query, "most used": the scope's terms by `K`, highest first, then
  /// the never-picked in list order — one pass and the buffer [match] uses.
  static List<VocabularyCandidate> _byUse(
    List<VocabularyCandidate> candidates,
    Float64List use,
    VocabularyScope? scope,
    String? exceptTerm,
    int limit,
  ) {
    final picks = Int32List(limit);
    var count = 0;
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (!_inScope(candidate, scope)) continue;
      if (candidate.term == exceptTerm) continue;
      final k = use[i];
      if (count == limit && k <= use[picks[limit - 1]]) continue;
      // Twins share their use: the copy scanned first stays.
      if (_twinIn(candidates, picks, count, candidate) >= 0) continue;
      var at = count < limit ? count++ : limit - 1;
      while (at > 0 && use[picks[at - 1]] < k) {
        picks[at] = picks[at - 1];
        at--;
      }
      picks[at] = i;
    }
    return [for (var i = 0; i < count; i++) candidates[picks[i]]];
  }

  /// Where in the first [count] of [picks] a candidate of [candidate]'s
  /// folded term stands, or -1.
  static int _twinIn(
    List<VocabularyCandidate> candidates,
    Int32List picks,
    int count,
    VocabularyCandidate candidate,
  ) {
    for (var j = 0; j < count; j++) {
      if (candidates[picks[j]].foldedTerm == candidate.foldedTerm) return j;
    }
    return -1;
  }

  /// Whether [head] already holds a candidate of [candidate]'s folded term.
  static bool _holdsTerm(
    List<VocabularyCandidate> head,
    VocabularyCandidate candidate,
  ) {
    for (var j = 0; j < head.length; j++) {
      if (head[j].foldedTerm == candidate.foldedTerm) return true;
    }
    return false;
  }

  /// The class [candidate] takes for [query] — the better of its term's and
  /// its keywords' — or null when [options] admit none. Judged alone: Smart
  /// dropping a near miss depends on the other candidates.
  @visibleForTesting
  static int? classOf(
    VocabularyCandidate candidate,
    String query, [
    VocabularyMatchOptions options = const VocabularyMatchOptions(),
  ]) {
    final prepared = _Query(query);
    if (prepared.text.isEmpty) return null;
    final matching = options.matching;
    final key = _keyOf(candidate, prepared, _admitted(matching), matching);
    return key < 0 ? null : key >> 9;
  }

  /// Whether [token] is a slip of the stretch of [text] that starts at
  /// [start] and ends by [end]: its first letter right and the rest
  /// [withinOneEdit], or its first two letters swapped and nothing else
  /// different (D24) — two thumbs alternate, and the first pair arrives out
  /// of order as often as any other.
  @visibleForTesting
  static bool slipsFrom(String text, int start, int end, String token) {
    if (start >= end) return false;
    if (text.codeUnitAt(start) == token.codeUnitAt(0)) {
      return withinOneEdit(text, start, end, token);
    }
    final n = token.length;
    return n >= 2 &&
        end - start >= n &&
        token.codeUnitAt(0) == text.codeUnitAt(start + 1) &&
        token.codeUnitAt(1) == text.codeUnitAt(start) &&
        _same(token, 2, text, start + 2, n - 2);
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

  static bool _inScope(VocabularyCandidate candidate, VocabularyScope? scope) =>
      scope == null ? !candidate.byNameOnly : scope.contains(candidate);

  static int _admitted(VocabularyMatching matching) =>
      matching == VocabularyMatching.starts ? _lastStart : _scattered;

  /// The sort key of [candidate]: class, then a match on the term before one
  /// on a keyword, then the penalty — `class << 9 | keyword << 8 | penalty`,
  /// or -1 when no class up to [maxClass] holds.
  static int _keyOf(
    VocabularyCandidate candidate,
    _Query query,
    int maxClass,
    VocabularyMatching matching,
  ) {
    final term = _classify(
      candidate.foldedTerm,
      candidate.wordStarts,
      candidate._startLetters,
      query,
      maxClass,
      matching,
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
        keyword._startLetters,
        query,
        ceiling,
        matching,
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
  /// with its penalty as `class << 8 | penalty`, or -1. [letters] is
  /// [text]'s [_startLettersOf].
  static int _classify(
    String text,
    List<int> starts,
    int letters,
    _Query query,
    int maxClass,
    VocabularyMatching matching,
  ) {
    final q = query.text;
    // 0 — exact, 1 — prefix: the term as typed.
    if (_startsAt(text, 0, q)) {
      return text.length == q.length ? _exact << 8 : _prefix << 8;
    }
    if (maxClass < _wholeInitials) return -1;

    final tokens = query.tokens;
    if (tokens.isEmpty) {
      return maxClass >= _inside && _contains(text, q) ? _inside << 8 : -1;
    }

    // 2 — whole initials: a cut that uses every word, first to last, so
    // there is nothing left to type (D22). The same cut ending short of the
    // last word is class 5. Starts reads nothing as an abbreviation, and a
    // token with more letters than the text has — at most its length less
    // one separator between each two words — is no cut of it.
    final first = query.compact.codeUnitAt(0);
    final initials =
        matching != VocabularyMatching.starts &&
        tokens.length == 1 &&
        tokens[0].length >= 2 &&
        starts.length >= 2 &&
        tokens[0].length <= text.length - starts.length + 1 &&
        _mayStart(letters, first);
    var last = -1;
    if (initials) {
      last = _initialsOf(text, starts, tokens[0], query, consecutive: true);
      if (last == starts.length - 1) return _wholeInitials << 8;
    }
    if (maxClass < _words) return -1;

    // 3 — words: every token starts a word, in the tokens' order; 4 — the
    // same in any order: `pr ben` → Bench Press.
    if (letters & query.firstLetters == query.firstLetters) {
      if (_inOrder(text, starts, tokens)) return _words << 8;
      if (maxClass < _anyOrder) return -1;
      if (tokens.length > 1 &&
          _assign(text, starts, tokens, query.longestFirst, -1, 0)) {
        return _anyOrder << 8;
      }
    }
    if (maxClass < _initials) return -1;

    // 5 — initials from the first word on, words left over; 6 — from a
    // later word, or skipping words.
    if (initials) {
      if (last >= 1) {
        final penalty = math.min(starts.length - 1 - last, _initialsPenaltyCap);
        return _initials << 8 | penalty;
      }
      if (maxClass < _looseInitials) return -1;
      final cost = _initialsOf(
        text,
        starts,
        tokens[0],
        query,
        consecutive: false,
      );
      if (cost >= 0) {
        return _looseInitials << 8 | math.min(cost, _penaltyCap);
      }
    }
    if (maxClass < _inside) return -1;

    // 7 — inside a word.
    if (_contains(text, q)) return _inside << 8;
    if (maxClass < _slip) return -1;

    // 8 — one slip of the thumb.
    if (query.compact.length >= 4) {
      final penalty = _slipOf(text, starts, letters, query);
      if (penalty >= 0) return _slip << 8 | penalty;
    }
    if (maxClass < _scattered) return -1;

    // 9 — scattered letters; Smart reads them from a word start.
    final gated = matching == VocabularyMatching.smart;
    if (gated && !_mayStart(letters, first)) return -1;
    final penalty = _scatteredOf(text, starts, query.compact, gated);
    return penalty < 0 ? -1 : _scattered << 8 | math.min(penalty, _penaltyCap);
  }

  /// Leftmost assignment of each token to a later word it starts.
  static bool _inOrder(String text, List<int> starts, List<String> tokens) {
    var word = 0;
    for (var t = 0; t < tokens.length; t++) {
      final token = tokens[t];
      while (word < starts.length && !_startsAt(text, starts[word], token)) {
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
          ((taken >> word) & 1 != 0 || !_startsAt(text, starts[word], token))) {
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
  /// A cut into one piece is never read as initials: the whole cut needs a
  /// term of two words, the others are tried after the words class.
  ///
  /// Every piece of a cut starts a word, so a cut begins at a word that
  /// starts with the token's first letter: the loose form refuses a text
  /// where no word does before paying a row per word, and begins at the
  /// first that does, the words before it passed at one each.
  static int _initialsOf(
    String text,
    List<int> starts,
    String token,
    _Query query, {
    required bool consecutive,
  }) {
    final n = token.length;
    final first = token.codeUnitAt(0);
    var from = 0;
    if (consecutive) {
      if (starts.isEmpty || text.codeUnitAt(starts[0]) != first) return -1;
    } else {
      while (from < starts.length && text.codeUnitAt(starts[from]) != first) {
        from++;
      }
      if (from == starts.length) return -1;
    }
    var row = query.rowA;
    var next = query.rowB;
    for (var i = 0; i <= n; i++) {
      row[i] = _none;
    }
    row[0] = from;
    var best = -1;

    for (var word = from; word < starts.length; word++) {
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
  ///
  /// The several-token form reads at most [_slipTokens] tokens: a query of
  /// more words than that is not assumed to hold a slip, and the form's
  /// token × word loop with an assignment inside stays bounded on a long
  /// query.
  static int _slipOf(String text, List<int> starts, int letters, _Query query) {
    // One letter may be missing from the text; more than that is no slip.
    if (query.compact.length - 1 > text.length) return -1;
    final tokens = query.tokens;
    if (tokens.length == 1) {
      final token = tokens[0];
      if (!_mayslipAny(letters, token)) return -1;
      for (var word = 0; word < starts.length; word++) {
        final at = starts[word];
        if (_mayslip(text, at, token) &&
            slipsFrom(text, at, _wordEnd(text, at), token)) {
          return word == 0 ? 0 : 1;
        }
      }
      return -1;
    }

    if (tokens.length > _slipTokens) return -1;
    var best = -1;
    final words = math.min(starts.length, _assignableWords);
    for (var t = 0; t < tokens.length; t++) {
      final token = tokens[t];
      if (token.length < 3 || !_mayslipAny(letters, token)) continue;
      for (var word = 0; word < words; word++) {
        final at = starts[word];
        // A token that starts its word as typed is the words classes'
        // reading, tried before this one: no assignment is run for it.
        if (!_mayslip(text, at, token) ||
            _startsAt(text, at, token) ||
            !slipsFrom(text, at, _wordEnd(text, at), token)) {
          continue;
        }
        if (!_assign(text, starts, tokens, query.longestFirst, t, 1 << word)) {
          continue;
        }
        if (word == 0) return 0;
        best = 1;
      }
    }
    return best;
  }

  /// The one-letter test that rules most words out before [slipsFrom]: the
  /// word starts with the token's first letter, or with its second.
  static bool _mayslip(String text, int at, String token) {
    final c = text.codeUnitAt(at);
    return c == token.codeUnitAt(0) || c == token.codeUnitAt(1);
  }

  /// [_mayslip] for any word of a text, from its [_startLettersOf].
  static bool _mayslipAny(int letters, String token) =>
      _mayStart(letters, token.codeUnitAt(0)) ||
      _mayStart(letters, token.codeUnitAt(1));

  static int _wordEnd(String text, int at) {
    var end = at + 1;
    while (end < text.length && _isWordChar(text.codeUnitAt(end))) {
      end++;
    }
    return end;
  }

  /// The least `span − letters` over the places [compact]'s letters can be
  /// read in order, or -1.
  ///
  /// [gated]: three letters or more, read from a word start, the span at most
  /// `2 × letters + 2` — an abbreviation of a word (`bnc`), not letters that
  /// happen to stand in order across a term (`ben` in "Barbell Row
  /// Negative").
  static int _scatteredOf(
    String text,
    List<int> starts,
    String compact,
    bool gated,
  ) {
    final letters = compact.length;
    // Every letter is read from the text, one place each.
    if (letters == 0 || letters > text.length) return -1;
    final first = compact.codeUnitAt(0);
    var best = -1;
    if (gated) {
      if (letters < 3) return -1;
      final bound = 2 * letters + 2;
      for (var word = 0; word < starts.length; word++) {
        final at = starts[word];
        if (text.codeUnitAt(at) != first) continue;
        final span = _greedySpan(text, at, compact, bound);
        // A reading that fails from here fails from every later start; one
        // that only passed the bound from here may fit from a later one.
        if (span == _unreadable) break;
        if (span != _pastBound && (best < 0 || span - letters < best)) {
          best = span - letters;
        }
      }
      return best;
    }
    for (var at = 0; at < text.length; at++) {
      if (text.codeUnitAt(at) != first) continue;
      final span = _greedySpan(text, at, compact, text.length);
      if (span == _unreadable) break;
      if (best < 0 || span - letters < best) best = span - letters;
    }
    return best;
  }

  /// [_greedySpan]'s answer when [compact]'s letters do not all stand in
  /// the text after the start.
  static const int _unreadable = -1;

  /// [_greedySpan]'s answer when the span passed its bound before every
  /// letter was read: unknown whether they all stand further on.
  static const int _pastBound = -2;

  /// How far from [start] the letters of [compact] are all read, each at
  /// its first place after the last; [_pastBound] once that span would pass
  /// [bound], or [_unreadable].
  static int _greedySpan(String text, int start, String compact, int bound) {
    var read = 0;
    var i = start;
    while (i < text.length && read < compact.length) {
      if (i - start == bound) return _pastBound;
      if (text.codeUnitAt(i) == compact.codeUnitAt(read)) read++;
      i++;
    }
    return read < compact.length ? _unreadable : i - start;
  }

  /// `text.startsWith(token, at)` and `text.contains(q)` as plain loops: the
  /// String methods' generic pattern path measured up to twice their cost,
  /// and `contains` alone was the largest share of a keystroke over five
  /// thousand terms with their keywords.
  static bool _startsAt(String text, int at, String token) =>
      at + token.length <= text.length &&
      _same(token, 0, text, at, token.length);

  static bool _contains(String text, String q) {
    final last = text.length - q.length;
    final first = q.codeUnitAt(0);
    for (var at = 0; at <= last; at++) {
      if (text.codeUnitAt(at) == first &&
          _same(q, 1, text, at + 1, q.length - 1)) {
        return true;
      }
    }
    return false;
  }

  static bool _same(String a, int aFrom, String b, int bFrom, int length) {
    for (var i = 0; i < length; i++) {
      if (a.codeUnitAt(aFrom + i) != b.codeUnitAt(bFrom + i)) return false;
    }
    return true;
  }
}
