import 'dart:ui' show Brightness;

import 'package:equatable/equatable.dart';
import 'package:flutter/painting.dart';

/// How the "today" cell is highlighted in the calendar grid.
enum CalendarTodayStyle {
  /// Soft accent-tinted circle behind the day number (default).
  tonal,

  /// Thin accent ring around the day number.
  ring,

  /// Solid accent circle, like the selected day.
  filled;

  /// Forward-compatible parsing: unknown/null values fall back to [tonal].
  static CalendarTodayStyle fromName(String? name) {
    for (final style in values) {
      if (style.name == name) return style;
    }
    return tonal;
  }
}

/// How per-day event markers are drawn in the calendar grid.
enum CalendarMarkerStyle {
  /// Stacked full-width colored bars (default).
  bars,

  /// A compact centered row of colored dots.
  dots;

  /// Forward-compatible parsing: unknown/null values fall back to [bars].
  static CalendarMarkerStyle fromName(String? name) {
    for (final style in values) {
      if (style.name == name) return style;
    }
    return bars;
  }
}

/// How the vertical rail along a day cell's left edge is drawn.
///
/// The rail is the calendar's second, **multi-source** presence channel: the
/// cell wash picks exactly one event per day by design, so a day carrying
/// three tracked commitments reads as one. The rail shows every one of them.
///
/// Off by default, like every other opt-in appearance option
/// (`eventTint`, `highlightWeekends`, `showWeekNumbers`).
enum DayRailStyle {
  /// No rail; the grid is exactly what it was before the feature existed.
  none,

  /// One unbroken bar in the cell's edge lane, banded by colour — one band
  /// per mark, plus the tint runner-up's half on days that carry one.
  line,

  /// Stacked small circles in their own inset lane, vertically centred. The
  /// only style that renders a missed mark hollow as well as faded.
  dot;

  /// Forward-compatible parsing: unknown/null values fall back to [none].
  static DayRailStyle fromName(String? name) {
    for (final style in values) {
      if (style.name == name) return style;
    }
    return none;
  }
}

/// Which end of the [DayRailStyle.line] rail the tint runner-up's band takes
/// on a day that carries both it and marks.
///
/// The two shares are **equal** whichever end is chosen — this setting moves
/// the split, it does not resize it — so the rail always answers "is this a
/// fasting day" and "what is on it" with the same weight, and only the reading
/// order changes.
///
/// Reachable only with the `line` rail on: `dot` keeps its own inset lane and
/// leaves the stripe to the cell, so it has no band to place.
enum DayRailBasePosition {
  /// Below the marks (default). Commitments lead, reading downward from the
  /// day number; the fast is the condition underneath them.
  bottom,

  /// Above the marks. Puts the day's standing condition first, which is what
  /// someone reading the calendar *for* the fast wants.
  top;

  /// Forward-compatible parsing: unknown/null values fall back to [bottom].
  static DayRailBasePosition fromName(String? name) {
    for (final position in values) {
      if (position.name == name) return position;
    }
    return bottom;
  }
}

/// How an occurrence the user marked as missed is drawn (**v26**).
///
/// Applies to the grid markers, the agenda and the timeline. The day summary
/// panel deliberately ignores this and always shows missed rows faded: it is
/// the surface the toggle lives on, and a row that vanished the moment it was
/// marked could never be un-marked.
enum CalendarMissedDisplay {
  /// Still drawn, dimmed to [CalendarColors.missedEventAlpha] (default). A
  /// mark the user just made should visibly do something, and hiding by
  /// default makes the first mark read as a delete.
  faded,

  /// Not drawn at all. A render-time filter only — the occurrence still
  /// occurs, still counts and still exports.
  hidden;

  /// Forward-compatible parsing: unknown/null values fall back to [faded].
  static CalendarMissedDisplay fromName(String? name) {
    for (final display in values) {
      if (display.name == name) return display;
    }
    return faded;
  }
}

/// Which tint source paints a day cell when more than one applies.
///
/// The cell has exactly one wash slot plus one thin edge stripe, so a day
/// that is both an event day and a fasting day has to resolve. Alpha-stacking
/// two washes was rejected: the blend is a third colour that belongs to
/// neither source, so the user can no longer attribute what they are seeing.
enum CalendarTintConflict {
  /// The event wins the wash; fasting contributes nothing (default). A dated
  /// event is more specific than a season-long fast.
  eventWins,

  /// The fasting wash wins; the event contributes nothing.
  fastingWins,

  /// The winner paints the wash, the runner-up paints the edge stripe — both
  /// signals stay identifiable.
  both;

  /// Forward-compatible parsing: unknown/null values fall back to [eventWins].
  static CalendarTintConflict fromName(String? name) {
    for (final conflict in values) {
      if (conflict.name == name) return conflict;
    }
    return eventWins;
  }
}

