import 'package:equatable/equatable.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../models/calendar_check.dart';
import '../models/calendar_event.dart';
import '../models/date_range.dart';
import 'category_allowlist.dart';

/// The calendar periods a check is judged over (`docs/calendar-checks-roadmap.md`
/// §4.3): a [TargetPeriod] laid on the calendar's week start.
///
/// Pure, over date-only UTC days built with calendar constructors — a
/// midnight `add` is an hour off on a DST day. A period is named by its first
/// day; every method takes and returns such days.
final class CalendarCheckPeriods {
  final TargetPeriod period;

  /// `DateTime.monday..sunday`, `CalendarWeekStart.weekday`.
  final int weekStart;

  const CalendarCheckPeriods(this.period, {required this.weekStart});

  /// The first day of the period holding [day].
  DateTime startOf(DateTime day) => switch (period) {
    TargetPeriod.day => DateTime.utc(day.year, day.month, day.day),
    TargetPeriod.week => DateTime.utc(
      day.year,
      day.month,
      day.day -
          (day.weekday - weekStart + DateTime.daysPerWeek) %
              DateTime.daysPerWeek,
    ),
    TargetPeriod.month => DateTime.utc(day.year, day.month),
    TargetPeriod.year => DateTime.utc(day.year),
  };

  /// The last day of the period starting [start].
  DateTime endOf(DateTime start) => switch (period) {
    TargetPeriod.day => start,
    TargetPeriod.week => DateTime.utc(
      start.year,
      start.month,
      start.day + DateTime.daysPerWeek - 1,
    ),
    TargetPeriod.month => DateTime.utc(start.year, start.month + 1, 0),
    TargetPeriod.year => DateTime.utc(start.year, 12, 31),
  };

  DateRange spanOf(DateTime start) => (start: start, end: endOf(start));

  /// The period after the one starting [start].
  DateTime next(DateTime start) => _step(start, 1);

  /// The period before the one starting [start].
  DateTime previous(DateTime start) => _step(start, -1);

  DateTime _step(DateTime start, int by) => switch (period) {
    TargetPeriod.day => DateTime.utc(start.year, start.month, start.day + by),
    TargetPeriod.week => DateTime.utc(
      start.year,
      start.month,
      start.day + by * DateTime.daysPerWeek,
    ),
    TargetPeriod.month => DateTime.utc(start.year, start.month + by),
    TargetPeriod.year => DateTime.utc(start.year + by),
  };

  /// The days of the period starting [start].
  int lengthOf(DateTime start) => dayCount(start, endOf(start));

  /// The day that decides which timeframe a period belongs to — a week's
  /// fourth day, as ISO numbers weeks — so a period straddling two months or
  /// two years sits in exactly one (P).
  DateTime middleOf(DateTime start) => DateTime.utc(
    start.year,
    start.month,
    start.day + (lengthOf(start) - 1) ~/ 2,
  );

  /// Whether the period starting [start] holds [day].
  bool holds(DateTime start, DateTime day) =>
      !day.isBefore(start) && !day.isAfter(endOf(start));

  /// The starts of the periods holding [first] through [last], oldest
  /// first; empty when [last] is before [first].
  List<DateTime> periodsBetween(DateTime first, DateTime last) {
    final starts = <DateTime>[];
    for (
      var start = startOf(first);
      !start.isAfter(last);
      start = next(start)
    ) {
      starts.add(start);
    }
    return starts;
  }

  /// Whether the period starting [start] is left out (N): it holds one of
  /// [excused]. Holding rather than equality, so a changed week start
  /// strands no stored day.
  bool isExcused(DateTime start, Set<DateTime> excused) {
    if (excused.isEmpty) return false;
    final end = endOf(start);
    return excused.any((day) => !day.isBefore(start) && !day.isAfter(end));
  }

  /// The starts of the periods [excused] leaves out — [isExcused] for every
  /// period at once, so a history judging hundreds of periods reads the
  /// stored days once rather than once per period.
  Set<DateTime> excusedStartsOf(Set<DateTime> excused) => {
    for (final day in excused) startOf(day),
  };

