import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../../constants/calendar_check_metrics.dart';
import '../../constants/chart_limits.dart';
import '../../constants/chart_metrics.dart';
import '../../l10n/app_localizations.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart';
import '../../utils/calendar_check_labels.dart';
import '../../utils/calendar_check_pattern.dart';
import '../../utils/note_chart_date_format.dart';
import 'series_plot_words.dart';

/// A chart's numbers as every chart surface writes them
/// (`docs/note-charts-roadmap.md` §4.9): the app's number format in the
/// locale — its separators, at most two decimals, no trailing zeros — with
/// a true minus (U+2212), and a change or a distance always signed.
final class ChartNumbers {
  ChartNumbers(String locale)
    : _format = NumberFormat.decimalPattern(locale)
        ..maximumFractionDigits = ChartMetrics.valueDecimals;

  final NumberFormat _format;

  static const String _minus = '−';

  /// What a number no double holds reads as, as a fact with no value does.
  static const String _none = '—';

  /// Rounded first, so a value that rounds to nothing reads "0", never "−0".
  String value(num value) {
    if (!value.isFinite) return _none;
    final rounded = _rounded(value);
    if (rounded == 0) return _format.format(0);
    return rounded < 0
        ? '$_minus${_format.format(-rounded)}'
        : _format.format(rounded);
  }

  /// "+1.2", "−3.5", and zero as "0".
  String signed(num value) {
    if (!value.isFinite) return _none;
    final rounded = _rounded(value);
    if (rounded == 0) return _format.format(0);
    return '${rounded < 0 ? _minus : '+'}${_format.format(rounded.abs())}';
  }

  /// [value] rounded to [ChartMetrics.valueDecimals] as its decimal digits
  /// read. Never through an integer, which clamps at 2^63, nor through a
  /// value scaled by a hundred, which loses the last decimal of a large one
  /// (100000000000000.25 came out .23).
  static double _rounded(num value) =>
      double.parse(value.toStringAsFixed(ChartMetrics.valueDecimals));
}

/// The plot's and the readout's words in [l10n]'s language, built once per
/// [AppLocalizations] instance: `Localizations` keeps one per locale, so a
/// page asks on every build and gets the same object — and the kit, which
/// compares its words by identity, lays nothing out again.
///
/// Under a week or a month a mark's day is its bucket's first day, and the
/// words name the bucket (`bars.md` §9): one set per language, for the last
/// [bucket], [today] (an epoch day: a week in its year is written without
/// one) and [weekStart] (a week's template is the one that crosses into a
/// year) asked for, and built again when any of them differs.
SeriesPlotWords chartWordsOf(
  AppLocalizations l10n, {
  ChartBucket bucket = ChartBucket.day,
  int? today,
  int weekStart = DateTime.monday,
}) {
  if (bucket == ChartBucket.day) return _words[l10n] ??= _buildWords(l10n);
  final key = (bucket, today ?? 0, weekStart);
  final kept = _bucketWords[l10n];
  if (kept != null && kept.key == key) return kept.words;
  final words = _buildWords(
    l10n,
    bucket: bucket,
    today: key.$2,
    weekStart: weekStart,
  );
  _bucketWords[l10n] = (key: key, words: words);
  return words;
}

final Expando<SeriesPlotWords> _words = Expando('chart words');

final Expando<({(ChartBucket, int, int) key, SeriesPlotWords words})>
_bucketWords = Expando('chart bucket words');

/// The formats a bucket's name is written in, built once per
/// [AppLocalizations] as the daily words' are: the readout names a bucket on
/// every cursor move and Values on every row it builds.
final class _BucketFormats {
  _BucketFormats(String locale)
    : day = DateFormat.yMMMd(locale),
      daySpoken = DateFormat.yMMMMd(locale),
      month = DateFormat.MMMM(locale),
      monthYear = DateFormat.yMMMM(locale);

