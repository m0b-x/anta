import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_categories.dart';
import '../../constants/calendar_check_metrics.dart';
import '../../constants/calendar_checks.dart';
import '../../constants/category_profiles.dart';
import '../../constants/public_holidays.dart';
import '../../database/database_lifecycle.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';
import '../../models/calendar_event.dart';
import '../../services/calendar_check_report_service.dart';
import '../../services/calendar_check_service.dart';
import '../../services/settings_service.dart';
import '../../utils/calendar_check_numbers.dart';
import '../../utils/calendar_check_periods.dart';
import '../../utils/event_agenda.dart';
import '../calendar/calendar_bloc.dart';
import 'calendar_checks_event.dart';
import 'calendar_checks_state.dart';

export 'calendar_checks_event.dart';
export 'calendar_checks_state.dart';

/// The Checks page's bloc (`docs/calendar-checks-roadmap.md` §4.7): the
/// Report's shape — it routes the band's picks, listens to the app-wide
/// [CalendarBloc] and to `CalendarChecks.changes` (AM), and lists through its
/// own [CalendarCheckReportService], owned for the page's life so the memo
/// dies with the page. Read-only: a check is written elsewhere.
///
/// It lists first and reads the streaks after (AX): the list never waits on
/// a history, and the streaks are read in time slices between frames.
/// Events are handled one at a time, so a step pressed while a fold waits
/// for its frame starts from the timeframe that fold settled on.
class CalendarChecksBloc extends Bloc<ChecksEvent, ChecksState> {
  /// [settings] may still be resolving — the page hands over
  /// `SettingsService.getInstance()` unawaited, so `BlocProvider.create`
  /// stays synchronous. [checks] is the store the facade is published from,
  /// handed over the same way and awaited before the facade is first read:
  /// nothing else loads it before this page (the calendar's own load does
  /// not). Null — the suites — reads the facade as it stands; given, a
  /// database switch asks `CalendarCheckService.getInstance()` again on the
  /// next resume. [clock] is what today is read from; [nextFrame] what a
  /// fold waits on before it holds the isolate, and what a streak slice
  /// waits on before the next one; [sliceClock] measures a slice. A suite
  /// with no binding passes a [nextFrame] that completes at once, and a
  /// [sliceClock] that ends a slice after a known number of reads.
  CalendarChecksBloc({
    required CalendarCheckReportService service,
    required CalendarBloc calendar,
    required FutureOr<SettingsService> settings,
    FutureOr<CalendarCheckService>? checks,
    DateTime Function()? clock,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
  }) : _service = service,
       _calendarBloc = calendar,
       _settingsSeed = settings,
       _checksSeed = checks,
       _clock = clock ?? DateTime.now,
       _nextFrame = nextFrame ?? _endOfFrame,
       _sliceClock = sliceClock ?? _stopwatch(),
       super(const ChecksLoading()) {
    // Listened to at once: a seed that fails before the page opens would
    // otherwise surface as an uncaught error.
    unawaited(_checksReady);
    on<ChecksEvent>(_onEvent, transformer: _oneAtATime);
    _calendarSubscription = calendar.stream.listen((state) {
      if (state is CalendarPageLoaded && !isClosed) {
        add(ChecksCalendarChanged(state));
      }
    });
    _storeSubscription = CalendarChecks.changes.listen((_) {
      if (!isClosed) add(const ChecksStoreChanged());
    });
  }

  final CalendarCheckReportService _service;
  final CalendarBloc _calendarBloc;
  final FutureOr<SettingsService> _settingsSeed;
  final FutureOr<CalendarCheckService>? _checksSeed;
  final DateTime Function() _clock;
  final Future<void> Function() _nextFrame;
  final Duration Function() _sliceClock;
  late final StreamSubscription<CalendarPageState> _calendarSubscription;
  late final StreamSubscription<void> _storeSubscription;

  static Future<void> _endOfFrame() => SchedulerBinding.instance.endOfFrame;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// A refold after a pattern became spent takes one more spent pattern
  /// each time, and a store holds no more patterns than this.
  static const int _mostRefolds =
      CheckMetrics.maxChecks * CheckMetrics.maxRules;

  SettingsService? _settings;
  bool _settingsLoaded = false;
  CalendarPageLoaded? _calendar;
  late DateTime _today = _dayOf(_clock());
  CheckTimeframe? _timeframe;
  CalendarAppearance _appearance = const CalendarAppearance();
  bool _hapticFeedback = false;

  late Future<void> _checksReady = _resolveChecks(_checksSeed);

  /// The database generation [_checksReady] was asked under.
  int _checksGeneration = DatabaseLifecycle.generation;