/// How the resolved day-cell wash is painted into the cell.
///
/// Purely paint-side: the wash colour and its priority alpha still come from
/// `CellTintResolver`, and every style here applies one **style-wide** constant
/// (or a gradient stop) to the colour it was handed — never a per-day strength
/// decision.
///
/// The choice is stored **per theme**, and that asymmetry is the whole reason
/// the setting exists. One alpha table serves both themes, but the same alpha
/// does not read the same on both grounds: over the dark surface a P1 wash
/// reads as a glow, while over the near-white light surface the identical alpha
/// lands as flat pastel paint, because the *chroma* step against a near-white
/// ground is far larger than against a near-black one even though the
/// luminance step is comparable. A single setting would force one theme to
/// carry the other's compromise.
enum CalendarCellStyle {
  /// The wash fills the cell evenly (default) — exactly what shipped before
  /// this setting existed, in both themes.
  solid,

  /// The wash fades in from transparent at the top to full strength at the
  /// bottom. Keeps the resolved alpha as its peak, so the priority ramp is
  /// untouched; the cell simply stops reading as a painted block.
  fade,

  /// A whisper of fill under a 1px border, both derived from the resolved
  /// wash by the scales in `CalendarColors`. The border carries the priority
  /// signal the near-invisible fill can no longer show.
  outline;

  /// Forward-compatible parsing: unknown/null values fall back to [solid].
  static CalendarCellStyle fromName(String? name) {
    for (final style in values) {
      if (style.name == name) return style;
    }
    return solid;
  }
}

/// First day of the calendar week.
enum CalendarWeekStart {
  monday(DateTime.monday),
  saturday(DateTime.saturday),
  sunday(DateTime.sunday);

  /// `DateTime.monday..sunday` constant for the anchor weekday, used to pick
  /// a localized label via `intl` without an ARB weekday matrix.
  final int weekday;

  const CalendarWeekStart(this.weekday);

  /// Forward-compatible parsing: unknown/null values fall back to [monday].
  static CalendarWeekStart fromName(String? name) {
    for (final start in values) {
      if (start.name == name) return start;
    }
    return monday;
  }
}

/// Bundle of every user-configurable calendar look & feel option.
///
/// Loaded once by the calendar page (and the calendar settings preview)
/// through `SettingsService.getCalendarAppearance()`; persisted as individual
/// settings keys so each option round-trips through backup independently.
class CalendarAppearance extends Equatable {
  final CalendarTodayStyle todayStyle;
  final CalendarMarkerStyle markerStyle;
  final CalendarWeekStart weekStart;

  /// Explicit ARGB accent for today/selected highlights, or `null` to follow
  /// the theme's primary color.
  final int? accentColorValue;

  /// Tint Saturday/Sunday day numbers. Off by default — the red numbers
  /// read as "something is wrong with these days" to users who don't want
  /// the emphasis; opting in is one switch away.
  final bool highlightWeekends;

  /// Show ISO week numbers along the left edge.
  final bool showWeekNumbers;

  /// Show the removable filter chips row above the grid while a grid filter
  /// is active. On by default since 2026-10-30: the row costs nothing until a
  /// filter is set, and then it is the one visible sign that a month is
  /// missing events because of a filter; the filter button's badge alone was
  /// too quiet for a first-time user.
  final bool showFilterChips;

  /// How many runs of saved-filter chips the Filters sheet draws above its
  /// rows; 0 draws none. A count of rows rather than of chips, because what
  /// costs the sheet is the height the chips take, and short names fit more
  /// to a run than long ones.
  final int savedFilterChipRows;

  /// Maximum bar/dot markers per day cell before the "+N" overflow chip.
  final int maxDayBars;

  /// Whether day-panel / agenda event rows mention the repeat pattern
  /// ("Daily", "Every 2 weeks", …) in their subtitle. On by default; turning
  /// it off declutters rows for people whose events are mostly timed
  /// routines, where the pattern reads as redundant next to the time.
  final bool showRecurrenceLabels;

  /// How occurrences marked as missed on a presence-tracking event are drawn.
  final CalendarMissedDisplay missedDisplay;

  /// Wash each day cell with its top event's colour, at a strength set by
  /// that event's priority. Off by default — it repaints most cells for
  /// anyone with a busy calendar and competes with the marker strip users
  /// already read, so it is opt-in like [highlightWeekends].
  final bool eventTint;

  /// Which tint source wins when a day carries more than one. Only reachable
  /// when [eventTint] is on.
  final CalendarTintConflict tintConflict;

  /// How the resolved wash is painted **in the light theme**.
  ///
  /// Separate from [cellStyleDark] because the same alpha is not the same
  /// wash on the two grounds: against the near-white light surface a wash
  /// shifts chroma far more than the identical alpha does against the dark
  /// one, so a strength that reads as a glow in dark mode reads as flat
  /// pastel paint here. Defaults to [CalendarCellStyle.solid], today's look.
  final CalendarCellStyle cellStyleLight;

