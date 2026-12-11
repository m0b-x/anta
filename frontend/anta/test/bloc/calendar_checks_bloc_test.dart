import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/crdt/crdt_write.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';

import '../database/support/db_test_support.dart';

/// The real service, recording what the bloc asks of it; set [failWith] to
/// make every summary read throw it, [forgiveFailsWith] every forgiveness.
class _RecordingService extends CalendarCheckReportService {
  /// Lists begun: a list reads its first check's summary first.
  int listings = 0;
  final List<String> summaryReads = [];
  final List<String> streakReads = [];
  final List<CheckNumber> forgiven = [];
  Object? failWith;
  Object? forgiveFailsWith;

  @override
  void forgive(CheckNumber number) {
    final failure = forgiveFailsWith;
    if (failure != null) throw failure;
    forgiven.add(number);
    super.forgive(number);
  }

  @override
  CheckSummary summary(
    CalendarCheck check,
    CheckTimeframe timeframe,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
  }) {
    final failure = failWith;
    if (failure != null) throw failure;
    if (identical(check, listed.first)) listings++;
    summaryReads.add(check.id);
    return super.summary(check, timeframe, input, listed: listed);
  }

  @override
  CheckStreakRead streakWithin(
    CalendarCheck check,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
    required int years,
  }) {
    streakReads.add(check.id);
    return super.streakWithin(check, input, listed: listed, years: years);
  }
}

/// Frames a case releases by hand while [hold] is on; otherwise each wait
/// ends at once — or fails at once with [failWith].
class _Frames {
  bool hold = false;
  Object? failWith;
  final List<Completer<void>> _waiting = [];

  Future<void> next() {
    final failure = failWith;
    if (failure != null) return Future.error(failure);
    if (!hold) return Future.value();
    final frame = Completer<void>();
    _waiting.add(frame);
    return frame.future;
  }

  int get waiting => _waiting.length;

  /// Ends every frame waited on so far, and lets what they release run.
  Future<void> release() async {
    final now = List.of(_waiting);
    _waiting.clear();
    for (final frame in now) {
      frame.complete();
    }
    await pumpEventQueue();
  }

  /// Ends every frame waited on so far with [error].
  Future<void> fail(Object error) async {
    final now = List.of(_waiting);
    _waiting.clear();
    for (final frame in now) {
      frame.completeError(error);
    }
    await pumpEventQueue();
  }
}

/// A write's answer that counts how often it was given, so a case proves it
/// came exactly once and never as an error.
class _Answer implements Completer<bool> {
  final Completer<bool> _inner = Completer<bool>();
  int completions = 0;
  int errors = 0;

  @override
  Future<bool> get future => _inner.future;

  @override
  bool get isCompleted => _inner.isCompleted;

  @override
  void complete([FutureOr<bool>? value]) {
    completions++;
    if (!_inner.isCompleted) _inner.complete(value);
  }

  @override
  void completeError(Object error, [StackTrace? stackTrace]) {
    errors++;
    if (!_inner.isCompleted) _inner.completeError(error, stackTrace);
  }
}

/// A store that decides on the facade — its table here — as the real one
/// decides on its row: an edit lands on it ([CalendarCheck.landOn]), a
/// check gone or unreadable refuses, a decision that changes nothing writes
/// nothing. It throws on every write while [failWith] is set. While [rereadFails] is set a save is taken and
/// published nowhere, as when the store's re-read after the write fails.
class _FakeStore implements CalendarCheckService {
  Object? failWith;
  bool rereadFails = false;

  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final failure = failWith;
    if (failure != null) throw failure;
    final stored = CalendarChecks.byId(check.id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    final landed = (base == null ? check : check.landOn(stored, from: base))
        .copyWith(
          enabled: stored.enabled,
          sortOrder: stored.sortOrder,
          createdAt: stored.createdAt,
        );
    return _write(stored, landed);
  }

  @override
  Future<CheckWriteOutcome> leaveOut(
    String id, {
    required DateTime start,
    required DateTime end,
    required bool leaveOut,
    required PeriodShape kind,
  }) async {
    final failure = failWith;
    if (failure != null) throw failure;
    final stored = CalendarChecks.byId(id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    if (stored.shape != kind) return CheckWriteOutcome.unchanged;
    final excused = stored.excusedWith(
      start: start,
      end: end,
      leaveOut: leaveOut,
    );
    if (excused.length > CheckMetrics.maxExcused) {
      return CheckWriteOutcome.refused;
    }
    return _write(stored, stored.copyWith(excused: excused));
  }

  CheckWriteOutcome _write(CalendarCheck stored, CalendarCheck check) {
    if (check == stored) return CheckWriteOutcome.unchanged;
    if (rereadFails) return CheckWriteOutcome.written;
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (final live in CalendarChecks.all)
          live.id == check.id ? check : live,
      ]),
    );
    return CheckWriteOutcome.written;
  }

  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async {
    final failure = failWith;
    if (failure != null) throw failure;
    final check = draft.copyWith(id: 'made-${CalendarChecks.all.length}');
    CalendarChecks.updateCache(
      List.unmodifiable([...CalendarChecks.all, check]),
    );
    return check;
  }

  @override
  Future<void> delete(String id) async {
    final failure = failWith;
    if (failure != null) throw failure;
    CalendarChecks.updateCache(
      List.unmodifiable(CalendarChecks.all.where((check) => check.id != id)),
    );
  }

  /// Every pause or resume asked for, in order; each is refused while
  /// [refusesEnable] is set.
  final List<(String, bool)> enables = [];
  bool refusesEnable = false;

  @override
  Future<CheckWriteOutcome> setEnabled(String id, bool enabled) async {
    final failure = failWith;
    if (failure != null) throw failure;
    enables.add((id, enabled));
    final stored = CalendarChecks.byId(id);
    if (refusesEnable || stored == null || !stored.isReadable) {
      return CheckWriteOutcome.refused;
    }
    if (stored.enabled == enabled) return CheckWriteOutcome.unchanged;
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (final live in CalendarChecks.all)
          live.id == id ? live.copyWith(enabled: enabled) : live,
      ]),
    );
    return CheckWriteOutcome.written;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Every transition of every bloc, through the global observer a bloc reads
/// as it is built: which event each emitted state answered.
class _Transitions extends BlocObserver {
  final List<Transition<dynamic, dynamic>> all = [];

  @override
  void onTransition(
    Bloc<dynamic, dynamic> bloc,
    Transition<dynamic, dynamic> transition,
  ) {
    super.onTransition(bloc, transition);
    all.add(transition);
  }
}

