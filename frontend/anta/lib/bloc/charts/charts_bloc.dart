import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/saved_chart.dart';
import '../../services/chart_service.dart';
import '../one_at_a_time.dart';
import 'charts_event.dart';
import 'charts_state.dart';

export 'charts_event.dart';
export 'charts_state.dart';

/// The Charts list (`docs/note-charts-roadmap.md` §4.6): it routes the
/// page's presses to [ChartService] and lists what the store publishes
/// afterwards.
///
/// Thin on purpose, and **it reads no note** (N): it never touches
/// `ChartDataService`, so opening the list costs no text and no scan however
/// many notes its charts name. A chart's numbers are the chart page's, read
/// when that page is in front.
///
/// Once open, it relists whenever the store publishes ([ChartService.changes])
/// — a write from a note's door, a pull, a restore — so the list is never
/// behind a write made elsewhere.
class ChartsBloc extends Bloc<ChartsEvent, ChartsState> {
  /// [service] may still be resolving — a page hands over
  /// `ChartService.getInstance()` unawaited, so `BlocProvider.create` stays
  /// synchronous.
  ///
  /// [resolve] is asked again on every change the store announces, and the
  /// presses after it go to what it answered: a database switch retires the
  /// instance [service] gave, and its list would be the old database's (AM's
  /// reasoning, for the list).
  ChartsBloc({
    required FutureOr<ChartService> service,
    FutureOr<ChartService> Function() resolve = ChartService.getInstance,
  }) : _seed = service,
       _resolveAgain = resolve,
       super(const ChartsLoading()) {
    // One handler for every event, chained: two writes land in the order
    // they were asked, and a list is emitted over the store as it stands
    // after the write before it.
    on<ChartsEvent>(_onEvent, transformer: oneAtATime);
    unawaited(_listen());
  }

  final FutureOr<ChartService> _seed;
  final FutureOr<ChartService> Function() _resolveAgain;
  late Future<ChartService?> _ready = _resolve();

  StreamSubscription<void>? _changes;
  bool _closing = false;

  /// Set once a [ChartsOpened] has listed: a change before it has no list
  /// to bring up to date, and the open lists anyway.
  bool _opened = false;

  Future<ChartService?> _resolve() async {
    try {
      return await _seed;
    } catch (e, st) {
      debugPrint('[ChartsBloc] No store: $e\n$st');
      return null;
    }
  }

  /// The store [_resolveAgain] answers now, or [before] when it throws: a
  /// change is no reason to lose a store that answered.
  Future<ChartService?> _again(Future<ChartService?> before) async {
    try {
      return await _resolveAgain();
    } catch (e, st) {
      debugPrint('[ChartsBloc] No store after a change: $e\n$st');
      return before;
    }
  }

  /// The store's announcements, heard through the instance [service] gave:
  /// the stream is the class's, so it outlives that instance.
  Future<void> _listen() async {
    final service = await _ready;
    if (service == null || _closing) return;
    _changes = service.changes.listen((_) {
      if (!_closing) add(const ChartsStoreChanged());
    });
  }

  /// The presses whose handler has not started, each able to refuse itself.
  /// A sheet awaits its [Completer] with a spinner up and no way back, so
  /// every path out of this bloc answers it: a store that never resolved, a
  /// write that threw, and a close — `oneAtATime` drops the events that have
  /// not started, and theirs would never run at all. A handler that has
  /// started answers its own press when its write returns, so a close during
  /// a write that worked never reports it as failed.
  final Map<ChartsEvent, void Function()> _unanswered = Map.identity();

  /// A press after [close] is answered with its refusal and dropped, never
  /// thrown: a sheet that outlived its page still gets its answer.
  @override
  void add(ChartsEvent event) {
    if (_closing) {
      _refuse(event);
      return;
    }
    switch (event) {
      case ChartsCreateRequested(:final done):
        _track<SavedChart?>(event, done, null);
      case ChartsRenameRequested(:final done):
        _track<bool>(event, done, false);
      case ChartsDeleteRequested(:final done):
        _track<bool>(event, done, false);
      case ChartsReorderRequested(:final done):
        _track<bool>(event, done, false);
      case ChartsSaveRequested(:final done):
        _track<ChartWriteOutcome?>(event, done, null);
      case ChartsOpened():
      case ChartsStoreChanged():
        break;
    }
    super.add(event);
  }

  @override
  Future<void> close() async {
    _closing = true;
    for (final refuse in _unanswered.values.toList(growable: false)) {
      refuse();
    }
    _unanswered.clear();
    await _changes?.cancel();
    return super.close();
  }

  void _track<T>(ChartsEvent event, Completer<T>? done, T refusal) {
    if (done == null || done.isCompleted) return;
    _unanswered[event] = () => _answer(done, refusal);
    done.future.whenComplete(() => _unanswered.remove(event));
  }

  /// [done] answered once, never twice: a close may have refused it already.
  static void _answer<T>(Completer<T>? done, T value) {
    if (done != null && !done.isCompleted) done.complete(value);
  }

