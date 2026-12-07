import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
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

import '../database/support/db_test_support.dart';

/// The real service, recording what the detail bloc asks of it; set
/// [failWith] to make every read throw it.
class _RecordingService extends CalendarCheckReportService {
  final List<String> asks = [];
  Object? failWith;

  @override
  CheckPeriodResult? period(
    CalendarCheck check,
    DateTime day,
    CheckReportInput input,
  ) {
    final failure = failWith;
    if (failure != null) throw failure;
    asks.add('period');
    return super.period(check, day, input);
  }

  @override
  CheckHistory history(
    CalendarCheck check,
    CheckReportInput input, {
    int? years,
  }) {
    final failure = failWith;
    if (failure != null) throw failure;
    asks.add('history:$years');
    return super.history(check, input, years: years);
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

/// A check's page's bloc (`docs/calendar-checks-roadmap.md` §4.9) against
/// the real report service, under a real list bloc over the real settings
/// on an in-memory database, with the facade seeded by hand: what it shows,
/// what starts a read, the year nav, the blocks, the slices and the close.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc calendar;
  late CalendarChecksBloc list;
  late _Frames frames;

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 3); // a Thursday

  /// What the list's bloc reads today from; a case moves it.
  var now = DateTime(2026, 12, 3, 10);

  CalendarEvent daily(String id, DateTime from) => CalendarEvent(
    id: id,
    title: id,
    categoryId: 'gym',
    startDate: from,
    rule: const DailyRecurrence(),
  );

  CalendarPageLoaded loadedWith(List<CalendarEvent> events) =>
      CalendarPageLoaded(
        allEvents: List.unmodifiable(events),
        focusedDay: today,
        selectedDay: today,
      );

  // Every day since 2025: two history years. Since mid-2024: three.
  final twoYears = loadedWith([daily('gym', day(2025, 1, 1))]);
  final threeYears = loadedWith([daily('gym', day(2024, 6, 1))]);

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
  final other = check('other');

  void seed(List<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  /// A slice clock that moves [step] at every look: [CheckMetrics.readSlice]
  /// ends a slice after each read — and a pattern's read after one text it
  /// had not read before — zero never ends one.
  Duration Function() ticking(Duration step) {
    var clock = Duration.zero;
    return () => clock += step;
  }

  CalendarChecksBloc listBloc({
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
  }) => CalendarChecksBloc(
    service: CalendarCheckReportService(),
    calendar: calendar,
    settings: settings,
    clock: () => now,
    nextFrame: nextFrame ?? () => Future.value(),
    sliceClock: sliceClock ?? () => Duration.zero,
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CheckNumberReader.resetForTesting();
    now = DateTime(2026, 12, 3, 10);
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
    frames = _Frames();
    seed([weekly, other]);
    list = listBloc();
  });

  tearDown(() async {
    await list.close();
    await calendar.close();
    CalendarChecks.resetCache();
    CheckNumberReader.resetForTesting();
    SettingsService.reset();
    await db.close();
  });

  void loadCalendar(CalendarPageLoaded state) {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(state);
  }

  CalendarCheckDetailBloc detail(
    CalendarCheckReportService service, {
    String id = 'weekly',
    Duration slice = Duration.zero,
  }) => CalendarCheckDetailBloc(
    id: id,
    checks: list,
    calendar: calendar,
    service: service,
    nextFrame: frames.next,
    sliceClock: ticking(slice),
  );

  /// Loads the calendar, opens the list over it, then opens [bloc]; the
  /// states [bloc] emitted.
  Future<List<CheckDetailState>> open(
    CalendarCheckDetailBloc bloc, {
    CalendarPageLoaded? over,
  }) async {
    loadCalendar(over ?? twoYears);
    list.add(const ChecksOpened());
    await pumpEventQueue();
    expect(list.state, isA<ChecksShown>());
    final states = <CheckDetailState>[];
    bloc.stream.listen(states.add);
    bloc.add(const CheckDetailOpened());
    await pumpEventQueue();
    return states;
  }

  CheckDetailShown shown(CalendarCheckDetailBloc bloc) =>
      bloc.state as CheckDetailShown;

