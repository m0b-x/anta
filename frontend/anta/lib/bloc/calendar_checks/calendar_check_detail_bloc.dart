import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_check_metrics.dart';
import '../../constants/calendar_checks.dart';
import '../../constants/category_kinds.dart';
import '../../constants/category_profiles.dart';
import '../../constants/public_holidays.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';
import '../../models/calendar_event.dart';
import '../../services/calendar_check_report_service.dart';
import '../../utils/calendar_check_numbers.dart';
import '../../utils/calendar_check_periods.dart';
import '../calendar/calendar_bloc.dart';
import 'calendar_check_detail_event.dart';
import 'calendar_check_detail_state.dart';
import 'calendar_checks_bloc.dart';

export 'calendar_check_detail_event.dart';
export 'calendar_check_detail_state.dart';

/// A check's own page's bloc (`docs/calendar-checks-roadmap.md` §4.9, S):
/// one check, by id, read through time — the running period, the streak and
/// the share kept, and a year of its periods.
///
/// It lives under the list's [CalendarChecksBloc], which it requires: today,
/// the week start, the look and the catalogue's revision have that one
/// owner, so the day, the settings and a database switch reach it the way
/// they reach the list, and a new day is noticed in one place. A check's
/// page therefore always opens over the Checks page — from a row, or, for a
/// tap from outside, through a list that has landed — so a
/// [CheckDetailOpened] whose check the store does not hold answers
/// [CheckDetailGone]. The [CalendarBloc] gives it the events, and
/// `CalendarChecks.changes` (AM) the check. Read-only: a check is written
/// elsewhere.
///
/// It reads as the list does (AZ): every ask of its own
/// [CalendarCheckReportService] is a [CheckSlicedRead], advanced one slice
/// per frame under a generation token, so a pattern that stays just under
/// its budget on long notes never holds a frame. The running period and the
/// newest year come first and are shown as soon as both are whole; then one
/// more year per ask until the history is whole, when the best streak and
/// the share land.
class CalendarCheckDetailBloc extends Bloc<CheckDetailEvent, CheckDetailState> {
  /// [service] is this page's own — never the list's, so its memo dies with
  /// the page. [nextFrame] is what a slice waits on before the next one;
  /// [sliceClock] measures a slice. A suite with no binding passes a
  /// [nextFrame] that completes at once, and a [sliceClock] that ends a
  /// slice after a known number of reads.
  CalendarCheckDetailBloc({
    required String id,
    required CalendarChecksBloc checks,
    required CalendarBloc calendar,
    required CalendarCheckReportService service,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
  }) : _id = id,
       _checks = checks,
       _calendarBloc = calendar,
       _service = service,
       _nextFrame = nextFrame ?? _endOfFrame,
       _sliceClock = sliceClock ?? _stopwatch(),
       _check = CalendarChecks.byId(id),
       super(CheckDetailLoading(check: CalendarChecks.byId(id))) {
    on<CheckDetailEvent>(_onEvent, transformer: _oneAtATime);
    _listSubscription = checks.stream.listen((_) {
      if (!isClosed) add(const CheckDetailListChanged());
    });
    _calendarSubscription = calendar.stream.listen((state) {
      if (state is CalendarPageLoaded && !isClosed) {
        add(const CheckDetailCalendarChanged());
      }
    });
    _storeSubscription = CalendarChecks.changes.listen((_) {
      if (!isClosed) add(const CheckDetailStoreChanged());
    });
  }

  final String _id;
  final CalendarChecksBloc _checks;
  final CalendarBloc _calendarBloc;
  final CalendarCheckReportService _service;
  final Future<void> Function() _nextFrame;
  final Duration Function() _sliceClock;
  late final StreamSubscription<ChecksState> _listSubscription;
  late final StreamSubscription<CalendarPageState> _calendarSubscription;
  late final StreamSubscription<void> _storeSubscription;

  static Future<void> _endOfFrame() => SchedulerBinding.instance.endOfFrame;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  CalendarCheck? _check;
  CalendarPageLoaded? _calendar;

  /// The list's last state that knew today: today, the week start, the
  /// look and the catalogue's revision are its.
  ChecksShown? _list;

