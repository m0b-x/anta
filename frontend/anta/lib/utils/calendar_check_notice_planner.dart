import 'package:equatable/equatable.dart';

import '../constants/alert_constants.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import 'alert_planner.dart';
import 'calendar_check_periods.dart';

/// Which of a check's two notices (U) an entry is.
enum CheckNoticeKind {
  /// What the period comes to, on its last day or the day after: the verdict
  /// once it is certain, the running words until then
  /// ([PlannedCheckNotice.judgedAsOf]).
  result,

  /// So many days before the period's end, while something is still to do.
  ///
  /// Never at its result's instant for the same period: a result on the
  /// last day says the running words itself, so the two would be one
  /// notification twice (DW). The result is the one kept, because it still
  /// speaks once the period is decided.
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

  /// The day the notice is judged and worded as of, date-only UTC: the day
  /// it fires, for both notices — what the check's row says that day. A
  /// result on its period's last day so gives the verdict once it is
  /// certain (L) and the running words until then ("3 of 5 · 2 more
  /// today"); the day after, the closed verdict.
  ///
  /// Not taken: a result closed whenever it fires, as a report digest is
  /// (D45) — a report sums up, a check has an early verdict to give, and
  /// "Missed" before the day is over is false; and a result that says
  /// nothing until decided, which is silence on the day the user asked to
  /// hear.
  DateTime get judgedAsOf =>
      DateTime.utc(fireAt.year, fireAt.month, fireAt.day);

  @override
  List<Object?> get props => [check.id, notice, periodStart, periodEnd, fireAt];
}

/// Where one check stands against the [CheckMetrics.maxNotifying] places
/// (DX). [full]: that many *other* checks count, wherever they stand.
/// [waits]: that many others that count stand before it in list order.
typedef CheckNotifyingPlace = ({bool full, bool waits});

/// The one rule the notifying places are taken by — the planner's, the
/// facade's and the notice sheet's, so what the sheet refuses and what the
/// planner arms cannot drift apart (DX).
abstract final class CheckNotifyingRule {
  /// Readable, enabled and able to send: a result on, or a reminder on with
  /// an "at least" rule (EC). A paused check is not counted: ten that
  /// "notify" would not be true, and a resume past ten is left to the
  /// planner's cap and the sheet's "waits".
  ///
  /// Not [CalendarCheck.notifies], the stored switch: a reminder under
  /// "at most" rules alone has nothing ever to remind of, and counted it
  /// would hold a place, send nothing and keep an eleventh check silent.
  ///
  /// With [today], a check with an end counts only through the day after
  /// [lastDayOf] (EW): its last result may still fire then, and from the
  /// second day after it has nothing left to send. Without it the answer
  /// reads no day, as the facade's `anyNotifying` asks it.
  static bool counts(
    CalendarCheck check, {
    DateTime? today,
    int weekStart = DateTime.monday,
  }) =>
      check.isReadable &&
      check.enabled &&
      (check.result.on ||
          (check.reminder.on &&
              check.rules.any(
                (rule) => rule.comparison == CheckComparison.atLeast,
              ))) &&
      (today == null || !freedOn(check, today: today, weekStart: weekStart));

  /// The last day of [check]'s last period, weeks on [weekStart]; null
  /// without an end. Read without the events: it is the service's `until`
  /// for every check but one whose last day is before its first period
  /// (FH), which has no period to notify of and holds its place at most
  /// one period longer.
  static DateTime? lastDayOf(CalendarCheck check, {required int weekStart}) {
    final periods = CalendarCheckPeriods.of(check, weekStart: weekStart);
    final last = periods.lastPeriodOf(check);
    return last == null ? null : periods.endOf(last);
  }

  /// Whether [check] has nothing left to send on [today] (EW): from the
  /// second day after [lastDayOf], since a result set for "the day after"
  /// still arrives on the first. False without an end. Read by [counts]
  /// for the places, and by the editor for its notice sheet's "the check
  /// has ended", so the sheet never says nothing is sent on a morning a
  /// result still comes.
  static bool freedOn(
    CalendarCheck check, {
    required DateTime today,
    required int weekStart,
  }) {
    if (check.endDay == null) return false;
    final last = lastDayOf(check, weekStart: weekStart)!;
    return today.isAfter(DateTime.utc(last.year, last.month, last.day + 1));
  }

  /// The checks of [checks] that hold a place: the first
  /// [CheckMetrics.maxNotifying] that count, in list order (the display
  /// order the facade hands out), never by sort order; [today] and
  /// [weekStart] as [counts] reads them.
  static Iterable<CalendarCheck> taken(
    List<CalendarCheck> checks, {
    DateTime? today,
    int weekStart = DateTime.monday,
  }) => checks
      .where((check) => counts(check, today: today, weekStart: weekStart))
      .take(CheckMetrics.maxNotifying);

  /// Where the check with [id] stands among [checks]. A check not in the
  /// list — a new one, a copy — stands after every one, so for it
  /// [CheckNotifyingPlace.full] and [CheckNotifyingPlace.waits] agree;
  /// [today] and [weekStart] as [counts] reads them.
  static CheckNotifyingPlace placeOf(
    String id,
    List<CalendarCheck> checks, {
    DateTime? today,
    int weekStart = DateTime.monday,
  }) {
    var others = 0;
    var before = 0;
    var passed = false;
    for (final check in checks) {
      if (check.id == id) {
        passed = true;
        continue;
      }
      if (!counts(check, today: today, weekStart: weekStart)) continue;
      others++;
      if (!passed) before++;
    }
    return (
      full: others >= CheckMetrics.maxNotifying,
      waits: before >= CheckMetrics.maxNotifying,
    );
  }
}

