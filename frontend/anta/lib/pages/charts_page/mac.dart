part of '../charts_page.dart';

/// The list as the Mac's list column has it: flat rows, the keys of the notes
/// lists, and the row of the chart that stands open beside it filled.
///
/// What a row does is [page]'s, as on the phone; this is how it is drawn and
/// asked for.
class _MacCharts extends StatefulWidget {
  const _MacCharts({required this.page});

  final _ChartsPageState page;

  @override
  State<_MacCharts> createState() => _MacChartsState();
}

class _MacChartsState extends State<_MacCharts> {
  final RingedRows _rings = RingedRows();
  final ScrollController _scroll = ScrollController();
  late final ListKeys _keys = ListKeys(
    rings: _rings,
    scroll: _scroll,
    openId: () => _openId,
    onLoadMore: () {},
    onOpen: _open,
    onMenu: _openMenu,
    onDelete: (id) {
      if (_chartOf(id) case final chart?) unawaited(_page._delete(chart));
    },
  );

  /// The columns the list is one of; null on a route, where no chart stands
  /// beside it.
  late final ShellController? _shell = ShellSeat.of(context)?.seat.controller;

  String? _openId;

  _ChartsPageState get _page => widget.page;

  @override
  void initState() {
    super.initState();
    _openId = _topmost;
    _shell?.addListener(_look);
    if (_page.widget._opensWithChart && _shell != null) {
      _listed = _page._charts.stream.listen((_) => _openBeside());
      // The frame first: a launch puts the chart it remembers over the list in
      // the turn that opens the list.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBeside());
    }
  }

  @override
  void dispose() {
    unawaited(_listed?.cancel());
    _shell?.removeListener(_look);
    _keys.dispose();
    _scroll.dispose();
    _rings.dispose();
    super.dispose();
  }

  /// A note opened from the chart lies over it and does not take its place: the
  /// row stays the open one.
  String? get _topmost {
    for (final entry
        in (_shell?.stackOf(ShellColumn.detail) ?? const []).reversed) {
      if (entry.destination case NavDestination(
        kind: NavDestinationKind.chart,
        :final chartId?,
      )) {
        return chartId;
      }
    }
    return null;
  }

  void _look() {
    final id = _topmost;
    if (id == _openId) return;
    setState(() => _openId = id);
    _keys.followOpen();
  }

  /// Waits for the first list to put a chart beside it, and is null from then
  /// on: a chart that goes later leaves the detail empty.
  StreamSubscription<ChartsState>? _listed;

  /// Opens the chart last shown, or the first that can be read, as a click on
  /// its row does (K2). Once for each time Charts is opened, and never where
  /// something is open already or lies over the window: whatever was picked
  /// while the list was read is what the user wants to see.
  void _openBeside() {
    final listed = _listed;
    if (listed == null || !mounted || _page._charts.state is! ChartsReady) {
      return;
    }
    if (_isLaunching) {
      _askAfterLaunch();
      return;
    }
    _listed = null;
    unawaited(listed.cancel());
    final shell = _shell!;
    if (!shell.isInFront ||
        !ShellSeat.of(context)!.seat.isShown ||
        shell.picked != null ||
        shell.stackOf(ShellColumn.detail).isNotEmpty) {
      return;
    }
    final readable = [
      for (final chart in _page._shown)
        if (chart.isReadable) chart,
    ];
    final last = ChartViewMemory.lastShown;
    final chart =
        readable.where((chart) => chart.id == last).firstOrNull ??
        readable.firstOrNull;
    if (chart != null) _open(chart.id);
  }

