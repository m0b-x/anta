import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bloc/charts/charts_bloc.dart';
import '../constants/saved_list_name.dart';
import '../l10n/app_localizations.dart';
import '../models/saved_chart.dart';
import '../utils/custom_snackbar.dart';
import '../utils/waited_write.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/charts/chart_words.dart';

/// What the Charts list does to one of its rows and, on the Mac, an open chart
/// to itself: one question and one write for both, through the [ChartsBloc] the
/// caller names.
///
/// Each write is one a quit of the Mac app waits for.
abstract final class ChartActions {
  /// Asks for a new name; false where the store did not take it.
  static Future<bool> rename(
    BuildContext context, {
    required ChartsBloc charts,
    required SavedChart chart,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await AppDialogs.textInput(
      context,
      title: l10n.rename,
      initialValue: chart.name,
      maxLength: kSavedListNameMaxLength,
      selectAll: true,
      allowEmpty: false,
    );
    if (name == null || !context.mounted) return true;
    final done = Completer<bool>();
    charts.add(ChartsRenameRequested(chart.id, name.trim(), done: done));
    return waitedForByQuit(done.future);
  }

  /// Asks first, as the Vocabularies page does. Null where nothing was asked of
  /// the store, and false where it did not take it.
  static Future<bool?> delete(
    BuildContext context, {
    required ChartsBloc charts,
    required SavedChart chart,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.chartDeleteTitle,
      content: l10n.chartDeleteBody(chartTitleOf(chart, l10n)),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !context.mounted || charts.isClosed) return null;
    final done = Completer<bool>();
    charts.add(ChartsDeleteRequested(chart.id, done: done));
    return waitedForByQuit(done.future);
  }

  /// Moves the chart at [from] of the shown list to [to], which counts with the
  /// moved row taken out, as `onReorderItem` reports it; the bloc shows the new
  /// order before the store writes it. False where the store did not take it.
  ///
  /// A chart made by a newer version stays where it is (§4.2: it can only be
  /// deleted): the list gives every row its own move actions for a screen
  /// reader, whatever the row offers, and they land here.
  static Future<bool> move(ChartsBloc charts, int from, int to) async {
    final shown = shownIn(charts);
    if (from == to ||
        from < 0 ||
        from >= shown.length ||
        to < 0 ||
        to >= shown.length ||
        !shown[from].isReadable) {
      return true;
    }
    final done = Completer<bool>();
    charts.add(
      ChartsReorderRequested(from, to, id: shown[from].id, done: done),
    );
    return waitedForByQuit(done.future);
  }

  /// The list as [charts] shows it, empty while it has none.
  static List<SavedChart> shownIn(ChartsBloc charts) => switch (charts.state) {
    ChartsReady(:final charts) => charts,
    _ => const [],
  };

  /// A write the store did not take is said once; the list already shows what
  /// the store holds.
  static Future<void> sayIfRefused(
    BuildContext context,
    Future<bool?> answer,
  ) async {
    if (await answer != false || !context.mounted) return;
    CustomSnackbar.showError(
      context,
      AppLocalizations.of(context)!.chartSaveFailed,
    );
  }
}
