import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' show DaysOfWeekStyle;

import '../constants/app_bar_metrics.dart';
import '../constants/calendar_bounds.dart';
import '../constants/calendar_cell_metrics.dart';
import '../constants/calendar_weekend.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/day_bar.dart';
import '../models/day_cell_tint.dart';
import '../services/day_titles_resolver.dart';
import '../utils/calendar_days_of_week.dart';
import '../utils/calendar_week_start.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';
import 'calendar_title_cell.dart';
import 'click_areas.dart';

/// What a day's cell with bars has of its row: its height, the markers it has
/// room for and what is left under them.
typedef _BarsFit = ({double cellHeight, int maxBars, double bottomPadding});

/// The month of the Mac's Overview, drawn as the Calendar draws its own: the
/// weekdays, and weeks that share the height there is, whose cells name their
/// events where they have the room (`CalendarTitleCell`) and have the phone's
/// bars where not (`docs/macos-overview-spec.md` §2).
///
/// It shows one month and keeps nothing but the keys: what a day holds, which
/// one is picked and which month is shown are its host's. The days of the
/// neighbouring months are their number alone and answer nothing, for the
/// counts over the grid are this month's.
///
/// What it asks of a day must be cache-only, as with `AgendaMonthGrid`: it is
/// asked while a frame is built. Every day it hands out or is handed is
/// date-only UTC.
class OverviewMonthGrid extends StatefulWidget {
  const OverviewMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.pickedDay,
    required this.appearance,
    required this.ground,
    required this.canPick,
    required this.titlesFor,
    required this.barsFor,
    required this.tintFor,
    required this.fastingNumberColorFor,
    required this.onDayPicked,
    required this.onWholeMonth,
    required this.onMonthLeft,
    required this.onMorePressed,
    required this.onEventPressed,
    required this.onEventMenu,
    this.onDayMenu,
  });

  /// The first day of the month shown.
  final DateTime month;
  final DateTime today;
  final DateTime? pickedDay;

  /// Of which the day rail is not drawn: the Overview has none.
  final CalendarAppearance appearance;

  /// What the page behind the grid is painted in. The grid does not paint it,
  /// only keeps its colours apart from it.
  final Color ground;

  /// Whether there is anything to read on a day. One without stands at full
  /// ink and answers neither a click nor Return.
  final bool Function(DateTime day) canPick;

  /// What a day says where the cells name their events; not asked where they
  /// have bars, nor [barsFor] where they have names.
  final DayTitles Function(DateTime day) titlesFor;
  final List<DayBar>? Function(DateTime day) barsFor;

  final DayCellTint Function(DateTime day) tintFor;
  final Color? Function(DateTime day) fastingNumberColorFor;

  /// A click on a day, or Return on the one that has the keys.
  final ValueChanged<DateTime> onDayPicked;

  /// Either of the two on the picked day, and Esc.
  final VoidCallback onWholeMonth;

  /// The arrows have gone to this day of a neighbouring month. Once the host
  /// shows that month the day has the keys there.
  final ValueChanged<DateTime> onMonthLeft;

  /// "+N more", on the picked day too.
  final ValueChanged<DateTime> onMorePressed;

  final void Function(CalendarEvent event, DateTime day) onEventPressed;

  /// A right click on an event's name, and on a day anywhere else, with where
  /// it was.
  final void Function(CalendarEvent event, DateTime day, Offset at) onEventMenu;
  final void Function(DateTime day, Offset at)? onDayMenu;

  /// A day of the month shown, for a script: its label is also that of the
  /// day's card beside the grid.
  static String dayIdentifier(DateTime day) =>
      'overview-day-${day.toIso8601String().substring(0, 10)}';

  @override
  State<OverviewMonthGrid> createState() => _OverviewMonthGridState();
}

