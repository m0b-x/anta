import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/chart_data.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart';
import '../../services/chart_data_service.dart';
import '../../services/chart_view_memory.dart';
import '../../utils/waited_write.dart';
import '../one_at_a_time.dart';
import 'chart_event.dart';
import 'chart_state.dart';

export 'chart_event.dart';
export 'chart_state.dart';

/// One chart's page (`docs/note-charts-roadmap.md` §4.6): it asks
/// [ChartDataService] for the chart's numbers and holds the range, the
/// loading and the problem states.
///
/// It reads **only while the chart is in front**: a note change arrives as
/// [ChartNotesChanged] and marks the chart stale, and a stale chart reads on
/// the next [ChartVisibilityChanged] that says it is in front, as does a
/// chart opened out of sight. A chart under the editor therefore never reads
/// a note being typed, and a range chip reads nothing at all — every range
/// is a window on the same readings.
class ChartBloc extends Bloc<ChartEvent, ChartState> {
  /// [data] is asked for the reader again before every read — a page hands
  /// over `ChartDataService.getInstance`, which answers at once and, after a
  /// database switch, answers the service bound to the new database. A page
  /// that held the retired one would never be marked stale again and would
  /// quietly stop refreshing. [inFront] is whether the page is in front as
  /// it opens: a launch restore builds a chart's page with a note already
  /// above it, and that page must not read until the note is popped.
  ///
  /// [memory] is where this phone keeps the view last shown on each chart
  /// (DI), asked again before each use as [data] is. Without one the chart
  /// opens on its Opens on and forgets every pick, as a suite's bloc does.
  ChartBloc({
    required SavedChart chart,
    required FutureOr<ChartDataService> Function() data,
    FutureOr<ChartViewMemory?> Function()? memory,
    bool inFront = true,
  }) : _reader = data,
       _memory = memory,
       _chart = chart,
       _inFront = inFront,
       _range = chart.range,
       _span = chart.span,
       super(ChartLoading(chart: chart, range: chart.range, span: chart.span)) {
    // A chip is a window on what is held, so it never waits behind a read:
    // it is handled on its own, synchronously, and the read running then
    // folds for [_range] when it lands. Everything else reads one at a time.
    on<ChartRangeChanged>(_onRange);
    on<ChartEvent>(
      _onEvent,
      transformer: (events, mapper) =>
          oneAtATime(events.where((e) => e is! ChartRangeChanged), mapper),
    );
    unawaited(_resolve());
  }

  final FutureOr<ChartDataService> Function() _reader;
  final FutureOr<ChartViewMemory?> Function()? _memory;
  SavedChart _chart;
  ChartRange _range;

  /// [_range]'s window when it is custom, else null. Like the range, the
  /// view's: an edit that keeps the chart's Opens on leaves both as they are
  /// on screen, and one that moves it takes the view over (DK).
  ChartSpan? _span;
  bool _inFront;

  /// The view kept for this chart was asked for: once, at the head of the
  /// first queued event, so the first read already folds for it.
  bool _recalled = false;

  /// A chip, a window or an arrow was taken here: a kept view that lands
  /// after it is not applied, since the tap is the newer pick.
  bool _picked = false;

  /// The tail of the memory's chain, so two picks in a row leave the last in
  /// the row. Null while idle, and cleared when it settles: a completed
  /// future of another zone would hold a widget test's later links.
  Future<void>? _memoryTail;

  /// A note the chart reads moved while it was not in front: read again as
  /// soon as it is.
  bool _stale = false;

  /// The first day of the chart's weeks as last learned — asked with the
  /// kept view for a weekly chart or as a chart turns weekly, then taken
  /// from every weekly read — so a loading or failed state widens its window
  /// as the read will (§16 DT). Null while none was learned: a read of days
  /// or months answers Monday for every calendar.
  int? _weekStart;

  int _stamp = 0;

  /// The service this bloc listens to now, so a reader that replaced it is
  /// noticed and subscribed to.
  ChartDataService? _data;
  StreamSubscription<Set<String>>? _notesSub;

  /// Set synchronously by [close]: `isClosed` turns true only once the
  /// bloc's own close has drained, so a resolve that lands in between would
  /// subscribe after [close] cancelled.
  bool _closing = false;

