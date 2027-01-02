import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../l10n/app_localizations.dart';
import '../services/alert_removal_notice.dart';
import '../utils/custom_snackbar.dart';

/// "Event removed" with its Undo, for the two pages that offer one: the
/// calendar after an alarm was stopped, the Alerts page after *Cancel alarm*.
///
/// The bar outlives the page it was raised on, and so does its Undo with what
/// is said of one that failed: all it needs is taken here, not at the press.
void showEventRemoved(BuildContext context, RemovedEventNotice notice) {
  final l10n = AppLocalizations.of(context)!;
  final bloc = context.read<CalendarBloc>();
  final host = CustomSnackbar.hostOf(context);
  CustomSnackbar.showWithAction(
    context,
    message: l10n.eventAlertEventRemoved,
    actionLabel: l10n.undo,
    onAction: () async {
      final restored = Completer<bool>();
      bloc.add(RestoreRemovedEvent(notice: notice, restored: restored));
      if (!await restored.future) host.showError(l10n.categoryChangeFailed);
    },
  );
}
