import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../constants/analytics_metrics.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/category_profiles.dart';
import '../constants/event_presence.dart';
import '../constants/public_holidays.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../models/calendar_report.dart';
import '../models/category_profile.dart';
import '../models/date_range.dart';
import '../utils/calendar_check_evaluator.dart';
import '../utils/calendar_check_numbers.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/event_agenda.dart';
import '../utils/lru_cache.dart';
import 'calendar_report_service.dart';

/// One ask of [CalendarCheckReportService]: what a `ReportRequest` carries —
/// the calendar's events, today, the week start, the three revisions and the
/// optional readers — and whose categories are mine. The service reads no
/// clock, no settings and no bloc.
///
/// Deliberately not `Equatable`, as `ReportRequest` is not: the memo keys on
/// the events list's identity, never on its values.
final class CheckReportInput {
  /// `CalendarPageLoaded.allEvents`; a partner's are dropped by the sampler.
  final List<CalendarEvent> events;

  /// The day the checks are judged as of, date-only UTC; another day asks
  /// "as of" it (the notice planner's seam).
  final DateTime today;

  final CalendarWeekStart weekStart;
  final int occurrenceRevision;
  final int membershipRevision;
  final int presenceRevision;

  /// `ReportRequest`'s readers, each the facade's when null.
  final bool Function(CalendarEvent event, DateTime dayUtc)? isMissed;
  final Map<DateTime, PresenceStatus> Function(String eventId)? marksFor;
  final Set<DateTime> Function(String eventId)? skipsFor;
  final Map<DateTime, String> Function(String eventId)? descriptionsFor;
  final EffectiveProfile Function(String categoryId)? profileOf;

  /// Whether a stored category id is a known category of mine (Z); null
  /// reads `CalendarCategories.byId` — known and not a partner's.
  final bool Function(String categoryId)? isMyCategory;

  const CheckReportInput({
    required this.events,
    required this.today,
    required this.weekStart,
    this.occurrenceRevision = 0,
    this.membershipRevision = 0,
    this.presenceRevision = 0,
    this.isMissed,
    this.marksFor,
    this.skipsFor,
    this.descriptionsFor,
    this.profileOf,
    this.isMyCategory,
  });
}

/// A streak read from some of a check's history years
/// ([CalendarCheckReportService.streakWithin]): the periods in a row counted
/// so far, and whether that number is final — the streak ended inside the
/// years read, or no older year exists.
final class CheckStreakRead extends Equatable {
  final int streak;
  final bool complete;

  const CheckStreakRead({required this.streak, required this.complete});

  @override
  List<Object?> get props => [streak, complete];
}

/// One read of [CalendarCheckReportService] taken a slice at a time (AZ):
/// a pattern that stays just under its budget is bounded by nothing but its
/// texts, so a surface that read a year of long notes in one call would
/// freeze for seconds. Each [advance] scans new texts only until its `over`
/// answers true; what it scanned is remembered, so the next one gets
/// further, and the answer is kept once a slice read every text.
final class CheckSlicedRead<T> {
  CheckSlicedRead(this._read, {@visibleForTesting int? cacheSize})
    : _cacheSize = cacheSize ?? CheckMetrics.numberCacheSize;

  final T Function() _read;

  /// What the reader remembers: `CheckMetrics.numberCacheSize`, smaller in
  /// a test.
  final int _cacheSize;

  bool _done = false;
  late T _answer;

  bool get done => _done;

  /// The whole answer; read only once [done].
  T get answer {
    if (!_done) throw StateError('the read is not done');
    return _answer;
  }

  /// Reads on under [over]; true once the answer is whole.
  ///
  /// A slice that asked for more readings than the reader remembers is read
  /// again in one piece: by the time a later slice came back to its first
  /// texts their readings would have been pushed out, so asking again would
  /// scan the same texts again and never finish.
  bool advance(bool Function() over) {
    if (_done) return true;
    final slice = CheckNumberReader.slice(over, _read);
    if (slice.complete) {
      _answer = slice.value;
    } else if (slice.reads > _cacheSize) {
      _answer = _read();
    } else {
      return false;
    }
    return _done = true;
  }
}

