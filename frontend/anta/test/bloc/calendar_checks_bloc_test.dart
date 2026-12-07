import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';

import '../database/support/db_test_support.dart';

/// The real service, recording what the bloc asks of it; set [failWith] to
/// make every listing throw it.
class _RecordingService extends CalendarCheckReportService {
  int listings = 0;
  final List<String> streakReads = [];
  Object? failWith;

  @override
  List<CheckSummary> summaries(
    List<CalendarCheck> checks,
    CheckTimeframe timeframe,
    CheckReportInput input, {
    bool streaks = true,
  }) {
    final failure = failWith;
    if (failure != null) throw failure;
    listings++;
    return super.summaries(checks, timeframe, input, streaks: streaks);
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
/// ends at once.
class _Frames {
  bool hold = false;
  final List<Completer<void>> _waiting = [];

  Future<void> next() {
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

  /// A slice clock that moves [step] at every look: [CheckMetrics.streakSlice]
  /// ends a slice after each read, zero never ends one.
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
  }) => CalendarChecksBloc(
    service: service,
    calendar: calendar,
    settings: settings,
    clock: clock,
    nextFrame: frames.next,
    sliceClock: ticking(slice),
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
        final bloc = build(service, slice: CheckMetrics.streakSlice);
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
        expect(states.whereType<ChecksReady>(), hasLength(1));
        expect(ready(bloc).streaksPending, isFalse);
        expect(ready(bloc).summaries.single.streak, streakOf(weekly));
        expect(streakOf(weekly), greaterThan(100), reason: 'three years kept');
      },
    );

    test('a slice too short: pending first, whole a frame later; never a '
        'partial count', () async {
      final service = _RecordingService();
      final bloc = build(service, slice: CheckMetrics.streakSlice);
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
      expect(service.streakReads, ['weekly']);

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
      final bloc = build(_RecordingService(), slice: CheckMetrics.streakSlice);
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
      expect(ready(bloc).streaksPending, isFalse);
      expect(ready(bloc).summaries.single.streak, whole);
    });

    test('an edited check starts from none, not from its old streak', () async {
      final bloc = build(_RecordingService(), slice: CheckMetrics.streakSlice);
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
        final bloc = build(service, slice: CheckMetrics.streakSlice);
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
        final bloc = build(service, slice: CheckMetrics.streakSlice);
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
        final reads = service.streakReads.length;
        // Ends the old slice's frame and the refold's together: the refold
        // reads its first slice, and the old slice must read nothing.
        await frames.release();
        expect(service.streakReads, hasLength(reads + 1));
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
      final bloc = build(_RecordingService(), slice: CheckMetrics.streakSlice);
      addTearDown(bloc.close);
      final states = await openReady(bloc, calendarState: logged);
      final readies = states.whereType<ChecksReady>().toList();
      expect(readies, hasLength(2));
      expect(readies.first.streaksPending, isTrue);
      expect(readies.first.summaries.last.block, isNull, reason: 'four texts');
      expect(readies.last.summaries.last.block, CheckBlock.slowPattern);
      expect(readies.last.streaksPending, isFalse);
    });
  });
}
