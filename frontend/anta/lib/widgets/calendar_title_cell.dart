import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_cell_metrics.dart';
import '../constants/calendar_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/day_cell_tint.dart';
import '../models/day_rail_mark.dart';
import '../services/day_titles_resolver.dart';
import '../services/event_time_formatter.dart';
import '../utils/marker_contrast.dart';
import '../utils/single_line_width.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';
import 'calendar_day_rail.dart';
import 'click_areas.dart';
import 'form_sheet_presenter.dart';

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
///
/// "+1 more" never stands where the title it counts would: the [cap] gives way
/// by one, and the bars to the only event of a day.
@visibleForTesting
CalendarTitleFit fitCalendarTitles({
  required double rowHeight,
  required double line,
  required int events,
  required bool hasHoliday,
  required int bars,
  int? cap,
}) {
  if (events == 0) return (titles: 0, bars: bars);
  var room =
      rowHeight -
      CalendarCellMetrics.contentTop -
      CalendarCellMetrics.contentBottom -
      (hasHoliday ? line + CalendarCellMetrics.holidayGap : 0) -
      bars * CalendarCellMetrics.bottomBarRoom;
  final chip = line + CalendarCellMetrics.chipPadding;
  const gap = CalendarCellMetrics.chipGap;
  while (room < (events == 1 ? chip : line) && bars > 0) {
    bars--;
    room += CalendarCellMetrics.bottomBarRoom;
  }
  if ((cap == null || events <= cap + 1) &&
      events * chip + (events - 1) * gap <= room) {
    return (titles: events, bars: bars);
  }
  final beside = ((room - line) / (chip + gap)).floor();
  return (
    titles: beside.clamp(0, math.min(cap ?? events, events - 1)),
    bars: bars,
  );
}

