import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_event.dart';
import '../bloc/import_export/import_export_state.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import '../utils/custom_snackbar.dart';
import 'app_dialogs.dart';

/// Answers the [ImportExportBloc] for a page that lists notes: a loading
/// dialog while an export or an import runs, then a message. The note and
/// folder rows just dispatch events; all UI feedback funnels through here so
/// behavior stays consistent whether the trigger came from a folder row or a
/// note row.
///
/// On the phone every mounted one answers. On the Mac one alone does, the
/// list on screen (N12 of `docs/macos-notes.md`): the page on top of the list
/// column, or the last such page opened over the window. Another page over the
/// window, a note's, leaves the list beneath it to answer for what it exports.
class ImportExportFeedback extends StatefulWidget {
  const ImportExportFeedback({super.key, required this.child, this.onImported});

  final Widget child;

  /// Asked after an import, of a page that does not answer too: what came in
  /// may be in any of their lists.
  final VoidCallback? onImported;

  @override
  State<ImportExportFeedback> createState() => _ImportExportFeedbackState();
}

class _ImportExportFeedbackState extends State<ImportExportFeedback> {
  /// Every mounted one, the last opened last.
  static final List<_ImportExportFeedbackState> _mounted = [];

  /// The navigator this page's loading dialog is on, so that the listener can
  /// pop it exactly once on the terminal state transition.
  NavigatorState? _loadingOn;

  bool get _answers =>
      !MacLayout.active ||
      identical(
        _mounted.where((other) => other._isTopOfColumn).lastOrNull,
        this,
      );

  /// True on a route of its own too, whose place [_mounted] tells.
  bool get _isTopOfColumn {
    final seat = ShellSeat.of(context)?.seat;
    final shell = AppNavigator.shell;
    if (seat == null || shell == null) return true;
    return identical(shell.stackOf(seat.column).lastOrNull, seat.entry);
  }

  @override
  void initState() {
    super.initState();
    _mounted.add(this);
  }

  @override
  void dispose() {
    _mounted.remove(this);
    // A page of the Mac's columns can go with its dialog up, its folder
    // deleted on another device, and nobody else would close that.
    if (_loadingOn case final navigator? when MacLayout.active) {
      scheduleMicrotask(() {
        if (navigator.mounted) navigator.pop();
      });
    }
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
      ImportExportExportSuccess() => state.operation,
      ImportExportImportSuccess() => state.operation,
      ImportExportFailure() => state.operation,
    };
    // The calendar's and the report's exports are answered by the page that
    // started them (`CalendarExportController`, D46): this page stays under
    // them on the stack, and its dialog and bar would stack over theirs.
    if (operation == ImportExportOperation.exportCalendar ||
        operation == ImportExportOperation.exportText) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final answers = _answers;
    if (state is ImportExportInProgress) {
      if (!answers || _loadingOn != null) return;
      _loadingOn = Navigator.of(context, rootNavigator: true);
      AppDialogs.showLoading(
        context,
        message: _progressMessage(state.operation, l10n),
      );
      return;
    }

    if (state is ImportExportInitial) return;

    // Terminal state: pop the loading dialog once if it's still up.
    if (_loadingOn != null) {
      _loadingOn = null;
      AppNavigator.pop(context);
    }

    if (answers) _say(context, state, l10n);
    // The import wrote new folders/notes; refresh the visible list so
    // the user sees them immediately.
    if (state is ImportExportImportSuccess) widget.onImported?.call();
    // Reset the bloc back to Initial so the next operation starts from a
    // clean slate (also so the next InProgress emission triggers).
    if (answers) {
      context.read<ImportExportBloc>().add(const ImportExportReset());
    }
  }

  void _say(
    BuildContext context,
    ImportExportState state,
    AppLocalizations l10n,
  ) {
    if (state is ImportExportFailure) {
      CustomSnackbar.showError(
        context,
        '${_failureMessage(state.operation, l10n)}: ${state.message}',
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