  final DateFormat day;
  final DateFormat daySpoken;
  final DateFormat month;
  final DateFormat monthYear;
}

_BucketFormats _bucketFormatsOf(AppLocalizations l10n) =>
    _bucketFormats[l10n] ??= _BucketFormats(l10n.localeName);

final Expando<_BucketFormats> _bucketFormats = Expando('chart bucket formats');

/// The days of the [bucket] that holds [day]: a day left under the cursor
/// by the chart before an edit still names a whole bucket, and the first
/// week of the reader's years starts where the fold dates it, on
/// [ChartSpan.minDay].
ChartSpan _bucketSpan(int day, ChartBucket bucket, int weekStart) => ChartSpan(
  firstDay: math.max(
    chartBucketStart(day, bucket, weekStart: weekStart),
    ChartSpan.minDay,
  ),
  lastDay: chartBucketEnd(day, bucket, weekStart: weekStart),
);

SeriesPlotWords _buildWords(
  AppLocalizations l10n, {
  ChartBucket bucket = ChartBucket.day,
  int today = 0,
  int weekStart = DateTime.monday,
}) {
  final numbers = ChartNumbers(l10n.localeName);
  final date = DateFormat.yMMMd(l10n.localeName);
  final month = DateFormat.MMM(l10n.localeName);
  final monthDay = DateFormat.MMMd(l10n.localeName);
  final byDay = bucket == ChartBucket.day;
  // The readout asks on every cursor move: the last window's answer is kept.
  (int, String)? widest;
  return SeriesPlotWords(
    value: numbers.value,
    signed: numbers.signed,
    date: byDay
        ? (day) => date.format(chartDateOfDay(day))
        : (day) => chartBucketName(
            l10n,
            day,
            bucket,
            today: today,
            weekStart: weekStart,
          ),
    widestDate: byDay
        ? null
        : (endDay) {
            final kept = widest;
            if (kept != null && kept.$1 == endDay) return kept.$2;
            final name = _widestBucketName(l10n, endDay, bucket, weekStart);
            widest = (endDay, name);
            return name;
          },
    spokenDate: byDay
        ? null
        : (day) => chartBucketSpoken(
            l10n,
            day,
            bucket,
            today: today,
            weekStart: weekStart,
          ),
    month: (day) => month.format(chartDateOfDay(day)),
    monthDay: (day) => monthDay.format(chartDateOfDay(day)),
    noneInRange: l10n.chartNoneInRange,
    latest: l10n.chartLatest,
    latestOn: l10n.chartLatestOn,
    readingTrend: l10n.chartReadingTrend,
    trendOver: l10n.chartKeyTrend,
    average: l10n.chartFactAverage,
    median: l10n.chartMedian,
    low: l10n.chartLow,
    high: l10n.chartHigh,
    extremes: l10n.chartExtremes,
    toGoalOf: l10n.chartToGoalOf,
    backToLatest: l10n.chartBackToLatest,
  );
}

/// The bucket that holds [day] (an epoch day) as the readout and a Values
/// row write it (`bars.md` §9, L73): a week by the checks' span formatter —
/// "Dec 14 – 20", its year only where [today]'s does not say it — a month
/// "December 2026". [row] is the form under a year's section: "Dec 28 –
/// Jan 3", "December".
String chartBucketName(
  AppLocalizations l10n,
  int day,
  ChartBucket bucket, {
  required int today,
  required int weekStart,
  bool row = false,
}) {
  final formats = _bucketFormatsOf(l10n);
  final span = _bucketSpan(day, bucket, weekStart);
  final start = chartDateOfDay(span.firstDay);
  return switch (bucket) {
    ChartBucket.day => formats.day.format(start),
    ChartBucket.week => _checkLabelsOf(l10n).range(
      start,
      chartDateOfDay(span.lastDay),
      today: chartDateOfDay(today),
      row: row,
    ),
    ChartBucket.month => (row ? formats.month : formats.monthYear).format(
      start,
    ),
  };
}

