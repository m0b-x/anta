import 'package:intl/intl.dart';

import '../../constants/calendar_check_metrics.dart';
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
SeriesPlotWords chartWordsOf(AppLocalizations l10n) =>
    _words[l10n] ??= _buildWords(l10n);

final Expando<SeriesPlotWords> _words = Expando('chart words');

SeriesPlotWords _buildWords(AppLocalizations l10n) {
  final numbers = ChartNumbers(l10n.localeName);
  final date = DateFormat.yMMMd(l10n.localeName);
  final month = DateFormat.MMM(l10n.localeName);
  final monthDay = DateFormat.MMMd(l10n.localeName);
  return SeriesPlotWords(
    value: numbers.value,
    signed: numbers.signed,
    date: (day) => date.format(chartDateOfDay(day)),
    month: (day) => month.format(chartDateOfDay(day)),
    monthDay: (day) => monthDay.format(chartDateOfDay(day)),
    noneInRange: l10n.chartNoneInRange,
    latest: l10n.chartLatest,
    latestOn: l10n.chartLatestOn,
    readingAverage: l10n.chartReadingAverage,
    toGoalOf: l10n.chartToGoalOf,
    backToLatest: l10n.chartBackToLatest,
  );
}

/// The plot's spoken sentence's words, the range spoken as [spoken]: a
/// preset's words ([chartRangeSpoken]) or a window's ([chartWindowSpoken]).
SeriesPlotSpeech chartSpeechOf(AppLocalizations l10n, String spoken) {
  return SeriesPlotSpeech(
    latest: (name, value, date) =>
        l10n.chartSpokenLatest(name, spoken, value, date),
    facts: l10n.chartSpokenFacts,
    goal: l10n.chartSpokenGoal,
    empty: (name) => l10n.chartSpokenEmpty(name, spoken),
    onlyLater: (name, count) => l10n.chartSpokenOnlyLater(name, spoken, count),
    // The preview's own words: one count of later values, one phrasing.
    later: l10n.chartPreviewAfterToday,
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
    ChartMetrics.dateFormatMaxLength,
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
