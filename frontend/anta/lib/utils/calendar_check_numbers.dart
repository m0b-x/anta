import '../constants/calendar_check_metrics.dart';
import '../models/calendar_check.dart';
import '../services/folder_search_service.dart';
import 'lru_cache.dart';

/// Why a custom pattern is not run (K).
enum CheckPatternProblem { empty, tooLong, invalid, tooSlow }

/// The guard a custom pattern passes before it runs (K): Dart's engine
/// backtracks, and the forms refused here are the ones that take minutes on
/// a short text.
abstract final class CheckPattern {
  /// What stops [pattern] from running, or null when it may: empty; longer
  /// than `CheckMetrics.patternMaxLength`; not compiling; or, from one scan
  /// that skips escapes and character classes, a group holding a repeat or
  /// a `|` that is itself repeated, a back-reference, or more than
  /// `CheckMetrics.patternMaxRepeats` unbounded repeats.
  static CheckPatternProblem? problemOf(String pattern) {
    if (pattern.isEmpty) return CheckPatternProblem.empty;
    if (pattern.length > CheckMetrics.patternMaxLength) {
      return CheckPatternProblem.tooLong;
    }
    try {
      RegExp(pattern, caseSensitive: false, multiLine: true, unicode: true);
    } on FormatException {
      return CheckPatternProblem.invalid;
    }
    return _isSlow(pattern) ? CheckPatternProblem.tooSlow : null;
  }

  static bool _isSlow(String p) {
    // Per open group: whether it holds a repeat, whether it holds a `|`.
    final groups = <({bool repeat, bool alt})>[(repeat: false, alt: false)];
    var unbounded = 0;
    var i = 0;
    void mark({bool repeat = false, bool alt = false}) {
      final top = groups.removeLast();
      groups.add((repeat: top.repeat || repeat, alt: top.alt || alt));
    }

    while (i < p.length) {
      final c = p[i];
      if (c == r'\') {
        if (i + 1 < p.length) {
          final n = p[i + 1];
          if (RegExp(r'[1-9]').hasMatch(n) || n == 'k') return true;
        }
        i += 2;
        i = _quantified(p, i, onRepeat: mark, onUnbounded: () => unbounded++);
        continue;
      }
      if (c == '[') {
        i = _classEnd(p, i);
        i = _quantified(p, i, onRepeat: mark, onUnbounded: () => unbounded++);
        continue;
      }
      if (c == '(') {
        groups.add((repeat: false, alt: false));
        i = _groupBodyStart(p, i);
        continue;
      }
      if (c == ')') {
        final inner = groups.length > 1
            ? groups.removeLast()
            : (repeat: false, alt: false);
        var repeated = false;
        i = _quantified(
          p,
          i + 1,
          onRepeat: ({bool repeat = false, bool alt = false}) {
            repeated = true;
            mark(repeat: true);
          },
          onUnbounded: () => unbounded++,
        );
        if (repeated && (inner.repeat || inner.alt)) return true;
        // A group's repeats and alternatives are its parent's too, so a
        // repeat two groups out still sees them.
        mark(repeat: inner.repeat, alt: inner.alt);
        if (unbounded > CheckMetrics.patternMaxRepeats) return true;
        continue;
      }
      if (c == '|') {
        mark(alt: true);
        i++;
        continue;
      }
      i = _quantified(p, i + 1, onRepeat: mark, onUnbounded: () => unbounded++);
      if (unbounded > CheckMetrics.patternMaxRepeats) return true;
    }
    return unbounded > CheckMetrics.patternMaxRepeats;
  }

  /// Past a `(` and its `?:`, `?=`, `?!`, `?<=`, `?<!` or `?<name>` prefix.
  static int _groupBodyStart(String p, int open) {
    var i = open + 1;
    if (i >= p.length || p[i] != '?') return i;
    i++;
    if (i < p.length && p[i] == '<') {
      i++;
      if (i < p.length && (p[i] == '=' || p[i] == '!')) return i + 1;
      final close = p.indexOf('>', i);
      return close < 0 ? p.length : close + 1;
    }
    return i + 1;
  }

  /// Past the character class opening at [open], escapes inside it skipped.
  static int _classEnd(String p, int open) {
    var i = open + 1;
    if (i < p.length && p[i] == '^') i++;
    if (i < p.length && p[i] == ']') i++;
    while (i < p.length && p[i] != ']') {
      i += p[i] == r'\' ? 2 : 1;
    }
    return i + 1;
  }

  static final RegExp _braces = RegExp(r'\{(\d+)(,(\d*))?\}');

  /// Reads the quantifier at [i], if any, and returns the index past it (and
  /// past a lazy `?`). A repeat is `*`, `+`, `{n,}` or `{n,m}` with m > 1;
  /// unbounded is `*`, `+` and `{n,}`.
  static int _quantified(
    String p,
    int i, {
    required void Function({bool repeat, bool alt}) onRepeat,
    required void Function() onUnbounded,
  }) {
    if (i >= p.length) return i;
    final c = p[i];
    var end = i;
    if (c == '*' || c == '+') {
      onRepeat(repeat: true);
      onUnbounded();
      end = i + 1;
    } else if (c == '?') {
      end = i + 1;
    } else if (c == '{') {
      final match = _braces.matchAsPrefix(p, i);
      if (match == null) return i;
      final hasComma = match.group(2) != null;
      final max = match.group(3);
      if (hasComma && (max == null || max.isEmpty)) {
        onRepeat(repeat: true);
        onUnbounded();
      } else if (hasComma && int.parse(max!) > 1) {
        onRepeat(repeat: true);
      }
      end = match.end;
    } else {
      return i;
    }
    return end < p.length && p[end] == '?' ? end + 1 : end;
  }
}

