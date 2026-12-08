import 'package:equatable/equatable.dart';

import '../constants/alert_constants.dart';
import '../constants/calendar_check_metrics.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import 'alert_planner.dart';
import 'calendar_check_periods.dart';

/// Which of a check's two notices (U) an entry is.
enum CheckNoticeKind {
  /// The period's verdict, on its last day or the day after.
  result,

  /// So many days before the period's end, while something is still to do.
  reminder,
}

/// One notice of one check, for one period, at one instant — the unit the
/// scheduler arms beside the digests' [PlannedEntry]s, and on their path
/// (`docs/calendar-checks-roadmap.md` §4.11).
///
/// [fireAt] is a **local** wall-clock instant; [periodStart] and [periodEnd]
/// are **date-only UTC** and inclusive, the engine's own days.
class PlannedCheckNotice extends Equatable implements PlannedEntry {
  final CalendarCheck check;
  final CheckNoticeKind notice;
  final DateTime periodStart;
  final DateTime periodEnd;

  @override
  final DateTime fireAt;

  const PlannedCheckNotice({
    required this.check,
    required this.notice,
    required this.periodStart,
    required this.periodEnd,
    required this.fireAt,
  });

  /// One id per check and notice: the result and the reminder of one period
  /// share its day and the digest kind, and differ here.
  @override
  String get alertId => '${check.id}#${notice.name}';

  /// A check's notice belongs to no event.
  @override
  String get eventId => '';

  /// The period's first day: one entry per period and notice, so a re-planned
  /// period lands on its own registration.
  @override
  DateTime get day => periodStart;

  /// Armed as a digest is — its channel, its gateway body, its stray rule —
  /// so nothing new is scheduled natively.
  @override
  AlertKind get kind => AlertKind.digest;

  @override
  AlertRegistrationSource get source => AlertRegistrationSource.check;

  /// The day the notice is judged and worded as of, date-only UTC: a result
  /// the day after its period, whenever it fires — the calendar as it
  /// stands, closed (the report digests' D45), so an unmarked session of the
  /// last day is counted as that day's default decides; a reminder its fire
  /// day, what the row will say then.
  DateTime get judgedAsOf => switch (notice) {
    CheckNoticeKind.result => DateTime.utc(
      periodEnd.year,
      periodEnd.month,
      periodEnd.day + 1,
    ),
    CheckNoticeKind.reminder => DateTime.utc(
      fireAt.year,
      fireAt.month,
      fireAt.day,
    ),
  };

  @override
  List<Object?> get props => [check.id, notice, periodStart, periodEnd, fireAt];
}

/// Turns calendar checks into the notices the OS should hold. **Pure**: no
/// clock, no facade, no service — `now` and the week start come in, as for
/// the digests' planner.
///
/// It plans and never judges: a notice with nothing to say — a reminder with
/// nothing left to do, a result for a period left out — is dropped by the
/// pass that judges it.
abstract final class CalendarCheckNoticePlanner {
  /// Of [checks] that are readable, enabled and notifying, the first
  /// [CheckMetrics.maxNotifying] in list order (the display order the facade
  /// hands out); per notice that is on, its next [CheckMetrics.noticeFiresAhead]
  /// instants strictly after [now], one per period, soonest first. Periods
  /// are cut as the engine cuts them, weeks on [weekStart].
  static List<PlannedCheckNotice> plan({
    required List<CalendarCheck> checks,
    required DateTime now,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
  }) {
    final notifying = [
      for (final check in checks)
        if (check.isReadable && check.enabled && check.notifies) check,
    ];
    final planned = <PlannedCheckNotice>[];
    for (final check in notifying.take(CheckMetrics.maxNotifying)) {
      final periods = CalendarCheckPeriods(
        check.period,
        weekStart: weekStart.weekday,
      );
      for (final notice in CheckNoticeKind.values) {
        final settings = switch (notice) {
          CheckNoticeKind.result => check.result,
          CheckNoticeKind.reminder => check.reminder,
        };
        if (!settings.on) continue;
        planned.addAll(
          _fires(
            check,
            notice,
            settings,
            periods,
            now,
          ).take(CheckMetrics.noticeFiresAhead),
        );
      }
    }
    // Spelled out for [AlertPlanner.plan]'s reason: two notices at one
    // instant must come out in one order every pass.
    planned.sort((a, b) {
      final byInstant = a.fireAt.compareTo(b.fireAt);
      if (byInstant != 0) return byInstant;
      return a.alertId.compareTo(b.alertId);
    });
    return planned;
  }

  /// Every fire of [check]'s [notice] strictly after [now], one per period,
  /// soonest first. Lazy and endless; it starts a period back, since a
  /// result on the day after lands in the period holding today. Each
  /// period's instant is later than the one before, so taking `n` walks at
  /// most `n + 2` periods.
  ///
  /// The instant is the wall-clock constructor on the fire day, never a
  /// `Duration` added to local midnight — an hour off on a DST day.
  static Iterable<PlannedCheckNotice> _fires(
    CalendarCheck check,
    CheckNoticeKind notice,
    CheckNotice settings,
    CalendarCheckPeriods periods,
    DateTime now,
  ) sync* {
    final today = DateTime.utc(now.year, now.month, now.day);
    // Read clamped to the ranges [CheckNotice] asserts, as the digests'
    // planner reads a digest: a release build carries no asserts.
    final minute = settings.minute.clamp(0, CheckNotice.lastMinute);
    for (
      var start = periods.previous(periods.startOf(today));
      ;
      start = periods.next(start)
    ) {
      final end = periods.endOf(start);
      final day = switch (notice) {
        CheckNoticeKind.result => DateTime.utc(
          end.year,
          end.month,
          end.day + settings.offset.clamp(0, CheckNotice.maxResultOffset),
        ),
        CheckNoticeKind.reminder => _reminderDay(
          start,
          end,
          settings.offset.clamp(0, CheckNotice.maxReminderOffset(check.period)),
        ),
      };
      final at = DateTime(day.year, day.month, day.day, 0, minute);
      if (!at.isAfter(now)) continue;
      yield PlannedCheckNotice(
        check: check,
        notice: notice,
        periodStart: start,
        periodEnd: end,
        fireAt: at,
      );
    }
  }

  /// [offset] days before [end], never before [start]: a month's offset is
  /// its longest month's, so a shorter one is fitted to its first day.
  static DateTime _reminderDay(DateTime start, DateTime end, int offset) {
    final day = DateTime.utc(end.year, end.month, end.day - offset);
    return day.isBefore(start) ? start : day;
  }
}