/// The Checks page's bloc against the real report service, the real
/// settings over an in-memory database and the facade seeded by hand: what
/// it lists, when it emits, what it stores, and how the streaks arrive.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc calendar;
  late _Frames frames;

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 3); // a Thursday
  DateTime clock() => DateTime(2026, 12, 3, 10);
  final thisWeek = CheckTimeframe.holding(
    CheckScale.week,
    today,
    weekStart: DateTime.monday,
  );

  CalendarEvent daily(String id, DateTime from) => CalendarEvent(
    id: id,
    title: id,
    categoryId: 'gym',
    startDate: from,
    rule: const DailyRecurrence(),
  );
  final gym = daily('gym', day(2024, 1, 1));
  final events = List<CalendarEvent>.unmodifiable([gym]);
  final loaded = CalendarPageLoaded(
    allEvents: events,
    focusedDay: today,
    selectedDay: today,
  );

  var created = 0;
  CalendarCheck check(
    String id, {
    TargetPeriod period = TargetPeriod.week,
    CheckRule rule = const CheckRule(target: 3),
    bool enabled = true,
    bool readable = true,
  }) => CalendarCheck(
    id: id,
    period: period,
    rules: readable ? [rule] : const [],
    enabled: enabled,
    isReadable: readable,
    sortOrder: created,
    createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
  );
  final weekly = check('weekly');

  void seed(List<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  /// A slice clock that moves [step] at every look: [CheckMetrics.readSlice]
  /// ends a slice after each read — and a pattern's read after one text it
  /// had not read before — zero never ends one.
  Duration Function() ticking(Duration step) {
    var now = Duration.zero;
    return () => now += step;
  }

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CheckNumberReader.resetForTesting();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
    frames = _Frames();
    seed([weekly]);
  });

  tearDown(() async {
    await calendar.close();
    CalendarChecks.resetCache();
    CheckNumberReader.resetForTesting();
    SettingsService.reset();
    await db.close();
  });

  CalendarChecksBloc build(
    CalendarCheckReportService service, {
    Duration slice = Duration.zero,
    SettingsService? settingsFrom,
    FutureOr<CalendarCheckService>? checks,
    DateTime Function()? now,
    AllAlertsReconciler? reconcile,
  }) => CalendarChecksBloc(
    service: service,
    calendar: calendar,
    settings: settingsFrom ?? settings,
    checks: checks,
    clock: now ?? clock,
    nextFrame: frames.next,
    sliceClock: ticking(slice),
    allAlertsReconciler: reconcile,
  );

  void loadCalendar([CalendarPageLoaded? state]) {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(state ?? loaded);
  }

  /// Opens [bloc] over a loaded calendar and waits for its list.
  Future<List<ChecksState>> openReady(
    CalendarChecksBloc bloc, {
    CalendarPageLoaded? calendarState,
  }) async {
    loadCalendar(calendarState);
    final states = <ChecksState>[];
    bloc.stream.listen(states.add);
    bloc.add(const ChecksOpened());
    await pumpEventQueue();
    expect(bloc.state, isA<ChecksReady>());
    return states;
  }

  ChecksReady ready(CalendarChecksBloc bloc) => bloc.state as ChecksReady;

  /// The streak the service reads whole, the yardstick of every case.
  int streakOf(CalendarCheck check, {List<CalendarCheck>? listed}) =>
      CalendarCheckReportService().streak(
        check,
        CheckReportInput(
          events: events,
          today: today,
          weekStart: CalendarWeekStart.monday,
        ),
        listed: listed ?? CalendarChecks.all,
      );

  group('opening', () {
    test('Loading until the calendar loads, then Folding and Ready on the '
        'week holding today', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      final states = <ChecksState>[];
      bloc.stream.listen(states.add);

      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      expect(states, [ChecksLoading(timeframe: thisWeek)]);
      expect(service.listings, 0);

      loadCalendar();
      await pumpEventQueue();
      expect(states.skip(1).map((s) => s.runtimeType), [
        ChecksFolding,
        ChecksReady,
      ]);
      final shown = ready(bloc);
      expect(shown.timeframe, thisWeek);
      expect(shown.today, today);
      expect(shown.summaries.single.check, weekly);
      expect(shown.isHome, isTrue);
      expect(shown.canStepForward, isFalse);
      expect(shown.canStepBack, isTrue);
      expect(shown.empty, isFalse);
      expect(shown.full, isFalse);
    });

    test('on the stored scale', () async {
      await settings.setCalendarChecksScale(CheckScale.month);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(
        ready(bloc).timeframe,
        CheckTimeframe.holding(
          CheckScale.month,
          today,
          weekStart: DateTime.monday,
        ),
      );
    });

    test('an unknown stored name opens on the week', () async {
      await db.userSettingsDao.setValue(SettingsKeys.checksScale, 'decade');
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).timeframe, thisWeek);
    });

    test('the week follows the stored week start', () async {
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).timeframe.start, day(2026, 11, 29));
      expect(ready(bloc).appearance.weekStart, CalendarWeekStart.sunday);
    });
  });

  group('the list', () {
    test('groups: every day, week, month, year, then paused; creation order '
        'inside; a blocked check stays in its period', () async {
      final yearly = check('yearly', period: TargetPeriod.year);
      final monthly = check('monthly', period: TargetPeriod.month);
      final paused = check('paused', enabled: false);
      final firstWeekly = check('weekly-1');
      final blocked = check(
        'blocked',
        rule: const CheckRule(categoryIds: {'gone'}),
      );
      final newer = check('newer', enabled: false, readable: false);
      final everyDay = check('daily', period: TargetPeriod.day);
      final secondWeekly = check('weekly-2');
      seed([
        yearly,
        monthly,
        paused,
        firstWeekly,
        blocked,
        newer,
        everyDay,
        secondWeekly,
      ]);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);

      final shown = ready(bloc);
      expect(shown.summaries.map((s) => s.check.id), [
        'yearly',
        'monthly',
        'paused',
        'weekly-1',
        'blocked',
        'newer',
        'daily',
        'weekly-2',
      ]);
      expect(
        [
          for (final group in shown.groups)
            '${group.period?.name ?? 'paused'}: '
                '${group.summaries.map((s) => s.check.id).join(', ')}',
        ],
        [
          'day: daily',
          'week: weekly-1, blocked, weekly-2',
          'month: monthly',
          'year: yearly',
          'paused: paused, newer',
        ],
      );
      expect(shown.groups.last.paused, isTrue);
      final byId = {for (final s in shown.summaries) s.check.id: s};
      expect(byId['blocked']!.block, CheckBlock.needsCategory);
      expect(byId['newer']!.block, CheckBlock.unreadable);
    });

    group('the timeframes\' groups (FB)', () {
      CalendarCheck shaped(
        String id, {
        TargetPeriod period = TargetPeriod.week,
        int every = 1,
        bool once = false,
        DateTime? startDay,
        DateTime? endDay,
        bool enabled = true,
      }) => CalendarCheck(
        id: id,
        period: period,
        every: every,
        once: once,
        rules: const [CheckRule(target: 3)],
        start: startDay == null ? CheckStart.firstEvent : CheckStart.date,
        startDay: startDay,
        endDay: endDay,
        enabled: enabled,
        sortOrder: created,
        createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
      );

      List<String> groupsOf(ChecksReady shown) => [
        for (final group in shown.groups)
          '${group.kind.name}: '
              '${group.summaries.map((s) => s.check.id).join(', ')}',
      ];

      test('one check of every kind: the four units, Custom periods, '
          'One-time, Paused, Ended — in that order', () async {
        seed([
          shaped('ended-weekly', endDay: day(2026, 11, 20)),
          shaped('yearly', period: TargetPeriod.year),
          shaped('two-weeks', every: 2, startDay: day(2026, 11, 2)),
          shaped(
            'once',
            once: true,
            period: TargetPeriod.day,
            startDay: day(2026, 12, 1),
            endDay: day(2027, 2, 28),
          ),
          shaped(
            'paused-three-days',
            period: TargetPeriod.day,
            every: 3,
            startDay: day(2026, 11, 1),
            enabled: false,
          ),
          shaped('monthly', period: TargetPeriod.month),
          shaped('daily', period: TargetPeriod.day),
          shaped('weekly'),
        ]);
        final bloc = build(_RecordingService());
        addTearDown(bloc.close);
        await openReady(bloc);

        final shown = ready(bloc);
        expect(groupsOf(shown), [
          'day: daily',
          'week: weekly',
          'month: monthly',
          'year: yearly',
          'custom: two-weeks',
          'once: once',
          'paused: paused-three-days',
          'ended: ended-weekly',
        ]);
        expect(
          [for (final group in shown.groups) group.period],
          [
            TargetPeriod.day,
            TargetPeriod.week,
            TargetPeriod.month,
            TargetPeriod.year,
            null,
            null,
            null,
            null,
          ],
        );
        expect(
          [for (final group in shown.groups) group.paused],
          [false, false, false, false, false, false, true, false],
        );
      });

      test('Ended outranks Paused, One-time and Custom periods; a paused '
          'custom check is under Paused; an empty group is absent', () async {
        seed([
          shaped('live-weekly'),
          shaped('ended-paused', endDay: day(2026, 11, 20), enabled: false),
          shaped(
            'ended-once',
            once: true,
            period: TargetPeriod.day,
            startDay: day(2026, 10, 1),
            endDay: day(2026, 10, 31),
          ),
          shaped(
            'ended-custom',
            period: TargetPeriod.month,
            every: 2,
            startDay: day(2026, 1, 1),
            endDay: day(2026, 6, 1),
          ),
          shaped(
            'paused-custom',
            every: 2,
            startDay: day(2026, 11, 2),
            enabled: false,
          ),
        ]);
        final bloc = build(_RecordingService());
        addTearDown(bloc.close);
        await openReady(bloc);

        final shown = ready(bloc);
        expect(groupsOf(shown), [
          'week: live-weekly',
          'paused: paused-custom',
          'ended: ended-paused, ended-once, ended-custom',
        ]);
        for (final summary in shown.groups.last.summaries) {
          expect(summary.ended, isTrue, reason: summary.check.id);
          expect(summary.tally, isNull, reason: summary.check.id);
        }
      });
    });

    test('no check at all is the empty state', () async {
      seed(const []);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).empty, isTrue);
      expect(ready(bloc).groups, isEmpty);
      expect(ready(bloc).full, isFalse);
    });

    test('full at the cap', () async {
      seed([
        for (var i = 0; i < CheckMetrics.maxChecks; i++)
          check('c$i', enabled: false),
      ]);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).full, isTrue);
      expect(ready(bloc).groups.single.summaries, hasLength(50));
    });
  });

  group('the band', () {
    test('► is refused on the running week; ◄ stops at the history floor; '
        'Today returns', () async {
      await settings.setCalendarChecksScale(CheckScale.year);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final opened = states.length;

      bloc.add(const ChecksStepped(1));
      await pumpEventQueue();
      expect(states, hasLength(opened), reason: 'the running year is last');

      for (var i = 0; i < CheckMetrics.historyYears; i++) {
        expect(ready(bloc).canStepBack, isTrue);
        bloc.add(const ChecksStepped(-1));
        await pumpEventQueue();
      }
      expect(ready(bloc).timeframe.start, day(2021, 1, 1));
      expect(ready(bloc).canStepBack, isFalse);
      expect(ready(bloc).canStepForward, isTrue);
      expect(ready(bloc).isHome, isFalse);
      final atFloor = states.length;
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(states, hasLength(atFloor));

      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 1, 1));
      expect(ready(bloc).isHome, isTrue);
      final home = states.length;
      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();
      expect(states, hasLength(home), reason: 'already home');
    });

    test('a scale pick opens the timeframe holding the earlier of the shown '
        'end and today, and is stored', () async {
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);

      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 12, 1));
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.checksScale),
        'month',
      );

      // Back to the week of 29 December 2025: it ends in January.
      bloc.add(const ChecksScalePicked(CheckScale.week));
      await pumpEventQueue();
      for (var i = 0; i < 48; i++) {
        bloc.add(const ChecksStepped(-1));
      }
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2025, 12, 29));
      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 1, 1));
      expect(ready(bloc).timeframe.end, day(2026, 1, 31));
    });
  });

  group('when it lists again', () {
    test('a calendar state that moved nothing emits nothing', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final before = (states.length, service.listings);

      loadCalendar(loaded.copyWith(selectedDay: day(2026, 12, 1)));
      await pumpEventQueue();
      expect((states.length, service.listings), before);
    });

    test('a moved revision lists again', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final before = states.length;

      loadCalendar(loaded.copyWith(occurrenceRevision: 1));
      await pumpEventQueue();
      expect(states.skip(before).map((s) => s.runtimeType), [
        ChecksFolding,
        ChecksReady,
      ]);
      expect(service.listings, 2);
    });

    test('a store change lists again; the same checks again do not', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final before = states.length;

      seed([weekly]);
      await pumpEventQueue();
      expect(states, hasLength(before));

      final monthly = check('monthly', period: TargetPeriod.month);
      seed([weekly, monthly]);
      await pumpEventQueue();
      expect(ready(bloc).summaries.map((s) => s.check.id), [
        'weekly',
        'monthly',
      ]);
      expect(states.skip(before).first, isA<ChecksFolding>());
    });

    test('a new day moves the running timeframe and keeps a past one, both '
        'judged as of the new day', () async {
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);

      bloc.add(ChecksDayChanged(DateTime(2026, 12, 7, 6)));
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 12, 7));
      expect(ready(bloc).today, day(2026, 12, 7));

      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      final past = ready(bloc).timeframe;
      bloc.add(ChecksDayChanged(DateTime(2026, 12, 8, 6)));
      await pumpEventQueue();
      expect(ready(bloc).timeframe, past);
      expect(ready(bloc).today, day(2026, 12, 8));
    });

    test('askAgain on another day is a day change, else a resume', () async {
      var now = DateTime(2026, 12, 3, 10);
      final bloc = CalendarChecksBloc(
        service: _RecordingService(),
        calendar: calendar,
        settings: settings,
        clock: () => now,
        nextFrame: frames.next,
        sliceClock: ticking(Duration.zero),
      );
      addTearDown(bloc.close);
      await openReady(bloc);

      now = DateTime(2026, 12, 7, 6);
      bloc.askAgain();
      await pumpEventQueue();
      expect(ready(bloc).today, day(2026, 12, 7));
    });

    test(
      'a resume that moved nothing emits nothing, and never Folding',
      () async {
        final service = _RecordingService();
        final bloc = build(service);
        addTearDown(bloc.close);
        final states = await openReady(bloc);
        final before = states.length;

        bloc.add(const ChecksResumed());
        await pumpEventQueue();
        expect(states, hasLength(before));

        await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
        bloc.add(const ChecksResumed());
        await pumpEventQueue();
        expect(states.skip(before).map((s) => s.runtimeType), [ChecksReady]);
        expect(ready(bloc).timeframe.start, day(2026, 11, 29));
      },
    );

    test('a renamed category alone: askAgain emits a list that differs from '
        'the last by the catalogue\'s revision alone (C1)', () async {
      const gymCategory = CalendarCategory(
        id: 'gym',
        name: 'Gym',
        colorValue: 0xFF1E88E5,
        iconKey: 'event',
        sortOrder: 0,
        isBuiltIn: false,
      );
      final catalogue = CalendarCategories.all;
      addTearDown(() => CalendarCategories.updateCache(catalogue));
      CalendarCategories.updateCache(const [gymCategory]);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final before = ready(bloc);
      final count = states.length;

      // Another name: a list equal to the last but for the revision would
      // pass with the same names too, so the rename is a real one.
      CalendarCategories.updateCache([gymCategory.copyWith(name: 'Fitness')]);
      expect(CalendarCategories.all.single.name, isNot(gymCategory.name));
      bloc.askAgain();
      await pumpEventQueue();
      expect(states, hasLength(count + 1));
      final after = ready(bloc);
      expect(after.categoriesRevision, CalendarCategories.revision);
      expect(after.categoriesRevision, isNot(before.categoriesRevision));
      // Every other field compared deeply: the lists are new, equal ones.
      List<Object?> rest(ChecksReady list) => [
        list.summaries,
        list.streaksPending,
        list.timeframe,
        list.today,
        list.appearance,
        list.hapticFeedback,
        list.full,
        list.empty,
      ];
      expect(rest(after), rest(before));
    });

    test('a Sunday start moved to Monday re-anchors a past week on its '
        'middle day, not its start day', () async {
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      final bloc = build(
        _RecordingService(),
        now: () => DateTime(2026, 12, 24, 10), // a Thursday
      );
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).timeframe.start, day(2026, 12, 20));
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 12, 13));

      await settings.setCalendarWeekStart(CalendarWeekStart.monday);
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      // Sunday 13 – Saturday 19 holds Wednesday the 16th: Monday 14 –
      // Sunday 20. Its start day would give Monday 7 – Sunday 13.
      expect(ready(bloc).timeframe.start, day(2026, 12, 14));
      expect(ready(bloc).timeframe.end, day(2026, 12, 20));
    });

    test('a moved week start re-anchors a past week on its fourth day; a '
        'month stays', () async {
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);
      bloc.add(const ChecksStepped(-1));
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 11, 16));

      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      // Monday 16 – Sunday 22 holds Thursday the 19th: Sunday 15 – 21.
      expect(ready(bloc).timeframe.start, day(2026, 11, 15));

      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      final november = ready(bloc).timeframe;
      expect(november.start, day(2026, 11, 1));
      await settings.setCalendarWeekStart(CalendarWeekStart.saturday);
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe, november);
      expect(ready(bloc).appearance.weekStart, CalendarWeekStart.saturday);
    });

    test(
      'a fold that throws restores the last list and undoes the step',
      () async {
        final service = _RecordingService();
        final bloc = build(service);
        addTearDown(bloc.close);
        final states = await openReady(bloc);
        final shown = ready(bloc);

        service.failWith = StateError('boom');
        bloc.add(const ChecksStepped(-1));
        await pumpEventQueue();
        expect(states.last, shown);
        expect(states[states.length - 2], isA<ChecksFolding>());

        service.failWith = null;
        bloc.add(const ChecksStepped(-1));
        await pumpEventQueue();
        expect(
          ready(bloc).timeframe,
          thisWeek.stepped(-1),
          reason: 'the step starts from the week restored',
        );
      },
    );

    test(
      'nothing is emitted after close, a fold or a slice in flight',
      () async {
        final service = _RecordingService();
        final bloc = build(service, slice: CheckMetrics.readSlice);
        final states = await openReady(bloc);
        frames.hold = true;
        loadCalendar(loaded.copyWith(occurrenceRevision: 1));
        await pumpEventQueue();
        expect(bloc.state, isA<ChecksFolding>());
        final count = states.length;
        final listings = service.listings;

        final closing = bloc.close();
        await frames.release();
        await closing;
        await pumpEventQueue();
        expect(bloc.isClosed, isTrue);
        expect(states, hasLength(count));
        expect(service.listings, listings);
      },
    );
  });

  group('the streaks (AX)', () {
    test(
      'a slice long enough reads every streak before the one Ready',
      () async {
        final service = _RecordingService();
        final bloc = build(service);
        addTearDown(bloc.close);
        final states = await openReady(bloc);
        expect(states.map((s) => s.runtimeType), [
          ChecksLoading,
          ChecksFolding,
          ChecksReady,
        ]);
        expect(ready(bloc).streaksPending, isFalse);
        expect(ready(bloc).summaries.single.streak, streakOf(weekly));
        expect(streakOf(weekly), greaterThan(100), reason: 'three years kept');
      },
    );

    test('a slice too short: pending first, whole frames later; never a '
        'partial count', () async {
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      loadCalendar();
      final states = <ChecksState>[];
      bloc.stream.listen(states.add);
      frames.hold = true;
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      await frames.release();

      expect(ready(bloc).streaksPending, isTrue);
      expect(ready(bloc).summaries.single.streak, 0);
      expect(service.summaryReads, ['weekly']);
      expect(service.streakReads, isEmpty, reason: 'the list took the slice');

      await frames.release();
      await frames.release();
      expect(ready(bloc).streaksPending, isTrue, reason: 'a year at a time');
      expect(service.streakReads, hasLength(2));

      await frames.release();
      expect(ready(bloc).streaksPending, isFalse);
      expect(ready(bloc).summaries.single.streak, streakOf(weekly));
      expect(service.streakReads, hasLength(3));
      expect(
        [
          for (final s in states.whereType<ChecksReady>())
            s.summaries.single.streak,
        ],
        [0, streakOf(weekly)],
        reason: 'the slice that read nothing whole emits an equal state',
      );
    });

    test('a refold keeps the streak shown until its read is whole', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      final whole = streakOf(weekly);
      expect(ready(bloc).summaries.single.streak, whole);

      frames.hold = true;
      loadCalendar(loaded.copyWith(presenceRevision: 1));
      await pumpEventQueue();
      final before = states.length;
      await frames.release();
      final refolded = states.skip(before).whereType<ChecksReady>().first;
      expect(refolded.streaksPending, isTrue);
      expect(refolded.summaries.single.streak, whole);

      await frames.release();
      await frames.release();
      expect(ready(bloc).streaksPending, isTrue);
      expect(ready(bloc).summaries.single.streak, whole);
      await frames.release();
      expect(ready(bloc).streaksPending, isFalse);
      expect(ready(bloc).summaries.single.streak, whole);
    });

    test('an edited check starts from none, not from its old streak', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      frames.hold = true;
      final edited = weekly.copyWith(rules: const [CheckRule(target: 2)]);
      seed([edited]);
      await pumpEventQueue();
      final before = states.length;
      await frames.release();
      final refolded = states.skip(before).whereType<ChecksReady>().first;
      expect(refolded.streaksPending, isTrue);
      expect(refolded.summaries.single.streak, 0);
    });

    test(
      'a step during the read reads nothing more for the running week',
      () async {
        final service = _RecordingService();
        final bloc = build(service, slice: CheckMetrics.readSlice);
        addTearDown(bloc.close);
        loadCalendar();
        frames.hold = true;
        bloc.add(const ChecksOpened());
        await pumpEventQueue();
        await frames.release();
        expect(ready(bloc).streaksPending, isTrue);
        final reads = service.streakReads.length;

        bloc.add(const ChecksStepped(-1));
        await pumpEventQueue();
        expect(bloc.state, isA<ChecksFolding>());
        await frames.release();
        await frames.release();

        expect(ready(bloc).timeframe, thisWeek.stepped(-1));
        expect(ready(bloc).streaksPending, isFalse);
        expect(ready(bloc).summaries.single.streak, 0);
        expect(service.streakReads, hasLength(reads));
      },
    );

    test(
      'a slice queued by an older fold reads nothing for the newer one',
      () async {
        final service = _RecordingService();
        final bloc = build(service, slice: CheckMetrics.readSlice);
        addTearDown(bloc.close);
        loadCalendar();
        frames.hold = true;
        bloc.add(const ChecksOpened());
        await pumpEventQueue();
        await frames.release();
        expect(ready(bloc).streaksPending, isTrue);
        expect(frames.waiting, 1, reason: 'the next slice waits for a frame');

        loadCalendar(loaded.copyWith(occurrenceRevision: 1));
        await pumpEventQueue();
        final reads = (service.summaryReads.length, service.streakReads.length);
        // Ends the old slice's frame and the refold's together: the refold
        // reads its first slice — its list — and the old slice must read
        // nothing.
        await frames.release();
        expect(
          (service.summaryReads.length, service.streakReads.length),
          (reads.$1 + 1, reads.$2),
        );
        expect(ready(bloc).streaksPending, isTrue);
      },
    );

    test(
      'no streak on a past timeframe, nor for a paused or blocked check',
      () async {
        final paused = check('paused', enabled: false);
        final blocked = check(
          'blocked',
          rule: const CheckRule(categoryIds: {'gone'}),
        );
        seed([weekly, paused, blocked]);
        final service = _RecordingService();
        final bloc = build(service);
        addTearDown(bloc.close);
        await openReady(bloc);
        expect(service.streakReads.toSet(), {'weekly'});
        final byId = {for (final s in ready(bloc).summaries) s.check.id: s};
        expect(byId['weekly']!.streak, greaterThan(0));
        expect(byId['paused']!.streak, 0);
        expect(byId['blocked']!.streak, 0);

        service.streakReads.clear();
        bloc.add(const ChecksStepped(-1));
        await pumpEventQueue();
        expect(service.streakReads, isEmpty);
        expect(ready(bloc).summaries.map((s) => s.streak), [0, 0, 0]);
      },
    );
  });

  group('a pattern spent by a streak read (AW)', () {
    // A one-off a day since 1 October, each with a text the pattern runs
    // out of budget on: four in the running week, past the limit over the
    // year the streak reads.
    final logs = List<CalendarEvent>.unmodifiable([
      for (var i = 0; !day(2026, 10, 1 + i).isAfter(today); i++)
        CalendarEvent(
          id: 'log$i',
          title: 'Log',
          categoryId: 'gym',
          startDate: day(2026, 10, 1 + i),
          description: '${'1' * 1000}$i',
        ),
    ]);
    final logged = CalendarPageLoaded(
      allEvents: logs,
      focusedDay: today,
      selectedDay: today,
    );
    // At most 5: a week of texts with no value totals 0 and reads as kept,
    // so the streak walks back through every week of the year.
    final slow = check(
      'slow',
      rule: const CheckRule(
        measure: CheckMeasure.number,
        number: CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(\d).*x|(\d)',
        ),
        comparison: CheckComparison.atMost,
        target: 5,
      ),
    );

    test(
      'in the fold\'s own slice: the one Ready already shows it stopped',
      () async {
        seed([weekly, slow]);
        final bloc = build(_RecordingService());
        addTearDown(bloc.close);
        final states = await openReady(bloc, calendarState: logged);
        final readies = states.whereType<ChecksReady>().toList();
        expect(readies, hasLength(1));
        final byId = {for (final s in readies.single.summaries) s.check.id: s};
        expect(byId['slow']!.block, CheckBlock.slowPattern);
        expect(byId['weekly']!.streak, greaterThan(0));
      },
    );

    test('in a later slice: the next Ready shows it stopped', () async {
      seed([weekly, slow]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await openReady(bloc, calendarState: logged);
      final readies = states.whereType<ChecksReady>().toList();
      expect(readies.first.streaksPending, isTrue);
      expect(readies.first.summaries.last.block, isNull, reason: 'four texts');
      expect(readies.last.summaries.last.block, CheckBlock.slowPattern);
      expect(readies.last.streaksPending, isFalse);
      expect(
        states.skipWhile((s) => s is! ChecksReady).whereType<ChecksFolding>(),
        isEmpty,
        reason: 'read again from its first check, the list stays on screen',
      );
    });

    group('asks an alert pass', () {
      const on = CheckNotice(on: true, offset: 1, minute: 540);
      final asked = <AlertReconcileReason>[];
      late CalendarChecksBloc bloc;

      setUp(() {
        asked.clear();
        bloc = build(
          _RecordingService(),
          reconcile: (reason) async => asked.add(reason),
        );
      });

      tearDown(() => bloc.close());

      test(
        'once while a check notifies, and not again on the next fold',
        () async {
          seed([weekly.copyWith(result: on), slow]);

          await openReady(bloc, calendarState: logged);
          expect(
            ready(bloc).summaries.last.block,
            CheckBlock.slowPattern,
            reason: 'the pattern was spent during the read',
          );
          expect(asked, [AlertReconcileReason.eventChanged]);

          bloc.add(const ChecksStoreChanged());
          await pumpEventQueue();
          expect(asked, hasLength(1));
        },
      );

      test('never while no check notifies', () async {
        seed([weekly, slow]);

        await openReady(bloc, calendarState: logged);
        expect(ready(bloc).summaries.last.block, CheckBlock.slowPattern);
        expect(asked, isEmpty);
      });
    });
  });

  group('a pattern spent before the list bloc was built', () {
    const pattern = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d).*x|(\d)',
    );
    final asked = <AlertReconcileReason>[];
    late CalendarChecksBloc bloc;

    setUp(() {
      final reader = CheckNumberReader.of(pattern);
      for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
        reader.read('${'1' * 1000}$i');
      }
      asked.clear();
      bloc = build(
        _RecordingService(),
        reconcile: (reason) async => asked.add(reason),
      );
    });

    tearDown(() => bloc.close());

    test('asks no alert pass on its first fold', () async {
      expect(CheckNumberReader.spentRevision, greaterThan(0));
      seed([weekly.copyWith(result: const CheckNotice(on: true))]);

      await openReady(bloc);

      expect(asked, isEmpty);
    });

    test(
      'forgiven, asks one on the next fold while a check notifies',
      () async {
        seed([weekly.copyWith(result: const CheckNotice(on: true))]);
        await openReady(bloc);
        expect(asked, isEmpty);

        final spent = CheckNumberReader.spentRevision;
        CheckNumberReader.of(pattern).forgive();
        expect(CheckNumberReader.spentRevision, spent + 1);
        bloc.add(const ChecksStoreChanged());
        await pumpEventQueue();

        expect(asked, [AlertReconcileReason.eventChanged]);
      },
    );
  });

  // A text on three days of each of the last two weeks, read by a pattern:
  // under a slice of one read, a slice scans one text it has not read
  // before, so each of those weeks takes three slices to list.
  final notes = List<CalendarEvent>.unmodifiable([
    for (final d in [
      day(2026, 11, 24),
      day(2026, 11, 25),
      day(2026, 11, 26),
      day(2026, 12, 1),
      day(2026, 12, 2),
      day(2026, 12, 3),
    ])
      CalendarEvent(
        id: 'run-${d.month}-${d.day}',
        title: 'Run',
        categoryId: 'gym',
        startDate: d,
        description: 'ran ${d.day} km',
      ),
  ]);
  final noted = CalendarPageLoaded(
    allEvents: notes,
    focusedDay: today,
    selectedDay: today,
  );
  final distance = check(
    'distance',
    rule: const CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)'),
      target: 5,
    ),
  );

  /// Opens [bloc] over [noted] with every frame held, then ends the fold's
  /// own frame: its first slice has run.
  Future<List<ChecksState>> openHeld(CalendarChecksBloc bloc) async {
    loadCalendar(noted);
    final states = <ChecksState>[];
    bloc.stream.listen(states.add);
    frames.hold = true;
    bloc.add(const ChecksOpened());
    await pumpEventQueue();
    await frames.release();
    return states;
  }

  /// [openHeld], then the frames the week's list still needs.
  Future<List<ChecksState>> landWeek(CalendarChecksBloc bloc) async {
    final states = await openHeld(bloc);
    await frames.release();
    await frames.release();
    expect(ready(bloc).timeframe, thisWeek);
    expect(ready(bloc).streaksPending, isTrue);
    return states;
  }

  /// Ends frames until a list is shown, a bounded number of times.
  Future<void> releaseUntilReady(CalendarChecksBloc bloc) async {
    for (var i = 0; i < 200 && bloc.state is! ChecksReady; i++) {
      await frames.release();
    }
  }

  /// Lets an unheld bloc read every streak.
  Future<void> settle(CalendarChecksBloc bloc) async {
    for (var i = 0; i < 50 && ready(bloc).streaksPending; i++) {
      await pumpEventQueue();
    }
    expect(ready(bloc).streaksPending, isFalse);
  }

  Future<String?> storedScale() =>
      db.userSettingsDao.getValue(SettingsKeys.checksScale);

  group('the list in slices (AZ)', () {
    test('a list that needs three slices stays on Folding and lands '
        'once', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await openHeld(bloc);
      expect(bloc.state, isA<ChecksFolding>());
      expect((bloc.state as ChecksFolding).previous, isNull);
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      await frames.release();

      expect(states.map((s) => s.runtimeType), [
        ChecksLoading,
        ChecksFolding,
        ChecksReady,
      ]);
      expect(service.summaryReads, ['distance', 'distance', 'distance']);
      final whole = CalendarCheckReportService().summary(
        distance,
        thisWeek,
        CheckReportInput(
          events: notes,
          today: today,
          weekStart: CalendarWeekStart.monday,
        ),
        listed: [distance],
      );
      expect(ready(bloc).summaries.single, whole);
      expect(ready(bloc).streaksPending, isTrue);
    });

    test('a step between two list slices lands on the stepped week; the old '
        'run reads nothing more', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await openHeld(bloc);
      expect(bloc.state, isA<ChecksFolding>());

      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      final lastWeek = thisWeek.stepped(-1);
      expect((bloc.state as ChecksFolding).timeframe, lastWeek);
      final reads = service.summaryReads.length;
      // Ends the old run's frame and the step's together: the step's fold
      // reads its first slice, and the old run's queued slice reads nothing.
      await frames.release();
      expect(service.summaryReads, hasLength(reads + 1));

      await releaseUntilReady(bloc);
      expect(ready(bloc).timeframe, lastWeek);
      expect(states.whereType<ChecksReady>().map((s) => s.timeframe), [
        lastWeek,
      ]);
    });

    test('a later slice that throws, on the first list: Loading on the '
        'timeframe, and the next resume lists', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await openHeld(bloc);
      expect(bloc.state, isA<ChecksFolding>());

      service.failWith = StateError('boom');
      await frames.release();
      expect(bloc.state, ChecksLoading(timeframe: thisWeek));
      expect(frames.waiting, 0, reason: 'the run stopped');

      service.failWith = null;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      await releaseUntilReady(bloc);
      expect(ready(bloc).timeframe, thisWeek);
      expect(ready(bloc).summaries.single.check, distance);
    });

    test('a pattern spent while the list is read lists again: a check '
        'listed before it shows stopped too', () async {
      // One pattern, two checks: the first starts late and reads eleven
      // texts it runs out on; the second reads on from October and spends
      // the pattern at the sixteenth, after the first was listed judged.
      final slowRule = CheckRule(
        measure: CheckMeasure.number,
        number: const CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(\d).*x|(\d)',
        ),
        comparison: CheckComparison.atMost,
        target: 5,
      );
      final lateStart = check(
        'late',
        rule: slowRule,
      ).copyWith(start: CheckStart.date, startDay: day(2026, 11, 25));
      final early = check('early', rule: slowRule);
      seed([lateStart, early]);
      await settings.setCalendarChecksScale(CheckScale.year);
      final logs = List<CalendarEvent>.unmodifiable([
        for (var i = 0; !day(2026, 10, 1 + i).isAfter(today); i++)
          CalendarEvent(
            id: 'log$i',
            title: 'Log',
            categoryId: 'gym',
            startDate: day(2026, 10, 1 + i),
            description: '${'1' * 1000}$i',
          ),
      ]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      loadCalendar(
        CalendarPageLoaded(
          allEvents: logs,
          focusedDay: today,
          selectedDay: today,
        ),
      );
      final states = <ChecksState>[];
      bloc.stream.listen(states.add);
      frames.hold = true;
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      await releaseUntilReady(bloc);

      final readies = states.whereType<ChecksReady>().toList();
      expect(readies, hasLength(1));
      expect(readies.single.summaries.map((s) => s.block), [
        CheckBlock.slowPattern,
        CheckBlock.slowPattern,
      ]);
    });

    test('nothing is emitted after close while a list is read', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      final states = await openHeld(bloc);
      expect(bloc.state, isA<ChecksFolding>());
      expect(frames.waiting, 1);
      final count = (states.length, service.summaryReads.length);

      final closing = bloc.close();
      await frames.release();
      await closing;
      await pumpEventQueue();
      expect((states.length, service.summaryReads.length), count);
    });
  });

  // `Bloc.close` refuses `add` from its first step, where `Bloc.isClosed`
  // already answers true (it reads the event controller): a frame or a
  // stream that reaches the bloc before the close has finished adds nothing.
  group('a close that a frame or a stream crosses', () {
    /// Closes [bloc] without awaiting it, lets [cross] run in the same turn,
    /// then awaits the close: nothing throws and no state follows.
    Future<void> closeCrossedBy(
      CalendarChecksBloc bloc,
      List<ChecksState> states,
      Future<void> Function() cross,
    ) async {
      final count = states.length;
      final closing = bloc.close();
      final crossing = cross();
      await closing;
      await crossing;
      await pumpEventQueue();
      expect(states, hasLength(count));
      expect(bloc.isClosed, isTrue);
    }

    test('a slice\'s frame that ends as the close begins', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      final states = await openHeld(bloc);
      expect(bloc.state, isA<ChecksFolding>());
      expect(frames.waiting, 1, reason: 'a slice waits for its frame');
      await closeCrossedBy(bloc, states, frames.release);
    });

    test('a slice\'s frame that fails as the close begins', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      final states = await openHeld(bloc);
      expect(frames.waiting, 1);
      await closeCrossedBy(
        bloc,
        states,
        () => frames.fail(StateError('no frame')),
      );
    });

    test('a calendar state delivered after the close began', () async {
      final bloc = build(_RecordingService());
      final states = await openReady(bloc);
      await closeCrossedBy(bloc, states, () async {
        loadCalendar(
          CalendarPageLoaded(
            allEvents: const [],
            focusedDay: today,
            selectedDay: today,
          ),
        );
      });
    });

    test('a store change delivered after the close began', () async {
      final bloc = build(_RecordingService());
      final states = await openReady(bloc);
      await closeCrossedBy(bloc, states, () async {
        seed([weekly, check('another')]);
      });
    });
  });

  group('the scale is stored when its list lands', () {
    test('not while the list is read; once it has landed', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await landWeek(bloc);

      bloc.add(const ChecksScalePicked(CheckScale.year));
      await pumpEventQueue();
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      expect(await storedScale(), isNull);
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      expect(await storedScale(), isNull);
      await frames.release();
      expect(ready(bloc).scale, CheckScale.year);
      expect(await storedScale(), 'year');
    });

    test('a step before its list lands: stored once, when the stepped list '
        'of that scale lands', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await landWeek(bloc);

      bloc.add(const ChecksScalePicked(CheckScale.year));
      await pumpEventQueue();
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(bloc.state, isA<ChecksFolding>());
      expect(await storedScale(), isNull);
      await releaseUntilReady(bloc);
      expect(ready(bloc).timeframe.start, day(2025, 1, 1));
      expect(await storedScale(), 'year');

      // Once: a value written after it stays through the next lists.
      await db.userSettingsDao.setValue(SettingsKeys.checksScale, 'month');
      await frames.release();
      bloc.add(const ChecksStepped(1));
      await pumpEventQueue();
      await releaseUntilReady(bloc);
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe.start, day(2026, 1, 1));
      expect(await storedScale(), 'month');
    });

    test('a later pick replaces it: only the second is stored', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await landWeek(bloc);

      bloc.add(const ChecksScalePicked(CheckScale.year));
      await pumpEventQueue();
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(await storedScale(), isNull);
      await releaseUntilReady(bloc);
      expect(ready(bloc).scale, CheckScale.month);
      expect(await storedScale(), 'month');
    });

    test('the month then the week, queued behind a held fold: the week '
        'lands last and is stored (RC4)', () async {
      seed([distance]);
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await landWeek(bloc);

      // The page sends every pick: the week is not refused for being the
      // scale on screen while the month is still queued.
      bloc
        ..add(const ChecksStepped(-1))
        ..add(const ChecksScalePicked(CheckScale.month))
        ..add(const ChecksScalePicked(CheckScale.week));
      await pumpEventQueue();
      expect(bloc.state, isA<ChecksFolding>());
      await releaseUntilReady(bloc);
      expect(ready(bloc).timeframe, thisWeek);
      expect(await storedScale(), 'week');
    });

    test(
      'a pick of the scale it is on folds nothing and stores nothing',
      () async {
        final service = _RecordingService();
        final bloc = build(service);
        addTearDown(bloc.close);
        final states = await openReady(bloc);
        final count = (states.length, service.listings);

        bloc.add(const ChecksScalePicked(CheckScale.week));
        await pumpEventQueue();
        expect((states.length, service.listings), count);
        expect(await storedScale(), isNull);
      },
    );

    test('never when a slice of its fold threw', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await landWeek(bloc);
      final week = ready(bloc);

      bloc.add(const ChecksScalePicked(CheckScale.year));
      await pumpEventQueue();
      await frames.release();
      expect(bloc.state, isA<ChecksFolding>());
      service.failWith = StateError('boom');
      await frames.release();
      expect(ready(bloc).timeframe, thisWeek);
      expect(ready(bloc).summaries, week.summaries);
      expect(ready(bloc).streaksPending, isFalse);
      expect(states.last, isA<ChecksReady>());
      expect(await storedScale(), isNull);
    });

    test('never when its fold threw at once', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await openReady(bloc);

      service.failWith = StateError('boom');
      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(ready(bloc).timeframe, thisWeek);
      expect(await storedScale(), isNull);

      // The next list lands on the week the failure put back: the pick is
      // dropped, never stored late.
      service.failWith = null;
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(ready(bloc).timeframe, thisWeek.stepped(-1));
      expect(await storedScale(), isNull);
    });
  });

  group('the streak a row keeps', () {
    test('◄ then ►: the running week shows the streak read before while its '
        'read is pending', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await openReady(bloc);
      await settle(bloc);
      final whole = streakOf(weekly);
      expect(ready(bloc).summaries.single.streak, whole);

      frames.hold = true;
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).timeframe, thisWeek.stepped(-1));
      expect(ready(bloc).summaries.single.streak, 0);

      bloc.add(const ChecksStepped(1));
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).timeframe, thisWeek);
      expect(ready(bloc).streaksPending, isTrue);
      expect(ready(bloc).summaries.single.streak, whole);
    });

    test('a rename keeps it', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await openReady(bloc);
      await settle(bloc);
      final whole = streakOf(weekly);

      frames.hold = true;
      seed([weekly.copyWith(name: 'Gym')]);
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).summaries.single.check.name, 'Gym');
      expect(ready(bloc).streaksPending, isTrue);
      expect(ready(bloc).summaries.single.streak, whole);
    });

    test('a check gone from the store and back starts from none', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await openReady(bloc);
      await settle(bloc);

      frames.hold = true;
      seed(const []);
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).empty, isTrue);
      seed([weekly]);
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).streaksPending, isTrue);
      expect(ready(bloc).summaries.single.streak, 0);
    });
  });

  group('a fold that throws', () {
    test('on a new day: Loading on the new week, and the next resume lists '
        'it', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await openReady(bloc);
      final newWeek = CheckTimeframe.holding(
        CheckScale.week,
        day(2026, 12, 7),
        weekStart: DateTime.monday,
      );

      service.failWith = StateError('boom');
      bloc.add(ChecksDayChanged(DateTime(2026, 12, 7, 6)));
      await pumpEventQueue();
      expect(bloc.state, ChecksLoading(timeframe: newWeek));

      service.failWith = null;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe, newWeek);
      expect(ready(bloc).today, day(2026, 12, 7));
    });

    test('after a week start change: Loading on the re-anchored week, and '
        'the next resume lists it', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await openReady(bloc);
      final sundayWeek = CheckTimeframe.holding(
        CheckScale.week,
        today,
        weekStart: DateTime.sunday,
      );

      service.failWith = StateError('boom');
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(bloc.state, ChecksLoading(timeframe: sundayWeek));

      service.failWith = null;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe, sundayWeek);
    });

    test('a first fold that throws stays on Loading; the next resume '
        'lists', () async {
      final service = _RecordingService()..failWith = StateError('boom');
      final bloc = build(service);
      addTearDown(bloc.close);
      loadCalendar();
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      expect(bloc.state, ChecksLoading(timeframe: thisWeek));

      service.failWith = null;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(ready(bloc).timeframe, thisWeek);
    });

    test('a frame wait that throws in a fold: never left on Folding', () async {
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      frames.failWith = StateError('no frame');
      loadCalendar();
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      expect(bloc.state, ChecksLoading(timeframe: thisWeek));

      frames.failWith = null;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      final shown = ready(bloc);

      frames.failWith = StateError('no frame');
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(bloc.state, shown, reason: 'the list and its week come back');
    });

    test('a frame wait that throws before a slice: the run stops, no longer '
        'pending', () async {
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      loadCalendar();
      frames.hold = true;
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      await frames.release();
      expect(ready(bloc).streaksPending, isTrue);

      await frames.fail(StateError('no frame'));
      expect(ready(bloc).streaksPending, isFalse);
      expect(ready(bloc).timeframe, thisWeek);
      expect(service.streakReads, isEmpty);
      expect(frames.waiting, 0);
    });
  });

  group('the store and the settings', () {
    test('a new day after a database switch waits for the new store', () async {
      var now = DateTime(2026, 12, 3, 10);
      final bloc = build(
        _RecordingService(),
        checks: CalendarCheckService.forTesting(db),
        now: () => now,
      );
      addTearDown(bloc.close);
      await openReady(bloc);

      final counter = StatementCounter();
      final other = await openTestDatabase(interceptor: counter);
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();
      await pumpEventQueue();
      final store = Completer<void>();
      counter.onStatement = (_, _) => store.future;
      final loading = CalendarCheckService.forTesting(other);

      now = DateTime(2026, 12, 7, 6);
      bloc.askAgain();
      await pumpEventQueue();
      expect(ready(bloc).today, today, reason: 'the new store is asked first');

      store.complete();
      await loading;
      await pumpEventQueue();
      expect(ready(bloc).today, day(2026, 12, 7));
    });

    /// A draft with no id: a save creates it.
    CalendarCheck cardio() => CalendarCheck(
      id: '',
      name: 'Cardio',
      rules: const [CheckRule(target: 3)],
      createdAt: today,
    );

    test('a write after a database switch, with no resume between, goes '
        'through the new database\'s store', () async {
      final bloc = build(
        _RecordingService(),
        checks: CalendarCheckService.forTesting(db),
      );
      addTearDown(bloc.close);
      await openReady(bloc);

      final other = await openTestDatabase();
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();
      await pumpEventQueue();
      await CalendarCheckService.forTesting(other);

      final done = _Answer();
      bloc.add(ChecksSaveRequested(cardio(), done: done));
      expect(await done.future, isTrue);
      expect(done.completions, 1);
      expect((await other.calendarCheckDao.getAll()).map((row) => row.name), [
        'Cardio',
      ]);
      expect(await db.calendarCheckDao.getAll(), isEmpty);
    });

    test('with no store seeded a switch is not followed, and a write is '
        'still refused', () async {
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);

      final other = await openTestDatabase();
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();
      await pumpEventQueue();
      await CalendarCheckService.forTesting(other);

      final done = _Answer();
      bloc.add(ChecksSaveRequested(cardio(), done: done));
      expect(await done.future, isFalse);
      expect(done.completions, 1);
      expect(await other.calendarCheckDao.getAll(), isEmpty);
    });

    test('the timeframe is titled before the store has answered', () async {
      final store = Completer<CalendarCheckService>();
      final bloc = build(_RecordingService(), checks: store.future);
      addTearDown(bloc.close);
      loadCalendar();
      bloc.add(const ChecksOpened());
      await pumpEventQueue();
      expect(bloc.state, ChecksLoading(timeframe: thisWeek));

      store.completeError(StateError('closed'));
      await pumpEventQueue();
      expect(bloc.state, isA<ChecksReady>());
    });

    test('a checks store that fails lists what the facade holds', () async {
      final bloc = build(
        _RecordingService(),
        checks: Future<CalendarCheckService>.error(StateError('no store')),
      );
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).summaries.single.check, weekly);
    });

    test('a settings read that fails opens on the week', () async {
      final counter = StatementCounter();
      final broken = await openTestDatabase(interceptor: counter);
      addTearDown(broken.close);
      SettingsService.reset();
      final unreadable = SettingsService.forTesting(broken);
      await unreadable.setCalendarChecksScale(CheckScale.month);
      counter.onStatement = (_, _) => Future.error(StateError('unreadable'));

      final bloc = build(_RecordingService(), settingsFrom: unreadable);
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).timeframe, thisWeek);
    });

    test('a burst of calendar states behind a fold lists once', () async {
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await openReady(bloc);
      final before = service.listings;

      frames.hold = true;
      loadCalendar(loaded.copyWith(occurrenceRevision: 1));
      await pumpEventQueue();
      expect(bloc.state, isA<ChecksFolding>());
      loadCalendar(loaded.copyWith(occurrenceRevision: 2));
      loadCalendar(loaded.copyWith(occurrenceRevision: 3));
      await pumpEventQueue();
      await frames.release();
      await frames.release();
      await frames.release();
      expect(service.listings, before + 2, reason: 'the first, then the burst');
      expect(frames.waiting, 0);
    });
  });

  group('the fold key lists again when one field moves', () {
    /// Opens a page, moves one thing, resumes, and counts the lists.
    Future<void> listsAgainAfter(
      FutureOr<void> Function() move, {
      CheckScale scale = CheckScale.week,
    }) async {
      await settings.setCalendarChecksScale(scale);
      final service = _RecordingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await openReady(bloc);
      final before = service.listings;
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(service.listings, before, reason: 'nothing moved yet');

      await move();
      bloc.add(const ChecksResumed());
      await pumpEventQueue();
      expect(service.listings, before + 1);
    }

    test(
      'the week start alone, on a month',
      () => listsAgainAfter(
        () => settings.setCalendarWeekStart(CalendarWeekStart.sunday),
        scale: CheckScale.month,
      ),
    );

    test(
      'the categories\' revision',
      () => listsAgainAfter(
        () => CalendarCategories.updateCache(CalendarCategories.all),
      ),
    );

    test(
      'the holidays\' revision',
      () => listsAgainAfter(PublicHolidays.resetCache),
    );

    test(
      'the profiles\' revision',
      () => listsAgainAfter(CategoryProfiles.resetCache),
    );

    test(
      'the membership revision',
      () => listsAgainAfter(
        () => loadCalendar(loaded.copyWith(membershipRevision: 1)),
      ),
    );

    test('the spent revision', () {
      return listsAgainAfter(() {
        final reader = CheckNumberReader.of(
          const CheckNumber(
            mode: CheckNumberMode.pattern,
            key: r'(\d).*x|(\d)',
          ),
        );
        expect(reader.read('1' * 1000).ranOut, isTrue);
        final spent = CheckNumberReader.spentRevision;
        reader.forgive();
        expect(CheckNumberReader.spentRevision, spent + 1);
      });
    });
  });

  group('writes (AM)', () {
    late CalendarCheckService store;
    late _Transitions transitions;
    late BlocObserver observer;

    setUp(() async {
      observer = Bloc.observer;
      transitions = _Transitions();
      Bloc.observer = transitions;
      store = await CalendarCheckService.forTesting(db);
    });

    tearDown(() => Bloc.observer = observer);

    CalendarCheck draft(
      String name, {
      CheckRule rule = const CheckRule(target: 3),
    }) => CalendarCheck(id: '', name: name, rules: [rule], createdAt: today);

    /// Hands [bloc] one write, waits for its answer and the relist it
    /// queued, and proves the answer came exactly once, never as an error.
    Future<bool> answer(
      CalendarChecksBloc bloc,
      ChecksEvent Function(Completer<bool> done) request,
    ) async {
      final done = _Answer();
      bloc.add(request(done));
      final written = await done.future;
      await pumpEventQueue();
      expect(done.completions, 1, reason: 'answered exactly once');
      expect(done.errors, 0);
      return written;
    }

    List<String> listed(CalendarChecksBloc bloc) => [
      for (final summary in ready(bloc).summaries) summary.check.name,
    ];

    /// What is logged from here on, for this case.
    List<String> captureLog() {
      final before = debugPrint;
      final lines = <String>[];
      debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
      addTearDown(() => debugPrint = before);
      return lines;
    }

    test('a check with no id is created and relists through the store\'s '
        'change, the write emitting nothing', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);
      expect(ready(bloc).empty, isTrue);
      transitions.all.clear();

      final written = await answer(
        bloc,
        (done) => ChecksSaveRequested(draft('Cardio'), done: done),
      );
      expect(written, isTrue);
      expect(CalendarChecks.all.single.name, 'Cardio');
      expect(CalendarChecks.all.single.id, isNotEmpty);
      expect(listed(bloc), ['Cardio']);
      expect(
        transitions.all.where((t) => t.event is ChecksSaveRequested),
        isEmpty,
      );
      expect(
        transitions.all.where((t) => t.event is ChecksStoreChanged),
        isNotEmpty,
      );
    });

    test('an edit lands in place: the switch and the position stay as '
        'stored', () async {
      final first = (await store.create(draft('First')))!;
      final second = (await store.create(draft('Second')))!;
      await store.setEnabled(first.id, false);
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      final written = await answer(
        bloc,
        (done) => ChecksSaveRequested(
          first.copyWith(name: 'Renamed', enabled: true, sortOrder: 99),
          done: done,
        ),
      );
      expect(written, isTrue);
      final stored = CalendarChecks.byId(first.id)!;
      expect(stored.name, 'Renamed');
      expect(stored.enabled, isFalse);
      expect(stored.sortOrder, first.sortOrder);
      expect(CalendarChecks.all.map((c) => c.id), [first.id, second.id]);
      expect(
        ready(bloc).summaries.map((s) => s.check),
        containsAll([stored, second]),
      );
    });

    test('a save equal to the live check writes nothing and answers '
        'true', () async {
      final made = (await store.create(draft('Cardio')))!;
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);
      final rows = await db.calendarCheckDao.getAll();

      final written = await answer(
        bloc,
        (done) => ChecksSaveRequested(made, done: done),
      );
      expect(written, isTrue);
      expect(await db.calendarCheckDao.getAll(), rows);
    });

    test('an id that is not live is refused, and nothing is '
        'written', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      final written = await answer(
        bloc,
        (done) => ChecksSaveRequested(check('ghost'), done: done),
      );
      expect(written, isFalse);
      expect(await db.calendarCheckDao.getAll(), isEmpty);
      expect(CalendarChecks.all, isEmpty);
    });

    // An editor's Save lands on the check as the store holds it when this
    // bloc reaches it, carrying only what its user changed (EH).
    group('an edit with its base (EH)', () {
      /// What another device wrote, stored past the service as a merge
      /// stores it, then the reload a pull's apply hooks run.
      Future<void> pull(
        String id,
        CalendarChecksCompanion Function() row,
      ) async {
        await db.calendarCheckDao.upsertCheck(row().copyWith(id: Value(id)));
        await store.reload();
        await pumpEventQueue();
      }

      CalendarChecksCompanion payloadOf(CalendarCheck check) =>
          CalendarChecksCompanion(
            name: Value(check.name),
            payload: Value(check.encodePayload()),
          );

      test('two editors on one check, the older saved last: the newer one\'s '
          'edit of another field stands (P2)', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);

        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(name: 'Legs'),
              base: opened,
              done: done,
            ),
          ),
          isTrue,
        );
        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(period: TargetPeriod.month),
              base: opened,
              done: done,
            ),
          ),
          isTrue,
        );
        final stored = CalendarChecks.byId(opened.id)!;
        expect(stored.name, 'Legs');
        expect(stored.period, TargetPeriod.month);
        expect(listed(bloc), ['Legs']);
      });

      test('a period left out while the editor stood open stays left out '
          '(F5)', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        final lastWeek = day(2026, 11, 23);

        // The period sheet's press: what is wanted, never a copy (EI).
        final leftOut = Completer<CheckLeaveOutOutcome>();
        bloc.add(
          ChecksLeaveOutRequested(
            opened.id,
            start: lastWeek,
            end: day(2026, 11, 29),
            leaveOut: true,
            kind: TargetPeriod.week,
            done: leftOut,
          ),
        );
        expect(await leftOut.future, CheckLeaveOutOutcome.written);
        await pumpEventQueue();
        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(name: 'Legs'),
              base: opened,
              done: done,
            ),
          ),
          isTrue,
        );
        final stored = CalendarChecks.byId(opened.id)!;
        expect(stored.excused, {lastWeek});
        expect(stored.name, 'Legs');
      });

      test('a rename pulled while the editor is open, saved with another '
          'field changed: both stand', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);

        await pull(
          opened.id,
          () => const CalendarChecksCompanion(name: Value('Remote')),
        );
        expect(listed(bloc), ['Remote']);
        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(match: CheckMatch.any),
              base: opened,
              done: done,
            ),
          ),
          isTrue,
        );
        final stored = CalendarChecks.byId(opened.id)!;
        expect(stored.name, 'Remote');
        expect(stored.match, CheckMatch.any);
      });

      test('nothing is written when the landing equals the store, and the '
          'answer is an unchanged save\'s', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        await pull(
          opened.id,
          () => payloadOf(
            opened.copyWith(name: 'Legs', period: TargetPeriod.month),
          ),
        );
        final rows = await db.calendarCheckDao.getAll();

        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(name: 'Legs'),
              base: opened,
              done: done,
            ),
          ),
          isTrue,
        );
        expect(await db.calendarCheckDao.getAll(), rows);
        expect(CalendarChecks.byId(opened.id)!.period, TargetPeriod.month);
      });

      test(
        'in the gap before a pull\'s reload: an edit and a period left out '
        'land on the row as merged, and a deleted check is refused (EK)',
        () async {
          final opened = (await store.create(draft('Cardio')))!;
          final gone = (await store.create(draft('Swim')))!;
          final bloc = build(_RecordingService(), checks: store);
          addTearDown(bloc.close);
          await openReady(bloc);
          // Merged as a pull's page merges them; the apply hook's reload has
          // not run, so the facade still holds the old copies.
          final rows = await db.calendarCheckDao.getAll();
          for (final row in rows) {
            await db.calendarCheckDao.mergeRemoteCheck(
              (row.id == opened.id
                      ? row.copyWith(name: 'Remote')
                      : row.copyWith(isDeleted: true))
                  .copyWith(
                    hlcTimestamp: db.newStamp().hlc,
                    version: row.version + 1,
                  ),
            );
          }
          expect(CalendarChecks.byId(opened.id)!.name, 'Cardio');
          expect(CalendarChecks.byId(gone.id), isNotNull);

          expect(
            await answer(
              bloc,
              (done) => ChecksSaveRequested(
                opened.copyWith(match: CheckMatch.any),
                base: opened,
                done: done,
              ),
            ),
            isTrue,
          );
          final leftOut = Completer<CheckLeaveOutOutcome>();
          bloc.add(
            ChecksLeaveOutRequested(
              opened.id,
              start: day(2026, 11, 23),
              end: day(2026, 11, 29),
              leaveOut: true,
              kind: TargetPeriod.week,
              done: leftOut,
            ),
          );
          expect(await leftOut.future, CheckLeaveOutOutcome.written);
          expect(
            await answer(
              bloc,
              (done) => ChecksSaveRequested(
                gone.copyWith(name: 'Back'),
                base: gone,
                done: done,
              ),
            ),
            isFalse,
          );

          final stored = CalendarChecks.byId(opened.id)!;
          expect(stored.name, 'Remote');
          expect(stored.match, CheckMatch.any);
          expect(stored.excused, {day(2026, 11, 23)});
          expect((await db.calendarCheckDao.getAll()).map((row) => row.id), [
            opened.id,
          ]);
        },
      );

      test('a check deleted by a pull while its editor stood open: the save '
          'is refused and nothing comes back', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        await db.calendarCheckDao.softDeleteById(opened.id);
        await store.reload();
        await pumpEventQueue();
        expect(ready(bloc).empty, isTrue);

        expect(
          await answer(
            bloc,
            (done) => ChecksSaveRequested(
              opened.copyWith(name: 'Legs'),
              base: opened,
              done: done,
            ),
          ),
          isFalse,
        );
        expect(CalendarChecks.all, isEmpty);
        expect((await db.calendarCheckDao.getAll()), isEmpty);
      });

      test('a pull through the store\'s reload lists a new check, redraws an '
          'edited one and drops a tombstone, heard as the store\'s '
          'change', () async {
        final edited = (await store.create(draft('Cardio')))!;
        final gone = (await store.create(draft('Swim')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        expect(listed(bloc), ['Cardio', 'Swim']);
        transitions.all.clear();

        final pulled = CalendarCheck(
          id: 'pulled',
          name: 'Row',
          rules: const [CheckRule(target: 2)],
          sortOrder: 9,
          createdAt: today,
        );
        await db.calendarCheckDao.upsertCheck(
          payloadOf(
            pulled,
          ).copyWith(id: const Value('pulled'), sortOrder: const Value(9)),
        );
        await db.calendarCheckDao.upsertCheck(
          payloadOf(
            edited.copyWith(name: 'Legs', period: TargetPeriod.month),
          ).copyWith(id: Value(edited.id)),
        );
        await db.calendarCheckDao.softDeleteById(gone.id);
        await store.reload();
        await pumpEventQueue();

        expect(listed(bloc), ['Legs', 'Row']);
        final legs = ready(bloc).summaries.first.check;
        expect(legs.period, TargetPeriod.month);
        expect(
          transitions.all.where((t) => t.event is ChecksStoreChanged),
          isNotEmpty,
        );
      });
    });

    // A period sheet's press, applied to the check as this bloc finds it
    // stored when it reaches the press (EI).
    group('a period left out or counted again (EI)', () {
      final lastWeek = day(2026, 11, 23);
      final lastWeekEnd = day(2026, 11, 29);

      ChecksLeaveOutRequested press(
        String id, {
        bool leaveOut = true,
        TargetPeriod kind = TargetPeriod.week,
        Completer<CheckLeaveOutOutcome>? done,
      }) => ChecksLeaveOutRequested(
        id,
        start: lastWeek,
        end: lastWeekEnd,
        leaveOut: leaveOut,
        kind: kind,
        done: done,
      );

      /// Hands [bloc] the press and waits for its answer and the relist it
      /// queued.
      Future<CheckLeaveOutOutcome> pressed(
        CalendarChecksBloc bloc,
        String id, {
        bool leaveOut = true,
        TargetPeriod kind = TargetPeriod.week,
      }) async {
        final done = Completer<CheckLeaveOutOutcome>();
        bloc.add(press(id, leaveOut: leaveOut, kind: kind, done: done));
        final outcome = await done.future;
        await pumpEventQueue();
        return outcome;
      }

      test('written: left out, the period\'s start joins the set; counted '
          'again, every day the period holds leaves it', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);

        expect(await pressed(bloc, opened.id), CheckLeaveOutOutcome.written);
        expect(CalendarChecks.byId(opened.id)!.excused, {lastWeek});

        final outside = day(2026, 10, 1);
        await store.save(
          CalendarChecks.byId(
            opened.id,
          )!.copyWith(excused: {lastWeek, day(2026, 11, 25), outside}),
        );
        await pumpEventQueue();
        expect(
          await pressed(bloc, opened.id, leaveOut: false),
          CheckLeaveOutOutcome.written,
        );
        expect(CalendarChecks.byId(opened.id)!.excused, {outside});
      });

      test('an edit queued before the press lands first, and the press is '
          'judged against it: a new period sends nothing, another field '
          'stays', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);

        final monthly = Completer<bool>();
        final weekPressed = Completer<CheckLeaveOutOutcome>();
        bloc
          ..add(
            ChecksSaveRequested(
              opened.copyWith(period: TargetPeriod.month),
              done: monthly,
            ),
          )
          ..add(press(opened.id, done: weekPressed));
        expect(await monthly.future, isTrue);
        expect(await weekPressed.future, CheckLeaveOutOutcome.nothingToSend);
        await pumpEventQueue();
        var stored = CalendarChecks.byId(opened.id)!;
        expect(stored.period, TargetPeriod.month);
        expect(stored.excused, isEmpty);

        final renamed = Completer<bool>();
        final monthPressed = Completer<CheckLeaveOutOutcome>();
        bloc
          ..add(
            ChecksSaveRequested(
              CalendarChecks.byId(opened.id)!.copyWith(name: 'Legs'),
              done: renamed,
            ),
          )
          ..add(press(opened.id, kind: TargetPeriod.month, done: monthPressed));
        expect(await renamed.future, isTrue);
        expect(await monthPressed.future, CheckLeaveOutOutcome.written);
        await pumpEventQueue();
        stored = CalendarChecks.byId(opened.id)!;
        expect(stored.name, 'Legs');
        expect(stored.excused, {lastWeek});
      });

      test('nothing to send: the check judged per another period, or a set '
          'that would not change — nothing written', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        await store.save(opened.copyWith(excused: {lastWeek}));
        await pumpEventQueue();
        final revision = CalendarChecks.revision;

        expect(
          await pressed(bloc, opened.id, kind: TargetPeriod.month),
          CheckLeaveOutOutcome.nothingToSend,
        );
        expect(
          await pressed(bloc, opened.id),
          CheckLeaveOutOutcome.nothingToSend,
        );
        expect(CalendarChecks.revision, revision);
        expect(CalendarChecks.byId(opened.id)!.excused, {lastWeek});

        expect(
          await pressed(bloc, opened.id, leaveOut: false),
          CheckLeaveOutOutcome.written,
        );
        final counted = CalendarChecks.revision;
        expect(
          await pressed(bloc, opened.id, leaveOut: false),
          CheckLeaveOutOutcome.nothingToSend,
        );
        expect(CalendarChecks.revision, counted);
      });

      test('refused past the cap (CV), nothing written', () async {
        final opened = (await store.create(draft('Cardio')))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        final full = {
          for (var i = 0; i < CheckMetrics.maxExcused; i++)
            day(2020, 1, 1).add(Duration(days: i)),
        };
        await store.save(opened.copyWith(excused: full));
        await pumpEventQueue();
        final revision = CalendarChecks.revision;

        expect(await pressed(bloc, opened.id), CheckLeaveOutOutcome.refused);
        expect(CalendarChecks.revision, revision);
        expect(CalendarChecks.byId(opened.id)!.excused, full);
      });

      test('refused for a check gone or unreadable', () async {
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        seed([check('old', readable: false)]);
        await pumpEventQueue();

        expect(await pressed(bloc, 'ghost'), CheckLeaveOutOutcome.refused);
        expect(await pressed(bloc, 'old'), CheckLeaveOutOutcome.refused);
      });

      test('refused when the store throws', () async {
        captureLog();
        seed([weekly]);
        final failing = _FakeStore()..failWith = StateError('disk');
        final bloc = build(_RecordingService(), checks: failing);
        addTearDown(bloc.close);
        await openReady(bloc);

        expect(await pressed(bloc, weekly.id), CheckLeaveOutOutcome.refused);
        expect(CalendarChecks.byId(weekly.id)!.excused, isEmpty);
      });
    });

    test('a create at the cap is refused', () async {
      for (var i = 0; i < CheckMetrics.maxChecks; i++) {
        expect(await store.create(draft('Check $i')), isNotNull);
      }
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      final written = await answer(
        bloc,
        (done) => ChecksSaveRequested(draft('One more'), done: done),
      );
      expect(written, isFalse);
      expect(CalendarChecks.all, hasLength(CheckMetrics.maxChecks));
    });

    test('a store that throws answers false, and the next write is still '
        'handled', () async {
      final throwing = _FakeStore()..failWith = StateError('disk');
      final bloc = build(_RecordingService(), checks: throwing);
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isFalse,
      );
      throwing.failWith = null;
      expect(
        await answer(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isTrue,
      );
      expect(listed(bloc), contains('Cardio'));
    });

    test('a store that throws on a save and on a delete answers false and '
        'logs each', () async {
      seed([weekly]);
      final logged = captureLog();
      final throwing = _FakeStore()..failWith = StateError('disk');
      final bloc = build(_RecordingService(), checks: throwing);
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) =>
              ChecksSaveRequested(weekly.copyWith(name: 'Gym'), done: done),
        ),
        isFalse,
      );
      expect(
        await answer(
          bloc,
          (done) => ChecksDeleteRequested(weekly.id, done: done),
        ),
        isFalse,
      );
      expect(
        logged.where((line) => line.contains('save failed')),
        hasLength(1),
      );
      expect(
        logged.where((line) => line.contains('delete failed')),
        hasLength(1),
      );
      expect(CalendarChecks.all, [weekly]);
    });

    test('with no store a write is refused', () async {
      seed([weekly]);
      final bloc = build(_RecordingService());
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isFalse,
      );
      expect(
        await answer(
          bloc,
          (done) => ChecksDeleteRequested(weekly.id, done: done),
        ),
        isFalse,
      );
      expect(CalendarChecks.all, [weekly]);
    });

    test('a delete takes the check off the list', () async {
      final made = (await store.create(draft('Cardio')))!;
      final kept = (await store.create(draft('Swim')))!;
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      final written = await answer(
        bloc,
        (done) => ChecksDeleteRequested(made.id, done: done),
      );
      expect(written, isTrue);
      expect(CalendarChecks.byId(made.id), isNull);
      expect(listed(bloc), [kept.name]);
    });

    test('a pause asks the store for the id and the value wanted, and a '
        'second press before the first has landed asks the same', () async {
      seed([weekly]);
      final fake = _FakeStore();
      final bloc = build(_RecordingService(), checks: fake);
      addTearDown(bloc.close);
      await openReady(bloc);

      final first = _Answer();
      final second = _Answer();
      bloc
        ..add(ChecksEnabledRequested(weekly.id, false, done: first))
        ..add(ChecksEnabledRequested(weekly.id, false, done: second));
      expect(await first.future, isTrue);
      expect(await second.future, isTrue);
      await pumpEventQueue();
      expect(fake.enables, [(weekly.id, false), (weekly.id, false)]);
      expect(CalendarChecks.byId(weekly.id)!.enabled, isFalse);
      expect([first.completions, second.completions], [1, 1]);
    });

    test('a pause and a resume land in the store and relist through its '
        'change, the write emitting nothing', () async {
      final made = (await store.create(draft('Cardio')))!;
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);
      transitions.all.clear();

      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(made.id, false, done: done),
        ),
        isTrue,
      );
      expect(CalendarChecks.byId(made.id)!.enabled, isFalse);
      expect(ready(bloc).summaries.single.check.enabled, isFalse);
      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(made.id, true, done: done),
        ),
        isTrue,
      );
      expect(CalendarChecks.byId(made.id)!.enabled, isTrue);
      expect(ready(bloc).summaries.single.check.enabled, isTrue);
      expect(
        transitions.all.where((t) => t.event is ChecksEnabledRequested),
        isEmpty,
      );
      expect(
        transitions.all.where((t) => t.event is ChecksStoreChanged),
        isNotEmpty,
      );
    });

    test('a pause the store refuses answers false', () async {
      seed([weekly]);
      final fake = _FakeStore()..refusesEnable = true;
      final bloc = build(_RecordingService(), checks: fake);
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(weekly.id, false, done: done),
        ),
        isFalse,
      );
      expect(fake.enables, [(weekly.id, false)]);
      expect(CalendarChecks.byId(weekly.id)!.enabled, isTrue);
    });

    test('a pause of a check that is not live is refused', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested('ghost', false, done: done),
        ),
        isFalse,
      );
      expect(await db.calendarCheckDao.getAll(), isEmpty);
    });

    test('a store that throws on a pause answers false and logs it, and '
        'the next write is still handled', () async {
      seed([weekly]);
      final logged = captureLog();
      final throwing = _FakeStore()..failWith = StateError('disk');
      final bloc = build(_RecordingService(), checks: throwing);
      addTearDown(bloc.close);
      await openReady(bloc);

      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(weekly.id, false, done: done),
        ),
        isFalse,
      );
      expect(
        logged.where((line) => line.contains('enable failed')),
        hasLength(1),
      );
      throwing.failWith = null;
      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(weekly.id, false, done: done),
        ),
        isTrue,
      );
    });

    test('a pause after a database switch, with no resume between, goes '
        'through the new database\'s store', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      final other = await openTestDatabase();
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();
      await pumpEventQueue();
      final otherStore = await CalendarCheckService.forTesting(other);
      final made = (await otherStore.create(draft('Cardio')))!;

      final done = _Answer();
      bloc.add(ChecksEnabledRequested(made.id, false, done: done));
      expect(
        await done.future,
        isTrue,
        reason: 'the old store holds no such id',
      );
      expect(done.completions, 1);
      expect((await other.calendarCheckDao.getAll()).single.enabled, isFalse);
    });

    test('a pause with no answer asked for throws nothing', () async {
      seed([weekly]);
      final fake = _FakeStore();
      final bloc = build(_RecordingService(), checks: fake);
      addTearDown(bloc.close);
      await openReady(bloc);

      bloc.add(ChecksEnabledRequested(weekly.id, false));
      // Handled in order: the answered one behind it lands after it.
      expect(
        await answer(
          bloc,
          (done) => ChecksEnabledRequested(weekly.id, true, done: done),
        ),
        isTrue,
      );
      expect(fake.enables, [(weekly.id, false), (weekly.id, true)]);
    });

    test('a save and a delete with no answer asked for still write', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      bloc.add(ChecksSaveRequested(draft('Cardio')));
      // Handled in order: the answered one behind it lands after it.
      expect(
        await answer(
          bloc,
          (done) => ChecksSaveRequested(draft('Swim'), done: done),
        ),
        isTrue,
      );
      expect([
        for (final check in CalendarChecks.all) check.name,
      ], unorderedEquals(['Cardio', 'Swim']));

      final cardio = CalendarChecks.all.firstWhere((c) => c.name == 'Cardio');
      bloc.add(ChecksDeleteRequested(cardio.id));
      expect(
        await answer(
          bloc,
          (done) => ChecksSaveRequested(draft('Row'), done: done),
        ),
        isTrue,
      );
      expect([
        for (final check in CalendarChecks.all) check.name,
      ], unorderedEquals(['Swim', 'Row']));
    });

    test('a write queued behind a step is handled after it', () async {
      await store.create(draft('Cardio'));
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      await openReady(bloc);

      frames.hold = true;
      bloc.add(const ChecksStepped(-1));
      await pumpEventQueue();
      expect(bloc.state, isA<ChecksFolding>());
      final done = _Answer();
      bloc.add(ChecksSaveRequested(draft('Swim'), done: done));
      await pumpEventQueue();
      expect(done.isCompleted, isFalse, reason: 'the step is still folding');
      expect(CalendarChecks.all, hasLength(1));

      frames.hold = false;
      await frames.release();
      expect(await done.future, isTrue);
      expect(done.completions, 1);
      expect(CalendarChecks.all, hasLength(2));
    });

    group('a pattern spent for the session (AW)', () {
      const pattern = CheckRule(
        measure: CheckMeasure.number,
        number: CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(\d).*x|(\d)',
        ),
        comparison: CheckComparison.atMost,
        target: 5,
      );

      /// Runs the pattern of [check] out on as many distinct texts as stop
      /// it for the session.
      CheckNumberReader spend(CalendarCheck check) {
        final reader = CheckNumberReader.of(check.rules.single.number!);
        for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
          expect(reader.read('${'1' * 1000}$i').ranOut, isTrue);
        }
        expect(reader.problem, CheckPatternProblem.ranOut);
        return reader;
      }

      CheckBlock? blockOf(CalendarChecksBloc bloc, String id) => ready(
        bloc,
      ).summaries.firstWhere((summary) => summary.check.id == id).block;

      test('is judged again once its check is saved', () async {
        final slow = (await store.create(draft('Log', rule: pattern)))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        final reader = spend(slow);
        bloc.add(const ChecksResumed());
        await pumpEventQueue();
        expect(blockOf(bloc, slow.id), CheckBlock.slowPattern);

        final written = await answer(
          bloc,
          (done) =>
              ChecksSaveRequested(slow.copyWith(name: 'Logs'), done: done),
        );
        expect(written, isTrue);
        expect(reader.problem, isNull);
        expect(blockOf(bloc, slow.id), isNull);
      });

      test('is not forgiven by a refused save', () async {
        final slow = (await store.create(draft('Log', rule: pattern)))!;
        final bloc = build(_RecordingService(), checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);
        final reader = spend(slow);

        final written = await answer(
          bloc,
          (done) => ChecksSaveRequested(
            slow.copyWith(id: 'ghost', name: 'Logs'),
            done: done,
          ),
        );
        expect(written, isFalse);
        expect(reader.problem, CheckPatternProblem.ranOut);
      });

      test('a forgiveness that throws is logged, and a save and a create '
          'still answer true', () async {
        final slow = (await store.create(draft('Log', rule: pattern)))!;
        final logged = captureLog();
        final service = _RecordingService()
          ..forgiveFailsWith = StateError('reader');
        final bloc = build(service, checks: store);
        addTearDown(bloc.close);
        await openReady(bloc);

        expect(
          await answer(
            bloc,
            (done) =>
                ChecksSaveRequested(slow.copyWith(name: 'Logs'), done: done),
          ),
          isTrue,
        );
        expect(CalendarChecks.byId(slow.id)!.name, 'Logs');
        expect(
          await answer(
            bloc,
            (done) =>
                ChecksSaveRequested(draft('Log 2', rule: pattern), done: done),
          ),
          isTrue,
        );
        expect(listed(bloc), containsAll(['Logs', 'Log 2']));
        expect(
          logged.where((line) => line.contains('forgive failed')),
          hasLength(2),
        );
      });

      test('a taken save whose re-read failed forgives the pattern it was '
          'handed, and each number once', () async {
        const fixed = CheckRule(
          measure: CheckMeasure.number,
          number: CheckNumber(
            mode: CheckNumberMode.pattern,
            key: r'(\d).*y|(\d)',
          ),
          comparison: CheckComparison.atMost,
          target: 5,
        );
        final old = check('log', rule: pattern);
        seed([old]);
        final fake = _FakeStore()..rereadFails = true;
        final service = _RecordingService();
        final bloc = build(service, checks: fake);
        addTearDown(bloc.close);
        await openReady(bloc);
        final edited = old.copyWith(rules: [fixed, fixed]);
        final reader = spend(old.copyWith(rules: [fixed]));

        final written = await answer(
          bloc,
          (done) => ChecksSaveRequested(edited, done: done),
        );
        expect(written, isTrue);
        expect(CalendarChecks.byId(old.id), old, reason: 'the old check');
        expect(reader.problem, isNull);
        expect(service.forgiven, [pattern.number, fixed.number]);
      });
    });
  });

  group('a row just created, for the page to reveal', () {
    late CalendarCheckService store;

    setUp(() async => store = await CalendarCheckService.forTesting(db));

    CalendarCheck draft(String name) => CalendarCheck(
      id: '',
      name: name,
      rules: const [CheckRule(target: 3)],
      createdAt: today,
    );

    /// Hands [bloc] one write and waits for its answer and its relist.
    Future<bool> write(
      CalendarChecksBloc bloc,
      ChecksEvent Function(Completer<bool> done) request,
    ) async {
      final done = Completer<bool>();
      bloc.add(request(done));
      final written = await done.future;
      await pumpEventQueue();
      return written;
    }

    List<ChecksReady> marked(List<ChecksState> states) => [
      for (final state in states)
        if (state is ChecksReady && state.created != null) state,
    ];

    test('a taken create marks exactly one list — the first to hold the '
        'row — and the next list none', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      states.clear();

      expect(
        await write(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isTrue,
      );
      final made = CalendarChecks.all.single;
      final holding = states.whereType<ChecksReady>().firstWhere(
        (state) => state.summaries.any((s) => s.check.id == made.id),
      );
      expect(marked(states).single.created, made.id);
      expect(identical(marked(states).single, holding), isTrue);

      states.clear();
      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(states.whereType<ChecksReady>(), isNotEmpty);
      expect(marked(states), isEmpty);
    });

    test('an edit, a pause and a delete mark none', () async {
      final kept = (await store.create(draft('Kept')))!;
      final gone = (await store.create(draft('Gone')))!;
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      states.clear();

      expect(
        await write(
          bloc,
          (done) =>
              ChecksSaveRequested(kept.copyWith(name: 'Renamed'), done: done),
        ),
        isTrue,
      );
      expect(
        await write(
          bloc,
          (done) => ChecksEnabledRequested(kept.id, false, done: done),
        ),
        isTrue,
      );
      expect(
        await write(bloc, (done) => ChecksDeleteRequested(gone.id, done: done)),
        isTrue,
      );
      expect(states.whereType<ChecksReady>(), hasLength(greaterThan(2)));
      expect(marked(states), isEmpty);
    });

    test('the first ask after a create that changes nothing emits the list '
        'once more, unmarked; the next emits nothing', () async {
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      expect(
        await write(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isTrue,
      );
      final shown = ready(bloc);
      expect(shown.created, CalendarChecks.all.single.id);

      states.clear();
      bloc.askAgain();
      await pumpEventQueue();
      expect(states, hasLength(1));
      final relisted = states.single as ChecksReady;
      expect(relisted.created, isNull);
      expect(relisted.summaries, shown.summaries);

      states.clear();
      bloc.askAgain();
      await pumpEventQueue();
      expect(states, isEmpty);
    });

    test('a list that does not hold the created row keeps the mark for the '
        'next list that does', () async {
      final service = _RecordingService();
      final bloc = build(service, checks: store);
      addTearDown(bloc.close);
      final states = await openReady(bloc);
      states.clear();

      // The relist the create queued throws: the list put back is the one
      // from before the create.
      service.failWith = StateError('boom');
      expect(
        await write(
          bloc,
          (done) => ChecksSaveRequested(draft('Cardio'), done: done),
        ),
        isTrue,
      );
      final made = CalendarChecks.all.single;
      expect(ready(bloc).summaries.any((s) => s.check.id == made.id), isFalse);
      expect(marked(states), isEmpty);

      service.failWith = null;
      bloc.askAgain();
      await pumpEventQueue();
      expect(marked(states).single.created, made.id);
    });

    test('a refused create marks none', () async {
      for (var i = 0; i < CheckMetrics.maxChecks; i++) {
        expect(await store.create(draft('Check $i')), isNotNull);
      }
      final bloc = build(_RecordingService(), checks: store);
      addTearDown(bloc.close);
      final states = await openReady(bloc);

      expect(
        await write(
          bloc,
          (done) => ChecksSaveRequested(draft('One more'), done: done),
        ),
        isFalse,
      );
      bloc.add(const ChecksScalePicked(CheckScale.month));
      await pumpEventQueue();
      expect(marked(states), isEmpty);
    });
  });
}
