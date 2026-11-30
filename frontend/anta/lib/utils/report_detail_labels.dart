import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../constants/calendar_categories.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart' show CalendarWeekStart;
import '../models/calendar_report.dart';
import '../models/category_profile.dart' show ReportTarget;
import '../models/report_breakdown.dart';
import '../models/report_detail.dart';
import 'category_profile_labels.dart' show categoryGoalReadBack, lifeAreaName;
import 'report_labels.dart';

/// The digit counts a detail page's caption templates write their figures
/// at (D22): a count's, an hours figure's whole part and an amount's whole
/// part — from the widest figure the page holds, so no caption is cut by
/// the ellipsis, and joined to the caption lines' memo key, so only a
/// refold that crosses a digit count re-measures.
typedef ReportDetailDigits = ({int counts, int hours, int money});

/// Every word a Report detail page says (`docs/calendar-report-details-spec.md`
/// §6, §10) over the page's one [ReportLabels], so an hour, an amount and a
/// count read as the report's own cards write them and nothing is retyped.
/// Built once per build, beside the labels it wraps; free of widgets.
///
/// A period's caption leads with the bare figure (D18): the unit is the Show
/// row's, and "18 events" in every row would take two lines at 1.3.
class ReportDetailLabels {
  ReportDetailLabels(this.labels);

  /// The report's words, whose formatters this reads through.
  final ReportLabels labels;

  AppLocalizations get l10n => labels.l10n;

  late final DateFormat _dayInMonth = DateFormat('EEE d', l10n.localeName);
  late final DateFormat _dayAcrossMonths = DateFormat.MMMEd(l10n.localeName);
  late final DateFormat _daySpoken = DateFormat.MMMMEEEEd(l10n.localeName);
  late final DateFormat _month = DateFormat.MMMM(l10n.localeName);
  late final DateFormat _monthOfYear = DateFormat.yMMMM(l10n.localeName);
  late final DateFormat _year = DateFormat.y(l10n.localeName);
  late final DateFormat _weekdayName = DateFormat.EEEE(l10n.localeName);
  late final DateFormat _hourWithPeriod = DateFormat.j(l10n.localeName);
  late final DateFormat _hourOfDay = DateFormat.Hm(l10n.localeName);

  /// Whether the locale's clock writes a day period ("6 PM"): the When
  /// chart's own test, so the hour rows and its axis agree.
  late final bool _writesDayPeriod =
      (DateFormat.jm(l10n.localeName).pattern ?? '').contains('a');

  /// The page's title: the subject as the report names it — "Over time" for
  /// the whole report, a category's or a life area's name, `#tag`, an
  /// event's title. A category that is gone, or an event [report] does not
  /// hold, names its section instead: a gone category's events now draw as
  /// Other, and "Other" — or a raw id — over the page would be a false name.
  String title(ReportDetailSubject subject, CalendarReport? report) =>
      switch (subject) {
        ReportTimeDetail(:final scope) when _isUnnamed(scope, report) =>
          l10n.reportSectionOverTime,
        ReportTimeDetail(:final scope) => scopeName(scope, report),
        ReportGoalDetail(:final categoryId) when _isGone(categoryId) =>
          l10n.reportSectionGoals,
        ReportGoalDetail(:final categoryId) => _categoryName(categoryId),
        ReportWhenDetail() => l10n.reportSectionWhen,
      };

  /// The empty page's one caption (D23): "Gym has nothing in this period."
  /// for a category, an area, a tag or an event that exists; the nameless
  /// sentence for the whole report and When — "Over time has nothing" names
  /// a section, not a subject — and for a subject that is gone, as [title]
  /// says.
  String emptyCaption(ReportDetailSubject subject, CalendarReport? report) =>
      switch (subject) {
        ReportTimeDetail(:final scope) when _isUnnamed(scope, report) =>
          l10n.reportDetailEmptyNameless,
        ReportGoalDetail(:final categoryId) when _isGone(categoryId) =>
          l10n.reportDetailEmptyNameless,
        ReportWhenDetail() => l10n.reportDetailEmptyNameless,
        _ => l10n.reportDetailEmpty(title(subject, report)),
      };

  /// Whether [scope] has no name of its own to give the page: the whole
  /// report, a category that is gone, an event [report] does not hold.
  static bool _isUnnamed(ReportScope scope, CalendarReport? report) =>
      switch (scope) {
        ReportScopeAll() => true,
        ReportScopeCategory(:final categoryId) => _isGone(categoryId),
        ReportScopeEvent(:final eventId) =>
          report?.events.containsKey(eventId) != true,
        ReportScopeArea() || ReportScopeTag() => false,
      };

