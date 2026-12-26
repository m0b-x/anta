part of '../calendar_page.dart';

/// What a row of the grid has room for: the markers of a day, what is left
/// under them, and the rail's lane.
typedef _RowFit = ({int maxBars, double bottomPadding, double railHeight});

class _CalendarTable extends StatelessWidget {
  /// Range the grid and the header's date picker both span, so jumping to a
  /// date can never land on a page the calendar refuses to show. Shared with
  /// the event editor's day pickers via [CalendarBounds] — a date the user
  /// can anchor an event on must also be a date they can browse to.
  static final DateTime _firstDay = CalendarBounds.earliest;
  static final DateTime _lastDay = CalendarBounds.latest;

  static final Map<String, DateFormat> _monthYearFormatCache = {};

  final CalendarPageLoaded state;
  final CalendarFormat format;
  final bool formatLocked;

  /// Whether the grid takes the height it is given and its rows share it, as
  /// beside the Mac's day column, where a vertical drag then changes nothing.
  /// Else a row is as high as its markers need and the grid as high as its
  /// rows, over the panel that has the rest.
  final bool fillsHeight;
  final CalendarAppearance appearance;

  /// Built once by [_CalendarViewState] and rebuilt only when its inputs
  /// change — the providers are stateless, and the grid rebuilds far more
  /// often than the localization or the missed-display setting does.
  final DayBarsResolver barsResolver;

  /// Same deal for the cell wash: its providers depend only on the
  /// appearance, which the page already reloads when settings change.
  final CellTintResolver tintResolver;

  /// And for the left-edge rail. [railStyle], [railBasePosition] and
  /// [maxRailMarks] are paint-side
  /// parameters the resolver never sees, so changing either repaints without
  /// dropping [railOutputCache].
  final DayRailResolver railResolver;
  final DayRailStyle railStyle;
  final DayRailBasePosition railBasePosition;
  final int maxRailMarks;

  /// Per-day memo of [barsResolver]/[tintResolver] **output**, owned by
  /// [_CalendarViewState] and kept valid by its
  /// `_syncResolverOutputCache` — this widget only reads and populates it,
  /// never decides when to drop it. Passed down (rather than rebuilt here)
  /// because this widget is reconstructed on every grid build, while the
  /// memo needs to survive across builds whose generation has not changed.
  final Map<DateTime, List<DayBar>> barsOutputCache;
  final Map<DateTime, DayCellTint> tintOutputCache;
  final Map<DateTime, List<DayRailMark>> railOutputCache;

  /// Long-press quick-add. The grid only reports the day; deciding what to do
  /// with it (pick a template, create, undo) belongs to the page, which owns
  /// the sheets and the bloc.
  final ValueChanged<DateTime> onDayLongPressed;

  /// The page's one in-flight sheet slot. Passed down because this widget is
  /// reconstructed on every grid build, so a flag it owned itself would reset
  /// under the very double tap it exists to catch.
  final SheetGuard sheetGuard;

  /// The page's side of the shared date, told of a tapped or picked day and
  /// of Today; the page reports the month or week shown itself.
  final LinkedDateFollower linkedDate;

  const _CalendarTable({
    required this.state,
    required this.format,
    required this.formatLocked,
    this.fillsHeight = false,
    required this.appearance,
    required this.barsResolver,
    required this.tintResolver,
    required this.railResolver,
    required this.railStyle,
    required this.railBasePosition,
    required this.maxRailMarks,
    required this.barsOutputCache,
    required this.tintOutputCache,
    required this.railOutputCache,
    required this.onDayLongPressed,
    required this.sheetGuard,
    required this.linkedDate,
  });

  StartingDayOfWeek get _startingDayOfWeek =>
      startingDayOfWeekFor(appearance.weekStart);

  /// Row height that guarantees the day-number chip zone and the marker
  /// strip never overlap, whatever the marker style and density.
  /// Row height for a grid whose marker strip is [stripHeight] tall.
  ///
  /// Takes the strip rather than computing it, because [build] needs the same
  /// number twice — once for the row and once for the rail's lane — and
  /// `_buildDayCell` runs 42 times per rebuild. Deriving it in both getters
  /// meant recomputing it per cell on the very path that dropping the rail's
  /// `LayoutBuilder` was meant to lighten.
  ///
  /// The formula itself lives on [CalendarDayCell.rowHeightFor], the one
  /// definition `CalendarAppearancePreview` shares — same rule as
  /// [CalendarDayCell.railLaneHeight] below, and for the same reason.
  static double _rowHeightFor(double stripHeight) =>
      CalendarDayCell.rowHeightFor(stripHeight);

