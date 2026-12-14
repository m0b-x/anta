import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/charts/charts_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/saved_list_name.dart';
import '../constants/semantics_ids.dart';
import '../controllers/chart_setup_flow.dart';
import '../l10n/app_localizations.dart';
import '../models/saved_chart.dart';
import '../services/app_navigator.dart';
import '../services/chart_service.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/charts/chart_words.dart';
import '../widgets/charts/series_plot.dart';
import '../widgets/content_rows.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/settings_reorder.dart';
import '../widgets/unified_app_bars.dart';

/// Opens a chart's page; the list's row tap and a new chart's arrival.
typedef ChartOpener =
    Future<void> Function(BuildContext context, SavedChart chart);

/// The items of a row's ⋮.
enum _ChartAction { edit, rename, up, down, delete }

/// The Charts list (`docs/note-charts-specs/pages.md` §2): one row per chart,
/// in the order the owner keeps, each opening its chart's page.
///
/// It owns its [ChartsBloc]: the drawer is its one way in and a launch
/// restore may build it with nothing under it. The list reads no note (N), so
/// it lands in a frame.
class ChartsPage extends StatefulWidget {
  const ChartsPage({super.key}) : _bloc = null, _flow = null, _open = null;

  /// Hands the page its bloc, the setup's flow and the chart opener, so a
  /// suite drives it with fakes. A bloc handed in is the suite's to close.
  @visibleForTesting
  const ChartsPage.forTesting({
    super.key,
    required ChartsBloc bloc,
    ChartSetupFlow? flow,
    ChartOpener? openChart,
  }) : _bloc = bloc,
       _flow = flow,
       _open = openChart;

  final ChartsBloc? _bloc;
  final ChartSetupFlow? _flow;
  final ChartOpener? _open;

  @override
  State<ChartsPage> createState() => _ChartsPageState();
}

class _ChartsPageState extends State<ChartsPage> {
  late final ChartsBloc _charts =
      widget._bloc ??
      (ChartsBloc(service: ChartService.getInstance())
        ..add(const ChartsOpened()));
  late final ChartSetupFlow _flow = widget._flow ?? ChartSetupFlow();
  late final ChartOpener _open =
      widget._open ??
      (context, chart) => AppNavigator.toChart(context, chart: chart);

  @override
  void dispose() {
    if (widget._bloc == null) unawaited(_charts.close());
    super.dispose();
  }

  List<SavedChart> get _shown => switch (_charts.state) {
    ChartsReady(:final charts) => charts,
    _ => const [],
  };

  /// The owner made the chart to look at it: its page opens at once.
  Future<void> _create() async {
    final created = await _flow.create(context, charts: _charts);
    if (created == null || !mounted) return;
    await _open(context, created);
  }

  Future<void> _edit(SavedChart chart) =>
      _flow.edit(context, charts: _charts, chart: chart);

