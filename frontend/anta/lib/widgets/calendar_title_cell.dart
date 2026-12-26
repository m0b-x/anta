import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_cell_metrics.dart';
import '../constants/calendar_colors.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/day_cell_tint.dart';
import '../models/day_rail_mark.dart';
import '../services/day_titles_resolver.dart';
import '../utils/marker_contrast.dart';
import '../utils/single_line_width.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';
import 'calendar_day_rail.dart';

/// What of a day a row has room for: the first [titles] of its events, with
/// "+N more" for the rest, over [bars] of its bars.
typedef CalendarTitleFit = ({int titles, int bars});

/// How many of a day's [events] a row of [rowHeight] names, [line] being the
/// height of its text.
///
/// Titles go from the end into "+N more", which may stand without one over it;
/// the number, the holiday's line and the bars stay. In the lowest rows there
/// are, where a holiday, "+N more" and two bars are 6 more than the row has,
/// it is the bars that go: the count is all that says the day has events.
@visibleForTesting
CalendarTitleFit fitCalendarTitles({
  required double rowHeight,
  required double line,
  required int events,
  required bool hasHoliday,
  required int bars,
  int? cap,
}) {
  final chip = line + CalendarCellMetrics.chipPadding;
  var room =
      rowHeight -
      CalendarCellMetrics.contentTop -
      CalendarCellMetrics.contentBottom -
      (hasHoliday ? line + CalendarCellMetrics.holidayGap : 0) -
      bars * CalendarCellMetrics.bottomBarRoom;
  if (events == 0) return (titles: 0, bars: bars);
  final most = math.min(events, cap ?? events);
  if (most == events &&
      events * chip + (events - 1) * CalendarCellMetrics.chipGap <= room) {
    return (titles: events, bars: bars);
  }
  while (room < line && bars > 0) {
    bars--;
    room += CalendarCellMetrics.bottomBarRoom;
  }
  final beside = ((room - line) / (chip + CalendarCellMetrics.chipGap)).floor();
  return (titles: beside.clamp(0, math.min(most, events - 1)), bars: bars);
}

/// What the cells of a page draw alike, resolved once per build of the grid:
/// a page has up to 42 of them.
class CalendarTitleLook {
  const CalendarTitleLook._({
    required this.line,
    required this.cap,
    required this.insetStart,
    required this.railStyle,
    required this.railBasePosition,
    required this.maxRailMarks,
    required this.todayStyle,
    required this.cellStyle,
    required this.surface,
    required this.onSurface,
    required this.hairline,
    required this.accent,
    required this.weekendNumber,
    required this.number,
    required this.title,
    required this.missedTitle,
    required this.holiday,
    required this.more,
    required this.moreWords,
    required this.moreDigits,
  });

