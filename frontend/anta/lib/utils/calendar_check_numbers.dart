import 'package:flutter/foundation.dart' show visibleForTesting;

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

  /// An empty key, or a pattern the guard refuses: the shape of [number].
  final CheckPatternProblem? _shape;

  /// Label mode's expression: the app's own, so Dart's engine runs it.
  final RegExp? _regExp;

  /// Pattern mode's program: the owner's, so the app's matcher runs it.
  final CheckPatternProgram? _program;

  CheckNumberReader._(this.number, this._shape, this._regExp, this._program);

  /// What stops [number] from being read, and its check from being judged:
  /// an empty key, a pattern the guard refuses, or a pattern spent for the
  /// session — one that ran out of budget on `CheckMetrics.patternRanOutLimit`
  /// texts (AW). A reader with a problem reads nothing.
  CheckPatternProblem? get problem =>
      _shape ?? (_spent ? CheckPatternProblem.ranOut : null);

  bool get _spent =>
      _program != null &&
      (_ranOut.get(number.key)?.length ?? 0) >= CheckMetrics.patternRanOutLimit;

  /// The distinct texts each pattern ran out on this session, up to the
  /// limit, by the pattern itself (AW): every reader of one pattern shares
  /// them, whatever the rule makes of the numbers, and they outlive the
  /// reader and the program, both of which their own caches may drop. A
  /// text counts whenever a check's read answers its ran-out reading,
  /// computed or remembered, so what a pattern is judged to be follows from
  /// the texts read and never from which of them the cache already held; it
  /// counts by what was scanned of it, its first `CheckMetrics.scanMaxChars`
  /// (AY). Texts this drops — a forgiveness, or this bound pushing a pattern
  /// out — move [spentRevision], so the verdicts judged while they counted
  /// are judged again and their texts, remembered, count again.
  static final LruCache<String, Set<String>> _ranOut = LruCache(
    maxSize: CheckMetrics.maxChecks * CheckMetrics.maxRules,
  );

  /// Counts [text] among those the pattern ran out on; the one that reaches
  /// the limit spends it.
  void _ranOutOn(String text) {
    var texts = _ranOut.get(number.key);
    if (texts == null) {
      // A set is made only to hold a text, so the one this pushes out held
      // some.
      if (_ranOut.length >= _ranOut.maxSize) _spentRevision++;
      texts = <String>{};
      _ranOut.put(number.key, texts);
    }
    if (texts.length >= CheckMetrics.patternRanOutLimit) return;
    final scanned = text.length > CheckMetrics.scanMaxChars
        ? text.substring(0, CheckMetrics.scanMaxChars)
        : text;
    if (texts.add(scanned) && texts.length == CheckMetrics.patternRanOutLimit) {
      _spentRevision++;
    }
  }

  /// Moves whenever a pattern becomes spent and whenever counted texts are
  /// dropped (AY), so a memo of verdicts can key on it: a verdict judged
  /// while a text counted is never kept past the moment it stops counting.
  static int get spentRevision => _spentRevision;
  static int _spentRevision = 0;

  /// Forgets the texts the pattern ran out on, so a check spent this session
  /// is judged again — once its preview reads clean, after its texts or its
  /// pattern were fixed — and moves [spentRevision] when there were any, so
  /// a year judged while they counted is judged again too. Texts it still
  /// runs out on count again as they are read, at no cost: their readings
  /// are remembered.
  void forgive() {
    if (_program == null) return;
    final texts = _ranOut.remove(number.key);
    if (texts != null && texts.isNotEmpty) _spentRevision++;
  }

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
    final regExp = CheckNumbers.labelExpression(label);
    if (regExp == null) {
      return CheckNumberReader._(
        number,
        CheckPatternProblem.invalid,
        null,
        null,
      );
    }
    return CheckNumberReader._(number, null, regExp, null);
  }

  /// Every reading, out of budget included, by (mode, key, text) across
  /// every reader (AT): a pass over a check's history asks for each text
  /// again, and a pattern that runs out costs its whole budget each time it
  /// is asked. The text in a key is always the caller's own string, cut or
  /// not, so the cache holds references to texts the app holds anyway and
  /// never a copy; two long texts that differ only past the cut are two
  /// entries with one reading.
  static final LruCache<(CheckNumberMode, String, String), CheckReading>
  _cache = LruCache(maxSize: CheckMetrics.numberCacheSize);

  /// Readings computed rather than found in the cache, for a test to prove
  /// what the cache keeps.
  @visibleForTesting
  static int computedForTesting = 0;

  /// Empties the cache and the counts shared by every reader, so a test
  /// starts from none.
  @visibleForTesting
  static void resetForTesting() {
    _cache.clear();
    _ranOut.clear();
    _spentRevision = 0;
    computedForTesting = 0;
    _putAside = 0;
    _asked = 0;
    _over = null;
    _scannedInSlice = false;
  }

  /// Runs [read]; while it runs, a text not read before is scanned only until
  /// [over] answers true — and the first such text regardless, so every slice
  /// gets further (AZ). A text left unread reads as [CheckReading.unread] and
  /// is not remembered: the caller asks again in a later slice, when all
  /// that was scanned is. [over] is the caller's clock, never the reader's,
  /// so a read made outside a slice stays a pure function of its texts.
  static CheckSlice<T> slice<T>(bool Function() over, T Function() read) {
    assert(_over == null, 'a slice inside a slice');
    final aside = _putAside;
    final asked = _asked;
    _over = over;
    _scannedInSlice = false;
    try {
      final value = read();
      return CheckSlice._(
        value,
        complete: _putAside == aside,
        reads: _asked - asked,
      );
    } finally {
      _over = null;
      _scannedInSlice = false;
    }
  }

  /// Moves whenever a text is left unread by a slice, so a memo can tell an
  /// answer made of every text from one made around a gap.
  static int get putAside => _putAside;
  static int _putAside = 0;

  /// Readings asked of the cache so far, for [CheckSlice.reads].
  static int _asked = 0;

  /// The running slice's allowance, and whether it has scanned a text yet.
  static bool Function()? _over;
  static bool _scannedInSlice = false;

  /// The value of an occurrence whose text is [text] ([read]'s value).
  num? valueOf(String? text) => read(text).value;

  /// The reading of an occurrence whose text is [text]: the sum of its
  /// matches, or no value with none — and always no value for a reader
  /// with a [problem], or for a text the pattern ran out of budget on,
  /// which says so, since a partial sum would undercount without saying so.
  /// Only the first `CheckMetrics.scanMaxChars` are read.
  ///
  /// A spent pattern (AW) answers what it already read and runs out on any
  /// other text without scanning it; that answer is not kept, since nothing
  /// was read. [always] is a probe — the number sheet's preview, which is
  /// how a fixed pattern or fixed texts earn [forgive]: it scans regardless
  /// of the spent state and remembers what it read, but counts no text and
  /// takes no place in the count (AY), or every draft typed there would
  /// spend the pattern or push another out. Inside a [slice], a text not
  /// read before may be left [CheckReading.unread] (AZ), [always] or not.
  CheckReading read(String? text, {bool always = false}) {
    final regExp = _regExp;
    final program = _program;
    if ((regExp == null && program == null) || text == null || text.isEmpty) {
      return CheckReading.none;
    }
    _asked++;
    final key = (number.mode, number.key, text);
    final cached = _cache.get(key);
    if (cached != null) {
      if (cached.ranOut && !always) _ranOutOn(text);
      return cached;
    }
    if (!always && _spent) return CheckReading.outOfBudget;
    final over = _over;
    if (over != null) {
      if (_scannedInSlice && over()) {
        _putAside++;
        return CheckReading.unread;
      }
      _scannedInSlice = true;
    }
    computedForTesting++;
    final scanned = text.length > CheckMetrics.scanMaxChars
        ? text.substring(0, CheckMetrics.scanMaxChars)
        : text;
    final reading = regExp != null
        ? CheckReading(_labelled(regExp, normalizeForSearch(scanned)))
        : _patterned(program!, removeDiacritics(scanned));
    if (reading.ranOut && !always) _ranOutOn(text);
    _cache.put(key, reading);
    return reading;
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
  /// and holds a number (AV) — so `\d+ (?:a(\d+)|b(\d+))` reads 7 from
  /// `3 b7` and `(km)\s*(\d+)` reads 12 from `km 12` — else from the whole
  /// match; a match with no number anywhere is no match. [text] arrives
  /// with its accents folded (AL), as the program's literals were; digits
  /// and separators never fold, so the number reads the same.
  static CheckReading _patterned(CheckPatternProgram program, String text) {
    final scan = program.scan(text);
    if (scan.ranOut) return CheckReading.outOfBudget;
    num? sum;
    for (final match in scan.matches) {
      num? value;
      for (var group = 1; group <= program.groupCount; group++) {
        if (match.startOf(group) < 0) continue;
        value = CheckNumbers.firstIn(
          text.substring(match.startOf(group), match.endOf(group)),
        );
        if (value != null) break;
      }
      value ??= CheckNumbers.firstIn(text.substring(match.start, match.end));
      if (value == null) continue;
      sum = (sum ?? 0) + value;
    }
    return CheckReading(sum);
  }
}

