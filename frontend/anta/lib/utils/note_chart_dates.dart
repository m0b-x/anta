import '../constants/chart_metrics.dart';
import '../models/chart_series_data.dart';
import '../services/folder_search_service.dart';
import 'markdown_callout_syntax.dart';
import 'markdown_chunker.dart';
import 'markdown_line_shape.dart';
import 'markdown_list_syntax.dart';
import 'note_chart_date_format.dart';

/// One date found on a folded line: the span it takes on that line and the
/// civil day it names (`docs/note-charts-roadmap.md` §4.3).
typedef NoteChartDate = ({int start, int end, int day});

/// Which date a note's line carries (§4.3), for the chart reader and for the
/// preview that shows it what a key found.
///
/// Everything here reads a line already folded by [fold]: the fold can change
/// a line's length, so a span of the raw line and a span of the folded one are
/// not the same thing, and the reader blanks what it must blank on the folded
/// line alone.
abstract final class NoteChartDates {
  /// The first and last year a date may name. A note is a log, not a
  /// history: anything outside this is a version, a port or a price.
  static const int minYear = 1970;
  static const int maxYear = 2100;

  /// [line] as every scan of it reads it: folded once through
  /// `normalizeForSearch`, so `Dezember` and `März` read beside `december`
  /// and `marz`, and cut by [_cut].
  static String fold(String line) => _cut(normalizeForSearch(line));

  /// [line] folded as a check's custom pattern is handed its text — accents
  /// folded, case kept — and cut the same way, so a pattern that matched on
  /// the Checks page matches in a chart. The matcher folds case itself; what
  /// this keeps is everything else a class or a literal could depend on.
  static String foldKeepingCase(String line) => _cut(removeDiacritics(line));

  /// [text] cut to [ChartMetrics.lineScanMaxChars] — past that a line is
  /// prose that happens to hold digits, and a date in it is no more a day's
  /// heading than a number in it is a weight.
  ///
  /// The cut backs off a number it would split: `92.5` cut to `92` would be
  /// read as a value of 92, and an invented value is worse than a dropped
  /// one.
  static String _cut(String text) {
    if (text.length <= ChartMetrics.lineScanMaxChars) return text;
    var end = ChartMetrics.lineScanMaxChars;
    if (_isNumberUnit(text.codeUnitAt(end))) {
      while (end > 0 && _isNumberUnit(text.codeUnitAt(end - 1))) {
        end--;
      }
    }
    return text.substring(0, end);
  }

  static bool _isNumberUnit(int unit) =>
      _isDigit(unit) || unit == _kDot || unit == _kComma;

  /// Every date on [folded], left to right and non-overlapping (§4.3, D).
  ///
  /// A date is a real calendar day — its parts survive being built into a
  /// date and read back — between [minYear] and [maxYear], written with a
  /// year, and touching no letter and no digit on either side and no further
  /// separator-and-digit: so `192.168.1.10`, `v1.2.2026` and a rep scheme
  /// `10-10-10` hold none.
  ///
  /// With the chart's [format] only that format's matches are dates (§11,
  /// BS). Without one — "Any date" — a numeric date is day first, the other
  /// reading taken where that is no real day, and a two-digit year, dotted or
  /// with `/`, is read only where the date opens its line (BU): mid-line,
  /// `3/12/20` is more often three sets of twelve at twenty. Dotted, it
  /// takes two digits for the day and for the month too: `3.10.60` opening
  /// a list item is a set.
  static List<NoteChartDate> findIn(
    String folded, {
    NoteChartDateFormat? format,
  }) {
    if (format != null) return _formattedIn(folded, format);
    List<NoteChartDate>? found;
    final n = folded.length;
    var i = 0;
    while (i < n) {
      final unit = folded.codeUnitAt(i);
      final digit = _isDigit(unit);
      if (!digit && !_isLetter(unit)) {
        i++;
        continue;
      }
      // A date never starts inside a word or a number — that is the rule
      // above — so a run already touched on its left is skipped whole, and
      // the scan stays one pass over the line.
      if (i > 0 && _isWordAt(folded, i - 1)) {
        i = _runEnd(folded, i, digit);
        continue;
      }
      final date = digit ? _numericAt(folded, i) : _monthFirstAt(folded, i);
      if (date != null) {
        (found ??= <NoteChartDate>[]).add(date);
        i = date.end;
        continue;
      }
      i = _runEnd(folded, i, digit);
    }
    return found ?? const [];
  }

