import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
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
import '../utils/marker_contrast.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';
import 'calendar_title_cell.dart';
import 'click_areas.dart';

/// What a day's cell with bars has of its row: its height, the markers it has
/// room for and what is left under them.
typedef _BarsFit = ({double cellHeight, int maxBars, double bottomPadding});

/// The day that has the keys, and whether it shows a line for them.
typedef _Line = ({DateTime day, bool isShown});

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
    required this.onMonthSwiped,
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
  /// ink and answers neither a click nor Return, unless it is [pickedDay],
  /// which lets go by either.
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

  /// The arrows have gone to this day of another month than the host shows or
  /// was last told of here: the one shown too, where they came back before it
  /// had turned. Once it shows that month the day the arrows are on by then
  /// has the keys there.
  final ValueChanged<DateTime> onMonthLeft;

  /// A sideways swipe asks for the month before or after this one, by its
  /// first day.
  final ValueChanged<DateTime> onMonthSwiped;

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

  /// The months the arrows have asked for and the host has not shown yet, the
  /// last of them that of [_walkedTo].
  final List<DateTime> _askedMonths = [];

  /// Whether the keys came by a click, which shows no line for them.
  bool _keysByClick = false;

  /// Whether the grid took the last Esc pressed, whose repeats are then its
  /// own too: the pick they would end is gone by then.
  bool _tookEscape = false;

  /// What the days follow, or a step would build the whole grid.
  final ValueNotifier<_Line?> _line = ValueNotifier(null);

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
    final asked = _askedMonths.lastIndexOf(widget.month);
    if (asked != -1) {
      _askedMonths.removeRange(0, asked + 1);
    } else if (isTurned) {
      // The host has turned on its own.
      _askedMonths.clear();
    }
    // So that the keys are still on its day once the pick ends.
    if (isPickNew) {
      _walkedTo = widget.pickedDay;
      _askedMonths.clear();
    }
    if ((isPickNew || isTurned && _askedMonths.isEmpty) &&
        !_isInMonth(_walkedTo)) {
      _walkedTo = null;
    }
    _moveLine();
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleFocus);
    _keys.dispose();
    _line.dispose();
    super.dispose();
  }

  void _handleFocus([FocusHighlightMode? _]) {
    // Under a panel or a menu the grid stays the page's own focus, and has the
    // keys back as it had them. Gone from there, it may be Tab that returns.
    if (!_keys.hasPrimaryFocus && _keys.enclosingScope?.focusedChild != _keys) {
      _keysByClick = false;
    }
    _moveLine();
  }

  void _moveLine() {
    final day = _keys.hasPrimaryFocus ? _lineDay : null;
    _line.value = day == null
        ? null
        : (
            day: day,
            isShown:
                !_keysByClick &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional,
          );
  }

  bool _isInMonth(DateTime? day) =>
      day != null &&
      day.month == widget.month.month &&
      day.year == widget.month.year;

  /// The day that has the keys while the grid does. None has while they are on
  /// their way to another month.
  DateTime? get _lineDay {
    if (_askedMonths.isNotEmpty) {
      return _isInMonth(_walkedTo) ? _walkedTo : null;
    }
    for (final day in [_walkedTo, widget.pickedDay, widget.today]) {
      if (_isInMonth(day)) return day;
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
      final day = _askedMonths.isEmpty ? _lineDay : null;
      if (event is KeyDownEvent && day != null) _press(day);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      final isPicked = widget.pickedDay != null;
      if (event is KeyDownEvent) {
        _tookEscape = isPicked;
        if (isPicked) widget.onWholeMonth();
      }
      return isPicked || _tookEscape
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    final days = _daysByArrow[key];
    if (days == null) return KeyEventResult.ignored;
    _walk(days);
    return KeyEventResult.handled;
  }

  void _walk(int days) {
    // From where the last step went, which a key held down can reach before
    // the host has turned the month.
    final from = _walkedTo ?? _lineDay;
    if (from == null) return;
    final DateTime(:year, :month, :day) = from;
    final to = DateTime.utc(year, month, day + days);
    final isInBounds = to == CalendarBounds.clamp(to);
    final toMonth = DateTime.utc(to.year, to.month);
    final isLeaving =
        isInBounds && toMonth != (_askedMonths.lastOrNull ?? widget.month);
    _keysByClick = false;
    if (isInBounds) _walkedTo = to;
    if (isLeaving) _askedMonths.add(toMonth);
    _moveLine();
    if (isLeaving) widget.onMonthLeft(to);
  }

  /// Asks for the month [months] from this one, where the calendar has it.
  void _swipe(int months) {
    final DateTime(:year, :month) = widget.month;
    final to = DateTime.utc(year, month + months);
    if (to == CalendarBounds.clamp(to)) widget.onMonthSwiped(to);
  }

  /// Whether a click on [day] does something. The picked day always lets go: a
  /// search or a filter may have emptied it since.
  bool _answers(DateTime day) => day == widget.pickedDay || widget.canPick(day);

  void _press(DateTime day) {
    if (!_answers(day)) return;
    if (day == widget.pickedDay) {
      widget.onWholeMonth();
    } else {
      widget.onDayPicked(day);
    }
  }

  /// A click the grid answers has the keys go on from its [day].
  void _takeClick(DateTime day) {
    _walkedTo = day;
    _askedMonths.clear();
    _keysByClick = true;
    _moveLine();
    _keys.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: DateFormat.yMMMM(
      AppLocalizations.of(context)!.localeName,
    ).format(widget.month),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        _SwipeRecognizer:
            GestureRecognizerFactoryWithHandlers<_SwipeRecognizer>(
              _SwipeRecognizer.new,
              (recognizer) => recognizer.onSwipe = _swipe,
            ),
      },
      child: Focus(
        focusNode: _keys,
        // The day says it has the keys, not the grid round it.
        includeSemantics: false,
        onKeyEvent: _onKey,
        // The rows do not grow with the text, so the text in them stops
        // growing where a bar's does.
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
    final weekendNumber = appearance.highlightWeekends
        ? weekdays.weekendStyle.color
        : null;
    final look = _titleLookIn(
      area,
      context,
      accent: accent,
      cellStyle: cellStyle,
      weekendNumber: weekendNumber,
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
    Widget titleCell(DateTime day, {bool showsLine = false}) => _titleCell(
      day,
      look: look!,
      rowHeight: rowHeight,
      showsLine: showsLine,
    );
    Widget day(DateTime day) {
      if (!_isInMonth(day)) {
        return ExcludeSemantics(
          child: IgnorePointer(
            child: look != null
                ? titleCell(day)
                : _outsideBarsCell(
                    day,
                    theme: theme,
                    accent: accent,
                    cellStyle: cellStyle,
                    weekendNumber: weekendNumber,
                  ),
          ),
        );
      }
      final label = '${weekday.format(day)}, ${date.format(day)}';
      return _LineFollower(
        day: day,
        line: _line,
        builder: ({required hasKeys, required showsLine}) => _day(
          day,
          label,
          hasKeys: hasKeys,
          cell: look != null
              ? titleCell(day, showsLine: showsLine)
              : _barsCell(
                  day,
                  fit: fit!,
                  accent: accent,
                  cellStyle: cellStyle,
                  showsLine: showsLine,
                ),
        ),
      );
    }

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
  /// null where they have bars.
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
        area.height / CalendarCellMetrics.mostWeeks <
            CalendarCellMetrics.titleMinRowHeight(scaler)) {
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

  static const double _barsBottomPadding =
      CalendarCellMetrics.barsBottomPadding;

  /// [cell] of a [day] of this month with what it answers and says. As in the
  /// Calendar it is no button, for the names in it are.
  Widget _day(
    DateTime day,
    String label, {
    required bool hasKeys,
    required Widget cell,
  }) {
    final answers = _answers(day);
    return Semantics(
      container: true,
      identifier: OverviewMonthGrid.dayIdentifier(day),
      label: label,
      selected: day == widget.pickedDay ? true : null,
      focusable: hasKeys ? true : null,
      focused: hasKeys ? true : null,
      onTap: answers ? () => _press(day) : null,
      child: SecondaryClickArea(
        onPressed: switch (widget.onDayMenu) {
          final onMenu? => (at) => onMenu(day, at),
          null => null,
        },
        child: IgnorePointer(
          // Nor does the pointer light up what it cannot open.
          ignoring: !answers,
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

  /// The phone's cell of [day], at full strength: what of a neighbour's day
  /// fades does not come here.
  Widget _numberCell(
    DateTime day, {
    required Color accent,
    required CalendarCellStyle cellStyle,
    DayCellTint tint = DayCellTint.empty,
    Color? fastingNumberColor,
  }) => CalendarDayCell(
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
    fastingNumberColor: fastingNumberColor,
  );

  /// A neighbour's [day] among cells with bars, as [CalendarTitleCell] has it
  /// among its own: today and the selection keep their marks. The phone's cell
  /// fades a number to 2.2 : 1, over bars that say as much; here it is alone
  /// in its cell, and is read.
  Widget _outsideBarsCell(
    DateTime day, {
    required ThemeData theme,
    required Color accent,
    required CalendarCellStyle cellStyle,
    required Color? weekendNumber,
  }) {
    if (day == widget.today || day == widget.pickedDay) {
      return _numberCell(day, accent: accent, cellStyle: cellStyle);
    }
    Color fade(Color color) =>
        color.withValues(alpha: color.a * CalendarCellMetrics.outsideTextAlpha);
    final ground = widget.ground;
    final own = CalendarWeekend.isWeekend(day) ? weekendNumber : null;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: CalendarDayCell.chipTop),
        child: SizedBox.square(
          dimension: CalendarDayCell.chipSize,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${day.day}',
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.bodyMedium!.copyWith(
                  height: 1,
                  fontWeight: FontWeight.w500,
                  color: own == null
                      ? fade(theme.colorScheme.onSurface)
                      : MarkerContrast.atLeast(
                          Color.alphaBlend(fade(own), ground),
                          ground,
                          ratio: MarkerContrast.textMinContrastRatio,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _barsCell(
    DateTime day, {
    required _BarsFit fit,
    required Color accent,
    required CalendarCellStyle cellStyle,
    required bool showsLine,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tint = widget.tintFor(day);
    final bars = widget.barsFor(day) ?? const <DayBar>[];
    final corners = BorderRadius.circular(CalendarCellMetrics.barsFocusRadius);
    final drawn = [
      ExcludeSemantics(
        child: _numberCell(
          day,
          accent: accent,
          cellStyle: cellStyle,
          tint: tint,
          fastingNumberColor: widget.fastingNumberColorFor(day),
        ),
      ),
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
            borderRadius: corners,
            border: Border.all(
              color: scheme.primary,
              width: ShellMetrics.focusRingWidth,
            ),
          ),
        ),
    ];
    return _HoverArea(
      builder: (isHovered) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: double.infinity,
          height: fit.cellHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: corners,
                  color: isHovered
                      ? scheme.onSurface.withValues(
                          alpha: CalendarCellMetrics.cellHover,
                        )
                      : null,
                ),
              ),
              ...drawn,
            ],
          ),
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

/// [day], built again only as the keys come to it or leave it.
class _LineFollower extends StatefulWidget {
  const _LineFollower({
    required this.day,
    required this.line,
    required this.builder,
  });

  final DateTime day;

  /// The grid's own, the same for as long as it stands.
  final ValueListenable<_Line?> line;

  final Widget Function({required bool hasKeys, required bool showsLine})
  builder;

  @override
  State<_LineFollower> createState() => _LineFollowerState();
}

class _LineFollowerState extends State<_LineFollower> {
  /// What the day was built with: the line where it is on it.
  _Line? _built;

  _Line? get _own => switch (widget.line.value) {
    final line? when line.day == widget.day => line,
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    widget.line.addListener(_follow);
  }

  @override
  void dispose() {
    widget.line.removeListener(_follow);
    super.dispose();
  }

  void _follow() {
    if (_own != _built) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final own = _built = _own;
    return widget.builder(
      hasKeys: own != null,
      showsLine: own?.isShown ?? false,
    );
  }
}

/// Tells its child whether the pointer is over it.
class _HoverArea extends StatefulWidget {
  const _HoverArea({required this.builder});

  final Widget Function(bool isHovered) builder;

  @override
  State<_HoverArea> createState() => _HoverAreaState();
}

class _HoverAreaState extends State<_HoverArea> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _isHovered = true),
    onExit: (_) => setState(() => _isHovered = false),
    child: widget.builder(_isHovered),
  );
}

/// Two fingers on the trackpad, or a drag, that go sideways past
/// [CalendarCellMetrics.swipeDistance] before they go as far up or down: told
/// of there and once, however far they go on.
///
/// Not a horizontal drag recognizer: with a mouse that one has the pointer
/// from the second pixel on, and a click that shakes would pick no day.
class _SwipeRecognizer extends OneSequenceGestureRecognizer {
  _SwipeRecognizer()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  /// Is given 1 for the month after, to which a swipe to the left goes, and -1
  /// for the one before.
  late ValueChanged<int> onSwipe;

  Offset _moved = Offset.zero;

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    startTrackingPointer(event.pointer, event.transform);
  }

  @override
  void handleEvent(PointerEvent event) {
    _moved += switch (event) {
      PointerMoveEvent(:final localDelta) => localDelta,
      PointerPanZoomUpdateEvent(:final localPanDelta) => localPanDelta,
      _ => Offset.zero,
    };
    final Offset(:dx, :dy) = _moved;
    if (math.max(dx.abs(), dy.abs()) <= CalendarCellMetrics.swipeDistance) {
      stopTrackingIfPointerNoLongerDown(event);
      return;
    }
    final isSideways = dx.abs() > dy.abs();
    resolve(
      isSideways ? GestureDisposition.accepted : GestureDisposition.rejected,
    );
    stopTrackingPointer(event.pointer);
    if (isSideways) invokeCallback('onSwipe', () => onSwipe(dx < 0 ? 1 : -1));
  }

  @override
  void rejectGesture(int pointer) => stopTrackingPointer(pointer);

  @override
  void didStopTrackingLastPointer(int pointer) {
    resolve(GestureDisposition.rejected);
    _moved = Offset.zero;
  }

  @override
  String get debugDescription => 'month swipe';
}