  /// Whether [id] no longer names a category: resolving it lands on
  /// another one (Other), where its events moved.
  static bool _isGone(String id) => CalendarCategories.resolve(id).id != id;

  /// [scope] by name, as the page's title and its empty caption say it.
  String scopeName(ReportScope scope, CalendarReport? report) =>
      switch (scope) {
        ReportScopeAll() => l10n.reportSectionOverTime,
        ReportScopeCategory(:final categoryId) => _categoryName(categoryId),
        ReportScopeArea(:final area) => lifeAreaName(l10n, area),
        ReportScopeTag(:final key) => '#$key',
        ReportScopeEvent(:final eventId) =>
          report?.events[eventId]?.title ?? l10n.reportSectionOverTime,
      };

  /// A part row's name: its category's, or its event's title.
  String partName(ReportBreakdownPart part, CalendarReport? report) {
    final categoryId = part.categoryId;
    if (categoryId != null) return _categoryName(categoryId);
    final eventId = part.eventId!;
    return report?.events[eventId]?.title ?? eventId;
  }

  String _categoryName(String id) =>
      CalendarCategories.labelOf(CalendarCategories.resolve(id), l10n);

  /// The Show menu's word for [measure]; Events, Hours and Tasks are the
  /// tiles' own.
  String measureName(ReportBreakdownMeasure measure) => switch (measure) {
    ReportBreakdownMeasure.events => l10n.reportTileEvents,
    ReportBreakdownMeasure.attendance => l10n.reportDetailMeasureAttendance,
    ReportBreakdownMeasure.hours => l10n.reportTileHours,
    ReportBreakdownMeasure.tasks => l10n.reportTileTasks,
    ReportBreakdownMeasure.money => l10n.reportDetailMeasureMoney,
  };

  /// The By row's word for [unit].
  String unitName(ReportTrendUnit unit) => switch (unit) {
    ReportTrendUnit.day => l10n.reportDetailUnitDay,
    ReportTrendUnit.week => l10n.reportDetailUnitWeek,
    ReportTrendUnit.month => l10n.reportDetailUnitMonth,
  };

  /// The section label above the periods.
  String unitSection(ReportTrendUnit unit) => switch (unit) {
    ReportTrendUnit.day => l10n.reportDetailDays,
    ReportTrendUnit.week => l10n.reportDetailWeeks,
    ReportTrendUnit.month => l10n.reportDetailMonths,
  };

  /// A period row's name: a day with its month only when the span crosses
  /// one, a week by [ReportLabels.weekSpan] (the year on both ends wrapped
  /// every German 2.0 week to two lines), a month with its year only when
  /// the span crosses one.
  String periodLabel(ReportBreakdownBucket bucket, ReportBreakdown breakdown) {
    final start = bucket.start;
    return switch (breakdown.unit) {
      ReportTrendUnit.day => _dayName(
        start,
        crossesMonths: _crossesMonths(breakdown),
      ),
      ReportTrendUnit.week => labels.weekSpan(start, bucket.end),
      ReportTrendUnit.month => _monthName(
        start,
        crossesYears: _crossesYears(breakdown),
      ),
    };
  }

  String _dayName(DateTime day, {required bool crossesMonths}) =>
      crossesMonths ? _dayAcrossMonths.format(day) : _dayInMonth.format(day);

  String _monthName(DateTime first, {required bool crossesYears}) =>
      crossesYears ? _monthOfYear.format(first) : _month.format(first);

  /// A period as a screen reader hears it: the day or the week in full,
  /// the month as it is drawn.
  String periodSpoken(
    ReportBreakdownBucket bucket,
    ReportBreakdown breakdown,
  ) => switch (breakdown.unit) {
    ReportTrendUnit.day => _daySpoken.format(bucket.start),
    ReportTrendUnit.week => labels.yearSpanSpoken(bucket.start, bucket.end),
    ReportTrendUnit.month => periodLabel(bucket, breakdown),
  };

  static bool _crossesMonths(ReportBreakdown breakdown) {
    final buckets = breakdown.buckets;
    if (buckets.isEmpty) return false;
    final first = buckets.first.start;
    final last = buckets.last.end;
    return first.year != last.year || first.month != last.month;
  }

  static bool _crossesYears(ReportBreakdown breakdown) {
    final buckets = breakdown.buckets;
    return buckets.isNotEmpty &&
        buckets.first.start.year != buckets.last.end.year;
  }