  /// [cellWidth] is that of every cell of the page, [cap] the most titles a
  /// day has whatever its row holds, and [weekendNumber] what the appearance
  /// colours a weekend's number, if it does.
  factory CalendarTitleLook.of(
    BuildContext context, {
    required CalendarAppearance appearance,
    required CalendarCellStyle cellStyle,
    required Color accent,
    required Color? weekendNumber,
    required double cellWidth,
    required int? cap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme.bodySmall!.copyWith(
      fontSize: CalendarCellMetrics.textSize,
      height: CalendarCellMetrics.textHeight,
      letterSpacing: 0,
      color: scheme.onSurface,
    );
    final title = text.copyWith(fontWeight: FontWeight.w500);
    final more = title.copyWith(color: scheme.onSurfaceVariant);
    final l10n = AppLocalizations.of(context)!;
    final insetStart = switch (appearance.dayRailStyle) {
      DayRailStyle.none => CalendarCellMetrics.inset,
      DayRailStyle.line => CalendarCellMetrics.insetLineRail,
      DayRailStyle.dot => CalendarCellMetrics.insetDotRail,
    };
    final moreRoom =
        cellWidth -
        insetStart -
        CalendarCellMetrics.inset -
        CalendarCellMetrics.textInset;
    return CalendarTitleLook._(
      line: CalendarCellMetrics.lineHeight(MediaQuery.textScalerOf(context)),
      cap: cap,
      insetStart: insetStart,
      railStyle: appearance.dayRailStyle,
      railBasePosition: appearance.dayRailBasePosition,
      maxRailMarks: appearance.maxDayRailMarks,
      todayStyle: appearance.todayStyle,
      cellStyle: cellStyle,
      surface: scheme.surface,
      onSurface: scheme.onSurface,
      hairline: BorderSide(
        color: scheme.rowDivider,
        width: ShellMetrics.columnHairline,
      ),
      accent: accent,
      weekendNumber: weekendNumber,
      number: theme.textTheme.bodyMedium!.copyWith(
        fontSize: CalendarCellMetrics.numberSize,
        height: 1,
        color: scheme.onSurface,
      ),
      title: title,
      missedTitle: title.copyWith(
        color: scheme.onSurfaceVariant,
        decoration: TextDecoration.lineThrough,
      ),
      holiday: text.copyWith(color: scheme.tertiary),
      more: more,
      moreWords: l10n.calendarMoreEvents,
      moreDigits: _moreWidths(
        context,
        l10n,
        more,
      ).takeWhile((width) => width <= moreRoom).length,
    );
  }

  /// One line of the cells' text.
  final double line;

  final int? cap;
  final double insetStart;

  final DayRailStyle railStyle;
  final DayRailBasePosition railBasePosition;
  final int maxRailMarks;
  final CalendarTodayStyle todayStyle;
  final CalendarCellStyle cellStyle;

  final Color surface;
  final Color onSurface;
  final BorderSide hairline;
  final Color accent;
  final Color? weekendNumber;

  final TextStyle number;
  final TextStyle title;
  final TextStyle missedTitle;
  final TextStyle holiday;
  final TextStyle more;

  final String Function(int count) moreWords;

  /// The digits of the longest count the cells have room for in words.
  final int moreDigits;

  /// "+N more", or "+N" where the words would be cut.
  String moreLabel(int count) =>
      '$count'.length <= moreDigits ? moreWords(count) : '+$count';

  /// The widths of "+N more" for a count of one digit and of two, with what
  /// they were measured on: the grid is built many times as a page turns, and
  /// a word is laid out for none of them. One entry, for there is one grid.
  static ({String locale, TextScaler scaler, bool isBold, TextStyle style})?
  _widthInputs;
  static List<double> _widths = const [];

  static List<double> _moreWidths(
    BuildContext context,
    AppLocalizations l10n,
    TextStyle style,
  ) {
    final inputs = (
      locale: l10n.localeName,
      scaler: MediaQuery.textScalerOf(context),
      isBold: MediaQuery.boldTextOf(context),
      style: style,
    );
    if (inputs == _widthInputs) return _widths;
    _widthInputs = inputs;
    // The widest digit, where they are not all as wide.
    return _widths = [
      for (final count in const [8, 88])
        singleLineWidth(context, l10n.calendarMoreEvents(count), style),
    ];
  }

  /// The day rail's lane in a row of [rowHeight]. The dots' is what the bars
  /// at the cell's bottom, which cross it, leave.
  double railHeight(double rowHeight) => math.min(
    CalendarCellMetrics.railMaxHeight,
    rowHeight -
        CalendarCellMetrics.railRowInset -
        (railStyle == DayRailStyle.dot
            ? CalendarCellMetrics.maxBottomBars *
                  CalendarCellMetrics.bottomBarRoom
            : 0),
  );
}

/// A day of the Mac Calendar's grid where its cells are wide and high enough
/// to say what is on it: the number at the top end, then the holiday, the
/// events by name and "+N more", and fasting and the day's money as bars at
/// the bottom (`docs/macos-calendar-spec.md` §4 and §5).
///
/// The page draws these in all its cells or `CalendarDayCell` with its bars in
/// all of them. This one is the whole cell, number and all, where the phone's
/// is two widgets the package stacks: the package tells a cell's builder less
/// than all of whether the day lies on a neighbouring month's page, and with
/// one widget the number and what is under it cannot answer it apart.
class CalendarTitleCell extends StatelessWidget {
  const CalendarTitleCell({
    super.key,
    required this.day,
    required this.look,
    required this.content,
    required this.rowHeight,
    required this.isToday,
    required this.isSelected,
    required this.isOutside,
    required this.isWeekend,
    required this.isFirstColumn,
    this.tint = DayCellTint.empty,
    this.fastingNumberColor,
    this.railMarks = const [],
    this.railLabel,
  });

  final DateTime day;
  final CalendarTitleLook look;
  final DayTitles content;
  final double rowHeight;

  final bool isToday;
  final bool isSelected;

  /// Whether the day belongs to another month than its page's. What stands in
  /// the cell then fades; the selection and today keep their marks.
  final bool isOutside;

  final bool isWeekend;
  final bool isFirstColumn;
  final DayCellTint tint;
  final Color? fastingNumberColor;
  final List<DayRailMark> railMarks;

  /// Spoken with the bars, as on the phone.
  final String? railLabel;

  static final BorderRadius _shape = BorderRadius.circular(
    CalendarCellMetrics.cellRadius,
  );

  Color _fadeText(Color color) => isOutside
      ? color.withValues(alpha: color.a * CalendarCellMetrics.outsideTextAlpha)
      : color;

