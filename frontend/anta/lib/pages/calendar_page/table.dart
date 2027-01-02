part of '../calendar_page.dart';

/// What a cell with bars has room for: the markers of a day, what is left
/// under them, and the rail's lane.
///
/// [cellHeight] is the cell's own where its row can be higher, null where the
/// row is made for it.
typedef _RowFit = ({
  double? cellHeight,
  int maxBars,
  double bottomPadding,
  double railHeight,
});

/// What a cell with titles is drawn from beside what its day holds, which the
/// memos of the resolvers' output answer for. The cell is built from this and
/// kept by it, so nothing it draws can change unseen.
typedef _TitleCellInputs = ({
  CalendarTitleLook look,
  double rowHeight,
  bool isToday,
  bool isSelected,
  bool isLineDay,
  bool isFirstColumn,
});

/// The cells with titles that were built last. A day at a month's end lies on
/// two pages, on one of them outside.
typedef _TitleCells =
    Map<
      ({DateTime day, bool isOutside}),
      ({_TitleCellInputs from, Widget cell})
    >;

class _CalendarTable extends StatelessWidget {
  /// Range the grid and the header's date picker both span, so jumping to a
  /// date can never land on a page the calendar refuses to show. Shared with
  /// the event editor's day pickers via [CalendarBounds] — a date the user
  /// can anchor an event on must also be a date they can browse to.
  static final DateTime _firstDay = CalendarBounds.earliest;
  static final DateTime _lastDay = CalendarBounds.latest;

  static final Map<String, DateFormat> _monthYearFormatCache = {};
  static final Map<String, DateFormat> _weekdayFormatCache = {};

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

  /// And for what a cell names, where the cells are wide and high enough to:
  /// [barsResolver] is then not asked. Null on the phone, whose cells never are.
  final DayTitlesResolver? titlesResolver;

  /// Per-day memo of [barsResolver]/[tintResolver] **output**, owned by
  /// [_CalendarViewState] and kept valid by its
  /// `_syncResolverOutputCache` — this widget only reads and populates it,
  /// never decides when to drop it. Passed down (rather than rebuilt here)
  /// because this widget is reconstructed on every grid build, while the
  /// memo needs to survive across builds whose generation has not changed.
  final Map<DateTime, List<DayBar>> barsOutputCache;
  final Map<DateTime, DayCellTint> tintOutputCache;
  final Map<DateTime, List<DayRailMark>> railOutputCache;
  final Map<DateTime, DayTitles> titlesOutputCache;

  /// Dropped with the memos above, for a cell says what they do.
  final _TitleCells titleCells;

  /// An event named in a cell, with the context of its name, and the count of
  /// those that are not.
  final void Function(CalendarEvent event, DateTime day, BuildContext anchor)
  onTitlePressed;
  final ValueChanged<DateTime> onMorePressed;

  /// A click on a day where it does more than the package's own, on the Mac.
  /// Null is the phone's tap, which selects the day and leaves the page.
  final ValueChanged<DateTime>? onDayClicked;

  /// A right click on a day, and on an event named in it, with where it was.
  final void Function(DateTime day, Offset at)? onDayMenu;
  final void Function(CalendarEvent event, DateTime day, Offset at) onTitleMenu;

  /// Long-press quick-add. The grid only reports the day; deciding what to do
  /// with it (pick a template, create, undo) belongs to the page, which owns
  /// the sheets and the bloc.
  final ValueChanged<DateTime> onDayLongPressed;

  /// What the package's header calls: the page's own handlers, which its
  /// toolbar's and its menu commands are too. The Mac's grid has no header and
  /// calls neither.
  final ValueChanged<BuildContext> onPickDate;
  final VoidCallback onToday;

  /// Handed the grid's pages as they are built, for arrows that are not the
  /// package's. Null where they are, on the phone.
  final ValueChanged<PageController>? onPagesCreated;

  /// The day that has the keys while [gridFocus] says the grid does; null on
  /// the phone, where no day has.
  final DateTime? lineDay;
  final ValueListenable<_GridFocus> gridFocus;