  static int _percentOf(ReportTotals totals) =>
      (totals.attended * 100 / totals.tracked).round();

  /// A period's or a part's figures under [measure] (spec §6.3): "18 · 1
  /// missed · 1 ahead", "17 ahead" after today, "12 planned" in a plan, "9
  /// of 12 · 75 %", "14.5 h", "9 of 12", "€240 spent · €80 received";
  /// "Not tracked" where events happened and none is tracked; "Nothing".
  String caption(
    ReportBreakdownCell cell,
    ReportBreakdownMeasure measure,
    ReportTense tense,
  ) => _facts(cell, measure, tense, spoken: false).join(ReportLabels.separator);

  /// Whether [caption] shows a figure for [cell] under [measure] — what
  /// makes a period row a button: a row reading "Nothing" or "Not tracked"
  /// has nothing its list would answer for the measure shown. Ahead counts
  /// under the measures whose caption says it.
  bool showsFigure(ReportBreakdownCell cell, ReportBreakdownMeasure measure) =>
      switch (measure) {
        ReportBreakdownMeasure.attendance =>
          cell.totals.tracked > 0 ||
              (cell.totals.occurrences == 0 && cell.ahead > 0),
        _ => cell.hasData(measure),
      };

  /// [caption]'s figures with their units, comma-joined, for a row's
  /// spoken label: "18 events, 1 missed, 1 ahead".
  String spokenFacts(
    ReportBreakdownCell cell,
    ReportBreakdownMeasure measure,
    ReportTense tense,
  ) => _facts(cell, measure, tense, spoken: true).join(', ');

  /// A period row's spoken label: "October: 18 events, 1 missed".
  String periodRowSpoken(
    ReportBreakdownBucket bucket,
    ReportBreakdown breakdown,
    ReportBreakdownMeasure measure,
  ) => l10n.reportDetailPeriodSpoken(
    periodSpoken(bucket, breakdown),
    spokenFacts(bucket.cell, measure, breakdown.tense),
  );

  /// A part row's spoken label: its name, then its figures.
  String partRowSpoken(
    String name,
    ReportBreakdownCell cell,
    ReportBreakdownMeasure measure,
    ReportTense tense,
  ) => l10n.reportDetailPeriodSpoken(name, spokenFacts(cell, measure, tense));

  List<String> _facts(
    ReportBreakdownCell cell,
    ReportBreakdownMeasure measure,
    ReportTense tense, {
    required bool spoken,
  }) {
    final totals = cell.totals;
    final ahead = cell.ahead;
    final nothing = [l10n.reportDetailNothing];
    switch (measure) {
      case ReportBreakdownMeasure.events:
        if (!cell.hasData(measure)) return nothing;
        if (tense == ReportTense.future) {
          return [l10n.reportPlannedCount(totals.kept)];
        }
        if (totals.occurrences == 0) return [_aheadOnly(ahead, spoken: spoken)];
        return [
          spoken
              ? l10n.reportEventCount(totals.kept)
              : labels.count(totals.kept),
          if (totals.missed > 0) l10n.reportDetailMissed(totals.missed),
          if (ahead > 0) l10n.reportAheadCount(ahead),
        ];
      case ReportBreakdownMeasure.attendance:
        if (totals.tracked == 0) {
          if (totals.occurrences > 0) return [l10n.reportDetailNotTracked];
          return ahead > 0 ? [_aheadOnly(ahead, spoken: spoken)] : nothing;
        }
        final part = l10n.reportOfTotal(
          labels.count(totals.attended),
          labels.count(totals.tracked),
        );
        final percent = '${_percentOf(totals)}';
        return [
          spoken ? l10n.reportDetailAttended(part) : part,
          spoken
              ? l10n.reportPercentSpoken(percent)
              : l10n.reportPercent(percent),
          if (ahead > 0) l10n.reportAheadCount(ahead),
        ];
      case ReportBreakdownMeasure.hours:
        if (!cell.hasData(measure)) return nothing;
        return [
          spoken
              ? labels.hoursSpoken(totals.minutesKept)
              : labels.hours(totals.minutesKept),
        ];
      case ReportBreakdownMeasure.tasks:
        if (!cell.hasData(measure)) return nothing;
        final done = labels.count(totals.tasksTicked);
        return [
          spoken
              ? l10n.reportDetailTasksTotal(done, totals.tasksTotal)
              : l10n.reportOfTotal(done, labels.count(totals.tasksTotal)),
        ];
      case ReportBreakdownMeasure.money:
        if (!cell.hasData(measure)) return nothing;
        return _money(cell);
    }
  }