  bool _opened = false;
  bool _gone = false;

  /// The year the nav asked for; null until a history has said which years
  /// there are, then always inside them.
  int? _yearAsked;

  /// What the read in [_run] was asked from: a change that moves none of it
  /// reads nothing. Null once a read threw: the next change reads again.
  _ReadKey? _key;

  /// The last state shown whole — never one marked reading: what a reading
  /// state draws, and what a read that throws puts back.
  CheckDetailShown? _landed;

  /// The read [_landed] was shown from: an opened period's evidence is read
  /// with its check and its input, so the sheet agrees with the page.
  _DetailRun? _landedRun;

  /// The start of the period the sheet stands on; null with none open.
  DateTime? _periodOpen;

  /// The read the evidence on [_landed] was read with: a read that lands
  /// reads it again, a year step within the same read does not.
  _DetailRun? _evidenceRun;

  /// The figures of the last whole read, and the rules they were read
  /// under: what a read that is not whole yet shows while the rules are
  /// the same. Null before one, and after a whole read of a blocked check.
  _Figures? _figures;

  /// The generation whose slices read; a slice queued under an older one
  /// reads nothing.
  int _generation = 0;
  _DetailRun? _run;

  /// The service, for a suite that proves what the page asks of it.
  @visibleForTesting
  CalendarCheckReportService get service => _service;

  static Stream<CheckDetailEvent> _oneAtATime(
    Stream<CheckDetailEvent> events,
    Stream<CheckDetailEvent> Function(CheckDetailEvent) mapper,
  ) => events.asyncExpand(mapper);

  Future<void> _onEvent(
    CheckDetailEvent event,
    Emitter<CheckDetailState> emit,
  ) async {
    if (_gone) return;
    switch (event) {
      case CheckDetailOpened():
        _opened = true;
        if (_check == null) {
          _goneNow(emit);
          return;
        }
        _takeList();
        _takeCalendar();
        _read(emit);
      case CheckDetailListChanged():
        if (!_opened) return;
        _takeList();
        _read(emit);
      case CheckDetailCalendarChanged():
        if (!_opened) return;
        _takeCalendar();
        _read(emit);
      case CheckDetailStoreChanged():
        final check = CalendarChecks.byId(_id);
        if (check == null) {
          _goneNow(emit);
          return;
        }
        if (check == _check) return;
        final judged = _check?.judging == check.judging;
        _check = check;
        final shown = state;
        if (shown is CheckDetailLoading) {
          emit(CheckDetailLoading(check: check));
        } else if (shown is CheckDetailShown && judged) {
          // A rename or a pause: what is drawn takes the new check at once,
          // and a read in flight goes on and lands under it.
          emit(shown.copyWith(check: check));
        }
        if (_opened && !judged) _read(emit);
      case CheckDetailYearStepped(:final direction):
        _step(direction, emit);
      case CheckDetailYearHome():
        final landed = _landed;
        final running = _runningYear;
        if (landed == null || !landed.hasYearNav || running == null) return;
        if (_yearAsked == running) return;
        _yearAsked = running;
        _retarget(emit);
      case CheckDetailReadDue(:final generation):
        _continueRead(generation, emit);
      case CheckDetailPeriodOpened(:final day):
        _periodOpen = day;
        _putEvidence(emit);
      case CheckDetailPeriodClosed():
        _periodOpen = null;
        _putEvidence(emit);
    }
  }

  /// A period opened or closed: the open period's evidence, read with the
  /// read the page shows, goes on the landed state and on the one drawn.
  /// Before the first read lands there is nothing to read it with; that
  /// read's [_show] reads it.
  void _putEvidence(Emitter<CheckDetailState> emit) {
    final landed = _landed;
    final run = _landedRun;
    if (landed == null || run == null) return;
    final evidence = _evidenceOf(run);
    _landed = landed.copyWith(
      evidence: evidence,
      evidenceFor: _periodOpen,
      clearEvidence: evidence == null,
    );
    final shown = state;
    if (shown is CheckDetailShown) {
      emit(
        shown.copyWith(
          evidence: evidence,
          evidenceFor: _periodOpen,
          clearEvidence: evidence == null,
        ),
      );
    }
  }