/// What the cells of a page draw alike, resolved once per build of the grid:
/// a page has up to 42 of them.
///
/// Equal to the next build's where nothing of it changed, for the grid keeps a
/// cell by it: a field that [props] forgets leaves the cells in the old look.
class CalendarTitleLook extends Equatable {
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
    required this.focusLine,
    required this.weekendNumber,
    required this.number,
    required this.numberScaler,
    required this.title,
    required this.missedTitle,
    required this.holiday,
    required this.more,
    required this.moreWords,
    required this.moreDigits,
  });

  /// [cellWidth] is that of every cell of the page, [cap] the most titles a
  /// day has whatever its row holds, and [weekendNumber] what the appearance
  /// colours a weekend's number, if it does. [ground] is the page's own where
  /// the grid does not stand on the scheme's surface: the contrast rules of the
  /// cells measure against it.
  factory CalendarTitleLook.of(
    BuildContext context, {
    required CalendarAppearance appearance,
    required CalendarCellStyle cellStyle,
    required Color accent,
    required Color? weekendNumber,
    required double cellWidth,
    required int? cap,
    Color? ground,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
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
      line: CalendarCellMetrics.lineHeight(scaler),
      cap: cap,
      insetStart: insetStart,
      railStyle: appearance.dayRailStyle,
      railBasePosition: appearance.dayRailBasePosition,
      maxRailMarks: appearance.maxDayRailMarks,
      todayStyle: appearance.todayStyle,
      cellStyle: cellStyle,
      surface: ground ?? scheme.surface,
      onSurface: scheme.onSurface,
      hairline: BorderSide(
        color: scheme.rowDivider,
        width: ShellMetrics.columnHairline,
      ),
      accent: accent,
      focusLine: scheme.primary,
      weekendNumber: weekendNumber,
      number: theme.textTheme.bodyMedium!.copyWith(
        fontSize: CalendarCellMetrics.numberSize,
        height: 1,
        color: scheme.onSurface,
      ),
      numberScaler: scaler.clamp(
        maxScaleFactor: CalendarCellMetrics.numberMaxTextScale,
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
  final Color focusLine;
  final Color? weekendNumber;

  final TextStyle number;
  final TextScaler numberScaler;
  final TextStyle title;
  final TextStyle missedTitle;
  final TextStyle holiday;
  final TextStyle more;

  final String Function(int count) moreWords;

  /// The digits of the longest count the cells have room for in words.
  final int moreDigits;

  @override
  List<Object?> get props => [
    line,
    cap,
    insetStart,
    railStyle,
    railBasePosition,
    maxRailMarks,
    todayStyle,
    cellStyle,
    surface,
    onSurface,
    hairline,
    accent,
    focusLine,
    weekendNumber,
    number,
    numberScaler,
    title,
    missedTitle,
    holiday,
    more,
    moreWords,
    moreDigits,
  ];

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
    this.hasLine = false,
    required this.isOutside,
    required this.isWeekend,
    required this.isFirstColumn,
    this.tint = DayCellTint.empty,
    this.fastingNumberColor,
    this.railMarks = const [],
    this.railLabel,
    required this.onEventPressed,
    this.onEventMenu,
    required this.onMorePressed,
  });

  /// A click on an event's name, and on "+N more". Anywhere else in the cell
  /// the click is the package's, which selects the day. The name's own context
  /// goes with it, for its details to stand beside.
  final void Function(CalendarEvent event, BuildContext anchor) onEventPressed;
  final VoidCallback onMorePressed;

  /// A right click on an event's name, with where it was. Anywhere else in the
  /// cell it is for whoever draws the cell.
  final void Function(CalendarEvent event, Offset at)? onEventMenu;

  final DateTime day;
  final CalendarTitleLook look;
  final DayTitles content;
  final double rowHeight;

  final bool isToday;
  final bool isSelected;

  /// Whether the day shows that it has the keys. One that is not selected has
  /// the line alone: the wash says selected.
  final bool hasLine;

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
  static final BorderRadius _chipShape = BorderRadius.circular(
    CalendarCellMetrics.chipRadius,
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

  /// What a chip and the number lie on, for a mark that is an outline alone
  /// and for a number in a colour of its own.
  Color get _ground {
    final wash = tint.wash;
    final ground = CalendarDayBars.groundOn(
      look.surface,
      wash == null ? null : _fadeGround(wash),
      look.cellStyle,
    );
    return isSelected ? Color.alphaBlend(_selection, ground) : ground;
  }

  /// Stronger under the line of the keys, but not over a tint: an event's ground
  /// on all three leaves its name less than 4.5 : 1.
  Color get _selection => look.accent.withValues(
    alpha: hasLine && tint.wash == null
        ? CalendarCellMetrics.focusedWash
        : CalendarCellMetrics.selectedWash,
  );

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
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      // The day's own node, the package's, is told that it is the one.
      selected: isSelected ? true : null,
      // It keeps the pointer while a title has it: they lie inside it.
      child: _PointerArea(
        builder: (context, pointer) => _cell(context, l10n, fit, bars, pointer),
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    AppLocalizations l10n,
    CalendarTitleFit fit,
    int bars,
    _Pointer pointer,
  ) {
    final count = content.titles.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        _cellGround(isHovered: pointer != _Pointer.away),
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
                if (content.holiday case final holiday?) _holiday(holiday),
                for (final title in content.titles.take(fit.titles))
                  _event(context, l10n, title),
                if (count > fit.titles) _more(l10n, count - fit.titles),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cellGround({required bool isHovered}) {
    Widget? marks;
    if (isSelected || hasLine) {
      marks = DecoratedBox(
        decoration: BoxDecoration(
          color: isSelected ? _selection : null,
          borderRadius: _shape,
          border: hasLine
              ? Border.all(
                  color: look.focusLine,
                  width: ShellMetrics.focusRingWidth,
                )
              : Border.all(
                  color: MarkerContrast.atLeast(look.accent, _ground),
                  width: CalendarCellMetrics.selectedLine,
                ),
        ),
      );
    }
    if (isHovered) {
      marks = DecoratedBox(
        decoration: BoxDecoration(
          color: look.onSurface.withValues(
            alpha: CalendarCellMetrics.cellHover,
          ),
          borderRadius: _shape,
        ),
        child: marks ?? const SizedBox.expand(),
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

  /// [color] as it is drawn on [ground], and no paler than a text may be.
  static Color _readable(Color color, Color ground) => MarkerContrast.atLeast(
    Color.alphaBlend(color, ground),
    ground,
    ratio: MarkerContrast.textMinContrastRatio,
  );

  Color get _numberColor {
    final accent = look.accent;
    // Today's number is part of its mark and keeps its strength with it.
    if (isToday) {
      return switch (look.todayStyle) {
        CalendarTodayStyle.tonal => _readable(
          accent,
          Color.alphaBlend(_todayDisc, _ground),
        ),
        CalendarTodayStyle.ring => _readable(accent, _ground),
        CalendarTodayStyle.filled => _onDisc,
      };
    }
    final own = isSelected
        ? null
        : fastingNumberColor ?? (isWeekend ? look.weekendNumber : null);
    return own == null
        ? _fadeText(look.onSurface)
        : _readable(_fadeText(own), _ground);
  }

  Color get _todayDisc =>
      look.accent.withValues(alpha: CalendarCellMetrics.todayTonalWash);

  /// White on the filled disc where white can be read, else black: of the two
  /// one always can, and the phone's estimate leaves white on a middling accent
  /// at 3 : 1.
  Color get _onDisc {
    final white = MarkerContrast.contrastRatio(
      1,
      MarkerContrast.luminanceOf(look.accent),
    );
    return white >= MarkerContrast.textMinContrastRatio
        ? Colors.white
        : Colors.black;
  }

  Widget _number() {
    final accent = look.accent;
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
                color: _todayDisc,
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
        textScaler: look.numberScaler,
        style: look.number.copyWith(
          color: _numberColor,
          fontWeight: isToday || isSelected || fastingNumberColor != null
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    );
  }

  /// What the pointer lays over a target, or null.
  Color? _overlay(_Pointer pointer) => switch (pointer) {
    _Pointer.away => null,
    _Pointer.over => look.onSurface.withValues(
      alpha: CalendarCellMetrics.targetHover,
    ),
    _Pointer.pressed => look.onSurface.withValues(
      alpha: CalendarCellMetrics.targetPressed,
    ),
  };

  /// Its name, cut at the end of the cell and whole in the tooltip. It is no
  /// target: a click on it selects the day.
  Widget _holiday(String name) => Padding(
    padding: const EdgeInsetsDirectional.only(
      start: CalendarCellMetrics.textInset,
      bottom: CalendarCellMetrics.holidayGap,
    ),
    child: Semantics(
      container: true,
      label: name,
      excludeSemantics: true,
      child: _PointerArea(
        tooltip: name,
        builder: (_, _) => SizedBox(
          height: look.line,
          child: _text(name, _textOn(look.holiday)),
        ),
      ),
    ),
  );

  Widget _more(AppLocalizations l10n, int count) => Semantics(
    container: true,
    button: true,
    identifier: SemanticsIds.calendarMoreEvents(day),
    // In words where the cell has room for the number alone.
    label: l10n.calendarMoreEvents(count),
    onTap: onMorePressed,
    excludeSemantics: true,
    child: _PointerArea(
      onTap: onMorePressed,
      builder: (_, pointer) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _chipShape,
          color: _overlay(pointer),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: CalendarCellMetrics.textInset,
          ),
          child: SizedBox(
            height: look.line,
            child: _text(look.moreLabel(count), _textOn(look.more)),
          ),
        ),
      ),
    ),
  );

  Text _text(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  /// An event's chip as the button it is, the gap under it included: at the
  /// Mac's smallest a target would be 28 high, and the same event is a whole
  /// card in the day column.
  Widget _event(BuildContext context, AppLocalizations l10n, DayTitle title) {
    final event = title.event;
    final time = event.time;
    final when = time == null
        ? l10n.eventAllDay
        : EventTimeFormatter.formatRangeOfContext(time, context);
    final words = '${event.title}, $when';
    final partner = title.partnerLabel;
    return FormSheetAnchor(
      key: ValueKey(event.id),
      builder: (anchor, isOpen) {
        void open() => onEventPressed(event, anchor);
        return Semantics(
          container: true,
          button: true,
          identifier: SemanticsIds.calendarTitle(event.id, day),
          label: [
            title.missed ? l10n.calendarRailMarkMissedLabel(words) : words,
            ?partner,
          ].join(', '),
          onTap: open,
          excludeSemantics: true,
          child: SecondaryClickArea(
            onPressed: switch (onEventMenu) {
              final onMenu? => (at) => onMenu(event, at),
              null => null,
            },
            child: _PointerArea(
              onTap: open,
              tooltip: [event.title, when, ?partner].join('\n'),
              builder: (_, pointer) => Padding(
                padding: const EdgeInsets.only(
                  bottom: CalendarCellMetrics.chipGap,
                ),
                child: _chip(title, _overlay(pointer), isOpen: isOpen),
              ),
            ),
          ),
        );
      },
    );
  }

  /// [isOpen] is whether the event's details stand beside it.
  Widget _chip(DayTitle title, Color? overlay, {required bool isOpen}) {
    final missed = title.missed;
    final isAllDay = title.event.allDay;
    final outline = title.hollow
        ? Border.all(
            color: _fadeGround(MarkerContrast.atLeast(title.color, _ground)),
            width: CalendarCellMetrics.hollowStroke,
          )
        : null;
    final ground = !isAllDay || title.hollow
        ? null
        : _fadeGround(
            title.color.withValues(
              alpha:
                  (tint.wash == null
                      ? CalendarCellMetrics.allDayGround
                      : CalendarCellMetrics.allDayGroundOnTint) *
                  (missed ? CalendarCellMetrics.missedGroundScale : 1),
            ),
          );
    // In a neighbouring month's day too it is whole: it says which one the
    // details are of.
    final openLine = isOpen
        ? Border.all(
            color: MarkerContrast.atLeastOnAll(title.color, [
              _ground,
              if (ground != null) Color.alphaBlend(ground, _ground),
            ]),
            width: CalendarCellMetrics.openStroke,
          )
        : null;
    return SizedBox(
      height: look.line + CalendarCellMetrics.chipPadding,
      // Not a `Container`, which would inset the title by the outline.
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _chipShape,
          border: openLine ?? (isAllDay ? outline : null),
          color: overlay == null || ground == null
              ? overlay ?? ground
              : Color.alphaBlend(overlay, ground),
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
            // Or the line round an open chip would cross the end of its name.
            const SizedBox(width: CalendarCellMetrics.stripeGap),
          ],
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

/// Where the pointer is to a [_PointerArea].
enum _Pointer { away, over, pressed }

/// The part of a cell that answers the pointer: the whole of it, or one line.
///
/// Not an `InkWell`: that is a stop for Tab, and the grid is one stop in all;
/// and a page has up to 168 of these. For the same reason the tooltip is
/// mounted only under the pointer, where its wait then starts.
class _PointerArea extends StatefulWidget {
  const _PointerArea({this.onTap, this.tooltip, required this.builder});

  /// Null for what only shows that the pointer is there: a click on it goes
  /// to what lies round it.
  final VoidCallback? onTap;

  final String? tooltip;
  final Widget Function(BuildContext context, _Pointer pointer) builder;

  @override
  State<_PointerArea> createState() => _PointerAreaState();
}

class _PointerAreaState extends State<_PointerArea> {
  bool _isOver = false;
  bool _isPressed = false;

  void _press(bool isPressed) => setState(() => _isPressed = isPressed);

  /// A button held down is a click where it is let go, however late: at half a
  /// second the package's own long press would otherwise have it, and pick the
  /// day.
  void _letGo(LongPressEndDetails details) {
    _press(false);
    if (context.size!.contains(details.localPosition)) widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    var child = widget.builder(context, switch ((_isPressed, _isOver)) {
      (true, _) => _Pointer.pressed,
      (_, true) => _Pointer.over,
      _ => _Pointer.away,
    });
    if (_isOver) {
      if (widget.tooltip case final tooltip?) {
        child = Tooltip(
          message: tooltip,
          excludeFromSemantics: true,
          child: child,
        );
      }
    }
    if (onTap != null) {
      child = Listener(
        // A page or a sheet that opens under a held button cancels the press,
        // of which a long press that has begun tells nobody.
        onPointerCancel: (_) {
          if (mounted) _press(false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onLongPressStart: (_) => _press(true),
          onLongPressEnd: _letGo,
          child: child,
        ),
      );
    }
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isOver = true),
      onExit: (_) => setState(() => _isOver = false),
      child: child,
    );
  }
}
