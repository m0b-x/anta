import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../constants/calendar_check_metrics.dart';
import '../constants/search_constants.dart';
import 'lru_cache.dart';

/// Why a custom pattern is not run (AI; record §4.5).
enum CheckPatternProblem {
  empty,
  tooLong,
  invalid,
  tooSlow,

  /// Ran out of budget on `CheckMetrics.patternRanOutLimit` texts this
  /// session (AW): a verdict on the pattern against this calendar, which
  /// only a reader gives — never [CheckPattern.problemOf], whose verdict is
  /// on the pattern's shape.
  ranOut,
}

/// A custom pattern (AI), read and run by the app's own matcher rather than
/// Dart's `RegExp`: that engine backtracks and cannot be interrupted, so a
/// pattern that synced from another phone could freeze the Checks page with
/// no guard able to promise otherwise. This one steps a compiled program over
/// the text with every live thread in one list (the Pike VM — Thompson's
/// construction with capture slots, as RE2 and Go's `regexp` run), so one
/// search takes at most a fixed number of steps per character, set by the
/// program's size and the depth of its nested repeats. A scan is not linear
/// in the text, though: it searches again after each match, so an optional
/// greedy `.*` behind a number, as in `(\d+)(?:.*min)?`, costs the rest of
/// the line once per number. What bounds a scan is its budget of steps per
/// character of the text ([budgetFor], AT) — a count, so the verdict is the
/// same on every device. The budget bounds one text, and
/// `CheckMetrics.patternRanOutLimit` (AW) a pattern that runs out: past that
/// many texts out of budget, its reader stops scanning for it. A pattern
/// that stays under its budget is bounded by nothing but its texts, which
/// is why a surface reads them in slices (AZ).
///
/// The grammar is JavaScript's spelling without its `u` flag, always
/// case-insensitive, with `^` and `$` at line edges: literals and escaped
/// metacharacters; `\t \n \r \f \v`, `\uXXXX`, `\xHH`; `\d \D \w \W \s \S`;
/// `\b \B`; `.`; classes with ranges and the class escapes, `[]` and `[^]`;
/// `(…)`, `(?:…)`, `(?<name>…)` with an ASCII name; `|`; `*`, `+`, `?`,
/// `{n}`, `{n,}`, `{n,m}` and their lazy forms. Without the `u` flag the
/// text is UTF-16 units: an emoji is two units under `.`, in a class and
/// under a repeat, and case folds as that mode folds it. Lookaround,
/// back-references, `\p{…}`, `\u{…}`, `\c`, digit escapes, a letter escape
/// with no meaning (`\z`, `\A`, `\Z`, `\e`, `\a`), `[\B]`, a group name
/// outside ASCII, a cut `\xH` or `\uHHH`, inline flags and a `{` that is no
/// repeat do not read.
///
/// Accents fold as in every search of the app (AL), so the label `Durată`
/// and its seed find `durata` alike: the reader hands a program the text
/// through `removeDiacritics`, and the pattern's literals and single class
/// members are folded the same way when it compiles — a unit that folds to
/// several (`ß` → `ss`) is one atom; a range keeps its endpoints as written,
/// and a class member that folds to several units matches nothing. `\w`,
/// `\b`, `\d`, `\s` and `.` keep their meaning on the folded text, so an
/// accented Latin letter counts as a word character and `\b` no longer
/// splits `durată` — what Romanian and German want. Case stays the
/// matcher's own.
abstract final class CheckPattern {
  /// What stops [pattern] from running, or null when it may: empty; longer
  /// than `CheckMetrics.patternMaxLength`; not in the grammar; or a count
  /// above `CheckMetrics.patternMaxCount` or a program above
  /// `CheckMetrics.patternMaxProgram` — the only cost a pattern can carry,
  /// since a counted repeat compiles to that many copies. Never throws.
  static CheckPatternProblem? problemOf(String pattern) =>
      _compiled(pattern).problem;

  /// The compiled [pattern], or null when [problemOf] names a problem.
  static CheckPatternProgram? programOf(String pattern) =>
      _compiled(pattern).program;

  /// The steps a scan of a text of [length] UTF-16 units may take (AT):
  /// `CheckMetrics.patternStepsPerChar` for each, never fewer than
  /// `CheckMetrics.patternMinSteps`. The length is the scanned text's, after
  /// the accent fold, which can be longer than the cut (`ß` reads as `ss`).
  static int budgetFor(int length) => max(
    CheckMetrics.patternMinSteps,
    CheckMetrics.patternStepsPerChar * length,
  );

  /// What the editor writes when "Custom pattern" is switched on (AU):
  /// label mode's two forms without the lookarounds the matcher refuses —
  /// the label, a separator, then the number; or the number, optional white
  /// space, then the label — so the switch starts from what label mode
  /// already read; the label-first form alone when both would pass
  /// `CheckMetrics.patternMaxLength`. The number's group takes every `.` or
  /// `,` between digits, and the reader parses its text by the number
  /// grammar, so thousands read as label mode reads them. A blank label
  /// seeds `''`, which the sheet shows as an empty pattern.
  static String seedFrom(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return '';
    final escaped = StringBuffer();
    for (final unit in trimmed.codeUnits) {
      if (_metacharacters.contains(unit)) escaped.writeCharCode(_backslash);
      escaped.writeCharCode(unit);
    }
    // Label mode asks that no letter or digit touch the label; `\b` asks
    // that of a word character, and beside a `#` or `€` it would demand one.
    // The edges are judged as the reader folds them: `ă` is a word edge.
    final first = trimmed.codeUnitAt(0);
    final last = trimmed.codeUnitAt(trimmed.length - 1);
    final before = _isWord(_diacritics[first]?.codeUnitAt(0) ?? first);
    final after = _isWord(_diacritics[last]?.codeUnits.last ?? last);
    final labelFirst =
        '${before ? r'\b' : ''}$escaped$_seedSeparator$_seedNumber';
    final numberFirst = '$_seedNumber\\s*$escaped${after ? r'\b' : ''}';
    final both = '$labelFirst|$numberFirst';
    return both.length > CheckMetrics.patternMaxLength ? labelFirst : both;
  }