/// The bucket that holds [day] as a screen reader says it: the window's
/// spoken form over its days, so it names the year wherever the written
/// name does — a week "from December 14 to December 20", one of another
/// year "from December 21, 2025 to December 27, 2025" — and a month
/// "December 2026".
String chartBucketSpoken(
  AppLocalizations l10n,
  int day,
  ChartBucket bucket, {
  required int today,
  required int weekStart,
}) => bucket == ChartBucket.day
    ? _bucketFormatsOf(l10n).daySpoken.format(chartDateOfDay(day))
    : chartWindowSpoken(
        l10n,
        _bucketSpan(day, bucket, weekStart),
        today: today,
      );

/// The widest name a bucket of a window ending on [endDay] can take (L74):
/// for weeks the one that holds 1 January of the window's last year, both
/// ends dated — or of the year after, where that year's first week starts
/// on the 1st; for months the longest of that year's twelve names.
String _widestBucketName(
  AppLocalizations l10n,
  int endDay,
  ChartBucket bucket,
  int weekStart,
) {
  final year = chartDateOfDay(endDay).year;
  if (bucket == ChartBucket.week) {
    var newYear = chartDayOfDate(DateTime.utc(year));
    if (chartBucketStart(newYear, bucket, weekStart: weekStart) == newYear) {
      newYear = chartDayOfDate(DateTime.utc(year + 1));
    }
    return chartBucketName(
      l10n,
      chartBucketStart(newYear, bucket, weekStart: weekStart),
      bucket,
      today: endDay,
      weekStart: weekStart,
    );
  }
  final format = _bucketFormatsOf(l10n).monthYear;
  var widest = '';
  for (var month = 1; month <= DateTime.monthsPerYear; month++) {
    final name = format.format(DateTime.utc(year, month));
    if (name.length > widest.length) widest = name;
  }
  return widest;
}

/// What a chart's Type row and its menu call [kind] (§14).
String chartKindLabel(AppLocalizations l10n, ChartKind kind) => switch (kind) {
  ChartKind.line => l10n.chartKindLine,
  ChartKind.bar => l10n.chartKindBars,
};

/// What a chart's Group by row and its menu call [bucket] (§14).
String chartBucketLabel(AppLocalizations l10n, ChartBucket bucket) =>
    switch (bucket) {
      ChartBucket.day => l10n.chartBucketDay,
      ChartBucket.week => l10n.chartBucketWeek,
      ChartBucket.month => l10n.chartBucketMonth,
    };

/// The plot's spoken sentence's words, the range spoken as [spoken]: a
/// preset's words ([chartRangeSpoken]) or a window's ([chartWindowSpoken]).
/// Under a week or a month the latest value's bucket is named after a
/// comma, with no preposition, so one key serves both (§14 DH).
SeriesPlotSpeech chartSpeechOf(
  AppLocalizations l10n,
  String spoken, {
  ChartBucket bucket = ChartBucket.day,
}) {
  return SeriesPlotSpeech(
    latest: bucket == ChartBucket.day
        ? (name, value, date) =>
              l10n.chartSpokenLatest(name, spoken, value, date)
        : (name, value, date) =>
              l10n.chartSpokenLatestBucket(name, spoken, value, date),
    facts: l10n.chartSpokenFacts,
    median: l10n.chartSpokenMedian,
    trend: l10n.chartSpokenTrend,
    goal: l10n.chartSpokenGoal,
    empty: (name) => l10n.chartSpokenEmpty(name, spoken),
    onlyLater: (name, count) => l10n.chartSpokenOnlyLater(name, spoken, count),
    // The preview's own words: one count of later values, one phrasing.
    later: l10n.chartPreviewAfterToday,
    line: l10n.chartSpokenReference,
    lineUnnamed: l10n.chartSpokenReferenceUnnamed,
  );
}

