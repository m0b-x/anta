import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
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
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';

import '../database/support/db_test_support.dart';

/// The real service, recording what the detail bloc asks of it; set
/// [failWith] to make every read throw it, [evidenceFailWith] to make the
/// evidence read throw it, [noEvidence] to have it answer null.
class _RecordingService extends CalendarCheckReportService {
  final List<String> asks = [];
  Object? failWith;
  Object? evidenceFailWith;
  bool noEvidence = false;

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

  @override
  CheckEvidence? evidence(
    CalendarCheck check,
    DateTime day,
    CheckReportInput input,
  ) {
    asks.add('evidence');
    final failure = evidenceFailWith;
    if (failure != null) throw failure;
    if (noEvidence) return null;
    return super.evidence(check, day, input);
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

  /// Fails every frame waited on so far with [error], and lets what they
  /// release run.
  Future<void> fail(Object error) async {
    final now = List.of(_waiting);
    _waiting.clear();
    for (final frame in now) {
      frame.completeError(error);
    }
    await pumpEventQueue();
  }

  /// Releases frames until no slice waits on one.
  Future<void> drain() async {
    for (var i = 0; i < 20 && waiting > 0; i++) {
      await release();
    }
  }
}

/// Every event added to a check's page's bloc — one whose add threw
/// included, since the observer hears it first.
class _AddedEvents extends BlocObserver {
  final List<Object?> added = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (bloc is CalendarCheckDetailBloc) added.add(event);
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
    FutureOr<SettingsService>? settingsSeed,
  }) => CalendarChecksBloc(
    service: CalendarCheckReportService(),
    calendar: calendar,
    settings: settingsSeed ?? settings,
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

    test('Loading until the list knows today, the calendar loaded', () async {
      // The list's settings hold it on Loading: only its guard can hold.
      await list.close();
      final settingsSeed = Completer<SettingsService>();
      list = listBloc(settingsSeed: settingsSeed.future);
      loadCalendar(twoYears);
      list.add(const ChecksOpened());
      await pumpEventQueue();
      expect(list.state, isA<ChecksLoading>());

      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = <CheckDetailState>[];
      bloc.stream.listen(states.add);
      bloc.add(const CheckDetailOpened());
      await pumpEventQueue();
      expect(states, isEmpty);
      expect(service.asks, isEmpty);

      settingsSeed.complete(settings);
      await pumpEventQueue();
      expect(list.state, isA<ChecksShown>());
      expect(service.asks, isNotEmpty);
      expect(bloc.state, isA<CheckDetailShown>());
    });

    test('a first read has no figures until it is whole', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc, over: threeYears);
      await frames.drain();
      final all = states.cast<CheckDetailShown>();
      expect(all.last.complete, isTrue);
      expect(all.last.bestStreak, isNotNull);
      expect(all.last.kept, isNotNull);
      final before = all.take(all.length - 1).toList();
      expect(before, isNotEmpty);
      for (final state in before) {
        expect(state.complete, isFalse);
        expect(state.bestStreak, isNull);
        expect(state.shareKept, isNull);
        expect(state.kept, isNull);
        expect(state.decided, isNull);
      }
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
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      seed([other]);
      await pumpEventQueue();
      expect(states.last, const CheckDetailGone());
      final count = states.length;
      final asks = service.asks.length;

      // A check of that id again, the events and the day all moved.
      seed([weekly.copyWith(name: 'Back again'), other]);
      loadCalendar(threeYears);
      now = DateTime(2026, 12, 8, 10);
      list.askAgain();
      await pumpEventQueue();
      expect(states, hasLength(count));
      expect(service.asks, hasLength(asks));
      expect(bloc.state, const CheckDetailGone());
    });

    test('a rename at rest: one state, under the new name, reading '
        'nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      final before = shown(bloc);
      final asks = service.asks.length;
      final count = states.length;
      final renamed = weekly.copyWith(name: 'Legs');
      seed([renamed, other]);
      await pumpEventQueue();
      expect(states, hasLength(count + 1));
      expect(shown(bloc).check, renamed);
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc), before.copyWith(check: renamed));
      expect(shown(bloc).kind, TargetPeriod.week);
      expect(service.asks, hasLength(asks));
    });

    test('an edit to the period: the state re-marked while the read runs '
        'carries the newest check and the drawn read\'s kind; the read '
        'under the new period lands with its own', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc);
      await frames.drain();
      expect(shown(bloc).kind, TargetPeriod.week);
      expect(shown(bloc).reading, isFalse);

      final from = states.length;
      final monthly = weekly.copyWith(period: TargetPeriod.month);
      seed([monthly, other]);
      await pumpEventQueue();
      final remarked = states.sublist(from).cast<CheckDetailShown>();
      expect(remarked, isNotEmpty);
      for (final state in remarked) {
        expect(state.reading, isTrue);
        expect(state.check.period, TargetPeriod.month);
        expect(state.kind, TargetPeriod.week);
        expect(state.isYearly, isFalse);
      }

      await frames.drain();
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).check, monthly);
      expect(shown(bloc).kind, TargetPeriod.month);
    });

    test('a pause at rest: one state, the paused check, reading '
        'nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      final states = await open(bloc);
      final asks = service.asks.length;
      final count = states.length;
      final paused = weekly.copyWith(enabled: false);
      seed([paused, other]);
      await pumpEventQueue();
      expect(states, hasLength(count + 1));
      expect(shown(bloc).check, paused);
      expect(shown(bloc).reading, isFalse);
      expect(service.asks, hasLength(asks));
    });

    test('a rename mid-read: the name moves at once, and the read goes on '
        'and lands once, under it', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc);
      await frames.drain();
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue);
      final asks = List.of(service.asks);

      final from = states.length;
      final renamed = weekly.copyWith(name: 'Legs');
      seed([renamed, other]);
      await pumpEventQueue();
      expect(states, hasLength(from + 1));
      expect(shown(bloc).check, renamed);
      expect(shown(bloc).reading, isTrue);
      expect(service.asks, asks, reason: 'the read is not begun again');

      await frames.drain();
      final after = states.sublist(from).cast<CheckDetailShown>();
      for (final state in after) {
        expect(state.check, renamed);
      }
      expect(after.where((s) => s.complete && !s.reading), hasLength(1));
      expect(shown(bloc).allYears, [2026, 2025, 2024]);
      expect(
        service.asks.skip(asks.length).where((a) => a == 'period'),
        isEmpty,
      );
    });

    test('a rename on Loading: the bar takes it, and the read goes '
        'on', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc);
      expect(bloc.state, CheckDetailLoading(check: weekly));
      final renamed = weekly.copyWith(name: 'Legs');
      seed([renamed, other]);
      await pumpEventQueue();
      expect(bloc.state, CheckDetailLoading(check: renamed));
      await frames.drain();
      expect(shown(bloc).check, renamed);
      expect(service.asks.where((a) => a == 'period'), hasLength(1));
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

  // The cases above seed the facade by hand; these reach it as a pull does:
  // the row stored past the service, then the reload the apply hooks run
  // (`app_sync_apply_hooks_scope_test.dart` pins the hooks to the reload).
  group('a pull, through the store\'s reload (S6b)', () {
    late CalendarCheckService store;
    late CalendarCheck stored;

    setUp(() async {
      store = await CalendarCheckService.forTesting(db);
      stored = (await store.create(
        CalendarCheck(
          id: '',
          name: 'Weekly',
          rules: const [CheckRule(target: 3)],
          createdAt: today,
        ),
      ))!;
    });

    Future<void> pull(CalendarChecksCompanion row) async {
      await db.calendarCheckDao.upsertCheck(row.copyWith(id: Value(stored.id)));
      await store.reload();
      await pumpEventQueue();
    }

    test('a rename is taken at once, reading nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service, id: stored.id);
      addTearDown(bloc.close);
      await open(bloc);
      final asks = service.asks.length;
      await pull(const CalendarChecksCompanion(name: Value('Legs')));
      expect(shown(bloc).check.name, 'Legs');
      expect(service.asks, hasLength(asks));
    });

    test('a rule change reads again, and the answer follows it', () async {
      final service = _RecordingService();
      final bloc = detail(service, id: stored.id);
      addTearDown(bloc.close);
      await open(bloc);
      final asks = service.asks.length;
      await pull(
        CalendarChecksCompanion(
          payload: Value(
            stored
                .copyWith(rules: const [CheckRule(target: 8)])
                .encodePayload(),
          ),
        ),
      );
      expect(service.asks.length, greaterThan(asks));
      expect(shown(bloc).now!.rules.single.target, 8);
    });

    test('a tombstone is Gone', () async {
      final bloc = detail(_RecordingService(), id: stored.id);
      addTearDown(bloc.close);
      await open(bloc);
      await db.calendarCheckDao.softDeleteById(stored.id);
      await store.reload();
      await pumpEventQueue();
      expect(bloc.state, const CheckDetailGone());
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

    test('a read begun before a change never emits: its queued slice reads '
        'nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc);
      expect(service.asks, ['period'], reason: 'one read a slice');
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(service.asks, ['period', 'period']);
      expect(frames.waiting, 2, reason: 'the old read\'s slice and the new');
      await frames.release();
      expect(service.asks, [
        'period',
        'period',
        'history:1',
      ], reason: 'two slices due in one frame, one of them stale: one read');
      await frames.drain();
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

    /// Opens on [over] with held frames and a slice of one read, reads it
    /// whole, then moves the day to Monday 4 January 2027 and leaves the
    /// new read waiting on its first frame.
    Future<List<CheckDetailState>> acrossNewYear(
      CalendarCheckDetailBloc bloc, {
      int stepsBack = 0,
    }) async {
      frames.hold = true;
      final states = await open(bloc);
      await frames.drain();
      expect(shown(bloc).complete, isTrue);
      for (var i = 0; i < stepsBack; i++) {
        bloc.add(const CheckDetailYearStepped(-1));
        await pumpEventQueue();
      }
      now = DateTime(2027, 1, 4, 10);
      list.askAgain();
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue);
      expect(shown(bloc).allYears, [2026, 2025], reason: 'not landed yet');
      return states;
    }

    test('across New Year mid-read: every state is home on the new year, '
        'Home changes nothing, and it lands there', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final states = await acrossNewYear(bloc);
      expect(shown(bloc).yearShown, 2027);
      expect(shown(bloc).isHome, isTrue);

      final count = states.length;
      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      expect(states, hasLength(count), reason: 'on the running year');

      await frames.drain();
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).allYears, [2027, 2026, 2025]);
      expect(shown(bloc).year!.year, 2027);
    });

    test('across New Year mid-read: no state after the move answers the '
        'old year', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc);
      await frames.drain();
      final states = <CheckDetailState>[];
      bloc.stream.listen(states.add);
      now = DateTime(2027, 1, 4, 10);
      list.askAgain();
      await pumpEventQueue();
      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      await frames.drain();
      expect(states, isNotEmpty);
      for (final state in states.cast<CheckDetailShown>()) {
        expect(state.yearShown, 2027);
        expect(state.runningYear, 2027);
        expect(state.isHome, isTrue);
        expect(state.canStepForward, isFalse);
        expect(state.canStepBack, isTrue);
      }
    });

    test('across New Year mid-read, ◄ lands on the year before', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await acrossNewYear(bloc);
      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2026);
      await frames.drain();
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).yearShown, 2026);
      expect(shown(bloc).year!.year, 2026);
      expect(shown(bloc).isHome, isFalse);
      expect(shown(bloc).canStepForward, isTrue);
    });

    test('across New Year mid-read on a past year: it stays, is not home, '
        'and ► reaches the new year', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      await acrossNewYear(bloc, stepsBack: 1);
      expect(shown(bloc).yearShown, 2025);
      expect(shown(bloc).isHome, isFalse);
      expect(shown(bloc).canStepForward, isTrue);

      bloc.add(const CheckDetailYearStepped(1));
      bloc.add(const CheckDetailYearStepped(1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2027);
      expect(shown(bloc).isHome, isTrue);
      await frames.drain();
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).yearShown, 2027);
      expect(shown(bloc).year!.year, 2027);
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

    test('Home while a stepped year is still being read lands on the '
        'running year', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc, over: threeYears);
      await frames.release();
      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue);
      expect(shown(bloc).yearShown, 2025);

      final from = states.length;
      bloc.add(const CheckDetailYearHome());
      await pumpEventQueue();
      await frames.drain();
      final after = states.sublist(from).cast<CheckDetailShown>();
      expect(after, isNotEmpty);
      for (final state in after) {
        expect(state.yearShown, 2026);
        expect(state.isHome, isTrue);
      }
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).year!.year, 2026);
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
      expect(state.bestStreak, isNull, reason: 'a blocked check has none');
      expect(state.shareKept, isNull);
      expect(state.kept, isNull);
      expect(state.decided, isNull);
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

    // The bloc has no paused branch: this pins the service, which judges a
    // paused check as any other.
    test('a paused check reads as any other (the service\'s pin)', () async {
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

  group('the figures through a re-read', () {
    /// Opens with held frames and a slice of one read, reads it whole;
    /// the whole state.
    Future<CheckDetailShown> wholeRead(CalendarCheckDetailBloc bloc) async {
      frames.hold = true;
      await open(bloc);
      await frames.drain();
      final whole = shown(bloc);
      expect(whole.complete, isTrue);
      expect(whole.bestStreak, isNotNull);
      expect(whole.shareKept, isNotNull);
      expect(whole.kept, isNotNull);
      expect(whole.decided, isNotNull);
      return whole;
    }

    /// [bloc]'s states from [change] until the re-read it starts is whole.
    Future<List<CheckDetailShown>> reread(
      CalendarCheckDetailBloc bloc,
      void Function() change,
    ) async {
      final states = <CheckDetailState>[];
      bloc.stream.listen(states.add);
      change();
      await pumpEventQueue();
      await frames.drain();
      final shownStates = states.cast<CheckDetailShown>();
      expect(shownStates.length, greaterThan(1));
      expect(shownStates.where((s) => s.reading), isNotEmpty);
      expect(shownStates.last.complete, isTrue);
      expect(shownStates.last.reading, isFalse);
      return shownStates;
    }

    void expectFigures(CheckDetailShown state, CheckDetailShown of) {
      expect(state.bestStreak, of.bestStreak);
      expect(state.shareKept, of.shareKept);
      expect(state.kept, of.kept);
      expect(state.decided, of.decided);
    }

    test('an event edit keeps the last figures until the new ones are '
        'whole', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final whole = await wholeRead(bloc);
      final states = await reread(bloc, () => loadCalendar(threeYears));
      for (final state in states.take(states.length - 1)) {
        expectFigures(state, whole);
      }
      final yardstick = historyOf(weekly, threeYears);
      final last = states.last;
      expect(last.bestStreak, yardstick.bestStreak);
      expect(last.shareKept, yardstick.shareKept);
      expect(last.kept, isNot(whole.kept));
      expect(last.kept, yardstick.years.fold<int>(0, (sum, y) => sum + y.kept));
    });

    test(
      'a changed target drops all four in the first state after it',
      () async {
        final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
        addTearDown(bloc.close);
        await wholeRead(bloc);
        final edited = weekly.copyWith(rules: const [CheckRule(target: 6)]);
        final states = await reread(bloc, () => seed([edited, other]));
        final first = states.first;
        expect(first.check, edited);
        expect(first.bestStreak, isNull);
        expect(first.shareKept, isNull);
        expect(first.kept, isNull);
        expect(first.decided, isNull);
        final yardstick = historyOf(edited, twoYears);
        expect(states.last.bestStreak, yardstick.bestStreak);
        expect(states.last.shareKept, yardstick.shareKept);
      },
    );

    test('a renamed category keeps them', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final whole = await wholeRead(bloc);
      final states = await reread(bloc, () {
        CalendarCategories.updateCache(CalendarCategories.all);
        list.askAgain();
      });
      for (final state in states) {
        expectFigures(state, whole);
      }
    });

    test('a new day keeps them', () async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      final whole = await wholeRead(bloc);
      final states = await reread(bloc, () {
        now = DateTime(2026, 12, 8, 10);
        list.askAgain();
      });
      for (final state in states.take(states.length - 1)) {
        expectFigures(state, whole);
      }
      expect(states.last.today, day(2026, 12, 8));
      expect(states.last.kept, isNotNull);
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

  // A page that leaves mid-read closes its bloc inside a frame whose end
  // releases the slice waiting on it, so that slice — or a stream — can
  // land between `close()` and the end of the close. In bloc 9.2.2
  // `isClosed` turns with the event controller, on the first synchronous
  // step of `close()`, which is when `add` starts to throw: the guards ask
  // it, and these pin that nothing gets through.
  group('a close that a frame or a stream crosses', () {
    late BlocObserver previous;
    late _AddedEvents events;

    setUp(() {
      previous = Bloc.observer;
      events = _AddedEvents();
      Bloc.observer = events;
    });

    tearDown(() => Bloc.observer = previous);

    /// A bloc whose next slice waits on a held frame, and its states.
    Future<(CalendarCheckDetailBloc, List<CheckDetailState>)> midRead() async {
      final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
      frames.hold = true;
      final states = await open(bloc, over: threeYears);
      expect(frames.waiting, 1);
      events.added.clear();
      return (bloc, states);
    }

    test('the frame ends in the turn of an unawaited close: nothing is '
        'added and no state follows', () async {
      final (bloc, states) = await midRead();
      final count = states.length;
      final closing = bloc.close();
      await frames.release();
      await closing;
      expect(events.added, isEmpty);
      expect(states, hasLength(count));
    });

    test('the frame fails in the turn of an unawaited close: nothing is '
        'added and no state follows', () async {
      final (bloc, states) = await midRead();
      final count = states.length;
      final closing = bloc.close();
      await frames.fail(StateError('frame'));
      await closing;
      expect(events.added, isEmpty);
      expect(states, hasLength(count));
    });

    final deliveries = <(String, void Function())>[
      // ignore: invalid_use_of_visible_for_testing_member
      ('a list state', () => list.emit(const ChecksLoading())),
      ('a calendar state', () => loadCalendar(twoYears)),
      ('a store change', () => seed([weekly.copyWith(name: 'Legs'), other])),
    ];
    for (final (what, deliver) in deliveries) {
      test('$what delivered right after an unawaited close: nothing is '
          'added and no state follows', () async {
        final (bloc, states) = await midRead();
        final count = states.length;
        final closing = bloc.close();
        deliver();
        await pumpEventQueue();
        await closing;
        expect(events.added, isEmpty);
        expect(states, hasLength(count));
      });
    }
  });

  group('the period sheet (S4c)', () {
    // The running week, Monday-first: Mon Nov 30 – Sun Dec 6.
    final week = day(2026, 11, 30);
    int evidenceAsks(_RecordingService service) =>
        service.asks.where((a) => a == 'evidence').length;

    test('a period opened over a shown state has its evidence at once, '
        'read with the read shown', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).evidence, isNull);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      final evidence = shown(bloc).evidence;
      expect(evidence, isNotNull);
      expect(evidence!.period.start, week);
      expect(
        evidence,
        CalendarCheckReportService().evidence(weekly, week, inputOn(twoYears)),
      );
      expect(evidence.rules.single.rows, isNotEmpty);
      expect(evidenceAsks(service), 1);
    });

    test('one opened before the first read lands gets it with that '
        'read', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc);
      expect(bloc.state, isA<CheckDetailLoading>());
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(bloc.state, isA<CheckDetailLoading>());
      expect(evidenceAsks(service), 0);
      await frames.drain();
      expect(shown(bloc).evidence!.period.start, week);
      expect(evidenceAsks(service), 1);
    });

    test('closed clears it, and nothing more is read', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(shown(bloc).evidence, isNotNull);
      bloc.add(const CheckDetailPeriodClosed());
      await pumpEventQueue();
      expect(shown(bloc).evidence, isNull);
      final asks = evidenceAsks(service);
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).evidence, isNull);
      expect(evidenceAsks(service), asks);
    });

    test('an event edited while it is open reads it again', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      final before = shown(bloc).evidence!;
      expect(
        before.rules.single.rows.map((r) => r.eventId),
        isNot(contains('run')),
      );
      loadCalendar(
        loadedWith([
          daily('gym', day(2025, 1, 1)),
          CalendarEvent(
            id: 'run',
            title: 'Run',
            categoryId: 'gym',
            startDate: day(2026, 12, 1),
          ),
        ]),
      );
      await pumpEventQueue();
      final after = shown(bloc).evidence!;
      expect(after, isNot(before));
      expect(after.rules.single.rows.map((r) => r.eventId), contains('run'));
    });

    test('a left-out save turns its period\'s state', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(
        shown(bloc).evidence!.period.state,
        isNot(CheckPeriodState.excused),
      );
      seed([
        weekly.copyWith(excused: {day(2026, 12, 2)}),
        other,
      ]);
      await pumpEventQueue();
      expect(shown(bloc).evidence!.period.state, CheckPeriodState.excused);
    });

    test('a state that only marks reading keeps the same instance', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc);
      await frames.drain();
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      final before = shown(bloc).evidence;
      expect(before, isNotNull);
      loadCalendar(threeYears);
      await pumpEventQueue();
      expect(shown(bloc).reading, isTrue);
      expect(identical(shown(bloc).evidence, before), isTrue);
      await frames.drain();
      expect(shown(bloc).reading, isFalse);
      expect(shown(bloc).evidence!.period.start, week);
    });

    test('null from the service, opened before the first read lands: '
        'answered with nothing once it has landed, never before', () async {
      final service = _RecordingService()..noEvidence = true;
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      final states = await open(bloc);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(states.whereType<CheckDetailShown>(), isEmpty);
      await frames.drain();
      final shownStates = states.whereType<CheckDetailShown>().toList();
      expect(shownStates, isNotEmpty);
      for (final state in shownStates) {
        expect(state.evidence, isNull);
        expect(state.evidenceFor, week);
      }
      expect(evidenceAsks(service), 1);
    });

    test('a throwing evidence read over a shown state: answered with '
        'nothing', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc).evidenceFor, isNull);
      service.evidenceFailWith = StateError('boom');
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(shown(bloc).evidence, isNull);
      expect(shown(bloc).evidenceFor, week);
      bloc.add(const CheckDetailPeriodClosed());
      await pumpEventQueue();
      expect(shown(bloc).evidenceFor, isNull);
    });

    test('a year step while a period is open keeps the same evidence '
        'instance', () async {
      final service = _RecordingService();
      final bloc = detail(service);
      addTearDown(bloc.close);
      await open(bloc, over: threeYears);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      final before = shown(bloc).evidence;
      expect(before, isNotNull);
      final asks = evidenceAsks(service);
      bloc.add(const CheckDetailYearStepped(-1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);
      expect(identical(shown(bloc).evidence, before), isTrue);
      expect(shown(bloc).evidenceFor, week);
      expect(evidenceAsks(service), asks);
    });

    test('closed while a read is still in slices: cleared, and the read '
        'landing after it reads nothing for it', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc, over: threeYears);
      await frames.release();
      expect(bloc.state, isA<CheckDetailShown>());
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(shown(bloc).evidence, isNotNull);
      expect(frames.waiting, 1, reason: 'the read goes on in slices');
      bloc.add(const CheckDetailPeriodClosed());
      await pumpEventQueue();
      expect(shown(bloc).evidence, isNull);
      expect(shown(bloc).evidenceFor, isNull);
      final asks = evidenceAsks(service);
      await frames.drain();
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).evidence, isNull);
      expect(shown(bloc).evidenceFor, isNull);
      expect(evidenceAsks(service), asks);
    });

    test('opened, closed and opened again within one read: the period\'s '
        'evidence, read once per open', () async {
      final service = _RecordingService();
      final bloc = detail(service, slice: CheckMetrics.readSlice);
      addTearDown(bloc.close);
      frames.hold = true;
      await open(bloc, over: threeYears);
      await frames.release();
      bloc.add(CheckDetailPeriodOpened(week));
      bloc.add(const CheckDetailPeriodClosed());
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      expect(shown(bloc).evidence!.period.start, week);
      expect(shown(bloc).evidenceFor, week);
      expect(evidenceAsks(service), 2);
      await frames.drain();
      expect(shown(bloc).complete, isTrue);
      expect(shown(bloc).evidence!.period.start, week);
      expect(shown(bloc).evidenceFor, week);
      expect(evidenceAsks(service), 2);
    });

    test('copyWith(clearEvidence: true) drops the evidence and its period, '
        'and nothing else', () async {
      final bloc = detail(_RecordingService());
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(CheckDetailPeriodOpened(week));
      await pumpEventQueue();
      final withEvidence = shown(bloc);
      expect(withEvidence.evidence, isNotNull);
      final cleared = withEvidence.copyWith(clearEvidence: true);
      expect(cleared.evidence, isNull);
      expect(cleared.evidenceFor, isNull);
      expect(
        cleared.copyWith(
          evidence: withEvidence.evidence,
          evidenceFor: withEvidence.evidenceFor,
        ),
        withEvidence,
      );
      final nothing = withEvidence.copyWith(
        evidenceFor: week,
        clearEvidence: true,
      );
      expect(nothing.evidence, isNull);
      expect(nothing.evidenceFor, week);
      expect(withEvidence.copyWith(), withEvidence);
    });
  });

  group('custom timeframes (T6)', () {
    CalendarCheck shaped(
      String id, {
      TargetPeriod period = TargetPeriod.week,
      int every = 1,
      bool once = false,
      DateTime? startDay,
      DateTime? endDay,
    }) => CalendarCheck(
      id: id,
      period: period,
      every: every,
      once: once,
      start: once ? CheckStart.date : CheckStart.firstEvent,
      startDay: startDay,
      endDay: endDay,
      rules: const [CheckRule(target: 3)],
      sortOrder: created,
      createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
    );

    Future<CalendarCheckDetailBloc> openOn(CalendarCheck stored) async {
      seed([stored, other]);
      final bloc = detail(_RecordingService(), id: stored.id);
      addTearDown(bloc.close);
      await open(bloc);
      await frames.drain();
      return bloc;
    }

    test('kind is the read\'s shape, and the read\'s check is kept to place '
        'its periods', () async {
      final twoWeeks = shaped('two-weeks', every: 2, startDay: day(2026, 1, 5));
      final bloc = await openOn(twoWeeks);
      final state = shown(bloc);
      expect(state.kind, const CheckShape(unit: TargetPeriod.week, every: 2));
      expect(state.judged, twoWeeks);
      expect(state.isYearly, isFalse);
      expect(state.hasYearNav, isTrue);
      expect(state.yearShown, 2026);
      // Two-week blocks from the week of 5 January: 23 November – 6
      // December holds today, 46 weeks on.
      expect(state.now!.start, day(2026, 11, 23));
      expect(state.now!.end, day(2026, 12, 6));
      expect(state.periods.startOf(today), day(2026, 11, 23));
    });

    for (final (name, edit)
        in <(String, CalendarCheck Function(CalendarCheck))>[
          (
            'a changed count',
            (c) => c.copyWith(every: 2, startDay: day(2026, 1, 5)),
          ),
          ('a changed unit', (c) => c.copyWith(period: TargetPeriod.month)),
          (
            'made one-time',
            (c) => c.copyWith(
              once: true,
              start: CheckStart.date,
              startDay: day(2026, 11, 1),
              endDay: day(2027, 1, 29),
            ),
          ),
        ]) {
      test('$name: held under the read\'s shape until the read under the '
          'new one lands', () async {
        final bloc = detail(_RecordingService(), slice: CheckMetrics.readSlice);
        addTearDown(bloc.close);
        frames.hold = true;
        final states = await open(bloc);
        await frames.drain();
        expect(shown(bloc).kind, TargetPeriod.week);

        final from = states.length;
        final edited = edit(weekly);
        expect(edited.shape, isNot(TargetPeriod.week));
        seed([edited, other]);
        await pumpEventQueue();
        final remarked = states.sublist(from).cast<CheckDetailShown>();
        expect(remarked, isNotEmpty);
        for (final state in remarked) {
          expect(state.reading, isTrue);
          expect(state.check.shape, edited.shape);
          expect(state.kind, TargetPeriod.week);
          expect(state.check.shape != state.kind, isTrue);
        }

        await frames.drain();
        expect(shown(bloc).reading, isFalse);
        expect(shown(bloc).kind, edited.shape);
        expect(shown(bloc).judged, edited);
      });
    }

    test(
      'a period of two years has no nav; its rows are its periods',
      () async {
        final bloc = await openOn(
          shaped(
            'two-years',
            period: TargetPeriod.year,
            every: 2,
            startDay: day(2025, 1, 1),
          ),
        );
        final state = shown(bloc);
        expect(state.isYearly, isTrue);
        expect(state.hasYearNav, isFalse);
        expect(state.yearShown, isNull);
        expect(state.year!.periods.map((p) => (p.start, p.end)), [
          (day(2025, 1, 1), day(2026, 12, 31)),
        ]);
      },
    );

    test('a one-time check has no nav, no streak and no share', () async {
      final bloc = await openOn(
        shaped(
          'once',
          period: TargetPeriod.day,
          once: true,
          startDay: day(2026, 11, 1),
          endDay: day(2027, 1, 29),
        ),
      );
      final state = shown(bloc);
      expect(state.kind.isOnce, isTrue);
      expect(state.isYearly, isFalse);
      expect(state.hasYearNav, isFalse);
      expect(state.streak, 0);
      expect(state.shareKept, isNull);
      expect(state.now!.start, day(2026, 11, 1));
      expect(state.year!.periods.single.start, day(2026, 11, 1));
      expect(state.until, day(2027, 1, 29));
      expect(state.ended, isFalse);
    });

    test('an ended check: its nav starts on its last period\'s year, and '
        'steps no further', () async {
      final bloc = await openOn(shaped('ended', endDay: day(2025, 6, 18)));
      final state = shown(bloc);
      expect(state.ended, isTrue);
      // The week of Wednesday 18 June 2025, Monday-first.
      expect(state.until, day(2025, 6, 22));
      expect(state.now, isNull);
      expect(state.allYears, [2025]);
      expect(state.yearShown, 2025);
      expect(state.runningYear, 2025);
      expect(state.isHome, isTrue);
      expect(state.canStepForward, isFalse);
      expect(state.year!.periods.last.end, day(2025, 6, 22));
      bloc.add(const CheckDetailYearStepped(1));
      await pumpEventQueue();
      expect(shown(bloc).yearShown, 2025);
      expect(shown(bloc).reading, isFalse);
    });

    test('a last day before the first period (FH): ended, with no year, '
        'never an error', () async {
      final bloc = await openOn(shaped('none', endDay: day(2024, 3, 1)));
      final state = shown(bloc);
      expect(state.block, isNull);
      expect(state.ended, isTrue);
      expect(state.until, day(2024, 3, 1));
      expect(state.allYears, isEmpty);
      expect(state.year, isNull);
      expect(state.hasYearNav, isFalse);
    });
  });
}