  /// The live reader, subscribed to on the way out.
  Future<ChartDataService?> _resolve() async {
    final ChartDataService data;
    try {
      data = await _reader();
    } catch (e, st) {
      debugPrint('[ChartBloc] No reader: $e\n$st');
      return null;
    }
    if (_closing) return data;
    if (!identical(data, _data)) {
      // Swapped with no await between the test and the listen: two resolves
      // that resume in one flush would otherwise both pass the test and
      // subscribe twice, and a [close] in a gap would miss what is
      // subscribed after it. The old subscription is cancelled afterwards.
      final old = _notesSub;
      _data = data;
      _notesSub = data.notesChanged.listen(
        (notes) {
          if (!isClosed) add(ChartNotesChanged(notes));
        },
        // The service was retired by a database switch: its stream is
        // closed and what is drawn came from the database before. The chart
        // reads again through the new reader — which is also what subscribes
        // to it — or is marked to, where it is not in front.
        onDone: () {
          if (!isClosed) add(const ChartOpened());
        },
      );
      await old?.cancel();
    }
    return data;
  }

  @override
  Future<void> close() {
    _closing = true;
    _notesSub?.cancel();
    return super.close();
  }

  /// The chip moves in the frame it was picked, whatever the state: a held
  /// read is folded for the new window, a loading or failed one only says
  /// which chip is on. Synchronous, so nothing is emitted after a close.
  /// Another window under the same custom range is a move too.
  ///
  /// Every pick is kept for the next open (DI), even one of the view shown:
  /// made before the kept view landed, it is what the page shows from then.
  /// The write is started and never awaited here; a quit of the Mac app waits
  /// for it.
  void _onRange(ChartRangeChanged event, Emitter<ChartState> emit) {
    final custom = event.range == ChartRange.custom;
    if (custom && event.span == null) return;
    final span = custom ? event.span : null;
    _picked = true;
    final chart = _chart;
    unawaited(
      waitedForByQuit(
        _withMemory((memory) => memory.remember(chart, event.range, span)),
      ),
    );
    if (event.range == _range && span == _span) return;
    _range = event.range;
    _span = span;
    switch (state) {
      case ChartReady(:final data):
        _emitReady(emit, data);
      case ChartLoading(:final previous):
        emit(
          ChartLoading(
            chart: _chart,
            range: _range,
            span: _span,
            previous: previous == null
                ? null
                : _readyOf(previous.data, previous.chart),
            weekStart: _weekStart,
          ),
        );
      case ChartFailed():
        emit(_failed());
    }
  }

  ChartFailed _failed() => ChartFailed(
    chart: _chart,
    range: _range,
    span: _span,
    stamp: ++_stamp,
    weekStart: _weekStart,
  );

  Future<void> _onEvent(ChartEvent event, Emitter<ChartState> emit) async {
    if (!_recalled) {
      _recalled = true;
      await _recall(emit);
    }
    switch (event) {
      case ChartOpened():
        await _refold(emit);
      case ChartRangeChanged():
        // Handled by [_onRange], never queued.
        return;
      case ChartRedefined(:final chart):
        // The page's edit and the store's relist both send the saved chart;
        // the second must not redraw the page again.
        if (chart == _chart) return;
        final before = _chart;
        _chart = chart;
        final moved = chart.range != before.range || chart.span != before.span;
        if (moved) {
          // A new Opens on takes the view over at once (DK): what was kept
          // was picked over the old one.
          _range = chart.range;
          _span = chart.span;
          unawaited(_withMemory((memory) => memory.forget(chart.id)));
        }
        if (_readsDiffer(before, chart)) {
          // A chart turned weekly with no week start learned asks it first,
          // as the recall does, so its loading window is widened once (DT).
          if (chart.bucket == ChartBucket.week && _weekStart == null) {
            final data = await _resolve();
            _weekStart = await data?.currentWeekStart();
            if (emit.isDone) return;
          }
          // Shown at once, even where the read waits for the front: the
          // page's title and its Edit both start from [state.chart]. A held
          // read is folded for the view taken over, so the chips and the
          // plot under them never name two views.
          final drawn = _drawnOf(state);
          emit(
            ChartLoading(
              chart: _chart,
              range: _range,
              span: _span,
              previous: moved && drawn != null
                  ? _readyOf(drawn.data, drawn.chart)
                  : drawn,
              weekStart: _weekStart,
            ),
          );
          await _refold(emit);
        } else {
          // A name, a goal, a colour, a reference line, the trend's switch,
          // a flat line or the Opens on: drawn from the readings already
          // held, in the state already shown — a held read folded for the
          // view taken over, as a chip folds it.
          switch (state) {
            case ChartReady(:final data):
              _emitReady(emit, data);
            case ChartLoading(:final previous):
              emit(
                ChartLoading(
                  chart: _chart,
                  range: _range,
                  span: _span,
                  previous: moved && previous != null
                      ? _readyOf(previous.data, previous.chart)
                      : previous,
                  weekStart: _weekStart,
                ),
              );
            case ChartFailed():
              emit(_failed());
          }
        }
      case ChartVisibilityChanged(:final inFront):
        _inFront = inFront;
        if (!inFront) return;
        if (_stale || _dayMoved() || await _weekStartMoved()) {
          await _read(emit);
        }
      case ChartNotesChanged(:final noteIds):
        if (!ChartDataService.concerns(_chart, noteIds)) return;
        await _refold(emit);
    }
  }

