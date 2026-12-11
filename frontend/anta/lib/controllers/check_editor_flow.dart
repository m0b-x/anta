import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../l10n/app_localizations.dart';
import '../utils/calendar_check_notice_planner.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/calendar_check_editor_sheet.dart';
import 'alert_permission_check.dart';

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
  /// [afterSave] is asked once the store took a check that counts among the
  /// notifying ([CheckNotifyingRule.counts], `sheets.md` §2.1): what the
  /// Report page asks after a digest,
  /// [AlertPermissionCheck.afterSave]. A test hands one that counts.
  CheckEditorFlow({
    Future<bool> Function(BuildContext context) afterSave =
        AlertPermissionCheck.afterSave,
  }) : _afterSave = afterSave;

  final Future<bool> Function(BuildContext context) _afterSave;

  /// Whether an editor this flow asked for is opening or open: a second
  /// press meanwhile — two taps in one frame — opens nothing.
  bool _editing = false;

  /// Opens the check editor on a new check, on the live check with
  /// [editing], or on a new check filled from the live check with [copying]
  /// — read at the press, so one gone or no longer readable meanwhile opens
  /// nothing; a named copy opens under [copyName] — and hands what it
  /// returns to the bloc read at the press, while that is open, even once
  /// [context] has gone. A write the store took says nothing, since the
  /// list shows it; one it refused says so once — where [context] still
  /// stands, else over the page beneath, the Checks page under a check's
  /// page that left (EM). Answers whether the store took a write.
  ///
  /// The list is asked again once the editor has closed, on every path: a
  /// sheet never reaches the page's `didPopNext`, and a pattern its
  /// previews forgave or spent moves no store. After a write the ask comes
  /// once it has answered, behind the relist the store queued, so it finds
  /// the list that relist made: after an edit it emits nothing, and after a
  /// create it emits that list once more without the create's mark — the
  /// bloc keeps the mark for the one list that reveals the row — which
  /// draws nothing differently.
  Future<bool> open(
    BuildContext context, {
    String? editing,
    String? copying,
  }) async {
    assert(editing == null || copying == null, 'an edit or a copy');
    if (_editing) return false;
    // What can say a refusal once [context]'s page has gone — a check's page
    // leaves from under its editor when the check goes — taken now, while
    // the page stands (EM).
    final host = CustomSnackbar.hostOf(context);
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    final calendar = context.read<CalendarBloc>().state;
    if (state is! ChecksShown || calendar is! CalendarPageLoaded) return false;
    final id = editing ?? copying;
    final live = id == null ? null : CalendarChecks.byId(id);
    if (id != null && (live == null || !live.isReadable)) return false;
    final template = copying == null || live == null
        ? null
        : live.name.trim().isEmpty
        ? live
        : live.copyWith(name: copyName(live.name, l10n));
    _editing = true;
    final CalendarCheckEditorResult? result;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      result = await CalendarCheckEditorSheet.show(
        context,
        initial: editing == null ? null : live,
        template: template,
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
    if (bloc.isClosed) return false;
    if (result == null) {
      bloc.askAgain();
      return false;
    }
    // Sent whether or not the caller is still mounted: a check's page can
    // leave from under its own editor (the check gone meanwhile), and the
    // copy the user then saved must not be thrown away unsaid.
    final done = Completer<bool>();
    switch (result) {
      case CalendarCheckEditorSaved(:final check, :final base):
        bloc.add(ChecksSaveRequested(check, base: base, done: done));
      case CalendarCheckEditorDeleted(:final id):
        bloc.add(ChecksDeleteRequested(id, done: done));
    }
    final written = await done.future;
    if (!bloc.isClosed) bloc.askAgain();
    // A paused check arms nothing, and neither does one with nothing it can
    // send (EC), so nothing is asked for either yet. An edit is judged only
    // as the store holds it (EH): paused elsewhere meanwhile, it is paused,
    // and one gone since asks nothing. Judged on the editor's today, as the
    // planner judges it: a check that has ended arms nothing either (EW).
    if (written &&
        context.mounted &&
        result is CalendarCheckEditorSaved &&
        switch (result.base == null
            ? result.check
            : CalendarChecks.byId(result.check.id)) {
          final judged? => CheckNotifyingRule.counts(
            judged,
            today: state.today,
            weekStart: state.appearance.weekStart.weekday,
          ),
          null => false,
        }) {
      unawaited(_afterSave(context));
    }
    if (written) return true;
    // Said once: where the editor was opened while that page stands, else
    // over the page beneath it, through what was taken at the press.
    final message = result is CalendarCheckEditorDeleted
        ? l10n.calendarCheckDeleteFailed
        : l10n.calendarCheckSaveFailed;
    if (context.mounted) {
      CustomSnackbar.showError(context, message);
    } else {
      host.showError(message);
    }
    return false;
  }

  /// [name] with [AppLocalizations.calendarCheckCopyName]'s mark, so a copy
  /// and its check can be told apart on the Checks page; the name is cut,
  /// never the mark, by whole characters so the whole fits
  /// [CheckMetrics.nameMaxLength].
  @visibleForTesting
  static String copyName(String name, AppLocalizations l10n) {
    final whole = l10n.calendarCheckCopyName(name);
    final over = whole.characters.length - CheckMetrics.nameMaxLength;
    if (over <= 0) return whole;
    final base = name.characters;
    final kept = base.take(math.max(0, base.length - over)).toString();
    return l10n.calendarCheckCopyName(kept.trimRight());
  }
}
