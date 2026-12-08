import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_categories.dart';
import '../../constants/calendar_check_metrics.dart';
import '../../constants/calendar_checks.dart';
import '../../constants/category_kinds.dart';
import '../../constants/category_profiles.dart';
import '../../constants/public_holidays.dart';
import '../../database/database_lifecycle.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';
import '../../models/calendar_event.dart';
import '../../services/alert_scheduler.dart';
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
/// dies with the page.
///
/// It writes what the page's editor hands back through the store its list
/// is read from, and emits nothing for a write: the store republishes the
/// facade, and the relist arrives as the [ChecksStoreChanged] a write from
/// any surface sends, queued behind the write.
///
/// It lists first and reads the streaks after (AX): the list never waits on
/// a history. Both are read in time slices between frames (AZ), each read a
/// [CheckSlicedRead], so a pattern that stays just under its budget on long
/// notes never holds a frame. Events are handled one at a time, so a step
/// pressed while a fold waits for its frame starts from the timeframe that
/// fold settled on.
class CalendarChecksBloc extends Bloc<ChecksEvent, ChecksState> {
  /// [settings] may still be resolving — the page hands over
  /// `SettingsService.getInstance()` unawaited, so `BlocProvider.create`
  /// stays synchronous. [checks] is the store the facade is published from,
  /// handed over the same way and awaited before the facade is first read:
  /// nothing else loads it before this page (the calendar's own load does
  /// not). Null — the suites — reads the facade as it stands; given, a
  /// database switch asks `CalendarCheckService.getInstance()` again on the
  /// next resume or new day. [clock] is what today is read from;
  /// [nextFrame] what a fold waits on before it holds the isolate, and what
  /// a read slice waits on before the next one; [sliceClock] measures a
  /// slice. A suite
  /// with no binding passes a [nextFrame] that completes at once, and a
  /// [sliceClock] that ends a slice after a known number of reads.
  /// [allAlertsReconciler] is the pass a spent or forgiven pattern asks for
  /// ([_heedSpent]), the calendar bloc's seam.
  CalendarChecksBloc({
    required CalendarCheckReportService service,
    required CalendarBloc calendar,
    required FutureOr<SettingsService> settings,
    FutureOr<CalendarCheckService>? checks,
    DateTime Function()? clock,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
    AllAlertsReconciler? allAlertsReconciler,
  }) : _service = service,
       _calendarBloc = calendar,
       _settingsSeed = settings,
       _checksSeed = checks,
       _clock = clock ?? DateTime.now,
       _nextFrame = nextFrame ?? _endOfFrame,
       _sliceClock = sliceClock ?? _stopwatch(),
       _reconcileAllAlerts =
           allAlertsReconciler ?? AlertScheduler.reconcileAllQuietly,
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
  final AllAlertsReconciler _reconcileAllAlerts;
  late final StreamSubscription<CalendarPageState> _calendarSubscription;
  late final StreamSubscription<void> _storeSubscription;

  static Future<void> _endOfFrame() => SchedulerBinding.instance.endOfFrame;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// A run started again after a pattern became spent takes one more spent
  /// pattern each time, and a store holds no more patterns than this.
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

  /// The store [_checksReady] resolved last — the one the facade the list
  /// reads is published from, and so the one a write goes through. Null
  /// with no seed and after a seed failed: a write is then refused.
  CalendarCheckService? _store;

  /// The [CheckNumberReader.spentRevision] this bloc last heard of, from the
  /// moment it was built: a move before then is not its to report.
  int _spentSeen = CheckNumberReader.spentRevision;

  /// What the list being read or shown was made from: a context that moves
  /// none of it lists the same, so nothing new is emitted. Null once a fold
  /// threw and left no whole list behind: the next fold lists again.
  _FoldKey? _lastKey;

  /// The last Ready emitted: what a refold dims and what a fold that throws
  /// puts back; [_readyKey] is what it was made from.
  ChecksReady? _lastReady;
  _FoldKey? _readyKey;

  /// A check a save created whose row no list has shown yet: put on the
  /// first Ready that holds it ([_marked]) and forgotten then. A fold
  /// overtaken before it lands keeps it for the next.
  String? _created;

  /// Each check's last whole streak, by id, with what judged it: shown while
  /// a later read of that check is not whole and it still judges the same,
  /// across folds — a past timeframe reads no streak, so ◄ then ► would
  /// otherwise show none until the read is whole again.
  final Map<String, ({CheckJudging judging, int streak})> _streaks = {};

