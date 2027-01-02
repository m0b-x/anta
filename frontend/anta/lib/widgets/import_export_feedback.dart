import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_event.dart';
import '../bloc/import_export/import_export_state.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../utils/custom_snackbar.dart';
import 'app_dialogs.dart';

/// Answers the [ImportExportBloc] for a page that lists notes: a loading
/// dialog while an export or an import runs, then a message. The note and
/// folder rows just dispatch events; all UI feedback funnels through here so
/// behavior stays consistent whether the trigger came from a folder row or a
/// note row.
///
/// On the phone every mounted one answers. On the Mac the shell's alone does
/// ([ImportExportFeedback.ofShell]), for a list there can be replaced while
/// the work runs, or be absent (N16 of `docs/macos-notes.md`); a page's own
/// then only calls [onImported].
class ImportExportFeedback extends StatefulWidget {
  const ImportExportFeedback({super.key, required this.child, this.onImported})
    : _isOfShell = false;

  /// The one that answers on the Mac, whatever page asked and whichever is
  /// shown when the work ends.
  const ImportExportFeedback.ofShell({super.key, required this.child})
    : onImported = null,
      _isOfShell = true;

  final Widget child;
  final bool _isOfShell;

  /// Asked after an import, of a page that does not answer too: what came in
  /// may be in any of their lists.
  final VoidCallback? onImported;

  @override
  State<ImportExportFeedback> createState() => _ImportExportFeedbackState();
}

class _ImportExportFeedbackState extends State<ImportExportFeedback> {
  /// The loading dialog of what runs, so that it is closed exactly once: as
  /// the file is handed over, or on the terminal state.
  LoadingDialog? _loading;

  bool get _answers => widget._isOfShell || !MacLayout.active;

  @override
  void dispose() {
    _loading?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<ImportExportBloc, ImportExportState>(
        listener: _onState,
        child: widget.child,
      );

  void _onState(BuildContext context, ImportExportState state) {
    final operation = switch (state) {
      ImportExportInitial() => null,
      ImportExportInProgress() => state.operation,
      ImportExportHandingOver() => state.operation,
      ImportExportCalledOff() => state.operation,
      ImportExportExportSuccess() => state.operation,
      ImportExportImportSuccess() => state.operation,
      ImportExportFailure() => state.operation,
    };
    // The calendar's and the report's exports are answered by the page that
    // started them (`CalendarExportController`, D46): this page stays under
    // them on the stack, and its dialog and bar would stack over theirs. The
    // shell has no page under it and shows their dialog, and no more.
    if (operation == ImportExportOperation.exportCalendar ||
        operation == ImportExportOperation.exportText) {
      if (widget._isOfShell) _showLoading(context, state);
      return;
    }
    if (!_answers) {
      if (state is ImportExportImportSuccess) widget.onImported?.call();
      return;
    }
    _showLoading(context, state);
    if (state is ImportExportInitial ||
        state is ImportExportInProgress ||
        state is ImportExportHandingOver) {
      return;
    }

    final l10n = AppLocalizations.of(context)!;
    // The shell speaks through the navigator, whose message finds its place
    // by what is in front: the columns, or a page over the window.
    _say(
      widget._isOfShell ? Navigator.of(context).context : context,
      state,
      l10n,
    );
    // The import wrote new folders/notes; refresh the visible list so
    // the user sees them immediately.
    if (state is ImportExportImportSuccess) widget.onImported?.call();
    // Reset the bloc back to Initial so the next operation starts from a
    // clean slate (also so the next InProgress emission triggers).
    context.read<ImportExportBloc>().add(const ImportExportReset());
  }

  /// Opens the loading dialog as work begins, and closes it with whatever
  /// state comes next.
  void _showLoading(BuildContext context, ImportExportState state) {
    if (state is ImportExportInitial) return;
    if (state is ImportExportInProgress) {
      _loading ??= AppDialogs.openLoading(
        context,
        message: _progressMessage(
          state.operation,
          AppLocalizations.of(context)!,
        ),
      );
      return;
    }
    _loading?.close();
    _loading = null;
  }

  void _say(
    BuildContext context,
    ImportExportState state,
    AppLocalizations l10n,
  ) {
    if (state is ImportExportFailure) {
      final label = state.saveFailed
          ? l10n.fileSaveFailed
          : _failureMessage(state.operation, l10n);
      CustomSnackbar.showError(
        context,
        MacLayout.active ? label : '$label: ${state.message}',
      );
    } else if (state is ImportExportImportSuccess) {
      final summary = l10n.importedSummary(
        state.result.foldersImported,
        state.result.notesImported,
      );
      final skipped = state.result.notesSkipped;
      // A file the import could not read is left out; without this line
      // the loss would read as a clean import.
      CustomSnackbar.showSuccess(
        context,
        skipped == 0
            ? summary
            : '$summary\n${l10n.importSkippedFiles(skipped)}',
      );
    }
  }

  String _progressMessage(ImportExportOperation op, AppLocalizations l10n) {
    switch (op) {
      case ImportExportOperation.exportNote:
        return l10n.exportingNote;
      case ImportExportOperation.exportFolder:
        return l10n.exportingFolder;
      case ImportExportOperation.exportItems:
        return l10n.exportingSelection;
      case ImportExportOperation.exportCalendar:
        return l10n.exportingEvents;
      case ImportExportOperation.exportText:
        return l10n.exportingReport;
      case ImportExportOperation.importFile:
      case ImportExportOperation.importArchive:
        return l10n.importingFile;
    }
  }

  String _failureMessage(ImportExportOperation op, AppLocalizations l10n) {
    switch (op) {
      case ImportExportOperation.exportNote:
        return l10n.noteExportError;
      case ImportExportOperation.exportFolder:
        return l10n.folderExportError;
      case ImportExportOperation.exportItems:
        return l10n.selectionExportError;
      case ImportExportOperation.exportCalendar:
        return l10n.eventsExportError;
      case ImportExportOperation.exportText:
        return l10n.reportExportError;
      case ImportExportOperation.importFile:
      case ImportExportOperation.importArchive:
        return l10n.importFileError;
    }
  }
}
