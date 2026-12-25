import 'package:intl/intl.dart';

import '../models/custom_markdown_shortcut.dart';
import '../models/generator_config.dart';
import 'markdown_list_syntax.dart';

/// Where a counter stands before a preview counts with it: its current
/// value and its own step.
typedef GeneratorCounterState = ({int value, int step});

/// What an insert writes over the selection and the [replaceBefore]
/// characters in front of it, and where in [text] the caret belongs
/// afterwards.
typedef GeneratorInsertion = ({
  String text,
  int caretOffset,
  int replaceBefore,
});

/// One row of a preview: a line of the series under its [number], counted
/// from 1, or a text around the series, which has none.
typedef GeneratorRow = ({int? number, String text});

/// The Generator's series, worked out but not yet written
/// (`docs/bar-generator-roadmap.md` §3.2).
///
/// Planning is apart from rendering because a counter answers one token at a
/// time and asynchronously: the caller reads [counterTokens], collects one
/// value for each, and only then asks for the text.
///
/// Pure and synchronous, with no clock of its own: the request carries the
/// start.
final class GeneratorPlan {
  GeneratorPlan._({
    required this.valueCount,
    required this.isCut,
    required this.counterTokens,
    required GeneratorConfig config,
    required List<DateTime> dates,
    required DateFormat? dateFormat,
    required _Template beforeSeries,
    required _Template before,
    required _Template after,
    required _Template afterSeries,
  }) : _config = config,
       _dates = dates,
       _dateFormat = dateFormat,
       _beforeSeries = beforeSeries,
       _before = before,
       _after = after,
       _afterSeries = afterSeries;

  /// Every token a text can hold, known to its config or not: the one
  /// pattern for the series and for a field that colours them. A counter
  /// token's number is group 1.
  static final RegExp tokenPattern = RegExp(r'\{(?:n|k|c(\d+))\}');

  /// Plans [request], writing at most [maxLines] lines and never part of a
  /// value's copies. [appDateFormat] is the pattern for a config that names
  /// none, and [locale] the language of the month and weekday names: nothing
  /// in the app sets `Intl`'s default, so without one they are English.
  factory GeneratorPlan.of(
    GeneratorRequest request, {
    required int maxLines,
    required String appDateFormat,
    String? locale,
  }) {
    // The constructor only asserts it, and a release build divides by it.
    final config = request.config.repeatEach < 1
        ? request.config.copyWith(repeatEach: 1)
        : request.config;
    final isDate = config.middle == GeneratorMiddle.date;
    final maxValues = maxLines ~/ config.repeatEach;

    final dates = <DateTime>[];
    final int valueCount;
    final bool isCut;
    if (isDate) {
      // One past the limit is enough to know that the series was cut.
      dates.addAll(_datesOf(request).take(maxValues + 1));
      isCut = dates.length > maxValues;
      if (isCut) dates.removeLast();
      valueCount = dates.length;
    } else {
      isCut = config.count > maxValues;
      valueCount = isCut ? maxValues : config.count;
    }

    final bindings = config.counters.length;
    final beforeSeries = _Template(config.beforeSeriesText, bindings);
    final before = _Template(config.beforeText, bindings, onLine: true);
    final after = _Template(config.afterText, bindings, onLine: true);
    final afterSeries = _Template(config.afterSeriesText, bindings);
    return GeneratorPlan._(
      valueCount: valueCount,
      isCut: isCut,
      counterTokens: List.unmodifiable([
        if (valueCount > 0) ...[
          ...beforeSeries.counters,
          for (var i = 0; i < valueCount * config.repeatEach; i++) ...[
            ...before.counters,
            ...after.counters,
          ],
          ...afterSeries.counters,
        ],
      ]),
      config: config,
      dates: dates,
      dateFormat: isDate
          ? DateFormat(config.dateFormat ?? appDateFormat, locale)
          : null,
      beforeSeries: beforeSeries,
      before: before,
      after: after,
      afterSeries: afterSeries,
    );
  }

  /// How many values the series holds, each written
  /// [GeneratorConfig.repeatEach] times.
  final int valueCount;