  /// A caption that holds nothing but what is ahead: drawn "34 ahead", the
  /// Show row naming the unit; spoken "34 events ahead", since a listener
  /// hears no Show row beside it.
  String _aheadOnly(int ahead, {required bool spoken}) => spoken
      ? l10n.reportDetailEventsAhead(ahead)
      : l10n.reportAheadCount(ahead);

  List<String> _money(ReportBreakdownCell cell) => [
    if (cell.spentCents > 0)
      l10n.reportDetailSpent(labels.money(cell.spentCents)),
    if (cell.receivedCents > 0)
      l10n.reportDetailReceived(labels.money(cell.receivedCents)),
  ];

  /// The standing templates' digit counts — 888, 888.8 h, 8,888.88 — the
  /// fewest any template writes, so a page of small figures keeps the
  /// height it always had.
  static final ReportDetailDigits standardDigits = (
    counts: '${ReportMetrics.tileTemplateCount}'.length,
    hours: '${ReportMetrics.tileTemplateHours.truncate()}'.length,
    money: '${ReportMetrics.detailTemplateCents ~/ _centsPerUnit}'.length,
  );

  /// The digit counts the widest figures of [breakdown] need — its
  /// periods', its parts' and its total's — never fewer than
  /// [standardDigits] (D22): a year of rent or a four-digit count is drawn
  /// whole.
  static ReportDetailDigits digitsOf(ReportBreakdown breakdown) {
    var count = 0;
    var minutes = 0;
    var cents = 0;
    for (final cell in [
      for (final bucket in breakdown.buckets) bucket.cell,
      for (final part in breakdown.parts) part.cell,
      breakdown.total,
    ]) {
      final totals = cell.totals;
      for (final figure in [
        totals.kept,
        totals.missed,
        totals.attended,
        totals.tracked,
        totals.tasksTicked,
        totals.tasksTotal,
        cell.ahead,
      ]) {
        count = math.max(count, figure);
      }
      minutes = math.max(minutes, totals.minutesKept);
      cents = math.max(cents, math.max(cell.spentCents, cell.receivedCents));
    }
    final standard = standardDigits;
    return (
      counts: math.max(standard.counts, '$count'.length),
      hours: math.max(
        standard.hours,
        '${(minutes / Duration.minutesPerHour).round()}'.length,
      ),
      money: math.max(standard.money, '${cents ~/ _centsPerUnit}'.length),
    );
  }

  /// A whole figure of [digits] 8s.
  static int _eights(int digits) =>
      int.parse(ReportMetrics.goalTemplateDigit * digits);

  /// A decimal figure of [digits] 8s and one 8 after the point, "888.8".
  static double _eightsDecimal(int digits) =>
      _eights(digits) + int.parse(ReportMetrics.goalTemplateDigit) / 10;

  static int _templateMinutesOf(ReportDetailDigits digits) =>
      (_eightsDecimal(digits.hours) * Duration.minutesPerHour).round();

  /// An amount of [ReportDetailDigits.money] 8s in whole units, as
  /// [ReportLabels.money] writes every amount.
  static int _templateCentsOf(ReportDetailDigits digits) =>
      _eights(digits.money) * _centsPerUnit;

  static ReportBreakdownCell _templateMoneyOf(ReportDetailDigits digits) =>
      ReportBreakdownCell(
        totals: ReportTotals.empty,
        spentCents: _templateCentsOf(digits),
        receivedCents: _templateCentsOf(digits),
      );

  static const _centsPerUnit = 100;