  Future<void> _rename(SavedChart chart) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await AppDialogs.textInput(
      context,
      title: l10n.rename,
      initialValue: chart.name,
      maxLength: kSavedListNameMaxLength,
      selectAll: true,
      allowEmpty: false,
    );
    if (name == null || !mounted) return;
    final done = Completer<bool>();
    _charts.add(ChartsRenameRequested(chart.id, name.trim(), done: done));
    await _sayIfRefused(done.future);
  }

  /// Asks first, as the Vocabularies page does.
  Future<void> _delete(SavedChart chart) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.chartDeleteTitle,
      content: l10n.chartDeleteBody(chartTitleOf(chart, l10n)),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final done = Completer<bool>();
    _charts.add(ChartsDeleteRequested(chart.id, done: done));
    await _sayIfRefused(done.future);
  }

  /// [newIndex] counts with the moved row taken out, as `onReorderItem`
  /// reports it; the bloc shows the new order before the store writes it.
  /// A chart made by a newer version stays where it is (§4.2: it can only
  /// be deleted): the list gives every row its own move actions for a
  /// screen reader, whatever the row offers, and they land here.
  Future<void> _reorder(int oldIndex, int newIndex) async {
    final shown = _shown;
    if (oldIndex == newIndex ||
        oldIndex >= shown.length ||
        !shown[oldIndex].isReadable) {
      return;
    }
    final done = Completer<bool>();
    _charts.add(
      ChartsReorderRequested(
        oldIndex,
        newIndex,
        id: shown[oldIndex].id,
        done: done,
      ),
    );
    await _sayIfRefused(done.future);
  }

  /// One slot up ([delta] -1) or down (+1): the menu's and the screen
  /// reader's way to do what the handle does.
  Future<void> _moveBy(int index, int delta) {
    final to = index + delta;
    if (to < 0 || to >= _shown.length) return Future.value();
    return _reorder(index, to);
  }

  /// A write the store did not take is said once; the list already shows
  /// what the store holds.
  Future<void> _sayIfRefused(Future<bool> answer) async {
    if (await answer || !mounted) return;
    CustomSnackbar.showError(
      context,
      AppLocalizations.of(context)!.chartSaveFailed,
    );
  }

  /// The row's second line: the values' names, then the notes it reads. The
  /// dot and the count are held to the last name by no-break spaces, so the
  /// count never starts a line of its own.
  static String _captionFor(SavedChart chart, AppLocalizations l10n) {
    if (!chart.isReadable) return l10n.chartNewerVersion;
    final notes = switch (chart.source) {
      final NotesChartSource source => source.noteIds.length,
    };
    final names = [for (final series in chart.series) chartSeriesName(series)];
    final count = l10n.chartNotes(notes).replaceAll(' ', _noBreak);
    return '${names.join(', ')}'
        '${AppConstants.captionSeparator.replaceAll(' ', _noBreak)}$count';
  }

  static const String _noBreak = '\u00A0';

  /// The row's ⋮. Every item is always listed and disabled in place where it
  /// would do nothing, so the menu never changes shape under the finger; on a
  /// chart made by a newer version only Delete is live (§4.2).
  Future<void> _openMenu(BuildContext anchor, String id) async {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    // By id, not by the index the row was built with: the menu opens on
    // the list as it is now.
    final shown = _shown;
    final index = shown.indexWhere((one) => one.id == id);
    if (index < 0) return;
    final chart = shown[index];
    final readable = chart.isReadable;
    final action = await showFormMenu<_ChartAction>(
      anchor,
      items: [
        FormMenuItem(
          value: _ChartAction.edit,
          label: l10n.edit,
          icon: Icons.edit_rounded,
          identifier: SemanticsIds.chartMenuEdit,
          enabled: readable,
        ),
        FormMenuItem(
          value: _ChartAction.rename,
          label: l10n.rename,
          icon: Icons.drive_file_rename_outline_rounded,
          identifier: SemanticsIds.chartMenuRename,
          enabled: readable,
        ),
        FormMenuItem(
          value: _ChartAction.up,
          label: l10n.vocabularyMoveUp,
          icon: Icons.arrow_upward_rounded,
          identifier: SemanticsIds.chartMenuUp,
          enabled: readable && index > 0,
        ),
        FormMenuItem(
          value: _ChartAction.down,
          label: l10n.vocabularyMoveDown,
          icon: Icons.arrow_downward_rounded,
          identifier: SemanticsIds.chartMenuDown,
          enabled: readable && index < shown.length - 1,
        ),
        FormMenuItem(
          value: _ChartAction.delete,
          label: l10n.delete,
          icon: Icons.delete_outline_rounded,
          identifier: SemanticsIds.chartMenuDelete,
          color: colorScheme.error,
        ),
      ],
      selected: null,
      menuWidth: FormMetrics.menuWidth,
    );
    if (action == null || !mounted) return;
    // The list can be relisted while the menu is open — a pull, a write
    // from a note's door: the row is found again by its id, and a chart
    // that has gone takes its menu's answer with it.
    final now = _shown;
    final at = now.indexWhere((one) => one.id == chart.id);
    if (at < 0) return;
    switch (action) {
      case _ChartAction.edit:
        unawaited(_edit(now[at]));
      case _ChartAction.rename:
        unawaited(_rename(now[at]));
      case _ChartAction.up:
        unawaited(_moveBy(at, -1));
      case _ChartAction.down:
        unawaited(_moveBy(at, 1));
      case _ChartAction.delete:
        unawaited(_delete(now[at]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      // The body pads itself by the larger of the keyboard and the system
      // inset, as a chart's page does.
      resizeToAvoidBottomInset: false,
      appBar: SettingsAppBar(
        title: l10n.charts,
        identifier: SemanticsIds.chartsTitle,
        actions: [
          // Null while loading or failed: the + stays where it lives,
          // disabled in place, as the Checks bar's does.
          BlocSelector<ChartsBloc, ChartsState, bool?>(
            bloc: _charts,
            selector: (state) => state is ChartsReady ? state.full : null,
            builder: (context, full) => AutomationId(
              identifier: SemanticsIds.chartsAdd,
              child: IconButton(
                tooltip: full == true
                    ? l10n.chartNewFull(ChartMetrics.maxCharts)
                    : l10n.chartNew,
                iconSize: AppBarMetrics.glyphSize,
                icon: const Icon(Icons.add_rounded),
                onPressed: full == false ? () => unawaited(_create()) : null,
              ),
            ),
          ),
        ],
      ),
      body: BlocBuilder<ChartsBloc, ChartsState>(
        bloc: _charts,
        builder: (context, state) => switch (state) {
          ChartsLoading() => const SizedBox.shrink(),
          ChartsFailed() => _Failed(
            onRetry: () => _charts.add(const ChartsOpened()),
          ),
          ChartsReady(:final charts) when charts.isEmpty => _Body(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: RowMetrics.groupInset,
                ),
                sliver: SliverList.list(
                  children: [
                    Semantics(
                      identifier: SemanticsIds.chartsEmpty,
                      child: FormCaption(
                        text: l10n.chartsEmpty,
                        padding: FormMetrics.groupCaptionPadding,
                      ),
                    ),
                    const SizedBox(height: RowMetrics.groupGap),
                    FormRowGroup(
                      trailingGap: false,
                      children: [
                        FormActionRow(
                          glyph: Icons.add_rounded,
                          label: l10n.chartNew,
                          identifier: SemanticsIds.chartsEmptyAdd,
                          onTap: () => unawaited(_create()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          ChartsReady(:final charts) => _Body(
            identifier: SemanticsIds.chartsList,
            slivers: [
              SliverReorderableList(
                itemCount: charts.length,
                onReorderItem: (from, to) => unawaited(_reorder(from, to)),
                proxyDecorator: (child, index, animation) =>
                    _liftedRow(charts, child, index, animation),
                itemBuilder: (context, index) => KeyedSubtree(
                  key: ValueKey(charts[index].id),
                  child: _rowAt(charts, index, l10n),
                ),
              ),
            ],
          ),
        },
      ),
    );
  }

  Widget _rowAt(
    List<SavedChart> charts,
    int index,
    AppLocalizations l10n, {
    bool lifted = false,
  }) {
    final chart = charts[index];
    final last = charts.length - 1;
    final readable = chart.isReadable;
    return _ChartRow(
      title: chartTitleOf(chart, l10n),
      caption: _captionFor(chart, l10n),
      id: chart.id,
      readable: readable,
      position: lifted
          ? RowGroupPosition.single
          : _positionIn(index, charts.length),
      dragIndex: index,
      lifted: lifted,
      onTap: readable ? () => unawaited(_open(context, chart)) : null,
      onMoveUp: lifted || !readable || index == 0
          ? null
          : () => unawaited(_moveBy(index, -1)),
      onMoveDown: lifted || !readable || index == last
          ? null
          : () => unawaited(_moveBy(index, 1)),
      onMenu: (anchor) => _openMenu(anchor, chart.id),
    );
  }

  static RowGroupPosition _positionIn(int index, int length) {
    if (length == 1) return RowGroupPosition.single;
    if (index == 0) return RowGroupPosition.first;
    if (index == length - 1) return RowGroupPosition.last;
    return RowGroupPosition.middle;
  }

  /// The lifted row, as the Vocabularies page lifts one: a card of its own,
  /// inset and top-aligned by hand under the shared proxy.
  Widget _liftedRow(
    List<SavedChart> charts,
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    if (index >= charts.length) return child;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RowMetrics.groupInset),
      child: Align(
        alignment: Alignment.topCenter,
        child: reorderDragProxy(
          _rowAt(charts, index, AppLocalizations.of(context)!, lifted: true),
          index,
          animation,
          borderRadius: const BorderRadius.all(
            Radius.circular(RowMetrics.groupRadius),
          ),
        ),
      ),
    );
  }
}

/// The page's scroll: the body's top gap and its bottom clearance around
/// [slivers].
class _Body extends StatelessWidget {
  const _Body({required this.slivers, this.identifier});

  final List<Widget> slivers;
  final String? identifier;

  @override
  Widget build(BuildContext context) {
    final bottom =
        FormMetrics.bodyBottom +
        math.max(
          MediaQuery.viewInsetsOf(context).bottom,
          MediaQuery.viewPaddingOf(context).bottom,
        );
    return Semantics(
      container: identifier != null,
      identifier: identifier,
      child: CustomScrollView(
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.only(top: FormMetrics.bodyTop),
          ),
          ...slivers,
          SliverPadding(padding: EdgeInsets.only(bottom: bottom)),
        ],
      ),
    );
  }
}

/// The store could not be reached: a chart's page's words for it, and a
/// retry, centred where the list would be.
class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(RowMetrics.emptyStatePadding),
              child: SeriesPlotMessage(
                title: l10n.launchOpenFailed,
                action: TextButton(onPressed: onRetry, child: Text(l10n.retry)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One chart on the browser's two-line content row: the handle, the chart's
/// glyph, its name over its caption, and the ⋮ — the Vocabularies row.
class _ChartRow extends StatelessWidget {
  const _ChartRow({
    required this.title,
    required this.caption,
    required this.id,
    required this.readable,
    required this.position,
    required this.dragIndex,
    required this.lifted,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onMenu,
  });

  final String title;
  final String caption;
  final String id;

  /// False for a chart made by a newer version: it can only be deleted
  /// (§4.2), so the row has no tap, no ink and no drag of its own.
  final bool readable;
  final RowGroupPosition position;

  /// Index in the enclosing reorderable list.
  final int dragIndex;

  /// Drawn as the drag proxy's card rather than inside its group.
  final bool lifted;

  final VoidCallback? onTap;

  /// The row's "Move up" / "Move down" semantics actions; null where the row
  /// cannot move that way, which leaves the action off the node.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final void Function(BuildContext anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final reorderLabel = l10n.chartReorder(title);

    // A short tap on the handle, meant as the start of a drag, is taken
    // here and does nothing rather than open the chart; its drag listener is
    // below this and untouched. An unreadable row's handle stays in its
    // slot, disabled, so its text lines up with the others'.
    final handle = GestureDetector(
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: ReorderHandle(
        index: dragIndex,
        enabled: readable,
        label: readable ? reorderLabel : null,
      ),
    );
    Widget glyph = Icon(
      Icons.show_chart_rounded,
      size: RowMetrics.glyphSize,
      color: colorScheme.onSurfaceVariant,
    );
    // Only the glyph dims: the caption says why, and dimmed text would fail
    // contrast.
    if (!readable) {
      glyph = Opacity(opacity: FormMetrics.disabledOpacity, child: glyph);
    }

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: RowMetrics.twoLineMinHeight),
      child: Padding(
        padding: const EdgeInsets.only(left: RowMetrics.reorderHandleLead),
        child: Row(
          children: [
            handle,
            glyph,
            const SizedBox(width: RowMetrics.gap),
            Expanded(
              child: _RowTexts(name: title, caption: caption),
            ),
          ],
        ),
      ),
    );
    Widget body = readable ? InkWell(onTap: onTap, child: content) : content;
    // A long press anywhere on the row lifts it, as the handle does at once.
    if (!lifted && readable) {
      body = ReorderableDelayedDragStartListener(index: dragIndex, child: body);
    }

    // One node with the name, the caption and the handle's name; the ⋮ is a
    // sibling node (the Vocabularies row's reasoning). A screen reader
    // cannot drag: the node carries the reorder as two actions.
    final row = Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            identifier: lifted ? null : SemanticsIds.chartRow(id),
            button: readable,
            excludeSemantics: true,
            label: [title, caption, if (readable) reorderLabel].join('\n'),
            onTap: onTap,
            customSemanticsActions: {
              CustomSemanticsAction(label: l10n.vocabularyMoveUp): ?onMoveUp,
              CustomSemanticsAction(label: l10n.vocabularyMoveDown):
                  ?onMoveDown,
            },
            child: body,
          ),
        ),
        Builder(
          builder: (anchor) => FormTrailingButton(
            icon: Icons.more_vert_rounded,
            tooltip: l10n.chartActions,
            identifier: lifted ? null : SemanticsIds.chartRowMenu(id),
            onPressed: () => onMenu(anchor),
          ),
        ),
      ],
    );

    if (lifted) {
      return Material(
        type: MaterialType.card,
        clipBehavior: Clip.antiAlias,
        color: colorScheme.rowGroup,
        borderRadius: const BorderRadius.all(
          Radius.circular(RowMetrics.groupRadius),
        ),
        child: row,
      );
    }
    return ContentRowShell(
      position: position,
      dividerIndent: RowMetrics.reorderGlyphTextInset,
      child: row,
    );
  }
}

