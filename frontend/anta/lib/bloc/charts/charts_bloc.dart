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
class ChartsBloc extends Bloc<ChartsEvent, ChartsState> {
  /// [service] may still be resolving — a page hands over
  /// `ChartService.getInstance()` unawaited, so `BlocProvider.create` stays
  /// synchronous.
  ChartsBloc({required FutureOr<ChartService> service})
    : _seed = service,
      super(const ChartsLoading()) {
    // One handler for every event, chained: two writes land in the order
    // they were asked, and a list is emitted over the store as it stands
    // after the write before it.
    on<ChartsEvent>(_onEvent, transformer: oneAtATime);
    unawaited(_ready);
  }

  final FutureOr<ChartService> _seed;
  late final Future<ChartService?> _ready = _resolve();

  Future<ChartService?> _resolve() async {
    try {
      return await _seed;
    } catch (e, st) {
      debugPrint('[ChartsBloc] No store: $e\n$st');
      return null;
    }
  }

  Future<void> _onEvent(ChartsEvent event, Emitter<ChartsState> emit) async {
    final service = await _ready;
    if (service == null) {
      emit(const ChartsFailed());
      return;
    }
    switch (event) {
      case ChartsOpened():
        break;
      // Each write runs before its answer is handed over: `done?.complete`
      // would not evaluate its argument at all where no completer was given.
      case ChartsCreateRequested(:final draft, :final done):
        final created = await _guard<SavedChart?>(() => service.create(draft));
        done?.complete(created);
      case ChartsRenameRequested(:final id, :final name, :final done):
        final renamed = await _rename(service, id, name);
        done?.complete(renamed ?? false);
      case ChartsDeleteRequested(:final id, :final done):
        final deleted = await _guard(() async {
          await service.delete(id);
          return true;
        });
        done?.complete(deleted ?? false);
    }
    emit(ChartsReady(charts: service.charts, full: service.isFull));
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