  /// [findIn] under a chart's own format: the same one pass, a run touched
  /// on its left skipped whole, since the edges rule refuses any start
  /// inside it.
  static List<NoteChartDate> _formattedIn(
    String folded,
    NoteChartDateFormat format,
  ) {
    List<NoteChartDate>? found;
    final n = folded.length;
    var i = 0;
    while (i < n) {
      final unit = folded.codeUnitAt(i);
      final digit = _isDigit(unit);
      final word = digit || _isLetter(unit);
      if (word && i > 0 && _isWordAt(folded, i - 1)) {
        i = _runEnd(folded, i, digit);
        continue;
      }
      if (format.mayStartWith(unit)) {
        final date = format.matchAt(folded, i);
        if (date != null) {
          (found ??= <NoteChartDate>[]).add(date);
          i = date.end;
          continue;
        }
      }
      i = word ? _runEnd(folded, i, digit) : i + 1;
    }
    return found ?? const [];
  }

  /// The first date of [dates] that lies inside `[from, to)`, or null.
  static NoteChartDate? firstWithin(
    List<NoteChartDate> dates,
    int from,
    int to,
  ) {
    for (final date in dates) {
      if (date.start >= from && date.end <= to) return date;
      if (date.start >= to) break;
    }
    return null;
  }

  /// The date that opens [folded] — after its quote markers, then its list
  /// or task marker, then a table's leading pipe and emphasis markers, then
  /// an optional weekday — or null when none does. A
  /// line's own date opens it only there; anywhere else it is that line's
  /// alone and sets no block (§4.3, V).
  ///
  /// A weekday is skipped only when a whole date follows it, and may carry a
  /// `.` and a `,` — the app's `EEE, MMM d, yyyy` writes `So., Dez. 13,
  /// 2026` in German, two units of punctuation after the name. The date is
  /// tried before the weekday, since `mar.` is both Tuesday and March in
  /// Romanian.
  static NoteChartDate? openingDate(String folded, List<NoteChartDate> dates) {
    if (dates.isEmpty) return null;
    final first = dates.first;
    return _opensLineAt(folded, first.start) ? first : null;
  }

  /// Where a two-digit year is read under "Any date" (BU): a date at [at]
  /// that opens [folded] as [openingDate] means it, or, on a heading, one
  /// that starts the heading's text after an optional weekday.
  static bool _opensLineOrHeadingAt(String folded, int at) {
    final heading = MarkdownLineShape.headingAt(folded);
    if (heading == null) return _opensLineAt(folded, at);
    return _opensAt(folded, _blanksEnd(folded, heading.contentStart), at);
  }

  /// Whether a date starting at [at] opens [folded]: after its quote
  /// markers, then a quoted heading's `#` run or its list or task marker,
  /// then a table's leading pipe and emphasis markers, then an optional
  /// weekday.
  static bool _opensLineAt(String folded, int at) {
    final quote = MarkdownCalloutSyntax.quoteMarkers(folded);
    final quoted = _blanksEnd(folded, quote?.contentStart ?? 0);
    // A date that starts the line's content opens it whatever the list
    // grammar makes of the line: `13. Dezember 2026` is German's natural
    // form, and `13. ` is also an ordered-list marker, whose content would
    // begin after the date's own day.
    if (at == quoted || at == _pastMarkers(folded, quoted)) return true;
    var start = quoted;
    final rest = start == 0 ? folded : folded.substring(start);
    // `> ## 13.12.26` is no heading to the date state, which reads headings
    // unquoted, but its date opens the line as an unquoted heading's does.
    final heading = quote == null ? null : MarkdownLineShape.headingAt(rest);
    if (heading != null) {
      start = _blanksEnd(folded, start + heading.contentStart);
    } else {
      final item = MarkdownListSyntax.parse(rest);
      if (item != null) start = _blanksEnd(folded, start + item.contentStart);
    }
    return _opensAt(folded, start, at);
  }

  /// Whether a date at [at] opens the content that starts at [start]: there,
  /// past a table's leading pipe and emphasis markers, or past a weekday
  /// after them.
  static bool _opensAt(String folded, int start, int at) {
    if (at == start) return true;
    final past = _pastMarkers(folded, start);
    return at == past || at == _pastWeekday(folded, past);
  }