  /// Label mode's separator, the en dash included.
  static const String _seedSeparator = r'(?:\s*[:=\-–]\s*|\s+)';

  static const String _seedNumber = r'(\d+(?:[.,]\d+)*)';

  static final Set<int> _metacharacters = r'\^$.|?*+()[]{}'.codeUnits.toSet();

  static final LruCache<String, CompiledCheckPattern> _programs = LruCache(
    maxSize: CheckMetrics.maxChecks * CheckMetrics.maxRules,
  );

  static CompiledCheckPattern _compiled(String pattern) {
    final cached = _programs.get(pattern);
    if (cached != null) return cached;
    final compiled = compile(pattern);
    _programs.put(pattern, compiled);
    return compiled;
  }

  /// [pattern]'s verdict and program, compiled afresh — the checks reach it
  /// through [problemOf] and [programOf], which remember the last
  /// `CheckMetrics.maxChecks * CheckMetrics.maxRules` of them.
  ///
  /// Public for a caller that must not take a place in that cache: a note
  /// chart's reader compiles each of its series once per read
  /// (`docs/note-charts-roadmap.md` §4.4), and letting a chart's patterns
  /// push the calendar's out would make a check's next pass pay for them.
  /// Never throws.
  static CompiledCheckPattern compile(String pattern) {
    if (pattern.isEmpty) {
      return const CompiledCheckPattern(CheckPatternProblem.empty);
    }
    if (pattern.length > CheckMetrics.patternMaxLength) {
      return const CompiledCheckPattern(CheckPatternProblem.tooLong);
    }
    final parser = _Parser(pattern);
    final _Node tree;
    try {
      tree = parser.parse();
    } on _Unreadable {
      return const CompiledCheckPattern(CheckPatternProblem.invalid);
    }
    if (parser.overCount ||
        _size(tree) + _frameSize > CheckMetrics.patternMaxProgram) {
      return const CompiledCheckPattern(CheckPatternProblem.tooSlow);
    }
    return CompiledCheckPattern(null, _Compiler(parser).compile(tree));
  }
}

/// One pattern's verdict and, when it has no problem, its program.
final class CompiledCheckPattern {
  final CheckPatternProblem? problem;
  final CheckPatternProgram? program;

  const CompiledCheckPattern(this.problem, [this.program]);
}

/// A compiled custom pattern; [scan] reads a text with it.
final class CheckPatternProgram {
  /// The pattern's capture groups, group 0 (the whole match) not counted.
  final int groupCount;

  final Int32List _ops;
  final Int32List _a;
  final Int32List _b;
  final List<_CharSet> _sets;

  /// Per instruction, its index into [_chains].
  final Int32List _chainOf;

  /// The registers of the repeats an instruction sits inside, outermost
  /// first, as slot indices.
  final List<Int32List> _chains;
  final int _depth;
  final int _slotCount;

  CheckPatternProgram._({
    required this.groupCount,
    required Int32List ops,
    required Int32List a,
    required Int32List b,
    required List<_CharSet> sets,
    required Int32List chainOf,
    required List<Int32List> chains,
    required int depth,
    required int slotCount,
  }) : _ops = ops,
       _a = a,
       _b = b,
       _sets = sets,
       _chainOf = chainOf,
       _chains = chains,
       _depth = depth,
       _slotCount = slotCount;

  /// Per (instruction, registers at this position), the generation that
  /// last reached it — one table for every program, kept from scan to scan:
  /// a pass reads thousands of texts, and a fresh table for each was
  /// [length] × (nesting + 1) ints of garbage a text, while a table per
  /// program kept up to two hundred alive for good. Its size is the largest
  /// a scan has needed, and a program is at most
  /// `CheckMetrics.patternMaxProgram` long. One generation serves every
  /// program, so a mark another program left is always older than the
  /// running search's; a generation is never reused while the table holds
  /// it.
  static Int32List _visited = Int32List(0);
  static int _generation = 0;

  /// The visited table, grown to hold [size] keys. A grown table starts at
  /// 0, which no running generation is.
  static Int32List _visitedOf(int size) {
    if (_visited.length < size) _visited = Int32List(size);
    return _visited;
  }

  /// Sets the visited table's generation and clears the table, so a test
  /// can scan across the point where the table starts over without leaving
  /// marks of a later generation behind: a lowered generation would meet
  /// them again and skip threads it never added.
  @visibleForTesting
  static set generationForTesting(int generation) {
    _visited.fillRange(0, _visited.length, 0);
    _generation = generation;
  }

  /// The generation the last scan left, so a test can tell whether the
  /// table started over.
  @visibleForTesting
  static int get generationForTesting => _generation;

  /// Instructions in the program.
  int get length => _ops.length;

  /// Every match in [text], left to right as `RegExp.allMatches` finds them,
  /// unless the scan takes more than [budget] steps —
  /// `CheckPattern.budgetFor(text.length)` unless given: then it stops and
  /// reports [CheckPatternScan.ranOut] with no matches.
  CheckPatternScan scan(String text, {int? budget}) =>
      _Run(this, text, budget ?? CheckPattern.budgetFor(text.length)).scan();
}

