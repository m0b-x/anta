import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../constants/calendar_checks.dart';
import '../l10n/app_localizations.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/calendar_check_editor_sheet.dart';

/// A check's trip through its editor, for both pages that open one: the
/// Checks page (its +, the empty page's action, a row that must be edited
/// first) and a check's page (Edit, Duplicate). One sequence, so the two
/// never drift apart on when the list is asked again or what a refused
/// write says.
///
/// Owned by the page's state and holding no [BuildContext]: [open] takes the
/// caller's, so the editor opens over the page that asked, and what it hands
/// back goes to the `CalendarChecksBloc` above that page — the one writer
/// (`docs/calendar-checks-roadmap.md` CI).
class CheckEditorFlow {
  /// Whether an editor this flow asked for is opening or open: a second
  /// press meanwhile — two taps in one frame — opens nothing.
  bool _editing = false;

  /// Opens the check editor on a new check, on the live check with
  /// [editing], or on a new check filled from the live check with [copying]
  /// — read at the press, so one gone or no longer readable meanwhile opens
  /// nothing — and hands what it returns to the bloc. A write the store
  /// took says nothing, since the list shows it; one it refused says so
  /// once. Answers whether the store took a write.
  ///
  /// The list is asked again once the editor has closed, on every path: a
  /// sheet never reaches the page's `didPopNext`, and a pattern its
  /// previews forgave or spent moves no store. After a write the ask comes
  /// once it has answered, behind the relist the store queued, so it finds
  /// the list that relist made and emits nothing.
  Future<bool> open(
    BuildContext context, {
    String? editing,
    String? copying,
  }) async {
    assert(editing == null || copying == null, 'an edit or a copy');
    if (_editing) return false;
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    final calendar = context.read<CalendarBloc>().state;
    if (state is! ChecksShown || calendar is! CalendarPageLoaded) return false;
    final id = editing ?? copying;
    final live = id == null ? null : CalendarChecks.byId(id);
    if (id != null && (live == null || !live.isReadable)) return false;
    _editing = true;
    final CalendarCheckEditorResult? result;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      result = await CalendarCheckEditorSheet.show(
        context,
        initial: editing == null ? null : live,
        template: copying == null ? null : live,
        input: CalendarChecksBloc.inputOf(
          calendar,
          today: state.today,
          weekStart: state.appearance.weekStart,
        ),
        appearance: state.appearance,
      );
    } finally {
      _editing = false;
    }
    if (result == null || !context.mounted) {
      bloc.askAgain();
      return false;
    }
    final l10n = AppLocalizations.of(context)!;
    final done = Completer<bool>();
    final String refused;
    switch (result) {
      case CalendarCheckEditorSaved(:final check):
        bloc.add(ChecksSaveRequested(check, done: done));
        refused = l10n.calendarCheckSaveFailed;
      case CalendarCheckEditorDeleted(:final id):
        bloc.add(ChecksDeleteRequested(id, done: done));
        refused = l10n.calendarCheckDeleteFailed;
    }
    final written = await done.future;
    bloc.askAgain();
    if (written || !context.mounted) return written;
    CustomSnackbar.showError(context, refused);
    return false;
  }
}