/// What stored checks mean against the calendar (`docs/calendar-checks-roadmap.md`
/// §4.7): summaries for a timeframe, one period, a history by calendar
/// years, a period's evidence and a number rule's preview.
///
/// A plain class, never a singleton: one per bloc and one per scheduler
/// pass, so its memo dies with its owner and needs no `DatabaseLifecycle`
/// handler. Counting goes through `CalendarReportService.sampling` — the
/// Report's own sampler — so a check's times are the Report's Events.
class CalendarCheckReportService {
  CalendarCheckReportService()
    : _samplings = LruCache(maxSize: CheckMetrics.memoSamplings),
      _years = LruCache(
        maxSize: CheckMetrics.memoPeriods,
        maxWeight: CheckMetrics.memoPeriods,
        weigh: (year) => math.max(1, year.periods.length),
      );

  final LruCache<_SamplingKey, CheckSampleSet> _samplings;

  /// Bounded by the periods it holds, not by its years: a daily check's
  /// year is 366 periods and a yearly one's a single one.
  final LruCache<_YearKey, CheckHistoryYear> _years;

  /// What the last ask's memo entries were made from, today aside.
  _Data? _data;

  /// `CheckNumberReader.spentRevision` as the judged years were made under.
  int _spentSeen = CheckNumberReader.spentRevision;
  int _scanCount = 0;

  /// Range scans so far — the cost seam that proves one scan serves every
  /// check of a call and a memo hit scans nothing.
  int get scanCount => _scanCount;

  /// The scope of [input]. An ask whose data differs from the last ask's —
  /// after any write, every key carries a new events list or revision —
  /// clears both memos first: the old generation's entries could never be
  /// read again and would only hold memory until the LRU pushed them out.
  /// Another today does not clear, so a planner asking "as of" several days
  /// in one pass keeps what each day shares.
  ///
  /// A pattern spent since the last ask, or texts it ran out on dropped from
  /// its count (AW, AY), clears the judged years of the checks that read
  /// through a pattern — a sampling holds no reading, and no other check's
  /// verdict depends on a count. A year judged across the moment its pattern
  /// was spent mixes texts that were read with texts that were refused; and
  /// a year kept from before its texts were dropped would answer without
  /// reading them, which is how they are counted again.
  _Scope _scopeOf(CheckReportInput input) {
    final scope = _Scope.of(input);
    if (scope.data != _data) {
      _samplings.clear();
      _years.clear();
      _data = scope.data;
    }
    final spent = CheckNumberReader.spentRevision;
    if (spent != _spentSeen) {
      _years.removeWhere((key, _) => key.readsPattern);
      _spentSeen = spent;
    }
    return scope;
  }

  /// [read]'s answer with every pattern either read or spent throughout
  /// (AW). A pattern that becomes spent while a read runs stops its check
  /// from then on, so the answer begun before it would still carry that
  /// check's verdicts — the later ones made of texts that were refused, not
  /// read. Asking again answers the check as stopped, and scans no text
  /// twice while the readings the ask needs fit the reader's cache
  /// (`CheckMetrics.numberCacheSize`): each is remembered. Each further ask
  /// takes one more pattern becoming spent, and a database holds no more
  /// patterns than it holds rules.
  ///
  /// An answer around a text a slice left unread (AZ) is returned at once:
  /// it is not whole, the slice says so, and its caller asks again.
  static T _settled<T>(T Function() read) {
    const most = CheckMetrics.maxChecks * CheckMetrics.maxRules;
    for (var asks = 0; ; asks++) {
      final revision = CheckNumberReader.spentRevision;
      final aside = CheckNumberReader.putAside;
      final answer = read();
      if (CheckNumberReader.putAside != aside) return answer;
      if (CheckNumberReader.spentRevision == revision || asks >= most) {
        return answer;
      }
    }
  }

  /// [checks] in [timeframe], in their order. One sampling per distinct span
  /// the checks' listed periods cover, shared by all of them; the streak,
  /// read only on the running timeframe, reads history years back until it
  /// ends. With [streaks] false no history year is read and every summary's
  /// streak is 0 — the page's first frame, before [streak] fills them in.
  List<CheckSummary> summaries(
    List<CalendarCheck> checks,
    CheckTimeframe timeframe,
    CheckReportInput input, {
    bool streaks = true,
  }) => _settled(() {
    final scope = _scopeOf(input);
    final allowlist = _allowlistOf(checks);
    final today = scope.today;
    return [
      for (final check in checks)
        _summaryOf(
          check,
          timeframe,
          input,
          scope,
          allowlist,
          today,
          streaks: streaks,
        ),
    ];
  });