/// One text's scan: its matches, or none when it ran out of budget.
final class CheckPatternScan {
  final List<CheckPatternMatch> matches;

  /// The steps the scan took, the whole budget when it ran out — a count,
  /// never a clock, so the same text stops at the same place on every
  /// device.
  final int steps;

  final bool ranOut;

  const CheckPatternScan._(this.matches, this.steps, this.ranOut);
}

/// One match: its bounds and each capture group's, as UTF-16 offsets.
final class CheckPatternMatch {
  final Int32List _slots;

  const CheckPatternMatch._(this._slots);

  int get start => _slots[0];

  int get end => _slots[1];

  /// Where [group] starts, or -1 when it took no part in this match.
  int startOf(int group) => _slots[2 * group];

  /// Where [group] ends, or -1 when it took no part in this match.
  int endOf(int group) => _slots[2 * group + 1];
}

// ---------------------------------------------------------------------------
// The tree a pattern parses to.

sealed class _Node {
  const _Node();
}

final class _Empty extends _Node {
  const _Empty();
}

final class _Unit extends _Node {
  final int unit;

  const _Unit(this.unit);
}

final class _Any extends _Node {
  const _Any();
}

final class _Set extends _Node {
  final _CharSet set;

  const _Set(this.set);
}

const int _lineStart = 0;
const int _lineEnd = 1;
const int _wordEdge = 2;
const int _notWordEdge = 3;

final class _Assert extends _Node {
  final int kind;

  const _Assert(this.kind);
}

final class _Group extends _Node {
  /// The group's number, or null for `(?:…)`.
  final int? index;
  final _Node child;

  const _Group(this.index, this.child);
}

final class _Seq extends _Node {
  final List<_Node> items;

  const _Seq(this.items);
}

final class _Alt extends _Node {
  final List<_Node> options;

  const _Alt(this.options);
}

final class _Repeat extends _Node {
  final _Node child;
  final int min;

  /// Null for no upper bound.
  final int? max;
  final bool greedy;

  /// The groups inside [child], `firstGroup..lastGroup`; none when
  /// `lastGroup < firstGroup`.
  final int firstGroup;
  final int lastGroup;

  /// The register of an iteration's start, or -1. Only a repeat whose body
  /// can match nothing needs one: JavaScript refuses an iteration past the
  /// minimum that matches nothing, and the register is how a thread knows.
  final int register;

  const _Repeat(
    this.child,
    this.min,
    this.max,
    this.greedy,
    this.firstGroup,
    this.lastGroup,
    this.register,
  );

  bool get hasGroups => lastGroup >= firstGroup;
}

bool _nullable(_Node node) => switch (node) {
  _Empty() || _Assert() => true,
  _Unit() || _Any() || _Set() => false,
  _Group(:final child) => _nullable(child),
  _Seq(:final items) => items.every(_nullable),
  _Alt(:final options) => options.any(_nullable),
  _Repeat(:final min, :final child) => min == 0 || _nullable(child),
};

/// Instructions every program carries around the pattern's own: the two
/// saves of group 0 and the match.
const int _frameSize = 3;

/// The instructions [node] compiles to, saturating just past the cap so a
/// nested count cannot overflow before it is refused.
int _size(_Node node) {
  const cap = CheckMetrics.patternMaxProgram + 1;
  int sat(int value) => value > cap ? cap : value;
  return switch (node) {
    _Empty() => 0,
    _Unit() || _Any() || _Set() || _Assert() => 1,
    _Group(:final index, :final child) => sat(
      _size(child) + (index == null ? 0 : 2),
    ),
    _Seq(:final items) => items.fold(0, (sum, item) => sat(sum + _size(item))),
    _Alt(:final options) => options.fold(
      2 * (options.length - 1),
      (sum, option) => sat(sum + _size(option)),
    ),
    _Repeat() => _repeatSize(node, sat),
  };
}

int _repeatSize(_Repeat node, int Function(int) sat) {
  final body = sat(_size(node.child) + (node.hasGroups ? 1 : 0));
  final optional = sat(body + 1 + (node.register >= 0 ? 2 : 0));
  final mandatory = sat(node.min * body);
  final max = node.max;
  return max == null
      ? sat(mandatory + optional + 1)
      : sat(mandatory + sat((max - node.min) * optional));
}

// ---------------------------------------------------------------------------
// Character sets.

/// [SearchConstants.diacriticsMap] by code unit — the fold `removeDiacritics`
/// applies to the text, derived from the same map so the pattern's side can
/// never disagree with it.
final Map<int, String> _diacritics = {
  for (final entry in SearchConstants.diacriticsMap.entries)
    entry.key.codeUnitAt(0): entry.value,
};

/// A class as sorted, merged, inclusive code-unit ranges.
final class _CharSet {
  final Int32List _ranges;
  final bool negated;

  _CharSet._(this._ranges, this.negated);

  factory _CharSet(List<int> ranges, {bool negated = false}) {
    final pairs = <(int, int)>[
      for (var i = 0; i < ranges.length; i += 2) (ranges[i], ranges[i + 1]),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    final merged = <int>[];
    for (final (lo, hi) in pairs) {
      if (merged.isNotEmpty && lo <= merged.last + 1) {
        if (hi > merged.last) merged.last = hi;
      } else {
        merged
          ..add(lo)
          ..add(hi);
      }
    }
    return _CharSet._(Int32List.fromList(merged), negated);
  }

  bool _contains(int unit) {
    var lo = 0;
    var hi = _ranges.length ~/ 2 - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (unit < _ranges[2 * mid]) {
        hi = mid - 1;
      } else if (unit > _ranges[2 * mid + 1]) {
        lo = mid + 1;
      } else {
        return true;
      }
    }
    return false;
  }

