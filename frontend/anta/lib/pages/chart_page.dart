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
import '../constants/shell_metrics.dart';
import '../controllers/chart_actions.dart';
import '../controllers/chart_setup_flow.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/chart_data.dart';
import '../models/chart_note_readings.dart';
import '../models/chart_series_data.dart';
import '../models/saved_chart.dart';
import '../services/app_navigator.dart';
import '../services/chart_data_service.dart';
import '../services/chart_service.dart';
import '../services/chart_view_memory.dart';
import '../services/settings_service.dart';
import '../services/shell_controller.dart';
import '../utils/calendar_check_pattern.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/automation_id.dart';
import '../widgets/chart_timeframe_sheet.dart';
import '../widgets/chart_toolbar.dart';
import '../widgets/charts/chart_words.dart';
import '../widgets/charts/series_plot.dart';
import '../widgets/charts/series_plot_geometry.dart';
import '../widgets/charts/series_plot_words.dart';
import '../widgets/charts/series_readout.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/own_routes.dart';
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

/// The rows of the bar's ⋮: the phone's has Delete alone.
enum _ChartAction { rename, up, down, delete }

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
      _openNote = null,
      _calendarAppearance = _readCalendarAppearance,
      _chartData = ChartDataService.getInstance,
      _viewMemory = ChartViewMemory.getInstance;

  /// Hands the page its two blocs, the setup's flow, the note opener and
  /// the calendar's look, so a suite drives it with fakes. Blocs handed in
  /// are the suite's to close; without one the page builds its own, as in the
  /// app, and [chartBloc]'s over [chartData] and [viewMemory].
  @visibleForTesting
  const ChartPage.forTesting({
    super.key,
    required this.chart,
    Bloc<ChartEvent, ChartState>? chartBloc,
    ChartsBloc? chartsBloc,
    ChartSetupFlow? flow,
    ChartNoteOpener? openNote,
    Future<CalendarAppearance> Function() calendarAppearance =
        _defaultCalendarAppearance,
    FutureOr<ChartDataService> Function() chartData =
        ChartDataService.getInstance,
    FutureOr<ChartViewMemory?> Function()? viewMemory,
  }) : _chartBloc = chartBloc,
       _chartsBloc = chartsBloc,
       _flow = flow,
       _openNote = openNote,
       _calendarAppearance = calendarAppearance,
       _chartData = chartData,
       _viewMemory = viewMemory;

  /// The chart as it was when the page was asked for; the store's copy
  /// replaces it as soon as the list lands.
  final SavedChart chart;

  final Bloc<ChartEvent, ChartState>? _chartBloc;
  final ChartsBloc? _chartsBloc;
  final ChartSetupFlow? _flow;
  final ChartNoteOpener? _openNote;

  /// The calendar's look: the day a week starts on and the day picker's
  /// look, for the Timeframe sheet.
  final Future<CalendarAppearance> Function() _calendarAppearance;

  /// The reader and this phone's kept views, for the bloc the page builds
  /// itself: a chart reopens on the view last shown on it (DI), from the
  /// Charts list, a note's Chart action and a launch restore alike.
  final FutureOr<ChartDataService> Function() _chartData;
  final FutureOr<ChartViewMemory?> Function()? _viewMemory;

  static Future<CalendarAppearance> _readCalendarAppearance() async =>
      (await SettingsService.getInstance()).getCalendarAppearance();

  static Future<CalendarAppearance> _defaultCalendarAppearance() async =>
      const CalendarAppearance();

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage>
    with WidgetsBindingObserver, RouteAware {
  late final Bloc<ChartEvent, ChartState> _chart;
  late final ChartsBloc _charts;

  /// Whether each bloc was built here, and so is closed here.
  late final bool _ownsChart;
  late final bool _ownsCharts;

  late final ChartSetupFlow _flow = widget._flow ?? ChartSetupFlow();
  late final ChartNoteOpener _openNote =
      widget._openNote ??
      (context, source) => AppNavigator.toNoteById(context, source.noteId);

  /// The read day. Only the readout and the plot's cursor layer listen, so
  /// a finger on the plot rebuilds nothing else.
  final ValueNotifier<int?> _cursor = ValueNotifier<int?>(null);

  /// The route the page sits in, from [RouteSubscription]: in a column of the
  /// Mac's shell the window's, and not the page's own ([_seat]).
  ModalRoute<dynamic>? _route;

  /// The page's seat in a column of the Mac's shell; null on a route.
  ColumnSeat? get _seat => ShellSeat.of(context)?.seat;

  /// The app is in front ([_isInFront]), and no page covers this one; what the
  /// bloc was last told of the two together.
  bool _resumed = true;
  bool _covered = false;
  late bool _toldInFront;

  /// On the Mac: the app went behind another with the chart in view, which the
  /// bloc is told nothing of.
  bool _isBehind = false;

  /// Fires when the day turns, while the chart can be seen ([_awaitDayTurn]).
  Timer? _dayTurn;

  /// Set once the chart was asked to open, on the first route the page
  /// learns: only then is it known whether a page already covers it.
  bool _opened = false;

  /// Set once the page has asked to leave: a delete taken here and the store
  /// relisting without the chart both lead out, and only one may pop.
  bool _left = false;

  /// Asked with `mounted` after each await: in a column of the Mac the page is
  /// mounted for a frame after it has left, and what it opened then would stay
  /// over the window without it.
  bool get _isLeaving => _left && MacLayout.active;

  /// What the shown state draws, computed once per state and language.
  _ChartView? _view;

  /// The calendar's look, read when the page opens and again each time it
  /// is back in front (§16 DT), so a week start moved in Settings reaches
  /// the Timeframe sheet; never after a sheet opens, and a label tapped
  /// before a read lands waits for that one read.
  late Future<CalendarAppearance> _appearance;

  /// The Timeframe sheet is opening or open: a second tap opens nothing.
  bool _sheetOpen = false;

  /// What the page has opened over the window.
  final OwnRoutes _own = OwnRoutes();

  /// The window line's fixed templates, kept per language and year.
  ({AppLocalizations l10n, int year, List<String> labels})? _lineTemplates;

  @override
  void initState() {
    super.initState();
    _appearance = _readAppearance();
    final chartBloc = widget._chartBloc;
    final chartsBloc = widget._chartsBloc;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _resumed = lifecycle == null || _isInFront(lifecycle);
    _ownsChart = chartBloc == null;
    _ownsCharts = chartsBloc == null;
    // Not opened here: a launch restore pushes a note over this page before
    // its first frame, and that is known only once the route is ([_onRoute]).
    _chart =
        chartBloc ??
        ChartBloc(
          chart: widget.chart,
          data: widget._chartData,
          memory: widget._viewMemory,
          inFront: _resumed,
        );
    _toldInFront = _ownsChart ? _resumed : true;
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
    _dayTurn?.cancel();
    if (MacLayout.active) _own.closeAfterFrame();
    if (_ownsChart) unawaited(_chart.close());
    if (_ownsCharts) unawaited(ChartActions.letGo(_charts));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final comesBack = _isBehind && state == AppLifecycleState.resumed;
    _isBehind = _toldInFront && state == AppLifecycleState.inactive;
    _resumed = _isInFront(state);
    _tellInFront(again: comesBack);
  }

  /// A phone shows one app. A window of the Mac stands beside another app's
  /// that is in use, and there a chart keeps itself current for as long as it
  /// can be seen (K9).
  static bool _isInFront(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ||
      (MacLayout.active && state == AppLifecycleState.inactive);

  @override
  void didPushNext() {
    _covered = true;
    _tellInFront();
  }

  @override
  void didPopNext() {
    _covered = false;
    _rememberShown();
    _tellInFront();
  }

  /// Charts opens on this one again, for as long as the app runs (K2).
  void _rememberShown() {
    if (_seat != null && !_covered) ChartViewMemory.showed(widget.chart.id);
  }

  /// Tells the bloc where that has changed, and [again] where the chart is in
  /// front still: it then asks the day and the week's start anew.
  void _tellInFront({bool again = false}) {
    final inFront = _resumed && !_covered;
    _awaitDayTurn(inFront);
    if (inFront == _toldInFront && !(inFront && again)) return;
    if (_chart.isClosed) return;
    _toldInFront = inFront;
    _chart.add(ChartVisibilityChanged(inFront));
    if (inFront) _appearance = _readAppearance(kept: _appearance);
  }

  /// A chart of the Mac can stand in view over midnight with nothing to bring
  /// it back to the front (K9), so it takes its new day by the clock, as the
  /// sidebar does. The phone's moves when it is next in front, never by a timer.
  void _awaitDayTurn(bool inFront) {
    _dayTurn?.cancel();
    _dayTurn = null;
    if (!inFront || !MacLayout.active) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayTurn = Timer(
      tomorrow.difference(now),
      () => _tellInFront(again: true),
    );
  }

  /// The calendar's look; where it cannot be read, the look [kept] from the
  /// read before — the default only for the first read: the sheet still
  /// opens, and one failed return does not undo a good read.
  Future<CalendarAppearance> _readAppearance({
    Future<CalendarAppearance>? kept,
  }) => widget._calendarAppearance().catchError((Object e, StackTrace st) {
    debugPrint('[ChartPage] Calendar look not read: $e\n$st');
    return kept ?? Future.value(const CalendarAppearance());
  });

  /// `didPushNext` reaches only a page already subscribed, and a page built
  /// under a route pushed in the same frame never hears it: whether it is
  /// covered is read from the stack itself, or from its seat in a column. The
  /// chart opens after the bloc knows, so a covered one reads nothing until it
  /// comes to the front.
  void _onRoute(ModalRoute<dynamic> route) {
    _route = route;
    _covered = !(_seat?.isShown ?? AppNavigator.isTopPageRoute(route));
    _rememberShown();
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
  ///
  /// In a column it goes from there alone ([ColumnSeat.leave]), from under
  /// another page too, and the detail is empty where it was the only one.
  /// What it opened goes first there too, and of all that is over the window
  /// that alone ([_own]): a question of another page's stays to be answered.
  void _leave() {
    final route = _route;
    if (_left || !mounted || route == null || !route.isActive) return;
    _left = true;
    if (_seat case final seat?) {
      _own.close();
      seat.leave();
      return;
    }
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
    final saved = await _own.hold(
      context,
      () => _flow.edit(
        context,
        charts: _charts,
        chart:
            (charts is ChartsReady ? _listedIn(charts) : null) ??
            _chart.state.chart,
      ),
    );
    if (saved != null && mounted && !_isLeaving && !_chart.isClosed) {
      _chart.add(ChartRedefined(saved));
    }
  }

  /// A delete the store took leaves at once, and the list relisting without it
  /// then finds the page already leaving.
  Future<void> _delete() async {
    final deleted = await _own.hold(
      context,
      () => ChartActions.delete(
        context,
        charts: _charts,
        chart: _chart.state.chart,
      ),
    );
    if (!mounted || _isLeaving) return;
    if (deleted ?? false) {
      _leave();
    } else if (MacLayout.active) {
      await ChartActions.sayIfRefused(context, Future.value(deleted));
    }
  }

  /// The Mac's ⋮: what the chart's row in the list has beside the phone's
  /// Delete. Its items stay and go dim, for the list may be away.
  Future<void> _openMore(BuildContext anchor) async {
    final l10n = AppLocalizations.of(context)!;
    final id = widget.chart.id;
    int placeIn(List<SavedChart> shown) =>
        shown.indexWhere((chart) => chart.id == id);
    final shown = ChartActions.shownIn(_charts);
    final at = placeIn(shown);
    final action = await _own.hold(
      context,
      () => showFormMenu<_ChartAction>(
        anchor,
        isChoice: false,
        selected: null,
        menuWidth: FormMetrics.menuWidth,
        items: [
          FormMenuItem(
            value: _ChartAction.rename,
            label: l10n.rename,
            icon: Icons.drive_file_rename_outline_rounded,
            identifier: SemanticsIds.chartMoreRename,
            enabled: at >= 0,
          ),
          FormMenuItem(
            value: _ChartAction.up,
            label: l10n.vocabularyMoveUp,
            icon: Icons.arrow_upward_rounded,
            identifier: SemanticsIds.chartMoreUp,
            enabled: at > 0,
          ),
          FormMenuItem(
            value: _ChartAction.down,
            label: l10n.vocabularyMoveDown,
            icon: Icons.arrow_downward_rounded,
            identifier: SemanticsIds.chartMoreDown,
            enabled: at >= 0 && at < shown.length - 1,
          ),
          FormMenuItem(
            value: _ChartAction.delete,
            label: l10n.delete,
            icon: Icons.delete_outline_rounded,
            identifier: SemanticsIds.chartDelete,
            color: Theme.of(context).colorScheme.error,
            dividerBefore: true,
          ),
        ],
      ),
    );
    if (action == null || !mounted || _isLeaving) return;
    // Looked for again: a pull may have moved it under the open menu.
    final now = ChartActions.shownIn(_charts);
    final from = placeIn(now);
    switch (action) {
      case _ChartAction.rename when from >= 0:
        await ChartActions.sayIfRefused(
          context,
          _own.hold(
            context,
            () =>
                ChartActions.rename(context, charts: _charts, chart: now[from]),
          ),
        );
      case _ChartAction.up || _ChartAction.down when from >= 0:
        await ChartActions.sayIfRefused(
          context,
          ChartActions.step(_charts, id, action == _ChartAction.up ? -1 : 1),
        );
      case _ChartAction.delete:
        await _delete();
      case _:
        break;
    }
  }

  /// A view, not a write: the chart keeps the range it opens on, and this
  /// phone keeps the pick as the view the chart reopens on (DI).
  void _pickRange(ChartRange range) {
    _cursor.value = null;
    _chart.add(ChartRangeChanged(range));
  }

  /// A window shown, a view as a preset is (CB): nothing is written to the
  /// chart, and the window is what it reopens on here (DI).
  void _showWindow(ChartSpan span) {
    _cursor.value = null;
    _chart.add(ChartRangeChanged(ChartRange.custom, span: span));
  }

  /// An arrow: the window shown, moved by its own length (CE).
  void _step(int direction) {
    final view = _view;
    final stepped = view?.window.stepped(direction, bucket: view.chart.bucket);
    if (stepped != null) _showWindow(stepped);
  }

  /// The Timeframe sheet on the window shown; Done shows its answer, a
  /// cancel changes nothing.
  Future<void> _openTimeframe(BuildContext anchor) async {
    final initial = _view?.window;
    if (_sheetOpen || initial == null) return;
    _sheetOpen = true;
    final ChartSpan? picked;
    try {
      final appearance = await _appearance;
      if (!mounted || _isLeaving) return;
      picked = await _own.hold(
        context,
        () => ChartTimeframeSheet.show(
          context,
          anchor: anchor.mounted ? anchor : null,
          side: FormPopoverSide.below,
          initial: initial,
          appearance: appearance,
        ),
      );
    } finally {
      _sheetOpen = false;
    }
    if (picked == null || !mounted || _isLeaving || _chart.isClosed) return;
    // Left as it was opened it is no pick, by whatever way: a range that ends
    // today would stand still from then on. The phone's Done is one.
    if (MacLayout.active && picked == initial) return;
    _showWindow(picked);
  }

  /// The window line's templates that do not depend on the window shown
  /// (`timeframe.md` §2): All's words, a cross-year span ending on the 28th
  /// of each month of [today]'s year, and the one-day titles of seven days
  /// that fall on every weekday — so no window it may show is taller.
  List<String> _lineTemplatesOf(AppLocalizations l10n, int today) {
    final year = chartDateOfDay(today).year;
    final kept = _lineTemplates;
    if (kept != null && identical(kept.l10n, l10n) && kept.year == year) {
      return kept.labels;
    }
    const lastDay = ChartMetrics.dayTemplateFirst + DateTime.daysPerWeek - 1;
    final labels = [
      l10n.chartRangeSpokenAll,
      for (var month = DateTime.january; month <= DateTime.december; month++)
        chartWindowLabel(
          l10n,
          ChartSpan(
            firstDay: chartDayOfDate(DateTime.utc(year - 1, month, lastDay)),
            lastDay: chartDayOfDate(DateTime.utc(year, month, lastDay)),
          ),
          today: today,
        ),
      for (var day = ChartMetrics.dayTemplateFirst; day <= lastDay; day++)
        chartWindowLabel(
          l10n,
          ChartSpan(
            firstDay: chartDayOfDate(
              DateTime.utc(year, DateTime.september, day),
            ),
            lastDay: chartDayOfDate(
              DateTime.utc(year, DateTime.september, day),
            ),
          ),
          today: today,
        ),
    ];
    _lineTemplates = (l10n: l10n, year: year, labels: labels);
    return labels;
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
    final view = _view = _ChartView.of(state, l10n);
    // A day read on the chart before is no mark of the new fold, nor of a
    // view the chart moved itself — the one kept here landing, a new Opens
    // on taking over — as a pick clears it: cleared before the readout
    // builds, so no frame names it.
    if (kept != null &&
        (kept.chart.bucket != view.chart.bucket ||
            kept.state.range != state.range ||
            kept.state.span != state.span)) {
      _cursor.value = null;
    }
    return view;
  }

  List<Widget> _actions(AppLocalizations l10n, {required bool isSeated}) => [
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
      child: isSeated
          ? Builder(
              builder: (anchor) => IconButton(
                tooltip: l10n.chartActions,
                iconSize: AppBarMetrics.glyphSize,
                icon: const Icon(Icons.more_vert),
                onPressed: () => unawaited(_openMore(anchor)),
              ),
            )
          : _deleteMenu(l10n),
    ),
  ];

  Widget _deleteMenu(AppLocalizations l10n) => PopupMenuButton<_ChartAction>(
    tooltip: l10n.chartActions,
    icon: const Icon(Icons.more_vert),
    iconSize: AppBarMetrics.glyphSize,
    constraints: BoxConstraints(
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
  );

  /// In a column of the Mac's shell the toolbar has the ranges, which a phone
  /// has in a row of their own under its bar.
  PreferredSizeWidget _bar(
    BuildContext context,
    ChartState state,
    AppLocalizations l10n, {
    required bool isSeated,
  }) {
    final title = chartTitleOf(state.chart, l10n);
    final actions = _actions(l10n, isSeated: isSeated);
    if (!isSeated) {
      return SettingsAppBar(
        title: title,
        identifier: SemanticsIds.chartTitle,
        actions: actions,
      );
    }
    return UnifiedAppBar.main(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      pageTitle: title,
      excludeHeaderSemantics: true,
      labelsBack: ChartToolbar.hasRoomForBackLabel(
        context,
        actionCount: actions.length,
      ),
      title: ChartToolbar(
        title: title,
        range: state.range,
        onRange: _pickRange,
        actionCount: actions.length,
      ),
      actions: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final isSeated = _seat != null;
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
              appBar: _bar(context, state, l10n, isSeated: isSeated),
              body: Semantics(
                container: true,
                identifier: SemanticsIds.chartBody,
                child: _ChartBody(
                  isSeated: isSeated,
                  view: view,
                  cursor: _cursor,
                  lineTemplates: _lineTemplatesOf(l10n, view.today),
                  onRange: _pickRange,
                  onStep: _step,
                  onTimeframe: (anchor) => unawaited(_openTimeframe(anchor)),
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
    required this.isSeated,
    required this.view,
    required this.cursor,
    required this.lineTemplates,
    required this.onRange,
    required this.onStep,
    required this.onTimeframe,
    required this.onEdit,
    required this.onRetry,
    required this.onOpenDay,
  });

  /// Whether the page is in a column of the Mac's shell, whose toolbar has the
  /// ranges.
  final bool isSeated;
  final _ChartView view;
  final ValueNotifier<int?> cursor;
  final List<String> lineTemplates;
  final ValueChanged<ChartRange> onRange;
  final ValueChanged<int> onStep;
  final ValueChanged<BuildContext> onTimeframe;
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
    final inset = isSeated
        ? ShellMetrics.toolbarDetailPadding.start
        : RowMetrics.groupInset;
    return CustomScrollView(
      slivers: [
        if (isSeated)
          SliverToBoxAdapter(
            child: _PeriodGroup(
              view: view,
              templates: lineTemplates,
              onStep: onStep,
              onTimeframe: onTimeframe,
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            sliver: SliverToBoxAdapter(
              child: Wrap(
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
            ),
          ),
          // The page's width, outside the chips' inset: the ◄ glyph lines up
          // with the first chip.
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: ChartMetrics.windowLineInset,
            ),
            sliver: SliverToBoxAdapter(
              child: _WindowLine(
                view: view,
                templates: lineTemplates,
                onStep: onStep,
                onTimeframe: onTimeframe,
              ),
            ),
          ),
        ],
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isSeated) const SizedBox(height: FormMetrics.bodyTop),
                _ChartCard(
                  view: view,
                  cursor: cursor,
                  onStep: onStep,
                  onEdit: onEdit,
                  onRetry: onRetry,
                ),
                if (view.notices.isNotEmpty) ...[
                  SizedBox(height: RowMetrics.groupGap),
                  _ChartNotices(notices: view.notices, onTap: onEdit),
                ] else if (entries.isNotEmpty)
                  SizedBox(height: RowMetrics.groupGap),
              ],
            ),
          ),
        ),
        if (entries.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: inset),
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

/// [_WindowLine] under the Mac's toolbar: one group in the middle of the detail,
/// with its arrows at the chip and not at the page's edges. They stand still
/// too, for the chip's slot is as wide as the widest window it may say.
class _PeriodGroup extends StatelessWidget {
  const _PeriodGroup({
    required this.view,
    required this.templates,
    required this.onStep,
    required this.onTimeframe,
  });

  final _ChartView view;
  final List<String> templates;
  final ValueChanged<int> onStep;
  final ValueChanged<BuildContext> onTimeframe;

  @override
  Widget build(BuildContext context) => Padding(
    padding: ChartMetrics.periodPadding.add(
      EdgeInsets.symmetric(horizontal: ShellMetrics.toolbarDetailPadding.start),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: ChartMetrics.periodGap,
      children: [
        _WindowArrow(view: view, direction: -1, onStep: onStep),
        Flexible(
          child: _WindowChip(
            view: view,
            templates: templates,
            onTimeframe: onTimeframe,
          ),
        ),
        _WindowArrow(view: view, direction: 1, onStep: onStep),
      ],
    ),
  );
}

/// The line under the chips (`timeframe.md` §2, L45–L50): ◄ · the window's
/// days · ►. Its label is the Custom chip: outlined under a preset, selected
/// under a window, and it opens the Timeframe sheet. The line is always as
/// tall as its tallest template, so no step, chip or landing of data moves
/// the card under it.
class _WindowLine extends StatelessWidget {
  const _WindowLine({
    required this.view,
    required this.templates,
    required this.onStep,
    required this.onTimeframe,
  });

  final _ChartView view;
  final List<String> templates;
  final ValueChanged<int> onStep;
  final ValueChanged<BuildContext> onTimeframe;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _WindowArrow(view: view, direction: -1, onStep: onStep),
      Expanded(
        child: Center(
          child: _WindowChip(
            view: view,
            templates: templates,
            onTimeframe: onTimeframe,
          ),
        ),
      ),
      _WindowArrow(view: view, direction: 1, onStep: onStep),
    ],
  );
}