class _OverviewMonthGridState extends State<OverviewMonthGrid> {
  static final Map<LogicalKeyboardKey, int> _daysByArrow = {
    LogicalKeyboardKey.arrowLeft: -1,
    LogicalKeyboardKey.arrowRight: 1,
    LogicalKeyboardKey.arrowUp: -DateTime.daysPerWeek,
    LogicalKeyboardKey.arrowDown: DateTime.daysPerWeek,
  };

  /// The grid is one stop for Tab, whose days the arrows walk.
  final FocusNode _keys = FocusNode(debugLabel: 'OverviewMonthGrid');

  /// Where the arrows or a click left the keys. Of a neighbouring month from
  /// the step that leaves this one until the host has turned to it.
  DateTime? _walkedTo;

  /// Whether the keys came by a click, which shows no line for them.
  bool _keysByClick = false;

  @override
  void initState() {
    super.initState();
    _keys.addListener(_handleFocus);
    FocusManager.instance.addHighlightModeListener(_handleFocus);
  }

  @override
  void didUpdateWidget(OverviewMonthGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isPickNew =
        widget.pickedDay != null && widget.pickedDay != oldWidget.pickedDay;
    final isTurned = widget.month != oldWidget.month;
    // So that the keys are still on its day once the pick ends.
    if (isPickNew) _walkedTo = widget.pickedDay;
    if ((isPickNew || isTurned) && !_isInMonth(_walkedTo)) _walkedTo = null;
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleFocus);
    _keys.dispose();
    super.dispose();
  }

  void _handleFocus([FocusHighlightMode? _]) => setState(() {
    // Under a panel or a menu the grid stays the page's own focus, and has the
    // keys back as it had them. Gone from there, it may be Tab that returns.
    if (!_keys.hasPrimaryFocus && _keys.enclosingScope?.focusedChild != _keys) {
      _keysByClick = false;
    }
  });

  bool get _showsLine =>
      _keys.hasPrimaryFocus &&
      !_keysByClick &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  bool _isInMonth(DateTime? day) =>
      day != null &&
      day.month == widget.month.month &&
      day.year == widget.month.year;

  /// The day that has the keys while the grid does.
  DateTime get _lineDay {
    for (final day in [_walkedTo, widget.pickedDay, widget.today]) {
      if (_isInMonth(day)) return day!;
    }
    return widget.month;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _press(_lineDay);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (widget.pickedDay == null) return KeyEventResult.ignored;
      if (event is KeyDownEvent) widget.onWholeMonth();
      return KeyEventResult.handled;
    }
    final days = _daysByArrow[key];
    if (days == null) return KeyEventResult.ignored;
    _walk(days);
    return KeyEventResult.handled;
  }

  void _walk(int days) {
    // From where the last step went, which a key held down can reach before
    // the host has turned the month.
    final DateTime(:year, :month, :day) = _walkedTo ?? _lineDay;
    final to = DateTime.utc(year, month, day + days);
    setState(() {
      _keysByClick = false;
      if (to == CalendarBounds.clamp(to)) _walkedTo = to;
    });
    if (_walkedTo == to && !_isInMonth(to)) widget.onMonthLeft(to);
  }

  void _press(DateTime day) {
    if (!widget.canPick(day)) return;
    if (day == widget.pickedDay) {
      widget.onWholeMonth();
    } else {
      widget.onDayPicked(day);
    }
  }

  /// A click the grid answers has the keys go on from its [day].
  void _takeClick(DateTime day) {
    setState(() {
      _walkedTo = day;
      _keysByClick = true;
    });
    _keys.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: DateFormat.yMMMM(
      AppLocalizations.of(context)!.localeName,
    ).format(widget.month),
    child: Focus(
      focusNode: _keys,
      // The day says it has the keys, not the grid round it.
      includeSemantics: false,
      onKeyEvent: _onKey,
      // The rows do not grow with the text, so the text in them stops growing
      // where a bar's does.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: AppBarMetrics.titleMaxTextScale,
        child: LayoutBuilder(
          builder: (context, constraints) => _grid(
            context,
            Size(
              constraints.maxWidth,
              math.max(
                0,
                constraints.maxHeight - CalendarCellMetrics.weekdayRowHeight,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// The weekdays, and under them the weeks in [area].
  Widget _grid(BuildContext context, Size area) {
    final DateTime(:year, :month) = widget.month;
    final appearance = widget.appearance;
    final theme = Theme.of(context);
    final locale = AppLocalizations.of(context)!.localeName;
    final accent = appearance.accentOr(theme.colorScheme.primary);
    final cellStyle = appearance.cellStyleFor(theme.brightness);
    final weekdays = CalendarDaysOfWeek.style(
      theme,
      highlightWeekends: appearance.highlightWeekends,
    );
    final look = _titleLookIn(
      area,
      context,
      accent: accent,
      cellStyle: cellStyle,
      weekendNumber: appearance.highlightWeekends
          ? weekdays.weekendStyle.color
          : null,
    );
    final before = weekdayColumnOf(widget.month, appearance.weekStart);
    final weeks =
        ((before + DateTime.utc(year, month + 1, 0).day) / DateTime.daysPerWeek)
            .ceil();
    final rowHeight = area.height / weeks;
    final fit = look == null ? _barsFitOf(context, rowHeight) : null;
    final weekNumberStyle = theme.textTheme.labelSmall!.copyWith(
      fontSize: CalendarCellMetrics.weekdayTextSize,
      fontWeight: FontWeight.w400,
      color: theme.colorScheme.onSurfaceVariant,
    );
    final shortWeekday = DateFormat.E(locale);
    final weekday = DateFormat.EEEE(locale);
    final date = DateFormat.yMMMMd(locale);
    final lineDay = _lineDay;
    Widget day(DateTime day) => _day(
      day,
      _isInMonth(day) ? '${weekday.format(day)}, ${date.format(day)}' : null,
      hasKeys: _keys.hasPrimaryFocus && day == lineDay,
      cell: look != null
          ? _titleCell(
              day,
              look: look,
              rowHeight: rowHeight,
              showsLine: _showsLine && day == lineDay,
            )
          : _barsCell(
              day,
              fit: fit!,
              accent: accent,
              cellStyle: cellStyle,
              showsLine: _showsLine && day == lineDay,
            ),
    );
    return Column(
      children: [
        SizedBox(
          height: CalendarCellMetrics.weekdayRowHeight,
          child: Row(
            children: [
              if (appearance.showWeekNumbers)
                const SizedBox(width: CalendarCellMetrics.weekNumberWidth),
              for (var column = 0; column < DateTime.daysPerWeek; column++)
                Expanded(
                  child: _weekday(
                    DateTime.utc(year, month, 1 - before + column),
                    shortWeekday,
                    weekdays,
                    isOverTitles: look != null,
                  ),
                ),
            ],
          ),
        ),
        for (var week = 0; week < weeks; week++)
          SizedBox(
            height: rowHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (appearance.showWeekNumbers)
                  _weekNumber(
                    DateTime.utc(
                      year,
                      month,
                      1 - before + week * DateTime.daysPerWeek,
                    ),
                    weekNumberStyle,
                    hairline: look?.hairline,
                  ),
                for (var column = 0; column < DateTime.daysPerWeek; column++)
                  Expanded(
                    child: day(
                      DateTime.utc(
                        year,
                        month,
                        1 - before + week * DateTime.daysPerWeek + column,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// How the cells name their events where there is room for it in every one;
  /// null where they have bars. By the six weeks a month can have and not by
  /// its own, or turning it would change the look of the page.
  CalendarTitleLook? _titleLookIn(
    Size area,
    BuildContext context, {
    required Color accent,
    required CalendarCellStyle cellStyle,
    required Color? weekendNumber,
  }) {
    final appearance = widget.appearance;
    final cellWidth =
        (area.width -
            (appearance.showWeekNumbers
                ? CalendarCellMetrics.weekNumberWidth
                : 0)) /
        DateTime.daysPerWeek;
    final scaler = MediaQuery.textScalerOf(context);
    if (cellWidth < CalendarCellMetrics.titleMinWidth(scaler) ||
        area.height / 6 < CalendarCellMetrics.titleMinRowHeight(scaler)) {
      return null;
    }
    return CalendarTitleLook.of(
      context,
      appearance: appearance.copyWith(dayRailStyle: DayRailStyle.none),
      cellStyle: cellStyle,
      accent: accent,
      weekendNumber: weekendNumber,
      cellWidth: cellWidth,
      cap: CalendarCellMetrics.monthTitleCap,
      ground: widget.ground,
    );
  }

  /// A cell with bars in a row of [rowHeight], on the Calendar's terms. In a
  /// high row it keeps the height its markers need, at the top: at the row's
  /// foot they would lie on the head of the next week's day. In a low one it
  /// has as many of them as stay clear of the day's circle. The last is never
  /// given up, for a day with entries would then show none: the padding is.
  _BarsFit _barsFitOf(BuildContext context, double rowHeight) {
    final style = widget.appearance.markerStyle;
    const circle = CalendarDayCell.chipTop + CalendarDayCell.chipSize;
    final overflowHeight = CalendarDayBars.overflowHeightOf(context);
    double strip(int bars) => CalendarDayBars.drawnHeight(
      bars,
      style,
      overflowHeight: overflowHeight,
    );
    var bars = widget.appearance.maxDayBars;
    final cellHeight = math.min(
      rowHeight,
      math.max(
        CalendarDayCell.rowHeightFor(CalendarDayBars.stripHeight(bars, style)),
        circle + strip(bars) + _barsBottomPadding,
      ),
    );
    final room = cellHeight - circle;
    // Dots stand in one line, and fewer of them would gain no room.
    while (bars > 1 &&
        strip(bars) + _barsBottomPadding > room &&
        strip(bars) > strip(bars - 1)) {
      bars--;
    }
    return (
      cellHeight: cellHeight,
      maxBars: bars,
      bottomPadding: (room - strip(bars)).clamp(0, _barsBottomPadding),
    );
  }

  static const double _barsBottomPadding = 4;

  /// [cell] of [day] with what it answers and says. A neighbour's, which has
  /// no [label], does neither.
  Widget _day(
    DateTime day,
    String? label, {
    required bool hasKeys,
    required Widget cell,
  }) {
    if (label == null) {
      return ExcludeSemantics(child: IgnorePointer(child: cell));
    }
    final canPick = widget.canPick(day);
    return Semantics(
      container: true,
      identifier: OverviewMonthGrid.dayIdentifier(day),
      label: label,
      button: true,
      enabled: canPick,
      selected: day == widget.pickedDay ? true : null,
      focusable: hasKeys ? true : null,
      focused: hasKeys ? true : null,
      onTap: canPick ? () => _press(day) : null,
      child: SecondaryClickArea(
        onPressed: switch (widget.onDayMenu) {
          final onMenu? => (at) => onMenu(day, at),
          null => null,
        },
        child: IgnorePointer(
          // Nor does the pointer light up what it cannot open.
          ignoring: !canPick,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () {
              _takeClick(day);
              _press(day);
            },
            child: cell,
          ),
        ),
      ),
    );
  }

  Widget _titleCell(
    DateTime day, {
    required CalendarTitleLook look,
    required double rowHeight,
    required bool showsLine,
  }) {
    final isInMonth = _isInMonth(day);
    return CalendarTitleCell(
      day: day,
      look: look,
      content: isInMonth ? widget.titlesFor(day) : DayTitles.empty,
      rowHeight: rowHeight,
      isToday: day == widget.today,
      isSelected: day == widget.pickedDay,
      hasLine: showsLine,
      isOutside: !isInMonth,
      isWeekend: CalendarWeekend.isWeekend(day),
      isFirstColumn: weekdayColumnOf(day, widget.appearance.weekStart) == 0,
      tint: isInMonth ? widget.tintFor(day) : DayCellTint.empty,
      fastingNumberColor: isInMonth ? widget.fastingNumberColorFor(day) : null,
      onEventPressed: (event, _) {
        _takeClick(day);
        widget.onEventPressed(event, day);
      },
      onEventMenu: (event, at) => widget.onEventMenu(event, day, at),
      onMorePressed: () {
        _takeClick(day);
        widget.onMorePressed(day);
      },
    );
  }

  Widget _barsCell(
    DateTime day, {
    required _BarsFit fit,
    required Color accent,
    required CalendarCellStyle cellStyle,
    required bool showsLine,
  }) {
    final isInMonth = _isInMonth(day);
    final tint = isInMonth ? widget.tintFor(day) : DayCellTint.empty;
    final bars = isInMonth ? widget.barsFor(day) ?? const <DayBar>[] : null;
    final number = ExcludeSemantics(
      child: CalendarDayCell(
        day: day,
        isToday: day == widget.today,
        isSelected: day == widget.pickedDay,
        isOutside: false,
        isWeekend: CalendarWeekend.isWeekend(day),
        todayStyle: widget.appearance.todayStyle,
        highlightWeekends: widget.appearance.highlightWeekends,
        accent: accent,
        tint: tint,
        cellStyle: cellStyle,
        fastingNumberColor: isInMonth
            ? widget.fastingNumberColorFor(day)
            : null,
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: double.infinity,
        height: fit.cellHeight,
        child: bars == null
            // The phone's cell fades a neighbour's number to 2.2 : 1. It has
            // nothing under it here, and is read.
            ? Opacity(
                opacity: CalendarCellMetrics.outsideTextAlpha,
                child: number,
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  number,
                  if (bars.isNotEmpty)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: fit.bottomPadding),
                        child: CalendarDayBars(
                          bars: bars,
                          maxBars: fit.maxBars,
                          style: widget.appearance.markerStyle,
                          ground: CalendarDayBars.groundOn(
                            widget.ground,
                            tint.wash,
                            cellStyle,
                          ),
                        ),
                      ),
                    ),
                  if (showsLine)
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
                ],
              ),
      ),
    );
  }

  /// A weekday in the middle of its column, or above the numbers of cells that
  /// have them at their end.
  Widget _weekday(
    DateTime day,
    DateFormat format,
    DaysOfWeekStyle style, {
    required bool isOverTitles,
  }) => Align(
    alignment: isOverTitles ? AlignmentDirectional.centerEnd : Alignment.center,
    child: Padding(
      padding: EdgeInsetsDirectional.only(
        end: isOverTitles ? CalendarCellMetrics.weekdayEndInset : 0,
      ),
      child: ExcludeSemantics(
        child: Text(
          format.format(day),
          maxLines: 1,
          softWrap: false,
          style:
              (CalendarWeekend.isWeekend(day)
                      ? style.weekendStyle
                      : style.weekdayStyle)
                  .copyWith(fontSize: CalendarCellMetrics.weekdayTextSize),
        ),
      ),
    ),
  );

  /// The number of the week that begins with [first], on the line of its days'
  /// numbers, with the cells' [hairline] where they have one.
  Widget _weekNumber(DateTime first, TextStyle style, {BorderSide? hairline}) {
    // As the Calendar counts them: the week is of its fourth day's year.
    final fourth = DateTime.utc(first.year, first.month, first.day + 3);
    final number =
        1 +
        fourth.difference(DateTime.utc(fourth.year)).inDays ~/
            DateTime.daysPerWeek;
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
}