  /// Whether [unit] is in the class, any case: [folded] is its folded form
  /// and [other] that form's lower case when it folds back alike, or -1.
  ///
  /// Those three are all that is tested, where JavaScript asks whether any
  /// member folds as the unit does: a member with three or more case forms
  /// that fold alike — `[ϑ]` against `θ`, `[µ]` against `μ` — is the one
  /// place this matcher and JavaScript differ. A single literal compares
  /// folded forms and agrees: the pattern suite sweeps every unit of the
  /// Basic Multilingual Plane as a literal against `RegExp` on the unit and
  /// its single-unit upper and lower case.
  bool matches(int unit, int folded, int other) {
    final found =
        _contains(unit) ||
        (folded != unit && _contains(folded)) ||
        (other >= 0 && _contains(other));
    return found != negated;
  }
}

const List<int> _digitRanges = [0x30, 0x39];
const List<int> _wordRanges = [0x30, 0x39, 0x41, 0x5a, 0x5f, 0x5f, 0x61, 0x7a];

/// JavaScript's `\s`: its white space and its line terminators.
const List<int> _spaceRanges = [
  0x09,
  0x0d,
  0x20,
  0x20,
  0xa0,
  0xa0,
  0x1680,
  0x1680,
  0x2000,
  0x200a,
  0x2028,
  0x2029,
  0x202f,
  0x202f,
  0x205f,
  0x205f,
  0x3000,
  0x3000,
  0xfeff,
  0xfeff,
];

List<int> _complement(List<int> ranges) {
  final out = <int>[];
  var next = 0;
  for (var i = 0; i < ranges.length; i += 2) {
    if (ranges[i] > next) out.addAll([next, ranges[i] - 1]);
    next = ranges[i + 1] + 1;
  }
  if (next <= 0xffff) out.addAll([next, 0xffff]);
  return out;
}

bool _isLineEnd(int unit) =>
    unit == 0x0a || unit == 0x0d || unit == 0x2028 || unit == 0x2029;

bool _isWord(int unit) =>
    (unit >= 0x61 && unit <= 0x7a) ||
    (unit >= 0x41 && unit <= 0x5a) ||
    (unit >= 0x30 && unit <= 0x39) ||
    unit == 0x5f;

/// JavaScript's case folding outside unicode mode: the upper case of one
/// code unit, unless that is longer than one unit or would fold a
/// non-ASCII unit into ASCII.
int _fold(int unit) {
  if (unit < 0x80) return unit >= 0x61 && unit <= 0x7a ? unit - 0x20 : unit;
  if (_iotaSubscripted(unit)) return unit;
  final upper = String.fromCharCode(unit).toUpperCase();
  if (upper.length != 1) return unit;
  final folded = upper.codeUnitAt(0);
  return folded < 0x80 ? unit : folded;
}

/// The Greek letters with a subscript iota (ypogegrammeni) and their title
/// forms (prosgegrammeni): JavaScript's upper case of each is two units
/// (`ᾀ` → `ἈΙ`), so it folds each to itself, while Dart's `toUpperCase`
/// gives one (`ᾀ` → `ᾈ`) and would fold a pair JavaScript keeps apart.
bool _iotaSubscripted(int unit) =>
    (unit >= 0x1f80 && unit <= 0x1faf) ||
    unit == 0x1fb3 ||
    unit == 0x1fbc ||
    unit == 0x1fc3 ||
    unit == 0x1fcc ||
    unit == 0x1ff3 ||
    unit == 0x1ffc;

/// The lower case of [folded] when it is another unit that folds back to
/// it, else -1.
int _otherCase(int unit, int folded) {
  final int lower;
  if (folded < 0x80) {
    lower = folded >= 0x41 && folded <= 0x5a ? folded + 0x20 : folded;
  } else {
    final text = String.fromCharCode(folded).toLowerCase();
    lower = text.length == 1 ? text.codeUnitAt(0) : folded;
  }
  if (lower == unit || lower == folded) return -1;
  return _fold(lower) == folded ? lower : -1;
}

/// [_fold] and [_otherCase] of each non-ASCII unit seen, by pages of 256
/// units made on first sight: both allocate a string per call, and a pass
/// reads the same few hundred letters thousands of times. An entry is the
/// folded unit in its low half and the other case plus one in its high
/// half (U+FFFF is no unit's other case, so it fits); 0 is not yet
/// computed, since a non-ASCII unit never folds to 0.
final List<Uint32List?> _casePages = List.filled(0x100, null);

int _casesOf(int unit) {
  final page = _casePages[unit >> 8] ??= Uint32List(0x100);
  final known = page[unit & 0xff];
  if (known != 0) return known;
  final folded = _fold(unit);
  return page[unit & 0xff] = folded | ((_otherCase(unit, folded) + 1) << 16);
}

/// The largest generation the visited table holds, an [Int32List] entry.
const int _maxGeneration = 0x7fffffff;

// ---------------------------------------------------------------------------
// The parser.

/// Thrown inside the parser for a pattern outside the grammar; never leaves
/// [CheckPattern].
final class _Unreadable implements Exception {
  const _Unreadable();
}

const int _backslash = 0x5c;
const int _bar = 0x7c;
const int _openParen = 0x28;
const int _closeParen = 0x29;
const int _openBracket = 0x5b;
const int _closeBracket = 0x5d;
const int _openBrace = 0x7b;
const int _closeBrace = 0x7d;
const int _star = 0x2a;
const int _plus = 0x2b;
const int _question = 0x3f;
const int _caret = 0x5e;
const int _dollar = 0x24;
const int _dot = 0x2e;
const int _comma = 0x2c;
const int _hyphen = 0x2d;
const int _lessThan = 0x3c;
const int _greaterThan = 0x3e;
const int _colon = 0x3a;

bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

bool _isAsciiLetter(int unit) =>
    (unit >= 0x61 && unit <= 0x7a) || (unit >= 0x41 && unit <= 0x5a);

int _hexValue(int unit) {
  if (_isDigit(unit)) return unit - 0x30;
  final lower = unit | 0x20;
  if (lower >= 0x61 && lower <= 0x66) return lower - 0x61 + 10;
  return -1;
}

final class _Parser {
  final String _p;
  int _i = 0;

  /// Capture groups opened so far; the last one's number.
  int groups = 0;

  /// Registers handed to repeats so far.
  int registers = 0;

  /// Whether a count went past `CheckMetrics.patternMaxCount`; parsing goes
  /// on so a pattern that is also unreadable says so first.
  bool overCount = false;

  final Set<String> _names = {};

  _Parser(this._p);

  _Node parse() {
    final node = _alternation();
    if (_i < _p.length) throw const _Unreadable();
    return node;
  }

  bool get _atEnd => _i >= _p.length;

  int get _peek => _p.codeUnitAt(_i);

  _Node _alternation() {
    final options = [_sequence()];
    while (!_atEnd && _peek == _bar) {
      _i++;
      options.add(_sequence());
    }
    return options.length == 1 ? options.single : _Alt(options);
  }

  _Node _sequence() {
    final items = <_Node>[];
    while (!_atEnd && _peek != _bar && _peek != _closeParen) {
      items.add(_term());
    }
    return switch (items.length) {
      0 => const _Empty(),
      1 => items.single,
      _ => _Seq(items),
    };
  }

  _Node _term() {
    final groupsBefore = groups;
    final atom = _atom();
    if (atom is _Assert) {
      if (!_atEnd && _isQuantifierStart(_peek)) throw const _Unreadable();
      return atom;
    }
    if (_atEnd || !_isQuantifierStart(_peek)) return atom;
    final (min, max) = _quantifier();
    var greedy = true;
    if (!_atEnd && _peek == _question) {
      _i++;
      greedy = false;
    }
    if (!_atEnd && _isQuantifierStart(_peek)) throw const _Unreadable();
    final needsRegister = (max == null || max > min) && _nullable(atom);
    return _Repeat(
      atom,
      min,
      max,
      greedy,
      groupsBefore + 1,
      groups,
      needsRegister ? registers++ : -1,
    );
  }

  static bool _isQuantifierStart(int unit) =>
      unit == _star || unit == _plus || unit == _question || unit == _openBrace;

  (int, int?) _quantifier() {
    final unit = _peek;
    _i++;
    switch (unit) {
      case _star:
        return (0, null);
      case _plus:
        return (1, null);
      case _question:
        return (0, 1);
    }
    final low = _digits();
    if (low == null || _atEnd) throw const _Unreadable();
    String? high = low;
    if (_peek == _comma) {
      _i++;
      high = _atEnd || _peek == _closeBrace ? null : _digits();
      if (_atEnd) throw const _Unreadable();
      if (high == null && _peek != _closeBrace) throw const _Unreadable();
    }
    if (_peek != _closeBrace) throw const _Unreadable();
    _i++;
    if (high != null && _compareCounts(low, high) > 0) {
      throw const _Unreadable();
    }
    return (_count(low), high == null ? null : _count(high));
  }

  /// A run of digits, or null when there is none.
  String? _digits() {
    final start = _i;
    while (!_atEnd && _isDigit(_peek)) {
      _i++;
    }
    return _i == start ? null : _p.substring(start, _i);
  }

  /// [digits] as a count, flagging [overCount] past the cap; any number of
  /// digits reads without overflow.
  int _count(String digits) {
    final trimmed = _withoutLeadingZeros(digits);
    if (trimmed.length > 6 ||
        (trimmed.isNotEmpty &&
            int.parse(trimmed) > CheckMetrics.patternMaxCount)) {
      overCount = true;
      return CheckMetrics.patternMaxCount + 1;
    }
    return trimmed.isEmpty ? 0 : int.parse(trimmed);
  }

  static int _compareCounts(String x, String y) {
    final a = _withoutLeadingZeros(x);
    final b = _withoutLeadingZeros(y);
    if (a.length != b.length) return a.length.compareTo(b.length);
    return a.compareTo(b);
  }

  static String _withoutLeadingZeros(String digits) {
    var start = 0;
    while (start < digits.length && digits.codeUnitAt(start) == 0x30) {
      start++;
    }
    return digits.substring(start);
  }

  _Node _atom() {
    final unit = _peek;
    switch (unit) {
      case _caret:
        _i++;
        return const _Assert(_lineStart);
      case _dollar:
        _i++;
        return const _Assert(_lineEnd);
      case _dot:
        _i++;
        return const _Any();
      case _openParen:
        return _group();
      case _openBracket:
        return _class();
      case _backslash:
        return _escape();
      case _star || _plus || _question || _openBrace:
        throw const _Unreadable();
    }
    _i++;
    return _literal(unit);
  }

  /// A literal unit, folded as the text is: to one unit, or to several
  /// read as one atom, so `ß+` repeats `ss` and never a lone `s`.
  static _Node _literal(int unit) {
    final folded = _diacritics[unit];
    if (folded == null) return _Unit(unit);
    if (folded.length == 1) return _Unit(folded.codeUnitAt(0));
    return _Seq([for (final part in folded.codeUnits) _Unit(part)]);
  }