/// A chart's name over its caption; both wrap as far as they need, never
/// cut.
class _RowTexts extends StatelessWidget {
  const _RowTexts({required this.name, required this.caption});

  final String name;
  final String caption;

  /// [AppConstants.captionSeparator] with both its spaces held, as
  /// [_ChartsPageState._captionFor] writes it.
  static final String _heldDot = AppConstants.captionSeparator.replaceAll(
    ' ',
    '\u00A0',
  );

  /// [caption] as drawn in [width]: its held tail ("Thigh · 1 note") when
  /// that fits one line, else free to break after the dot — a run wider
  /// than the row would be cut mid-word (German at 2.0: "Weight · 2
  /// Notizen" is wider than the row).
  String _fitted(BuildContext context, TextStyle style, double width) {
    final tail = caption.substring(caption.lastIndexOf(' ') + 1);
    if (!tail.contains(_heldDot)) return caption;
    final painter = TextPainter(
      text: TextSpan(
        text: tail,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits
        ? caption
        : caption.replaceAll(_heldDot, AppConstants.captionSeparator);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final captionStyle = TextStyle(
      fontSize: RowMetrics.secondLineFontSize,
      height: FormMetrics.captionLineHeight / RowMetrics.secondLineFontSize,
      color: colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: RowMetrics.twoLinePadding.vertical / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: RowMetrics.titleFontSize,
              fontWeight: FontWeight.w400,
              height: FormMetrics.labelLineHeight / RowMetrics.titleFontSize,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: RowMetrics.lineGap),
          LayoutBuilder(
            builder: (context, constraints) => Text(
              _fitted(context, captionStyle, constraints.maxWidth),
              style: captionStyle,
            ),
          ),
        ],
      ),
    );
  }
}
