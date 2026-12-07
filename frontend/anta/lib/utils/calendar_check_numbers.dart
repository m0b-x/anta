import '../constants/calendar_check_metrics.dart';
import '../models/calendar_check.dart';
import '../services/folder_search_service.dart';
import 'calendar_check_pattern.dart';
import 'lru_cache.dart';

export 'calendar_check_pattern.dart' show CheckPattern, CheckPatternProblem;

/// Reads the numbers of a `number` rule from an occurrence's text (B, I;
/// record §4.5), memoised per (mode, key, text) across every reader.
final class CheckNumberReader {
  final CheckNumber number;

  /// What stops [number] from being read — an empty key, or a pattern the
  /// guard refuses; such a reader reads nothing.
  final CheckPatternProblem? problem;

  /// Label mode's expression: the app's own, so Dart's engine runs it.
  final RegExp? _regExp;

  /// Pattern mode's program: the owner's, so the app's matcher runs it.
  final CheckPatternProgram? _program;

  CheckNumberReader._(this.number, this.problem, this._regExp, this._program);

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
      return CheckNumberReader._(
        number,
        CheckPattern.problemOf(number.key),
        null,
        CheckPattern.programOf(number.key),
      );
    }
    final label = normalizeForSearch(number.key.trim());
    if (label.isEmpty) {
      return CheckNumberReader._(number, CheckPatternProblem.empty, null, null);
    }
    final escaped = RegExp.escape(label);
    // No two neighbouring repeats here can take the same characters, so a
    // failed attempt costs one pass; form B starts only where a digit run
    // does, since a start inside one never matches where the run's own
    // start did not — and on a text of digits every start would rescan the
    // rest of the run.
    final RegExp regExp;
    try {
      regExp = RegExp(
        '(?<![\\p{L}\\p{N}])$escaped(?:\\s*[:=\\-–]\\s*|\\s+)'
        '(${CheckNumbers.numberSource})'
        '|(?<!\\d)(${CheckNumbers.numberSource})\\s*$escaped'
        '(?![\\p{L}\\p{N}])',
        unicode: true,
      );
    } on FormatException {
      return CheckNumberReader._(
        number,
        CheckPatternProblem.invalid,
        null,
        null,
      );
    }
    return CheckNumberReader._(number, null, regExp, null);
  }

  static final LruCache<(CheckNumberMode, String, String), _Value> _cache =
      LruCache(maxSize: CheckMetrics.numberCacheSize);

  /// The value of an occurrence whose text is [text]: the sum of its
  /// matches, or null with none — and always null for a reader with a
  /// [problem], or for a text the pattern ran out of budget on, since a
  /// partial sum would undercount without saying so. Only the first
  /// `CheckMetrics.scanMaxChars` are read.
  num? valueOf(String? text) {
    final regExp = _regExp;
    final program = _program;
    if ((regExp == null && program == null) || text == null || text.isEmpty) {
      return null;
    }
    final scanned = text.length > CheckMetrics.scanMaxChars
        ? text.substring(0, CheckMetrics.scanMaxChars)
        : text;
    final key = (number.mode, number.key, scanned);
    final cached = _cache.get(key);
    if (cached != null) return cached.value;
    final value = regExp != null
        ? _labelled(regExp, normalizeForSearch(scanned))
        : _patterned(program!, removeDiacritics(scanned));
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

  /// Each match's number is read from the first group that took part in it
  /// — so `\d+ (?:a(\d+)|b(\d+))` reads 7 from `3 b7` — else from the whole
  /// match. [text] arrives with its accents folded (AL), as the program's
  /// literals were; digits and separators never fold, so the number reads
  /// the same.
  static num? _patterned(CheckPatternProgram program, String text) {
    final scan = program.scan(text);
    if (scan.ranOut) return null;
    num? sum;
    for (final match in scan.matches) {
      var start = match.start;
      var end = match.end;
      for (var group = 1; group <= program.groupCount; group++) {
        if (match.startOf(group) >= 0) {
          start = match.startOf(group);
          end = match.endOf(group);
          break;
        }
      }
      final value = CheckNumbers.firstIn(text.substring(start, end));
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