  _Node _group() {
    _i++;
    int? index;
    if (!_atEnd && _peek == _question) {
      _i++;
      if (_atEnd) throw const _Unreadable();
      if (_peek == _colon) {
        _i++;
      } else if (_peek == _lessThan) {
        _i++;
        final name = _groupName();
        if (!_names.add(name)) throw const _Unreadable();
        index = ++groups;
      } else {
        throw const _Unreadable();
      }
    } else {
      index = ++groups;
    }
    final child = _alternation();
    if (_atEnd || _peek != _closeParen) throw const _Unreadable();
    _i++;
    return _Group(index, child);
  }

  /// The name of `(?<name>…)` up to its `>`; lookbehind's `=` or `!` is no
  /// name.
  String _groupName() {
    final start = _i;
    while (!_atEnd && _peek != _greaterThan) {
      final unit = _peek;
      final ok =
          _isAsciiLetter(unit) ||
          unit == 0x5f ||
          unit == _dollar ||
          (_i > start && _isDigit(unit));
      if (!ok) throw const _Unreadable();
      _i++;
    }
    if (_atEnd || _i == start) throw const _Unreadable();
    final name = _p.substring(start, _i);
    _i++;
    return name;
  }

  _Node _escape() {
    _i++;
    if (_atEnd) throw const _Unreadable();
    final unit = _peek;
    if (unit == 0x62) {
      _i++;
      return const _Assert(_wordEdge);
    }
    if (unit == 0x42) {
      _i++;
      return const _Assert(_notWordEdge);
    }
    final set = _classEscape();
    if (set != null) return _Set(set);
    return _literal(_characterEscape());
  }

  /// `\d \D \w \W \s \S` at the cursor, consumed, or null.
  _CharSet? _classEscape() {
    final ranges = switch (_peek) {
      0x64 => _digitRanges,
      0x44 => _complement(_digitRanges),
      0x77 => _wordRanges,
      0x57 => _complement(_wordRanges),
      0x73 => _spaceRanges,
      0x53 => _complement(_spaceRanges),
      _ => null,
    };
    if (ranges == null) return null;
    _i++;
    return _CharSet(ranges);
  }

  /// The one code unit an escape stands for, the backslash already read.
  int _characterEscape() {
    final unit = _peek;
    _i++;
    switch (unit) {
      case 0x74:
        return 0x09;
      case 0x6e:
        return 0x0a;
      case 0x76:
        return 0x0b;
      case 0x66:
        return 0x0c;
      case 0x72:
        return 0x0d;
      case 0x75:
        return _hex(4);
      case 0x78:
        return _hex(2);
    }
    // Every other letter or digit is a construct outside the grammar
    // (`\c`, `\k`, `\p`, a back-reference) or a typo; anything else stands
    // for itself.
    if (_isAsciiLetter(unit) || _isDigit(unit)) throw const _Unreadable();
    return unit;
  }

  int _hex(int digits) {
    var value = 0;
    for (var k = 0; k < digits; k++) {
      final digit = _atEnd ? -1 : _hexValue(_peek);
      if (digit < 0) throw const _Unreadable();
      value = value * 16 + digit;
      _i++;
    }
    return value;
  }

  _Node _class() {
    _i++;
    var negated = false;
    if (!_atEnd && _peek == _caret) {
      _i++;
      negated = true;
    }
    final ranges = <int>[];
    while (true) {
      if (_atEnd) throw const _Unreadable();
      if (_peek == _closeBracket) {
        _i++;
        break;
      }
      final first = _classAtom();
      final isRange =
          _i + 1 < _p.length &&
          _peek == _hyphen &&
          _p.codeUnitAt(_i + 1) != _closeBracket;
      if (!isRange) {
        _addClassAtom(ranges, first);
        continue;
      }
      _i++;
      final last = _classAtom();
      // As JavaScript reads `[\d-z]`: a class escape cannot bound a range,
      // so the hyphen stands for itself.
      if (first is _CharSet || last is _CharSet) {
        _addClassAtom(ranges, first);
        ranges.addAll([_hyphen, _hyphen]);
        _addClassAtom(ranges, last);
        continue;
      }
      final lo = first as int;
      final hi = last as int;
      if (lo > hi) throw const _Unreadable();
      ranges.addAll([lo, hi]);
    }
    return _Set(_CharSet(ranges, negated: negated));
  }

  /// A member that folds to one unit joins folded; one that folds to
  /// several stays as written, and so matches nothing in a folded text.
  static void _addClassAtom(List<int> ranges, Object atom) {
    if (atom is _CharSet) {
      ranges.addAll(atom._ranges);
      return;
    }
    final folded = _diacritics[atom as int];
    final unit = folded != null && folded.length == 1
        ? folded.codeUnitAt(0)
        : atom;
    ranges.addAll([unit, unit]);
  }

  /// One class member: a code unit, or a class escape's [_CharSet].
  Object _classAtom() {
    final unit = _peek;
    if (unit != _backslash) {
      _i++;
      return unit;
    }
    _i++;
    if (_atEnd) throw const _Unreadable();
    final set = _classEscape();
    if (set != null) return set;
    if (_peek == 0x62) {
      _i++;
      return 0x08;
    }
    if (_peek == _hyphen) {
      _i++;
      return _hyphen;
    }
    return _characterEscape();
  }
}

// ---------------------------------------------------------------------------
// The compiler.

const int _opChar = 0;
const int _opSet = 1;
const int _opAny = 2;
const int _opSplit = 3;
const int _opJump = 4;
const int _opSave = 5;
const int _opClear = 6;
const int _opMark = 7;
const int _opCheck = 8;
const int _opAssert = 9;
const int _opMatch = 10;