  /// What the last fold read: a context that moves none of it lists the
  /// same, so nothing new is emitted.
  _FoldKey? _lastKey;

  /// The last Ready emitted: what a refold dims, what a fold that throws
  /// falls back to, and where a streak still being read is kept from.
  ChecksReady? _lastReady;

  /// The fold whose streaks are being read; a streak slice queued by an
  /// older fold reads nothing.
  int _generation = 0;
  _StreakRun? _run;

  /// The service, for a suite that proves what the page asks of it.
  @visibleForTesting
  CalendarCheckReportService get service => _service;

  /// What the page asks when it is back in front — the app resumed while it
  /// is the top route, or a route above it popped: a new day moves the
  /// timeframe holding today and asks the rest too.
  void askAgain() {
    // A page's resume or pop can land after its route closed the bloc.
    if (isClosed) return;
    final today = _dayOf(_clock());
    if (today != _today) {
      add(ChecksDayChanged(today));
    } else {
      add(const ChecksResumed());
    }
  }

  static Stream<ChecksEvent> _oneAtATime(
    Stream<ChecksEvent> events,
    Stream<ChecksEvent> Function(ChecksEvent) mapper,
  ) => events.asyncExpand(mapper);

  static DateTime _dayOf(DateTime time) => EventAgenda.dateOnly(time);

  int get _weekStart => _appearance.weekStart.weekday;

  Future<void> _onEvent(ChecksEvent event, Emitter<ChecksState> emit) async {
    switch (event) {
      case ChecksOpened():
        await _open(emit);
      case ChecksCalendarChanged(:final calendar):
        final newest = _calendarBloc.state;
        _calendar = newest is CalendarPageLoaded ? newest : calendar;
        await _fold(emit);
      case ChecksStoreChanged():
        await _fold(emit);
      case ChecksScalePicked(:final scale):
        final shown = _timeframe;
        if (shown == null || _calendar == null) return;
        final day = shown.end.isAfter(_today) ? _today : shown.end;
        _timeframe = CheckTimeframe.holding(scale, day, weekStart: _weekStart);
        if (await _fold(emit)) {
          await _persist((s) => s.setCalendarChecksScale(scale));
        }
      case ChecksStepped(:final direction):
        await _step(direction, emit);
      case ChecksHomePressed():
        final shown = _timeframe;
        if (shown == null || _calendar == null || shown.holdsToday(_today)) {
          return;
        }
        _timeframe = CheckTimeframe.holding(
          shown.scale,
          _today,
          weekStart: _weekStart,
        );
        await _fold(emit);
      case ChecksDayChanged(:final today):
        _moveTo(_dayOf(today));
        await _reread();
        await _fold(emit);
      case ChecksResumed():
        await _resume(emit);
      case ChecksStreaksDue(:final generation):
        _continueStreaks(generation, emit);
    }
  }

  Future<void> _open(Emitter<ChecksState> emit) async {
    var scale = CheckScale.week;
    try {
      final settings = _settings = await _settingsSeed;
      final loaded = await settings.getCalendarChecksSettings();
      _appearance = loaded.appearance;
      _hapticFeedback = loaded.hapticFeedback;
      scale = loaded.scale;
    } catch (e, st) {
      // An unreadable store opens the page on the week rather than leaving
      // it on Loading for good.
      debugPrint('[CalendarChecksBloc] settings read failed: $e\n$st');
    }
    await _checksReady;
    _timeframe = CheckTimeframe.holding(scale, _today, weekStart: _weekStart);
    _settingsLoaded = true;
    final current = _calendarBloc.state;
    if (current is CalendarPageLoaded) _calendar ??= current;
    if (_calendar == null) {
      emit(ChecksLoading(timeframe: _timeframe));
      return;
    }
    await _fold(emit);
  }

  Future<void> _resolveChecks(FutureOr<CalendarCheckService>? seed) async {
    if (seed == null) return;
    try {
      await seed;
    } catch (e, st) {
      // The facade stays as it is — empty, unless someone else loaded it —
      // and the page lists what it holds.
      debugPrint('[CalendarChecksBloc] checks load failed: $e\n$st');
    }
  }

  /// Asks the new database's store after a switch since [_checksReady] was
  /// asked; true when it did. With no seed there is no store to follow.
  bool _followDatabaseSwitch() {
    final generation = DatabaseLifecycle.generation;
    if (_checksSeed == null || generation == _checksGeneration) return false;
    _checksGeneration = generation;
    _checksReady = _resolveChecks(CalendarCheckService.getInstance());
    return true;
  }