  /// The first period [check] judges (M): where its start puts it, never
  /// before the period holding [historyFloor] of [today].
  ///
  /// `firstEvent` reads the earliest start day among [events] of mine that
  /// any rule's categories admit — the stored id, as the report's allowlist
  /// reads it; every category for a rule that names none — with no filter
  /// applied, and falls back to the period holding `createdAt` when none is
  /// admitted. A partner's event never starts a check of mine.
  DateTime firstPeriodOf(
    CalendarCheck check, {
    required List<CalendarEvent> events,
    required DateTime today,
  }) {
    final DateTime day = switch (check.start) {
      CheckStart.firstEvent =>
        _earliestAdmitted(check, events) ?? _localDay(check.createdAt),
      CheckStart.created => _localDay(check.createdAt),
      CheckStart.date => check.startDay ?? _localDay(check.createdAt),
    };
    final first = startOf(day);
    final floor = startOf(historyFloor(today));
    return first.isBefore(floor) ? floor : first;
  }

  static DateTime? _earliestAdmitted(
    CalendarCheck check,
    List<CalendarEvent> events,
  ) {
    DateTime? earliest;
    for (final event in events) {
      if (event.fromPartner) continue;
      final day = event.startDateUtc;
      if (earliest != null && !day.isBefore(earliest)) continue;
      if (check.rules.any(
        (r) => CategoryAllowlist.admits(event, r.categoryIds),
      )) {
        earliest = day;
      }
    }
    return earliest;
  }

  /// The calendar day the moment [at] fell on where it was made, date-only
  /// UTC — a time zone read, never the clock.
  static DateTime _localDay(DateTime at) {
    final local = at.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// The oldest day a check judges: [today] less `CheckMetrics.historyYears`
  /// years (a 29 February lands on 1 March).
  static DateTime historyFloor(DateTime today) => DateTime.utc(
    today.year - CheckMetrics.historyYears,
    today.month,
    today.day,
  );

  /// The days from [start] through [end], both included.
  static int dayCount(DateTime start, DateTime end) =>
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;

  /// Whether a period of [period] is shorter than one of [other].
  static bool isShorter(TargetPeriod period, TargetPeriod other) =>
      _rank(period) < _rank(other);

  /// By length, not by the enum's index: `TargetPeriod` is stored and only
  /// appended to, so a later value need not be a longer one — and a new
  /// value fails this switch until it is placed.
  static int _rank(TargetPeriod period) => switch (period) {
    TargetPeriod.day => 0,
    TargetPeriod.week => 1,
    TargetPeriod.month => 2,
    TargetPeriod.year => 3,
  };
}

/// What the Checks page shows at once (P): the calendar's own week, month or
/// year.
enum CheckScale {
  week(TargetPeriod.week),
  month(TargetPeriod.month),
  year(TargetPeriod.year);

  /// The period this scale's timeframe is.
  final TargetPeriod period;

  const CheckScale(this.period);
}

/// How a check's row draws a timeframe on the Checks page (the pages spec
/// §2.4): the meter of the one period it holds (form 1), a strip of marks,
/// one per period (form 2), or twelve month shares (form 3).
enum CheckRowForm { onePeriod, marks, monthShares }

/// One week, month or year of the Checks page: inclusive, date-only UTC.
final class CheckTimeframe extends Equatable {
  final CheckScale scale;
  final DateTime start;
  final DateTime end;

  const CheckTimeframe._(this.scale, this.start, this.end);

  /// The timeframe of [scale] holding [day], weeks on [weekStart]
  /// (`DateTime.monday..sunday`).
  factory CheckTimeframe.holding(
    CheckScale scale,
    DateTime day, {
    required int weekStart,
  }) {
    final periods = CalendarCheckPeriods(scale.period, weekStart: weekStart);
    final start = periods.startOf(day);
    return CheckTimeframe._(scale, start, periods.endOf(start));
  }

  /// The timeframe [by] steps away: a week moves by seven days, whatever the
  /// week start, so stepping needs none.
  CheckTimeframe stepped(int by) {
    final periods = _periods;
    var start = this.start;
    for (var i = 0; i < by.abs(); i++) {
      start = by > 0 ? periods.next(start) : periods.previous(start);
    }
    return CheckTimeframe._(scale, start, periods.endOf(start));
  }

  /// The week start only places a week; stepping and ends never read it.
  CalendarCheckPeriods get _periods =>
      CalendarCheckPeriods(scale.period, weekStart: start.weekday);

  DateRange get span => (start: start, end: end);

  bool holds(DateTime day) => !day.isBefore(start) && !day.isAfter(end);

  /// Whether this is the running timeframe — the last the page steps to.
  bool holdsToday(DateTime today) => holds(today);

  /// Whether a step back is still inside `CheckMetrics.historyYears`.
  bool canStepBack(DateTime today) =>
      start.isAfter(CalendarCheckPeriods.historyFloor(today));