  /// Past one table pipe at [start] with the blanks after it, then a run of
  /// emphasis markers: `| 13.12.26 |` and `**13.12.26**` are dated rows,
  /// written the way a note dresses a date up.
  static int _pastMarkers(String folded, int start) {
    var at = start;
    if (at < folded.length && folded.codeUnitAt(at) == _kPipe) {
      at = _blanksEnd(folded, at + 1);
    }
    while (at < folded.length &&
        (folded.codeUnitAt(at) == _kStar ||
            folded.codeUnitAt(at) == _kUnderscore)) {
      at++;
    }
    return at;
  }

  /// Past the weekday that starts at [start], its optional `.` and `,` and
  /// the blanks after them, or `-1` when no weekday starts there.
  static int _pastWeekday(String folded, int start) {
    final nameEnd = _lettersEnd(folded, start);
    if (nameEnd == start) return -1;
    if (!_weekdays.contains(folded.substring(start, nameEnd))) return -1;
    var after = nameEnd;
    if (after < folded.length && folded.codeUnitAt(after) == _kDot) after++;
    if (after < folded.length && folded.codeUnitAt(after) == _kComma) after++;
    return _blanksEnd(folded, after);
  }

  static NoteChartDate? _numericAt(String t, int i) {
    final end = _digitsEnd(t, i);
    final width = end - i;
    if (width == 4) return _yearFirstAt(t, i, end);
    if (width != 1 && width != 2) return null;
    return _dayFirstAt(t, i, end) ?? _monthAfterDayAt(t, i, end);
  }

  /// `2026-12-13`, also with `/` or `.`, optionally followed by `T` and a
  /// time.
  static NoteChartDate? _yearFirstAt(String t, int start, int yearEnd) {
    final n = t.length;
    if (yearEnd >= n) return null;
    final separator = t.codeUnitAt(yearEnd);
    if (!_isSeparator(separator)) return null;
    final monthEnd = _digitsEnd(t, yearEnd + 1);
    final monthWidth = monthEnd - yearEnd - 1;
    if (monthWidth < 1 || monthWidth > 2) return null;
    if (monthEnd >= n || t.codeUnitAt(monthEnd) != separator) return null;
    final dayEnd = _digitsEnd(t, monthEnd + 1);
    final dayWidth = dayEnd - monthEnd - 1;
    if (dayWidth < 1 || dayWidth > 2) return null;
    final day = civilDay(
      int.parse(t.substring(start, yearEnd)),
      int.parse(t.substring(yearEnd + 1, monthEnd)),
      int.parse(t.substring(monthEnd + 1, dayEnd)),
    );
    if (day == null) return null;
    if (!edgesClear(t, start, dayEnd, allowTime: true)) return null;
    return (start: start, end: dayEnd, day: day);
  }

  /// `13.12.2026`, `13/12/2026`, `13-12-2026` and, dotted or with `/`, a
  /// two-digit year read as 20yy where the date opens its line (BU): the
  /// app's own `d/M/yy` and `13.12.26`, the dotted form with two digits for
  /// the day and for the month.
  static NoteChartDate? _dayFirstAt(String t, int start, int firstEnd) {
    final n = t.length;
    if (firstEnd >= n) return null;
    final separator = t.codeUnitAt(firstEnd);
    if (!_isSeparator(separator)) return null;
    final secondEnd = _digitsEnd(t, firstEnd + 1);
    final secondWidth = secondEnd - firstEnd - 1;
    if (secondWidth < 1 || secondWidth > 2) return null;
    if (secondEnd >= n || t.codeUnitAt(secondEnd) != separator) return null;
    final yearEnd = _digitsEnd(t, secondEnd + 1);
    final yearWidth = yearEnd - secondEnd - 1;
    final int year;
    if (yearWidth == 4) {
      year = int.parse(t.substring(secondEnd + 1, yearEnd));
    } else if (yearWidth == 2 && separator == _kSlash) {
      year = 2000 + int.parse(t.substring(secondEnd + 1, yearEnd));
    } else if (yearWidth == 2 &&
        separator == _kDot &&
        firstEnd - start == 2 &&
        secondWidth == 2) {
      // Dotted, the day and the month take two digits each: `13.12.26` and
      // `03.04.26` are dates, `3.10.60` is three sets of ten at sixty.
      year = 2000 + int.parse(t.substring(secondEnd + 1, yearEnd));
    } else {
      return null;
    }
    final first = int.parse(t.substring(start, firstEnd));
    final second = int.parse(t.substring(firstEnd + 1, secondEnd));
    // Day first; the other reading is taken only where this one is no real
    // day.
    final day = civilDay(year, second, first) ?? civilDay(year, first, second);
    if (day == null) return null;
    if (!edgesClear(t, start, yearEnd)) return null;
    // Last, since it is the dearest test and a two-digit year is the rare
    // case.
    if (yearWidth == 2 && !_opensLineOrHeadingAt(t, start)) return null;
    return (start: start, end: yearEnd, day: day);
  }