  /// The calendar day of the last value: null for a series without dates, and
  /// for an empty one. A date without a time, in UTC: compare it with another
  /// day by its fields.
  DateTime? get lastDate => _dates.isEmpty ? null : _dates.last;

  /// Whether the line limit ended the series before its count or its end
  /// date did.
  final bool isCut;

  /// The counter tokens in the order the text shows them — the text before
  /// the series, the lines, the text after it — each as its index in
  /// [GeneratorConfig.counters]. One entry is one operation on that counter.
  final List<int> counterTokens;

  final GeneratorConfig _config;
  final List<DateTime> _dates;
  final DateFormat? _dateFormat;
  final _Template _beforeSeries;
  final _Template _before;
  final _Template _after;
  final _Template _afterSeries;

  /// How many lines the series writes, one per value and copy: a line break
  /// in Before or After makes a value longer, not more of them.
  int get lineCount => valueCount * _config.repeatEach;

  /// Whether there is nothing to insert. The texts around the series are not
  /// written alone, and no counter counts.
  bool get isEmpty => valueCount == 0;

  /// Whether [text] holds a line break. A separator that does stands its
  /// lines below each other, which is when a text around them gets a line of
  /// its own.
  static bool _breaksLines(String text) => text.contains('\n');

  /// A line break as a text may hold it: typed, or pasted from Windows.
  static final RegExp lineBreak = RegExp(r'\r?\n');

  /// The text to insert, with one entry of [counterValues] for each of
  /// [counterTokens]; a null or missing entry leaves its token as typed, and
  /// entries past the last token are not read.
  ///
  /// The texts around the series join it with no separator, on a line of
  /// their own when the separator breaks lines — by the break they bring
  /// themselves, where they have one.
  String render(List<int?> counterValues) {
    if (isEmpty) return '';
    final ownLines = _breaksLines(_config.separator);
    final values = counterValues.iterator;
    final out = StringBuffer();
    if (_config.beforeSeriesText.isNotEmpty) {
      _beforeSeries.write(out, values);
      if (ownLines && !_config.beforeSeriesText.endsWith('\n')) out.write('\n');
    }
    var middle = '';
    for (var line = 0; line < lineCount; line++) {
      if (line % _config.repeatEach == 0) middle = _middleOf(line);
      if (line > 0) out.write(_config.separator);
      _writeLine(out, values, line, middle);
    }
    if (_config.afterSeriesText.isNotEmpty) {
      if (ownLines && !_config.afterSeriesText.startsWith(lineBreak)) {
        out.write('\n');
      }
      _afterSeries.write(out, values);
    }
    return out.toString();
  }

  /// How many rows [rowAt] can draw: the lines, and a row for each text
  /// around them that is not empty.
  int get rowCount => isEmpty
      ? 0
      : lineCount +
            (_config.beforeSeriesText.isEmpty ? 0 : 1) +
            (_config.afterSeriesText.isEmpty ? 0 : 1);

  /// Row [index] of the series in the order it is written, for a preview
  /// that shows the first ones and the last without building what lies
  /// between. [counterValues] are [render]'s, all of them, and read as it
  /// reads them.
  GeneratorRow rowAt(int index, List<int?> counterValues) {
    RangeError.checkValidIndex(index, this, 'index', rowCount);
    final line = _config.beforeSeriesText.isEmpty ? index : index - 1;
    final out = StringBuffer();
    if (line < 0) {
      _beforeSeries.write(out, counterValues.iterator);
      return (number: null, text: out.toString());
    }
    // The values of the tokens above this row belong to other rows.
    final above =
        _beforeSeries.counters.length +
        line * (_before.counters.length + _after.counters.length);
    final values = counterValues.skip(above).iterator;
    if (line == lineCount) {
      _afterSeries.write(out, values);
      return (number: null, text: out.toString());
    }
    _writeLine(out, values, line, _middleOf(line));
    return (number: line + 1, text: out.toString());
  }