  /// The open period's evidence under [run]; null with none open, where the
  /// service has no period for the day, and when the read throws.
  CheckEvidence? _evidenceOf(_DetailRun run) {
    _evidenceRun = run;
    final day = _periodOpen;
    if (day == null) return null;
    try {
      return _service.evidence(run.check, day, run.input);
    } catch (e, st) {
      debugPrint('[CalendarCheckDetailBloc] evidence failed: $e\n$st');
      return null;
    }
  }

  void _goneNow(Emitter<CheckDetailState> emit) {
    _gone = true;
    _generation++;
    _run = null;
    emit(const CheckDetailGone());
  }

  /// Takes the list's newest state when it knows today. The day moving
  /// under a page on the running year moves the year with it, across a New
  /// Year; a past year stays where it is.
  void _takeList() {
    final list = _checks.state;
    if (list is! ChecksShown) return;
    final before = _list;
    if (before != null &&
        list.today != before.today &&
        _yearAsked == before.today.year) {
      _yearAsked = list.today.year;
    }
    _list = list;
  }

  void _takeCalendar() {
    final calendar = _calendarBloc.state;
    if (calendar is CalendarPageLoaded) _calendar = calendar;
  }

  /// The year of the day the list is on: the last a nav reaches, and Home.
  /// Never the last landed history's, which a read across a New Year has
  /// not replaced yet. An ended check's is its last period's year, as its
  /// landed history says: a step past it would ask a year no read holds.
  int? get _runningYear {
    final landed = _landed;
    if (landed != null && landed.ended) return landed.runningYear;
    return _list?.today.year;
  }

  _ReadKey? _keyNow() {
    final check = _check;
    final calendar = _calendar;
    final list = _list;
    if (check == null || calendar == null || list == null) return null;
    return _ReadKey(
      judging: check.judging,
      events: calendar.allEvents,
      occurrenceRevision: calendar.occurrenceRevision,
      membershipRevision: calendar.membershipRevision,
      presenceRevision: calendar.presenceRevision,
      categoriesRevision: list.categoriesRevision,
      holidaysRevision: PublicHolidays.revision,
      profilesRevision: CategoryProfiles.revision,
      spentRevision: CheckNumberReader.spentRevision,
      today: list.today,
      weekStart: list.appearance.weekStart,
    );
  }

  /// Starts a new read when something it reads moved; otherwise shows what
  /// is shown under the list's look, which no verdict reads.
  void _read(Emitter<CheckDetailState> emit) {
    final key = _keyNow();
    final check = _check;
    if (key == null || check == null) return;
    if (key == _key) {
      _relook(emit);
      return;
    }
    _key = key;
    final run = _run = _DetailRun(
      generation: ++_generation,
      check: check,
      today: key.today,
      input: CalendarChecksBloc.inputOf(
        _calendar!,
        today: key.today,
        weekStart: key.weekStart,
      ),
    );
    _slice(run, emit);
  }

  void _relook(Emitter<CheckDetailState> emit) {
    final list = _list;
    final landed = _landed;
    final shown = state;
    if (list == null || landed == null || shown is! CheckDetailShown) return;
    _landed = landed.copyWith(
      appearance: list.appearance,
      hapticFeedback: list.hapticFeedback,
    );
    emit(
      shown.copyWith(
        appearance: list.appearance,
        hapticFeedback: list.hapticFeedback,
      ),
    );
  }

  void _step(int direction, Emitter<CheckDetailState> emit) {
    final landed = _landed;
    final running = _runningYear;
    if (landed == null || !landed.hasYearNav || running == null) return;
    if (direction == 0) return;
    final asked = (_yearAsked ?? landed.yearShown!) + direction.sign;
    if (asked < landed.firstYear! || asked > running) return;
    _yearAsked = asked;
    _retarget(emit);
  }