  /// `13 December 2026`, `13. Dezember 2026`, `13 dec. 2026`.
  static NoteChartDate? _monthAfterDayAt(String t, int start, int dayEnd) {
    final n = t.length;
    var at = dayEnd;
    if (at < n && t.codeUnitAt(at) == _kDot) at++;
    final nameStart = _blanksEnd(t, at);
    if (nameStart == at) return null;
    final nameEnd = _lettersEnd(t, nameStart);
    final month = _months[t.substring(nameStart, nameEnd)];
    if (month == null) return null;
    at = _afterMonthName(t, nameEnd);
    if (at < 0) return null;
    final yearEnd = _digitsEnd(t, at);
    if (yearEnd - at != 4) return null;
    final day = civilDay(
      int.parse(t.substring(at, yearEnd)),
      month,
      int.parse(t.substring(start, dayEnd)),
    );
    if (day == null) return null;
    if (!edgesClear(t, start, yearEnd)) return null;
    return (start: start, end: yearEnd, day: day);
  }

  /// `December 13, 2026`, `Dec 13, 2026`.
  static NoteChartDate? _monthFirstAt(String t, int start) {
    final nameEnd = _lettersEnd(t, start);
    final month = _months[t.substring(start, nameEnd)];
    if (month == null) return null;
    var at = _afterMonthName(t, nameEnd);
    if (at < 0) return null;
    final dayEnd = _digitsEnd(t, at);
    final dayWidth = dayEnd - at;
    if (dayWidth < 1 || dayWidth > 2) return null;
    final dayOfMonth = int.parse(t.substring(at, dayEnd));
    at = dayEnd;
    if (at < t.length && t.codeUnitAt(at) == _kComma) at++;
    final yearStart = _blanksEnd(t, at);
    if (yearStart == at) return null;
    final yearEnd = _digitsEnd(t, yearStart);
    if (yearEnd - yearStart != 4) return null;
    final day = civilDay(
      int.parse(t.substring(yearStart, yearEnd)),
      month,
      dayOfMonth,
    );
    if (day == null) return null;
    if (!edgesClear(t, start, yearEnd)) return null;
    return (start: start, end: yearEnd, day: day);
  }

  /// Past a month name's optional `.` and `,` and the blanks after them, or
  /// `-1` when no blank follows: a short name may end in `.`, and the app
  /// writes `Dez. 13, 2026` in German.
  static int _afterMonthName(String t, int nameEnd) {
    var at = nameEnd;
    if (at < t.length && t.codeUnitAt(at) == _kDot) at++;
    if (at < t.length && t.codeUnitAt(at) == _kComma) at++;
    final next = _blanksEnd(t, at);
    return next == at ? -1 : next;
  }

  /// The month a folded name names, long or short, in English, German or
  /// Romanian, or null. Public, with [edgesClear] and [civilDay], so a
  /// chart's own format (`NoteChartDateFormat`) reads a date by the same
  /// rules as "Any date" does.
  static int? monthNamed(String folded) => _months[folded];