final class _Compiler {
  final List<int> _ops = [];
  final List<int> _a = [];
  final List<int> _b = [];
  final List<int> _chainOf = [];
  final List<List<int>> _chains = [[]];
  final List<int> _chainStack = [0];
  final List<_CharSet> _sets = [];
  final int _groups;
  final int _registerBase;
  final int _registers;

  _Compiler(_Parser parser)
    : _groups = parser.groups,
      _registerBase = 2 * (parser.groups + 1),
      _registers = parser.registers;

  CheckPatternProgram compile(_Node tree) {
    _emit(_opSave, 0);
    _node(tree);
    _emit(_opSave, 1);
    _emit(_opMatch);
    return CheckPatternProgram._(
      groupCount: _groups,
      ops: Int32List.fromList(_ops),
      a: Int32List.fromList(_a),
      b: Int32List.fromList(_b),
      sets: _sets,
      chainOf: Int32List.fromList(_chainOf),
      chains: [for (final chain in _chains) Int32List.fromList(chain)],
      depth: _chains.fold(0, (depth, c) => c.length > depth ? c.length : depth),
      slotCount: _registerBase + _registers,
    );
  }

  int _emit(int op, [int a = 0, int b = 0]) {
    _ops.add(op);
    _a.add(a);
    _b.add(b);
    _chainOf.add(_chainStack.last);
    return _ops.length - 1;
  }

  void _node(_Node node) {
    switch (node) {
      case _Empty():
        break;
      case _Unit(:final unit):
        _emit(_opChar, _fold(unit));
      case _Any():
        _emit(_opAny);
      case _Set(:final set):
        _sets.add(set);
        _emit(_opSet, _sets.length - 1);
      case _Assert(:final kind):
        _emit(_opAssert, kind);
      case _Group(:final index, :final child):
        if (index == null) {
          _node(child);
        } else {
          _emit(_opSave, 2 * index);
          _node(child);
          _emit(_opSave, 2 * index + 1);
        }
      case _Seq(:final items):
        items.forEach(_node);
      case _Alt(:final options):
        final jumps = <int>[];
        for (var k = 0; k < options.length - 1; k++) {
          final split = _emit(_opSplit, _ops.length + 1);
          _node(options[k]);
          jumps.add(_emit(_opJump));
          _b[split] = _ops.length;
        }
        _node(options.last);
        for (final jump in jumps) {
          _a[jump] = _ops.length;
        }
      case _Repeat():
        _repeat(node);
    }
  }

  /// A counted repeat as copies: the mandatory ones, then a loop or a chain
  /// of optional ones, each iteration clearing the groups inside it as
  /// JavaScript does.
  void _repeat(_Repeat node) {
    for (var k = 0; k < node.min; k++) {
      _iteration(node, optional: false);
    }
    final max = node.max;
    if (max == null) {
      final loop = _emit(_opSplit);
      final body = _ops.length;
      _iteration(node, optional: true);
      _emit(_opJump, loop);
      _branch(loop, body, _ops.length, node.greedy);
      return;
    }
    final splits = <int>[];
    for (var k = node.min; k < max; k++) {
      splits.add(_emit(_opSplit));
      _iteration(node, optional: true);
    }
    for (final split in splits) {
      _branch(split, split + 1, _ops.length, node.greedy);
    }
  }

  void _branch(int split, int body, int exit, bool greedy) {
    _a[split] = greedy ? body : exit;
    _b[split] = greedy ? exit : body;
  }

  void _iteration(_Repeat node, {required bool optional}) {
    if (node.hasGroups) {
      _emit(_opClear, 2 * node.firstGroup, 2 * node.lastGroup + 2);
    }
    final register = optional && node.register >= 0
        ? _registerBase + node.register
        : -1;
    if (register < 0) {
      _node(node.child);
      return;
    }
    _emit(_opMark, register);
    _chains.add([..._chains[_chainStack.last], register]);
    _chainStack.add(_chains.length - 1);
    _node(node.child);
    _emit(_opCheck, register);
    _chainStack.removeLast();
  }
}

// ---------------------------------------------------------------------------
// The matcher.

/// One scan of one text: the thread lists, the visited marks and the step
/// count.
final class _Run {
  final CheckPatternProgram _program;
  final String _text;
  final int _budget;
  final int _length;

  /// Each unit folded, and its other case form or -1.
  final Int32List _folded;
  final Int32List _other;

  /// The shared visited table: a thread is added once per key per
  /// position, which is what bounds a step and ends an empty loop.
  final Int32List _visited;
  int _generation;

  int _steps = 0;
  bool _ranOut = false;

  List<int> _currentPc = [];
  List<Int32List> _currentSlots = [];
  List<int> _nextPc = [];
  List<Int32List> _nextSlots = [];
  final List<int> _stackPc = [];
  final List<Int32List> _stackSlots = [];
  final Int32List _initial;

  _Run(this._program, this._text, this._budget)
    : _length = _text.length,
      _folded = Int32List(_text.length),
      _other = Int32List(_text.length),
      _visited = CheckPatternProgram._visitedOf(
        _program.length * (_program._depth + 1),
      ),
      _generation = CheckPatternProgram._generation,
      _initial = Int32List(_program._slotCount)
        ..fillRange(0, _program._slotCount, -1) {
    for (var i = 0; i < _length; i++) {
      final unit = _text.codeUnitAt(i);
      if (unit < 0x80) {
        final folded = _fold(unit);
        _folded[i] = folded;
        _other[i] = _otherCase(unit, folded);
      } else {
        final cases = _casesOf(unit);
        _folded[i] = cases & 0xffff;
        _other[i] = (cases >> 16) - 1;
      }
    }
  }