  /// How a page turns, whoever asks for it: the package's own defaults, by
  /// name for the arrows of [onPagesCreated].
  static const Duration turnDuration = Duration(milliseconds: 300);
  static const Curve turnCurve = Curves.easeOut;

  /// The page's side of the shared date, told of a tapped day; the page
  /// reports the month or week shown itself.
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
    this.titlesResolver,
    required this.barsOutputCache,
    required this.tintOutputCache,
    required this.railOutputCache,
    required this.titlesOutputCache,
    required this.titleCells,
    required this.onTitlePressed,
    required this.onMorePressed,
    this.onDayClicked,
    this.onDayMenu,
    required this.onTitleMenu,
    required this.onDayLongPressed,
    required this.onPickDate,
    required this.onToday,
    this.onPagesCreated,
    this.lineDay,
    required this.gridFocus,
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

  /// The most rows a page of the format has. By these the page draws titles or
  /// bars, whatever month it shows, or turning it would change its look.
  int get _mostWeekRows => switch (format) {
    CalendarFormat.week => 1,
    CalendarFormat.twoWeeks => 2,
    CalendarFormat.month => 6,
  };

  /// How the cells draw their titles where they have [area] and there is room
  /// for them in every one; null where they draw the phone's bars.
  CalendarTitleLook? _titleLookIn(
    Size area,
    BuildContext context, {
    required Color accent,
    required CalendarCellStyle cellStyle,
    required Color? weekendNumber,
  }) {
    final cellWidth =
        (area.width -
            (appearance.showWeekNumbers
                ? CalendarCellMetrics.weekNumberWidth
                : 0)) /
        DateTime.daysPerWeek;
    final scaler = MediaQuery.textScalerOf(context);
    if (cellWidth < CalendarCellMetrics.titleMinWidth(scaler) ||
        area.height / _mostWeekRows <
            CalendarCellMetrics.titleMinRowHeight(scaler)) {
      return null;
    }
    return CalendarTitleLook.of(
      context,
      appearance: appearance,
      cellStyle: cellStyle,
      accent: accent,
      weekendNumber: weekendNumber,
      cellWidth: cellWidth,
      cap: format == CalendarFormat.month
          ? CalendarCellMetrics.monthTitleCap
          : null,
    );
  }

  /// The month whose page [context] lies on, in the month format. The package
  /// hands it to the builders of a cell and not to the one of its markers, so
  /// it is counted from the number a `PageView` gives each of its pages for
  /// the screen reader.
  static DateTime _monthOfPage(BuildContext context) {
    final page = context.findAncestorWidgetOfExactType<IndexedSemantics>()!;
    return DateTime.utc(_firstDay.year, _firstDay.month + page.index);
  }

  /// What a row of [rowHeight] has room for, where it is as high as its
  /// markers need.
  _RowFit _fitOfOwnHeight(double rowHeight, double stripHeight) => (
    cellHeight: null,
    maxBars: appearance.maxDayBars,
    bottomPadding: _markersBottomPadding,
    railHeight: _railHeightFor(rowHeight, stripHeight, railStyle),
  );

  /// The same where the rows share the window's height. In a higher one the
  /// cell keeps the height its markers need, at the row's top: at its foot
  /// they would lie on the head of the next week's day. In a lower one it has
  /// as many of them as stay clear of the day's circle, their "+N" being
  /// [overflowHeight] high.
  ///
  /// The last of them is never given up, for a day with entries would then
  /// show none: the padding under it is.
  _RowFit _fitOfSharedHeight(
    double rowHeight,
    double stripHeight,
    double overflowHeight,
  ) {
    const circle = CalendarDayCell.chipTop + CalendarDayCell.chipSize;
    double strip(int bars) => CalendarDayBars.drawnHeight(
      bars,
      appearance.markerStyle,
      overflowHeight: overflowHeight,
    );
    var bars = appearance.maxDayBars;
    final cellHeight = math.min(
      rowHeight,
      math.max(
        _rowHeightFor(stripHeight),
        circle + strip(bars) + _markersBottomPadding,
      ),
    );
    final room = cellHeight - circle;
    // Dots stand in one line, and fewer of them would gain no room.
    while (bars > 1 &&
        strip(bars) + _markersBottomPadding > room &&
        strip(bars) > strip(bars - 1)) {
      bars--;
    }
    return (
      cellHeight: cellHeight,
      maxBars: bars,
      bottomPadding: (room - strip(bars)).clamp(0, _markersBottomPadding),
      railHeight: _railHeightFor(cellHeight, strip(bars), railStyle),
    );
  }

