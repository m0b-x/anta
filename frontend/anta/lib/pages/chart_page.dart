import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../bloc/charts/chart_bloc.dart';
import '../bloc/charts/charts_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../controllers/chart_setup_flow.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_data.dart';
import '../models/chart_note_readings.dart';
import '../models/chart_series_data.dart';
import '../models/saved_chart.dart';
import '../services/app_navigator.dart';
import '../services/chart_data_service.dart';
import '../services/chart_service.dart';
import '../utils/calendar_check_pattern.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/charts/chart_words.dart';
import '../widgets/charts/series_plot.dart';
import '../widgets/charts/series_plot_geometry.dart';
import '../widgets/charts/series_plot_words.dart';
import '../widgets/charts/series_readout.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/route_subscription.dart';
import '../widgets/unified_app_bars.dart';

part 'chart_page/card.dart';
part 'chart_page/values.dart';
part 'chart_page/view.dart';

/// Opens the note a Values row's day came from. The line rides along for
/// the day the editor can open at one (record §9); today the note opens at
/// its top. Answers false when the note is gone.
typedef ChartNoteOpener =
    Future<bool> Function(BuildContext context, ChartValueSource source);

/// The one row of the bar's ⋮.
enum _ChartAction { delete }

/// One chart's page (`docs/note-charts-specs/pages.md` §3): range chips, one
/// card — readout, plot, facts — the notices under it, and Values.
///
/// It owns both its blocs: it opens from the Charts list, from a note's
/// door and from a launch restore with nothing under it, so it never reads
/// one from the context. Its [ChartsBloc] is how it follows the store — a
/// chart deleted or changed anywhere, a sync pull included, takes the page
/// away or redraws it — and its [ChartBloc] reads only while the page is in
/// front, which this page tells it: the app resumed and no route above.
class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.chart})
    : _chartBloc = null,
      _chartsBloc = null,
      _flow = null,
      _openNote = null;

  /// Hands the page its two blocs, the setup's flow and the note opener, so
  /// a suite drives it with fakes. Blocs handed in are the suite's to close.
  @visibleForTesting
  const ChartPage.forTesting({
    super.key,
    required this.chart,
    required Bloc<ChartEvent, ChartState> chartBloc,
    required ChartsBloc chartsBloc,
    ChartSetupFlow? flow,
    ChartNoteOpener? openNote,
  }) : _chartBloc = chartBloc,
       _chartsBloc = chartsBloc,
       _flow = flow,
       _openNote = openNote;

  /// The chart as it was when the page was asked for; the store's copy
  /// replaces it as soon as the list lands.
  final SavedChart chart;

  final Bloc<ChartEvent, ChartState>? _chartBloc;
  final ChartsBloc? _chartsBloc;
  final ChartSetupFlow? _flow;
  final ChartNoteOpener? _openNote;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage>
    with WidgetsBindingObserver, RouteAware {
  late final Bloc<ChartEvent, ChartState> _chart;
  late final ChartsBloc _charts;

  /// Whether the blocs were built here, and so are closed here.
  late final bool _ownsBlocs;

  late final ChartSetupFlow _flow = widget._flow ?? ChartSetupFlow();
  late final ChartNoteOpener _openNote =
      widget._openNote ??
      (context, source) => AppNavigator.toNoteById(context, source.noteId);

  /// The read day. Only the readout and the plot's cursor layer listen, so
  /// a finger on the plot rebuilds nothing else.
  final ValueNotifier<int?> _cursor = ValueNotifier<int?>(null);

  /// The route the page sits in, from [RouteSubscription].
  ModalRoute<dynamic>? _route;

  /// The app is resumed, and no page covers this one; what the bloc was
  /// last told of the two together.
  bool _resumed = true;
  bool _covered = false;
  late bool _toldInFront;

  /// Set once the chart was asked to open, on the first route the page
  /// learns: only then is it known whether a page already covers it.
  bool _opened = false;

  /// Set once the page has asked to leave: a delete taken here and the store
  /// relisting without the chart both lead out, and only one may pop.
  bool _left = false;

  /// What the shown state draws, computed once per state and language.
  _ChartView? _view;

  @override
  void initState() {
    super.initState();
    final chartBloc = widget._chartBloc;
    final chartsBloc = widget._chartsBloc;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _ownsBlocs = chartBloc == null;
    // Not opened here: a launch restore pushes a note over this page before
    // its first frame, and that is known only once the route is ([_onRoute]).
    _chart =
        chartBloc ??
        ChartBloc(
          chart: widget.chart,
          data: ChartDataService.getInstance,
          inFront: _resumed,
        );
    _toldInFront = _ownsBlocs ? _resumed : true;
    _charts =
        chartsBloc ??
        (ChartsBloc(service: ChartService.getInstance())
          ..add(const ChartsOpened()));
    WidgetsBinding.instance.addObserver(this);
    _tellInFront();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cursor.dispose();
    if (_ownsBlocs) {
      unawaited(_chart.close());
      unawaited(_charts.close());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _tellInFront();
  }

  @override
  void didPushNext() {
    _covered = true;
    _tellInFront();
  }

  @override
  void didPopNext() {
    _covered = false;
    _tellInFront();
  }

  void _tellInFront() {
    final inFront = _resumed && !_covered;
    if (inFront == _toldInFront || _chart.isClosed) return;
    _toldInFront = inFront;
    _chart.add(ChartVisibilityChanged(inFront));
  }

  /// `didPushNext` reaches only a page already subscribed, and a page built
  /// under a route pushed in the same frame never hears it: whether it is
  /// covered is read from the stack itself. The chart opens after the bloc
  /// knows, so a covered one reads nothing until it comes to the front.
  void _onRoute(ModalRoute<dynamic> route) {
    _route = route;
    _covered = !AppNavigator.isTopPageRoute(route);
    _tellInFront();
    if (_opened || _chart.isClosed) return;
    _opened = true;
    _chart.add(const ChartOpened());
  }

  /// The store's copy of this chart, or null when it holds none it can read.
  SavedChart? _listedIn(ChartsReady state) {
    SavedChart? listed;
    for (final chart in state.charts) {
      if (chart.id == widget.chart.id && chart.isReadable) listed = chart;
    }
    return listed;
  }

  /// The store's list: a chart it no longer holds readable takes the page
  /// away, and one it holds differently is drawn as it holds it.
  void _followStore(BuildContext context, ChartsState state) {
    if (state is! ChartsReady || _left) return;
    final listed = _listedIn(state);
    if (listed == null) {
      _leave();
    } else if (listed != _chart.state.chart && !_chart.isClosed) {
      _chart.add(ChartRedefined(listed));
    }
  }

  /// Takes this page's route away, once. Whatever this page opened above
  /// itself — the setup, a dialog, the ⋮ menu — goes first: left over the
  /// page beneath, its Save would write a chart the store no longer holds.
  /// Under another page (a note opened from Values) it is removed from
  /// beneath it, and that page stays. The first route is never popped.
  void _leave() {
    final route = _route;
    if (_left || !mounted || route == null || !route.isActive) return;
    _left = true;
    final navigator = Navigator.of(context);
    if (!AppNavigator.isTopPageRoute(route)) {
      navigator.removeRoute(route);
      return;
    }
    if (!route.isCurrent) navigator.popUntil((top) => identical(top, route));
    if (!route.isFirst) navigator.pop();
  }

  Future<void> _edit() async {
    final charts = _charts.state;
    final saved = await _flow.edit(
      context,
      charts: _charts,
      chart:
          (charts is ChartsReady ? _listedIn(charts) : null) ??
          _chart.state.chart,
    );
    if (saved != null && mounted && !_chart.isClosed) {
      _chart.add(ChartRedefined(saved));
    }
  }

  /// Asks first, as the Vocabularies page does; a delete the store took
  /// leaves at once, and the list relisting without it then finds the page
  /// already leaving.
  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context)!;
    final shown = _chart.state.chart;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.chartDeleteTitle,
      content: l10n.chartDeleteBody(chartTitleOf(shown, l10n)),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted || _charts.isClosed) return;
    final done = Completer<bool>();
    _charts.add(ChartsDeleteRequested(shown.id, done: done));
    if (await done.future && mounted) _leave();
  }

  /// A view, not a write: the chart keeps the range it opens on.
  void _pickRange(ChartRange range) {
    _cursor.value = null;
    _chart.add(ChartRangeChanged(range));
  }

  void _retry() => _chart.add(const ChartOpened());

  /// The note the day's value came from: the first series, in the chart's
  /// order, that has a value that day (L22).
  Future<void> _openDay(ChartData data, int day) async {
    for (final result in data.series) {
      final reading = result.reading;
      final at = chartDayLowerBound(reading.data.days, day);
      if (at >= reading.data.days.length || reading.data.days[at] != day) {
        continue;
      }
      // Spawned unawaited from a tap, so nothing above would catch a
      // database error in the lookup.
      bool opened;
      try {
        opened = await _openNote(context, reading.sources[at]);
      } catch (e, st) {
        debugPrint('[ChartPage] Open note error: $e\n$st');
        opened = false;
      }
      if (!opened && mounted) {
        CustomSnackbar.showError(
          context,
          AppLocalizations.of(context)!.chartNoteNotFound,
        );
      }
      return;
    }
  }

  _ChartView _viewOf(ChartState state, AppLocalizations l10n) {
    final kept = _view;
    if (kept != null && identical(kept.l10n, l10n)) {
      if (identical(kept.state, state)) return kept;
      // A refold shows the read it keeps while the notes are read again:
      // Values' index is not sorted a second time for it.
      if (kept._drawsAs(state)) return _view = kept._as(state);
    }
    return _view = _ChartView.of(state, l10n);
  }

  List<Widget> _actions(AppLocalizations l10n) => [
    AutomationId(
      identifier: SemanticsIds.chartEdit,
      child: IconButton(
        tooltip: l10n.chartEdit,
        iconSize: AppBarMetrics.glyphSize,
        icon: const Icon(Icons.edit_outlined),
        onPressed: () => unawaited(_edit()),
      ),
    ),
    AutomationId(
      identifier: SemanticsIds.chartMore,
      child: PopupMenuButton<_ChartAction>(
        tooltip: l10n.chartActions,
        icon: const Icon(Icons.more_vert),
        iconSize: AppBarMetrics.glyphSize,
        constraints: const BoxConstraints(
          minWidth: AppTheme.menuWidth,
          maxWidth: AppTheme.menuMaxWidth,
        ),
        onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
        onSelected: (_) => unawaited(_delete()),
        itemBuilder: (context) => [
          PopupMenuItem<_ChartAction>(
            value: _ChartAction.delete,
            height: AppTheme.menuItemHeight,
            child: FormMenuItemRow(
              identifier: SemanticsIds.chartDelete,
              icon: Icons.delete_outline_rounded,
              label: l10n.delete,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return RouteSubscription(
      observer: this,
      onRoute: _onRoute,
      child: BlocListener<ChartsBloc, ChartsState>(
        bloc: _charts,
        listener: _followStore,
        child: BlocBuilder<Bloc<ChartEvent, ChartState>, ChartState>(
          bloc: _chart,
          builder: (context, state) {
            final view = _viewOf(state, l10n);
            return Scaffold(
              backgroundColor: colorScheme.pageGround,
              // The body pads itself by the larger of the keyboard and the
              // system inset, as the check's page does.
              resizeToAvoidBottomInset: false,
              appBar: SettingsAppBar(
                title: chartTitleOf(state.chart, l10n),
                identifier: SemanticsIds.chartTitle,
                actions: _actions(l10n),
              ),
              body: Semantics(
                container: true,
                identifier: SemanticsIds.chartBody,
                child: _ChartBody(
                  view: view,
                  cursor: _cursor,
                  onRange: _pickRange,
                  onEdit: () => unawaited(_edit()),
                  onRetry: _retry,
                  onOpenDay: (day) {
                    if (view.data case final data?) {
                      unawaited(_openDay(data, day));
                    }
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The page's one scroll view: the chips, the card and the notices as
/// boxes, and Values as a lazy list over the view's flat index.
class _ChartBody extends StatelessWidget {
  const _ChartBody({
    required this.view,
    required this.cursor,
    required this.onRange,
    required this.onEdit,
    required this.onRetry,
    required this.onOpenDay,
  });

  final _ChartView view;
  final ValueNotifier<int?> cursor;
  final ValueChanged<ChartRange> onRange;
  final VoidCallback onEdit;
  final VoidCallback onRetry;
  final ValueChanged<int> onOpenDay;

  static const Map<ChartRange, String> _chipIds = {
    ChartRange.m1: SemanticsIds.chartRange1M,
    ChartRange.m3: SemanticsIds.chartRange3M,
    ChartRange.m6: SemanticsIds.chartRange6M,
    ChartRange.y1: SemanticsIds.chartRange1Y,
    ChartRange.all: SemanticsIds.chartRangeAll,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = view.l10n;
    final bottom =
        FormMetrics.bodyBottom +
        math.max(
          MediaQuery.viewInsetsOf(context).bottom,
          MediaQuery.viewPaddingOf(context).bottom,
        );
    final entries = view.values;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: RowMetrics.groupInset,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: FormMetrics.chipSpacing,
                  children: [
                    for (final range in ChartRange.presets)
                      _RangeChip(
                        label: chartRangeShort(l10n, range),
                        spoken: chartRangeSpoken(l10n, range),
                        identifier: _chipIds[range]!,
                        selected: view.state.range == range,
                        onTap: () => onRange(range),
                      ),
                  ],
                ),
                const SizedBox(height: FormMetrics.bodyTop),
                _ChartCard(
                  view: view,
                  cursor: cursor,
                  onEdit: onEdit,
                  onRetry: onRetry,
                ),
                if (view.notices.isNotEmpty) ...[
                  const SizedBox(height: RowMetrics.groupGap),
                  _ChartNotices(notices: view.notices, onTap: onEdit),
                ] else if (entries.isNotEmpty)
                  const SizedBox(height: RowMetrics.groupGap),
              ],
            ),
          ),
        ),
        if (entries.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            sliver: SliverSemantics(
              container: true,
              identifier: SemanticsIds.chartValues,
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) => _ValuesItem(
                  view: view,
                  entry: entries[index],
                  onOpenDay: onOpenDay,
                ),
              ),
            ),
          ),
        SliverPadding(padding: EdgeInsets.only(bottom: bottom)),
      ],
    );
  }
}

/// A range chip that speaks its range in words ("3 months") where it shows
/// the short form ("3M"); a button with its selection, as [FormChip] is.
class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.spoken,
    required this.identifier,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String spoken;
  final String identifier;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AutomationId(
    identifier: identifier,
    child: Semantics(
      container: true,
      button: true,
      selected: selected,
      label: spoken,
      onTap: onTap,
      excludeSemantics: true,
      child: FormChip(
        label: label,
        selected: selected,
        onTap: onTap,
        minWidth: ChartMetrics.rangeChipMinWidth,
      ),
    ),
  );
}