  /// The nav asked for another year: the read in flight goes on under a new
  /// generation, so its queued slice is stale and the app still reads one
  /// slice a frame. A year it has read shows at once; one it has not keeps
  /// the last year drawn, marked reading, until it lands.
  void _retarget(Emitter<CheckDetailState> emit) {
    final run = _run;
    if (run == null) {
      // A read threw since: read again, from the first year.
      _key = null;
      _emitReading(emit);
      _read(emit);
      return;
    }
    run.generation = ++_generation;
    final shown = _shownOf(run);
    if (shown != null) {
      _show(shown, run, emit);
    } else {
      _emitReading(emit);
    }
    if (run.pending) _queueSlice(run.generation);
  }

  /// One slice of [run]: its reads until the slice's time is up, at least
  /// one, each landing shown as soon as what is asked is whole; then the
  /// next slice queued behind a frame while reads are left.
  void _slice(_DetailRun run, Emitter<CheckDetailState> emit) {
    try {
      _readSlice(run, emit);
    } catch (e, st) {
      _failed(emit, 'read', e, st);
      return;
    }
    if (_shownOf(run) == null) _emitReading(emit);
    if (run.pending) _queueSlice(run.generation);
  }

  void _readSlice(_DetailRun run, Emitter<CheckDetailState> emit) {
    final started = _sliceClock();
    bool over() => _sliceClock() - started >= CheckMetrics.readSlice;
    do {
      if (_advance(run, over)) {
        final shown = _shownOf(run);
        if (shown != null) _show(shown, run, emit);
      }
    } while (run.pending && !over());
  }

  /// One read of [run] under [over]: the running period, then the history a
  /// year deeper per read — a year read before comes from the service's
  /// memo, so a read judges one year at most. True when a read landed.
  bool _advance(_DetailRun run, bool Function() over) {
    if (!run.nowDone) {
      final read = run.nowRead ??= CheckSlicedRead(
        () => _service.period(run.check, run.today, run.input),
      );
      if (!read.advance(over)) return false;
      run.nowRead = null;
      run.now = read.answer;
      run.nowDone = true;
      return true;
    }
    if (!run.pending) return false;
    final years = run.years;
    final read = run.historyRead ??= CheckSlicedRead(
      () => _service.history(run.check, run.input, years: years),
    );
    if (!read.advance(over)) return false;
    run.historyRead = null;
    final history = run.history = read.answer;
    if (history.complete) {
      _figures = history.block == null ? _figuresOf(run.check, history) : null;
    } else {
      run.years++;
    }
    _clampYear(history);
    return true;
  }

  static _Figures _figuresOf(CalendarCheck check, CheckHistory history) {
    final kept = history.years.fold<int>(0, (sum, y) => sum + y.kept);
    final missed = history.years.fold<int>(0, (sum, y) => sum + y.missed);
    return (
      judging: check.judging,
      bestStreak: history.bestStreak,
      shareKept: history.shareKept,
      kept: kept,
      decided: kept + missed,
    );
  }

  /// The last whole read's figures, while [check] judges as they were read.
  _Figures? _figuresFor(CalendarCheck check) {
    final figures = _figures;
    return figures != null && figures.judging == check.judging ? figures : null;
  }

  /// Keeps the asked year inside [history]'s years: the running year at
  /// first, the nearest end when an edit moved the first period past it.
  void _clampYear(CheckHistory history) {
    final years = history.allYears;
    if (years.isEmpty) return;
    final asked = _yearAsked ?? years.first;
    _yearAsked = asked > years.first
        ? years.first
        : asked < years.last
        ? years.last
        : asked;
  }