  Future<void> _onEvent(ChartsEvent event, Emitter<ChartsState> emit) async {
    // Started: from here this handler answers the press itself. An emit
    // after a close lands on the emitter the close cancelled, which drops it.
    _unanswered.remove(event);
    if (event is ChartsStoreChanged) {
      if (!_opened) return;
      _ready = _again(_ready);
    } else if (event is ChartsOpened && state is ChartsFailed) {
      // The page's Retry after a store that never answered: asked again,
      // and listened to once it answers, or the retry could only fail.
      _ready = _again(_ready);
      if (_changes == null) unawaited(_listen());
    }
    final service = await _ready;
    if (service == null) {
      _refuse(event);
      emit(const ChartsFailed());
      return;
    }
    switch (event) {
      case ChartsOpened():
      case ChartsStoreChanged():
        break;
      // Each write runs before its answer is handed over: `done?.complete`
      // would not evaluate its argument at all where no completer was given.
      case ChartsCreateRequested(:final draft, :final done):
        final created = await _guard<SavedChart?>(() => service.create(draft));
        _answer(done, created);
      case ChartsRenameRequested(:final id, :final name, :final done):
        final renamed = await _rename(service, id, name);
        _answer(done, renamed ?? false);
      case ChartsDeleteRequested(:final id, :final done):
        final deleted = await _guard(() async {
          await service.delete(id);
          return true;
        });
        _answer(done, deleted ?? false);
      case ChartsReorderRequested(
        :final id,
        :final oldIndex,
        :final newIndex,
        :final done,
      ):
        final reordered = await _reorder(service, id, oldIndex, newIndex, emit);
        _answer(done, reordered);
      case ChartsSaveRequested(:final chart, :final done):
        final outcome = await _guard(() => service.save(chart));
        _answer(done, outcome);
    }
    // An equal list emits nothing: `Bloc.emit` drops a state equal to the
    // current one, and a change that moved nothing here is such a state.
    emit(ChartsReady(charts: service.charts, full: service.isFull));
    if (event is ChartsOpened) _opened = true;
  }

  /// Nothing was written and nothing will be: the press is answered with
  /// its refusal rather than left waiting.
  static void _refuse(ChartsEvent event) {
    switch (event) {
      case ChartsCreateRequested(:final done):
        _answer<SavedChart?>(done, null);
      case ChartsRenameRequested(:final done):
        _answer<bool>(done, false);
      case ChartsDeleteRequested(:final done):
        _answer<bool>(done, false);
      case ChartsReorderRequested(:final done):
        _answer<bool>(done, false);
      case ChartsSaveRequested(:final done):
        _answer<ChartWriteOutcome?>(done, null);
      case ChartsOpened():
      case ChartsStoreChanged():
        break;
    }
  }

  /// The chart as the list holds it, renamed. A chart that is gone or made
  /// by a newer version is never written back (Z); an unchanged name is
  /// taken as written, since the store holds what was asked for.
  Future<bool?> _rename(ChartService service, String id, String name) {
    SavedChart? listed;
    for (final chart in service.charts) {
      if (chart.id == id) listed = chart;
    }
    if (listed == null || !listed.isReadable) return Future.value(false);
    final renamed = listed.copyWith(name: name);
    return _guard(() async {
      final outcome = await service.save(renamed);
      return outcome != ChartWriteOutcome.refused;
    });
  }

  /// The shown list with the row at [oldIndex] moved to [newIndex], emitted
  /// before the store writes it, so a dropped row stays where the finger left
  /// it rather than snapping back for the write's length. A write that throws
  /// answers false, and the list emitted after it is the store's order again.
  /// Indices outside the shown list — it changed under the press — write
  /// nothing; a row dropped back into its own slot writes nothing either,
  /// since the write would only tick every moved row's clock.
  Future<bool> _reorder(
    ChartService service,
    String id,
    int oldIndex,
    int newIndex,
    Emitter<ChartsState> emit,
  ) async {
    final shown = state;
    if (shown is! ChartsReady) return false;
    final ordered = List<SavedChart>.of(shown.charts);
    if (oldIndex < 0 ||
        oldIndex >= ordered.length ||
        newIndex < 0 ||
        newIndex >= ordered.length) {
      return false;
    }
    // The list was relisted since the press: the row in that slot is not
    // the one that was moved, and moving it would reorder a chart nobody
    // touched. The press is refused and the list shows what the store holds.
    if (ordered[oldIndex].id != id) return false;
    if (oldIndex == newIndex) return true;
    ordered.insert(newIndex, ordered.removeAt(oldIndex));
    emit(ChartsReady(charts: List.unmodifiable(ordered), full: shown.full));
    final written = await _guard(() async {
      await service.reorder([for (final chart in ordered) chart.id]);
      return true;
    });
    return written ?? false;
  }

  /// [write]'s answer, or null when the store threw: a failed write leaves
  /// the list as the store last published it and answers the press.
  Future<T?> _guard<T>(Future<T> Function() write) async {
    try {
      return await write();
    } catch (e, st) {
      debugPrint('[ChartsBloc] Write error: $e\n$st');
      return null;
    }
  }
}