/// What a text gives a `number` rule: a value, no value, no value because
/// a custom pattern ran out of budget on it (AT) — which lets a page say
/// that the pattern gave up, where no value alone would read as a text
/// that holds no number — or, inside a slice, no value because the text
/// was left unread for a later one (AZ).
final class CheckReading {
  final num? value;
  final bool ranOut;

  /// No value because a slice left the text for a later one (AZ): an answer
  /// that holds it is not whole, so nothing may keep it.
  final bool leftUnread;

  const CheckReading(this.value) : ranOut = false, leftUnread = false;

  const CheckReading._outOfBudget()
    : value = null,
      ranOut = true,
      leftUnread = false;

  const CheckReading._unread()
    : value = null,
      ranOut = false,
      leftUnread = true;

  static const CheckReading none = CheckReading(null);

  static const CheckReading outOfBudget = CheckReading._outOfBudget();

  static const CheckReading unread = CheckReading._unread();
}

/// What [CheckNumberReader.slice] answers: the read's [value], whether it
/// is [complete] — no text was left unread, so the value is made of every
/// text — and the [reads] it asked of the reader's cache, remembered,
/// scanned and left alike: the size of the read, which says whether the
/// cache can hold all of it.
final class CheckSlice<T> {
  final T value;
  final bool complete;
  final int reads;