  Color _fadeGround(Color color) => isOutside
      ? color.withValues(alpha: color.a * CalendarDayCell.outsideAlpha)
      : color;

  /// On a wash, and faded, a text in a colour of its own falls under 4.5 : 1:
  /// there it is written in the colour of the titles.
  TextStyle _textOn(TextStyle style) => style.copyWith(
    color: _fadeText(
      tint.wash == null && !isOutside ? style.color! : look.onSurface,
    ),
  );

  /// What a chip lies on, for a mark that is an outline alone.
  Color get _ground {
    final ground = CalendarDayBars.groundOn(
      look.surface,
      tint.wash,
      look.cellStyle,
    );
    return isSelected ? Color.alphaBlend(_selection, ground) : ground;
  }

  Color get _selection =>
      look.accent.withValues(alpha: CalendarCellMetrics.selectedWash);

  @override
  Widget build(BuildContext context) {
    final count = content.titles.length;
    final bars = math.min(
      content.bars.length,
      CalendarCellMetrics.maxBottomBars,
    );
    final fit = fitCalendarTitles(
      rowHeight: rowHeight,
      line: look.line,
      events: count,
      hasHoliday: content.holiday != null,
      bars: bars,
      cap: look.cap,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        _cellGround(),
        ..._rail(),
        PositionedDirectional(
          top: CalendarCellMetrics.inset,
          end: CalendarCellMetrics.inset,
          child: ExcludeSemantics(child: _number()),
        ),
        if (bars > 0 || railLabel != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: CalendarCellMetrics.inset),
              child: CalendarDayBars(
                bars: content.bars,
                maxBars: fit.bars,
                countsHidden: false,
                opacity: isOutside ? CalendarDayCell.outsideAlpha : 1,
                railLabel: railLabel,
              ),
            ),
          ),
        if (count > 0 || content.holiday != null)
          PositionedDirectional(
            top: CalendarCellMetrics.contentTop,
            start: look.insetStart,
            end: CalendarCellMetrics.inset,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (content.holiday case final holiday?)
                  _line(
                    holiday,
                    _textOn(look.holiday),
                    gap: CalendarCellMetrics.holidayGap,
                  ),
                for (final title in content.titles.take(fit.titles))
                  _chip(title),
                if (count > fit.titles)
                  _line(look.moreLabel(count - fit.titles), _textOn(look.more)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cellGround() {
    Widget? marks;
    if (isSelected) {
      marks = DecoratedBox(
        decoration: BoxDecoration(
          color: _selection,
          borderRadius: _shape,
          border: Border.all(
            color: MarkerContrast.atLeast(look.accent, _ground),
            width: CalendarCellMetrics.selectedLine,
          ),
        ),
      );
    }
    if (tint.wash case final wash?) {
      marks = DecoratedBox(
        decoration: _tint(_fadeGround(wash)),
        child: marks ?? const SizedBox.expand(),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(
          top: look.hairline,
          start: isFirstColumn ? BorderSide.none : look.hairline,
        ),
      ),
      child: marks == null
          ? null
          : Padding(
              padding: const EdgeInsets.all(CalendarCellMetrics.cellMargin),
              child: marks,
            ),
    );
  }

  /// The three styles of `CalendarDayCell`, on this cell's shape.
  BoxDecoration _tint(Color wash) => switch (look.cellStyle) {
    CalendarCellStyle.solid => BoxDecoration(color: wash, borderRadius: _shape),
    CalendarCellStyle.fade => BoxDecoration(
      borderRadius: _shape,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [wash.withValues(alpha: 0), wash],
        stops: const [CalendarCellMetrics.fadeTintStart, 1],
      ),
    ),
    CalendarCellStyle.outline => BoxDecoration(
      color: wash.withValues(
        alpha: wash.a * CalendarColors.outlineStyleWashScale,
      ),
      borderRadius: _shape,
      border: Border.all(
        color: wash.withValues(
          alpha: (wash.a * CalendarColors.outlineStyleBorderScale).clamp(
            0.0,
            1.0,
          ),
        ),
      ),
    ),
  };

  /// The rail, and the stripe of the tint that lost the wash: in the rail's
  /// lane with its marks where the rail is a line, else alone in it.
  List<Widget> _rail() {
    final edge = tint.edge;
    final isLine = look.railStyle == DayRailStyle.line;
    final height = look.railHeight(rowHeight);
    return [
      if (edge != null && !isLine)
        PositionedDirectional(
          start: CalendarDayCell.edgeLaneLeft,
          top: CalendarDayCell.edgeLaneInset,
          width: CalendarDayCell.edgeLaneWidth,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _fadeGround(edge),
              borderRadius: BorderRadius.circular(
                CalendarDayCell.edgeLaneWidth / 2,
              ),
            ),
          ),
        ),
      if (look.railStyle != DayRailStyle.none &&
          (railMarks.isNotEmpty || (isLine && edge != null)))
        PositionedDirectional(
          start: isLine
              ? CalendarDayCell.edgeLaneLeft
              : CalendarDayCell.railLeft,
          top: CalendarDayCell.edgeLaneInset,
          width: CalendarDayRail.railWidth(look.railStyle),
          height: height,
          child: CalendarDayRail(
            marks: railMarks,
            style: look.railStyle,
            maxMarks: look.maxRailMarks,
            height: height,
            baseColor: isLine ? edge : null,
            basePosition: look.railBasePosition,
            opacity: isOutside ? CalendarDayCell.outsideAlpha : 1,
          ),
        ),
    ];
  }