  /// The view kept for the chart, shown before anything is read — unless a
  /// pick was taken while it was looked up. A memory that fails costs the
  /// chart nothing: it opens on its Opens on.
  ///
  /// A weekly chart asks the calendar's first day of the week beside it, so
  /// the loading state already widens its window as the read will (DT); a
  /// chart of days or months awaits nothing more than it did.
  Future<void> _recall(Emitter<ChartState> emit) async {
    final chart = _chart;
    final asked = _memory == null
        ? null
        : _withMemory((memory) => memory.recall(chart));
    final before = _weekStart;
    if (chart.bucket == ChartBucket.week) {
      final data = await _resolve();
      _weekStart = await data?.currentWeekStart() ?? _weekStart;
    }
    final view = asked == null ? null : await asked;
    if (emit.isDone) return;
    final recalled = view != null && !_picked;
    if (recalled) {
      _range = view.range;
      _span = view.span;
    }
    // `Bloc.emit` hands on a first state equal to the initial one.
    if (!recalled && _weekStart == before) return;
    emit(
      ChartLoading(
        chart: _chart,
        range: _range,
        span: _span,
        weekStart: _weekStart,
      ),
    );
  }

  /// [use] on the memory, after every use started before it; its answer, or
  /// null where there is no memory or it failed — logged, never thrown.
  ///
  /// The memory is asked for now, as the pick, the recall or the takeover is
  /// made, and not when the link runs: a database switch in between would
  /// otherwise hand the link the new database's memory and write this
  /// chart's view there. A retired one that throws is a memory error.
  Future<T?> _withMemory<T>(Future<T?> Function(ChartViewMemory memory) use) {
    final reader = _memory;
    final asked = reader == null ? null : _askMemory(reader);
    final previous = _memoryTail;
    final run = () async {
      if (asked == null) return null;
      if (previous != null) await previous;
      try {
        final memory = await asked;
        return memory == null ? null : await use(memory);
      } catch (e, st) {
        debugPrint('[ChartBloc] View memory error: $e\n$st');
        return null;
      }
    }();
    _memoryTail = run;
    unawaited(
      run.whenComplete(() {
        if (identical(_memoryTail, run)) _memoryTail = null;
      }),
    );
    return run;
  }

  /// [reader]'s answer, asked at once; null where it throws, logged — a
  /// failure waiting for a link to run would otherwise go unheard.
  static Future<ChartViewMemory?> _askMemory(
    FutureOr<ChartViewMemory?> Function() reader,
  ) async {
    try {
      return await reader();
    } catch (e, st) {
      debugPrint('[ChartBloc] View memory error: $e\n$st');
      return null;
    }
  }

  /// Whether the held read was folded on another day than the reader's
  /// today: a chart left open over midnight moves its today when it is back
  /// in front, never by a timer (DR, the Report's `askAgain`). The readings
  /// are remembered by content, so the read that follows scans no note.
  ///
  /// Synchronous: a held read came from [_data], so its clock is asked
  /// directly, and a chart of days or months awaits nothing on the way back
  /// in front — a cover arriving in such a gap would let a read start under
  /// it.
  bool _dayMoved() {
    final held = _drawnOf(state);
    final data = _data;
    if (held == null || data == null) return false;
    return data.currentDay() != held.data.today;
  }