  /// The starts of the periods of [periods] this timeframe lists, oldest
  /// first (P, AS): the same scale the one period; a longer one the period
  /// holding `min(end, today)` while this timeframe holds [today], else the
  /// one holding [end]; a shorter one by its middle day — except the running
  /// period, the one holding [today], which is listed here exactly when
  /// this timeframe holds [today], wherever its middle day lies. So on 30
  /// December the week to 3 January is the year's last, not the next one's
  /// first, and it moves to its middle day's timeframe once it closes.
  List<DateTime> periodsIn(
    CalendarCheckPeriods periods, {
    required DateTime today,
  }) {
    if (periods.period == scale.period) return [periods.startOf(start)];
    if (!CalendarCheckPeriods.isShorter(periods.period, scale.period)) {
      return [periods.startOf(holds(today) ? today : end)];
    }
    final running = periods.startOf(today);
    final holdsToday = holds(today);
    return [
      for (final s in periods.periodsBetween(start, end))
        if (s == running ? holdsToday : holds(periods.middleOf(s))) s,
    ];
  }

  /// The slot a period of [periods] starting [periodStart] takes in this
  /// timeframe's strip (the pages spec §2.4): a week of days by the day's
  /// place from the week start, a month of days by the day of the month
  /// less one, a month or a year of months by the month less one; the one
  /// period of an equal or longer check is slot 0.
  ///
  /// A month or a year of weeks is the week's index among those
  /// [periodsIn] lists as of [today], left-aligned (AS): a running week
  /// whose middle day is in the month before takes slot 0 and pushes the
  /// month's own weeks one along. −1 for a week this timeframe does not
  /// list.
  int slotOf(
    CalendarCheckPeriods periods,
    DateTime periodStart, {
    required DateTime today,
  }) => slotsFor(periods, [periodStart], today: today).single;

  /// [slotOf] for each of [periodStarts], in their order, from one listing:
  /// a row's marks ask once rather than list the timeframe's weeks per mark.
  List<int> slotsFor(
    CalendarCheckPeriods periods,
    Iterable<DateTime> periodStarts, {
    required DateTime today,
  }) {
    if (!CalendarCheckPeriods.isShorter(periods.period, scale.period)) {
      return [for (final _ in periodStarts) 0];
    }
    List<DateTime>? listed;
    return [
      for (final periodStart in periodStarts)
        switch ((periods.period, scale)) {
          (TargetPeriod.day, CheckScale.month) => periodStart.day - 1,
          (TargetPeriod.day, _) =>
            CalendarCheckPeriods.dayCount(start, periodStart) - 1,
          (TargetPeriod.week, _) => (listed ??= periodsIn(
            periods,
            today: today,
          )).indexOf(periodStart),
          (TargetPeriod.month, _) => periodStart.month - 1,
          _ => 0,
        },
    ];
  }

  /// The slots a strip of [period] has on [scale] (fixed so a step never
  /// moves a mark): on the Checks page's rows (§2.4) a week of days, a month
  /// of days, a month of weeks and a year of months; a year of weeks only on
  /// a check's own page (§3.4), where a weekly check's year is a strip —
  /// the Checks page draws that row as month shares ([formOf]). Null where
  /// no strip of periods is drawn: one period (form 1), or a year of days,
  /// drawn as month shares on both surfaces.
  static int? slotsOf(TargetPeriod period, CheckScale scale) =>
      switch ((period, scale)) {
        (TargetPeriod.day, CheckScale.week) => CheckMetrics.weekDaySlots,
        (TargetPeriod.day, CheckScale.month) => CheckMetrics.monthDaySlots,
        (TargetPeriod.week, CheckScale.month) => CheckMetrics.monthWeekSlots,
        (TargetPeriod.week, CheckScale.year) => CheckMetrics.yearWeekSlots,
        (TargetPeriod.month, CheckScale.year) => DateTime.monthsPerYear,
        _ => null,
      };

  /// The form a check of [period] takes in a list row on [scale] (§2.4's
  /// table "Which form, per group and scale"): one period when the scale is
  /// no longer than the check's period; month shares for a daily or a
  /// weekly check on the year; marks otherwise.
  static CheckRowForm formOf(TargetPeriod period, CheckScale scale) {
    if (!CalendarCheckPeriods.isShorter(period, scale.period)) {
      return CheckRowForm.onePeriod;
    }
    if (scale == CheckScale.year &&
        CalendarCheckPeriods.isShorter(period, TargetPeriod.month)) {
      return CheckRowForm.monthShares;
    }
    return CheckRowForm.marks;
  }

  @override
  List<Object?> get props => [scale, start, end];
}
