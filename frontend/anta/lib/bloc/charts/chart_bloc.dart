import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/chart_data.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart';
import '../../services/chart_data_service.dart';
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
/// the next [ChartVisibilityChanged] that says it is in front. A chart under
/// the editor therefore never re-reads a note being typed, and a range chip
/// reads nothing at all — every range is a window on the same readings.
class ChartBloc extends Bloc<ChartEvent, ChartState> {
  /// [data] may still be resolving — a page hands over
  /// `ChartDataService.getInstance()` unawaited, so `BlocProvider.create`
  /// stays synchronous. [inFront] starts true: a page builds its bloc as it
  /// opens.
  ChartBloc({
    required SavedChart chart,
    required FutureOr<ChartDataService> data,
    bool inFront = true,
  }) : _chart = chart,
       _seed = data,
       _inFront = inFront,
       _range = chart.range,
       super(ChartLoading(chart: chart, range: chart.range)) {
    on<ChartEvent>(_onEvent, transformer: oneAtATime);
    unawaited(_listen());
  }

  final FutureOr<ChartDataService> _seed;
  SavedChart _chart;
  ChartRange _range;
  bool _inFront;

  /// A note the chart reads moved while it was not in front: read again as
  /// soon as it is.
  bool _stale = false;

  int _stamp = 0;
  ChartDataService? _data;
  StreamSubscription<Set<String>>? _notesSub;

  Future<ChartDataService?> _resolve() async {
    try {
      return _data ??= await _seed;
    } catch (e, st) {
      debugPrint('[ChartBloc] No reader: $e\n$st');
      return null;
    }
  }

  Future<void> _listen() async {
    final data = await _resolve();
    if (data == null || isClosed) return;
    _notesSub = data.notesChanged.listen((notes) {
      if (!isClosed) add(ChartNotesChanged(notes));
    });
  }

  @override
  Future<void> close() {
    _notesSub?.cancel();
    return super.close();
  }

  Future<void> _onEvent(ChartEvent event, Emitter<ChartState> emit) async {
    switch (event) {
      case ChartOpened():
        await _read(emit);
      case ChartRangeChanged(:final range):
        if (range == _range) return;
        _range = range;
        final shown = state;
        if (shown is ChartReady) {
          _emitReady(emit, shown.data);
        } else {
          await _read(emit);
        }
      case ChartRedefined(:final chart):
        final before = _chart;
        _chart = chart;
        if (_readsDiffer(before, chart)) {
          await _refold(emit);
        } else if (state case final ChartReady shown) {
          // A name, a goal, a colour or the average line: drawn from the
          // readings already held.
          _emitReady(emit, shown.data);
        }
      case ChartVisibilityChanged(:final inFront):
        _inFront = inFront;
        if (inFront && _stale) await _read(emit);
      case ChartNotesChanged(:final noteIds):
        if (!_reads(noteIds)) return;
        await _refold(emit);
    }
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
      emit(ChartFailed(chart: _chart, range: _range));
      return;
    }
    _stale = false;
    final shown = state;
    emit(
      ChartLoading(
        chart: _chart,
        range: _range,
        previous: shown is ChartReady ? shown : null,
      ),
    );
    try {
      _emitReady(emit, await data.read(_chart));
    } catch (e, st) {
      debugPrint('[ChartBloc] Read error: $e\n$st');
      emit(ChartFailed(chart: _chart, range: _range));
    }
  }

  void _emitReady(Emitter<ChartState> emit, ChartData data) {
    emit(
      ChartReady(
        chart: _chart,
        range: _range,
        data: data,
        facts: _factsOf(data),
        stamp: ++_stamp,
      ),
    );
  }

  /// What [_range] reads as per series, over the day the data was folded
  /// against.
  List<ChartRangeFacts> _factsOf(ChartData data) => List.unmodifiable([
    for (var at = 0; at < data.series.length; at++)
      data.series[at].reading.data.factsFor(
        _range,
        today: data.today,
        goal: at < _chart.series.length ? _chart.series[at].goal : null,
      ),
  ]);

  /// Whether the chart now reads the notes differently: which notes, what is
  /// looked for on a line, how a day's values fold, the date order. A chart
  /// that only looks different is not read again.
  static bool _readsDiffer(SavedChart before, SavedChart after) =>
      before.source != after.source || before.series != after.series;

  /// Whether this chart reads any of [noteIds].
  bool _reads(Set<String> noteIds) => switch (_chart.source) {
    NotesChartSource(noteIds: final mine) => mine.any(noteIds.contains),
  };
}