  /// The shapes every period's or part's caption under [measure] can take
  /// in [tense], in 8s at [digits] (spec §6.3 "Caption lines"; D22) — what
  /// the rows' height is measured from, never their values. "ahead" only in
  /// a current span, "missed" only when the subject [tracks] a
  /// presence-tracked occurrence, so a past span's German 2.0 rows keep one
  /// line. Without [digits], the standing templates.
  List<String> captionTemplates(
    ReportBreakdownMeasure measure,
    ReportTense tense, {
    required bool tracks,
    ReportDetailDigits? digits,
  }) {
    final widths = digits ?? standardDigits;
    final n = _eights(widths.counts);
    final eights = labels.count(n);
    final current = tense == ReportTense.current;
    final sep = ReportLabels.separator;
    return [
      l10n.reportDetailNothing,
      ...switch (measure) {
        ReportBreakdownMeasure.events =>
          tense == ReportTense.future
              ? [l10n.reportPlannedCount(n)]
              : [
                  [
                    eights,
                    if (tracks) l10n.reportDetailMissed(n),
                    if (current) l10n.reportAheadCount(n),
                  ].join(sep),
                  if (current) l10n.reportAheadCount(n),
                ],
        ReportBreakdownMeasure.attendance => [
          [
            l10n.reportOfTotal(eights, eights),
            l10n.reportPercent('100'),
            if (current) l10n.reportAheadCount(n),
          ].join(sep),
          l10n.reportDetailNotTracked,
        ],
        ReportBreakdownMeasure.hours => [
          labels.hours(_templateMinutesOf(widths)),
        ],
        ReportBreakdownMeasure.tasks => [l10n.reportOfTotal(eights, eights)],
        ReportBreakdownMeasure.money => [
          _money(_templateMoneyOf(widths)).join(sep),
        ],
      },
    ];
  }

  /// The Total row's value: the whole counted range in the measure's words
  /// — "18 events · 1 missed · 2 ahead", "12 planned", "9 of 12 attended ·
  /// 75 %", "14.5 h", "9 of 12 tasks", "€240 spent · €80 received".
  String total(
    ReportBreakdownCell cell,
    ReportBreakdownMeasure measure,
    ReportTense tense,
  ) {
    final totals = cell.totals;
    final sep = ReportLabels.separator;
    return switch (measure) {
      ReportBreakdownMeasure.events =>
        tense == ReportTense.future
            ? l10n.reportPlannedCount(totals.kept)
            : [
                l10n.reportEventCount(totals.kept),
                if (totals.missed > 0) l10n.reportDetailMissed(totals.missed),
                if (cell.ahead > 0) l10n.reportAheadCount(cell.ahead),
              ].join(sep),
      ReportBreakdownMeasure.attendance =>
        totals.tracked == 0
            ? l10n.reportDetailNotTracked
            : [
                l10n.reportDetailAttended(
                  l10n.reportOfTotal(
                    labels.count(totals.attended),
                    labels.count(totals.tracked),
                  ),
                ),
                l10n.reportPercent('${_percentOf(totals)}'),
              ].join(sep),
      ReportBreakdownMeasure.hours => labels.hours(totals.minutesKept),
      ReportBreakdownMeasure.tasks => l10n.reportDetailTasksTotal(
        labels.count(totals.tasksTicked),
        totals.tasksTotal,
      ),
      ReportBreakdownMeasure.money =>
        cell.hasData(measure)
            ? _money(cell).join(sep)
            : l10n.reportDetailNothing,
    };
  }

  /// Every value the Total row can show under [measure] in [tense], its
  /// figures in 8s at [digits] — what the row's caption lines are measured
  /// from, so a step from 32 events to 339 never moves the rows below.
  /// "missed" and "ahead" drop as the period rows' templates drop them.
  List<String> totalTemplates(
    ReportBreakdownMeasure measure,
    ReportTense tense, {
    required bool tracks,
    ReportDetailDigits? digits,
  }) {
    final widths = digits ?? standardDigits;
    final n = _eights(widths.counts);
    final eights = labels.count(n);
    final sep = ReportLabels.separator;
    return switch (measure) {
      ReportBreakdownMeasure.events =>
        tense == ReportTense.future
            ? [l10n.reportPlannedCount(n)]
            : [
                [
                  l10n.reportEventCount(n),
                  if (tracks) l10n.reportDetailMissed(n),
                  if (tense == ReportTense.current) l10n.reportAheadCount(n),
                ].join(sep),
              ],
      ReportBreakdownMeasure.attendance => [
        [
          l10n.reportDetailAttended(l10n.reportOfTotal(eights, eights)),
          l10n.reportPercent('100'),
        ].join(sep),
        l10n.reportDetailNotTracked,
      ],
      ReportBreakdownMeasure.hours => [
        labels.hours(_templateMinutesOf(widths)),
      ],
      ReportBreakdownMeasure.tasks => [l10n.reportDetailTasksTotal(eights, n)],
      ReportBreakdownMeasure.money => [
        _money(_templateMoneyOf(widths)).join(sep),
        l10n.reportDetailNothing,
      ],
    };
  }