  /// [check] in [timeframe] exactly as [summaries] lists it among [listed]
  /// with `streaks: false`, sampled under the allowlist of [listed]: the
  /// unit the page's bloc reads a slice at a time (AZ), so a slice that
  /// could not finish walks only the check it is on.
  CheckSummary summary(
    CalendarCheck check,
    CheckTimeframe timeframe,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
  }) => _settled(() {
    final scope = _scopeOf(input);
    return _summaryOf(
      check,
      timeframe,
      input,
      scope,
      _allowlistOf(listed),
      scope.today,
      streaks: false,
    );
  });

  /// [check]'s streak exactly as [summaries] carries it on the running
  /// timeframe, sampled under the allowlist of [listed] — the checks the
  /// page lists — so the checks of one page share their history scans. The
  /// uncapped form of [streakWithin]: what its last read answers.
  int streak(
    CalendarCheck check,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
  }) => _settled(() => _streakRead(check, input, listed, null)).streak;

  /// [check]'s streak read from at most [years] history years, newest
  /// first from the year holding today (AT): the page's bloc asks [summary]
  /// of each listed check, then this with one year more per read until the
  /// read is complete — a year judged by an earlier call comes from the
  /// memo, so each call judges one year at most. [years]
  /// below 1 reads as 1; a blocked check answers 0, complete.
  CheckStreakRead streakWithin(
    CalendarCheck check,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
    required int years,
  }) => _settled(() => _streakRead(check, input, listed, math.max(1, years)));

  /// The walk [CalendarCheckEvaluator.streakOf] takes, a year at a time:
  /// a year holding a missed period ends the streak inside it, so no older
  /// year is read; past [cap] years the read stops short of final.
  CheckStreakRead _streakRead(
    CalendarCheck check,
    CheckReportInput input,
    List<CalendarCheck> listed,
    int? cap,
  ) {
    // A one-time check has no streak (FE).
    if (_blockOf(check, input) != null || check.once) {
      return const CheckStreakRead(streak: 0, complete: true);
    }
    final scope = _scopeOf(input);
    final frame = _Frame.of(check, input, scope.today);
    final allowlist = _allowlistOf(listed);
    final excusedStarts = frame.periods.excusedStartsOf(check.excused);
    final newestFirst = <CheckPeriodResult>[];
    final all = _yearsOf(frame, scope.today);
    for (final (i, year) in all.indexed) {
      if (i == cap) {
        return CheckStreakRead(
          streak: CalendarCheckEvaluator.streakOf(newestFirst),
          complete: false,
        );
      }
      final judged = _year(
        check,
        year,
        frame,
        input,
        scope,
        allowlist,
        excusedStarts,
      );
      newestFirst.addAll(judged.periods.reversed);
      if (judged.missed > 0) break;
    }
    return CheckStreakRead(
      streak: CalendarCheckEvaluator.streakOf(newestFirst),
      complete: true,
    );
  }

  CheckSummary _summaryOf(
    CalendarCheck check,
    CheckTimeframe timeframe,
    CheckReportInput input,
    _Scope scope,
    List<String> allowlist,
    DateTime today, {
    required bool streaks,
  }) {
    final block = _blockOf(check, input);
    if (block != null) return CheckSummary(check: check, block: block);
    final frame = _Frame.of(check, input, today);
    final periods = frame.periods;
    final since = frame.since;
    final listed = timeframe.periodsIn(periods, today: today);
    final starts = [
      for (final start in listed)
        if (frame.has(start)) start,
    ];
    final excusedStarts = periods.excusedStartsOf(check.excused);
    final List<CheckPeriodResult> results;
    if (starts.isEmpty) {
      results = const [];
    } else {
      // The span of every period the timeframe lists, before the cut by
      // the check's start: the checks of one period type share one span,
      // whatever day each of them began.
      final set = _sample(
        (start: listed.first, end: periods.endOf(listed.last)),
        allowlist,
        input,
        scope,
      );
      results = List.unmodifiable([
        for (final start in starts)
          CalendarCheckEvaluator.judge(
            check,
            periods.spanOf(start),
            set,
            today: today,
            excusedStarts: excusedStarts,
          ),
      ]);
    }
    var kept = 0, missed = 0, excused = 0, open = 0;
    CheckPeriodResult? running;
    for (final result in results) {
      if (result.running) running = result;
      switch (result.state) {
        case CheckPeriodState.kept:
          kept++;
        case CheckPeriodState.missed:
          missed++;
        case CheckPeriodState.excused:
          excused++;
        case CheckPeriodState.open:
          open++;
        case CheckPeriodState.future:
          break;
      }
    }
    // An ended check counts in no band's line (FB).
    final CheckTally? tally = !check.enabled || frame.ended
        ? null
        : missed > 0
        ? CheckTally.missed
        : kept > 0
        ? CheckTally.kept
        : open > 0
        ? CheckTally.open
        : null;
    final holdsToday = timeframe.holdsToday(today);
    return CheckSummary(
      check: check,
      since: since,
      periods: results,
      focus:
          running ??
          (results.isEmpty
              ? _onceResultAfter(
                  check,
                  frame,
                  timeframe,
                  input,
                  scope,
                  allowlist,
                  today,
                  excusedStarts,
                )
              : results.last),
      kept: kept,
      missed: missed,
      excused: excused,
      open: open,
      tally: tally,
      streak: streaks && holdsToday && !check.once
          ? CalendarCheckEvaluator.streakOf(
              _newestFirst(
                check,
                frame,
                input,
                scope,
                allowlist,
                excusedStarts,
              ),
            )
          : 0,
      monthShares:
          CheckTimeframe.formOf(check.shape, timeframe.scale) ==
              CheckRowForm.monthShares
          ? _monthSharesOf(
              timeframe,
              periods,
              results,
              since,
              frame.until,
              today,
            )
          : null,
      until: frame.until,
      ended: frame.ended,
    );
  }

  /// A one-time check that has ended keeps saying its result on every
  /// later timeframe (FE): its judged period, as [CheckSummary.focus] with
  /// nothing listed. Null for any other check or timeframe.
  CheckPeriodResult? _onceResultAfter(
    CalendarCheck check,
    _Frame frame,
    CheckTimeframe timeframe,
    CheckReportInput input,
    _Scope scope,
    List<String> allowlist,
    DateTime today,
    Set<DateTime> excusedStarts,
  ) {
    final until = frame.until;
    if (!check.once || !frame.ended || !timeframe.start.isAfter(until!)) {
      return null;
    }
    final span = frame.periods.spanOf(frame.since);
    return CalendarCheckEvaluator.judge(
      check,
      span,
      _sample(span, allowlist, input, scope),
      today: today,
      excusedStarts: excusedStarts,
    );
  }

  /// The twelve months of a year timeframe (AS): a closed period counts in
  /// the month of its middle day, and only when that day is in this year;
  /// the running one in the month holding today. A month earlier than the
  /// one the first period counts in is before the start — a week starting
  /// 30 March whose Thursday is in April leaves March with nothing. A month
  /// starting after [until], the check's last day, is after its end.
  static List<CheckMonthShare> _monthSharesOf(
    CheckTimeframe timeframe,
    CalendarCheckPeriods periods,
    List<CheckPeriodResult> results,
    DateTime since,
    DateTime? until,
    DateTime today,
  ) {
    final year = timeframe.start.year;
    DateTime countsOn(DateTime start) =>
        periods.holds(start, today) ? today : periods.middleOf(start);
    final firstDay = countsOn(since);
    final firstMonth = DateTime.utc(firstDay.year, firstDay.month);
    return List.unmodifiable([
      for (var month = 1; month <= DateTime.monthsPerYear; month++)
        () {
          var kept = 0, decided = 0;
          for (final result in results) {
            final day = countsOn(result.start);
            if (day.year != year || day.month != month) continue;
            if (result.state == CheckPeriodState.kept) kept++;
            if (result.decided) decided++;
          }
          final first = DateTime.utc(year, month);
          final last = DateTime.utc(year, month + 1, 0);
          return CheckMonthShare(
            month: month,
            kept: kept,
            decided: decided,
            // A check that has ended runs in no month (EW).
            running:
                !today.isBefore(first) &&
                !today.isAfter(last) &&
                (until == null || !today.isAfter(until)),
            afterToday: first.isAfter(today),
            beforeStart: first.isBefore(firstMonth),
            afterEnd: until != null && first.isAfter(until),
          );
        }(),
    ]);
  }

  /// The period of [check] holding [day], judged as of the input's today;
  /// null when the check is not judged, or no period of the check holds
  /// [day] — before its first, after its last, outside a one-time check's
  /// timeframe.
  CheckPeriodResult? period(
    CalendarCheck check,
    DateTime day,
    CheckReportInput input,
  ) => _settled(() {
    final span = _judgedSpan(check, day, input);
    if (span == null) return null;
    final scope = _scopeOf(input);
    return CalendarCheckEvaluator.judge(
      check,
      span,
      _sample(span, _allowlistOf([check]), input, scope),
      today: scope.today,
    );
  });

  /// What the period of [check] holding [day] counted; null where [period]
  /// is.
  CheckEvidence? evidence(
    CalendarCheck check,
    DateTime day,
    CheckReportInput input,
  ) => _settled(() {
    final span = _judgedSpan(check, day, input);
    if (span == null) return null;
    final scope = _scopeOf(input);
    return CalendarCheckEvaluator.evidence(
      check,
      span,
      _sample(span, _allowlistOf([check]), input, scope),
      today: scope.today,
    );
  });

  DateRange? _judgedSpan(
    CalendarCheck check,
    DateTime day,
    CheckReportInput input,
  ) {
    if (_blockOf(check, input) != null) return null;
    final frame = _Frame.of(check, input, EventAgenda.dateOnly(input.today));
    final periods = frame.periods;
    if (!periods.covers(day)) return null;
    final start = periods.startOf(day);
    return frame.has(start) ? periods.spanOf(start) : null;
  }

  /// [check]'s history, its newest [years] calendar years read (every one
  /// when null), so a caller can yield a frame between asks: each year is
  /// judged once and kept. The streak reads further years back only until a
  /// missed period ends it; the best streak and the share kept wait for the
  /// last year.
  CheckHistory history(
    CalendarCheck check,
    CheckReportInput input, {
    int? years,
  }) => _settled(() {
    final block = _blockOf(check, input);
    if (block != null) return CheckHistory(check: check, block: block);
    final scope = _scopeOf(input);
    final allowlist = _allowlistOf([check]);
    final frame = _Frame.of(check, input, scope.today);
    final all = _yearsOf(frame, scope.today);
    final excusedStarts = frame.periods.excusedStartsOf(check.excused);
    final read = [
      for (final year in all.take(years ?? all.length))
        _year(check, year, frame, input, scope, allowlist, excusedStarts),
    ];
    final complete = read.length == all.length;
    final oldestFirst = [for (final year in read.reversed) ...year.periods];
    // A one-time check has no streak and no share kept (FE).
    return CheckHistory(
      check: check,
      since: frame.since,
      allYears: all,
      years: List.unmodifiable(read),
      streak: check.once
          ? 0
          : CalendarCheckEvaluator.streakOf(
              _newestFirst(
                check,
                frame,
                input,
                scope,
                allowlist,
                excusedStarts,
              ),
            ),
      bestStreak: !complete
          ? null
          : check.once
          ? 0
          : CalendarCheckEvaluator.bestStreakOf(oldestFirst),
      shareKept: complete && !check.once
          ? CalendarCheckEvaluator.shareKept(oldestFirst)
          : null,
      until: frame.until,
      ended: frame.ended,
    );
  });

  /// The calendar years a history holds, newest first: from the year
  /// holding today — or, once the check has ended, the year its last period
  /// belongs to — back to the year the first period belongs to. A period at
  /// least a year long lists only the years its periods belong to, one per
  /// period, as a yearly check's are; a check without periods (FH) none.
  static List<int> _yearsOf(_Frame frame, DateTime today) {
    if (frame.none) return const [];
    final periods = frame.periods;
    final shape = periods.shape;
    if (!shape.isCalendar &&
        !CalendarCheckPeriods.isShorter(shape, TargetPeriod.year)) {
      final years = <int>[];
      for (
        var start = frame.ended ? frame.last! : periods.startOf(today);
        !start.isBefore(frame.since);
        start = periods.previous(start)
      ) {
        if (start.isAfter(today)) continue;
        final year = _yearOf(periods, start, today);
        if (years.isEmpty || years.last != year) years.add(year);
      }
      return List.unmodifiable(years);
    }
    final first = _yearOf(periods, frame.since, today);
    final top = frame.ended ? _yearOf(periods, frame.last!, today) : today.year;
    return List.unmodifiable([for (var y = top; y >= first; y--) y]);
  }

  /// The calendar year the period starting [start] belongs to (AS): the
  /// running one to the year holding today, any other to its middle day's —
  /// so the running period sits in exactly one year, and a streak counts it
  /// once.
  static int _yearOf(
    CalendarCheckPeriods periods,
    DateTime start,
    DateTime today,
  ) => periods.holds(start, today) ? today.year : periods.middleOf(start).year;

  /// Every judged period back from today's — from the last, once the check
  /// has ended — newest first, a year read only when the walk reaches it.
  Iterable<CheckPeriodResult> _newestFirst(
    CalendarCheck check,
    _Frame frame,
    CheckReportInput input,
    _Scope scope,
    List<String> allowlist,
    Set<DateTime> excusedStarts,
  ) sync* {
    for (final year in _yearsOf(frame, scope.today)) {
      final judged = _year(
        check,
        year,
        frame,
        input,
        scope,
        allowlist,
        excusedStarts,
      );
      yield* judged.periods.reversed;
    }
  }

  /// One calendar year of [check]'s periods — those [_yearOf] puts in
  /// [year], from the frame's first up to today's and never past its last —
  /// judged once per scope, and kept only when a slice left none of its
  /// texts unread (AZ).
  CheckHistoryYear _year(
    CalendarCheck check,
    int year,
    _Frame frame,
    CheckReportInput input,
    _Scope scope,
    List<String> allowlist,
    Set<DateTime> excusedStarts,
  ) {
    final key = _YearKey(scope, check, year);
    final cached = _years.get(key);
    if (cached != null) return cached;
    final aside = CheckNumberReader.putAside;
    final today = scope.today;
    final periods = frame.periods;
    final listed = [
      for (final start in periods.periodsBetween(
        DateTime.utc(year),
        DateTime.utc(year, 12, 31),
      ))
        if (!start.isAfter(today) && _yearOf(periods, start, today) == year)
          start,
    ];
    final starts = [
      for (final start in listed)
        if (frame.has(start)) start,
    ];
    final results = starts.isEmpty
        ? const <CheckPeriodResult>[]
        : () {
            // The year's span before the cut by the check's start, shared
            // by every check of this period type (see [_summaryOf]).
            final set = _sample(
              (start: listed.first, end: periods.endOf(listed.last)),
              allowlist,
              input,
              scope,
            );
            return [
              for (final start in starts)
                CalendarCheckEvaluator.judge(
                  check,
                  periods.spanOf(start),
                  set,
                  today: today,
                  excusedStarts: excusedStarts,
                ),
            ];
          }();
    final judged = CheckHistoryYear(
      year: year,
      periods: List.unmodifiable(results),
      kept: results.where((r) => r.state == CheckPeriodState.kept).length,
      missed: results.where((r) => r.state == CheckPeriodState.missed).length,
      excused: results.where((r) => r.state == CheckPeriodState.excused).length,
    );
    if (CheckNumberReader.putAside == aside) _years.put(key, judged);
    return judged;
  }

  /// The preview of a number [rule] (§4.5, BA): the newest [rows]
  /// occurrences, today back `AnalyticsMetrics.lookbackDays`, whose text
  /// gives a value, with how many did and how many texts the pattern ran
  /// out on — read as a probe, so it spends no pattern (AY). The number
  /// sheet reads it through a [CheckSlicedRead] (AZ). A pattern the guard
  /// refuses reads nothing, so its preview is empty before any event is
  /// sampled.
  CheckPreview preview(
    CheckRule rule,
    CheckReportInput input, {
    required int rows,
  }) => _settled(() {
    final number = rule.number;
    if (number == null) return CheckPreview.empty;
    if (number.mode == CheckNumberMode.pattern &&
        CheckPattern.problemOf(number.key) != null) {
      return CheckPreview.empty;
    }
    final scope = _scopeOf(input);
    final today = scope.today;
    final DateRange span = (
      start: DateTime.utc(
        today.year,
        today.month,
        today.day - (AnalyticsMetrics.lookbackDays - 1),
      ),
      end: today,
    );
    return CalendarCheckEvaluator.preview(
      rule,
      span,
      _sample(span, _allowlistFor([rule]), input, scope),
      today: today,
      rows: rows,
    );
  });

  /// Takes back a pattern [number] put aside this session (AW), so its
  /// check is judged again; a number with no such problem is left as it
  /// is. Called when the owner's fix is seen to read: by the number sheet
  /// on a whole preview that read a text and ran out on none (BU), and from
  /// S3b by the check's save.
  void forgive(CheckNumber number) {
    final reader = CheckNumberReader.of(number);
    if (reader.problem == CheckPatternProblem.ranOut) reader.forgive();
  }

  /// The samples of [span] under [allowlist], from the memo when the scope
  /// has not moved; a span past the scan's cap is sampled in pieces.
  CheckSampleSet _sample(
    DateRange span,
    List<String> allowlist,
    CheckReportInput input,
    _Scope scope,
  ) {
    final key = _SamplingKey(scope, span, allowlist);
    final cached = _samplings.get(key);
    if (cached != null) return cached;
    final ids = allowlist.toSet();
    ReportSampling? first;
    final samples = <ReportSample>[];
    for (
      var start = span.start;
      !start.isAfter(span.end);
      start = DateTime.utc(
        start.year,
        start.month,
        start.day + EventAgenda.maxRangeDays,
      )
    ) {
      final pieceEnd = DateTime.utc(
        start.year,
        start.month,
        start.day + EventAgenda.maxRangeDays - 1,
      );
      _scanCount++;
      final sampling = CalendarReportService.sampling(
        ReportRequest(
          span: (
            start: start,
            end: pieceEnd.isAfter(span.end) ? span.end : pieceEnd,
          ),
          categoryIds: ids,
          events: input.events,
          today: scope.today,
          weekStart: input.weekStart,
          occurrenceRevision: input.occurrenceRevision,
          membershipRevision: input.membershipRevision,
          presenceRevision: input.presenceRevision,
          isMissed: input.isMissed,
          marksFor: input.marksFor,
          skipsFor: input.skipsFor,
          descriptionsFor: input.descriptionsFor,
          profileOf: input.profileOf,
        ),
      );
      first ??= sampling;
      samples.addAll(sampling.samples);
    }
    final set = CheckSampleSet(
      events: first!.events,
      categoryOf: first.categoryOf,
      overrides: first.overrides,
      profiles: first.profiles,
      samples: samples,
    );
    _samplings.put(key, set);
    return set;
  }

  static CheckBlock? _blockOf(CalendarCheck check, CheckReportInput input) =>
      CalendarCheckEvaluator.blockOf(
        check,
        isMyCategory: input.isMyCategory ?? _isMine,
      );

  static bool _isMine(String categoryId) {
    final category = CalendarCategories.byId(categoryId);
    return category != null && !category.fromPartner;
  }

  static List<String> _allowlistOf(List<CalendarCheck> checks) =>
      _allowlistFor([for (final check in checks) ...check.rules]);

  /// The union of [rules]' categories, sorted; empty — every category —
  /// when one names none.
  static List<String> _allowlistFor(Iterable<CheckRule> rules) {
    final ids = <String>{};
    for (final rule in rules) {
      if (rule.categoryIds.isEmpty) return const [];
      ids.addAll(rule.categoryIds);
    }
    return List.unmodifiable(ids.toList()..sort());
  }
}

