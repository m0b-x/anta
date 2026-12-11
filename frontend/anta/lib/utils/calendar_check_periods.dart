import 'package:equatable/equatable.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../models/calendar_check.dart';
import '../models/calendar_event.dart';
import '../models/date_range.dart';
import 'category_allowlist.dart';

/// The calendar periods a check is judged over (`docs/calendar-checks-roadmap.md`
/// §4.3, §11.3.2): a [TargetPeriod] laid on the calendar's week start — the
/// calendar layout this constructor builds — or, through [of], blocks of
/// several whole units counted from a day, or one timeframe judged once.
///
/// Pure, over date-only UTC days built with calendar constructors — a
/// midnight `add` is an hour off on a DST day. A period is named by its first
/// day; every method takes and returns such days.
final class CalendarCheckPeriods {
  /// The unit; with the calendar layout, the whole period.
  final TargetPeriod period;

  /// `DateTime.monday..sunday`, `CalendarWeekStart.weekday`.
  final int weekStart;

  const CalendarCheckPeriods(this.period, {required this.weekStart});

  /// The layout [check] is judged over: the calendar one for a calendar
  /// shape, answering exactly what the constructor does; blocks of
  /// `every` units counted from `startDay`, else from the local day of
  /// `createdAt` (EU, FH); or a one-time check's one period.
  factory CalendarCheckPeriods.of(
    CalendarCheck check, {
    required int weekStart,
  }) {
    if (check.once) return _OncePeriods(check, weekStart: weekStart);
    if (check.every > 1) {
      return _BlockPeriods(
        check.period,
        weekStart: weekStart,
        every: check.every,
        anchor: check.startDay ?? _localDay(check.createdAt),
      );
    }
    return CalendarCheckPeriods(check.period, weekStart: weekStart);
  }

  /// The kind these periods are of: [period] itself for the calendar
  /// layout, so it compares and switches as a unit, else the check's
  /// `CheckShape`.
  PeriodShape get shape => period;

  /// Whether some period holds [day]: every day for a repeating layout, the
  /// timeframe's days for a one-time one. [startOf] of a day no period
  /// holds names no period, so a caller asks this first.
  bool covers(DateTime day) => true;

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

  /// The last period [check] judges (EW): the one holding its `endDay`,
  /// judged whole; null for a check without an end.
  DateTime? lastPeriodOf(CalendarCheck check) {
    final end = check.endDay;
    return end == null ? null : startOf(end);
  }

  /// The last day [check] is judged through, null without an end: the last
  /// day of [lastPeriodOf], or `endDay` itself when that period is before
  /// [first] — what [firstPeriodOf] answered — and the check has no period
  /// at all (FH). A check has ended on any day after it.
  DateTime? untilOf(CalendarCheck check, {required DateTime first}) {
    final last = lastPeriodOf(check);
    if (last == null) return null;
    return last.isBefore(first) ? check.endDay : endOf(last);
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

  /// Whether every period of [shape] is shorter than any of [other]: by
  /// length in days, never by the enum's index — `TargetPeriod` is stored
  /// and only appended to, so a later value need not be a longer one. For
  /// the four units it orders day, week, month, year.
  static bool isShorter(PeriodShape shape, PeriodShape other) =>
      shape.mostDays < other.leastDays;
}

/// Blocks of [every] whole calendar units (ET): block 0 starts on the first
/// day of the unit holding the anchor day, and blocks run both ways from
/// it, so every day is in exactly one.
final class _BlockPeriods extends CalendarCheckPeriods {
  final int every;

  /// The first day of the unit holding the anchor day.
  final DateTime _origin;

  _BlockPeriods(
    super.period, {
    required super.weekStart,
    required this.every,
    required DateTime anchor,
  }) : _origin = CalendarCheckPeriods(
         period,
         weekStart: weekStart,
       ).startOf(anchor);

  @override
  PeriodShape get shape => CheckShape(unit: period, every: every);