  /// The lane the left-edge rail gets, which differs per style — see
  /// [CalendarDayCell.railLaneHeight], the one definition the settings
  /// preview shares. Passing it down also spares the rail a `LayoutBuilder`
  /// per visible cell.
  static double _railHeightFor(
    double rowHeight,
    double stripHeight,
    DayRailStyle railStyle,
  ) => CalendarDayCell.railLaneHeight(
    rowHeight: rowHeight,
    stripHeight: stripHeight,
    railStyle: railStyle,
  );

  /// The rows on the grid's page around [focused], which share the height of a
  /// grid that fills it: a month of six weeks has lower ones than its
  /// neighbour of five.
  int _weekRowsAround(DateTime focused) => switch (format) {
    CalendarFormat.week => 1,
    CalendarFormat.twoWeeks => 2,
    CalendarFormat.month =>
      ((weekdayColumnOf(
                    DateTime.utc(focused.year, focused.month),
                    appearance.weekStart,
                  ) +
                  DateTime.utc(focused.year, focused.month + 1, 0).day) /
              DateTime.daysPerWeek)
          .ceil(),
  };

  /// What a row of [rowHeight] has room for, where it is as high as its
  /// markers need.
  _RowFit _fitOfOwnHeight(double rowHeight, double stripHeight) => (
    maxBars: appearance.maxDayBars,
    bottomPadding: _markersBottomPadding,
    railHeight: _railHeightFor(rowHeight, stripHeight, railStyle),
  );

  /// The same where the rows share the window's height, and one can be lower
  /// than [_rowHeightFor] promises the markers: as many of them as stay clear
  /// of the day's circle, their "+N" being [overflowHeight] high.
  ///
  /// The last of them is never given up, for a day with entries would then
  /// show none: the padding under it is.
  _RowFit _fitOfSharedHeight(double rowHeight, double overflowHeight) {
    final room = rowHeight - CalendarDayCell.chipTop - CalendarDayCell.chipSize;
    double strip(int bars) => CalendarDayBars.drawnHeight(
      bars,
      appearance.markerStyle,
      overflowHeight: overflowHeight,
    );
    var bars = appearance.maxDayBars;
    // Dots stand in one line, and fewer of them would gain no room.
    while (bars > 1 &&
        strip(bars) + _markersBottomPadding > room &&
        strip(bars) > strip(bars - 1)) {
      bars--;
    }
    return (
      maxBars: bars,
      bottomPadding: (room - strip(bars)).clamp(0, _markersBottomPadding),
      railHeight: _railHeightFor(rowHeight, strip(bars), railStyle),
    );
  }

  /// Between a cell's markers and its bottom edge.
  static const double _markersBottomPadding = 4;

  /// Jumps to a date picked from the header title. The picker's wheels
  /// carry a day too, so this both focuses the month and selects the day —
  /// dispatching [SelectCalendarDay] so the panel below moves with it. Opens
  /// on the currently selected day.
  Future<void> _openMonthYearPicker(BuildContext context) =>
      sheetGuard.run<void>(() => _monthYearPickerBody(context));

