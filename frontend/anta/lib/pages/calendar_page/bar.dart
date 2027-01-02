part of '../calendar_page.dart';

/// What the page's bar holds, the phone's and the Mac's, and the commands the
/// Mac's menu bar has for the page: each of them, and each button, calls the
/// page's one handler for what it does.
mixin _CalendarBar on _CalendarArrangement {
  /// The phone's title, a menu.
  Widget _viewMenu() => BlocBuilder<CalendarBloc, CalendarPageState>(
    buildWhen: (previous, current) =>
        _isLoaded(previous) != _isLoaded(current) ||
        _formatOf(previous) != _formatOf(current),
    builder: (context, state) {
      return CalendarViewMenu(
        page: CalendarViewPage.calendar,
        onPageSelected: (page) => switch (page) {
          CalendarViewPage.report => AppNavigator.switchToCalendarReport(
            context,
          ),
          CalendarViewPage.checks => AppNavigator.switchToCalendarChecks(
            context,
          ),
          _ => AppNavigator.switchToCalendarOverview(context),
        },
        links: () => CalendarLinks.links,
        onLinkedViews: () => AppNavigator.toCalendarLinkedViews(context),
        format: _formatOf(state),
        onFormatSelected: !_isLoaded(state) ? null : _changeFormat,
      );
    },
  );

  /// The Mac's one toolbar, over the grid and the day column.
  Widget _toolbar(AppLocalizations l10n) =>
      BlocBuilder<CalendarBloc, CalendarPageState>(
        buildWhen: (previous, current) =>
            _isLoaded(previous) != _isLoaded(current) ||
            _formatOf(previous) != _formatOf(current) ||
            _selectedDayOf(previous) != _selectedDayOf(current) ||
            _focusedDayOf(previous) != _focusedDayOf(current),
        builder: (context, state) => CalendarToolbar(
          format: _formatOf(state),
          onFormatSelected: !_isLoaded(state) ? null : _changeFormat,
          // Inert until the calendar services have resolved, as the phone's
          // floating button is.
          selectedDay: _selectedDayOf(state),
          isDayShown: state is! CalendarPageLoaded || _showsSelectedDay(state),
          appearance: _appearance,
          onAdd: (day) => _addEvent(context, day),
          onAddMenu: (day, at) => unawaited(_showAddMenu(context, day, at)),
          savedFilters: _savedFiltersButton(l10n),
          filter: _filterButton(l10n),
          more: _moreButton,
          dayColumnToggle: SidebarToggleButton(
            identifier: SemanticsIds.calendarDayColumnToggle,
            tooltip: DayColumnHidden.instance.value
                ? l10n.menuShowDayColumn
                : l10n.menuHideDayColumn,
            isTrailing: true,
            toggled: !DayColumnHidden.instance.value,
            onPressed: _toggleDayColumn,
          ),
        ),
      );

  Widget _savedFiltersButton(AppLocalizations l10n) =>
      BlocBuilder<CalendarBloc, CalendarPageState>(
        buildWhen: (previous, current) =>
            _isLoaded(previous) != _isLoaded(current),
        builder: (context, state) {
          return AutomationId(
            identifier: SemanticsIds.calendarSavedFiltersOpen,
            child: IconButton(
              tooltip: l10n.filterPresetsTitle,
              iconSize: AppBarMetrics.glyphSize,
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: !_isLoaded(state)
                  ? null
                  : () => _openCurrentPresets(this.context, anchor: context),
            ),
          );
        },
      );

  Widget _filterButton(AppLocalizations l10n) =>
      BlocBuilder<CalendarBloc, CalendarPageState>(
        buildWhen: (previous, current) =>
            _isLoaded(previous) != _isLoaded(current) ||
            _activeFilterCount(previous) != _activeFilterCount(current),
        builder: (context, state) {
          final active = _activeFilterCount(state);
          return AutomationId(
            identifier: SemanticsIds.calendarFilterOpen,
            child: IconButton(
              tooltip: l10n.filterCalendar,
              isSelected: active > 0,
              iconSize: AppBarMetrics.glyphSize,
              // The badge rides the glyph, inside the button's 48 dp
              // box: around the button Material puts a labelled badge
              // 4 dp above its child, which a 48 dp bar's toolbar clip
              // cuts off (the overview's Filter button is built alike).
              // Its count stays out of the button's merged node: a
              // label there would replace the tooltip as what Android
              // 9+ announces, and the button would be read as a bare
              // number (a spoken count needs words of its own).
              icon: ExcludeSemantics(
                child: Badge.count(
                  count: active,
                  isLabelVisible: active > 0,
                  offset: MacLayout.active
                      ? ShellMetrics.toolbarBadgeOffset
                      : null,
                  child: Icon(
                    active > 0
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                  ),
                ),
              ),
              onPressed: !_isLoaded(state)
                  ? null
                  : () => _openCurrentFilters(this.context, anchor: context),
            ),
          );
        },
      );

  Widget _moreButton({bool withSavedFilters = false}) =>
      BlocBuilder<CalendarBloc, CalendarPageState>(
        buildWhen: (previous, current) =>
            withSavedFilters && _isLoaded(previous) != _isLoaded(current) ||
            _hasEvents(previous) != _hasEvents(current),
        builder: (context, state) {
          return CalendarOverflowMenu(
            offersSavedFilters: withSavedFilters,
            onSavedFilters: !_isLoaded(state)
                ? null
                : () => _openCurrentPresets(context),
            onAlerts: () => AppNavigator.toAlertsFromCalendar(context),
            onCategories: () => AppNavigator.toCalendarCategories(context),
            onExport: !_hasEvents(state) ? null : () => _exportEvents(context),
            onGuide: () => AppNavigator.toCalendarGuide(context),
            onSettings: () => _openSettings(context),
          );
        },
      );

  /// What the page answers the menu bar with while it is shown.
  Map<AppCommandId, AppCommandBinding> _commands() {
    final bloc = context.read<CalendarBloc>();
    bool isLoaded() => _isLoaded(bloc.state);
    AppCommandBinding show(CalendarFormat format) => AppCommandBinding(
      invoke: () => _changeFormat(format),
      isEnabled: isLoaded,
      isChecked: () => isLoaded() && _formatOf(bloc.state) == format,
    );
    AppCommandBinding go(VoidCallback invoke) =>
        AppCommandBinding(invoke: invoke, isEnabled: isLoaded);
    void withSelectedDay(void Function(DateTime day) act) {
      if (_selectedDayOf(bloc.state) case final day?) act(day);
    }

    return {
      AppCommandId.newEvent: go(
        () => withSelectedDay((day) => _addEvent(context, day)),
      ),
      AppCommandId.newEventFromTemplate: AppCommandBinding.submenu(
        isEnabled: isLoaded,
        children: () => [
          for (final template in CalendarTemplates.all)
            (
              label: template.name,
              invoke: () => withSelectedDay(
                (day) => _addFromTemplate(
                  context,
                  template,
                  EventAgenda.dateOnly(day),
                ),
              ),
            ),
        ],
      ),
      AppCommandId.exportEvents: AppCommandBinding(
        invoke: () => _exportEvents(context),
        isEnabled: () => _hasEvents(bloc.state),
      ),
      AppCommandId.showMonth: show(CalendarFormat.month),
      AppCommandId.showTwoWeeks: show(CalendarFormat.twoWeeks),
      AppCommandId.showWeek: show(CalendarFormat.week),
      // The menu's item then reads Show Day Column.
      AppCommandId.hideDayColumn: AppCommandBinding(
        invoke: _toggleDayColumn,
        isChecked: () => DayColumnHidden.instance.value,
      ),
      AppCommandId.goToToday: go(_goToToday),
      AppCommandId.goToPrevious: go(() => _turnPage(-1)),
      AppCommandId.goToNext: go(() => _turnPage(1)),
      AppCommandId.goToDate: go(() => unawaited(_openMonthYearPicker(context))),
    };
  }
}