  /// What [run] shows for the year asked, or null while that is not whole:
  /// the running period and the asked year's periods (a yearly check: every
  /// year read), under the newest check, with the figures of the last whole
  /// read under its rules.
  CheckDetailShown? _shownOf(_DetailRun run) {
    final history = run.history;
    final list = _list;
    final check = _check;
    if (!run.nowDone || history == null || list == null || check == null) {
      return null;
    }
    final block = history.block;
    final shape = run.check.shape;
    // A period at least a year long lists one per history year (FA), and a
    // one-time check its one period: both are drawn as one list, unpaged.
    final asOne =
        shape.isOnce ||
        !CalendarCheckPeriods.isShorter(shape, TargetPeriod.year);
    final hasNav = block == null && !asOne && history.allYears.isNotEmpty;
    final yearShown = hasNav ? _yearAsked : null;
    final CheckHistoryYear? year;
    if (yearShown != null) {
      year = history.years.where((y) => y.year == yearShown).firstOrNull;
      if (year == null) return null;
    } else if (asOne && history.years.isNotEmpty) {
      year = _yearsAsOne(history);
    } else {
      year = null;
    }
    final figures = block == null ? _figuresFor(check) : null;
    return CheckDetailShown(
      check: check,
      kind: shape,
      judged: run.check,
      until: history.until,
      ended: history.ended,
      today: run.today,
      appearance: list.appearance,
      hapticFeedback: list.hapticFeedback,
      categoriesRevision: list.categoriesRevision,
      block: block,
      // A pattern spent after the period was read (AW) stops the history,
      // which the service settles whole: the period read before it no
      // longer holds.
      now: block == null ? run.now : null,
      since: history.since,
      streak: history.streak,
      bestStreak: figures?.bestStreak,
      shareKept: figures?.shareKept,
      kept: figures?.kept,
      decided: figures?.decided,
      complete: history.complete,
      allYears: history.allYears,
      yearShown: yearShown,
      year: year,
    );
  }

  /// A yearly check's years read so far — or a longer period's, or a
  /// one-time check's — as one list of rows, oldest first, under the
  /// newest year's number.
  static CheckHistoryYear _yearsAsOne(CheckHistory history) {
    final years = history.years;
    return CheckHistoryYear(
      year: years.first.year,
      periods: List.unmodifiable([
        for (final year in years.reversed) ...year.periods,
      ]),
      kept: years.fold(0, (sum, y) => sum + y.kept),
      missed: years.fold(0, (sum, y) => sum + y.missed),
      excused: years.fold(0, (sum, y) => sum + y.excused),
    );
  }

  /// Shows what [run] read, with the open period's evidence: read again
  /// when [run] is a new read, the same instance while it is not.
  void _show(
    CheckDetailShown shown,
    _DetailRun run,
    Emitter<CheckDetailState> emit,
  ) {
    final evidence = _periodOpen == null
        ? null
        : identical(run, _evidenceRun)
        ? _landed?.evidence
        : _evidenceOf(run);
    final landed = _landed = shown.copyWith(
      evidence: evidence,
      evidenceFor: _periodOpen,
      clearEvidence: evidence == null,
    );
    _landedRun = run;
    emit(landed);
  }

  /// The last state shown whole, on the year asked and marked reading; the
  /// page stays on Loading while there is none.
  void _emitReading(Emitter<CheckDetailState> emit) {
    final landed = _landed;
    if (landed == null) return;
    emit(_remarked(landed, reading: true));
  }

  /// [landed] as it may be drawn now: under the newest check and the list's
  /// day — so its running year is today's — on the year asked, without the
  /// figures once the rules they were read under have changed.
  CheckDetailShown _remarked(CheckDetailShown landed, {required bool reading}) {
    final check = _check ?? landed.check;
    return landed.copyWith(
      check: check,
      today: _list?.today,
      yearShown: landed.hasYearNav ? _yearAsked : null,
      reading: reading,
      clearFigures: _figuresFor(check) == null,
    );
  }

  /// The next slice of [generation]'s read; one from an older generation is
  /// stale and reads nothing.
  void _continueRead(int generation, Emitter<CheckDetailState> emit) {
    final run = _run;
    if (run == null || generation != _generation || !run.pending) return;
    final failure = run.frameFailure;
    if (failure != null) {
      _failed(emit, 'frame wait', failure.error, failure.stack);
      return;
    }
    _slice(run, emit);
  }

  /// A read or a frame wait that threw: the last state shown whole comes
  /// back, on its own year and re-marked as [_remarked] says, and the next
  /// change reads again. With none, the page stays on Loading.
  void _failed(
    Emitter<CheckDetailState> emit,
    String what,
    Object error,
    StackTrace stack,
  ) {
    debugPrint('[CalendarCheckDetailBloc] $what failed: $error\n$stack');
    _run = null;
    _key = null;
    final landed = _landed;
    if (landed == null) return;
    _yearAsked = landed.yearShown ?? _yearAsked;
    emit(_remarked(landed, reading: false));
  }

