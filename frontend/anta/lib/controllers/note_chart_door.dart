import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bloc/charts/charts_bloc.dart';
import '../constants/chart_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_note_entry.dart';
import '../models/saved_chart.dart';
import '../services/app_navigator.dart';
import '../services/chart_data_service.dart';
import '../services/chart_service.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/charts/chart_words.dart';
import '../widgets/content_rows.dart';
import 'chart_setup_flow.dart';

/// Pushes a chart's page; [NoteChartDoor] never waits for it to close.
typedef NoteChartOpener = void Function(BuildContext context, SavedChart chart);

/// The way from a note to its chart, for both doors — the editor's ⋮ menu
/// and the browser row's sheet (`docs/note-charts-specs/sheets.md` §4): no
/// chart reads the note → the setup with the note filled in; one does → its
/// page; several → a chooser of them, with New chart last (L27).
///
/// The list is asked of a [ChartsBloc] of the door's own, closed once the
/// way is taken: the chart's page builds its own, and a list held for that
/// page's life would relist on every write for nobody. Holds no
/// [BuildContext]: [open] takes the caller's.
class NoteChartDoor {
  /// The seams default to production's: a list over the app's store, the
  /// one setup flow, and [AppNavigator.toChart]. A test hands fakes.
  NoteChartDoor({
    ChartsBloc Function()? charts,
    ChartSetupFlow? setup,
    NoteChartOpener? openChart,
    Future<List<ChartNoteEntry>> Function(List<String>)? notes,
  }) : _charts = charts ?? _storeCharts,
       _setup = setup ?? ChartSetupFlow(),
       _openChart = openChart ?? _toChart,
       _notes = notes ?? _noteEntries;

  final ChartsBloc Function() _charts;
  final ChartSetupFlow _setup;
  final NoteChartOpener _openChart;
  final Future<List<ChartNoteEntry>> Function(List<String>) _notes;

  /// Whether a way this door started is still being decided: a second press
  /// meanwhile — two taps in one frame — opens nothing.
  bool _busy = false;

  static ChartsBloc _storeCharts() =>
      ChartsBloc(service: ChartService.getInstance());

  static Future<List<ChartNoteEntry>> _noteEntries(List<String> ids) async =>
      (await ChartDataService.getInstance()).noteEntries(ids);

  static void _toChart(BuildContext context, SavedChart chart) =>
      unawaited(AppNavigator.toChart(context, chart: chart));

  /// Opens the way from the note [noteId], titled [title], to its chart.
  /// A list the store cannot give is said and nothing opens.
  ///
  /// The note is asked about first, by the census the chart's reader uses:
  /// both doors hide Chart on a partner's note from a flag that can be
  /// stale, and a setup opened on her note would chart it (M). Every error
  /// ends here, said once — the doors call this unawaited, and an uncaught
  /// one would leave the shared door busy for the session.
  Future<void> open(
    BuildContext context, {
    required String noteId,
    required String title,
  }) async {
    if (_busy) return;
    _busy = true;
    ChartsBloc? charts;
    try {
      final entries = await _notes([noteId]);
      if (!context.mounted) return;
      final note = entries.where((entry) => entry.id == noteId).firstOrNull;
      if (note?.state != ChartNoteState.found &&
          note?.state != ChartNoteState.notAvailable) {
        CustomSnackbar.showError(
          context,
          AppLocalizations.of(context)!.chartNoteNotFound,
        );
        return;
      }
      final list = charts = _charts();
      // A list closed before it answers ends the way with nothing said: the
      // store refused nothing, it was torn down.
      final listed = list.stream.cast<ChartsState?>().firstWhere(
        (state) => state is ChartsReady || state is ChartsFailed,
        orElse: () => null,
      );
      list.add(const ChartsOpened());
      final state = await listed;
      if (state == null || !context.mounted) return;
      if (state is! ChartsReady) {
        CustomSnackbar.showError(
          context,
          AppLocalizations.of(context)!.launchOpenFailed,
        );
        return;
      }
      final reading = [
        for (final chart in state.charts)
          if (_reads(chart, noteId)) chart,
      ];
      switch (reading) {
        case []:
          await _create(context, list, state.full, noteId, title);
        case [final only]:
          _openChart(context, only);
        default:
          await _choose(context, list, state.full, reading, noteId, title);
      }
    } catch (e, st) {
      debugPrint('[NoteChartDoor] open failed: $e\n$st');
      if (context.mounted) {
        CustomSnackbar.showError(
          context,
          AppLocalizations.of(context)!.launchOpenFailed,
        );
      }
    } finally {
      // Not waited for: the way is taken, and nothing reads this list again.
      if (charts != null) unawaited(charts.close());
      _busy = false;
    }
  }

  /// A chart made by a newer version is never read (Z), so it is no chart
  /// of the note's here either.
  static bool _reads(SavedChart chart, String noteId) =>
      chart.isReadable &&
      switch (chart.source) {
        NotesChartSource(:final noteIds) => noteIds.contains(noteId),
      };

  Future<void> _create(
    BuildContext context,
    ChartsBloc charts,
    bool full,
    String noteId,
    String title,
  ) async {
    if (full) {
      CustomSnackbar.show(
        context,
        AppLocalizations.of(context)!.chartNewFull(ChartMetrics.maxCharts),
      );
      return;
    }
    final created = await _setup.create(
      context,
      charts: charts,
      fromNote: (id: noteId, title: title),
    );
    if (created != null && context.mounted) _openChart(context, created);
  }

  /// The browser's row sheet, so both doors choose in one idiom (L27). New
  /// chart stays in place on a full store, off, with the reason under it.
  Future<void> _choose(
    BuildContext context,
    ChartsBloc charts,
    bool full,
    List<SavedChart> reading,
    String noteId,
    String title,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    SavedChart? picked;
    var startNew = false;
    await showRowActionSheet(
      context,
      title: l10n.charts,
      actions: [
        for (final chart in reading)
          RowAction(
            icon: Icons.show_chart_rounded,
            label: chartTitleOf(chart, l10n),
            identifier: SemanticsIds.chartChooser(chart.id),
            onSelected: () => picked = chart,
          ),
        RowAction(
          icon: Icons.add_rounded,
          label: l10n.chartNew,
          identifier: SemanticsIds.chartChooserNew,
          enabled: !full,
          caption: full ? l10n.chartNewFull(ChartMetrics.maxCharts) : null,
          onSelected: () => startNew = true,
        ),
      ],
    );
    if (!context.mounted) return;
    if (picked case final chart?) {
      _openChart(context, chart);
    } else if (startNew) {
      await _create(context, charts, full, noteId, title);
    }
  }
}