  Future<void> _monthYearPickerBody(BuildContext context) async {
    final bloc = context.read<CalendarBloc>();
    final picked = await MonthYearPickerSheet.show(
      context,
      initialDate: state.selectedDay,
      firstDate: _firstDay,
      lastDate: _lastDay,
      accent: appearance.accentOr(Theme.of(context).colorScheme.primary),
    );
    if (picked == null) return;
    linkedDate.picked(picked);
    bloc.add(
      SelectCalendarDay(
        day: picked,
        focusedDay: picked,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  void _goToToday(BuildContext context) {
    final today = DateTime.now();
    final normalized = DateTime.utc(today.year, today.month, today.day);
    linkedDate.wentHome();
    // Home is shown as an arrival (D22): the focus move that follows finds
    // today's unit already recorded and reports nothing.
    final bloc = context.read<CalendarBloc>();
    if (bloc.state case CalendarPageLoaded(:final format)) {
      final home = _gridUnitOf(normalized, format, appearance.weekStart);
      linkedDate.shows(home.first, home.last, arrival: true);
    }
    bloc.add(
      SelectCalendarDay(
        day: normalized,
        focusedDay: normalized,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  /// Builds one day cell. [now] and [accent] are resolved once per grid
  /// build and threaded in: a month shows ~42 cells, and re-deriving either
  /// per cell allocated a `Color` and read the clock 42 times a frame.
  /// [cellStyle] rides along for the same reason — it is one `Brightness`
  /// read plus a field pick, but it is the same answer for all 42 cells.
  Widget _buildDayCell(
    DateTime day, {
    required bool isOutside,
    required DateTime now,
    required Color accent,
    required CalendarBloc bloc,
    required double railHeight,
    required CalendarCellStyle cellStyle,
  }) {
    // Both lookups are O(1): the fasting style is memoized inside the engine
    // and the day's events come from the bloc's day cache — the same
    // memoized call `eventLoader` makes for this cell.
    final key = DateTime.utc(day.year, day.month, day.day);
    // The normalized key is needed for the output memo below anyway, so the
    // fasting lookup takes it directly rather than re-deriving it (**5.4**).
    //
    // The filter's fasting layer gates it here as well as in the three
    // resolver factories: the strong display style paints the **day number**,
    // which reaches the cell down this path rather than through a provider, so
    // composing the providers out does not silence it. Skipping the lookup
    // outright rather than discarding its result also spares the probe.
    final fastingNumberColor = state.filters.showFasting
        ? FastingCalendar.cellStyleForUtcDay(key).numberColor
        : null;
    // Resolver output memo (3.3): valid for as long as `_outputGeneration`
    // says it is, so a rebuild the generation is unaffected by (a day tap, a
    // format toggle) serves this from cache instead of re-running
    // `tintResolver.resolve` for all 42 cells.
    final tint = tintOutputCache[key] ??= tintResolver.resolve(
      day,
      bloc.eventsForDay(day),
    );
    // The rail renders inside the cell, but `markerBuilder` runs first and
    // already filled this memo to build the rail's half of the marker node's
    // label, so this is a cache hit. With the rail off neither side runs at
    // all — the resolver's cost is not worth paying for a channel that paints
    // nothing.
    final railMarks = railStyle == DayRailStyle.none
        ? const <DayRailMark>[]
        : railOutputCache[key] ??= railResolver.resolve(
            day,
            bloc.eventsForDay(day),
          );
    return CalendarDayCell(
      day: day,
      isToday: isSameDay(day, now),
      isSelected: isSameDay(day, state.selectedDay),
      isOutside: isOutside,
      isWeekend: CalendarWeekend.isWeekend(day),
      todayStyle: appearance.todayStyle,
      highlightWeekends: appearance.highlightWeekends,
      accent: accent,
      tint: tint,
      cellStyle: cellStyle,
      fastingNumberColor: fastingNumberColor,
      railMarks: railMarks,
      railStyle: railStyle,
      railBasePosition: railBasePosition,
      maxRailMarks: maxRailMarks,
      railHeight: railHeight,
    );
  }

  /// Builds what lies over the cell of [day] in a row that has room for [fit].
  Widget _buildMarkers(
    DateTime day,
    List<CalendarEvent> events, {
    required _RowFit fit,
    required bool isOutside,
    required Color surface,
    required CalendarCellStyle cellStyle,
  }) {
    // Resolver output memo (3.3) — see `_buildDayCell`'s tint lookup
    // for the identical reasoning.
    final key = DateTime.utc(day.year, day.month, day.day);
    final bars = barsOutputCache[key] ??= barsResolver.resolve(day, events);
    final railLabel = railStyle == DayRailStyle.none
        ? null
        : CalendarDayRail.semanticsLabelFor(
            marks: railOutputCache[key] ??= railResolver.resolve(day, events),
            style: railStyle,
            maxMarks: maxRailMarks,
            height: fit.railHeight,
            hasBase:
                (tintOutputCache[key] ??= tintResolver.resolve(
                  day,
                  events,
                )).edge !=
                null,
          );
    if (bars.isEmpty && railLabel == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: fit.bottomPadding),
        child: CalendarDayBars(
          bars: bars,
          maxBars: fit.maxBars,
          style: appearance.markerStyle,
          opacity: isOutside ? CalendarDayCell.outsideAlpha : 1.0,
          railLabel: railLabel,
          // Only a day with a hollow marker needs its ground; the
          // tint lookup is a cache hit, the cell built it first.
          ground: bars.any((bar) => bar.hollow)
              ? CalendarDayBars.groundOn(
                  surface,
                  (tintOutputCache[key] ??= tintResolver.resolve(
                    day,
                    events,
                  )).wash,
                  cellStyle,
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => fillsHeight
      // The rows do not grow with the text, so the text in them stops growing
      // where a bar's does.
      ? MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppBarMetrics.titleMaxTextScale,
          child: LayoutBuilder(
            builder: (context, constraints) => _table(
              context,
              rowsHeight:
                  constraints.maxHeight -
                  ShellMetrics.calendarHeaderHeight -
                  CalendarDaysOfWeek.height,
            ),
          ),
        )
      : _table(context);

  /// The grid, whose rows share [rowsHeight], or are as high as their markers
  /// need without one.
  Widget _table(BuildContext context, {double? rowsHeight}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final calendarBloc = context.read<CalendarBloc>();
    final now = DateTime.now();
    final accent = appearance.accentOr(colorScheme.primary);
    // Once per build, not once per cell: the row and the rail's lane are two
    // views of the same marker-strip height, and `_buildDayCell` runs 42
    // times per rebuild.
    final stripHeight = CalendarDayBars.stripHeight(
      appearance.maxDayBars,
      appearance.markerStyle,
    );
    final rowHeight = rowsHeight == null
        ? _rowHeightFor(stripHeight)
        : rowsHeight / _weekRowsAround(state.focusedDay);
    final overflowHeight = rowsHeight == null
        ? 0.0
        : CalendarDayBars.overflowHeightOf(context);
    final fit = rowsHeight == null
        ? _fitOfOwnHeight(rowHeight, stripHeight)
        : _fitOfSharedHeight(rowHeight, overflowHeight);
    // A neighbour coming in under a swipe can have another count of weeks,
    // and so rows of its own height.
    double railHeightAround(DateTime focused) =>
        rowsHeight == null || isSameDay(focused, state.focusedDay)
        ? fit.railHeight
        : _fitOfSharedHeight(
            rowsHeight / _weekRowsAround(focused),
            overflowHeight,
          ).railHeight;
    // Paint-side, and resolved here for the same reason `accent` is: the
    // user picks it per theme, so it takes a `Brightness` read the 42 cells
    // would otherwise each repeat for one shared answer.
    final cellStyle = appearance.cellStyleFor(theme.brightness);
    // Outside-month fading belongs to the month format; a week or two-week row
    // shows every day at full strength. `table_calendar` picks `outsideBuilder`
    // purely on `day.month != focusedDay.month`, with no notion of the format,
    // so the gate lives here — over the cell *and* over its marker strip
    // below, or the day's number, chip, tint and stripe would fade while its
    // bars stayed opaque (`calendar_outside_fade_test.dart`).
    final fadesOutside = format == CalendarFormat.month;

    final calendar = TableCalendar<CalendarEvent>(
      firstDay: _firstDay,
      lastDay: _lastDay,
      focusedDay: state.focusedDay,
      selectedDayPredicate: (day) => isSameDay(state.selectedDay, day),
      calendarFormat: format,
      // The height animation belongs to `KeyboardCoupledSize` above, and a grid
      // that fills its height has none, so the package's own one is collapsed
      // to a single frame. Not `Duration.zero`:
      // a zero-duration `AnimationController` publishes its end value
      // synchronously from inside `RenderAnimatedSize.performLayout`, which
      // then re-dirties itself mid-layout and throws.
      formatAnimationDuration: const Duration(milliseconds: 1),
      eventLoader: calendarBloc.eventsForDay,
      startingDayOfWeek: _startingDayOfWeek,
      weekendDays: CalendarWeekend.days,
      weekNumbersVisible: appearance.showWeekNumbers,
      shouldFillViewport: fillsHeight,
      availableGestures: fillsHeight
          ? AvailableGestures.horizontalSwipe
          : AvailableGestures.all,
      rowHeight: rowHeight,
      daysOfWeekHeight: CalendarDaysOfWeek.height,
      locale: l10n.localeName,
      availableCalendarFormats: {
        CalendarFormat.month: l10n.calendarFormatMonth,
        CalendarFormat.twoWeeks: l10n.calendarFormatTwoWeeks,
        CalendarFormat.week: l10n.calendarFormatWeek,
      },
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        // The default chevrons claim 64dp each — a third of a phone's width
        // spent on two arrows the user can also swipe. Tightened to 40dp
        // touch targets so the month title and the Today button fit on the
        // same row without either of them shrinking.
        // Where the rows are computed from the header's height, the title
        // below holds it alone.
        headerPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: fillsHeight ? 0 : AppSpacing.xs,
        ),
        leftChevronMargin: EdgeInsets.zero,
        rightChevronMargin: EdgeInsets.zero,
        leftChevronPadding: AppSpacing.allSm,
        rightChevronPadding: AppSpacing.allSm,
        leftChevronIcon: Icon(
          Icons.chevron_left_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        rightChevronIcon: Icon(
          Icons.chevron_right_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      daysOfWeekStyle: CalendarDaysOfWeek.style(
        theme,
        highlightWeekends: appearance.highlightWeekends,
      ),
      calendarStyle: CalendarStyle(
        // Show leading/trailing days from adjacent months, faded so the
        // focused month still reads as the primary content (the fade itself
        // is applied by the cell/marker builders).
        outsideDaysVisible: true,
        weekNumberTextStyle: theme.textTheme.labelSmall!.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        // Default dot markers are replaced by markerBuilder bars below.
        markersMaxCount: 0,
      ),
      calendarBuilders: CalendarBuilders<CalendarEvent>(
        defaultBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeightAround(focusedDay),
          cellStyle: cellStyle,
        ),
        todayBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeightAround(focusedDay),
          cellStyle: cellStyle,
        ),
        selectedBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeightAround(focusedDay),
          cellStyle: cellStyle,
        ),
        outsideBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: fadesOutside,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeightAround(focusedDay),
          cellStyle: cellStyle,
        ),
        headerTitleBuilder: (context, day) {
          final title =
              (_monthYearFormatCache[l10n.localeName] ??= DateFormat.yMMMM(
                l10n.localeName,
              )).format(day);
          final ledger = NoteMoneyLedgerService.instanceOrNull;
          final monthNet = calendarBloc.monthNetFor(day);
          // Today sits to the left of the title, and the whole cluster
          // (button, title, net) centers as a block via mainAxisAlignment —
          // matching the original layout's feel rather than pinning the
          // title dead-center of the full header or the button flush right.
          final cluster = Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AutomationId(
                identifier: SemanticsIds.calendarToday,
                child: IconButton(
                  tooltip: l10n.goToToday,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: const Icon(Icons.today_rounded, size: 20),
                  onPressed: () => _goToToday(context),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: AutomationId(
                  identifier: SemanticsIds.calendarMonthTitle,
                  child: Tooltip(
                    message: l10n.monthYearPickerTitle,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppSpacing.sm),
                      onTap: () => _openMonthYearPicker(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: AppIconSizes.small,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (ledger != null && monthNet != 0) ...[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Δ ${ledger.formatNetSigned(monthNet)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: monthNet > 0
                        ? CalendarColors.moneyPositive
                        : CalendarColors.moneyNegative,
                  ),
                ),
              ],
            ],
          );
          if (!fillsHeight) return cluster;
          return SizedBox(
            height: ShellMetrics.calendarHeaderHeight,
            child: cluster,
          );
        },
        markerBuilder: (context, day, events) {
          Widget markers(_RowFit fit) => _buildMarkers(
            day,
            events,
            fit: fit,
            // The cell's own answer, from the gate the builder table applies:
            // the two must agree, or a day fades by halves.
            isOutside:
                fadesOutside &&
                (day.month != state.focusedDay.month ||
                    day.year != state.focusedDay.year),
            surface: colorScheme.surface,
            cellStyle: cellStyle,
          );
          if (rowsHeight == null) return markers(fit);
          // Which page the day is on the package does not say here, and a
          // neighbour's rows have a height of their own: the row does.
          return LayoutBuilder(
            builder: (context, constraints) => markers(
              _fitOfSharedHeight(constraints.maxHeight, overflowHeight),
            ),
          );
        },
      ),
      onDaySelected: (selectedDay, focusedDay) {
        linkedDate.picked(selectedDay);
        context.read<CalendarBloc>().add(
          SelectCalendarDay(
            day: selectedDay,
            focusedDay: focusedDay,
            source: CalendarSelectionSource.grid,
          ),
        );
      },
      onDayLongPressed: (selectedDay, focusedDay) =>
          onDayLongPressed(selectedDay),
      onPageChanged: (focusedDay) {
        context.read<CalendarBloc>().add(
          ChangeFocusedDay(focusedDay: focusedDay),
        );
      },
      onFormatChanged: formatLocked
          ? null
          : (next) {
              context.read<CalendarBloc>().add(
                ChangeCalendarFormat(format: next),
              );
            },
    );
    return LegacyMaterialScope(child: calendar);
  }
}

class _KeyboardInsetProbe extends StatefulWidget {
  const _KeyboardInsetProbe({required this.inset, required this.child});

  final ValueNotifier<double> inset;
  final Widget child;

  @override
  State<_KeyboardInsetProbe> createState() => _KeyboardInsetProbeState();
}

class _KeyboardInsetProbeState extends State<_KeyboardInsetProbe> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.inset.value = MediaQuery.viewInsetsOf(context).bottom;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
