part of '../chart_page.dart';

/// The plot's message for a chart with nothing to draw, and what its button
/// does: retry the read, or open the setup.
typedef _PlotMessage = ({
  String title,
  String? line,
  String action,
  bool retry,
});

/// A row under the card naming a problem; each one opens the setup.
typedef _Notice = ({String label, String identifier});

/// One item of Values' flat index: a month's label — a year's over weeks
/// or months — with its count, or a day with its place in that card.
typedef _ValuesEntry = ({
  bool header,
  int day,
  int count,
  bool first,
  bool last,
});

/// Everything one state draws, computed once per state and language and
/// never per build: the kit's series, the range's facts, the notices, the
/// plot's message and sentence, and Values' index. A cursor move rebuilds
/// none of it.
final class _ChartView {
  _ChartView._({
    required this.state,
    required this.chart,
    required this.l10n,
    required this.series,
    required this.references,
    required this.startDay,
    required this.endDay,
    required this.facts,
    required this.data,
    required this.loading,
    required this.message,
    required this.notices,
    required this.values,
    required this.sentence,
    required this.today,
    required this.window,
    required this.windowLabel,
    required this.windowSpoken,
    required this.canStepBack,
    required this.canStepForward,
    required this.restingDays,
  }) : weekStart = data?.weekStart ?? DateTime.monday,
       words = chartWordsOf(
         l10n,
         bucket: chart.bucket,
         today: today,
         weekStart: data?.weekStart ?? DateTime.monday,
       ),
       flatLines = Set.unmodifiable({
         for (final stat in chart.stats)
           switch (stat) {
             ChartStat.mean => ComputedLineKind.mean,
             ChartStat.median => ComputedLineKind.median,
             ChartStat.extremes => ComputedLineKind.extremes,
           },
       }),
       dayLabel = DateFormat('EEE d', l10n.localeName),
       fullDate = DateFormat.yMMMMEEEEd(l10n.localeName),
       monthLabel = DateFormat.yMMMM(l10n.localeName),
       yearLabel = DateFormat.y(l10n.localeName);

  final ChartState state;
  final AppLocalizations l10n;
  final SeriesPlotWords words;
  final List<SeriesPlotSeries> series;

  /// The reference lines of the chart drawn, as [series] is of it.
  final List<SeriesPlotReference> references;

  /// The flat lines the chart is defined with, drawn or not: what the key of
  /// several values names, so it stands while nothing is read. One value's are
  /// named where they end.
  final Set<ComputedLineKind> flatLines;
  final int startDay;
  final int endDay;

  /// Per series, in the chart's order; null while nothing was read, where
  /// every fact reads "—".
  final List<ChartRangeFacts>? facts;

  /// What was read, for a Values row's note; null before the first read.
  final ChartData? data;

  final bool loading;
  final _PlotMessage? message;
  final List<_Notice> notices;
  final List<_ValuesEntry> values;
  final String sentence;

  /// The day the window is read from: the read's, or the page's own while
  /// nothing was read.
  final int today;

  /// The window drawn (a preset's days to [today], All's from its first
  /// value to today or to a later last value, a custom window as it is) and
  /// the line's words for it, which are All's while All has nothing read to
  /// start from.
  final ChartSpan window;
  final String windowLabel;
  final String windowSpoken;

  /// Whether each arrow may step the window (CE); both off while nothing
  /// was read.
  final bool canStepBack;
  final bool canStepForward;

  /// Per series, the day the readout names at rest: the window's latest
  /// measured value (L51, CI); null while nothing was read.
  final List<int?>? restingDays;

  final DateFormat dayLabel;
  final DateFormat fullDate;
  final DateFormat monthLabel;
  final DateFormat yearLabel;

  /// The read's first day of the week, which a week's name ends by: Monday
  /// while nothing was read.
  final int weekStart;

  /// The chart whose read is drawn: [state]'s own, except while a refold
  /// keeps a read made under an earlier definition. The page's title reads
  /// [state] instead.
  final SavedChart chart;

  /// The read a state draws: its own, or the one a refold keeps.
  static ChartReady? _drawnOf(ChartState state) => switch (state) {
    ChartReady() => state,
    ChartLoading(:final previous) => previous,
    ChartFailed() => null,
  };

  /// Whether [state] draws exactly what this view drew — the same read, on
  /// the same chart and range — as a refold's loading state does with the
  /// read it keeps, so nothing here needs computing again.
  bool _drawsAs(ChartState state) {
    final drawn = _drawnOf(state);
    return drawn != null &&
        identical(drawn, _drawnOf(this.state)) &&
        state.range == this.state.range &&
        state.span == this.state.span &&
        state.chart == this.state.chart;
  }