/// Reads the numbers of a `number` rule from an occurrence's text (B, I;
/// record §4.5), memoised per (mode, key, text) across every reader.
final class CheckNumberReader {
  final CheckNumber number;

  /// What stops [number] from being read — an empty key, or a pattern the
  /// guard refuses; such a reader reads nothing.
  final CheckPatternProblem? problem;

  final RegExp? _regExp;

  CheckNumberReader._(this.number, this.problem, this._regExp);

  static final LruCache<CheckNumber, CheckNumberReader> _readers = LruCache(
    maxSize: CheckMetrics.maxChecks * CheckMetrics.maxRules,
  );

  /// The reader of [number], compiled once however many periods ask.
  static CheckNumberReader of(CheckNumber number) {
    final cached = _readers.get(number);
    if (cached != null) return cached;
    final reader = CheckNumberReader(number);
    _readers.put(number, reader);
    return reader;
  }

  factory CheckNumberReader(CheckNumber number) {
    if (number.mode == CheckNumberMode.pattern) {
      final problem = CheckPattern.problemOf(number.key);
      return CheckNumberReader._(
        number,
        problem,
        problem != null
            ? null
            : RegExp(
                number.key,
                caseSensitive: false,
                multiLine: true,
                unicode: true,
              ),
      );
    }
    final label = normalizeForSearch(number.key.trim());
    if (label.isEmpty) {
      return CheckNumberReader._(number, CheckPatternProblem.empty, null);
    }
    final escaped = RegExp.escape(label);
    return CheckNumberReader._(
      number,
      null,
      RegExp(
        '(?<![\\p{L}\\p{N}])$escaped(?:\\s*[:=\\-–]\\s*|\\s+)'
        '(${CheckNumbers.numberSource})'
        '|(${CheckNumbers.numberSource})\\s*$escaped(?![\\p{L}\\p{N}])',
        unicode: true,
      ),
    );
  }

  static final LruCache<(CheckNumberMode, String, String), _Value> _cache =
      LruCache(maxSize: CheckMetrics.numberCacheSize);

  /// The value of an occurrence whose text is [text]: the sum of its
  /// matches, or null with none — and always null for a reader with a
  /// [problem]. Only the first `CheckMetrics.scanMaxChars` are read.
  num? valueOf(String? text) {
    final regExp = _regExp;
    if (regExp == null || text == null || text.isEmpty) return null;
    final scanned = text.length > CheckMetrics.scanMaxChars
        ? text.substring(0, CheckMetrics.scanMaxChars)
        : text;
    final key = (number.mode, number.key, scanned);
    final cached = _cache.get(key);
    if (cached != null) return cached.value;
    final value = number.mode == CheckNumberMode.label
        ? _labelled(regExp, normalizeForSearch(scanned))
        : _patterned(regExp, scanned);
    _cache.put(key, _Value(value));
    return value;
  }

  static num? _labelled(RegExp regExp, String folded) {
    num? sum;
    for (final match in regExp.allMatches(folded)) {
      final digits = match.group(1) ?? match.group(2);
      if (digits == null) continue;
      sum = (sum ?? 0) + CheckNumbers.parse(digits);
    }
    return sum;
  }

  static num? _patterned(RegExp regExp, String text) {
    num? sum;
    for (final match in regExp.allMatches(text)) {
      final within = match.groupCount > 0 && match.group(1) != null
          ? match.group(1)!
          : match.group(0)!;
      final value = CheckNumbers.firstIn(within);
      if (value == null) continue;
      sum = (sum ?? 0) + value;
    }
    return sum;
  }
}

/// The cache's box: [LruCache] cannot store a null, and "no value" is an
/// answer worth keeping.
final class _Value {
  final num? value;

  const _Value(this.value);
}

/// The number grammar (§4.5): digits with an optional decimal part, no
/// sign. A `.` or `,` followed by exactly three digits groups thousands
/// (`10,000`, `10.000`, `1.234,5`); otherwise the last `.` or `,` is the
/// decimal mark (`35,5`, `35.5`).
abstract final class CheckNumbers {
  /// The grammar as a regular expression source, with no group of its own.
  static const String numberSource = r'\d+(?:[.,]\d{3}(?!\d))*(?:[.,]\d+)?';

  static final RegExp _number = RegExp(numberSource);

  /// [digits] — one match of [numberSource] — as a number.
  static num parse(String digits) {
    final parts = digits.split(RegExp('[.,]'));
    if (parts.length > 1 && parts.last.length != 3) {
      final whole = parts.sublist(0, parts.length - 1).join();
      return double.parse('$whole.${parts.last}');
    }
    return num.parse(parts.join());
  }

  /// The first number in [text], or null.
  static num? firstIn(String text) {
    final match = _number.firstMatch(text);
    return match == null ? null : parse(match.group(0)!);
  }
}