  Future<void> _step(int direction, Emitter<ChecksState> emit) async {
    final shown = _timeframe;
    if (shown == null || _calendar == null || direction == 0) return;
    final refused = direction < 0
        ? !shown.canStepBack(_today)
        : shown.holdsToday(_today);
    if (refused) return;
    _timeframe = shown.stepped(direction.sign);
    await _fold(emit);
  }

  /// The day moved under an open page: the timeframe that held the old
  /// today follows it; one paged away stays where it is.
  void _moveTo(DateTime today) {
    if (today == _today) return;
    final before = _today;
    _today = today;
    final shown = _timeframe;
    if (shown != null && shown.holdsToday(before)) {
      _timeframe = CheckTimeframe.holding(
        shown.scale,
        today,
        weekStart: _weekStart,
      );
    }
  }

  /// Re-reads the appearance, whose week start may have moved in the
  /// settings while the page was covered or the app away, and the haptic
  /// switch. The scale is the page's own and is not re-read.
  Future<void> _reread() async {
    final settings = _settings;
    if (!_settingsLoaded || settings == null) return;
    try {
      final loaded = await settings.getCalendarChecksSettings();
      if (loaded.appearance.weekStart != _appearance.weekStart) {
        _followWeekStart(loaded.appearance.weekStart.weekday);
      }
      _appearance = loaded.appearance;
      _hapticFeedback = loaded.hapticFeedback;
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] settings re-read failed: $e\n$st');
    }
  }

  /// A week timeframe on a week start just changed: the one that held today
  /// becomes the week holding today, any other the week holding its fourth
  /// day — the one most of its days fall in. A month or a year has no week
  /// start.
  void _followWeekStart(int weekStart) {
    final shown = _timeframe;
    if (shown == null || shown.scale != CheckScale.week) return;
    final start = shown.start;
    final day = shown.holdsToday(_today)
        ? _today
        : DateTime.utc(start.year, start.month, start.day + 3);
    _timeframe = CheckTimeframe.holding(
      CheckScale.week,
      day,
      weekStart: weekStart,
    );
  }

  Future<void> _resume(Emitter<ChecksState> emit) async {
    if (!_settingsLoaded) return;
    await _reread();
    if (_followDatabaseSwitch()) await _checksReady;
    // No Folding here: a resume usually changes nothing, and the key then
    // emits nothing at all.
    await _fold(emit, dim: false);
  }

  /// Writes a pick through [write]; a store that fails keeps the pick on
  /// screen for this visit and logs.
  Future<void> _persist(
    Future<void> Function(SettingsService settings) write,
  ) async {
    final settings = _settings;
    if (settings == null) return;
    try {
      await write(settings);
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] settings write failed: $e\n$st');
    }
  }

  /// Lists the checks the current context asks for; false only when the
  /// fold threw. A context that moved nothing the fold reads emits the last
  /// list again under the current look — an equal state, which emit drops —
  /// so a calendar state that changed nothing never flickers the page.
  /// [dim] emits Folding first and waits a frame: the band titles the new
  /// timeframe at once, and a route's first frame never waits on a fold.
  Future<bool> _fold(Emitter<ChecksState> emit, {bool dim = true}) async {
    final context = _context();
    if (context == null) return true;
    final last = _lastReady;
    if (last != null && _keyOf(context) == _lastKey) {
      emit(_lastReady = _relooked(last));
      return true;
    }
    if (dim) {
      final checks = CalendarChecks.all;
      emit(
        ChecksFolding(
          previous: last,
          timeframe: context.timeframe,
          today: context.today,
          appearance: _appearance,
          hapticFeedback: _hapticFeedback,
          full: checks.length >= CheckMetrics.maxChecks,
          empty: checks.isEmpty,
        ),
      );
      await _nextFrame();
      if (isClosed) return false;
    }
    try {
      _settle(emit, context);
      return true;
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] fold failed: $e\n$st');
      // The pick is undone and the list it replaced comes back, so the page
      // never stays dimmed over a fold that will not land.
      if (last == null) {
        emit(ChecksLoading(timeframe: _timeframe));
      } else {
        _timeframe = last.timeframe;
        emit(_lastReady = _relooked(last));
      }
      return false;
    }
  }

  ChecksReady _relooked(ChecksReady ready) =>
      ready.withLook(appearance: _appearance, hapticFeedback: _hapticFeedback);

  /// The fold proper: every live check over the timeframe without streaks,
  /// then the first streak slice — before anything is emitted, so a cheap
  /// page emits once, with its streaks. A pattern spent by the slice stops
  /// its check (AW), and what was listed before it no longer holds: the fold
  /// starts again rather than show a verdict for a stopped check.
  void _settle(Emitter<ChecksState> emit, _Context context) {
    final calendar = context.calendar;
    // No reader closures: the service's memo keys on them, and a fresh one
    // each fold would start a new memo generation every time.
    final input = CheckReportInput(
      events: calendar.allEvents,
      today: context.today,
      weekStart: context.weekStart,
      occurrenceRevision: calendar.occurrenceRevision,
      membershipRevision: calendar.membershipRevision,
      presenceRevision: calendar.presenceRevision,
    );
    final generation = _generation + 1;
    final holdsToday = context.timeframe.holdsToday(context.today);
    _StreakRun run;
    for (var asks = 0; ; asks++) {
      final checks = CalendarChecks.all;
      final summaries = _service.summaries(
        checks,
        context.timeframe,
        input,
        streaks: false,
      );
      run = _StreakRun(
        generation: generation,
        timeframe: context.timeframe,
        today: context.today,
        input: input,
        checks: checks,
        summaries: summaries,
        toRead: [
          if (holdsToday)
            for (final summary in summaries)
              if (summary.check.enabled && summary.block == null) summary.check,
        ],
      );
      final spent = CheckNumberReader.spentRevision;
      _readSlice(run);
      if (CheckNumberReader.spentRevision == spent || asks >= _mostRefolds) {
        break;
      }
    }
    _generation = generation;
    _run = run;
    _lastKey = _keyOf(context);
    _emitRun(emit, run);
  }

  /// The next slice of [generation]'s streaks; one from an older fold is
  /// stale and reads nothing.
  void _continueStreaks(int generation, Emitter<ChecksState> emit) {
    final run = _run;
    if (run == null || generation != _generation || !run.pending) return;
    try {
      final spent = CheckNumberReader.spentRevision;
      _readSlice(run);
      if (CheckNumberReader.spentRevision != spent) {
        final context = _context();
        if (context != null) {
          _settle(emit, context);
          return;
        }
      }
      _emitRun(emit, run);
    } catch (e, st) {
      // The reads stop where they are: a check not read yet keeps the
      // streak it showed.
      debugPrint('[CalendarChecksBloc] streak read failed: $e\n$st');
      run.stop();
      _emitRun(emit, run);
    }
  }

  /// Reads streaks until the slice's time is up, at least one read: each
  /// check in turn, a history year more per read until its read is whole.
  /// A year read before comes from the service's memo, so a read judges
  /// one year at most.
  void _readSlice(_StreakRun run) {
    final started = _sliceClock();
    while (run.pending) {
      final check = run.toRead[run.index];
      final read = _service.streakWithin(
        check,
        run.input,
        listed: run.checks,
        years: run.years,
      );
      if (read.complete) {
        run.done[check.id] = read.streak;
        run.index++;
        run.years = 1;
      } else {
        run.years++;
      }
      if (_sliceClock() - started >= CheckMetrics.streakSlice) return;
    }
  }

  /// Emits [run] as it stands, and queues its next slice behind a frame
  /// while reads are left. A check whose read is not whole keeps the streak
  /// the last Ready showed for that very check — never a partial count,
  /// which would grow under the user's eyes — or none.
  void _emitRun(Emitter<ChecksState> emit, _StreakRun run) {
    final shown = {
      for (final summary in _lastReady?.summaries ?? const <CheckSummary>[])
        summary.check.id: summary,
    };
    final reading = {for (final check in run.toRead) check.id};
    final summaries = List<CheckSummary>.unmodifiable([
      for (final summary in run.summaries)
        if (run.done[summary.check.id] case final streak?)
          summary.withStreak(streak)
        else if (reading.contains(summary.check.id))
          summary.withStreak(
            _keptStreak(shown[summary.check.id], summary.check),
          )
        else
          summary,
    ]);
    final ready = ChecksReady(
      summaries: summaries,
      groups: ChecksGroup.of(summaries),
      streaksPending: run.pending,
      timeframe: run.timeframe,
      today: run.today,
      appearance: _appearance,
      hapticFeedback: _hapticFeedback,
      full: run.checks.length >= CheckMetrics.maxChecks,
      empty: run.checks.isEmpty,
    );
    _lastReady = ready;
    emit(ready);
    if (run.pending) _queueSlice(run.generation);
  }

  static int _keptStreak(CheckSummary? shown, CalendarCheck check) =>
      shown != null && shown.check == check ? shown.streak : 0;

  /// The next slice waits for a frame outside the handler, so the events
  /// queued meanwhile go first.
  void _queueSlice(int generation) {
    unawaited(
      _nextFrame().then(
        (_) {
          if (!isClosed && generation == _generation) {
            add(ChecksStreaksDue(generation));
          }
        },
        onError: (Object e, StackTrace st) {
          debugPrint('[CalendarChecksBloc] frame wait failed: $e\n$st');
        },
      ),
    );
  }

  _Context? _context() {
    final calendar = _calendar;
    final timeframe = _timeframe;
    if (!_settingsLoaded || calendar == null || timeframe == null) return null;
    return (
      calendar: calendar,
      timeframe: timeframe,
      today: _today,
      weekStart: _appearance.weekStart,
    );
  }

  _FoldKey _keyOf(_Context context) {
    final calendar = context.calendar;
    return _FoldKey(
      events: calendar.allEvents,
      occurrenceRevision: calendar.occurrenceRevision,
      membershipRevision: calendar.membershipRevision,
      presenceRevision: calendar.presenceRevision,
      categoriesRevision: CalendarCategories.revision,
      holidaysRevision: PublicHolidays.revision,
      profilesRevision: CategoryProfiles.revision,
      checksRevision: CalendarChecks.revision,
      spentRevision: CheckNumberReader.spentRevision,
      today: context.today,
      weekStart: context.weekStart,
      timeframe: context.timeframe,
    );
  }

  @override
  Future<void> close() async {
    // Closed before the cancels are awaited: a fold whose frame ends in
    // between then sees [isClosed] and emits nothing.
    final closing = super.close();
    await _calendarSubscription.cancel();
    await _storeSubscription.cancel();
    return closing;
  }
}