  Widget _number() {
    final accent = look.accent;
    final fasting = fastingNumberColor;
    // Today's number is part of its mark and keeps its strength with it.
    final color = isToday
        ? switch (look.todayStyle) {
            CalendarTodayStyle.tonal || CalendarTodayStyle.ring => accent,
            CalendarTodayStyle.filled =>
              ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
                  ? Colors.white
                  : Colors.black87,
          }
        : _fadeText(
            isSelected
                ? look.onSurface
                : fasting ??
                      (isWeekend ? look.weekendNumber : null) ??
                      look.onSurface,
          );
    return Container(
      height: CalendarCellMetrics.numberBox,
      constraints: const BoxConstraints(
        minWidth: CalendarCellMetrics.numberBox,
      ),
      alignment: Alignment.center,
      decoration: !isToday
          ? null
          : switch (look.todayStyle) {
              CalendarTodayStyle.tonal => BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(
                  alpha: CalendarCellMetrics.todayTonalWash,
                ),
              ),
              CalendarTodayStyle.ring => BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent,
                  width: CalendarCellMetrics.todayRingWidth,
                ),
              ),
              CalendarTodayStyle.filled => BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
              ),
            },
      child: Text(
        '${day.day}',
        maxLines: 1,
        softWrap: false,
        style: look.number.copyWith(
          color: color,
          fontWeight: isToday || isSelected || fasting != null
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    );
  }

  /// A line of text that is no chip.
  Widget _line(String text, TextStyle style, {double gap = 0}) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: CalendarCellMetrics.textInset,
      bottom: gap,
    ),
    child: SizedBox(height: look.line, child: _text(text, style)),
  );

  Text _text(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  Widget _chip(DayTitle title) {
    final missed = title.missed;
    final outline = title.hollow
        ? Border.all(
            color: _fadeGround(MarkerContrast.atLeast(title.color, _ground)),
            width: CalendarCellMetrics.hollowStroke,
          )
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: CalendarCellMetrics.chipGap),
      child: SizedBox(
        height: look.line + CalendarCellMetrics.chipPadding,
        // Not a `Container`, which would inset the title by the outline.
        child: DecoratedBox(
          decoration: !title.event.allDay
              ? const BoxDecoration()
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    CalendarCellMetrics.chipRadius,
                  ),
                  border: outline,
                  color: title.hollow
                      ? null
                      : _fadeGround(
                          title.color.withValues(
                            alpha:
                                CalendarCellMetrics.allDayGround *
                                (missed
                                    ? CalendarCellMetrics.missedGroundScale
                                    : 1),
                          ),
                        ),
                ),
          child: Row(
            children: [
              const SizedBox(width: CalendarCellMetrics.stripeGap),
              _stripe(title, outline),
              const SizedBox(width: CalendarCellMetrics.stripeGap),
              Expanded(
                child: _text(
                  title.event.title,
                  missed
                      ? _textOn(look.missedTitle)
                      : look.title.copyWith(color: _fadeText(look.onSurface)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stripe(DayTitle title, Border? outline) {
    final color = title.color;
    return Container(
      width: CalendarCellMetrics.stripeWidth,
      height: CalendarCellMetrics.stripeHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          CalendarCellMetrics.stripeWidth / 2,
        ),
        color: title.hollow
            ? null
            : _fadeGround(
                title.missed
                    ? color.withValues(alpha: CalendarColors.missedEventAlpha)
                    : color,
              ),
        border:
            outline ??
            MarkerContrast.outlineFor(
              color,
              surfaceLuminance: MarkerContrast.luminanceOf(look.surface),
              outlineColor: _fadeGround(
                look.onSurface.withValues(
                  alpha: CalendarCellMetrics.stripeOutline,
                ),
              ),
            ),
      ),
    );
  }
}
