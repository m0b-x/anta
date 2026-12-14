import '../constants/chart_metrics.dart';
import 'note_chart_dates.dart';

/// Why a chart's date format is not read (`docs/note-charts-roadmap.md` §11,
/// BT).
enum NoteChartDateProblem {
  empty,
  tooLong,

  /// A letter other than `d`, `M` and `y`, or a run of one of them the
  /// grammar has no part for (`ddd`, `y`, `MMMMM`).
  unknownLetter,
  missingDay,
  missingMonth,
  missingYear,

  /// A second day, month or year.
  repeated,

  /// Two numeric parts with nothing between them (`ddMMyyyy`): where one
  /// ends would be a guess.
  touching,
}

/// What [NoteChartDateFormat.compile] makes of a format: the format, or why
/// there is none.
typedef CompiledNoteChartDateFormat = ({
  NoteChartDateFormat? format,
  NoteChartDateProblem? problem,
});

/// How a chart's dates are written (§11, BR–BT): one day, one month and one
/// year in an order and with the characters between them a person chose. A
/// chart with a format reads only its matches as dates (BS).
///
/// Pure and free of `intl`: the reader runs on an isolate, and the grammar is
/// small enough to say in one line of help.
final class NoteChartDateFormat {
  /// The format as it was compiled, outer blanks trimmed.
  final String source;

  final List<_Part> _parts;

  const NoteChartDateFormat._(this.source, this._parts);

  /// The formats the Dates sheet offers, in its order (§11.2).
  static const List<String> premade = [
    'dd.MM.yyyy',
    'dd.MM.yy',
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
    'd MMMM yyyy',
    'MMMM d, yyyy',
  ];

  /// [format] compiled, or the first problem it has: [empty] and [tooLong]
  /// first, then an unknown letter or a repeated part left to right, then a
  /// missing day, month or year, then two numeric parts touching. Never
  /// throws.
  ///
  /// The outer blanks are not part of the format: a blank in front of the
  /// day would ask for one in front of every date, which nobody means.
  static CompiledNoteChartDateFormat compile(String format) {
    final text = format.trim();
    if (text.isEmpty) {
      return (format: null, problem: NoteChartDateProblem.empty);
    }
    if (text.length > ChartMetrics.dateFormatMaxLength) {
      return (format: null, problem: NoteChartDateProblem.tooLong);
    }
    final parts = <_Part>[];
    final literal = StringBuffer();
    void closeLiteral() {
      if (literal.isEmpty) return;
      parts.add(_Part.literal(literal.toString()));
      literal.clear();
    }

    var day = false;
    var month = false;
    var year = false;
    var at = 0;
    while (at < text.length) {
      final unit = text.codeUnitAt(at);
      if (unit == _kSpace || unit == _kTab) {
        closeLiteral();
        while (at < text.length &&
            (text.codeUnitAt(at) == _kSpace || text.codeUnitAt(at) == _kTab)) {
          at++;
        }
        parts.add(const _Part(_Kind.blank));
        continue;
      }
      if (!_letter.hasMatch(text[at])) {
        literal.writeCharCode(unit);
        at++;
        continue;
      }
      closeLiteral();
      var end = at;
      while (end < text.length && text.codeUnitAt(end) == unit) {
        end++;
      }
      final width = end - at;
      final kind = switch ((unit, width)) {
        (_kD, 1 || 2) => _Kind.day,
        (_kM, 1 || 2) => _Kind.month,
        (_kM, 3 || 4) => _Kind.monthName,
        (_kY, 2) => _Kind.shortYear,
        (_kY, 4) => _Kind.year,
        _ => null,
      };
      if (kind == null) {
        return (format: null, problem: NoteChartDateProblem.unknownLetter);
      }
      final bool seen;
      switch (kind) {
        case _Kind.day:
          seen = day;
          day = true;
        case _Kind.month || _Kind.monthName:
          seen = month;
          month = true;
        default:
          seen = year;
          year = true;
      }
      if (seen) return (format: null, problem: NoteChartDateProblem.repeated);
      parts.add(_Part(kind, width: width));
      at = end;
    }
    closeLiteral();
    if (!day) return (format: null, problem: NoteChartDateProblem.missingDay);
    if (!month) {
      return (format: null, problem: NoteChartDateProblem.missingMonth);
    }
    if (!year) return (format: null, problem: NoteChartDateProblem.missingYear);
    for (var i = 1; i < parts.length; i++) {
      if (parts[i - 1].endsWithDigit && parts[i].startsWithDigit) {
        return (format: null, problem: NoteChartDateProblem.touching);
      }
    }
    return (
      format: NoteChartDateFormat._(text, List.unmodifiable(parts)),
      problem: null,
    );
  }

  /// Whether a match of this format can begin at a unit [unit] of a folded
  /// line: a cheap test before [matchAt], which [NoteChartDates.findIn] asks
  /// at every unit.
  bool mayStartWith(int unit) {
    final first = _parts.first;
    return switch (first.kind) {
      _Kind.monthName => unit >= 0x61 && unit <= 0x7A,
      _Kind.literal => unit == first.text!.codeUnitAt(0),
      _Kind.blank => false,
      _ => unit >= 0x30 && unit <= 0x39,
    };
  }