  CheckReportInput inputOn(
    CalendarPageLoaded loaded, {
    DateTime? on,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
  }) => CalendarChecksBloc.inputOf(
    loaded,
    today: on ?? today,
    weekStart: weekStart,
  );

  /// The whole history the service reads in one call: the yardstick.
  CheckHistory historyOf(CalendarCheck check, CalendarPageLoaded loaded) =>
      CalendarCheckReportService().history(check, inputOn(loaded));

  group('CalendarChecksBloc.inputOf', () {
    test('the same calendar state gives equal inputs, with no reader '
        'closure', () {
      final first = inputOn(twoYears);
      final second = inputOn(twoYears);
      expect(identical(first.events, second.events), isTrue);
      expect(first.today, second.today);
      expect(first.weekStart, second.weekStart);
      expect(first.occurrenceRevision, second.occurrenceRevision);
      expect(first.membershipRevision, second.membershipRevision);
      expect(first.presenceRevision, second.presenceRevision);
      for (final input in [first, second]) {
        expect(input.isMissed, isNull);
        expect(input.marksFor, isNull);
        expect(input.skipsFor, isNull);
        expect(input.descriptionsFor, isNull);
        expect(input.profileOf, isNull);
        expect(input.isMyCategory, isNull);
      }
    });
  });