/// What every memo entry depends on: today and the [_Data] it was judged
/// from, so a moved revision, another today or another list never serves a
/// stale result.
final class _Scope extends Equatable {
  final DateTime today;
  final _Data data;

  const _Scope._(this.today, this.data);

  factory _Scope.of(CheckReportInput input) =>
      _Scope._(EventAgenda.dateOnly(input.today), _Data.of(input));

  @override
  List<Object?> get props => [today, data];
}

/// `CalendarReportService`'s scope facts but today — the three revisions,
/// the events list's identity, the catalogue's, the holidays' and the
/// profiles' revisions — and the week start and the readers: what a write
/// moves, and what [CalendarCheckReportService] clears its memos on.
final class _Data extends Equatable {
  final CalendarWeekStart weekStart;
  final int occurrenceRevision;
  final int membershipRevision;
  final int presenceRevision;
  final _Same events;
  final int categoriesRevision;
  final int holidaysRevision;
  final int profilesRevision;
  final List<Object?> readers;

  const _Data._({
    required this.weekStart,
    required this.occurrenceRevision,
    required this.membershipRevision,
    required this.presenceRevision,
    required this.events,
    required this.categoriesRevision,
    required this.holidaysRevision,
    required this.profilesRevision,
    required this.readers,
  });

  factory _Data.of(CheckReportInput input) => _Data._(
    weekStart: input.weekStart,
    occurrenceRevision: input.occurrenceRevision,
    membershipRevision: input.membershipRevision,
    presenceRevision: input.presenceRevision,
    events: _Same(input.events),
    categoriesRevision: CalendarCategories.revision,
    holidaysRevision: PublicHolidays.revision,
    profilesRevision: CategoryProfiles.revision,
    readers: [
      input.isMissed,
      input.marksFor,
      input.skipsFor,
      input.descriptionsFor,
      input.profileOf,
      input.isMyCategory,
    ],
  );