typedef _Context = ({
  CalendarPageLoaded calendar,
  CheckTimeframe timeframe,
  DateTime today,
  CalendarWeekStart weekStart,
});

/// One fold's streak reads, resumed slice by slice: [toRead] in list order,
/// the one at [index] read [years] history years deep so far.
class _StreakRun {
  _StreakRun({
    required this.generation,
    required this.timeframe,
    required this.today,
    required this.input,
    required this.checks,
    required this.summaries,
    required this.toRead,
  });

  final int generation;
  final CheckTimeframe timeframe;
  final DateTime today;
  final CheckReportInput input;

  /// The list handed to `summaries`, and so to every streak read: the
  /// checks of one page share their history scans.
  final List<CalendarCheck> checks;
  final List<CheckSummary> summaries;

  /// The checks whose streak is read: enabled and judged, on the timeframe
  /// holding today.
  final List<CalendarCheck> toRead;

  /// Each check's whole streak, by id, once read.
  final Map<String, int> done = {};
  int index = 0;
  int years = 1;

  bool get pending => index < toRead.length;

  void stop() => index = toRead.length;
}

/// Everything a fold reads, by identity where the calendar compares by
/// identity: two equal keys list the same. The facades' revisions move with
/// no calendar revision — a category, a holiday, a profile, a check written,
/// a pattern spent — so each is here.
class _FoldKey {
  const _FoldKey({
    required this.events,
    required this.occurrenceRevision,
    required this.membershipRevision,
    required this.presenceRevision,
    required this.categoriesRevision,
    required this.holidaysRevision,
    required this.profilesRevision,
    required this.checksRevision,
    required this.spentRevision,
    required this.today,
    required this.weekStart,
    required this.timeframe,
  });