/// A preset's chip and menu word. A custom range is named by its days, so
/// it has no word here and asking for one is a fault.
String chartRangeShort(AppLocalizations l10n, ChartRange range) =>
    switch (range) {
      ChartRange.m1 => l10n.chartRange1M,
      ChartRange.m3 => l10n.chartRange3M,
      ChartRange.m6 => l10n.chartRange6M,
      ChartRange.y1 => l10n.chartRange1Y,
      ChartRange.all => l10n.chartRangeAll,
      ChartRange.custom => throw StateError('a custom range has no word'),
    };

/// A preset as a screen reader says it; never asked for a custom range, as
/// [chartRangeShort].
String chartRangeSpoken(AppLocalizations l10n, ChartRange range) =>
    switch (range) {
      ChartRange.m1 => l10n.chartRangeSpoken1M,
      ChartRange.m3 => l10n.chartRangeSpoken3M,
      ChartRange.m6 => l10n.chartRangeSpoken6M,
      ChartRange.y1 => l10n.chartRangeSpoken1Y,
      ChartRange.all => l10n.chartRangeSpokenAll,
      ChartRange.custom => throw StateError('a custom range has no word'),
    };

/// What a chart makes of a value after today, as the setup's row and its
/// menu name it (§13.6).
String chartLaterLabel(AppLocalizations l10n, ChartLater later) =>
    switch (later) {
      ChartLater.apart => l10n.chartLaterApart,
      ChartLater.alike => l10n.chartLaterAlike,
      ChartLater.hidden => l10n.chartLaterHidden,
    };

/// A window as the window line, its templates and the setup's Opens on
/// write it (`timeframe.md` L48): the checks' one formatter for a span, the
/// year only where [today]'s (an epoch day) does not say it. A range breaks
/// only after its dash; a one-day window may also break after its weekday's
/// comma, or "Sonntag, 13. Dezember" stands over a word broken mid-way.
///
/// A one-day window in another year is written as a span's end is, "Sep
/// 24, 2025", breakable at every space: with its weekday and its year it is
/// wider than every template, and the line would grow under it (L50).
String chartWindowLabel(
  AppLocalizations l10n,
  ChartSpan span, {
  required int today,
}) {
  final first = chartDateOfDay(span.firstDay);
  if (span.firstDay == span.lastDay &&
      first.year != chartDateOfDay(today).year) {
    return DateFormat.yMMMd(l10n.localeName).format(first);
  }
  final label = _checkLabelsOf(
    l10n,
  ).range(first, chartDateOfDay(span.lastDay), today: chartDateOfDay(today));
  if (span.firstDay != span.lastDay) return label;
  return label.replaceFirst(', ', ', ');
}

/// A window as a screen reader says it: "from 13 December 2025 to 13
/// December 2026", "December 2025", "2025" — never the drawn dash. It names
/// the year wherever [chartWindowLabel] writes one, which the checks'
/// spoken form leaves out for a day and for days inside one year: a day in
/// another year is "Wednesday, September 24, 2025", its days "from
/// September 1, 2025 to November 28, 2025".
String chartWindowSpoken(
  AppLocalizations l10n,
  ChartSpan span, {
  required int today,
}) {
  final labels = _checkLabelsOf(l10n);
  final first = chartDateOfDay(span.firstDay);
  final last = chartDateOfDay(span.lastDay);
  final otherYear = first.year != chartDateOfDay(today).year;
  if (first == last && otherYear) {
    return DateFormat.yMMMMEEEEd(l10n.localeName).format(first);
  }
  if (otherYear && first.year == last.year && !_wholeMonths(first, last)) {
    return l10n.reportYearSpanSpoken(
      labels.longDate(first),
      labels.longDate(last),
    );
  }
  return labels.rangeSpoken(first, last);
}

/// Whether [first] through [last] are whole calendar months, which the
/// checks' spoken form names with their years already.
bool _wholeMonths(DateTime first, DateTime last) =>
    first.day == 1 &&
    DateTime.utc(last.year, last.month + 1, 0).day == last.day;