  const CheckSlice._(this.value, {required this.complete, required this.reads});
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

  /// Label mode's expression over [folded] — a label already folded through
  /// `normalizeForSearch` and trimmed, never empty — or null when the
  /// escaped label makes an expression Dart's engine refuses. Each match
  /// holds its digits in group 1 (the label first) or group 2 (the number
  /// first).
  ///
  /// Lives here so a reader that may not share
  /// [CheckNumberReader]'s caches — a note chart's
  /// (`docs/note-charts-roadmap.md` §4.4) — still finds a label exactly as
  /// a check does. [number] is what counts as a number beside it, a source
  /// with no group of its own: a chart's also takes a sign and a leading full
  /// stop, a check's neither.
  static RegExp? labelExpression(
    String folded, {
    String number = numberSource,
  }) {
    final escaped = RegExp.escape(folded);
    // No two neighbouring repeats here can take the same characters, so a
    // failed attempt costs one pass; form B starts only where a digit run
    // does, since a start inside one never matches where the run's own
    // start did not — and on a text of digits every start would rescan the
    // rest of the run.
    try {
      return RegExp(
        '(?<![\\p{L}\\p{N}])$escaped(?:\\s*[:=\\-–]\\s*|\\s+)'
        '($number)'
        '|(?<!\\d)($number)\\s*$escaped'
        '(?![\\p{L}\\p{N}])',
        unicode: true,
      );
    } on FormatException {
      return null;
    }
  }
}