  /// The Average row's values under [measure] for every unit, the widest
  /// figure at [digits] in each — one height whatever the average and the
  /// By pick; an average is never wider than the total it divides.
  List<String> averageTemplates(
    ReportBreakdownMeasure measure, {
    ReportDetailDigits? digits,
  }) {
    final widths = digits ?? standardDigits;
    final figure = switch (measure) {
      ReportBreakdownMeasure.hours => labels.hours(_templateMinutesOf(widths)),
      ReportBreakdownMeasure.money => labels.money(_templateCentsOf(widths)),
      _ => labels.hoursFigure(_eightsDecimal(widths.counts)),
    };
    return [
      l10n.reportDetailPerDay(figure),
      l10n.reportDetailPerWeek(figure),
      l10n.reportDetailPerMonth(figure),
    ];
  }

  /// How many whole units [breakdown] counted (D11): each period by its
  /// share of the unit's days, so a month by weeks whose first week holds
  /// one day is not divided by five whole weeks and a sixth.
  static double countedUnits(ReportBreakdown breakdown) =>
      breakdown.buckets.fold(0.0, (sum, b) => sum + b.countedDays / b.unitDays);

  /// The Average row's value, "2.5 a week", "3.5 h a day", "€240 a month";
  /// null where the measure has no average (Attendance and Tasks are
  /// shares), with fewer than two periods, or under one whole unit counted.
  String? average(ReportBreakdown breakdown, ReportBreakdownMeasure measure) {
    if (measure == ReportBreakdownMeasure.attendance ||
        measure == ReportBreakdownMeasure.tasks) {
      return null;
    }
    final units = countedUnits(breakdown);
    if (breakdown.buckets.length < 2 || units < 1) return null;
    final value = breakdown.total.valueOf(measure) / units;
    final figure = switch (measure) {
      ReportBreakdownMeasure.hours => labels.hours(value.round()),
      ReportBreakdownMeasure.money => labels.money(value.round()),
      _ => labels.hoursFigure(value),
    };
    return switch (breakdown.unit) {
      ReportTrendUnit.day => l10n.reportDetailPerDay(figure),
      ReportTrendUnit.week => l10n.reportDetailPerWeek(figure),
      ReportTrendUnit.month => l10n.reportDetailPerMonth(figure),
    };
  }

  /// The section label above a periodic goal's periods (spec §7).
  String goalSection(TargetPeriod period) => switch (period) {
    TargetPeriod.day => l10n.reportDetailDays,
    TargetPeriod.week => l10n.reportDetailWeeks,
    TargetPeriod.month => l10n.reportDetailMonths,
    TargetPeriod.year => l10n.reportDetailYear,
  };

  /// A goal period row's name: the period's days whole, even where it
  /// starts before the span (the lookback) — the goal counts them, so its
  /// row says the goal's number (the record's §5.3). A day names its month
  /// and a month its year only when [periods] cross one, as the Over time
  /// rows do.
  String goalPeriodLabel(
    TargetPeriod unit,
    ReportGoalPeriod period, {
    required List<ReportGoalPeriod> periods,
  }) {
    final first = periods.isEmpty ? period.start : periods.first.start;
    final last = periods.isEmpty ? period.end : periods.last.end;
    return switch (unit) {
      TargetPeriod.day => _dayName(
        period.start,
        crossesMonths: first.year != last.year || first.month != last.month,
      ),
      TargetPeriod.week => labels.weekSpan(period.start, period.end),
      TargetPeriod.month => _monthName(
        period.start,
        crossesYears: first.year != last.year,
      ),
      TargetPeriod.year => _year.format(period.start),
    };
  }

  /// A goal period as a screen reader hears it: a day or a week in full,
  /// a month or a year as drawn.
  String goalPeriodSpoken(
    TargetPeriod unit,
    ReportGoalPeriod period, {
    required List<ReportGoalPeriod> periods,
  }) => switch (unit) {
    TargetPeriod.day => _daySpoken.format(period.start),
    TargetPeriod.week => labels.yearSpanSpoken(period.start, period.end),
    _ => goalPeriodLabel(unit, period, periods: periods),
  };

  /// One period's state in the words the Goals card's glyph speaks
  /// ([ReportLabels.goalStateWord]), for any period — that one reads only
  /// the period the card's caption reads.
  String goalPeriodState(GoalState state) => switch (state) {
    GoalState.met => l10n.reportGoalStateMet,
    GoalState.onPace => l10n.reportGoalStateOnPace,
    GoalState.behind => l10n.reportGoalStateBehind,
    GoalState.over => l10n.reportGoalStateOver,
    GoalState.missed => l10n.reportGoalStateMissed,
    GoalState.notDue => l10n.reportGoalStateNotStarted,
    GoalState.future => l10n.reportGoalStatePlanned,
  };