  @override
  DateTime startOf(DateTime day) {
    final units = _unitsFromOrigin(super.startOf(day));
    // `%` is never negative for a positive divisor: a floor for days before
    // the anchor.
    return super._step(_origin, units - units % every);
  }

  @override
  DateTime endOf(DateTime start) {
    final after = super._step(start, every);
    return DateTime.utc(after.year, after.month, after.day - 1);
  }

  @override
  DateTime _step(DateTime start, int by) => super._step(start, by * every);

  /// Whole units from [_origin] to [unitStart], a unit's first day.
  int _unitsFromOrigin(DateTime unitStart) => switch (period) {
    TargetPeriod.day => CalendarCheckPeriods.dayCount(_origin, unitStart) - 1,
    TargetPeriod.week =>
      (CalendarCheckPeriods.dayCount(_origin, unitStart) - 1) ~/
          DateTime.daysPerWeek,
    TargetPeriod.month =>
      (unitStart.year - _origin.year) * DateTime.monthsPerYear +
          unitStart.month -
          _origin.month,
    TargetPeriod.year => unitStart.year - _origin.year,
  };
}

/// A one-time check's one period, from its first day through its last
/// (EV). A day outside it is in no period: [startOf] still names the one
/// period, [covers] says whether it holds the day.
final class _OncePeriods extends CalendarCheckPeriods {
  @override
  final PeriodShape shape;

  final DateTime _first;
  final DateTime _last;

  _OncePeriods._(
    super.period, {
    required super.weekStart,
    required this.shape,
    required DateTime first,
    required DateTime last,
  }) : _first = first,
       _last = last;

  /// Only an in-memory draft lacks a day or ends before it begins — the
  /// codec refuses such a payload — and it reads as the one day it has, as
  /// `CalendarCheck.shape` reads it.
  factory _OncePeriods(CalendarCheck check, {required int weekStart}) {
    final first =
        check.startDay ?? CalendarCheckPeriods._localDay(check.createdAt);
    final end = check.endDay;
    return _OncePeriods._(
      check.period,
      weekStart: weekStart,
      shape: check.shape,
      first: first,
      last: end == null || end.isBefore(first) ? first : end,
    );
  }

  @override
  bool covers(DateTime day) => !day.isBefore(_first) && !day.isAfter(_last);

  /// The one period's first day, whatever [day] is.
  @override
  DateTime startOf(DateTime day) => _first;

  @override
  DateTime endOf(DateTime start) => _last;

  /// Past the timeframe there is no period to step to: the day after its
  /// last day (before its first), then a day at a time, which no period
  /// starts on — so a walk that steps until it passes a day always ends.
  @override
  DateTime _step(DateTime start, int by) {
    final from = by > 0
        ? (start.isBefore(_last) ? _last : start)
        : (start.isAfter(_first) ? _first : start);
    return DateTime.utc(from.year, from.month, from.day + by.sign);
  }

  @override
  List<DateTime> periodsBetween(DateTime first, DateTime last) =>
      !last.isBefore(first) && !last.isBefore(_first) && !first.isAfter(_last)
      ? [_first]
      : const [];

  /// A one-time check reads no left-out day (FI): it has no Count again and
  /// the service refuses to leave its period out, so a stored day — kept
  /// from when the check repeated — would leave the timeframe uncounted for
  /// good. The days stay in the payload and count again once it repeats.
  @override
  bool isExcused(DateTime start, Set<DateTime> excused) => false;

  @override
  Set<DateTime> excusedStartsOf(Set<DateTime> excused) => const {};

  /// The period itself, never cut by the history floor (EV).
  @override
  DateTime firstPeriodOf(
    CalendarCheck check, {
    required List<CalendarEvent> events,
    required DateTime today,
  }) => _first;

