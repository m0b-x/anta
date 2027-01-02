import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_event.dart';
import '../bloc/import_export/import_export_state.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_event.dart';
import '../models/export_format.dart';
import '../services/export_destination.dart';
import '../utils/custom_snackbar.dart';

/// The calendar's exports — the `.ics` export started from the ⋮ menu of the
/// calendar, the overview or the report, and the report's Markdown share —
/// reported back by snackbar.
///
/// One per page, and a page answers only for the export it started: both
/// pages can be mounted at once — the overview pushed over the calendar — and
/// [ImportExportBloc] is app-wide, so a listener that answered every calendar
/// export would show each one's snackbar twice. The share sheet and the
/// temp-file cleanup behind it stay the service's job; pages never touch
/// `SharePlus`.
///
/// On the Mac the events are saved and never sent (X2 of
/// `docs/macos-sync-files.md`), the report goes either way, and only a saved
/// file is spoken of: one that was sent, or called off, is its own answer.
class CalendarExportController {
  /// The operation this page started and has not heard back from.
  ImportExportOperation? _pending;

  /// Whether that operation saves its file.
  bool _isSaving = false;

  /// Whether an export this page started has not reported back yet.
  bool get isPending => _pending != null;

  void start(BuildContext context, List<CalendarEvent> events) {
    final save = MacLayout.active;
    if (!_begin(ImportExportOperation.exportCalendar, save: save)) return;
    context.read<ImportExportBloc>().add(
      ExportCalendarRequested(events: events, share: !save, save: save),
    );
  }

  /// Shares [text] as one file named [fileName] — the report's Markdown —
  /// beside [anchor] on the Mac, or there, with [save], asks where to save it.
  void startText(
    BuildContext context, {
    required String fileName,
    required String text,
    required ExportFormat format,
    bool save = false,
    Rect? anchor,
  }) {
    if (!_begin(ImportExportOperation.exportText, save: save)) return;
    context.read<ImportExportBloc>().add(
      ExportTextRequested(
        fileName: fileName,
        text: text,
        format: format,
        share: !save,
        save: save,
        anchor: anchor,
      ),
    );
  }

  /// Takes [operation] for this page's. False while the Mac's [FileDoor] is
  /// shut: the bloc would drop the event, and the page wait for an answer that
  /// never comes.
  bool _begin(ImportExportOperation operation, {required bool save}) {
    if (FileDoor.instance.isShut) return false;
    _pending = operation;
    _isSaving = save;
    return true;
  }

  /// The page's `BlocListener<ImportExportBloc, ImportExportState>` callback.
  void onState(BuildContext context, ImportExportState state) {
    final pending = _pending;
    if (pending == null) return;
    final l10n = AppLocalizations.of(context)!;
    final calendar = pending == ImportExportOperation.exportCalendar;
    if (state is ImportExportFailure) {
      if (state.operation != pending) return;
      final what = state.saveFailed
          ? l10n.fileSaveFailed
          : calendar
          ? l10n.eventsExportError
          : l10n.reportExportError;
      CustomSnackbar.showError(
        context,
        MacLayout.active ? what : '$what: ${state.message}',
      );
    } else if (state is ImportExportExportSuccess) {
      if (state.operation != pending) return;
      if (_isSaving || !MacLayout.active) {
        CustomSnackbar.showSuccess(
          context,
          calendar
              ? l10n.eventsExported(state.result.eventsExported)
              : l10n.reportExported,
        );
      }
    } else if (state is ImportExportCalledOff) {
      if (state.operation != pending) return;
    } else {
      return;
    }
    _pending = null;
    context.read<ImportExportBloc>().add(const ImportExportReset());
  }
}
