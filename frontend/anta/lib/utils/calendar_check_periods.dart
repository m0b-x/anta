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
      period.index < other.index;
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
  /// first (P): a shorter period by its middle day, the same scale the one
  /// period, a longer one the period holding `min(end, today)` while this
  /// timeframe holds [today], else the one holding [end].
  List<DateTime> periodsIn(
    CalendarCheckPeriods periods, {
    required DateTime today,
  }) {
    if (periods.period == scale.period) return [periods.startOf(start)];
    if (!CalendarCheckPeriods.isShorter(periods.period, scale.period)) {
      return [periods.startOf(holds(today) ? today : end)];
    }
    return [
      for (final s in periods.periodsBetween(start, end))
        if (holds(periods.middleOf(s))) s,
    ];
  }

  /// The slot a period of [periods] starting [periodStart] takes in this
  /// timeframe's strip (the pages spec §2.4): a week of days by the day's
  /// place from the week start, a month of days by the day of the month
  /// less one, a month or a year of weeks by the week's index among this
  /// timeframe's weeks, a year of months by the month less one; the one
  /// period of an equal or longer check is slot 0.
  int slotOf(CalendarCheckPeriods periods, DateTime periodStart) {
    if (!CalendarCheckPeriods.isShorter(periods.period, scale.period)) return 0;
    return switch ((periods.period, scale)) {
      (TargetPeriod.day, CheckScale.month) => periodStart.day - 1,
      (TargetPeriod.day, _) =>
        CalendarCheckPeriods.dayCount(start, periodStart) - 1,
      (TargetPeriod.week, _) =>
        (CalendarCheckPeriods.dayCount(_firstWeekOf(periods), periodStart) -
                1) ~/
            DateTime.daysPerWeek,
      (TargetPeriod.month, _) => periodStart.month - 1,
      _ => 0,
    };
  }

  DateTime _firstWeekOf(CalendarCheckPeriods periods) {
    final first = periods.startOf(start);
    return holds(periods.middleOf(first)) ? first : periods.next(first);
  }

  /// The slots a strip of [period] has on [scale] (§2.4, fixed so a step
  /// never moves a mark): 7 days of a week, 31 of a month, 5 weeks of a
  /// month, 53 of a year, 12 months of a year; null where the row is one
  /// period (form 1) or a year of days, drawn as month shares (form 3).
  static int? slotsOf(TargetPeriod period, CheckScale scale) =>
      switch ((period, scale)) {
        (TargetPeriod.day, CheckScale.week) => DateTime.daysPerWeek,
        (TargetPeriod.day, CheckScale.month) => 31,
        (TargetPeriod.week, CheckScale.month) => 5,
        (TargetPeriod.week, CheckScale.year) => 53,
        (TargetPeriod.month, CheckScale.year) => 12,
        _ => null,
      };

  @override
  List<Object?> get props => [scale, start, end];
}