  /// This view, answering for [state] ([_drawsAs]).
  _ChartView _as(ChartState state) => _ChartView._(
    state: state,
    chart: chart,
    l10n: l10n,
    series: series,
    references: references,
    startDay: startDay,
    endDay: endDay,
    facts: facts,
    data: data,
    loading: loading,
    message: message,
    notices: notices,
    values: values,
    sentence: sentence,
    today: today,
    window: window,
    windowLabel: windowLabel,
    windowSpoken: windowSpoken,
    canStepBack: canStepBack,
    canStepForward: canStepForward,
    restingDays: restingDays,
  );

  /// A refold keeps what was drawn ([ChartLoading.previous]): the plot the
  /// person is looking at is not blanked while the notes are read again. It
  /// is drawn as it was read — series, names, colours and goals from the
  /// chart that read it — since an edit or a sync may have removed, moved or
  /// rekeyed a series, and the old numbers would stand under the new names.
  factory _ChartView.of(ChartState state, AppLocalizations l10n) {
    return switch (state) {
      ChartLoading(previous: final previous?) => _ready(state, previous, l10n),
      ChartLoading() => _empty(state, l10n, loading: true),
      ChartFailed() => _empty(state, l10n, loading: false),
      ChartReady() => _ready(state, state, l10n),
    };
  }

  /// The series as the chart defines them, holding [data] where it was read
  /// and nothing where it was not, and the flat lines [facts] give them.
  static List<SeriesPlotSeries> _seriesOf(
    SavedChart chart,
    ChartData? data,
    List<ChartRangeFacts>? facts,
  ) => List.unmodifiable([
    for (var at = 0; at < chart.series.length; at++)
      SeriesPlotSeries(
        data: data != null && at < data.series.length
            ? data.series[at].reading.data
            : ChartSeriesData.empty,
        name: chartSeriesName(chart.series[at]),
        slot: chart.series[at].colour,
        goal: chart.series[at].goal?.toDouble(),
        levels: facts != null && at < facts.length
            ? _levelsOf(chart.stats, facts[at])
            : const [],
      ),
  ]);

  /// The flat lines of one series, at its figures of the window unrounded, so
  /// a line stands where its values put it (§18 EV); none over fewer than two
  /// values, where the facts say "—" too (EW).
  static List<SeriesPlotLevel> _levelsOf(
    Set<ChartStat> stats,
    ChartRangeFacts facts,
  ) {
    if (facts.count < 2) return const [];
    return List.unmodifiable([
      for (final stat in ChartStat.values)
        if (stats.contains(stat))
          for (final (kind, value) in switch (stat) {
            ChartStat.mean => [(SeriesPlotLevelKind.mean, facts.average)],
            ChartStat.median => [(SeriesPlotLevelKind.median, facts.median)],
            ChartStat.extremes => [
              (SeriesPlotLevelKind.low, facts.low),
              (SeriesPlotLevelKind.high, facts.high),
            ],
          })
            if (value != null) SeriesPlotLevel(kind: kind, value: value),
    ]);
  }

  /// A stored name is read as it is, so one made of spaces reaches here: the
  /// kit is handed it trimmed, and knows such a line by its number.
  static List<SeriesPlotReference> _referencesOf(SavedChart chart) =>
      List.unmodifiable([
        for (final line in chart.lines)
          SeriesPlotReference(
            value: line.at.toDouble(),
            name: line.name.trim(),
          ),
      ]);

  /// Loading and a failed read: the card in its place with an empty readout
  /// and "—" facts, nothing under it.
  static _ChartView _empty(
    ChartState state,
    AppLocalizations l10n, {
    required bool loading,
  }) {
    final today = chartDayOfDate(DateTime.now());
    // Widened by the chart's bucket, so a chart's label holds when its read
    // lands: a weekly one on the week start the bloc learned with the kept
    // view (§16 DT), Monday while it knows none.
    final weekStart = switch (state) {
      ChartLoading(:final weekStart) ||
      ChartFailed(:final weekStart) => weekStart,
      ChartReady() => null,
    };
    final window = chartWindowOf(
      state.range,
      today: today,
      span: state.span,
      bucket: state.chart.bucket,
      weekStart: weekStart ?? DateTime.monday,
    );
    // All starts at its first value, which nothing has read yet.
    final all = state.range == ChartRange.all;
    return _ChartView._(
      state: state,
      chart: state.chart,
      l10n: l10n,
      series: _seriesOf(state.chart, null, null),
      references: _referencesOf(state.chart),
      startDay: window.firstDay,
      endDay: window.lastDay,
      facts: null,
      data: null,
      loading: loading,
      message: loading
          ? null
          : (
              title: l10n.chartReadFailed,
              line: null,
              action: l10n.retry,
              retry: true,
            ),
      notices: const [],
      values: const [],
      sentence: chartTitleOf(state.chart, l10n),
      today: today,
      window: window,
      windowLabel: all
          ? l10n.chartRangeSpokenAll
          : chartWindowLabel(l10n, window, today: today),
      windowSpoken: all
          ? l10n.chartRangeSpokenAll
          : chartWindowSpoken(l10n, window, today: today),
      canStepBack: false,
      canStepForward: false,
      restingDays: null,
    );
  }