  CheckPatternScan scan() {
    try {
      final matches = <CheckPatternMatch>[];
      var from = 0;
      while (from <= _length) {
        final match = _search(from);
        if (_ranOut) return CheckPatternScan._(const [], _budget, true);
        if (match == null) break;
        matches.add(CheckPatternMatch._(match));
        // Past an empty match by one unit, as `RegExp.allMatches` goes on.
        from = match[1] > match[0] ? match[1] : match[1] + 1;
      }
      return CheckPatternScan._(matches, _steps, false);
    } finally {
      CheckPatternProgram._generation = _generation;
    }
  }

  /// The leftmost match starting at or after [from], the one a backtracking
  /// engine would return: threads are kept in priority order and a match
  /// drops every thread behind it.
  Int32List? _search(int from) {
    Int32List? matched;
    // A search moves the generation on once, then once a position: when
    // that could pass what the table holds, the table starts over.
    if (_generation > _maxGeneration - (_length - from) - 2) {
      _visited.fillRange(0, _visited.length, 0);
      _generation = 0;
    }
    _generation++;
    _currentPc.length = 0;
    _currentSlots.length = 0;
    for (var pos = from; ; pos++) {
      if (matched == null) _add(_currentPc, _currentSlots, 0, pos, _initial);
      if (_ranOut) return null;
      if (_currentPc.isEmpty) {
        if (matched != null || pos >= _length) return matched;
        _generation++;
        continue;
      }
      _generation++;
      _nextPc.length = 0;
      _nextSlots.length = 0;
      for (var t = 0; t < _currentPc.length; t++) {
        if (++_steps > _budget) {
          _ranOut = true;
          return null;
        }
        final pc = _currentPc[t];
        if (_program._ops[pc] == _opMatch) {
          matched = _currentSlots[t];
          break;
        }
        if (pos < _length && _consumes(pc, pos)) {
          _add(_nextPc, _nextSlots, pc + 1, pos + 1, _currentSlots[t]);
          if (_ranOut) return null;
        }
      }
      final pcs = _currentPc;
      _currentPc = _nextPc;
      _nextPc = pcs;
      final slots = _currentSlots;
      _currentSlots = _nextSlots;
      _nextSlots = slots;
      if (pos >= _length) return matched;
      if (_currentPc.isEmpty && matched != null) return matched;
    }
  }

  bool _consumes(int pc, int pos) {
    final program = _program;
    switch (program._ops[pc]) {
      case _opChar:
        return _folded[pos] == program._a[pc];
      case _opAny:
        return !_isLineEnd(_text.codeUnitAt(pos));
      case _opSet:
        return program._sets[program._a[pc]].matches(
          _text.codeUnitAt(pos),
          _folded[pos],
          _other[pos],
        );
    }
    return false;
  }

  /// Follows every instruction that consumes nothing from [pc] at [pos],
  /// depth first in priority order, and appends the threads that wait on a
  /// unit (or the match) to the list.
  void _add(
    List<int> pcs,
    List<Int32List> slotsOut,
    int pc,
    int pos,
    Int32List slots,
  ) {
    final program = _program;
    final ops = program._ops;
    final a = program._a;
    final stride = program._depth + 1;
    _stackPc.add(pc);
    _stackSlots.add(slots);
    while (_stackPc.isNotEmpty) {
      final at = _stackPc.removeLast();
      var held = _stackSlots.removeLast();
      if (++_steps > _budget) {
        _ranOut = true;
        _stackPc.clear();
        _stackSlots.clear();
        return;
      }
      final key = stride == 1 ? at : at * stride + _openAt(at, held, pos);
      if (_visited[key] == _generation) continue;
      _visited[key] = _generation;
      switch (ops[at]) {
        case _opJump:
          _push(a[at], held);
        case _opSplit:
          _push(program._b[at], held);
          _push(a[at], held);
        case _opSave || _opMark:
          held = _copy(held)..[a[at]] = pos;
          _push(at + 1, held);
        case _opClear:
          final to = program._b[at];
          for (var s = a[at]; s < to; s++) {
            if (held[s] != -1) {
              held = _copy(held)..fillRange(a[at], to, -1);
              break;
            }
          }
          _push(at + 1, held);
        case _opCheck:
          if (held[a[at]] != pos) _push(at + 1, held);
        case _opAssert:
          if (_holds(a[at], pos)) _push(at + 1, held);
        default:
          pcs.add(at);
          slotsOut.add(held);
      }
    }
  }

  void _push(int pc, Int32List slots) {
    _stackPc.add(pc);
    _stackSlots.add(slots);
  }

  Int32List _copy(Int32List slots) {
    _steps += slots.length >> 4;
    return Int32List.fromList(slots);
  }

  /// How many of the repeats around [pc], innermost first, began their
  /// iteration at [pos] — all a thread's future depends on beyond its
  /// instruction, since an iteration's start only ever matters when it is
  /// the current position. Starts grow inward, so these are the innermost.
  int _openAt(int pc, Int32List slots, int pos) {
    final chain = _program._chains[_program._chainOf[pc]];
    var open = 0;
    for (var j = chain.length - 1; j >= 0 && slots[chain[j]] == pos; j--) {
      open++;
    }
    return open;
  }

  bool _holds(int kind, int pos) {
    switch (kind) {
      case _lineStart:
        return pos == 0 || _isLineEnd(_text.codeUnitAt(pos - 1));
      case _lineEnd:
        return pos == _length || _isLineEnd(_text.codeUnitAt(pos));
    }
    final before = pos > 0 && _isWord(_text.codeUnitAt(pos - 1));
    final after = pos < _length && _isWord(_text.codeUnitAt(pos));
    return (before != after) == (kind == _wordEdge);
  }
}