  /// The date this format reads at [start] of [folded], or null (§11.2).
  ///
  /// It reads generously (BT): a `d` or `dd` takes one digit or two, and so
  /// does `M` or `MM`; a month's name is any of the names §4.3 knows, long
  /// or short, in English, German or Romanian, whichever of `MMM` and
  /// `MMMM` is written, and a short name may end in `.`, as may a numeric
  /// day the format follows with a blank; a blank takes one blank or
  /// several. Nothing is swapped: a reading that is no real day is
  /// no date. The edges are §4.3's, and a format that opens on its year may
  /// be followed by `T` and a time, as a year-first date is.
  NoteChartDate? matchAt(String folded, int start) {
    int? dayOfMonth;
    int? month;
    int? year;
    var at = start;
    final n = folded.length;
    for (var i = 0; i < _parts.length; i++) {
      final part = _parts[i];
      switch (part.kind) {
        case _Kind.day || _Kind.month || _Kind.shortYear || _Kind.year:
          var end = at;
          while (end < n && _isDigit(folded.codeUnitAt(end))) {
            end++;
          }
          final width = end - at;
          final fits = switch (part.kind) {
            _Kind.shortYear => width == 2,
            _Kind.year => width == 4,
            _ => width == 1 || width == 2,
          };
          if (!fits) return null;
          final value = int.parse(folded.substring(at, end));
          switch (part.kind) {
            case _Kind.day:
              dayOfMonth = value;
            case _Kind.month:
              month = value;
            case _Kind.shortYear:
              year = 2000 + value;
            default:
              year = value;
          }
          at = end;
          // A day's own `.` before a blank the format writes: German's
          // `13. Dezember 2026` under `d MMMM yyyy`.
          if (part.kind == _Kind.day &&
              at < n &&
              folded.codeUnitAt(at) == _kDot &&
              i + 1 < _parts.length &&
              _parts[i + 1].kind == _Kind.blank) {
            at++;
          }
        case _Kind.monthName:
          var end = at;
          while (end < n &&
              folded.codeUnitAt(end) >= 0x61 &&
              folded.codeUnitAt(end) <= 0x7A) {
            end++;
          }
          month = NoteChartDates.monthNamed(folded.substring(at, end));
          if (month == null) return null;
          at = end;
          // A short name's own `.`, unless the format writes one there.
          if (at < n && folded.codeUnitAt(at) == _kDot && !_nextIsDot(i)) {
            at++;
          }
        case _Kind.blank:
          var end = at;
          while (end < n &&
              (folded.codeUnitAt(end) == _kSpace ||
                  folded.codeUnitAt(end) == _kTab)) {
            end++;
          }
          if (end == at) return null;
          at = end;
        case _Kind.literal:
          if (!folded.startsWith(part.text!, at)) return null;
          at += part.text!.length;
      }
    }
    final day = NoteChartDates.civilDay(year!, month!, dayOfMonth!);
    if (day == null) return null;
    final yearFirst =
        _parts.first.kind == _Kind.year || _parts.first.kind == _Kind.shortYear;
    if (!NoteChartDates.edgesClear(folded, start, at, allowTime: yearFirst)) {
      return null;
    }
    return (start: start, end: at, day: day);
  }

  /// The day [year]-[month]-[day] as this format writes it — what the Dates
  /// sheet shows as an example, so it is always a date [matchAt] reads back.
  ///
  /// `d` and `M` are unpadded, `dd` and `MM` two digits; `MMM` takes
  /// [monthName]'s short name, `MMMM` its long one, which the caller gives
  /// in the app's language since this file stays free of `intl`. A short
  /// name's own `.` is dropped where the format writes a `.` next, as
  /// [matchAt] leaves it to the format there; a blank is one space.
  String write(
    int year,
    int month,
    int day, {
    required String Function(int month, {required bool long}) monthName,
  }) {
    final out = StringBuffer();
    for (var i = 0; i < _parts.length; i++) {
      final part = _parts[i];
      switch (part.kind) {
        case _Kind.day:
          out.write(_padded(day, part.width));
        case _Kind.month:
          out.write(_padded(month, part.width));
        case _Kind.monthName:
          var name = monthName(month, long: part.width == 4);
          if (_nextIsDot(i) && name.endsWith('.')) {
            name = name.substring(0, name.length - 1);
          }
          out.write(name);
        case _Kind.shortYear:
          out.write(_padded(year % 100, 2));
        case _Kind.year:
          out.write(_padded(year, 4));
        case _Kind.blank:
          out.write(' ');
        case _Kind.literal:
          out.write(part.text);
      }
    }
    return out.toString();
  }

  static String _padded(int value, int width) =>
      value.toString().padLeft(width, '0');

  bool _nextIsDot(int index) {
    if (index + 1 >= _parts.length) return false;
    final next = _parts[index + 1];
    return next.kind == _Kind.literal && next.text!.codeUnitAt(0) == _kDot;
  }

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  static bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

  static const int _kSpace = 0x20;
  static const int _kTab = 0x09;
  static const int _kDot = 0x2E;
  static const int _kD = 0x64;
  static const int _kM = 0x4D;
  static const int _kY = 0x79;
}

enum _Kind { day, month, monthName, shortYear, year, blank, literal }

/// One part of a compiled format; [text] is a literal's characters, [width]
/// how many letters wrote a day, month or year part.
final class _Part {
  final _Kind kind;
  final String? text;
  final int width;

  const _Part(this.kind, {this.width = 0}) : text = null;

  const _Part.literal(String this.text) : kind = _Kind.literal, width = 0;

  bool get _numeric =>
      kind == _Kind.day ||
      kind == _Kind.month ||
      kind == _Kind.shortYear ||
      kind == _Kind.year;

  bool get startsWithDigit =>
      _numeric || (kind == _Kind.literal && _digit(text!.codeUnitAt(0)));

  bool get endsWithDigit =>
      _numeric ||
      (kind == _Kind.literal && _digit(text!.codeUnitAt(text!.length - 1)));

  static bool _digit(int unit) => unit >= 0x30 && unit <= 0x39;
}