  group('opening', () {
    test('Loading with the check, then the running period and year, then '
        'the whole history with the best streak and the share', () async {
      // Six times a week from Wednesday 1 January 2025: that first week
      // is missed, every whole one since kept.
      final strict = check('strict', rule: const CheckRule(target: 6));
      seed([strict, other]);
      final service = _RecordingService();
      final bloc = detail(service, id: 'strict');
      addTearDown(bloc.close);
      expect(bloc.state, CheckDetailLoading(check: strict));

      final states = await open(bloc);
      expect(states, hasLength(2));
      final first = states[0] as CheckDetailShown;
      final whole = states[1] as CheckDetailShown;
      final yardstick = historyOf(strict, twoYears);

      expect(first.check, strict);
      expect(first.today, today);
      expect(first.now, service.period(strict, today, inputOn(twoYears)));
      expect(first.now!.running, isTrue);
      expect(first.yearShown, 2026);
      expect(first.year, yardstick.years.first);
      expect(first.allYears, [2026, 2025]);
      expect(first.isHome, isTrue);
      expect(first.canStepBack, isTrue);
      expect(first.canStepForward, isFalse);
      expect(first.since, yardstick.since);
      expect(first.streak, yardstick.streak);
      expect(first.complete, isFalse);
      expect(first.bestStreak, isNull);
      expect(first.shareKept, isNull);
      expect(first.kept, isNull);
      expect(first.decided, isNull);
      expect(first.reading, isFalse);

      expect(whole.complete, isTrue);
      expect(whole.bestStreak, yardstick.bestStreak);
      expect(whole.shareKept, yardstick.shareKept);
      final kept = yardstick.years.fold<int>(0, (s, y) => s + y.kept);
      final missed = yardstick.years.fold<int>(0, (s, y) => s + y.missed);
      expect(missed, greaterThan(0));
      expect(whole.kept, kept);
      expect(whole.decided, kept + missed);
      expect(whole.kept! / whole.decided!, whole.shareKept);
      expect(whole.year, first.year);
    });

    test('Loading until the list knows today and the calendar has '
        'loaded', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = <CheckDetailState>[];
      bloc.stream.listen(states.add);
      bloc.add(const CheckDetailOpened());
      await pumpEventQueue();
      expect(states, isEmpty);
      expect(service.asks, isEmpty);

      loadCalendar(twoYears);
      list.add(const ChecksOpened());
      await pumpEventQueue();
      expect(bloc.state, isA<CheckDetailShown>());
    });
  });

  group('the store', () {
    test('an unknown id is Gone', () async {
      final service = _RecordingService();
      final bloc = detail(service, id: 'nope');
      addTearDown(bloc.close);
      expect(bloc.state, const CheckDetailLoading());
      final states = await open(bloc);
      expect(states, [const CheckDetailGone()]);
      expect(service.asks, isEmpty);
    });

    test('deleted while open is Gone, and nothing follows', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      final states = await open(bloc);
      seed([other]);
      await pumpEventQueue();
      expect(states.last, const CheckDetailGone());
      seed([weekly, other]);
      await pumpEventQueue();
      expect(states.last, const CheckDetailGone());
    });

    test('another check changing emits nothing and reads nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      final asks = service.asks.length;
      final count = states.length;
      seed([weekly, other.copyWith(name: 'Renamed')]);
      await pumpEventQueue();
      expect(states, hasLength(count));
      expect(service.asks, hasLength(asks));
    });

    test('this check edited reads again, and the answer follows the '
        'edit', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).now!.rules.single.target, 3);
      final asks = service.asks.length;
      final edited = weekly.copyWith(rules: const [CheckRule(target: 8)]);
      seed([edited, other]);
      await pumpEventQueue();
      expect(service.asks.length, greaterThan(asks));
      expect(shown(bloc).check, edited);
      expect(shown(bloc).now!.rules.single.target, 8);
      expect(shown(bloc).complete, isTrue);
    });
  });

  group('the calendar', () {
    test('a change reads again', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).allYears, [2026, 2025]);
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(shown(bloc).allYears, [2026, 2025, 2024]);
      expect(shown(bloc).complete, isTrue);
    });

    test('a calendar state that moves nothing read reads nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      final asks = service.asks.length;
      loadCalendar(
        CalendarPageLoaded(
          allEvents: twoYears.allEvents,
          focusedDay: day(2026, 12, 1),
          selectedDay: day(2026, 12, 1),
        ),
      );
      await pumpEventQueue();
      expect(service.asks, hasLength(asks));
      expect(states, hasLength(2));
    });

    test('a read begun before a change never emits', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc);
      expect(service.asks, ['period'], reason: 'one read a slice');
      loadCalendar(threeYears);
      await pumpEventQueue();
      for (var i = 0; i < 10; i++) {
        await frames.release();
      }
      final shownStates = states.whereType<CheckDetailShown>().toList();
      expect(shownStates, isNotEmpty);
      for (final state in shownStates) {
        expect(state.allYears, [2026, 2025, 2024]);
      }
      expect(shown(bloc).complete, isTrue);
    });
  });

  group('today and the week start, through the list', () {
    test('a new day: the running period is the new day\'s', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).now!.start, day(2026, 11, 30));
      now = DateTime(2026, 12, 8, 10);
      list.askAgain();
      await pumpEventQueue();
      expect(shown(bloc).today, day(2026, 12, 8));
      expect(shown(bloc).now!.start, day(2026, 12, 7));
    });

    test('across New Year the running year shown follows', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc);
      now = DateTime(2027, 1, 4, 10);
      list.askAgain();
      await pumpEventQueue();
      expect(shown(bloc).allYears, [2027, 2026, 2025]);
      expect(shown(bloc).yearShown, 2027);
      expect(shown(bloc).year!.year, 2027);
      expect(shown(bloc).isHome, isTrue);
    });

    test('across New Year a past year shown stays', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);
      now = DateTime(2027, 1, 4, 10);
      list.askAgain();
      await pumpEventQueue();
      expect(shown(bloc).allYears, [2027, 2026, 2025]);
      expect(shown(bloc).yearShown, 2025);
      expect(shown(bloc).year!.year, 2025);
    });

    test('the week start moving re-anchors the periods', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).now!.start, day(2026, 11, 30));
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      list.askAgain();
      await pumpEventQueue();
      expect(shown(bloc).appearance.weekStart, CalendarWeekStart.sunday);
      expect(shown(bloc).now!.start, day(2026, 11, 29));
      expect(shown(bloc).year!.periods.last.start, day(2026, 11, 29));
    });
  });

  group('the year nav', () {
    test('back, forward and home', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc, over: threeYears);
      final yardstick = historyOf(weekly, threeYears);

      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);
      expect(shown(bloc).year, yardstick.years[1]);
      expect(shown(bloc).isHome, isFalse);
      expect(shown(bloc).canStepForward, isTrue);

      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).year, yardstick.years[2]);
      expect(shown(bloc).canStepBack, isFalse);

      bloc.add(const CheckDetailYearStepped(1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);

      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2026);
      expect(shown(bloc).year, yardstick.years[0]);
      expect(shown(bloc).isHome, isTrue);
    });

    test('a step past either end is refused', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      final states = await open(bloc);
      final count = states.length;
      bloc.add(const CheckDetailYearStepped(1));
      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      expect(states, hasLength(count), reason: 'on the running year');

      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);
      final stepped = states.length;
      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(states, hasLength(stepped), reason: 'on the first year');
      expect(shown(bloc).yearShown, 2025);
    });

    test('a step to a year not read yet keeps the last year, reading, '
        'until it lands', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc, over: threeYears);
      await frames.release();
      expect(service.asks, ['period', 'history:1']);
      final running = shown(bloc).year;
      expect(running!.year, 2026);

      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue);
      expect(shown(bloc).yearShown, 2025);
      expect(shown(bloc).year, running);

      await frames.release();
      expect(service.asks.last, 'history:2');
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).year!.year, 2025);
    });

    test('a yearly check answers every year and has no nav', () async {
      final yearly = check('yearly', period: TargetPeriod.year);
      seed([weekly, yearly]);
      final bloc = detail(_RecordingService(), id: 'yearly');
      addTearDown(bloc.close);
      final states = await open(bloc, over: threeYears);
      final last = shown(bloc);
      expect(last.complete, isTrue);
      expect(last.isYearly, isTrue);
      expect(last.hasYearNav, isFalse);
      expect(last.yearShown, isNull);
      expect(last.year!.periods.map((p) => p.start.year), [2024, 2025, 2026]);
      expect(last.year!.periods.last.running, isTrue);

      final count = states.length;
      bloc.add(const CheckDetailYearStepped(-1));
      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      expect(states, hasLength(count));
    });
  });

  group('blocks', () {
    Future<CheckDetailShown> shownFor(CalendarCheck blocked) async {
      seed([weekly, blocked]);
      final bloc = detail(_RecordingService(), id: blocked.id);
      addTearDown(bloc.close);
      await open(bloc);
      return shown(bloc);
    }

    void expectBlocked(CheckDetailShown state, CheckBlock block) {
      expect(state.block, block);
      expect(state.now, isNull);
      expect(state.allYears, isEmpty);
      expect(state.year, isNull);
      expect(state.hasYearNav, isFalse);
      expect(state.complete, isTrue);
    }

    test('a rule whose categories are gone', () async {
      expectBlocked(
        await shownFor(
          check(
            'orphan',
            rule: const CheckRule(categoryIds: {'gone'}, target: 3),
          ),
        ),
        CheckBlock.needsCategory,
      );
    });

    test('made by a newer version', () async {
      expectBlocked(
        await shownFor(check('newer', readable: false)),
        CheckBlock.unreadable,
      );
    });

    test('a pattern that cannot be read', () async {
      expectBlocked(
        await shownFor(
          check(
            'broken',
            rule: const CheckRule(
              measure: CheckMeasure.number,
              number: CheckNumber(mode: CheckNumberMode.pattern, key: '('),
              target: 3,
            ),
          ),
        ),
        CheckBlock.pattern,
      );
    });

    test('a pattern spent by the history read stops it: the block shows, '
        'and the period read before it does not', () async {
      // A one-off a day since 1 October, each with a text the pattern runs
      // out of budget on: four in the running week, past the limit over
      // the year.
      final logs = loadedWith([
        for (var i = 0; !day(2026, 10, 1 + i).isAfter(today); i++)
          CalendarEvent(
            id: 'log$i',
            title: 'Log',
            categoryId: 'gym',
            startDate: day(2026, 10, 1 + i),
            description: '${'1' * 1000}$i',
          ),
      ]);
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
      seed([slow]);
      // The list reads one text and waits for a frame that never comes,
      // so the pattern is first spent by the page's own read.
      await list.close();
      var frame = 0;
      list = listBloc(
        nextFrame: () =>
            frame++ == 0 ? Future.value() : Completer<void>().future,
        sliceClock: ticking(CheckMetrics.readSlice),
      );
      loadCalendar(logs);
      list.add(const ChecksOpened());
      await pumpEventQueue();
      CheckNumberReader.resetForTesting();

      final service = _RecordingService();
      final bloc = detail(service, id: 'slow');
      addTearDown(bloc.close);
      bloc.add(const CheckDetailOpened());
      await pumpEventQueue();
      expect(service.asks, ['period', 'history:1']);
      expect(shown(bloc).block, CheckBlock.slowPattern);
      expect(shown(bloc).now, isNull);
    });

    test('a paused check reads as any other', () async {
      final paused = check('paused', enabled: false);
      seed([weekly, paused]);
      final bloc = detail(_RecordingService(), id: 'paused');
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).block, isNull);
      expect(shown(bloc).now, isNotNull);
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).year!.year, 2026);
    });
  });

  group('slices (AZ)', () {
    // A text on three days of each of the last two weeks, read by a
    // pattern: under a slice of one read, a slice scans one text it has
    // not read before.
    final notes = loadedWith([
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
    final distance = check(
      'distance',
      rule: const CheckRule(
        measure: CheckMeasure.number,
        number: CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)'),
        target: 5,
      ),
    );

    test('the first Shown takes a slice per text, one slice a frame', () async {
      seed([distance]);
      final service = _RecordingService();
      final bloc = detail(
        service,
        id: 'distance',
        slice: CheckMetrics.readSlice,
      );
      addTearDown(bloc.close);
      frames.hold = true;
      loadCalendar(notes);
      list.add(const ChecksOpened());
      await pumpEventQueue();
      // The texts the list read are read again by the page.
      CheckNumberReader.resetForTesting();
      bloc.add(const CheckDetailOpened());
      await pumpEventQueue();
      expect(service.asks, hasLength(1), reason: 'the first slice, inline');

      var released = 0;
      while (bloc.state is! CheckDetailShown && released < 20) {
        final asks = service.asks.length;
        expect(frames.waiting, 1);
        await frames.release();
        released++;
        expect(service.asks.length - asks, 1, reason: 'one slice a frame');
      }
      // Six texts: one slice each, the first inside the open.
      expect(released, 5);
      expect(shown(bloc).complete, isTrue);
      expect(frames.waiting, 0);
    });

    test('a year step between two slices makes the older read stale', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc, over: threeYears);
      await frames.release();
      expect(service.asks, ['period', 'history:1']);

      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      await frames.release();
      expect(service.asks, ['period', 'history:1', 'history:2']);
      await frames.release();
      expect(service.asks, ['period', 'history:1', 'history:2', 'history:3']);
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).yearShown, 2025);
    });
  });

  group('failures and the close', () {
    test('a read that throws puts back the last Shown, no longer '
        'reading', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc);
      await frames.release();
      await frames.release();
      final last = shown(bloc);
      expect(last.complete, isTrue);

      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue, reason: 'its period read alone');
      service.failWith = StateError('boom');
      await frames.release();
      expect(bloc.state, last);
    });

    test('after a read that throws, the next change reads again', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      final last = shown(bloc);

      service.failWith = StateError('boom');
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(bloc.state, last);

      service.failWith = null;
      bloc.add(const CheckDetailCalendarChanged());
      await pumpEventQueue();
      expect(shown(bloc).allYears, [2026, 2025, 2024]);
    });

    test('a first read that throws stays on Loading', () async {
      final service = _RecordingService()..failWith = StateError('boom');
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      expect(states, isEmpty);
      expect(bloc.state, CheckDetailLoading(check: weekly));
    });

    test('close during a read: nothing read and nothing emitted '
        'afterwards', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      frames.hold = true;
      final states = await open(bloc, over: threeYears);
      expect(frames.waiting, 1);
      final asks = service.asks.length;
      final count = states.length;
      await bloc.close();
      await frames.release();
      loadCalendar(twoYears);
      seed([other]);
      await pumpEventQueue();
      expect(service.asks, hasLength(asks));
      expect(states, hasLength(count));
    });
  });
}