  @override
  List<Object?> get props => [
    weekStart,
    occurrenceRevision,
    membershipRevision,
    presenceRevision,
    events,
    categoriesRevision,
    holidaysRevision,
    profilesRevision,
    readers,
  ];
}

final class _SamplingKey extends Equatable {
  final _Scope scope;
  final DateRange span;
  final List<String> allowlist;

  const _SamplingKey(this.scope, this.span, this.allowlist);

  @override
  List<Object?> get props => [scope, span, allowlist];
}

/// Where a judged check's periods run (§11.3.3): from [since] through
/// [last], read once per ask. Periods after the last do not exist for the
/// check, as periods before the first do not, and a check whose last
/// period is before its first has none at all (FH).
final class _Frame {
  final CalendarCheckPeriods periods;

  /// The first period's start (M).
  final DateTime since;

  /// The last period's start; null without an end.
  final DateTime? last;

  /// [CalendarCheckPeriods.untilOf]: null without an end.
  final DateTime? until;

  /// Today is after [until] (EW).
  final bool ended;

  const _Frame._(this.periods, this.since, this.last, this.until, this.ended);

  factory _Frame.of(
    CalendarCheck check,
    CheckReportInput input,
    DateTime today,
  ) {
    final periods = CalendarCheckPeriods.of(
      check,
      weekStart: input.weekStart.weekday,
    );
    final since = periods.firstPeriodOf(
      check,
      events: input.events,
      today: today,
    );
    final until = periods.untilOf(check, first: since);
    return _Frame._(
      periods,
      since,
      periods.lastPeriodOf(check),
      until,
      until != null && today.isAfter(until),
    );
  }