  /// How the resolved wash is painted **in the dark theme**.
  ///
  /// Independent of [cellStyleLight] for the chroma reason above — softening
  /// the light grid must not also soften a dark grid the user is happy with.
  /// Defaults to [CalendarCellStyle.solid], today's look.
  final CalendarCellStyle cellStyleDark;

  /// How the left-edge rail is drawn, or [DayRailStyle.none] for no rail.
  ///
  /// Off by default, like every other opt-in appearance option. Turning it on
  /// also moves rail-eligible events out of the bottom marker strip, freeing
  /// [maxDayBars] slots — the second face of the same complaint.
  final DayRailStyle dayRailStyle;

  /// Maximum rail marks per day cell before the neutral overflow mark. The
  /// rail clamps this further against its measured height.
  final int maxDayRailMarks;

  /// Which end of the `line` rail the tint runner-up's band takes on a day
  /// that carries both it and marks. The two shares stay equal; this only
  /// moves the split.
  final DayRailBasePosition dayRailBasePosition;

  const CalendarAppearance({
    this.todayStyle = CalendarTodayStyle.tonal,
    this.markerStyle = CalendarMarkerStyle.bars,
    this.weekStart = CalendarWeekStart.monday,
    this.accentColorValue,
    this.highlightWeekends = false,
    this.showWeekNumbers = false,
    this.showFilterChips = true,
    this.savedFilterChipRows = 2,
    this.maxDayBars = 3,
    this.showRecurrenceLabels = true,
    this.missedDisplay = CalendarMissedDisplay.faded,
    this.eventTint = false,
    this.tintConflict = CalendarTintConflict.eventWins,
    this.cellStyleLight = CalendarCellStyle.solid,
    this.cellStyleDark = CalendarCellStyle.solid,
    this.dayRailStyle = DayRailStyle.none,
    this.maxDayRailMarks = 3,
    this.dayRailBasePosition = DayRailBasePosition.bottom,
  });

  /// The effective highlight accent: the user's custom color when set,
  /// otherwise [themePrimary].
  Color accentOr(Color themePrimary) {
    final value = accentColorValue;
    return value == null ? themePrimary : Color(value);
  }

  /// The cell style for [brightness]. One helper so no call site re-derives
  /// which of the two per-theme fields applies.
  CalendarCellStyle cellStyleFor(Brightness brightness) =>
      brightness == Brightness.dark ? cellStyleDark : cellStyleLight;

  CalendarAppearance copyWith({
    CalendarTodayStyle? todayStyle,
    CalendarMarkerStyle? markerStyle,
    CalendarWeekStart? weekStart,
    int? accentColorValue,
    bool clearAccentColor = false,
    bool? highlightWeekends,
    bool? showWeekNumbers,
    bool? showFilterChips,
    int? savedFilterChipRows,
    int? maxDayBars,
    bool? showRecurrenceLabels,
    CalendarMissedDisplay? missedDisplay,
    bool? eventTint,
    CalendarTintConflict? tintConflict,
    CalendarCellStyle? cellStyleLight,
    CalendarCellStyle? cellStyleDark,
    DayRailStyle? dayRailStyle,
    int? maxDayRailMarks,
    DayRailBasePosition? dayRailBasePosition,
  }) {
    return CalendarAppearance(
      todayStyle: todayStyle ?? this.todayStyle,
      markerStyle: markerStyle ?? this.markerStyle,
      weekStart: weekStart ?? this.weekStart,
      accentColorValue: clearAccentColor
          ? null
          : (accentColorValue ?? this.accentColorValue),
      highlightWeekends: highlightWeekends ?? this.highlightWeekends,
      showWeekNumbers: showWeekNumbers ?? this.showWeekNumbers,
      showFilterChips: showFilterChips ?? this.showFilterChips,
      savedFilterChipRows: savedFilterChipRows ?? this.savedFilterChipRows,
      maxDayBars: maxDayBars ?? this.maxDayBars,
      showRecurrenceLabels: showRecurrenceLabels ?? this.showRecurrenceLabels,
      missedDisplay: missedDisplay ?? this.missedDisplay,
      eventTint: eventTint ?? this.eventTint,
      tintConflict: tintConflict ?? this.tintConflict,
      cellStyleLight: cellStyleLight ?? this.cellStyleLight,
      cellStyleDark: cellStyleDark ?? this.cellStyleDark,
      dayRailStyle: dayRailStyle ?? this.dayRailStyle,
      maxDayRailMarks: maxDayRailMarks ?? this.maxDayRailMarks,
      dayRailBasePosition: dayRailBasePosition ?? this.dayRailBasePosition,
    );
  }

  @override
  List<Object?> get props => [
    todayStyle,
    markerStyle,
    weekStart,
    accentColorValue,
    highlightWeekends,
    showWeekNumbers,
    showFilterChips,
    savedFilterChipRows,
    maxDayBars,
    showRecurrenceLabels,
    missedDisplay,
    eventTint,
    tintConflict,
    cellStyleLight,
    cellStyleDark,
    dayRailStyle,
    maxDayRailMarks,
    dayRailBasePosition,
  ];
}