  /// The next slice waits for a frame outside the handler, so the events
  /// queued meanwhile go first. A frame wait that fails is handled by that
  /// slice as a read that threw.
  void _queueSlice(int generation) {
    unawaited(
      _nextFrame().then(
        (_) {
          if (!isClosed) add(CheckDetailReadDue(generation));
        },
        onError: (Object e, StackTrace st) {
          final run = _run;
          if (run != null && run.generation == generation) {
            run.frameFailure = (error: e, stack: st);
          }
          if (!isClosed) add(CheckDetailReadDue(generation));
        },
      ),
    );
  }

  @override
  Future<void> close() async {
    // Closed before the cancels are awaited: a frame that ends in between
    // then sees [isClosed] and queues nothing.
    final closing = super.close();
    await _listSubscription.cancel();
    await _calendarSubscription.cancel();
    await _storeSubscription.cancel();
    return closing;
  }
}

/// One read of the check, resumed slice by slice (AZ): the running period,
/// then the history [years] deep so far. The read in flight is kept while
/// it is not whole, so a slice that could not finish it walks only that
/// read again.
class _DetailRun {
  _DetailRun({
    required this.generation,
    required this.check,
    required this.today,
    required this.input,
  });

  /// Moves on a year step: the read goes on, its queued slice goes stale.
  int generation;

  /// The check as the read began: a rename or a pause since reaches the
  /// state through the bloc's newest, not here.
  final CalendarCheck check;
  final DateTime today;
  final CheckReportInput input;

  CheckSlicedRead<CheckPeriodResult?>? nowRead;
  bool nowDone = false;
  CheckPeriodResult? now;

  CheckSlicedRead<CheckHistory>? historyRead;
  CheckHistory? history;
  int years = 1;

  /// What the frame the next slice waited on failed with.
  ({Object error, StackTrace stack})? frameFailure;

  bool get pending => !nowDone || history == null || !history!.complete;
}

/// The four figures a whole read leaves, with the rules they were read
/// under.
typedef _Figures = ({
  CheckJudging judging,
  int? bestStreak,
  double? shareKept,
  int kept,
  int decided,
});

/// Everything a read reads, by identity where the calendar compares by
/// identity: two equal keys read the same. Of the check, only how it judges
/// a period: a rename or a pause reads nothing. The facades' revisions move
/// with no calendar revision — a holiday, a profile, a pattern spent — so
/// each is here; the store's is not, since a write to another check
/// changes nothing here.
class _ReadKey {
  const _ReadKey({
    required this.judging,
    required this.events,
    required this.occurrenceRevision,
    required this.membershipRevision,
    required this.presenceRevision,
    required this.categoriesRevision,
    required this.holidaysRevision,
    required this.profilesRevision,
    required this.spentRevision,
    required this.today,
    required this.weekStart,
  });

  final CheckJudging judging;
  final List<CalendarEvent> events;
  final int occurrenceRevision;
  final int membershipRevision;
  final int presenceRevision;
  final int categoriesRevision;
  final int holidaysRevision;
  final int profilesRevision;
  final int spentRevision;
  final DateTime today;
  final CalendarWeekStart weekStart;

  @override
  bool operator ==(Object other) =>
      other is _ReadKey &&
      judging == other.judging &&
      identical(events, other.events) &&
      occurrenceRevision == other.occurrenceRevision &&
      membershipRevision == other.membershipRevision &&
      presenceRevision == other.presenceRevision &&
      categoriesRevision == other.categoriesRevision &&
      holidaysRevision == other.holidaysRevision &&
      profilesRevision == other.profilesRevision &&
      spentRevision == other.spentRevision &&
      today == other.today &&
      weekStart == other.weekStart;

  @override
  int get hashCode => Object.hash(
    judging,
    identityHashCode(events),
    occurrenceRevision,
    membershipRevision,
    presenceRevision,
    categoriesRevision,
    holidaysRevision,
    profilesRevision,
    spentRevision,
    today,
    weekStart,
  );
}