/// One [CheckLabels] per [AppLocalizations], as [chartWordsOf] keeps its
/// words: the window line writes twenty templates on a build.
CheckLabels _checkLabelsOf(AppLocalizations l10n) =>
    _checkLabels[l10n] ??= CheckLabels(l10n, categories: const []);

final Expando<CheckLabels> _checkLabels = Expando('chart check labels');

/// The checks' words for a pattern's shape; running out has words of the
/// chart's own, since the checks' name events and a chart reads notes.
String chartPatternProblemText(
  AppLocalizations l10n,
  CheckPatternProblem problem,
) => switch (problem) {
  CheckPatternProblem.empty => l10n.calendarCheckPatternEmpty,
  CheckPatternProblem.tooLong => l10n.calendarCheckPatternTooLong(
    CheckMetrics.patternMaxLength,
  ),
  CheckPatternProblem.invalid => l10n.calendarCheckPatternInvalid,
  CheckPatternProblem.tooSlow => l10n.calendarCheckPatternTooSlow,
  CheckPatternProblem.ranOut => l10n.chartPatternRanOut,
};

/// Why a chart's date format is not read, in the Dates sheet's words.
String chartDateProblemText(
  AppLocalizations l10n,
  NoteChartDateProblem problem,
) => switch (problem) {
  NoteChartDateProblem.empty => l10n.chartDateFormatEmpty,
  NoteChartDateProblem.tooLong => l10n.chartDateFormatTooLong(
    ChartLimits.dateFormatMaxLength,
  ),
  NoteChartDateProblem.unknownLetter => l10n.chartDateFormatLetter,
  NoteChartDateProblem.missingDay => l10n.chartDateFormatNoDay,
  NoteChartDateProblem.missingMonth => l10n.chartDateFormatNoMonth,
  NoteChartDateProblem.missingYear => l10n.chartDateFormatNoYear,
  NoteChartDateProblem.repeated => l10n.chartDateFormatRepeated,
  NoteChartDateProblem.touching => l10n.chartDateFormatTouching,
};

/// The day a format's example is written on (`docs/note-charts-roadmap.md`
/// §11, BY): today, or the last day of the month before when today's day
/// could be a month too — so `14.12.2026` and `12/14/2026` never read
/// alike, and a person sees which number is the day.
DateTime chartDatesExampleDay(DateTime today) => today.day <= 12
    ? DateTime(today.year, today.month, 0)
    : DateTime(today.year, today.month, today.day);

/// [format]'s example — the Dates sheet's options, the setup's Dates row and
/// its hint line — on [chartDatesExampleDay] of [today], with the month's
/// name in [locale]'s language (L42). What it writes is always read back as
/// that day under [format].
String chartDatesExample(
  NoteChartDateFormat format,
  String locale,
  DateTime today,
) {
  final day = chartDatesExampleDay(today);
  final longName = DateFormat.MMMM(locale);
  final short = DateFormat.MMM(locale);
  return format.write(
    day.year,
    day.month,
    day.day,
    monthName: (month, {required long}) =>
        (long ? longName : short).format(DateTime(day.year, month)),
  );
}

/// A series as it is named everywhere: its own name, or the key it is
/// found by when it has none (§4.1).
String chartSeriesName(ChartSeries series) =>
    series.name.trim().isEmpty ? series.key : series.name;

/// A chart as its bar and its row name it: its own name, else its series'
/// names, else the word for a chart — what an unreadable row falls back to.
String chartTitleOf(SavedChart chart, AppLocalizations l10n) {
  if (chart.name.trim().isNotEmpty) return chart.name;
  final names = [
    for (final series in chart.series)
      if (chartSeriesName(series).trim().isNotEmpty) chartSeriesName(series),
  ];
  return names.isEmpty ? l10n.chart : names.join(', ');
}