  /// The fold whose reads run; a slice queued by an older fold reads
  /// nothing.
  int _generation = 0;
  _ReadRun? _run;

  /// A picked scale not yet stored: stored when a list of that scale lands,
  /// even one a later step started, so a step pressed before the pick's
  /// list landed never leaves the new scale on screen and the old one
  /// stored. A later pick replaces it; a list landing on another scale —
  /// the one a failed fold put back, say — drops it. A fold that throws
  /// stores nothing: only a list that lands does.
  CheckScale? _unstored;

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
        // The page sends every pick and the bloc judges it here, in the
        // order the picks arrive: a pick of the week queued behind one of
        // the month is not the scale this timeframe is on, and lands last.
        if (shown == null || _calendar == null || shown.scale == scale) {
          return;
        }
        final day = shown.end.isAfter(_today) ? _today : shown.end;
        _timeframe = CheckTimeframe.holding(scale, day, weekStart: _weekStart);
        _unstored = scale;
        await _fold(emit);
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
        await _refresh();
        await _fold(emit);
      case ChecksResumed():
        await _resume(emit);
      case ChecksReadDue(:final generation):
        await _continueReads(generation, emit);
      // Each write is awaited before `?.`: a null [done] would skip its
      // argument, and the write with it.
      case ChecksSaveRequested(:final check, :final base, :final done):
        final written = await _write(
          'save',
          (store) => _save(store, check, base: base),
        );
        done?.complete(written);
      case ChecksDeleteRequested(:final id, :final done):
        final written = await _write('delete', (store) async {
          await store.delete(id);
          return true;
        });
        done?.complete(written);
      case ChecksEnabledRequested(:final id, :final enabled, :final done):
        final written = await _write(
          'enable',
          (store) => store.setEnabled(id, enabled),
        );
        done?.complete(written);
      case ChecksLeaveOutRequested(:final done):
        var outcome = CheckLeaveOutOutcome.refused;
        await _write('leave out', (store) async {
          outcome = await _leaveOut(store, event);
          return outcome != CheckLeaveOutOutcome.refused;
        });
        done?.complete(outcome);
    }
  }

  /// [request] applied to its check as stored now, in this one-at-a-time
  /// handler (EI): an edit queued before the press has landed, so its
  /// period is the one judged and its fields are the ones kept. Left out,
  /// the period's start joins the set; counted again, every stored day the
  /// period holds leaves it, since a stored day need not be its start once
  /// the week start has moved. Counting again is never past the cap.
  Future<CheckLeaveOutOutcome> _leaveOut(
    CalendarCheckService store,
    ChecksLeaveOutRequested request,
  ) async {
    final check = CalendarChecks.byId(request.id);
    if (check == null || !check.isReadable) {
      return CheckLeaveOutOutcome.refused;
    }
    // The sheet's figures and words were a [request.kind]'s: under another
    // period its start would leave out a whole month under a week's words
    // (DZ). Nothing is said — the read under the new period closes it.
    if (check.period != request.kind) return CheckLeaveOutOutcome.nothingToSend;
    final excused = request.leaveOut
        ? {...check.excused, request.start}
        : {
            for (final day in check.excused)
              if (day.isBefore(request.start) || day.isAfter(request.end)) day,
          };
    // Past the cap the store keeps the newest days, and would drop this one
    // or the oldest unsaid (CV).
    if (excused.length > CheckMetrics.maxExcused) {
      return CheckLeaveOutOutcome.refused;
    }
    if (setEquals(excused, check.excused)) {
      return CheckLeaveOutOutcome.nothingToSend;
    }
    return await _save(store, check.copyWith(excused: excused))
        ? CheckLeaveOutOutcome.written
        : CheckLeaveOutOutcome.refused;
  }

  /// Runs [write] against the store once it has resolved; `false` with no
  /// store, and for a write that throws — a completer completed with an
  /// error nobody awaits would surface as an unhandled one. A database
  /// switch is followed first: only a resume or a new day follows it
  /// otherwise, and a write in between would reach the old database.
  Future<bool> _write(
    String what,
    Future<bool> Function(CalendarCheckService store) write,
  ) async {
    _followDatabaseSwitch();
    await _checksReady;
    final store = _store;
    if (store == null) return false;
    try {
      return await write(store);
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] $what failed: $e\n$st');
      return false;
    }
  }

  /// Creates [check] when it has no id, else writes it in place; then
  /// forgives every pattern of the check as stored (AW), before the relist
  /// the write queued reads it.
  ///
  /// The patterns of [check] are forgiven too, each number once: a re-read
  /// that fails leaves the facade on the old check, and only its patterns
  /// would be forgiven.
  ///
  /// A forgiveness that throws is logged and the save still answers true:
  /// the row is written, and a refusal would say it was not.
  ///
  /// A save equal to the live check asks nothing of the store (the digests'
  /// rule): a stamped no-op could win a merge over a real edit made on
  /// another device. The DAO skips an unchanged upsert too; this answers
  /// before the write chain and the re-read, and leans on no store's own
  /// guard.
  ///
  /// An edit with its form's [base] lands on the live check as read here,
  /// in this one-at-a-time handler, so a save queued behind another — or
  /// behind a pull — reads what that one left (EH); what is written, and
  /// compared, is that landing. One whose check is gone or no longer
  /// readable goes to the store as it came, which refuses it.
  Future<bool> _save(
    CalendarCheckService store,
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    var written = check;
    final CalendarCheck stored;
    if (check.id.isEmpty) {
      final created = await store.create(check);
      if (created == null) return false;
      stored = created;
      _created = created.id;
    } else {
      final live = CalendarChecks.byId(check.id);
      if (base != null && live != null && live.isReadable) {
        written = check.landOn(live, from: base);
      }
      if (live == written) return true;
      if (!await store.save(written)) return false;
      // The store normalises what it writes, and a reader is keyed on the
      // number as stored.
      stored = CalendarChecks.byId(check.id) ?? written;
    }
    try {
      final numbers = {
        for (final rule in [...stored.rules, ...written.rules]) ?rule.number,
      };
      numbers.forEach(_service.forgive);
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] forgive failed: $e\n$st');
    }
    return true;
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
    _timeframe = CheckTimeframe.holding(scale, _today, weekStart: _weekStart);
    // Titled before the store is waited for, so the band names its
    // timeframe while the checks load.
    emit(ChecksLoading(timeframe: _timeframe));
    await _checksReady;
    _settingsLoaded = true;
    final current = _calendarBloc.state;
    if (current is CalendarPageLoaded) _calendar ??= current;
    if (_calendar == null) return;
    await _fold(emit);
  }

  Future<void> _resolveChecks(FutureOr<CalendarCheckService>? seed) async {
    if (seed == null) return;
    try {
      _store = await seed;
    } catch (e, st) {
      _store = null;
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
  /// becomes the week holding today, any other the week holding its middle
  /// day — the one most of its days fall in. A month or a year has no week
  /// start.
  void _followWeekStart(int weekStart) {
    final shown = _timeframe;
    if (shown == null || shown.scale != CheckScale.week) return;
    final day = shown.holdsToday(_today)
        ? _today
        : CalendarCheckPeriods(
            TargetPeriod.week,
            weekStart: _weekStart,
          ).middleOf(shown.start);
    _timeframe = CheckTimeframe.holding(
      CheckScale.week,
      day,
      weekStart: weekStart,
    );
  }

  /// What a resume and a new day both ask again: the settings, and the
  /// store after a database switch — a resume across midnight arrives as a
  /// day change.
  Future<void> _refresh() async {
    await _reread();
    if (_followDatabaseSwitch()) await _checksReady;
  }

  Future<void> _resume(Emitter<ChecksState> emit) async {
    if (!_settingsLoaded) return;
    await _refresh();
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

  /// Lists the checks the current context asks for. A context that moved
  /// nothing the fold reads emits the last list again under the current
  /// look — an equal state, which emit drops — so a calendar state that
  /// changed nothing never flickers the page. The one exception is the
  /// first such ask after a create: the list on screen is the marked one
  /// ([_marked]) and [_lastReady] the unmarked, so the relist is emitted
  /// once, unmarked, and draws nothing differently; the mark stays in the
  /// state's equality so that a marked list is never dropped as equal to
  /// the one before it. While the last list is still being read, its reads
  /// go on. [dim] emits Folding first and waits a frame: the band titles
  /// the new timeframe at once, and a route's first frame never waits on a
  /// fold. A picked scale still to store is stored once a list of its scale
  /// lands ([_storeLanded]).
  Future<void> _fold(Emitter<ChecksState> emit, {bool dim = true}) async {
    final context = _context();
    if (context == null) return;
    if (_keyOf(context) == _lastKey) {
      final run = _run;
      if (run != null && !run.landed) {
        emit(_folding(run.timeframe, run.today, run.checks));
        return;
      }
      final last = _lastReady;
      if (last != null) {
        emit(_marked(_lastReady = _relooked(last)));
        await _storeLanded(last.scale);
        return;
      }
    }
    final generation = ++_generation;
    _run = null;
    final _ReadRun run;
    try {
      if (dim) {
        emit(_folding(context.timeframe, context.today, CalendarChecks.all));
        await _nextFrame();
        if (isClosed) return;
      }
      final checks = CalendarChecks.all;
      _forgetGone(checks);
      _lastKey = _keyOf(context);
      run = _run = _readSlice(
        _ReadRun(
          generation: generation,
          timeframe: context.timeframe,
          today: context.today,
          input: inputOf(
            context.calendar,
            today: context.today,
            weekStart: context.weekStart,
          ),
          checks: checks,
          categoriesRevision: CalendarCategories.revision,
        ),
      );
    } catch (e, st) {
      _failed(emit, 'fold', e, st);
      return;
    }
    await _emitRun(emit, run);
  }

  /// A fold, a slice or a frame wait that threw. The list shown last comes
  /// back — the timeframe with it, no longer pending — only when it was made
  /// for the same day and the same week start; otherwise the timeframe stays
  /// the one the new day or week start asked for, on Loading, and the next
  /// event that folds lists again. Never left on Folding over a fold that
  /// will not land.
  void _failed(
    Emitter<ChecksState> emit,
    String what,
    Object error,
    StackTrace stack,
  ) {
    debugPrint('[CalendarChecksBloc] $what failed: $error\n$stack');
    _run = null;
    final last = _lastReady;
    final key = _readyKey;
    if (last != null &&
        key != null &&
        key.today == _today &&
        key.weekStart == _appearance.weekStart) {
      _timeframe = last.timeframe;
      // A list whose streaks were still being read is read again by the
      // next event that folds.
      _lastKey = last.streaksPending ? null : key;
      emit(_marked(_lastReady = _relooked(last, streaksPending: false)));
      return;
    }
    _lastKey = null;
    _lastReady = null;
    _readyKey = null;
    emit(ChecksLoading(timeframe: _timeframe));
  }

  ChecksFolding _folding(
    CheckTimeframe timeframe,
    DateTime today,
    List<CalendarCheck> checks,
  ) => ChecksFolding(
    previous: _lastReady,
    timeframe: timeframe,
    today: today,
    appearance: _appearance,
    hapticFeedback: _hapticFeedback,
    full: checks.length >= CheckMetrics.maxChecks,
    empty: checks.isEmpty,
    categoriesRevision: CalendarCategories.revision,
  );

  /// [ready] as it is emitted: marked with [_created] when it is the first
  /// list to hold that check, which is then forgotten. [_lastReady] keeps
  /// the unmarked list, so a relist of it reveals nothing again.
  ChecksReady _marked(ChecksReady ready) {
    final created = _created;
    if (created == null ||
        !ready.summaries.any((summary) => summary.check.id == created)) {
      return ready;
    }
    _created = null;
    return ready.withCreated(created);
  }

  ChecksReady _relooked(ChecksReady ready, {bool? streaksPending}) {
    final looked = ready.withLook(
      appearance: _appearance,
      hapticFeedback: _hapticFeedback,
    );
    if (streaksPending == null || streaksPending == ready.streaksPending) {
      return looked;
    }
    return ChecksReady(
      summaries: looked.summaries,
      groups: looked.groups,
      streaksPending: streaksPending,
      timeframe: looked.timeframe,
      today: looked.today,
      appearance: looked.appearance,
      hapticFeedback: looked.hapticFeedback,
      full: looked.full,
      empty: looked.empty,
      categoriesRevision: looked.categoriesRevision,
    );
  }

  /// A list of [scale] has landed: the scale still to store is stored when
  /// it is that one, and dropped when it is not.
  Future<void> _storeLanded(CheckScale scale) async {
    final unstored = _unstored;
    if (unstored == null) return;
    _unstored = null;
    if (unstored == scale) {
      await _persist((settings) => settings.setCalendarChecksScale(scale));
    }
  }

  /// Drops the streaks kept for checks gone from the store.
  void _forgetGone(List<CalendarCheck> checks) {
    if (_streaks.isEmpty) return;
    final ids = {for (final check in checks) check.id};
    _streaks.removeWhere((id, _) => !ids.contains(id));
  }

  /// What every checks surface asks the report service with, built one way
  /// so a check's page and the list read the same answers. No reader
  /// closures: the service's memo keys on them, and a fresh one each read
  /// would start a new memo generation every time.
  static CheckReportInput inputOf(
    CalendarPageLoaded calendar, {
    required DateTime today,
    required CalendarWeekStart weekStart,
  }) => CheckReportInput(
    events: calendar.allEvents,
    today: today,
    weekStart: weekStart,
    occurrenceRevision: calendar.occurrenceRevision,
    membershipRevision: calendar.membershipRevision,
    presenceRevision: calendar.presenceRevision,
  );

  /// The next slice of [generation]'s reads; one from an older fold is
  /// stale and reads nothing.
  Future<void> _continueReads(int generation, Emitter<ChecksState> emit) async {
    final run = _run;
    if (run == null || generation != _generation || !run.pending) return;
    final failure = run.frameFailure;
    if (failure != null) {
      _failed(emit, 'frame wait', failure.error, failure.stack);
      return;
    }
    final _ReadRun next;
    try {
      next = _run = _readSlice(run);
    } catch (e, st) {
      _failed(emit, 'read', e, st);
      return;
    }
    await _emitRun(emit, next);
  }

  /// Advances [run]'s reads until the slice's time is up, at least one —
  /// each a [CheckSlicedRead], which scans no text past the slice but the
  /// first new one it meets. A pattern spent meanwhile (AW) stops its check,
  /// and what was read before no longer holds: the run starts again, once
  /// per pattern newly spent and so [_mostRefolds] times at most. Returns
  /// the run that reads on.
  _ReadRun _readSlice(_ReadRun run) {
    final started = _sliceClock();
    bool over() => _sliceClock() - started >= CheckMetrics.readSlice;
    do {
      final spent = CheckNumberReader.spentRevision;
      _advance(run, over);
      if (CheckNumberReader.spentRevision != spent &&
          run.refolds < _mostRefolds) {
        _heedSpent();
        final context = _context();
        if (context != null) _lastKey = _keyOf(context);
        final checks = CalendarChecks.all;
        _forgetGone(checks);
        run = run.again(checks);
      }
    } while (run.pending && !over());
    return run;
  }

  /// One read of [run] under [over]: the next check's summary while the
  /// list is not whole, then each streak a history year deeper per read
  /// until it is whole (AX) — a year read before comes from the service's
  /// memo, so a read judges one year at most.
  void _advance(_ReadRun run, bool Function() over) {
    if (!run.listed) {
      final check = run.checks[run.summaries.length];
      final read = run.summaryRead ??= CheckSlicedRead(
        () => _service.summary(
          check,
          run.timeframe,
          run.input,
          listed: run.checks,
        ),
      );
      if (!read.advance(over)) return;
      run.summaryRead = null;
      run.summaries.add(read.answer);
      if (run.listed && run.timeframe.holdsToday(run.today)) {
        run.toRead = [
          for (final summary in run.summaries)
            if (summary.check.enabled && summary.block == null) summary.check,
        ];
      }
      return;
    }
    if (!run.pending) return;
    final check = run.toRead[run.index];
    final years = run.years;
    final read = run.streakRead ??= CheckSlicedRead(
      () => _service.streakWithin(
        check,
        run.input,
        listed: run.checks,
        years: years,
      ),
    );
    if (!read.advance(over)) return;
    run.streakRead = null;
    final streak = read.answer;
    if (!streak.complete) {
      run.years++;
      return;
    }
    run.done[check.id] = streak.streak;
    _streaks[check.id] = (judging: check.judging, streak: streak.streak);
    run.index++;
    run.years = 1;
  }

  /// Emits [run] as it stands, and queues its next slice behind a frame
  /// while reads are left. Until its list is whole the page stays on
  /// Folding — or on the list it shows, when the run started again after
  /// that list landed. A check whose streak read is not whole shows the last
  /// whole streak read for it while it judges the same — never a partial
  /// count, which would grow under the user's eyes — or none. A picked
  /// scale is stored once its list has landed.
  Future<void> _emitRun(Emitter<ChecksState> emit, _ReadRun run) async {
    if (!run.listed) {
      if (!run.landed) emit(_folding(run.timeframe, run.today, run.checks));
      _queueSlice(run.generation);
      return;
    }
    final reading = {for (final check in run.toRead) check.id};
    final summaries = List<CheckSummary>.unmodifiable([
      for (final summary in run.summaries)
        if (run.done[summary.check.id] case final streak?)
          summary.withStreak(streak)
        else if (reading.contains(summary.check.id))
          summary.withStreak(_keptStreak(summary.check))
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
      categoriesRevision: run.categoriesRevision,
    );
    _lastReady = ready;
    _readyKey = _lastKey;
    run.landed = true;
    emit(_marked(ready));
    if (run.pending) _queueSlice(run.generation);
    await _storeLanded(run.timeframe.scale);
  }

  int _keptStreak(CalendarCheck check) {
    final kept = _streaks[check.id];
    return kept != null && kept.judging == check.judging ? kept.streak : 0;
  }

  /// The next slice waits for a frame outside the handler, so the events
  /// queued meanwhile go first. A frame wait that fails is handled by that
  /// slice as a read that threw.
  void _queueSlice(int generation) {
    unawaited(
      _nextFrame().then(
        (_) {
          if (!isClosed) add(ChecksReadDue(generation));
        },
        onError: (Object e, StackTrace st) {
          final run = _run;
          if (run != null && run.generation == generation) {
            run.frameFailure = (error: e, stack: st);
          }
          if (!isClosed) add(ChecksReadDue(generation));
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
    _heedSpent();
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

  /// A pattern spent (AW) or forgiven changes a check's verdict, and an
  /// armed notice was worded with the old one: so a move of the revision
  /// asks for one pass, once, while a check notifies. Heard where a fold key
  /// is taken and where a read restarts its run — a pattern spent on this
  /// page, on a check's page (the list folds again when it is left) or
  /// forgiven in the rule sheet. Unawaited: the list never waits on it.
  void _heedSpent() {
    final revision = CheckNumberReader.spentRevision;
    if (revision == _spentSeen) return;
    _spentSeen = revision;
    if (!CalendarChecks.anyNotifying) return;
    unawaited(_reconcileAllAlerts(AlertReconcileReason.eventChanged));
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

/// One fold's reads, resumed slice by slice (AZ): each listed check's
/// summary in list order, then the streaks of [toRead], the one at [index]
/// read [years] history years deep so far. The read in flight is kept
/// while it is not whole, so a slice that could not finish it walks only
/// that check again.
class _ReadRun {
  _ReadRun({
    required this.generation,
    required this.timeframe,
    required this.today,
    required this.input,
    required this.checks,
    required this.categoriesRevision,
    this.refolds = 0,
    this.landed = false,
  });

  final int generation;
  final CheckTimeframe timeframe;
  final DateTime today;
  final CheckReportInput input;

  /// The list every read samples under: the checks of one page share their
  /// scans.
  final List<CalendarCheck> checks;

  /// The category catalogue's revision the fold was keyed on, which its
  /// lists carry.
  final int categoriesRevision;

  /// Times this fold started again after a pattern was spent.
  final int refolds;

  /// A list of this fold was emitted: a run started again after it keeps
  /// that list on screen rather than dim it.
  bool landed;

  final List<CheckSummary> summaries = [];
  CheckSlicedRead<CheckSummary>? summaryRead;

  /// The checks whose streak is read, set once the list is whole: enabled
  /// and judged, on the timeframe holding today.
  List<CalendarCheck> toRead = const [];

  /// Each check's whole streak, by id, once read.
  final Map<String, int> done = {};
  int index = 0;
  int years = 1;
  CheckSlicedRead<CheckStreakRead>? streakRead;

  /// What the frame the next slice waited on failed with.
  ({Object error, StackTrace stack})? frameFailure;

  bool get listed => summaries.length == checks.length;

  bool get pending => !listed || index < toRead.length;

  /// This fold read again from its first check, over [checks].
  _ReadRun again(List<CalendarCheck> checks) => _ReadRun(
    generation: generation,
    timeframe: timeframe,
    today: today,
    input: input,
    checks: checks,
    categoriesRevision: CalendarCategories.revision,
    refolds: refolds + 1,
    landed: landed,
  );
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
