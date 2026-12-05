import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_weekend.dart';
import '../constants/form_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/day_bar.dart';
import '../models/day_cell_tint.dart';
import '../utils/calendar_days_of_week.dart';
import '../utils/calendar_week_start.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';

/// A mini month calendar drawn with the calendar page's own day cells and
/// marker bars, over pre-resolved data.
///
/// [hasEntry] and [barsFor] must be cache-only: both run inside builders and a
/// predicate while a frame is being built, and a mid-swipe frame asks for the
/// month being left as well as the one being entered.
class AgendaMonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime firstDay;
  final DateTime lastDay;

  /// Date-only UTC today.
  final DateTime today;

  final DateTime? selectedDay;
  final CalendarAppearance appearance;

  /// Whether [day] is a day to pick: enabled and drawn full-strength. Not
  /// always a day with a bar — the overview's month mode also answers for a
  /// day whose occurrences the hidden missed display dropped, since its
  /// picked day lists them to be marked.
  final bool Function(DateTime day) hasEntry;
  final List<DayBar>? Function(DateTime day) barsFor;

  /// A day's wash and its "strong" fasting number, cache-only like
  /// [barsFor]: the overview's month mode wears the calendar grid's fasting
  /// look on its fast days. Null paints neither, under the default cell
  /// style, so the day list sheet's and the Dates sheet's grids draw what
  /// they always drew.
  final DayCellTint Function(DateTime day)? tintFor;
  final Color? Function(DateTime day)? fastingNumberColorFor;

  /// Receives a date-only UTC day.
  final ValueChanged<DateTime> onDaySelected;

  /// Receives the first day of the month paged to, date-only UTC.
  final ValueChanged<DateTime> onPageChanged;

  const AgendaMonthGrid({
    super.key,
    required this.month,
    required this.firstDay,
    required this.lastDay,
    required this.today,
    required this.selectedDay,
    required this.appearance,
    required this.hasEntry,
    required this.barsFor,
    required this.onDaySelected,
    required this.onPageChanged,
    this.tintFor,
    this.fastingNumberColorFor,
  });

  static int maxBarsFor(CalendarAppearance appearance) =>
      appearance.maxDayBars.clamp(1, 3);

  /// The page's row rule for the same strip — one definition, so the mini
  /// grid's rows can never drift from the cells they are drawn with.
  static double rowHeightFor(CalendarAppearance appearance) =>
      CalendarDayCell.rowHeightFor(
        CalendarDayBars.stripHeight(
          maxBarsFor(appearance),
          appearance.markerStyle,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = appearance.accentOr(theme.colorScheme.primary);
    // The calendar page's per-theme rule, resolved once per build; only a
    // grid that paints a wash has a style to paint it in.
    final cellStyle = tintFor == null
        ? CalendarCellStyle.solid
        : appearance.cellStyleFor(theme.brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FormMetrics.miniGridSidePadding,
      ),
      child: TableCalendar<void>(
        firstDay: firstDay,
        lastDay: lastDay,
        focusedDay: month,
        headerVisible: false,
        calendarFormat: CalendarFormat.month,
        startingDayOfWeek: startingDayOfWeekFor(appearance.weekStart),
        weekendDays: CalendarWeekend.days,
        weekNumbersVisible: appearance.showWeekNumbers,
        rowHeight: rowHeightFor(appearance),
        // The page's weekday row (Tier 1's deferral, Tier 3 D6): the
        // package's default style has no size of its own and was cut through
        // the middle at 200 % on the device.
        daysOfWeekHeight: CalendarDaysOfWeek.height,
        daysOfWeekStyle: CalendarDaysOfWeek.style(
          theme,
          highlightWeekends: appearance.highlightWeekends,
        ),
        locale: l10n.localeName,
        availableGestures: AvailableGestures.horizontalSwipe,
        selectedDayPredicate: (day) =>
            selectedDay != null && isSameDay(day, selectedDay),
        enabledDayPredicate: hasEntry,
        calendarStyle: const CalendarStyle(
          outsideDaysVisible: false,
          markersMaxCount: 0,
        ),
        calendarBuilders: CalendarBuilders<void>(
          defaultBuilder: (context, day, _) => _cell(day, accent, cellStyle),
          todayBuilder: (context, day, _) => _cell(day, accent, cellStyle),
          selectedBuilder: (context, day, _) => _cell(day, accent, cellStyle),
          disabledBuilder: (context, day, _) => _cell(day, accent, cellStyle),
          markerBuilder: (context, day, _) =>
              _marker(day, theme.colorScheme.pageGround, cellStyle),
        ),
        onDaySelected: (selected, _) => onDaySelected(
          DateTime.utc(selected.year, selected.month, selected.day),
        ),
        onPageChanged: (focused) =>
            onPageChanged(DateTime.utc(focused.year, focused.month, 1)),
      ),
    );
  }

  /// A day with nothing on it is drawn through the faded out-of-month path:
  /// it is inert, and a full-strength number reads as tappable. Today keeps
  /// its own styling either way.
  Widget _cell(DateTime day, Color accent, CalendarCellStyle cellStyle) {
    final isToday = isSameDay(day, today);
    return CalendarDayCell(
      day: day,
      isToday: isToday,
      isSelected: selectedDay != null && isSameDay(day, selectedDay),
      isOutside: !isToday && !hasEntry(day),
      isWeekend: CalendarWeekend.isWeekend(day),
      todayStyle: appearance.todayStyle,
      highlightWeekends: appearance.highlightWeekends,
      accent: accent,
      tint: tintFor?.call(day) ?? DayCellTint.empty,
      cellStyle: cellStyle,
      fastingNumberColor: fastingNumberColorFor?.call(day),
    );
  }

  /// [pageGround] is what a hollow marker sits on: every host lays the mini
  /// grid on the page ground. A cell [tintFor] washes moves that ground, so
  /// it is taken through `CalendarDayBars.groundOn` as the calendar page
  /// takes it; with no wash that answers the page ground unchanged.
  Widget _marker(DateTime day, Color pageGround, CalendarCellStyle cellStyle) {
    final bars = barsFor(day);
    if (bars == null || bars.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: FormMetrics.miniGridMarkerGap),
        child: CalendarDayBars(
          bars: bars,
          maxBars: maxBarsFor(appearance),
          style: appearance.markerStyle,
          ground: bars.any((bar) => bar.hollow)
              ? CalendarDayBars.groundOn(
                  pageGround,
                  tintFor?.call(day).wash,
                  cellStyle,
                )
              : null,
        ),
      ),
    );
  }
}