  /// Whether a weekly chart's held read was folded on another first day of
  /// the week than the calendar's now: Settings may have moved it while the
  /// page was under them, and no note change would say so. Any other chart
  /// asks nothing, and a week start that cannot be read keeps the read held.
  Future<bool> _weekStartMoved() async {
    if (_chart.bucket != ChartBucket.week) return false;
    final held = _drawnOf(state);
    if (held == null) return false;
    final data = await _resolve();
    final now = await data?.currentWeekStart();
    return now != null && now != held.data.weekStart;
  }

  /// Reads now where the chart is in front, and marks it stale where it is
  /// not — the whole of the "never on the typing path" rule.
  Future<void> _refold(Emitter<ChartState> emit) async {
    if (!_inFront) {
      _stale = true;
      return;
    }
    await _read(emit);
  }

  Future<void> _read(Emitter<ChartState> emit) async {
    final data = await _resolve();
    if (data == null) {
      emit(_failed());
      return;
    }
    _stale = false;
    emit(
      ChartLoading(
        chart: _chart,
        range: _range,
        span: _span,
        previous: _drawnOf(state),
        weekStart: _weekStart,
      ),
    );
    try {
      final chart = _chart;
      final read = await data.read(chart);
      if (chart.bucket == ChartBucket.week) _weekStart = read.weekStart;
      _emitReady(emit, read);
    } catch (e, st) {
      debugPrint('[ChartBloc] Read error: $e\n$st');
      emit(_failed());
    }
  }

  void _emitReady(Emitter<ChartState> emit, ChartData data) =>
      emit(_readyOf(data, _chart));

  /// The read [shown] draws, kept by a refold so the plot is not blanked.
  static ChartReady? _drawnOf(ChartState shown) => switch (shown) {
    ChartReady() => shown,
    ChartLoading(:final previous) => previous,
    ChartFailed() => null,
  };

  /// [data] as drawn for [chart] — the chart that read it — and the range
  /// held now: the window once (§14 DG), over the day and the week the data
  /// was folded with, and the facts over it. A read held under a refold
  /// keeps its own chart, so a new bucket never widens the old fold.
  ChartReady _readyOf(ChartData data, SavedChart chart) {
    // The series the page draws: never more than the chart defines.
    final drawn = [
      for (var at = 0; at < data.series.length; at++)
        if (at < chart.series.length) data.series[at].reading.data,
    ];
    final window = chartWindowOf(
      _range,
      today: data.today,
      span: _span,
      firstValueDay: chartFirstValueDay(drawn),
      lastValueDay: chartLastValueDay(drawn),
      bucket: chart.bucket,
      weekStart: data.weekStart,
    );
    return ChartReady(
      chart: chart,
      range: _range,
      span: _span,
      data: data,
      window: window,
      facts: List.unmodifiable([
        for (var at = 0; at < data.series.length; at++)
          data.series[at].reading.data.factsBetween(
            window.firstDay,
            window.lastDay,
            goal: at < chart.series.length ? chart.series[at].goal : null,
          ),
      ]),
      stamp: ++_stamp,
    );
  }

  /// Whether the chart now reads the notes differently: which notes and in
  /// what date format ([ChartSource] compares by value), what is looked for
  /// on a line and which lines are left out, how a day's several values
  /// fold, what a value after today becomes, what stretch one value stands
  /// for and over how many days the trend means (§18 FC) — the last four are
  /// applied to the readings, so asking for them again costs no scan.
  ///
  /// Compared field by field, never over the whole series: a name, a goal
  /// and a colour are part of [ChartSeries]' own equality and no part of the
  /// read, and the list that holds it is not `Equatable` at all —
  /// `SavedChart.fromRow` builds a fresh one on every decode, so `!=` over
  /// the two lists is identity and would read the notes again on any edit.
  /// A reference line is left out for the same reason as a goal: it is a
  /// level on the axis and no part of the read (§17 ED). So is a flat line:
  /// its figure is among the facts whether it is drawn or not.
  static bool _readsDiffer(SavedChart before, SavedChart after) {
    if (before.source != after.source) return true;
    if (before.later != after.later) return true;
    if (before.bucket != after.bucket) return true;
    if (before.averageDays != after.averageDays) return true;
    if (before.series.length != after.series.length) return true;
    for (var at = 0; at < before.series.length; at++) {
      final one = before.series[at];
      final other = after.series[at];
      if (one.mode != other.mode ||
          one.key != other.key ||
          one.fold != other.fold ||
          !listEquals(one.skip, other.skip)) {
        return true;
      }
    }
    return false;
  }
}