/// ◄ or ►: disabled in place where the chart has nothing further on.
class _WindowArrow extends StatelessWidget {
  const _WindowArrow({
    required this.view,
    required this.direction,
    required this.onStep,
  });

  final _ChartView view;

  /// -1 for the window before, 1 for the one after.
  final int direction;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = view.l10n;
    final isBack = direction < 0;
    return AutomationId(
      identifier: isBack
          ? SemanticsIds.chartWindowPrevious
          : SemanticsIds.chartWindowNext,
      child: IconButton(
        icon: Icon(
          isBack ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
        ),
        iconSize: FormMetrics.periodNavGlyphSize,
        tooltip: isBack ? l10n.chartTimeframePrevious : l10n.chartTimeframeNext,
        onPressed: (isBack ? view.canStepBack : view.canStepForward)
            ? () => onStep(direction)
            : null,
      ),
    );
  }
}

/// The window's days as the Custom chip, in a slot as large as all of
/// [templates].
class _WindowChip extends StatelessWidget {
  const _WindowChip({
    required this.view,
    required this.templates,
    required this.onTimeframe,
  });

  final _ChartView view;
  final List<String> templates;
  final ValueChanged<BuildContext> onTimeframe;

  @override
  Widget build(BuildContext context) {
    final l10n = view.l10n;
    final custom = view.state.range == ChartRange.custom;
    // The scale decides the glyph, never the label (L49).
    final scaled = MediaQuery.textScalerOf(
      context,
    ).scale(FormMetrics.chipFontSize);
    final glyph =
        scaled / FormMetrics.chipFontSize < RowMetrics.compactLeadingTextScale
        ? Icons.date_range_rounded
        : null;
    void open() => onTimeframe(context);
    Widget chipOf(String label, {required bool selected}) => FormChip(
      label: label,
      selected: selected,
      onTap: open,
      glyph: glyph,
    );
    return FormCaptionSlot(
      alignment: Alignment.center,
      candidates: [
        chipOf(view.windowLabel, selected: false),
        for (final template in templates) chipOf(template, selected: false),
      ],
      child: AutomationId(
        identifier: SemanticsIds.chartRangeCustom,
        child: Semantics(
          container: true,
          button: true,
          selected: custom,
          label: l10n.chartTimeframeSpoken(view.windowSpoken),
          onTap: open,
          excludeSemantics: true,
          child: chipOf(view.windowLabel, selected: custom),
        ),
      ),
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
