import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bloc/charts/charts_bloc.dart';
import '../constants/saved_list_name.dart';
import '../core/mac_layout.dart';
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
    // Written back unedited, it would win over one a pull has brought since.
    if (name == null || name.trim() == chart.name || !context.mounted) {
      return true;
    }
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
  /// The chart is the one that was [lifted], where one was. A list that came
  /// while it was in the hand can have another one in its slot, which nobody
  /// touched: the lifted one then goes behind the row it was dropped behind.
  ///
  /// A chart made by a newer version stays where it is (§4.2: it can only be
  /// deleted): the list gives every row its own move actions for a screen
  /// reader, whatever the row offers, and they land here.
  static Future<bool> move(
    ChartsBloc charts,
    int from,
    int to, {
    String? lifted,
  }) async {
    final shown = shownIn(charts);
    if (lifted == null || shown.elementAtOrNull(from)?.id == lifted) {
      return _reorder(charts, from, to, isStep: false);
    }
    final at = shown.indexWhere((chart) => chart.id == lifted);
    if (at < 0) return false;
    final above = [
      for (final (index, chart) in shown.indexed)
        if (index != from) chart.id,
    ].take(to).where((id) => id != lifted).lastOrNull;
    final others = [
      for (final chart in shown)
        if (chart.id != lifted) chart.id,
    ];
    // Under none of them it goes first.
    final behind = above == null ? 0 : others.indexOf(above) + 1;
    return _reorder(charts, at, behind, isStep: false);
  }

  /// Moves the chart under [id] one slot up ([delta] -1) or down (+1), where
  /// there is one: [move] without a drag.
  static Future<bool> step(ChartsBloc charts, String id, int delta) async {
    final shown = shownIn(charts);
    final from = shown.indexWhere((chart) => chart.id == id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= shown.length) return true;
    return _reorder(charts, from, to, isStep: true);
  }

  static Future<bool> _reorder(
    ChartsBloc charts,
    int from,
    int to, {
    required bool isStep,
  }) async {
    final shown = shownIn(charts);
    if (from == to || from >= shown.length || !shown[from].isReadable) {
      return true;
    }
    final done = Completer<bool>();
    charts.add(
      ChartsReorderRequested(
        from,
        to,
        id: shown[from].id,
        isStep: isStep,
        done: done,
      ),
    );
    return waitedForByQuit(done.future);
  }

  /// Closes the list of a page that goes. On the Mac a write it sent is made
  /// first, one that waits behind another too: a click on another chart takes
  /// the page away at once.
  static Future<void> letGo(ChartsBloc charts) =>
      MacLayout.active ? charts.closeOnceAnswered() : charts.close();

  /// The list as [charts] shows it, empty while it has none.
  static List<SavedChart> shownIn(ChartsBloc charts) => switch (charts.state) {
    ChartsReady(:final charts) => charts,
    _ => const [],
  };

  /// A write the store did not take is said once; the list already shows what
  /// the store holds. On the Mac, where a write is made also when its page has
  /// gone ([letGo]), it is then said where the page was.
  static Future<void> sayIfRefused(
    BuildContext context,
    Future<bool?> answer,
  ) async {
    final message = AppLocalizations.of(context)!.chartSaveFailed;
    final host = MacLayout.active ? CustomSnackbar.hostOf(context) : null;
    if (await answer != false) return;
    if (context.mounted) {
      CustomSnackbar.showError(context, message);
    } else {
      host?.showError(message);
    }
  }
}