  final List<CalendarEvent> events;
  final int occurrenceRevision;
  final int membershipRevision;
  final int presenceRevision;
  final int categoriesRevision;
  final int holidaysRevision;
  final int profilesRevision;
  final int checksRevision;
  final int spentRevision;
  final DateTime today;
  final CalendarWeekStart weekStart;
  final CheckTimeframe timeframe;

  @override
  bool operator ==(Object other) =>
      other is _FoldKey &&
      identical(events, other.events) &&
      occurrenceRevision == other.occurrenceRevision &&
      membershipRevision == other.membershipRevision &&
      presenceRevision == other.presenceRevision &&
      categoriesRevision == other.categoriesRevision &&
      holidaysRevision == other.holidaysRevision &&
      profilesRevision == other.profilesRevision &&
      checksRevision == other.checksRevision &&
      spentRevision == other.spentRevision &&
      today == other.today &&
      weekStart == other.weekStart &&
      timeframe == other.timeframe;

  @override
  int get hashCode => Object.hash(
    identityHashCode(events),
    occurrenceRevision,
    membershipRevision,
    presenceRevision,
    categoriesRevision,
    holidaysRevision,
    profilesRevision,
    checksRevision,
    spentRevision,
    today,
    weekStart,
    timeframe,
  );
}