/// Narrow projections of the bloc state, one per app-bar/FAB `buildWhen`.
///
/// Each of those builders renders a single control that depends on a bit or
/// two of the state; without a `buildWhen` they all rebuilt on every
/// emission, including the occurrence and presence ticks that only concern
/// the day panel.
bool _isLoaded(CalendarPageState state) => state is CalendarPageLoaded;

/// How many filters are narrowing the grid — the app-bar badge's count, and
/// the signal its `buildWhen` watches. Zero means the icon shows unfilled
/// and no chip row is mounted.
int _activeFilterCount(CalendarPageState state) =>
    state is CalendarPageLoaded ? state.filters.activeCount : 0;

bool _hasEvents(CalendarPageState state) =>
    state is CalendarPageLoaded && state.allEvents.isNotEmpty;

DateTime? _selectedDayOf(CalendarPageState state) =>
    state is CalendarPageLoaded ? state.selectedDay : null;

DateTime? _focusedDayOf(CalendarPageState state) =>
    state is CalendarPageLoaded ? state.focusedDay : null;

/// The grid's format as the view menu checks it. Month before the load,
/// which is what the loaded state starts on.
CalendarFormat _formatOf(CalendarPageState state) =>
    state is CalendarPageLoaded ? state.format : CalendarFormat.month;