  /// Whether nothing on either side of `[start, end)` makes the span part of
  /// something longer: no letter, no digit, and no separator-and-digit. A
  /// year-first date may be followed by `T` and a time, which [allowTime]
  /// permits.
  static bool edgesClear(
    String t,
    int start,
    int end, {
    bool allowTime = false,
  }) {
    if (start > 0) {
      if (_isWordAt(t, start - 1)) return false;
      if (_isSeparator(t.codeUnitAt(start - 1)) &&
          start >= 2 &&
          _isDigit(t.codeUnitAt(start - 2))) {
        return false;
      }
    }
    if (end < t.length) {
      final after = t.codeUnitAt(end);
      if (_isWordAt(t, end)) {
        final time =
            allowTime &&
            after == _kT &&
            end + 1 < t.length &&
            _isDigit(t.codeUnitAt(end + 1));
        if (!time) return false;
      } else if (_isSeparator(after) &&
          end + 1 < t.length &&
          _isDigit(t.codeUnitAt(end + 1))) {
        return false;
      }
    }
    return true;
  }

  /// The day `[year, month, dayOfMonth]` names, or null when it is no real
  /// calendar day or its year lies outside [minYear]–[maxYear].
  static int? civilDay(int year, int month, int dayOfMonth) {
    if (year < minYear || year > maxYear) return null;
    if (month < DateTime.january || month > DateTime.december) return null;
    if (dayOfMonth < 1 || dayOfMonth > 31) return null;
    final date = DateTime.utc(year, month, dayOfMonth);
    if (date.year != year || date.month != month || date.day != dayOfMonth) {
      return null;
    }
    return chartDayOfDate(date);
  }

  static const int _kDot = 0x2E;
  static const int _kComma = 0x2C;
  static const int _kSlash = 0x2F;
  static const int _kDash = 0x2D;
  static const int _kT = 0x74;
  static const int _kPipe = 0x7C;
  static const int _kStar = 0x2A;
  static const int _kUnderscore = 0x5F;

  static bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

  /// The folded line is lower-cased with its accents removed, so every month
  /// and weekday name this file knows is ASCII.
  static bool _isLetter(int unit) => unit >= 0x61 && unit <= 0x7A;

  static bool _isSeparator(int unit) =>
      unit == _kDot || unit == _kSlash || unit == _kDash;

  static final RegExp _wordUnit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// Whether the unit at [index] is a letter or a digit in any script — the
  /// edge label mode asks for too, so a date and a label agree about what
  /// touches them.
  static bool _isWordAt(String t, int index) => _wordUnit.hasMatch(t[index]);

  static int _digitsEnd(String t, int from) {
    var at = from;
    while (at < t.length && _isDigit(t.codeUnitAt(at))) {
      at++;
    }
    return at;
  }

  static int _lettersEnd(String t, int from) {
    var at = from;
    while (at < t.length && _isLetter(t.codeUnitAt(at))) {
      at++;
    }
    return at;
  }

  static int _blanksEnd(String t, int from) {
    var at = from;
    while (at < t.length) {
      final unit = t.codeUnitAt(at);
      if (unit != 0x20 && unit != 0x09) break;
      at++;
    }
    return at;
  }

  static int _runEnd(String t, int from, bool digit) =>
      digit ? _digitsEnd(t, from) : _lettersEnd(t, from);

  /// Long and short month names in English, German and Romanian, folded as
  /// [fold] folds a line — whatever the app's language is (D). The app's own
  /// twelve formats are always written with English names, since the
  /// shortcut formats without a locale; the other two are for dates typed by
  /// hand.
  static const Map<String, int> _months = {
    'january': DateTime.january,
    'januar': DateTime.january,
    'ianuarie': DateTime.january,
    'jan': DateTime.january,
    'ian': DateTime.january,
    'february': DateTime.february,
    'februar': DateTime.february,
    'februarie': DateTime.february,
    'feb': DateTime.february,
    'march': DateTime.march,
    'marz': DateTime.march,
    'martie': DateTime.march,
    'mar': DateTime.march,
    'april': DateTime.april,
    'aprilie': DateTime.april,
    'apr': DateTime.april,
    'may': DateTime.may,
    'mai': DateTime.may,
    'june': DateTime.june,
    'juni': DateTime.june,
    'iunie': DateTime.june,
    'jun': DateTime.june,
    'iun': DateTime.june,
    'july': DateTime.july,
    'juli': DateTime.july,
    'iulie': DateTime.july,
    'jul': DateTime.july,
    'iul': DateTime.july,
    'august': DateTime.august,
    'aug': DateTime.august,
    'september': DateTime.september,
    'septembrie': DateTime.september,
    'sep': DateTime.september,
    'sept': DateTime.september,
    'october': DateTime.october,
    'oktober': DateTime.october,
    'octombrie': DateTime.october,
    'oct': DateTime.october,
    'okt': DateTime.october,
    'november': DateTime.november,
    'noiembrie': DateTime.november,
    'nov': DateTime.november,
    'december': DateTime.december,
    'dezember': DateTime.december,
    'decembrie': DateTime.december,
    'dec': DateTime.december,
    'dez': DateTime.december,
  };

