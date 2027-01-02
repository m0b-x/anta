import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bloc/charts/charts_bloc.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/chart_note_entry.dart';
import '../models/chart_preview.dart';
import '../models/note_metadata.dart';
import '../models/saved_chart.dart';
import '../services/chart_data_service.dart';
import '../services/chart_service.dart' show ChartWriteOutcome;
import '../services/settings_service.dart';
import '../utils/custom_snackbar.dart';
import '../utils/waited_write.dart';
import '../widgets/chart_setup_sheet.dart';
import '../widgets/note_picker_dialog.dart';

/// A chart's trip through its setup, for every surface that opens one: the
/// Charts list, a chart's page and the two doors from a note
/// (`docs/note-charts-roadmap.md` §4.8). One sequence, so they never drift
/// apart on what the sheet is handed or what a refused write says —
/// [CheckEditorFlow]'s shape.
///
/// It binds the sheet's four seams to the one door to the notes,
/// [ChartDataService], so no widget reaches a repository; and what the sheet
/// hands back goes to the [ChartsBloc] the caller names, the one writer.
/// Holds no [BuildContext]: each call takes the caller's.
class ChartSetupFlow {
  /// The seams default to production's: the data service names the notes,
  /// reads the preview and counts the dates, and the picker offers the
  /// person's own notes only (M). A test hands fakes.
  ChartSetupFlow({
    ChartNotesResolver? resolveNotes,
    ChartNotePicker? pickNote,
    ChartPreviewReader? readPreview,
    ChartDateCounter? countDates,
    ChartCalendarAppearance? calendarAppearance,
  }) : _resolveNotes = resolveNotes ?? _noteEntries,
       _pickNote = pickNote ?? _pickOwnNote,
       _readPreview = readPreview ?? _preview,
       _countDates = countDates ?? _dateCounts,
       _calendarAppearance = calendarAppearance ?? _readCalendarAppearance;

  final ChartNotesResolver _resolveNotes;
  final ChartNotePicker _pickNote;
  final ChartPreviewReader _readPreview;
  final ChartDateCounter _countDates;
  final ChartCalendarAppearance _calendarAppearance;

  /// Whether a sheet this flow asked for is opening or open: a second press
  /// meanwhile — two taps in one frame — opens nothing.
  bool _open = false;

  static Future<List<ChartNoteEntry>> _noteEntries(List<String> ids) async =>
      (await ChartDataService.getInstance()).noteEntries(ids);

  static Future<NoteMetadata?> _pickOwnNote(BuildContext context) =>
      showNotePickerDialog(context, ownOnly: true);

  static Future<ChartPreview> _preview(
    ChartSeries series,
    NotesChartSource source,
  ) async => (await ChartDataService.getInstance()).preview(series, source);

  static Future<Map<String, int>> _dateCounts(List<String> noteIds) async =>
      (await ChartDataService.getInstance()).dateCounts(noteIds);

  static Future<CalendarAppearance> _readCalendarAppearance() async =>
      (await SettingsService.getInstance()).getCalendarAppearance();

  /// Opens the setup on a new chart — on [fromNote] filled in, from a note's
  /// door — and hands the draft to [charts]. Answers the chart as the store
  /// listed it, or null when the sheet was left, another was open, or the
  /// store refused (said once, as [CheckEditorFlow] says it).
  Future<SavedChart?> create(
    BuildContext context, {
    required ChartsBloc charts,
    ({String id, String title})? fromNote,
  }) async {
    if (_open) return null;
    final host = CustomSnackbar.hostOf(context);
    final l10n = AppLocalizations.of(context)!;
    final draft = await _show(context, fromNote: fromNote);
    if (draft == null || charts.isClosed) return null;
    final done = Completer<SavedChart?>();
    charts.add(ChartsCreateRequested(draft, done: done));
    final created = await waitedForByQuit(done.future);
    if (created == null) {
      if (context.mounted) {
        _sayRefused(context, host, l10n);
      } else {
        _sayRefused(null, host, l10n);
      }
    }
    return created;
  }

  /// Opens the setup on [chart] and hands the edit to [charts]. Answers the
  /// chart as the store holds it after the save — an unchanged save
  /// included, since the store holds what was asked — or null when the sheet
  /// was left, another was open, or the store refused or failed.
  Future<SavedChart?> edit(
    BuildContext context, {
    required ChartsBloc charts,
    required SavedChart chart,
  }) async {
    if (_open) return null;
    final host = CustomSnackbar.hostOf(context);
    final l10n = AppLocalizations.of(context)!;
    final edited = await _show(context, initial: chart);
    if (edited == null || charts.isClosed) return null;
    final done = Completer<ChartWriteOutcome?>();
    charts.add(ChartsSaveRequested(edited, base: chart, done: done));
    final outcome = await waitedForByQuit(done.future);
    switch (outcome) {
      case ChartWriteOutcome.written:
      case ChartWriteOutcome.unchanged:
        return _listed(charts, edited.id) ?? edited;
      case ChartWriteOutcome.refused:
      case null:
        if (context.mounted) {
          _sayRefused(context, host, l10n);
        } else {
          _sayRefused(null, host, l10n);
        }
        return null;
    }
  }

  Future<SavedChart?> _show(
    BuildContext context, {
    SavedChart? initial,
    ({String id, String title})? fromNote,
  }) async {
    _open = true;
    try {
      // The phone's keyboard would come up again behind the sheet. The Mac
      // leaves the keys where they are, to come back there as the panel closes.
      if (!MacLayout.active) FocusManager.instance.primaryFocus?.unfocus();
      return await ChartSetupSheet.show(
        context,
        initial: initial,
        fromNote: fromNote,
        resolveNotes: _resolveNotes,
        pickNote: _pickNote,
        readPreview: _readPreview,
        countDates: _countDates,
        calendarAppearance: _calendarAppearance,
      );
    } finally {
      _open = false;
    }
  }

  /// The list's copy of the chart under [id], which is the store's after
  /// the save it answered: the bloc lists before the next event runs.
  static SavedChart? _listed(ChartsBloc charts, String id) {
    final state = charts.state;
    if (state is! ChartsReady) return null;
    for (final chart in state.charts) {
      if (chart.id == id) return chart;
    }
    return null;
  }

  /// Said once: where the sheet was opened while that page stands, else over
  /// the page beneath it, through the host taken at the press.
  static void _sayRefused(
    BuildContext? context,
    SnackbarHost host,
    AppLocalizations l10n,
  ) {
    final message = l10n.chartSaveFailed;
    if (context != null) {
      CustomSnackbar.showError(context, message);
    } else {
      host.showError(message);
    }
  }
}
