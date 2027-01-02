part of '../calendar_page.dart';

/// Where the page's three parts stand under its bar — the opt-in filter chips,
/// the grid and the day panel: the phone's one column, and the Mac's two.
mixin _CalendarArrangement on _CalendarKeys {
  /// The phone's: the panel under the grid, with what the grid leaves it.
  Widget _gridOverPanel(AppLocalizations l10n) => Column(
    children: [
      // The grid's height is fixed (rows are sized from the cell metrics, not
      // from what is left over), so the row costs the bottom panel a few
      // pixels and shifts nothing above it.
      if (_appearance.showFilterChips) _filterChips(),
      // AnimatedSize collapses the grid to zero height when the
      // panel is expanded — the grid keeps its own state either way
      // and no manual layout math is involved.
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: _panelExpanded
            ? const SizedBox(width: double.infinity)
            : RepaintBoundary(
                child: KeyboardCoupledSize(
                  progress: _collapseProgress,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _gridCollapsed,
                    builder: (context, keyboardVisible, _) =>
                        _grid(l10n, keyboardVisible: keyboardVisible),
                  ),
                ),
              ),
      ),
      const Divider(height: 1),
      Expanded(
        child: _dayPanel(
          expanded: _panelExpanded,
          onToggleExpanded: () => setState(() {
            _panelExpanded = !_panelExpanded;
            // The panel just changed shape under the button;
            // start it labelled, as a fresh list would.
            _fabExtended.value = true;
          }),
        ),
      ),
    ],
  );

  /// The Mac's: the grid with the height to itself, and the day column beside
  /// it at every width of the window. There is no soft keyboard to make room
  /// for and no panel to slide over the grid.
  ///
  /// Each is a group for Tab, which reads by lines: the column's first controls
  /// stand on the header's, and would come before the grid under it.
  Widget _gridBesideDay(AppLocalizations l10n) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: FocusTraversalGroup(
          child: Column(
            children: [
              if (_appearance.showFilterChips) _filterChips(),
              Expanded(
                child: RepaintBoundary(child: _grid(l10n, fillsHeight: true)),
              ),
            ],
          ),
        ),
      ),
      FocusTraversalGroup(
        child: CalendarDayColumn(
          isHidden: DayColumnHidden.instance.value,
          // It covers no grid, so there is nothing to expand.
          child: _dayPanel(expanded: null, onToggleExpanded: null),
        ),
      ),
    ],
  );

  /// Gated on the filter set: the row is mounted only while the setting is on
  /// and something is being hidden, and neither the grid nor the panel
  /// rebuilds when a chip is removed — that reaches them through the bloc, as
  /// any other filter change does.
  Widget _filterChips() => BlocBuilder<CalendarBloc, CalendarPageState>(
    buildWhen: (previous, current) =>
        previous is! CalendarPageLoaded ||
        current is! CalendarPageLoaded ||
        !identical(previous.filters, current.filters),
    builder: (context, state) {
      if (state is! CalendarPageLoaded) {
        return const SizedBox.shrink();
      }
      return CalendarFilterChips(
        filters: state.filters,
        onChanged: (filters) => _applyFilters(context, filters),
        // Read at press time, like every callback under a
        // narrowed buildWhen.
        onOpenFilters: (chip) => _openCurrentFilters(context, anchor: chip),
      );
    },
  );

  Widget _grid(
    AppLocalizations l10n, {
    bool keyboardVisible = false,
    bool fillsHeight = false,
  }) => BlocBuilder<CalendarBloc, CalendarPageState>(
    buildWhen: (previous, current) =>
        previous is! CalendarPageLoaded ||
        current is! CalendarPageLoaded ||
        !previous.sameGridInputs(current),
    builder: (context, state) {
      if (state is! CalendarPageLoaded) {
        return const SizedBox(width: double.infinity);
      }
      final barsResolver = _resolverFor(l10n, state.filters);
      final tintResolver = _cellTintResolverFor(state.filters);
      final railResolver = _railResolverFor(l10n);
      _syncResolverOutputCache(state, barsResolver, tintResolver, railResolver);
      final table = _CalendarTable(
        state: state,
        format: keyboardVisible ? CalendarFormat.week : state.format,
        formatLocked: keyboardVisible,
        fillsHeight: fillsHeight,
        appearance: _appearance,
        barsResolver: barsResolver,
        tintResolver: tintResolver,
        railResolver: railResolver,
        titlesResolver: _titlesResolver,
        railStyle: _railStyle,
        railBasePosition: _appearance.dayRailBasePosition,
        maxRailMarks: _maxRailMarks,
        barsOutputCache: _barsOutputCache,
        tintOutputCache: _tintOutputCache,
        railOutputCache: _railOutputCache,
        titlesOutputCache: _titlesOutputCache,
        titleCells: _titleCells,
        // The page's own context: a kept cell can outlive this builder's.
        onTitlePressed: (event, day, anchor) =>
            _openTitle(this.context, event, day, anchor),
        onMorePressed: _showDay,
        onDayClicked: fillsHeight ? _clickDay : null,
        onDayMenu: fillsHeight ? _openDayMenu : null,
        onTitleMenu: _openTitleMenu,
        // A mouse has a right click for the finger's long press, and a button
        // held down is a click of a slow hand.
        onDayLongPressed: fillsHeight
            ? _clickDay
            : (day) => _quickAddFromTemplate(context, day),
        onPickDate: _openMonthYearPicker,
        onToday: _goToToday,
        onPagesCreated: fillsHeight ? (pages) => _gridPages = pages : null,
        lineDay: fillsHeight ? _lineDayOf(state) : null,
        gridFocus: _gridFocus,
        linkedDate: _linkedDate,
      );
      if (!fillsHeight) return table;
      return Column(
        children: [
          CalendarMonthHeader(
            month: state.focusedDay,
            net: _monthNetOf(context.read<CalendarBloc>(), state.focusedDay),
            onPickDate: (title) => _openMonthYearPicker(context, anchor: title),
            onPrevious: () => _turnPage(-1),
            onToday: _goToToday,
            onNext: () => _turnPage(1),
          ),
          Expanded(
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _keepPageOverWidth,
              // Round the whole of it, for while a page turns the days take no
              // click; and only after one that a day has taken.
              child: FollowingClickArea(
                isCaught: () => _gridClick?.run == SecondClick.instance.run,
                onClick: _clickAgain,
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  label: l10n.calendar,
                  child: Focus(
                    focusNode: _gridKeys,
                    // The day says it has the keys, not the grid round it.
                    includeSemantics: false,
                    onKeyEvent: _onGridKey,
                    child: table,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _dayPanel({bool? expanded, VoidCallback? onToggleExpanded}) =>
      RepaintBoundary(
        child: BlocBuilder<CalendarBloc, CalendarPageState>(
          // The panel ignores focus/format, so month paging and a
          // format toggle must not rebuild it — that is what used to
          // re-run the agenda scan on every grid page turn.
          buildWhen: (previous, current) =>
              previous is! CalendarPageLoaded ||
              current is! CalendarPageLoaded ||
              !previous.samePanelInputs(current),
          builder: (context, state) {
            if (state is! CalendarPageLoaded) {
              return const SizedBox.shrink();
            }
            return CalendarBottomPanel(
              loaded: state,
              appearance: _appearance,
              partnerLook: _partnerLook,
              expanded: expanded,
              onToggleExpanded: onToggleExpanded,
              onEditEvent: (eventId, day) => _editEvent(context, eventId, day),
              onShowEvent: (event, day) =>
                  _sheets.openDetail(context, event, day),
              onShowEventFrom: !MacLayout.active
                  ? null
                  : (event, day, anchor) => _sheets.openDetail(
                      context,
                      event,
                      day,
                      anchor: anchor,
                    ),
              onEventMenu: !MacLayout.active
                  ? null
                  : (event, day, at) =>
                        _sheets.openMenu(context, event, day, at: at),
              onOpenNote: (event) => _sheets.openLinkedNote(context, event),
              colorPalette: _colorPalette,
              showRecurrenceLabels: _appearance.showRecurrenceLabels,
              missedDisplay: _appearance.missedDisplay,
              onDayPicked: _linkedDate.picked,
              onSuppressHoliday: (day) => _removeHoliday(context, day),
              onToggleMissed: (event, day, missed) =>
                  EventSheetsFlow.setOccurrencePresence(
                    context.read<CalendarBloc>(),
                    event.id,
                    day,
                    missed,
                  ),
            );
          },
        ),
      );

  /// The toolbar's button and the menu bar's command are this one handler.
  void _toggleDayColumn() =>
      DayColumnHidden.instance.value = !DayColumnHidden.instance.value;

  /// The bar's button, the menu's title and the column follow the choice,
  /// which is the window's and not this page's.
  void _handleDayColumn() => setState(() {});
}