  /// Writes [line], counted from 0, around the [middle] its value gives.
  void _writeLine(
    StringBuffer out,
    Iterator<int?> values,
    int line,
    String middle,
  ) {
    final ordinal = line ~/ _config.repeatEach + 1;
    final copy = line % _config.repeatEach + 1;
    _before.write(out, values, ordinal: ordinal, copy: copy);
    out.write(middle);
    _after.write(out, values, ordinal: ordinal, copy: copy);
  }

  /// What [rowAt] takes for a preview: the numbers an insert would write,
  /// without counting anything. Each token moves its counter's running value
  /// by the counter's step the way the binding says, and two bindings on one
  /// counter move the same value. A counter [counters] does not hold gives
  /// null, as a deleted one does on insert.
  List<int?> simulateCounters(Map<String, GeneratorCounterState> counters) {
    final running = {
      for (final MapEntry(:key, :value) in counters.entries) key: value.value,
    };
    return [
      for (final index in counterTokens)
        _count(_config.counters[index], counters, running),
    ];
  }

  static int? _count(
    CounterBinding binding,
    Map<String, GeneratorCounterState> counters,
    Map<String, int> running,
  ) {
    final id = binding.counterId;
    final counter = counters[id];
    if (counter == null) return null;
    return running[id] =
        running[id]! +
        switch (binding.op) {
          CounterOp.increment => counter.step,
          CounterOp.keep => 0,
          CounterOp.decrement => -counter.step,
        };
  }

  /// What stands between Before and After on [line], counted from 0.
  String _middleOf(int line) {
    final value = line ~/ _config.repeatEach;
    final moved = value * _config.step;
    return switch (_config.middle) {
      GeneratorMiddle.date => _dateFormat!.format(_dates[value]),
      GeneratorMiddle.number =>
        '${_config.numberStart + (_config.backwards ? -moved : moved)}',
      GeneratorMiddle.none => '',
    };
  }

  /// The dates of [request] in order, as far as its count or its end date
  /// lets them run. Lazy, so the line limit is the caller's to apply.
  static Iterable<DateTime> _datesOf(GeneratorRequest request) sync* {
    final config = request.config;
    final until = switch (request.until) {
      final day? => DateTime.utc(day.year, day.month, day.day),
      null => null,
    };
    final filtered =
        config.unit == GeneratorUnit.days &&
        config.weekdays.length < DateTime.daysPerWeek;
    var kept = 0;
    var skippedInARow = 0;
    for (var i = 0; until != null || kept < config.count; i++) {
      final day = _dateAt(request.start, i, config);
      if (day == null) return;
      if (until != null &&
          (config.backwards ? day.isBefore(until) : day.isAfter(until))) {
        return;
      }
      if (filtered && !config.weekdays.contains(day.weekday)) {
        // Seven steps come back to the weekday they left, so seven misses
        // in a row mean that no later day is kept either.
        if (++skippedInARow == DateTime.daysPerWeek) return;
        continue;
      }
      skippedInARow = 0;
      kept++;
      yield day;
    }
  }

  /// More days than the four-digit years hold: no step in any unit that
  /// moves further lands on a date, and stopping here keeps [DateTime] from
  /// throwing on a step out of a hand-edited blob.
  static const int _furthestMove = 4000000;

  /// [start] moved by [index] steps of [config], or null where the years
  /// leave 1–9999.
  ///
  /// By calendar fields and in UTC: a local day is not always 24 hours long,
  /// and a local [DateTime] asks for its time zone each time, which a plan
  /// made on every keystroke cannot afford. Months and years are counted
  /// from [start] every time and clamped to the month's end, so 31 January
  /// gives 28 February and then 31 March again.
  static DateTime? _dateAt(DateTime start, int index, GeneratorConfig config) {
    final distance = index * config.step;
    if (distance > _furthestMove) return null;
    final moved = config.backwards ? -distance : distance;
    final day = switch (config.unit) {
      GeneratorUnit.days => DateTime.utc(
        start.year,
        start.month,
        start.day + moved,
      ),
      GeneratorUnit.weeks => DateTime.utc(
        start.year,
        start.month,
        start.day + moved * DateTime.daysPerWeek,
      ),
      GeneratorUnit.months => _inMonth(
        start.year,
        start.month + moved,
        start.day,
      ),
      GeneratorUnit.years => _inMonth(
        start.year + moved,
        start.month,
        start.day,
      ),
    };
    return day == null || day.year < 1 || day.year > 9999 ? null : day;
  }