  /// Between a cell's markers and its bottom edge.
  static const double _markersBottomPadding =
      CalendarCellMetrics.barsBottomPadding;

  /// [child] in a cell of [cellHeight] at the top of its row, or of all of it.
  static Widget _atTop(double? cellHeight, Widget child) => cellHeight == null
      ? child
      : Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: double.infinity,
            height: cellHeight,
            child: child,
          ),
        );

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
    required _RowFit fit,
    required CalendarCellStyle cellStyle,
  }) {
    // Both lookups are O(1): the fasting style is memoized inside the engine
    // and the day's events come from the bloc's day cache — the same
    // memoized call `eventLoader` makes for this cell.
    final key = DateTime.utc(day.year, day.month, day.day);
    // The normalized key is needed for the output memo below anyway, so the
    // fasting lookup takes it directly rather than re-deriving it (**5.4**).
    final fastingNumberColor = _fastingNumberOn(key);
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
    return _atTop(
      fit.cellHeight,
      CalendarDayCell(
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
        railHeight: fit.railHeight,
      ),
    );
  }

  /// The colour strong fasting gives the number of [key], if it does.
  ///
  /// The filter's fasting layer gates it here as well as in the three
  /// resolver factories: the strong display style paints the **day number**,
  /// which reaches the cell down this path rather than through a provider, so
  /// composing the providers out does not silence it. Skipping the lookup
  /// outright rather than discarding its result also spares the probe.
  Color? _fastingNumberOn(DateTime key) => state.filters.showFasting
      ? FastingCalendar.cellStyleForUtcDay(key).numberColor
      : null;

  /// What the rail of [key] says, in a lane [railHeight] high.
  String? _railLabelOf(
    DateTime key,
    List<CalendarEvent> events,
    double railHeight,
  ) => railStyle == DayRailStyle.none
      ? null
      : CalendarDayRail.semanticsLabelFor(
          marks: railOutputCache[key] ??= railResolver.resolve(key, events),
          style: railStyle,
          maxMarks: maxRailMarks,
          height: railHeight,
          hasBase:
              (tintOutputCache[key] ??= tintResolver.resolve(
                key,
                events,
              )).edge !=
              null,
        );

  /// [drawn] of [day] with the day's menu, on the cell and on the markers over
  /// it alike: the package stacks the two, and the upper one takes the click.
  Widget _withMenu(DateTime day, Widget drawn) => SecondaryClickArea(
    onPressed: switch (onDayMenu) {
      final onMenu? => (at) => onMenu(EventAgenda.dateOnly(day), at),
      null => null,
    },
    child: drawn,
  );

  /// What [builder] draws over [day] of the Mac's grid, with whether the day
  /// shows the line of the keys. The day says it has them, to a screen reader
  /// that follows it from one to the next.
  ///
  /// The same widgets round every day, or one that becomes the line day would
  /// be built anew under the pointer.
  Widget _withKeys(
    DateTime day, {
    required bool isOutside,
    required Widget Function(BuildContext context, bool showsLine) builder,
  }) => ValueListenableBuilder<_GridFocus>(
    valueListenable: isSameDay(day, lineDay)
        ? gridFocus
        : const AlwaysStoppedAnimation(_noGridFocus),
    builder: (context, focus, _) {
      final isElsewhere = focus.isTurning && isOutside;
      final hasKeys = focus.hasKeys && !isElsewhere;
      return Semantics(
        focusable: hasKeys ? true : null,
        focused: hasKeys ? true : null,
        child: builder(context, focus.showsLine && !isElsewhere),
      );
    },
  );

  /// The line of the keys round a cell with bars, over its [markers], which on
  /// a day without any take no room.
  static Widget _lineRound(
    BuildContext context,
    double? cellHeight,
    Widget markers,
  ) => Stack(
    fit: StackFit.expand,
    children: [
      markers,
      Positioned.fill(
        child: _atTop(
          cellHeight,
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                CalendarCellMetrics.barsFocusRadius,
              ),
              border: Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: ShellMetrics.focusRingWidth,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  /// The whole cell of [day] where the cells have titles, in a row of
  /// [rowHeight], with its menu and the line of the keys: the one of the last
  /// build, where it would come out the same.
  Widget _titleCell(
    DateTime day,
    List<CalendarEvent> events, {
    required CalendarTitleLook look,
    required double rowHeight,
    required bool isOutside,
    required DateTime now,
  }) {
    final at = (
      day: DateTime.utc(day.year, day.month, day.day),
      isOutside: isOutside,
    );
    final from = (
      look: look,
      rowHeight: rowHeight,
      isToday: isSameDay(day, now),
      isSelected: isSameDay(day, state.selectedDay),
      isLineDay: isSameDay(day, lineDay),
      isFirstColumn: weekdayColumnOf(day, appearance.weekStart) == 0,
    );
    if (titleCells[at] case final kept? when kept.from == from) {
      return kept.cell;
    }
    final cell = _withMenu(
      day,
      _withKeys(
        day,
        isOutside: isOutside,
        builder: (_, showsLine) => _buildTitleCell(
          at.day,
          events,
          from: from,
          isOutside: isOutside,
          showsLine: showsLine,
        ),
      ),
    );
    titleCells[at] = (from: from, cell: cell);
    return cell;
  }

  Widget _buildTitleCell(
    DateTime key,
    List<CalendarEvent> events, {
    required _TitleCellInputs from,
    required bool isOutside,
    required bool showsLine,
  }) {
    // Fills the memos of the tint and the marks, which are read below.
    final railLabel = _railLabelOf(
      key,
      events,
      from.look.railHeight(from.rowHeight),
    );
    return CalendarTitleCell(
      day: key,
      look: from.look,
      content: titlesOutputCache[key] ??= titlesResolver!.resolve(key, events),
      rowHeight: from.rowHeight,
      isToday: from.isToday,
      isSelected: from.isSelected,
      hasLine: showsLine,
      isOutside: isOutside,
      isWeekend: CalendarWeekend.isWeekend(key),
      isFirstColumn: from.isFirstColumn,
      tint: tintOutputCache[key] ??= tintResolver.resolve(key, events),
      fastingNumberColor: _fastingNumberOn(key),
      railMarks: railOutputCache[key] ?? const [],
      railLabel: railLabel,
      onEventPressed: (event, anchor) => onTitlePressed(event, key, anchor),
      onEventMenu: (event, at) => onTitleMenu(event, key, at),
      onMorePressed: () => onMorePressed(key),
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
    final railLabel = _railLabelOf(key, events, fit.railHeight);
    if (bars.isEmpty && railLabel == null) {
      return const SizedBox.shrink();
    }
    return _atTop(
      fit.cellHeight,
      Align(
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
      ),
    );
  }

  /// A week's number on the line of its days' numbers, with the lines of the
  /// cells beside it where those have titles, whose [hairline] this is.
  Widget _weekNumber(int number, TextStyle style, {BorderSide? hairline}) {
    final column = SizedBox(
      width: CalendarCellMetrics.weekNumberWidth,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(
            top: hairline == null
                ? CalendarDayCell.chipTop
                : CalendarCellMetrics.inset,
          ),
          child: SizedBox(
            height: hairline == null
                ? CalendarDayCell.chipSize
                : CalendarCellMetrics.numberBox,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('$number', style: style),
              ),
            ),
          ),
        ),
      ),
    );
    if (hairline == null) return column;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(top: hairline, end: hairline),
      ),
      child: column,
    );
  }

  /// A weekday above the numbers of a grid with titles. The package's own
  /// stands in the middle of its column.
  Widget _weekday(DateTime day, String locale, DaysOfWeekStyle style) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        end: CalendarCellMetrics.weekdayEndInset,
      ),
      child: ExcludeSemantics(
        child: Text(
          (_weekdayFormatCache[locale] ??= DateFormat.E(locale)).format(day),
          maxLines: 1,
          softWrap: false,
          style: CalendarWeekend.isWeekend(day)
              ? style.weekendStyle
              : style.weekdayStyle,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => fillsHeight
      // The rows do not grow with the text, so the text in them stops growing
      // where a bar's does.
      ? MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppBarMetrics.titleMaxTextScale,
          child: LayoutBuilder(
            builder: (context, constraints) => _table(
              context,
              area: Size(
                constraints.maxWidth,
                constraints.maxHeight - CalendarCellMetrics.weekdayRowHeight,
              ),
            ),
          ),
        )
      : _table(context);

  /// The grid, whose rows share the height of [area], or are as high as their
  /// markers need without one.
  Widget _table(BuildContext context, {Size? area}) {
    final rowsHeight = area?.height;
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
    final weekdays = CalendarDaysOfWeek.style(
      theme,
      highlightWeekends: appearance.highlightWeekends,
    );
    final weekNumbers = theme.textTheme.labelSmall!.copyWith(
      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
    );
    final weekdayStyle = !fillsHeight
        ? weekdays
        : DaysOfWeekStyle(
            weekdayStyle: weekdays.weekdayStyle.copyWith(
              fontSize: CalendarCellMetrics.weekdayTextSize,
            ),
            weekendStyle: weekdays.weekendStyle.copyWith(
              fontSize: CalendarCellMetrics.weekdayTextSize,
            ),
          );
    final titleLook = area == null
        ? null
        : _titleLookIn(
            area,
            context,
            accent: accent,
            cellStyle: cellStyle,
            weekendNumber: appearance.highlightWeekends
                ? weekdays.weekendStyle.color
                : null,
          );
    final ownFit = rowsHeight == null
        ? _fitOfOwnHeight(rowHeight, stripHeight)
        : null;
    // Only cells with bars ask for a fit.
    final overflowHeight = ownFit != null || titleLook != null
        ? 0.0
        : CalendarDayBars.overflowHeightOf(context);
    final fits = <int, _RowFit>{};
    // By the weeks of a page: a neighbour coming in as the page turns can have
    // another count of them, and so rows of its own height.
    _RowFit fitAround(DateTime focused) {
      if (ownFit != null) return ownFit;
      final weeks = _weekRowsAround(focused);
      return fits[weeks] ??= _fitOfSharedHeight(
        rowsHeight! / weeks,
        stripHeight,
        overflowHeight,
      );
    }

    // With titles the whole cell is built with the markers, which can tell
    // their page (`CalendarTitleCell`).
    Widget dayCell(
      DateTime day,
      DateTime focusedDay, {
      bool isOutside = false,
    }) => titleLook != null
        ? const SizedBox.expand()
        : _withMenu(
            day,
            _buildDayCell(
              day,
              isOutside: isOutside,
              now: now,
              accent: accent,
              bloc: calendarBloc,
              fit: fitAround(focusedDay),
              cellStyle: cellStyle,
            ),
          );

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
      pageAnimationDuration: turnDuration,
      pageAnimationCurve: turnCurve,
      onCalendarCreated: onPagesCreated,
      eventLoader: calendarBloc.eventsForDay,
      startingDayOfWeek: _startingDayOfWeek,
      weekendDays: CalendarWeekend.days,
      weekNumbersVisible: appearance.showWeekNumbers,
      shouldFillViewport: fillsHeight,
      availableGestures: fillsHeight
          ? AvailableGestures.horizontalSwipe
          : AvailableGestures.all,
      rowHeight: rowHeight,
      daysOfWeekHeight: fillsHeight
          ? CalendarCellMetrics.weekdayRowHeight
          : CalendarDaysOfWeek.height,
      locale: l10n.localeName,
      // Beside the day column the page draws a header of its own over the
      // grid (`CalendarMonthHeader`).
      headerVisible: !fillsHeight,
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
        headerPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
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
      daysOfWeekStyle: weekdayStyle,
      calendarStyle: CalendarStyle(
        // Show leading/trailing days from adjacent months, faded so the
        // focused month still reads as the primary content (the fade itself
        // is applied by the cell/marker builders).
        outsideDaysVisible: true,
        weekNumberTextStyle: weekNumbers,
        // Default dot markers are replaced by markerBuilder bars below.
        markersMaxCount: 0,
      ),
      calendarBuilders: CalendarBuilders<CalendarEvent>(
        // Null elsewhere: the package then centres the number in its row.
        weekNumberBuilder: !fillsHeight
            ? null
            : (context, number) => _weekNumber(
                number,
                weekNumbers.copyWith(
                  fontSize: CalendarCellMetrics.weekdayTextSize,
                  fontWeight: FontWeight.w400,
                  color: colorScheme.onSurfaceVariant,
                ),
                hairline: titleLook?.hairline,
              ),
        dowBuilder: titleLook == null
            ? null
            : (context, day) => _weekday(day, l10n.localeName, weekdayStyle),
        defaultBuilder: (context, day, focusedDay) => dayCell(day, focusedDay),
        todayBuilder: (context, day, focusedDay) => dayCell(day, focusedDay),
        selectedBuilder: (context, day, focusedDay) => dayCell(day, focusedDay),
        outsideBuilder: (context, day, focusedDay) =>
            dayCell(day, focusedDay, isOutside: fadesOutside),
        headerTitleBuilder: (context, day) {
          final title =
              (_monthYearFormatCache[l10n.localeName] ??= DateFormat.yMMMM(
                l10n.localeName,
              )).format(day);
          final net = _monthNetOf(calendarBloc, day);
          // Today sits to the left of the title, and the whole cluster
          // (button, title, net) centers as a block via mainAxisAlignment —
          // matching the original layout's feel rather than pinning the
          // title dead-center of the full header or the button flush right.
          return Row(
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
                  onPressed: onToday,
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
                      onTap: () => onPickDate(context),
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
              if (net != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  net.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: net.color,
                  ),
                ),
              ],
            ],
          );
        },
        markerBuilder: (context, day, events) {
          // By its page's month and not by the one in focus, which changes
          // while the pages still slide: a month on its way out would go pale
          // under numbers that do not.
          final month = rowsHeight != null && fadesOutside
              ? _monthOfPage(context)
              : state.focusedDay;
          // The cell's own answer, from the gate the builder table applies:
          // the two must agree, or a day fades by halves.
          final isOutside =
              fadesOutside &&
              (day.month != month.month || day.year != month.year);
          if (titleLook != null) {
            return _titleCell(
              day,
              events,
              look: titleLook,
              rowHeight: rowsHeight! / _weekRowsAround(month),
              isOutside: isOutside,
              now: now,
            );
          }
          final fit = fitAround(month);
          final markers = _buildMarkers(
            day,
            events,
            fit: fit,
            isOutside: isOutside,
            surface: colorScheme.surface,
            cellStyle: cellStyle,
          );
          if (!fillsHeight) return markers;
          return Semantics(
            // Joins the day's own node, which the package lets say its date
            // alone.
            selected: isSameDay(day, state.selectedDay) ? true : null,
            child: _withMenu(
              day,
              _withKeys(
                day,
                isOutside: isOutside,
                builder: (context, showsLine) => showsLine
                    ? _lineRound(context, fit.cellHeight, markers)
                    : markers,
              ),
            ),
          );
        },
      ),
      onDaySelected: (selectedDay, focusedDay) {
        if (onDayClicked case final onClicked?) {
          onClicked(selectedDay);
          return;
        }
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
    return fillsHeight ? calendar : LegacyMaterialScope(child: calendar);
  }
}

/// The money of the month [day] is in, as either header words and colours it;
/// null when the month moved none, and before the ledger is there.
({String text, Color color})? _monthNetOf(CalendarBloc bloc, DateTime day) {
  final ledger = NoteMoneyLedgerService.instanceOrNull;
  final net = bloc.monthNetFor(day);
  if (ledger == null || net == 0) return null;
  return (
    text: 'Δ ${ledger.formatNetSigned(net)}',
    color: net > 0
        ? CalendarColors.moneyPositive
        : CalendarColors.moneyNegative,
  );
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