  /// Charts can be picked while the launch still reads, and its chart comes once
  /// that has ended. Nothing says when, so it is looked at with each frame.
  void _askAfterLaunch() {
    if (_asksAfterLaunch) return;
    _asksAfterLaunch = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _asksAfterLaunch = false;
        _openBeside();
      })
      ..scheduleFrame();
  }

  bool _asksAfterLaunch = false;

  /// Whether the launch still reads where the app was left: a page that moves
  /// meanwhile calls its replay off.
  static bool get _isLaunching =>
      GetIt.I.isRegistered<NavigationHistoryService>() &&
      !GetIt.I<NavigationHistoryService>().isRecording;

  SavedChart? _chartOf(String? id) =>
      _page._shown.where((chart) => chart.id == id).firstOrNull;

  void _open(String id) {
    final chart = _chartOf(id);
    if (chart != null && chart.isReadable) {
      unawaited(_page._open(_page.context, chart));
    }
  }

  void _openMenu(String id, Offset at) => unawaited(
    _rings.whileMenu(id, () => _page._openMenu(_page.context, id, at: at)),
  );

  /// What the menu bar does to the row that shows the ring of the keys.
  Map<AppCommandId, AppCommandBinding> _answers() => {
    AppCommandId.rename: AppCommandBinding(
      isEnabled: () => _chartOf(_keys.marked)?.isReadable ?? false,
      invoke: () {
        if (_chartOf(_keys.marked) case final chart?) {
          unawaited(_page._rename(chart));
        }
      },
    ),
    AppCommandId.delete: AppCommandBinding(
      isEnabled: () => _keys.marked != null,
      invoke: _keys.delete,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ground = Theme.of(context).colorScheme.rowGroup;
    return BlocBuilder<ChartsBloc, ChartsState>(
      bloc: _page._charts,
      builder: (context, state) => AppCommandScope(
        commands: _answers(),
        child: Scaffold(
          backgroundColor: ground,
          appBar: SettingsAppBar(
            title: l10n.charts,
            subtitle: state is ChartsReady
                ? l10n.chartsCount(state.charts.length)
                : '',
            identifier: SemanticsIds.chartsTitle,
            backgroundColor: ground,
            actions: _page._actions(l10n),
          ),
          body: switch (state) {
            ChartsLoading() => const SizedBox.shrink(),
            ChartsFailed() => ColumnEmptyState(
              icon: Icons.error_outline_rounded,
              text: l10n.launchOpenFailed,
              action: TextButton(
                onPressed: _page._retry,
                child: Text(l10n.retry),
              ),
            ),
            ChartsReady(:final charts) when charts.isEmpty => Semantics(
              identifier: SemanticsIds.chartsEmpty,
              child: ColumnEmptyState(
                icon: Icons.show_chart_rounded,
                text: l10n.chartsEmpty,
              ),
            ),
            ChartsReady(:final charts) => _buildRows(charts, l10n),
          },
        ),
      ),
    );
  }

  Widget _buildRows(List<SavedChart> charts, AppLocalizations l10n) {
    _keys.update([for (final chart in charts) chart.id], hasMore: false);
    return ListColumnBody(
      keys: _keys,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        identifier: SemanticsIds.chartsList,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.only(top: ShellMetrics.listTopPadding),
            ),
            SliverReorderableList(
              itemCount: charts.length,
              onReorderStart: (index) => _page._onLift(charts, index),
              onReorderEnd: _page._onDrop,
              onReorderItem: (from, to) => unawaited(_page._reorder(from, to)),
              proxyDecorator: (child, index, animation) =>
                  index >= charts.length
                  ? child
                  : _lifted(
                      _rowAt(charts, index, l10n, isLifted: true),
                      index,
                      animation,
                    ),
              itemBuilder: (context, index) => KeyedSubtree(
                key: ValueKey(charts[index].id),
                child: _rowAt(charts, index, l10n),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.only(bottom: ShellMetrics.listBottomPadding),
            ),
          ],
        ),
      ),
    );
  }

  /// The row in the hand: on a ground of its own, over the ones it passes.
  static Widget _lifted(Widget row, int index, Animation<double> animation) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ShellMetrics.listInset),
        child: Align(
          alignment: Alignment.topCenter,
          child: reorderDragProxy(
            row,
            index,
            animation,
            borderRadius: BorderRadius.circular(ShellMetrics.listRowRadius),
          ),
        ),
      );

  Widget _rowAt(
    List<SavedChart> charts,
    int index,
    AppLocalizations l10n, {
    bool isLifted = false,
  }) {
    final chart = charts[index];
    final next = charts.elementAtOrNull(index + 1)?.id;
    final isReadable = chart.isReadable;
    return _FlatChartRow(
      flat: FlatRow(
        id: chart.id,
        rings: _rings,
        nextId: next,
        isNextFilled: next != null && next == _openId,
        isCurrent: chart.id == _openId,
        isOff: !isReadable,
      ),
      name: chartTitleOf(chart, l10n),
      caption: _ChartsPageState._captionFor(chart, l10n),
      isReadable: isReadable,
      position: _ChartsPageState._positionIn(index, charts.length),
      index: index,
      isLifted: isLifted,
      onClick: () => _keys.click(chart.id, () => _open(chart.id)),
      onMenu: (at) => _openMenu(chart.id, at),
      onMoveUp: isReadable && index > 0
          ? () => unawaited(_page._moveBy(chart.id, -1))
          : null,
      onMoveDown: isReadable && index < charts.length - 1
          ? () => unawaited(_page._moveBy(chart.id, 1))
          : null,
    );
  }
}

