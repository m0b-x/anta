import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_categories.dart';
import '../../constants/calendar_check_metrics.dart';
import '../../constants/calendar_checks.dart';
import '../../constants/calendar_links.dart';
import '../../constants/category_kinds.dart';
import '../../constants/category_profiles.dart';
import '../../constants/public_holidays.dart';
import '../../database/database_lifecycle.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';
import '../../models/calendar_event.dart';
import '../../models/calendar_view_page.dart';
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
       _linkedDate = LinkedDateFollower(
         CalendarViewPage.checks,
         clock: clock ?? DateTime.now,
       ),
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

  /// The Checks page's side of a linked period
  /// (`docs/calendar-linked-views-roadmap.md` §4.3), told here rather than
  /// by the page: only the bloc knows whether a timeframe it shows is a
  /// step, a scale, Today, midnight, a clamp or an adoption. Built with the
  /// bloc, so it records the links' epoch the page opened under.
  final LinkedDateFollower _linkedDate;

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
  ///
  /// [revealed] is the Checks page's own: it is in front again and adopts a
  /// date moved on a linked page, once the ask has read the links. A check's
  /// page and the editor never pass it — they ask for the list under them.
  void askAgain({bool revealed = false}) {
    // A page's resume or pop can land after its route closed the bloc.
    if (isClosed) return;
    final today = _dayOf(_clock());
    if (today != _today) {
      add(ChecksDayChanged(today));
    } else {
      add(const ChecksResumed());
    }
    if (revealed) add(const ChecksRevealed());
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
        // A change of scale is no move (§4.3): a linked page shows the unit
        // holding the group's date, and tells it as an arrival.
        final day = CalendarLinks.sharesPeriod(CalendarViewPage.checks)
            ? _showable(_linkedDate.date ?? _today)
            : shown.end.isAfter(_today)
            ? _today
            : shown.end;
        _timeframe = CheckTimeframe.holding(scale, day, weekStart: _weekStart);
        _showLinked(arrival: true);
        _unstored = scale;
        await _fold(emit);
      case ChecksStepped(:final direction):
        await _step(direction, emit);
      case ChecksHomePressed():
        final shown = _timeframe;
        if (shown == null || _calendar == null || shown.holdsToday(_today)) {
          return;
        }
        // This page's home is an arrival.
        final home = _timeframe = CheckTimeframe.holding(
          shown.scale,
          _today,
          weekStart: _weekStart,
        );
        _showLinked(arrival: true);
        await _fold(emit);
        // The group goes home (D22) once the home has landed: a fold that
        // put the old timeframe back has told nothing.
        if (_timeframe == home) _linkedDate.wentHome();
      case ChecksDayChanged(:final today):
        _moveTo(_dayOf(today));
        await _refresh();
        await _fold(emit);
      case ChecksResumed():
        await _resume(emit);
      case ChecksRevealed():
        final shown = _timeframe;
        if (!_settingsLoaded || shown == null || _calendar == null) return;
        _arrive();
        final arrived = _timeframe;
        if (arrived == shown) return;
        await _fold(emit);
        // A fold that put the old timeframe back has not shown the adoption:
        // the next reveal owes it.
        if (_timeframe != arrived) _linkedDate.arrivalFailed();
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
          (store) async =>
              await store.setEnabled(id, enabled) != CheckWriteOutcome.refused,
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

  /// [request] sent to the store, which applies it to the check as the
  /// table holds it (EI, EK); this one-at-a-time handler reaches it behind
  /// any write queued before the press, so an edit's period is the one
  /// judged. Nothing is said for a check judged per another period now (DZ)
  /// — the read under the new period closes the sheet. A written set
  /// forgives the check's patterns as any save does.
  Future<CheckLeaveOutOutcome> _leaveOut(
    CalendarCheckService store,
    ChecksLeaveOutRequested request,
  ) async {
    final outcome = await store.leaveOut(
      request.id,
      start: request.start,
      end: request.end,
      leaveOut: request.leaveOut,
      kind: request.kind,
    );
    switch (outcome) {
      case CheckWriteOutcome.refused:
        return CheckLeaveOutOutcome.refused;
      case CheckWriteOutcome.unchanged:
        return CheckLeaveOutOutcome.nothingToSend;
      case CheckWriteOutcome.written:
        _forgive([...?CalendarChecks.byId(request.id)?.rules]);
        return CheckLeaveOutOutcome.written;
    }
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

  /// Creates [check] when it has no id, else routes it to the store, which
  /// decides on the row as the table holds it (EK): with its form's [base]
  /// the edit lands field by field on that row (EH, EL), and a row gone,
  /// deleted or unreadable there refuses it. The facade can be behind the
  /// table — a pull's pages commit before its apply hook reloads the
  /// checks — so nothing here reads it to decide. A landing equal to the
  /// row writes nothing and answers true.
  ///
  /// A write then forgives every pattern of the check as stored (AW),
  /// before the relist the write queued reads it — and those of the rules
  /// [check] carried to the store, each number once: a re-read that fails
  /// leaves the facade on the old check, and only its patterns would be
  /// forgiven. Rules an edit left as its form opened them land as the row's
  /// and are not [check]'s to forgive. A forgiveness that throws is logged
  /// and the save still answers true: the row is written, and a refusal
  /// would say it was not.
  Future<bool> _save(
    CalendarCheckService store,
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final CalendarCheck stored;
    if (check.id.isEmpty) {
      final created = await store.create(check);
      if (created == null) return false;
      stored = created;
      _created = created.id;
    } else {
      switch (await store.save(check, base: base)) {
        case CheckWriteOutcome.refused:
          return false;
        case CheckWriteOutcome.unchanged:
          return true;
        case CheckWriteOutcome.written:
          // The store normalises what it writes, and a reader is keyed on
          // the number as stored.
          stored = CalendarChecks.byId(check.id) ?? check;
      }
    }
    _forgive([
      ...stored.rules,
      if (base == null || !listEquals(check.rules, base.rules)) ...check.rules,
    ]);
    return true;
  }

  /// Forgives the pattern of each of [rules], each number once (AW).
  void _forgive(List<CheckRule> rules) {
    try {
      final numbers = {for (final rule in rules) ?rule.number};
      numbers.forEach(_service.forgive);
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] forgive failed: $e\n$st');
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
      CalendarLinks.configure(loaded.links);
    } catch (e, st) {
      // An unreadable store opens the page on the week rather than leaving
      // it on Loading for good.
      debugPrint('[CalendarChecksBloc] settings read failed: $e\n$st');
    }
    _timeframe = CheckTimeframe.holding(scale, _today, weekStart: _weekStart);
    // The opening's one arrival, before the band is titled: the default
    // moves nobody, and an adopted timeframe is never stored.
    _arrive();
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
    final moved = _timeframe = shown.stepped(direction.sign);
    await _fold(emit);
    // Told once the fold has run: one that put the old timeframe back has
    // told nothing, so the group never follows a timeframe this page does
    // not show.
    if (_timeframe == moved) _showLinked();
  }

  /// Arrives on the shared date and does what it answers: the timeframe of
  /// the scale shown holding a date moved elsewhere, clamped to what Checks
  /// can show (D24), the one holding today when the group went home, else
  /// nothing; then tells the follower what the page shows, as an arrival.
  void _arrive() {
    final shown = _timeframe;
    if (shown == null) return;
    switch (_linkedDate.arrive()) {
      case LinkedDateAdopt(:final day):
        _timeframe = CheckTimeframe.holding(
          shown.scale,
          _showable(day),
          weekStart: _weekStart,
        );
      case LinkedDateGoHome():
        _timeframe = CheckTimeframe.holding(
          shown.scale,
          _today,
          weekStart: _weekStart,
        );
      case LinkedDateStay():
        break;
    }
    _showLinked(arrival: true);
  }

  /// [day], or the nearest day Checks can show (D24): never past today and
  /// never before the history floor, the two ends [_step] refuses to pass.
  /// What it places is an arrival, so the clamp is never written back.
  DateTime _showable(DateTime day) {
    if (day.isAfter(_today)) return _today;
    final floor = CalendarCheckPeriods.historyFloor(_today);
    return day.isBefore(floor) ? floor : day;
  }

  /// Tells the follower what [_timeframe] shows — always a week, a month or
  /// a year, so never loose. [arrival] for what the user did not move the
  /// page to.
  void _showLinked({bool arrival = false}) {
    final shown = _timeframe;
    if (shown == null) return;
    _linkedDate.shows(shown.start, shown.end, arrival: arrival);
  }

  /// The day moved under an open page: the timeframe that held the old
  /// today follows it; one paged away stays where it is. A roll is an
  /// arrival: it moves no shared date, which follows the clock by itself
  /// while it is none. While the group holds a date — read after the day
  /// moved, which settles one whose day has come — a linked page shows the
  /// timeframe holding it instead, a date still ahead of today following
  /// today, rather than roll off it.
  void _moveTo(DateTime today) {
    if (today == _today) return;
    final before = _today;
    _today = today;
    final shown = _timeframe;
    final date = _linkedDate.date;
    if (shown != null && date != null) {
      _timeframe = CheckTimeframe.holding(
        shown.scale,
        _showable(date),
        weekStart: _weekStart,
      );
    } else if (shown != null && shown.holdsToday(before)) {
      _timeframe = CheckTimeframe.holding(
        shown.scale,
        today,
        weekStart: _weekStart,
      );
    }
    _showLinked(arrival: true);
  }

  /// Re-reads the appearance, whose week start may have moved in the
  /// settings while the page was covered or the app away, and the haptic
  /// switch. The scale is the page's own and is not re-read. The links are
  /// configured again from the row just read — the row is the truth, and
  /// the page never relies on its writer having republished it — and what
  /// the page then shows, a week re-derived included, is an arrival.
  Future<void> _reread() async {
    final settings = _settings;
    if (!_settingsLoaded || settings == null) return;
    try {
      final loaded = await settings.getCalendarChecksSettings();
      // The links first: the week below is placed under them, so a restore
      // that changes both reads the new links' date.
      CalendarLinks.configure(loaded.links);
      if (loaded.appearance.weekStart != _appearance.weekStart) {
        _followWeekStart(loaded.appearance.weekStart.weekday);
      }
      _appearance = loaded.appearance;
      _hapticFeedback = loaded.hapticFeedback;
    } catch (e, st) {
      debugPrint('[CalendarChecksBloc] settings re-read failed: $e\n$st');
    }
    _showLinked(arrival: true);
  }

  /// A week timeframe on a week start just changed: the one that held today
  /// becomes the week holding today, any other the week holding its middle
  /// day — the one most of its days fall in. A page that shares a period
  /// takes the week holding the group's date instead, which the middle day
  /// may not be. A month or a year has no week start.
  void _followWeekStart(int weekStart) {
    final shown = _timeframe;
    if (shown == null || shown.scale != CheckScale.week) return;
    final day = CalendarLinks.sharesPeriod(CalendarViewPage.checks)
        ? _showable(_linkedDate.date ?? _today)
        : shown.holdsToday(_today)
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
      // Back on its old timeframe, which is all the shared date learns of a
      // fold that did not land.
      _showLinked(arrival: true);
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