  /// Long and short weekday names in the three languages, folded: only
  /// [openingDate] reads them, to step over the weekday the app's
  /// `EEEE d MMMM yyyy` writes in front of a date.
  static const Set<String> _weekdays = {
    'monday',
    'montag',
    'luni',
    'mon',
    'mo',
    'lun',
    'tuesday',
    'dienstag',
    'marti',
    'tue',
    'di',
    'mar',
    'wednesday',
    'mittwoch',
    'miercuri',
    'wed',
    'mi',
    'mie',
    'thursday',
    'donnerstag',
    'joi',
    'thu',
    'do',
    'friday',
    'freitag',
    'vineri',
    'fri',
    'fr',
    'vin',
    'saturday',
    'samstag',
    'sambata',
    'sat',
    'sa',
    'sam',
    'sunday',
    'sonntag',
    'duminica',
    'sun',
    'so',
    'dum',
  };
}

/// The date in force as a note is read line by line (§4.3, B and V).
///
/// One of these is driven by one pass over a note: [lineDay] must be called
/// for **every** line in order, the ones a reader then skips included — a
/// heading inside a fence still moves the heading slots, which is the only way
/// one pass and a re-read of the same note agree. A block date is the
/// exception: only a line the reader reads opens or ends one, so a sample log
/// line shown inside a fence, a `%%` block or front matter never dates the
/// first real value after it.
final class NoteChartDateState {
  /// The day each heading level has in force, `null` for a level whose
  /// heading carries none. The heading date in force is the deepest slot
  /// that is set.
  final List<int?> _headings = List<int?>.filled(_levels, null);

  /// The date of the block the reader is inside, cleared by a blank line, a
  /// heading or the next line a date opens (V).
  int? _block;

  static const int _levels = 6;

  /// Moves the state across [folded] — whose dates are [dates], as
  /// [NoteChartDates.findIn] found them — and answers the day that line
  /// carries: its own date, else the block date, else the heading date in
  /// force, else null.
  ///
  /// [reads] is false for a line the caller skips — one inside a fence, a
  /// `%%` block or front matter. Such a line still moves the heading slots
  /// and still reads its own date, but it neither opens nor ends a block, so
  /// the block in force on either side of a fence is the one the read lines
  /// set.
  ///
  /// [shape] is the line as the note shows it when [folded] is a copy with
  /// its hidden spans blanked: whether the line is blank or a heading is
  /// judged on it, so a struck value or a `%%` comment alone on a line does
  /// not end the block under it. The dates stay [folded]'s, whose positions
  /// are the same.
  int? lineDay(
    String folded,
    List<NoteChartDate> dates, {
    required bool reads,
    String? shape,
  }) {
    final heading = MarkdownLineShape.headingAt(shape ?? folded);
    if (heading != null) {
      if (reads) _block = null;
      final own = NoteChartDates.firstWithin(
        dates,
        heading.contentStart,
        heading.contentEnd,
      );
      // A heading without a date clears its own level and the deeper ones
      // and no other, so `### Squat` under `## 13.12.2026` leaves the day in
      // force and `## Notes` after it ends it.
      _headings[heading.level - 1] = own?.day;
      for (var deeper = heading.level; deeper < _levels; deeper++) {
        _headings[deeper] = null;
      }
      return own?.day ?? _headingDay;
    }
    if (MarkdownChunker.isBlankLine(shape ?? folded)) {
      if (reads) _block = null;
      return null;
    }
    if (reads) {
      final opener = NoteChartDates.openingDate(folded, dates);
      if (opener != null) _block = opener.day;
    }
    if (dates.isNotEmpty) return dates.first.day;
    return _block ?? _headingDay;
  }

  int? get _headingDay {
    for (var level = _levels - 1; level >= 0; level--) {
      final day = _headings[level];
      if (day != null) return day;
    }
    return null;
  }
}