  /// A goal period row's caption, "2 of 3 · on pace", "31 h of 40 · over",
  /// "€240 of 1,200 · met": the card's value and target words, then the
  /// period's state.
  String goalPeriodCaption(ReportGoal goal, ReportGoalPeriod period) => [
    labels.goalProgress(goal.measure, period.value, goal.target.value),
    goalPeriodState(period.state),
  ].join(ReportLabels.separator);

  /// A goal period row's spoken label: "Week of …: 2 of 3, on pace".
  String goalPeriodRowSpoken(
    ReportGoal goal,
    TargetPeriod unit,
    ReportGoalPeriod period,
  ) => l10n.reportDetailPeriodSpoken(
    goalPeriodSpoken(unit, period, periods: goal.periods),
    [
      labels.goalProgress(goal.measure, period.value, goal.target.value),
      goalPeriodState(period.state),
    ].join(', '),
  );

  /// A goal value's whole figure in the unit its caption writes it in.
  static int _goalWhole(ReportMeasure measure, int value) => switch (measure) {
    ReportMeasure.hours => value ~/ Duration.minutesPerHour,
    ReportMeasure.money => value ~/ _centsPerUnit,
    _ => value,
  };

  /// The day [categoryId]'s earliest event in [report] starts, date-only
  /// UTC, its category resolved as the report's sampler resolves it; null
  /// while the report holds none of it. The goal's streak and year tally
  /// never read a period before the one holding this day, so the Goal page
  /// lists none that ends before it either: a month before the category
  /// existed is not a miss.
  static DateTime? firstEventDayOf(CalendarReport report, String categoryId) {
    DateTime? first;
    for (final event in report.events.values) {
      if (CalendarCategories.resolve(event.categoryId).id != categoryId) {
        continue;
      }
      final start = event.startDate;
      final day = DateTime.utc(start.year, start.month, start.day);
      if (first == null || day.isBefore(first)) first = day;
    }
    return first;
  }

  /// The digits a period row of [goal] writes its value at (D22): one more
  /// than the target's (a met or an over period passes it), or the largest
  /// period value's where that is wider — a budget far over its target is
  /// drawn whole. Joined to the period rows' memo key.
  static int goalPeriodDigits(ReportGoal goal) {
    final measure = goal.measure;
    var widest = '${_goalWhole(measure, goal.target.value)}'.length + 1;
    for (final period in goal.periods) {
      widest = math.max(widest, '${_goalWhole(measure, period.value)}'.length);
    }
    return widest;
  }

  /// Every caption a period row of [goal] can show, in
  /// [ReportMetrics.goalTemplateDigit]: the value at [goalPeriodDigits] and
  /// the target at its own width, hours with the locale's decimal, beside
  /// each state word — so a row's height follows the goal, never a
  /// period's value or state.
  List<String> goalPeriodTemplates(ReportGoal goal) {
    final measure = goal.measure;
    final digits = '${_goalWhole(measure, goal.target.value)}'.length;
    const digit = ReportMetrics.goalTemplateDigit;
    int figure(int width) => switch (measure) {
      ReportMeasure.hours =>
        _eights(width) * Duration.minutesPerHour +
            int.parse(digit) * Duration.minutesPerHour ~/ 10,
      ReportMeasure.money => _eights(width) * _centsPerUnit,
      _ => _eights(width),
    };
    final progress = labels.goalProgress(
      measure,
      figure(goalPeriodDigits(goal)),
      figure(digits),
    );
    return [
      for (final state in GoalState.values)
        [progress, goalPeriodState(state)].join(ReportLabels.separator),
    ];
  }

  /// Every read-back the Goal row can show for [goal]'s kind, period and
  /// unit, its value in 8s at no fewer digits than the target's own — the
  /// category editor's words ("At least 888 a week"), so the row keeps one
  /// height whatever the target.
  List<String> goalTargetTemplates(ReportGoal goal) {
    final target = goal.target;
    final scale = CategoryGoalLimits.scaleOf(
      CategoryGoalLimits.unitOf(goal.measure),
    );
    final digits = math.max(
      '${ReportMetrics.tileTemplateCount}'.length,
      '${target.value ~/ scale}'.length,
    );
    final eights = int.parse(ReportMetrics.goalTemplateDigit * digits);
    return [
      categoryGoalReadBack(
        l10n,
        ReportTarget(
          kind: target.kind,
          value: eights * scale,
          period: target.period,
        ),
        goal.measure,
      ),
    ];
  }