/// Turns calendar checks into the notices the OS should hold. **Pure**: no
/// clock, no facade, no service — `now` and the week start come in, as for
/// the digests' planner.
///
/// It plans and never judges: a notice with nothing to say — a reminder with
/// nothing left to do, a result for a period left out — is dropped by the
/// pass that judges it. What it leaves out itself reads no figure: a
/// reminder at its result's instant for the same period, which would say
/// what the result says ([CheckNoticeKind.reminder]).
abstract final class CalendarCheckNoticePlanner {
  /// Of [checks], those that hold a place ([CheckNotifyingRule.taken]); per
  /// notice that is on, its next [CheckMetrics.noticeFiresAhead]
  /// instants strictly after [now], one per period, soonest first — a
  /// reminder's without those its result holds. Periods
  /// are cut as the engine cuts them, weeks on [weekStart].
  static List<PlannedCheckNotice> plan({
    required List<CalendarCheck> checks,
    required DateTime now,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
  }) {
    final planned = <PlannedCheckNotice>[];
    final today = DateTime.utc(now.year, now.month, now.day);
    for (final check in CheckNotifyingRule.taken(
      checks,
      today: today,
      weekStart: weekStart.weekday,
    )) {
      final periods = CalendarCheckPeriods.of(
        check,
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

  /// Whether [reminder] falls at [result]'s instant in every period of
  /// [period]'s kind, so that [plan] never plans it (DW): both on, the
  /// result on the last day, the reminder zero days before the end under
  /// the shape's ceiling (FF), one time of day. The notice sheet's
  /// read-back reads it rather than promise a reminder (DY). A result on
  /// the day after never shadows: a daily check's next-day result and its
  /// same-day reminder speak of two periods.
  static bool reminderShadowed({
    required CheckNotice result,
    required CheckNotice reminder,
    required PeriodShape period,
  }) =>
      result.on &&
      reminder.on &&
      result.offset.clamp(0, CheckNotice.maxResultOffset) == 0 &&
      reminder.offset.clamp(0, CheckNotice.maxReminderOffset(period)) == 0 &&
      _minuteOf(result) == _minuteOf(reminder);

  /// Every fire of [check]'s [notice] strictly after [now], one per period,
  /// soonest first. Lazy and endless; it starts a period back, since a
  /// result on the day after lands in the period holding today. Each
  /// period's instant is later than the one before, so taking `n` walks at
  /// most `n + 2` periods — one more where a DST gap folds a reminder into
  /// its result.
  ///
  /// A reminder at its result's instant for the same period is left out
  /// here, before the plan takes `n`, so the fires ahead are still the next
  /// ones it really has.
  ///
  /// It ends after the check's last period (EW). A one-time check's walk is
  /// its one period: the day before it is no period's start.
  static Iterable<PlannedCheckNotice> _fires(
    CalendarCheck check,
    CheckNoticeKind notice,
    CheckNotice settings,
    CalendarCheckPeriods periods,
    DateTime now,
  ) sync* {
    final today = DateTime.utc(now.year, now.month, now.day);
    final shadowed = notice == CheckNoticeKind.reminder && check.result.on;
    final last = periods.lastPeriodOf(check);
    for (
      var start = check.once
          ? periods.startOf(today)
          : periods.previous(periods.startOf(today));
      last == null || !start.isAfter(last);
      start = periods.next(start)
    ) {
      final end = periods.endOf(start);
      final at = _instant(check, notice, settings, end);
      if (!at.isAfter(now)) continue;
      final result = shadowed
          ? _instant(check, CheckNoticeKind.result, check.result, end)
          : null;
      if (at == result) {
        // At one time of day one instant is one day, and the two share a
        // day in every period or in none — the result's last day is the
        // reminder's at offset 0 — so the reminder has no instant of its
        // own left. At two times only a DST gap folds them into one.
        if (_minuteOf(settings) == _minuteOf(check.result)) return;
        continue;
      }
      yield PlannedCheckNotice(
        check: check,
        notice: notice,
        periodStart: start,
        periodEnd: end,
        fireAt: at,
      );
    }
  }

  /// When [check]'s [notice] fires for the period that ends on [end].
  ///
  /// The wall-clock constructor on the fire day, never a `Duration` added to
  /// local midnight — an hour off on a DST day. A time a DST gap removes is
  /// built the same way for both notices, so their instants compare equal.
  static DateTime _instant(
    CalendarCheck check,
    CheckNoticeKind notice,
    CheckNotice settings,
    DateTime end,
  ) {
    final day = switch (notice) {
      CheckNoticeKind.result => DateTime.utc(
        end.year,
        end.month,
        end.day + settings.offset.clamp(0, CheckNotice.maxResultOffset),
      ),
      CheckNoticeKind.reminder => _reminderDay(
        end,
        settings.offset.clamp(0, CheckNotice.maxReminderOffset(check.shape)),
      ),
    };
    return DateTime(day.year, day.month, day.day, 0, _minuteOf(settings));
  }

  /// Read clamped to the ranges [CheckNotice] asserts, as the digests'
  /// planner reads a digest: a release build carries no asserts.
  static int _minuteOf(CheckNotice settings) =>
      settings.minute.clamp(0, CheckNotice.lastMinute);

  /// [offset] days before [end], with no fit to the period's first day: the
  /// offset comes clamped under [CheckNotice.maxReminderOffset], the kind's
  /// shortest period less one (AH), so the day is inside the period in every
  /// month, February and a week across New Year included.
  static DateTime _reminderDay(DateTime end, int offset) =>
      DateTime.utc(end.year, end.month, end.day - offset);
}