  /// [state] drawing [drawn]: its own read, or the one a refold keeps.
  static _ChartView _ready(
    ChartState state,
    ChartReady drawn,
    AppLocalizations l10n,
  ) {
    final ChartReady(:chart, :data, :facts, :range, :window) = drawn;
    final series = _seriesOf(chart, data, facts);
    final references = _referencesOf(chart);
    final count = math.min(series.length, facts.length);
    final shown = series.sublist(0, count);
    final shownFacts = facts.sublist(0, count);
    final today = data.today;
    final firstValueDay = chartFirstValueDay(shown.map((one) => one.data));
    final lastValueDay = chartLastValueDay(shown.map((one) => one.data));
    bool canStep(int direction) => chartWindowCanStep(
      direction,
      range: range,
      window: window,
      today: today,
      firstValueDay: firstValueDay,
      lastValueDay: lastValueDay,
      bucket: chart.bucket,
    );
    // Per series, the window's days as two indices of its data (CM).
    final windows = [
      for (final one in shown)
        (
          chartDayLowerBound(one.data.days, window.firstDay),
          chartDayLowerBound(one.data.days, window.lastDay + 1),
        ),
    ];
    final windowSpoken = chartWindowSpoken(l10n, window, today: today);
    final notices = _noticesOf(chart, data, l10n);
    return _ChartView._(
      state: state,
      chart: chart,
      l10n: l10n,
      series: shown,
      references: references,
      startDay: window.firstDay,
      endDay: window.lastDay,
      facts: shownFacts,
      data: data,
      loading: false,
      message: _messageOf(chart, data, shown, l10n),
      notices: notices,
      values: _valuesOf(shown, windows, chart.bucket),
      sentence: seriesPlotSentence(
        series: shown,
        facts: shownFacts,
        words: chartWordsOf(
          l10n,
          bucket: chart.bucket,
          today: today,
          weekStart: data.weekStart,
        ),
        speech: chartSpeechOf(
          l10n,
          range == ChartRange.custom
              ? windowSpoken
              : chartRangeSpoken(l10n, range),
          bucket: chart.bucket,
        ),
        trendDays: chart.drawsAverage ? chart.averageDays : null,
        later: [
          for (final (at, one) in shown.indexed)
            math.max(
              0,
              windows[at].$2 - math.max(windows[at].$1, one.data.laterFrom),
            ),
        ],
        references: references,
      ),
      today: today,
      window: window,
      windowLabel: chartWindowLabel(l10n, window, today: today),
      windowSpoken: windowSpoken,
      canStepBack: canStep(-1),
      canStepForward: canStep(1),
      restingDays: [for (final one in shownFacts) one.latestDay],
    );
  }

  /// One row per kind of problem present, in the spec's order; a pattern's
  /// row names the first series that has one.
  static List<_Notice> _noticesOf(
    SavedChart chart,
    ChartData data,
    AppLocalizations l10n,
  ) {
    var notFound = 0;
    final notAvailable = <String>[];
    for (final note in data.notesLeftOut) {
      switch (note.problem) {
        case ChartNoteProblem.notFound:
        case ChartNoteProblem.fromPartner:
          notFound++;
        case ChartNoteProblem.notAvailable:
          notAvailable.add(note.title);
      }
    }
    _Notice? pattern;
    for (var at = 0; at < data.series.length && pattern == null; at++) {
      final problem = data.series[at].problem;
      if (problem == null) continue;
      final name = at < chart.series.length
          ? chartSeriesName(chart.series[at])
          : '';
      pattern = (
        label: switch (problem) {
          CheckPatternProblem.tooSlow ||
          CheckPatternProblem.ranOut => l10n.chartPatternSlow(name),
          _ => chartPatternProblemText(l10n, problem),
        },
        identifier: SemanticsIds.chartNoticePattern,
      );
    }
    return List.unmodifiable([
      if (notFound > 0)
        (
          label: l10n.chartNotesNotFound(notFound),
          identifier: SemanticsIds.chartNoticeNotFound,
        ),
      if (notAvailable.isNotEmpty)
        (
          label: notAvailable.length == 1
              ? l10n.chartNoteNotAvailable(notAvailable.single)
              : l10n.chartNotesNotAvailable(notAvailable.length),
          identifier: SemanticsIds.chartNoticeNotAvailable,
        ),
      ?pattern,
    ]);
  }