  /// The Last time row's values: a two-digit day of every month with 8s
  /// for its count, and "over a year ago" — the widest month name sets the
  /// height, whichever month the last kept day falls in.
  List<String> gapLastTemplates() => [
    for (var month = 1; month <= DateTime.monthsPerYear; month++)
      l10n.reportDetailGapLast(
        labels.yearSpan(
          DateTime.utc(_templateYear, month, _templateDay),
          DateTime.utc(_templateYear, month, _templateDay),
        ),
        ReportMetrics.tileTemplateCount,
      ),
    l10n.reportDetailGapOverYear,
  ];

  /// The Longest gap row's value in 8s.
  List<String> gapLongestTemplates() => [
    l10n.reportDetailGapLongest(ReportMetrics.tileTemplateCount),
  ];

  /// Any year and a two-digit day in every month, for [gapLastTemplates].
  static const _templateYear = 2000;
  static const _templateDay = 28;

  /// A max gap goal's Last time value: the last kept day and how long ago,
  /// "over a year ago" past the lookback; null while the goal has no gap
  /// reading (the category has not occurred) or the fold knows no day.
  String? gapLast(ReportGoal goal, ReportMeasures? measures) {
    final gap = goal.gap;
    if (gap == null) return null;
    if (gap.beyondLookback) return l10n.reportDetailGapOverYear;
    final day = measures?.lastSeenDay;
    final days = measures?.lastSeenDays;
    if (day == null || days == null) return null;
    return l10n.reportDetailGapLast(labels.yearSpan(day, day), days);
  }

  /// A max gap goal's Longest gap value, the days alone — the fold keeps
  /// the longest gap's length and not its days; null under two kept days.
  String? gapLongest(ReportMeasures? measures) {
    final days = measures?.longestGapDays ?? 0;
    return days > 0 ? l10n.reportDetailGapLongest(days) : null;
  }

  /// The weekday of the When rows' [row], 0 the app's [weekStart] — the
  /// heatmap's rows count from it.
  String weekdayName(CalendarWeekStart weekStart, int row) {
    final weekday = (weekStart.weekday - 1 + row) % DateTime.daysPerWeek + 1;
    // January 2024 opens on a Monday, so its day N is weekday N.
    return _weekdayName.format(DateTime.utc(2024, 1, weekday));
  }

  /// An hour row's name as the phone writes the hour: "6 PM" where the
  /// clock writes a day period and the phone is not set to 24 hours, else
  /// "18:00".
  String hourLabel(int hour, {required bool use24Hour}) {
    final time = DateTime(2000, 1, 1, hour);
    return !use24Hour && _writesDayPeriod
        ? _hourWithPeriod.format(time)
        : _hourOfDay.format(time);
  }

  String _share(int minutes, int percent, {required bool spoken}) =>
      percent == 0 && minutes > 0
      ? l10n.reportDetailUnderOnePercent
      : spoken
      ? l10n.reportPercentSpoken('$percent')
      : l10n.reportPercent('$percent');

  /// A weekday's or an hour's caption, "14.5 h · 22 %" — [percent] its
  /// share from [ReportLabels.shares], "< 1 %" for time that rounds to
  /// none — or "Nothing".
  String whenCaption(int minutes, int percent) => minutes == 0
      ? l10n.reportDetailNothing
      : [
          labels.hours(minutes),
          _share(minutes, percent, spoken: false),
        ].join(ReportLabels.separator);

  /// A weekday's or an hour's spoken label: "Monday: 14.5 hours, 22
  /// percent".
  String whenSpoken(String name, int minutes, int percent) =>
      l10n.reportDetailPeriodSpoken(
        name,
        minutes == 0
            ? l10n.reportDetailNothing
            : [
                labels.hoursSpoken(minutes),
                _share(minutes, percent, spoken: true),
              ].join(', '),
      );

  /// The When rows' caption shapes, "888.8 h · 100 %" and the two words —
  /// one count for every weekday and hour row.
  List<String> whenTemplates() {
    final hours = labels.hours(
      (ReportMetrics.tileTemplateHours * Duration.minutesPerHour).round(),
    );
    return [
      [hours, l10n.reportPercent('100')].join(ReportLabels.separator),
      [hours, l10n.reportDetailUnderOnePercent].join(ReportLabels.separator),
      l10n.reportDetailNothing,
    ];
  }
}