  /// [day] of the month, or the month's last day when it is shorter; null
  /// for a year [DateTime] cannot hold.
  static DateTime? _inMonth(int year, int month, int day) {
    if (year.abs() > 9999 || month.abs() > 9999 * DateTime.monthsPerYear) {
      return null;
    }
    final last = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, day < last ? day : last);
  }

  /// Fits [series] to the line it lands on.
  ///
  /// When [separator] breaks lines, or the [series] holds a line break of
  /// its own, it wants lines of its own, so text around the selection —
  /// [textBefore] and [textAfter] on its first and its last line — is pushed
  /// off them, by the break the series brings itself where it has one.
  /// Blanks are not text, and an indent in front is replaced. Neither is the
  /// marker of an empty list item: a series that brings its own replaces it,
  /// so no empty checkbox is left above, and any other continues the item. A
  /// one-line series goes in where the caret is. Either way the caret ends
  /// behind the series' last character.
  static GeneratorInsertion place({
    required String series,
    required String separator,
    required String textBefore,
    required String textAfter,
  }) {
    final ownLines =
        series.isNotEmpty && (_breaksLines(separator) || _breaksLines(series));
    var lead = '';
    var replaceBefore = 0;
    if (ownLines) {
      if (textBefore.trim().isEmpty) {
        replaceBefore = textBefore.length;
      } else if (MarkdownListSyntax.parse(textBefore)?.isEmpty ?? false) {
        if (MarkdownListSyntax.isListLine(series.split('\n').first)) {
          replaceBefore = textBefore.length;
        }
      } else if (!series.startsWith(lineBreak)) {
        lead = '\n';
      }
    }
    final tail =
        ownLines && !series.endsWith('\n') && textAfter.trim().isNotEmpty
        ? '\n'
        : '';
    return (
      text: '$lead$series$tail',
      caretOffset: lead.length + series.length,
      replaceBefore: replaceBefore,
    );
  }
}

enum _Token { ordinal, copy, counter }

/// One of the four texts, split at its tokens once so that a line is written
/// without scanning it again.
final class _Template {
  /// `{n}` and `{k}` are read [onLine] only: around the series there is no
  /// value for them to name. A token that means nothing, and a counter token
  /// past the [bindings] there are, stay in the text.
  factory _Template(String text, int bindings, {bool onLine = false}) {
    final parts = <({String text, _Token? token})>[];
    final counters = <int>[];
    var from = 0;
    for (final match in GeneratorPlan.tokenPattern.allMatches(text)) {
      final _Token token;
      if (match[1] case final number?) {
        final index = (int.tryParse(number) ?? 0) - 1;
        if (index < 0 || index >= bindings) continue;
        token = _Token.counter;
        counters.add(index);
      } else {
        if (!onLine) continue;
        token = match[0] == '{n}' ? _Token.ordinal : _Token.copy;
      }
      parts.add((text: text.substring(from, match.start), token: null));
      parts.add((text: match[0]!, token: token));
      from = match.end;
    }
    parts.add((text: text.substring(from), token: null));
    return _Template._(parts, counters);
  }

  const _Template._(this._parts, this.counters);

  final List<({String text, _Token? token})> _parts;

  /// The binding index of each counter token, in the text's order.
  final List<int> counters;

  /// Writes the text to [out], taking the next of [values] for each counter
  /// token; where they have run out, the token stays.
  void write(
    StringBuffer out,
    Iterator<int?> values, {
    int? ordinal,
    int? copy,
  }) {
    for (final part in _parts) {
      out.write(switch (part.token) {
        null => part.text,
        _Token.ordinal => ordinal,
        _Token.copy => copy,
        _Token.counter =>
          (values.moveNext() ? values.current : null) ?? part.text,
      });
    }
  }
}