  /// The plot's message, decided in this order: no note named; every named
  /// note left out; nothing at all. A range that only holds no value needs
  /// none: the plot says so itself — so a chart of only later values draws
  /// them under All and says "No values in this range" under a preset (CN).
  /// A chart that does not draw its later values (CQ), or holds them in
  /// the week or the month of today (§14 DA), and found nothing else says
  /// that they are there: "Lines with a date and a value show here" would
  /// be untrue of a note that holds such lines.
  static _PlotMessage? _messageOf(
    SavedChart chart,
    ChartData data,
    List<SeriesPlotSeries> series,
    AppLocalizations l10n,
  ) {
    final noteIds = switch (chart.source) {
      NotesChartSource(:final noteIds) => noteIds,
    };
    if (noteIds.isEmpty) {
      return (
        title: l10n.chartNoNotesTitle,
        line: l10n.chartNoNotesLine,
        action: l10n.chartAddNote,
        retry: false,
      );
    }
    if (data.notesRead == 0 && data.notesLeftOut.isNotEmpty) {
      // A fixed title: the notices under the card say which notes and why,
      // and their labels joined here were cut at 200 % in German.
      return (
        title: l10n.chartNotesMissingTitle,
        line: l10n.chartNoNotesLine,
        action: l10n.chartEdit,
        retry: false,
      );
    }
    if (series.any((one) => one.data.days.isNotEmpty)) return null;
    // Nothing drawn and a value after today counted: the chart leaves them
    // out (CQ), or holds them in today's week or month (§14 DA).
    final onlyLater = data.series.any((one) => one.reading.afterToday > 0);
    return (
      title: l10n.chartNoValuesTitle,
      line: onlyLater ? l10n.chartOnlyFutureLine : l10n.chartNoValuesLine,
      action: l10n.chartEdit,
      retry: false,
    );
  }

  /// Values' flat index: the days the plot draws with a value in any
  /// series — the later ones too, as the plot draws them (CM) — newest
  /// first, each month under its label with its count (L21); over weeks or
  /// months a day is a bucket's first and the sections are years, since a
  /// week across two months belongs to no month (L75). [windows] is per
  /// series the window's first index and the index past its last. Built
  /// once per data and range, so the list builds a row by index and nothing
  /// else.
  ///
  /// Each series' window is already ordered by day, so the days are merged
  /// from the windows' ends, newest first, a day held by several series
  /// taken once — no set and no sort; and a section's first day is found
  /// once per section, not a date per day (§16 DU).
  static List<_ValuesEntry> _valuesOf(
    List<SeriesPlotSeries> series,
    List<(int, int)> windows,
    ChartBucket bucket,
  ) {
    final ends = [for (final (_, to) in windows) to];
    final newest = <int>[];
    while (true) {
      int? next;
      for (var at = 0; at < series.length; at++) {
        if (ends[at] <= windows[at].$1) continue;
        final day = series[at].data.days[ends[at] - 1];
        if (next == null || day > next) next = day;
      }
      if (next == null) break;
      for (var at = 0; at < series.length; at++) {
        final all = series[at].data.days;
        while (ends[at] > windows[at].$1 && all[ends[at] - 1] == next) {
          ends[at]--;
        }
      }
      newest.add(next);
    }
    if (newest.isEmpty) return const [];
    final byDay = bucket == ChartBucket.day;
    // The first day of [day]'s month — or its year, over weeks or months.
    int sectionStartOf(int day) {
      final date = chartDateOfDay(day);
      return chartDayOfDate(
        DateTime.utc(date.year, byDay ? date.month : DateTime.january),
      );
    }

    final entries = <_ValuesEntry>[];
    var from = 0;
    while (from < newest.length) {
      final start = sectionStartOf(newest[from]);
      var to = from + 1;
      while (to < newest.length && newest[to] >= start) {
        to++;
      }
      entries.add((
        header: true,
        day: newest[from],
        count: to - from,
        first: false,
        last: false,
      ));
      for (var i = from; i < to; i++) {
        entries.add((
          header: false,
          day: newest[i],
          count: 0,
          first: i == from,
          last: i == to - 1,
        ));
      }
      from = to;
    }
    return List.unmodifiable(entries);
  }
}