/// One chart of the Mac's list: its name over its values and notes, each on a
/// line of its own, and the handle at the end.
class _FlatChartRow extends StatelessWidget {
  const _FlatChartRow({
    required this.flat,
    required this.name,
    required this.caption,
    required this.isReadable,
    required this.position,
    required this.index,
    required this.isLifted,
    required this.onClick,
    required this.onMenu,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final FlatRow flat;
  final String name;
  final String caption;

  /// False for a chart made by a newer version (§4.2): it is neither opened nor
  /// moved. All of its words go dim (K27), where the phone dims its glyph alone
  /// (`_ChartRow`): this row has none.
  final bool isReadable;
  final RowGroupPosition position;
  final int index;
  final bool isLifted;
  final VoidCallback onClick;
  final ValueChanged<Offset> onMenu;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final isFilled = flat.isCurrent;
    Widget line(String text, TextStyle style) => CutTextTooltip(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    final texts = Semantics(
      label: '$name\n$caption',
      button: isReadable,
      onTap: isReadable ? onClick : null,
      excludeSemantics: true,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.vocabularyMoveUp): ?onMoveUp,
        CustomSemanticsAction(label: l10n.vocabularyMoveDown): ?onMoveDown,
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(
            name,
            TextStyle(
              fontSize: RowMetrics.titleFontSize,
              fontWeight: FontWeight.w500,
              color: isFilled ? colors.onSecondaryContainer : colors.onSurface,
            ),
          ),
          const SizedBox(height: RowMetrics.lineGap),
          line(
            caption,
            TextStyle(
              fontSize: RowMetrics.secondLineFontSize,
              color: isFilled
                  ? colors.onSecondaryContainer
                  : colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    final content = InkWell(
      excludeFromSemantics: true,
      canRequestFocus: false,
      focusColor: Colors.transparent,
      hoverColor: isFilled ? flatRowFilledHover(colors) : null,
      onTap: isReadable ? onClick : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: RowMetrics.twoLineMinHeight),
        child: Padding(
          padding: ShellMetrics.listTwoLinePadding.copyWith(
            right: ShellMetrics.listHandleGap,
          ),
          child: Row(
            children: [
              Expanded(
                child: isLifted
                    ? texts
                    : FlatRowNode(
                        flat: flat,
                        identifier: SemanticsIds.chartRow(flat.id),
                        isSelected: isFilled,
                        child: texts,
                      ),
              ),
              if (isReadable)
                FlatRowHandle(index: index)
              else
                // Where the others have theirs, so that a name is cut at one
                // place in all of them.
                SizedBox(
                  width:
                      ShellMetrics.listHandleGap + FormMetrics.dragHandleSlot,
                ),
            ],
          ),
        ),
      ),
    );
    if (isLifted) {
      return Material(
        color: isFilled ? colors.secondaryContainer : colors.rowGroup,
        borderRadius: BorderRadius.circular(ShellMetrics.listRowRadius),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return ContentRowShell(
      position: position,
      isSelected: isFilled,
      isFlat: true,
      flat: flat,
      dividerIndent: ShellMetrics.listRowInset,
      onSecondaryClick: onMenu,
      child: content,
    );
  }
}