  @override
  DateTime? lastPeriodOf(CalendarCheck check) => _first;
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
  ///
  /// A custom length follows the same rules by its length in days (FA),
  /// listing none where no period holds the day it would be named by; a
  /// one-time check lists its period on every timeframe that shares a day
  /// with it, and on no other.
  List<DateTime> periodsIn(
    CalendarCheckPeriods periods, {
    required DateTime today,
  }) {
    final shape = periods.shape;
    if (shape.isOnce) return periods.periodsBetween(start, end);
    if (shape.isCalendar && periods.period == scale.period) {
      return [periods.startOf(start)];
    }
    if (!CalendarCheckPeriods.isShorter(shape, scale.period)) {
      final day = holds(today) ? today : end;
      return periods.covers(day) ? [periods.startOf(day)] : const [];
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
  /// list. A custom length takes the weeks' rule; a one-time check's one
  /// period is slot 0.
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
    final shape = periods.shape;
    if (shape.isOnce || !CalendarCheckPeriods.isShorter(shape, scale.period)) {
      return [for (final _ in periodStarts) 0];
    }
    if (!shape.isCalendar) {
      final listed = periodsIn(periods, today: today);
      return [
        for (final periodStart in periodStarts) listed.indexOf(periodStart),
      ];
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
  ///
  /// A custom length drawn as marks has exactly the most periods a timeframe
  /// of the scale can list (FA), so its marks fill the track. The most comes
  /// with the running period listed out of place (AS): one that ends on the
  /// timeframe's first day, its middle before it, today on that day, then
  /// every period whose middle is by the longest timeframe's last day —
  /// `1 + ⌊(span + L − 2 − m) ÷ L⌋` for periods of L days whose middle is m
  /// days in, over the scale's most days. N months count in months over the
  /// year's twelve, m the month their middle is in at the earliest: their
  /// days vary, but only a middle's month decides where a period is listed.
  /// `calendar_check_slots_sweep_test.dart` holds every such shape to
  /// [periodsIn]. On the year, as for a weekly check, any repeating length
  /// from a week up to a year has them whatever its row's form: a check's
  /// own page draws that year as a strip of its periods. Null for any other
  /// custom or one-time shape.
  static int? slotsOf(PeriodShape shape, CheckScale scale) {
    if (!shape.isCalendar) {
      final strip = scale == CheckScale.year
          ? !shape.isOnce &&
                shape.leastDays >= DateTime.daysPerWeek &&
                CalendarCheckPeriods.isShorter(shape, scale.period)
          : formOf(shape, scale) == CheckRowForm.marks;
      if (!strip) return null;
      final (span, length) = shape.unit == TargetPeriod.month
          ? (DateTime.monthsPerYear, shape.every)
          : (scale.period.mostDays, shape.leastDays);
      final middle = (length - 1) ~/ 2;
      return 1 + (span + length - 2 - middle) ~/ length;
    }
    return switch ((shape.unit, scale)) {
      (TargetPeriod.day, CheckScale.week) => CheckMetrics.weekDaySlots,
      (TargetPeriod.day, CheckScale.month) => CheckMetrics.monthDaySlots,
      (TargetPeriod.week, CheckScale.month) => CheckMetrics.monthWeekSlots,
      (TargetPeriod.week, CheckScale.year) => CheckMetrics.yearWeekSlots,
      (TargetPeriod.month, CheckScale.year) => DateTime.monthsPerYear,
      _ => null,
    };
  }

  /// The form a check of [shape] takes in a list row on [scale] (§2.4's
  /// table "Which form, per group and scale", FA): one period when the
  /// scale is no longer than the check's period, and always for a one-time
  /// check; month shares on the year for a period shorter than a month;
  /// marks otherwise.
  static CheckRowForm formOf(PeriodShape shape, CheckScale scale) {
    if (shape.isOnce || !CalendarCheckPeriods.isShorter(shape, scale.period)) {
      return CheckRowForm.onePeriod;
    }
    if (scale == CheckScale.year &&
        CalendarCheckPeriods.isShorter(shape, TargetPeriod.month)) {
      return CheckRowForm.monthShares;
    }
    return CheckRowForm.marks;
  }

  @override
  List<Object?> get props => [scale, start, end];
}