  /// No period at all (FH).
  bool get none => last?.isBefore(since) ?? false;

  /// Whether the period starting [start] is one the check has.
  bool has(DateTime start) =>
      !none &&
      !start.isBefore(since) &&
      (last == null || !start.isAfter(last!));
}

/// One judged year, keyed on what decides its verdicts and nothing else
/// ([CalendarCheck.judging]): a rename, a pause, a re-sort or a notice
/// change keeps the five years judged, while a changed rule, start or
/// left-out day misses.
final class _YearKey extends Equatable {
  final _Scope scope;
  final CalendarCheck check;
  final int year;

  /// Whether a rule reads a number through a custom pattern: only such a
  /// year depends on what `CheckNumberReader` counted (AY).
  final bool readsPattern;

  _YearKey(this.scope, this.check, this.year)
    : readsPattern = check.rules.any(
        (rule) =>
            rule.measure == CheckMeasure.number &&
            rule.number?.mode == CheckNumberMode.pattern,
      );

  @override
  List<Object?> get props => [scope, check.judging, year];
}

/// Equal only to itself: a value compare would walk every event.
final class _Same {
  final Object value;

  const _Same(this.value);

  @override
  bool operator ==(Object other) =>
      other is _Same && identical(other.value, value);

  @override
  int get hashCode => identityHashCode(value);
}
