import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_weekend.dart';
import '../constants/picker_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/settings_keys.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/date_range.dart';
import '../services/settings_service.dart';
import '../utils/calendar_days_of_week.dart';
import '../utils/calendar_week_start.dart';
import '../utils/date_span_label.dart';
import '../utils/date_stamp.dart';
import '../utils/second_click.dart';
import 'agenda_period_nav.dart';
import 'automation_id.dart';
import 'calendar_day_bars.dart';
import 'calendar_day_cell.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'legacy_material_scope.dart';
import 'month_dot_matrix.dart';
import 'month_year_picker_sheet.dart';
import 'picker_cell.dart';
import 'ready_cue.dart';
import 'year_month_tile.dart';

/// How many days a single [CalendarDatePickerSheet] pass may return.
/// [range] returns one contiguous span — the overview's period and the
/// agenda's custom range — rather than a set of separate days.
enum CalendarDatePickerMode { single, multi, range }

/// The three views multi mode offers over one date set: the month grid where
/// days are picked, a year of dot-matrix tiles for seeing and travelling,
/// and the ordered list for reviewing and removing.
enum CalendarDatePickerView { month, year, list }

/// The two sides of [CalendarDatePickerSheet.pickOneOrSeveral]'s switch: a
/// tap that answers one day, or multi mode's set confirmed with Save.
enum _DateCount { one, several }

/// Looks up the markers to draw on a picker day. Callers hand in the
/// calendar's own memoized per-day lookup, so the picker shows what is
/// already scheduled without issuing a single extra query. Return an empty
/// list for "nothing on this day".
typedef PickerDayLoad = int Function(DateTime day);

/// In-app calendar for picking one or several dates.
///
/// Replaces `showDatePicker` inside the event editor so date entry happens on
/// the same grid the rest of the app uses — same week start, same accent, same
/// today style, all sourced from [CalendarAppearance]. In [CalendarDatePickerMode.multi]
/// a whole availability set is built in one pass instead of one dialog
/// round-trip per date, and the set stays visible the whole time: a summary
/// line under the header, a year view marking every picked day, and a list.
///
/// The multi mode deliberately knows nothing about *why* the dates matter: it
/// takes a set and returns the edited set. That is what lets the same surface
/// drive the one-time date set, per-occurrence skip dates and the fasting
/// exceptions without a UI rewrite.
///
/// On the Mac it is a window of one height, six weeks of small cells that the
/// pointer and the arrows reach alike; what it answers, and when, is the same.
class CalendarDatePickerSheet extends StatefulWidget {
  final CalendarDatePickerMode mode;

  /// Days selected when the sheet opens (date-only UTC). Single mode uses the
  /// first entry as the initially focused day.
  final Set<DateTime> initialSelection;

  /// Inclusive lower/upper bounds. Days outside are rendered dimmed and
  /// refuse selection. Callers pass `CalendarBounds` unless a field has its
  /// own semantic floor (the Until picker starts at the event's start date).
  final DateTime firstDate;
  final DateTime lastDate;

  /// Optional busy-day lookup used to render markers while picking.
  final PickerDayLoad? dayLoad;

  /// Look & feel, passed in rather than re-read. Resolving
  /// `getCalendarAppearance()` after the first frame would visibly re-lay-out
  /// the grid (week start and row height both move), and the calendar page
  /// already holds a current copy.
  final CalendarAppearance appearance;

  /// Whether confirming with nothing selected is allowed. False for callers
  /// that need at least one date to stay valid (the one-time date set); true
  /// for a set that is legitimately emptied, like the cancelled-days editor.
  final bool allowEmpty;

  /// The view multi mode opens on. Month for adding, list for reviewing.
  final CalendarDatePickerView initialView;

  /// The span range mode opens on (date-only UTC), or null to open with no
  /// start. Kept apart from [initialSelection]: a span is two ends, not a
  /// set, and the set's modes never read it.
  final DateRange? initialRange;

  /// Whether single mode offers the One date | Several dates switch
  /// ([pickOneOrSeveral]). The other modes never read it.
  final bool offersSeveral;

  /// Whether the date wheel's Apply answers at once in single mode, as it did
  /// before it returned to the grid. Null reads the person's setting once the
  /// sheet is open; a value pins it, so a widget test needs no settings.
  final bool? wheelSetsDate;

  const CalendarDatePickerSheet({
    super.key,
    required this.mode,
    required this.initialSelection,
    required this.firstDate,
    required this.lastDate,
    required this.appearance,
    this.dayLoad,
    this.allowEmpty = false,
    this.initialView = CalendarDatePickerView.month,
    this.initialRange,
    this.offersSeveral = false,
    this.wheelSetsDate,
  });

  /// Picks a single date. Returns null when dismissed.
  static Future<DateTime?> pickSingle(
    BuildContext context, {
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required CalendarAppearance appearance,
    PickerDayLoad? dayLoad,
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
  }) async {
    final picked = await _show<Set<DateTime>>(
      context,
      mode: CalendarDatePickerMode.single,
      initialSelection: {_dateOnly(initialDate)},
      firstDate: firstDate,
      lastDate: lastDate,
      appearance: appearance,
      dayLoad: dayLoad,
      anchor: anchor,
      side: side,
    );
    if (picked == null || picked.isEmpty) return null;
    return picked.first;
  }

  /// [pickSingle]'s sheet with a One date | Several dates switch under its
  /// header, for a one-time event's Date row: one tap still answers one day,
  /// and several days no longer take a second trip through Add date. Returns
  /// null when dismissed, never an empty set.
  static Future<Set<DateTime>?> pickOneOrSeveral(
    BuildContext context, {
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required CalendarAppearance appearance,
    PickerDayLoad? dayLoad,
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
  }) async {
    final picked = await _show<Set<DateTime>>(
      context,
      mode: CalendarDatePickerMode.single,
      initialSelection: {_dateOnly(initialDate)},
      firstDate: firstDate,
      lastDate: lastDate,
      appearance: appearance,
      dayLoad: dayLoad,
      offersSeveral: true,
      anchor: anchor,
      side: side,
    );
    if (picked == null || picked.isEmpty) return null;
    return picked;
  }

  /// Edits a whole set of dates in one pass. Returns null when dismissed.
  ///
  /// By default it also never returns an empty set — clearing everything then
  /// confirming keeps the caller's original selection, because the one-time
  /// date set needs at least one date to stay valid. Pass [allowEmpty] for a
  /// set that can legitimately end up empty, such as the cancelled-days
  /// editor, where clearing it is how the user restores every occurrence.
  static Future<Set<DateTime>?> pickMulti(
    BuildContext context, {
    required Set<DateTime> initialSelection,
    required DateTime firstDate,
    required DateTime lastDate,
    required CalendarAppearance appearance,
    PickerDayLoad? dayLoad,
    bool allowEmpty = false,
    CalendarDatePickerView initialView = CalendarDatePickerView.month,
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
  }) async {
    final picked = await _show<Set<DateTime>>(
      context,
      mode: CalendarDatePickerMode.multi,
      initialSelection: {for (final d in initialSelection) _dateOnly(d)},
      firstDate: firstDate,
      lastDate: lastDate,
      appearance: appearance,
      dayLoad: dayLoad,
      allowEmpty: allowEmpty,
      initialView: initialView,
      anchor: anchor,
      side: side,
    );
    if (picked == null) return null;
    if (picked.isEmpty && !allowEmpty) return null;
    return picked;
  }

  /// Picks one span of days on the grid. Returns null when dismissed; a
  /// start confirmed without an end comes back as that one day.
  static Future<DateRange?> pickRange(
    BuildContext context, {
    required DateRange? initialRange,
    required DateTime firstDate,
    required DateTime lastDate,
    required CalendarAppearance appearance,
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
  }) {
    final first = _dateOnly(firstDate);
    final last = _dateOnly(lastDate);
    // A span reaching past the bounds — a rolling period older than the
    // events — opens on the part of it the grid can show (review 8).
    DateTime bounded(DateTime day) {
      final date = _dateOnly(day);
      if (date.isBefore(first)) return first;
      if (date.isAfter(last)) return last;
      return date;
    }

    return _show<DateRange>(
      context,
      mode: CalendarDatePickerMode.range,
      initialSelection: const {},
      initialRange: initialRange == null
          ? null
          : (
              start: bounded(initialRange.start),
              end: bounded(initialRange.end),
            ),
      firstDate: first,
      lastDate: last,
      appearance: appearance,
      anchor: anchor,
      side: side,
    );
  }

  /// "4 dates · Sep 25 – Oct 16, 2026" — the one grammar for reading a date
  /// set back, shared with the editor's bundled Dates row. [sorted] must be
  /// ascending; both years are named when the span crosses one.
  static String summaryLabel(AppLocalizations l10n, List<DateTime> sorted) {
    if (sorted.isEmpty) return l10n.datePickerSelectedCount(0);
    final localeName = l10n.localeName;
    final count = l10n.recurrenceSpecificDates(sorted.length);
    if (sorted.length == 1) {
      return l10n.eventDatesSummary(
        count,
        DateFormat.yMMMEd(localeName).format(sorted.first),
      );
    }
    return l10n.eventDatesSummary(
      count,
      dateSpanLabel(l10n, sorted.first, sorted.last),
    );
  }

  /// The bundled Dates row's two-line value — the count and span, then the
  /// next date and how many are still ahead of [today] — shared by the
  /// editor and the detail sheet so the set reads back the same way on both
  /// and neither needs the picker open to say it.
  static String datesValue(
    AppLocalizations l10n,
    List<DateTime> sorted,
    DateTime today,
  ) {
    final summary = summaryLabel(l10n, sorted);
    final ahead = sorted.where((d) => !d.isBefore(today)).toList();
    if (ahead.isEmpty) return '$summary\n${l10n.eventDatesAllPast}';
    final next = l10n.eventDatesNext(
      DateFormat.MMMEd(l10n.localeName).format(ahead.first),
    );
    return '$summary\n$next · ${l10n.eventDatesAhead(ahead.length, sorted.length)}';
  }

  /// One route for every mode; [T] is what the mode answers with — a set of
  /// days, or a [DateRange] in range mode. The entries' anchor and side are
  /// [showFormSheet]'s: the control that was clicked for the dates.
  static Future<T?> _show<T>(
    BuildContext context, {
    required CalendarDatePickerMode mode,
    required Set<DateTime> initialSelection,
    required DateTime firstDate,
    required DateTime lastDate,
    required CalendarAppearance appearance,
    PickerDayLoad? dayLoad,
    bool allowEmpty = false,
    CalendarDatePickerView initialView = CalendarDatePickerView.month,
    DateRange? initialRange,
    bool offersSeveral = false,
    required BuildContext? anchor,
    required FormPopoverSide side,
  }) {
    Widget sheet(BuildContext _) => CalendarDatePickerSheet(
      mode: mode,
      initialSelection: initialSelection,
      firstDate: firstDate,
      lastDate: lastDate,
      appearance: appearance,
      dayLoad: dayLoad,
      allowEmpty: allowEmpty,
      initialView: initialView,
      initialRange: initialRange,
      offersSeveral: offersSeveral,
    );
    if (MacLayout.active) {
      return showFormSheet<T>(
        context,
        anchor: anchor,
        side: side,
        // As tall as its weeks, which are six whatever the month.
        kind: FormSheetKind.subSheet,
        tallest: offersSeveral
            ? _severalHeight(context)
            : PickerMetrics.monthYearHeight(MediaQuery.textScalerOf(context)),
        builder: sheet,
      );
    }
    return showFormSheet<T>(
      context,
      // The form sheet's fixed box rather than a content-tall sub-sheet: the
      // body fills (a month grid, a year of tiles, a list), and a sheet that
      // changed height between Month, Year and List would move under the
      // finger.
      kind: FormSheetKind.filler,
      builder: sheet,
    );
  }

  /// How tall the Mac's window is on the Several dates side of the switch. It
  /// is placed for that from the start, so that the switch stays where it was
  /// clicked.
  static double _severalHeight(BuildContext context) =>
      FormMetrics.headerHeight +
      2 * (PickerMetrics.controlHeight + PickerMetrics.switchGap) +
      PickerMetrics.summaryLines * _summaryLine(context) +
      PickerMetrics.summaryGap +
      PickerMetrics.dateViewHeight +
      RowMetrics.groupGap +
      _repeatRowHeight(context) +
      FormMetrics.bodyBottom;

  /// The row under the days is not one line in every language: German takes two
  /// from a zoom of 1.3 on, and the window would open too low by the second.
  static double _repeatRowHeight(BuildContext context) {
    final label = measureFormText(
      context,
      AppLocalizations.of(context)!.datePickerRepeatPicked,
      // As the window's own ground has it, not what the opener stands on.
      Theme.of(context).textTheme.bodyMedium!.merge(
        FormLabelValue.labelStyle(Colors.transparent, weight: FontWeight.w500),
      ),
      maxWidth:
          ShellMetrics.popoverWidth -
          2 * RowMetrics.groupInset -
          FormMetrics.subRowInset -
          FormMetrics.rowEndPadding,
    );
    final height = label.height + 2 * FormMetrics.pairVerticalPadding;
    label.dispose();
    return math.max(FormMetrics.rowMinHeight, height);
  }

  /// One line of the Mac's summary, measured for it is drawn on whole pixels.
  static double _summaryLine(BuildContext context) {
    final line = measureFormText(
      context,
      ' ',
      TextStyle(
        fontSize: FormMetrics.captionSize,
        height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
      ),
    );
    final height = line.height;
    line.dispose();
    return height;
  }

  /// How far over the summary's first line *Clear* begins, which is in line with
  /// it and taller; below 0 where the zoom makes the line the taller one.
  static double _clearLift(BuildContext context) =>
      ((PickerMetrics.controlHeight - _summaryLine(context)) / 2)
          .floorToDouble();

  static DateTime _dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  @override
  State<CalendarDatePickerSheet> createState() =>
      _CalendarDatePickerSheetState();
}

class _CalendarDatePickerSheetState extends State<CalendarDatePickerSheet> {
  late Set<DateTime> _selection;
  late DateTime _focusedDay;
  late CalendarDatePickerView _view;
  late int _focusedYear;
  bool _repeatOpen = false;
  DateStampUnit _repeatUnit = DateStampUnit.month;
  int _repeatTimes = 3;

  /// Range mode's draft (date-only UTC): no start, a start alone, or both
  /// ends with [_rangeEnd] on or after [_rangeStart].
  DateTime? _rangeStart;
  DateTime? _rangeEnd;

  /// The switch's side when [CalendarDatePickerSheet.offersSeveral]; one
  /// otherwise, so every other sheet is the mode it was opened in.
  _DateCount _count = _DateCount.one;

  /// The set multi mode started from — the sheet's opening set, or the set
  /// at the moment Several dates was chosen. Save's cue waits for the set to
  /// differ from it, so it marks the first pick and not the opening.
  late Set<DateTime> _baseline;

  /// See [CalendarDatePickerSheet.wheelSetsDate]; off until the setting is
  /// read, which is the default.
  late bool _wheelSetsDate;

  /// The day the date wheel brought the grid to, ringed once; the serial
  /// keys the ring so a second jump to the same day rings again.
  DateTime? _flashDay;
  int _flashSerial = 0;

  /// The day typed and applied in the Mac's second step, which is what single
  /// mode holds then: a click outside answers it, as it does a set. A month
  /// clicked there is none, for that is a look at another month.
  DateTime? _typedDay;

  /// The Mac's grid is one stop for Tab, and [_focusedDay] the day in it that
  /// has the keys.
  final FocusNode _gridKeys = FocusNode(debugLabel: 'date grid');

  /// Whether a click brought the keys to the grid, which then shows no line: it
  /// is for who uses them.
  bool _keysByClick = SecondClick.instance.isLastInput;

  /// The Mac's body scrolls under its header in a window too low for it.
  final FormHeaderHairline _hairline = FormHeaderHairline();

  CalendarAppearance get _appearance => widget.appearance;

  /// The mode the sheet behaves as now: Several dates is multi mode inside a
  /// sheet opened as single. Every mode read in this State goes through it
  /// but two, which ask what the sheet was opened as: [initState]'s gate on
  /// reading the wheel setting (read once, for a sheet opened single) and
  /// the build's gate on the count switch, which stands in both states.
  CalendarDatePickerMode get _mode =>
      _count == _DateCount.several ? CalendarDatePickerMode.multi : widget.mode;

  bool get _isMulti => _mode == CalendarDatePickerMode.multi;

  bool get _isRange => _mode == CalendarDatePickerMode.range;

  List<DateTime> get _sortedSelection => _selection.toList()..sort();

  @override
  void initState() {
    super.initState();
    _selection = {...widget.initialSelection};
    _baseline = {..._selection};
    _wheelSetsDate =
        widget.wheelSetsDate ?? SettingsKeys.defaultDatePickerWheelSetsDate;
    if (widget.wheelSetsDate == null &&
        widget.mode == CalendarDatePickerMode.single) {
      _loadWheelSetting();
    }
    _rangeStart = widget.initialRange?.start;
    _rangeEnd = widget.initialRange?.end;
    final anchor =
        _rangeStart ??
        (_selection.isEmpty
            ? CalendarDatePickerSheet._dateOnly(DateTime.now())
            : (_selection.toList()..sort()).first);
    _focusedDay = _clamp(anchor);
    _focusedYear = _focusedDay.year;
    _view = _isMulti ? widget.initialView : CalendarDatePickerView.month;
  }

  @override
  void dispose() {
    _gridKeys.dispose();
    _hairline.dispose();
    super.dispose();
  }

  /// Read after the sheet is up, as the event form reads its own: an await
  /// before the route would let a double tap on a row open two sheets. The
  /// wheel keeps the default until the answer lands; nothing drawn reads it.
  /// A read that fails leaves the default too: the sheet must stay usable,
  /// and nothing is unfinished in it while the wheel still travels.
  Future<void> _loadWheelSetting() async {
    final bool setsDate;
    try {
      final settings = await SettingsService.getInstance();
      setsDate = await settings.getDatePickerWheelSetsDate();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    _wheelSetsDate = setsDate;
  }

  /// The switch's answer. Several dates carries the highlighted day into the
  /// set; back to One date keeps the earliest day, drops the rest and brings
  /// the grid to that day's month, so the day a tap would replace is in
  /// sight. The switch itself never answers.
  void _selectCount(_DateCount count) {
    if (count == _count) return;
    setState(() {
      _count = count;
      _repeatOpen = false;
      _view = CalendarDatePickerView.month;
      _flashDay = null;
      if (count == _DateCount.one && _selection.isNotEmpty) {
        final kept = _sortedSelection.first;
        _selection = {kept};
        _focusedDay = _clamp(kept);
      }
      if (!_selection.contains(_typedDay)) _typedDay = null;
      _baseline = {..._selection};
    });
  }

  DateTime _clamp(DateTime day) {
    if (day.isBefore(widget.firstDate)) return widget.firstDate;
    if (day.isAfter(widget.lastDate)) return widget.lastDate;
    return day;
  }

  void _jumpToToday() {
    final today = _clamp(CalendarDatePickerSheet._dateOnly(DateTime.now()));
    setState(() {
      _focusedDay = today;
      _focusedYear = today.year;
      _flashDay = null;
      if (_view == CalendarDatePickerView.list) {
        _view = CalendarDatePickerView.month;
      }
    });
  }

  void _showMonthOf(DateTime day) {
    setState(() {
      _focusedDay = _clamp(day);
      _view = CalendarDatePickerView.month;
    });
  }

  void _selectView(CalendarDatePickerView view) {
    setState(() {
      _view = view;
      _flashDay = null;
      if (view == CalendarDatePickerView.year) {
        _focusedYear = _focusedDay.year;
      }
    });
  }

  /// Single mode answers by popping, and a day cell is a 52px target on a grid
  /// that scrolls — a double tap lands twice before the route is gone and the
  /// second pop takes the page underneath with it. One latch guards every
  /// answering path.
  bool _popped = false;

  /// Pops [result] — a set of days, or a [DateRange] in range mode.
  void _answer(Object? result) {
    if (_popped) return;
    _popped = true;
    Navigator.of(context).pop(result);
  }

  /// Range mode's Apply: the draft, a start alone standing for its one day.
  void _answerRange() {
    final start = _rangeStart;
    if (start == null) return;
    _answer((start: start, end: _rangeEnd ?? start));
  }

  /// What Done, Save or Apply does now. Null while it is off, and in single
  /// mode, which has none, but for a [_typedDay].
  VoidCallback? get _done => switch (_mode) {
    CalendarDatePickerMode.single => switch (_typedDay) {
      final day? => () => _answer({day}),
      null => null,
    },
    CalendarDatePickerMode.multi =>
      _selection.isNotEmpty || widget.allowEmpty
          ? () => _answer({..._selection})
          : null,
    CalendarDatePickerMode.range => _rangeStart == null ? null : _answerRange,
  };

  /// Whether the sheet holds what it was given: going through the months and
  /// the views is no choice, and neither is a day single mode only shows.
  bool get _isClean {
    if (_mode == CalendarDatePickerMode.single) return _typedDay == null;
    if (!_isRange) return setEquals(_selection, widget.initialSelection);
    final given = widget.initialRange;
    return _rangeStart == given?.start &&
        (_rangeEnd ?? _rangeStart) == given?.end;
  }

  /// Opens the wheel/typed date picker from the header's month title, exactly
  /// like the calendar page's own header. Single mode brings the grid to the
  /// picked day, rings it and moves the highlight there, and waits for a tap:
  /// the wheel is where people travel, and an Apply that set the date closed
  /// the sheet on a day they had not yet seen on the grid. The setting
  /// [CalendarDatePickerSheet.wheelSetsDate] restores the answer on Apply.
  /// Multi mode only jumps the grid there — day toggling stays a grid
  /// gesture so a navigation intent can never edit the set.
  ///
  /// [title] is the Mac's, where the picker takes this one's place as a step.
  /// Left with a date it gives the keys to the grid, at that day: on the title,
  /// which has them again after Esc, the next ↩ would open it once more.
  Future<void> _openMonthYearJump([BuildContext? title]) async {
    if (_popped) return;
    var isTyped = false;
    final picked = await MonthYearPickerSheet.show(
      context,
      anchor: title,
      initialDate: _focusedDay,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      accent: _appearance.accentOr(Theme.of(context).colorScheme.primary),
      onTyped: () => isTyped = true,
    );
    if (picked == null || !mounted) return;
    final day = _clamp(picked);
    if (title != null) {
      _keysByClick = SecondClick.instance.isLastInput;
      _gridKeys.requestFocus();
    }
    if (_mode != CalendarDatePickerMode.single) {
      setState(() => _focusedDay = day);
      return;
    }
    if (_wheelSetsDate) {
      _answer(<DateTime>{day});
      return;
    }
    final flash = !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _focusedDay = day;
      _view = CalendarDatePickerView.month;
      _selection = {day};
      _typedDay = isTyped ? day : null;
      _flashDay = flash ? day : null;
      _flashSerial++;
    });
  }

  bool _isSelected(DateTime day) {
    final date = CalendarDatePickerSheet._dateOnly(day);
    if (_isRange) return date == _rangeStart || date == _rangeEnd;
    return _selection.contains(date);
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    final day = CalendarDatePickerSheet._dateOnly(selectedDay);
    if (day.isBefore(widget.firstDate) || day.isAfter(widget.lastDate)) return;
    if (_mode == CalendarDatePickerMode.single) {
      _answer(<DateTime>{day});
      return;
    }
    setState(() {
      _focusedDay = focusedDay;
      if (_isRange) {
        _pickRangeEnds(day, day);
      } else if (!_selection.remove(day)) {
        _selection.add(day);
      }
    });
  }

  /// The day grid's tap rule in range mode: with no start, or with both ends
  /// set, the tap starts a new span on [first] alone; with a start alone, a
  /// tap on or after it ends the span at [last], one before it restarts the
  /// span on [first].
  void _pickRangeEnds(DateTime first, DateTime last) {
    final start = _rangeStart;
    if (start == null || _rangeEnd != null) {
      _rangeStart = first;
      _rangeEnd = first == last ? null : last;
    } else if (last.isBefore(start)) {
      _rangeStart = first;
      _rangeEnd = null;
    } else {
      _rangeEnd = last;
    }
  }

  /// A year tile in range mode picks in whole months: a month after the
  /// span's end extends the span to that month's last day, keeping the start;
  /// any other month — before the start, inside the span, or with no span
  /// yet — becomes the span on its own. January then December is a whole
  /// year in two taps; the grid is a Month tap away for the days.
  void _pickRangeMonth(DateTime firstOfMonth) {
    final last = DateTime.utc(firstOfMonth.year, firstOfMonth.month + 1, 0);
    if (last.isBefore(widget.firstDate) ||
        firstOfMonth.isAfter(widget.lastDate)) {
      return;
    }
    setState(() {
      final start = _rangeStart;
      final end = _rangeEnd ?? start;
      if (start != null && end != null && firstOfMonth.isAfter(end)) {
        _rangeEnd = _clamp(last);
      } else {
        _rangeStart = _clamp(firstOfMonth);
        _rangeEnd = _clamp(last);
      }
      _focusedDay = _clamp(firstOfMonth);
    });
  }

  /// The pages turned by a swipe.
  void _onPageChanged(DateTime focusedDay) => setState(() {
    _focusedDay = focusedDay;
    // A ring left mid-fade on a month paged away from would replay on
    // the way back; the wheel's own jump lands on the ring's month.
    final flash = _flashDay;
    if (flash != null &&
        (flash.year != focusedDay.year || flash.month != focusedDay.month)) {
      _flashDay = null;
    }
  });

  static final Map<LogicalKeyboardKey, int> _daysByKey = {
    LogicalKeyboardKey.arrowLeft: -1,
    LogicalKeyboardKey.arrowRight: 1,
    LogicalKeyboardKey.arrowUp: -DateTime.daysPerWeek,
    LogicalKeyboardKey.arrowDown: DateTime.daysPerWeek,
  };
  static final Map<LogicalKeyboardKey, int> _monthsByKey = {
    LogicalKeyboardKey.pageUp: -1,
    LogicalKeyboardKey.pageDown: 1,
  };
  static final _enterKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
  };

  /// Asked of the node, and not kept from what it tells: with the grid gone for
  /// the year or the list it tells no more.
  bool get _showsLine =>
      _gridKeys.hasFocus &&
      !_keysByClick &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  void _onGridFocus(bool hasKeys) => setState(() {
    // Gone to another control, it may be Tab that comes back. Under a step the
    // grid stays the one with the keys.
    if (!hasKeys && _gridKeys.enclosingScope?.focusedChild != _gridKeys) {
      _keysByClick = false;
    }
  });

  /// The keys of the grid, without a modifier. Space is a click on the day that
  /// has the keys, and so is ↩ where one day is the answer, but only while the
  /// line shows: after a click the first of them shows it, for that day can be
  /// in a month nobody has pointed at. Of a set or a span ↩ is Done, which is no
  /// day and waits for no line.
  KeyEventResult _onGridKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final days = _daysByKey[key];
    final months = _monthsByKey[key];
    final isEnter = _enterKeys.contains(key);
    if (days == null &&
        months == null &&
        !isEnter &&
        key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (isEnter && _mode != CalendarDatePickerMode.single) {
      if (event is KeyDownEvent) _done?.call();
      return KeyEventResult.handled;
    }
    final showedLine = _showsLine;
    if (_keysByClick) setState(() => _keysByClick = false);
    if (days != null) {
      _walk(days);
    } else if (months != null) {
      _turnMonth(months);
    } else if (event is KeyDownEvent && showedLine) {
      _onDaySelected(_focusedDay, _focusedDay);
    }
    return KeyEventResult.handled;
  }

  void _walk(int days) {
    final day = DateTime.utc(
      _focusedDay.year,
      _focusedDay.month,
      _focusedDay.day + days,
    );
    if (day != _clamp(day)) return;
    setState(() {
      _focusedDay = day;
      _flashDay = null;
    });
  }

  /// Whether the month [months] from the one shown has a day to pick.
  bool _canTurnMonth(int months) {
    final first = DateTime.utc(_focusedDay.year, _focusedDay.month + months);
    final last = DateTime.utc(first.year, first.month + 1, 0);
    return !last.isBefore(widget.firstDate) && !first.isAfter(widget.lastDate);
  }

  /// Keeps the day, or cuts it to the month's last.
  void _turnMonth(int months) {
    if (!_canTurnMonth(months)) return;
    final last = DateTime.utc(
      _focusedDay.year,
      _focusedDay.month + months + 1,
      0,
    );
    setState(() {
      _focusedDay = _clamp(
        DateTime.utc(
          last.year,
          last.month,
          math.min(_focusedDay.day, last.day),
        ),
      );
      _flashDay = null;
    });
  }

  /// A click on a day of the Mac's grid. As on the phone, one of a neighbouring
  /// month turns no page.
  void _clickDay(DateTime day) {
    if (_mode != CalendarDatePickerMode.single) {
      _keysByClick = true;
      _gridKeys.requestFocus();
    }
    final shown = _focusedDay;
    final first = DateTime.utc(shown.year, shown.month);
    final last = DateTime.utc(shown.year, shown.month + 1, 0);
    _onDaySelected(
      day,
      day.isBefore(first)
          ? first
          : day.isAfter(last)
          ? last
          : day,
    );
  }

  void _applyRepeat(DateStampResult preview) {
    setState(() {
      _selection.addAll(preview.added);
      _repeatOpen = false;
      _view = CalendarDatePickerView.list;
    });
  }

  StartingDayOfWeek get _startingDayOfWeek =>
      startingDayOfWeekFor(_appearance.weekStart);

  /// Same collision-free geometry the real grid uses, so the picker cannot
  /// drift from it. Markers here are a single "busy" bar, so one slot.
  double get _rowHeight {
    final strip = widget.dayLoad == null
        ? 0.0
        : CalendarDayBars.stripHeight(1, _appearance.markerStyle);
    final height = CalendarDayCell.chipZoneHeight + strip + 6;
    return height < 52 ? 52 : height.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMulti = _isMulti;
    final isRange = _isRange;
    final accent = _appearance.accentOr(colorScheme.primary);
    final now = DateTime.now();
    final today = CalendarDatePickerSheet._dateOnly(now);
    if (MacLayout.active) return _buildMac(l10n, theme, accent, now, today);
    // `useSafeArea: true` guards the status bar, not the bottom gesture/nav
    // bar. The clearance rides whichever element actually sits on that edge —
    // the multi-mode footer when there is one, the scroll view or the year
    // grid otherwise — and never the whole body: the sheet's box is a fixed
    // fraction of the screen and does not shrink for the keyboard, so padding
    // the body subtracts the inset from the content and a tall inset collapses
    // the Column to nothing, leaving a blank sheet that hit-tests nothing.
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    final bottomClearance = viewInsets > viewPadding ? viewInsets : viewPadding;

    final sorted = _sortedSelection;
    final body = switch (_view) {
      CalendarDatePickerView.month => _buildMonth(
        l10n,
        theme,
        accent,
        now,
        bottomPadding: isMulti ? 8 : 16 + bottomClearance,
      ),
      CalendarDatePickerView.year => _buildYear(
        l10n,
        theme,
        colorScheme,
        accent,
        today,
        bottomPadding: isMulti
            ? FormMetrics.yearViewBottomGap
            : FormMetrics.yearViewBottomGap + bottomClearance,
      ),
      CalendarDatePickerView.list => _buildList(
        l10n,
        theme,
        colorScheme,
        sorted,
        today,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        _buildHeader(l10n),
        if (widget.offersSeveral &&
            widget.mode == CalendarDatePickerMode.single)
          _buildCountSwitch(l10n),
        if (isMulti || isRange) ...[
          if (isMulti)
            _buildSummary(l10n, theme, colorScheme, sorted)
          else
            _buildRangeSummary(l10n, theme, colorScheme),
          Padding(
            padding: FormMetrics.datePickerSwitchPadding,
            child: SegmentedButton<CalendarDatePickerView>(
              segments: [
                for (final view in _views)
                  ButtonSegment<CalendarDatePickerView>(
                    value: view,
                    // A segment takes no id of its own; the label's merges
                    // into the segment's node.
                    label: Semantics(
                      identifier: SemanticsIds.datePickerView(view.name),
                      child: Text(
                        _viewLabel(l10n, view),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
              selected: {_view},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => _selectView(selection.first),
            ),
          ),
        ],
        Expanded(child: body),
        if (isMulti) _buildFooter(l10n, theme, colorScheme, bottomClearance),
      ],
    );
  }

  Widget _buildHeader(AppLocalizations l10n) => FormSheetHeader(
    leadingIcon: Icons.close_rounded,
    leadingTooltip: l10n.cancel,
    leadingIdentifier: SemanticsIds.datePickerCancel,
    onLeading: () => _answer(null),
    title: _title(l10n),
    scrolled: MacLayout.active ? _hairline.scrolled : null,
    trailingInset: FormMetrics.headerActionInset,
    // Single mode answers on the day tap and has nothing to confirm.
    trailing: switch (_mode) {
      CalendarDatePickerMode.single => const SizedBox.shrink(),
      CalendarDatePickerMode.multi => _buildMultiSave(l10n),
      CalendarDatePickerMode.range => FormHeaderTextButton(
        label: l10n.datePickerApply,
        identifier: SemanticsIds.datePickerSave,
        onPressed: _done,
      ),
    },
  );

  String _title(AppLocalizations l10n) => switch (_mode) {
    CalendarDatePickerMode.single => l10n.datePickerSingleTitle,
    CalendarDatePickerMode.multi => l10n.datePickerMultiTitle,
    CalendarDatePickerMode.range => l10n.overviewPeriod,
  };

  /// The Mac's window: the switches, a view of one height and, for several
  /// dates, the repeat under it.
  Widget _buildMac(
    AppLocalizations l10n,
    ThemeData theme,
    Color accent,
    DateTime now,
    DateTime today,
  ) {
    final colorScheme = theme.colorScheme;
    final sorted = _sortedSelection;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.offersSeveral &&
            widget.mode == CalendarDatePickerMode.single)
          _macSwitch<_DateCount>(
            theme,
            values: _DateCount.values,
            selected: _count,
            identifierOf: (count) => SemanticsIds.datePickerCount(count.name),
            labelOf: (count) => _countLabel(l10n, count),
            onSelected: _selectCount,
            // The summary keeps its place; Clear begins in the gap over it.
            gap:
                PickerMetrics.switchGap -
                (_isMulti
                    ? math.max(0, CalendarDatePickerSheet._clearLift(context))
                    : 0),
          ),
        if (_isMulti || _isRange) ...[
          _macSummary(l10n, theme, sorted),
          const SizedBox(height: PickerMetrics.summaryGap),
          _macSwitch<CalendarDatePickerView>(
            theme,
            values: _views,
            selected: _view,
            identifierOf: (view) => SemanticsIds.datePickerView(view.name),
            labelOf: (view) => _viewLabel(l10n, view),
            onSelected: _selectView,
          ),
        ],
        SizedBox(
          height: PickerMetrics.dateViewHeight,
          child: switch (_view) {
            CalendarDatePickerView.month => _macMonth(l10n, theme, accent, now),
            CalendarDatePickerView.year => _buildYear(
              l10n,
              theme,
              colorScheme,
              accent,
              today,
              bottomPadding: 0,
            ),
            CalendarDatePickerView.list => _buildList(
              l10n,
              theme,
              colorScheme,
              sorted,
              today,
            ),
          },
        ),
        if (_isMulti) ...[
          SizedBox(height: RowMetrics.groupGap),
          _repeatGroup(l10n, theme, colorScheme),
        ],
      ],
    );
    return FormPopoverName(
      title: _title(l10n),
      child: FormPopoverDraft(
        primaryAction: () => _done,
        isClean: () => _isClean,
        isDoneInPanel: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(l10n),
            Flexible(
              child: _hairline.watch(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    RowMetrics.groupInset,
                    0,
                    RowMetrics.groupInset,
                    FormMetrics.bodyBottom,
                  ),
                  child: body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A switch as the Mac's toolbar has one, with its gap under it.
  Widget _macSwitch<V>(
    ThemeData theme, {
    required List<V> values,
    required V selected,
    String Function(V value)? identifierOf,
    required String Function(V value) labelOf,
    required ValueChanged<V> onSelected,
    double gap = PickerMetrics.switchGap,
  }) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: PickerMetrics.maxTextScale,
      child: SegmentedButton<V>(
        segments: [
          for (final value in values)
            ButtonSegment<V>(
              value: value,
              label: Semantics(
                identifier: identifierOf?.call(value),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(labelOf(value), maxLines: 1, softWrap: false),
                ),
              ),
            ),
        ],
        selected: {selected},
        showSelectedIcon: false,
        style: ButtonStyle(
          visualDensity: ShellMetrics.toolbarSwitchDensity,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const WidgetStatePropertyAll(
            ShellMetrics.toolbarSwitchPadding,
          ),
          textStyle: WidgetStatePropertyAll(_macControlStyle(theme)),
        ),
        onSelectionChanged: (selection) => onSelected(selection.first),
      ),
    ),
  );

  static TextStyle? _macControlStyle(ThemeData theme) =>
      theme.textTheme.labelLarge?.copyWith(
        fontSize: ShellMetrics.toolbarSwitchLabelSize,
        fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
      );

  /// What is picked, in a slot of two lines whatever it says, and Clear beside
  /// the first line of a set's.
  Widget _macSummary(
    AppLocalizations l10n,
    ThemeData theme,
    List<DateTime> sorted,
  ) {
    final lift = _isMulti ? CalendarDatePickerSheet._clearLift(context) : 0.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: math.max(0, lift)),
            child: FormCaptionSlot(
              candidates: const [
                FormCaption(text: '\n', maxLines: PickerMetrics.summaryLines),
              ],
              child: FormCaption(
                text: _isMulti
                    ? CalendarDatePickerSheet.summaryLabel(l10n, sorted)
                    : _rangeLabel(l10n),
                maxLines: PickerMetrics.summaryLines,
              ),
            ),
          ),
        ),
        if (_isMulti)
          Padding(
            padding: EdgeInsets.only(top: math.max(0, -lift)),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: PickerMetrics.maxTextScale,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, PickerMetrics.controlHeight),
                  padding: PickerMetrics.clearPadding,
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: _macControlStyle(theme),
                ),
                onPressed: _selection.isEmpty
                    ? null
                    : () => setState(_selection.clear),
                child: Text(l10n.datePickerClear),
              ),
            ),
          ),
      ],
    );
  }

  Widget _macMonth(
    AppLocalizations l10n,
    ThemeData theme,
    Color accent,
    DateTime now,
  ) {
    final colorScheme = theme.colorScheme;
    final weekdays = CalendarDaysOfWeek.style(
      theme,
      highlightWeekends: _appearance.highlightWeekends,
    );
    TextStyle weekday(TextStyle style) =>
        style.copyWith(fontSize: PickerMetrics.weekdayTextSize);
    Widget cell(BuildContext _, DateTime day, DateTime shown) =>
        _cell(day, accent, isOutside: day.month != shown.month, now: now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerPagingRow(
          title: DateFormat.yMMMM(l10n.localeName).format(_focusedDay),
          previousTooltip: l10n.dayListPreviousMonth,
          nextTooltip: l10n.dayListNextMonth,
          todayTooltip: l10n.datePickerToday,
          todayIdentifier: SemanticsIds.datePickerToday,
          titleTooltip: l10n.monthYearPickerTitle,
          onPrevious: _canTurnMonth(-1) ? () => _turnMonth(-1) : null,
          onNext: _canTurnMonth(1) ? () => _turnMonth(1) : null,
          onToday: _jumpToToday,
          onTitleTap: _openMonthYearJump,
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: PickerMetrics.maxTextScale,
          child: Focus(
            focusNode: _gridKeys,
            autofocus: true,
            includeSemantics: false,
            onFocusChange: _onGridFocus,
            onKeyEvent: _onGridKey,
            child: TableCalendar<void>(
              firstDay: widget.firstDate,
              lastDay: widget.lastDate,
              focusedDay: _focusedDay,
              selectedDayPredicate: _isSelected,
              startingDayOfWeek: _startingDayOfWeek,
              weekendDays: CalendarWeekend.days,
              weekNumbersVisible: _appearance.showWeekNumbers,
              headerVisible: false,
              sixWeekMonthsEnforced: true,
              // At once: a held arrow would else run ahead of the pages.
              pageAnimationEnabled: false,
              rowHeight: PickerMetrics.rowHeight,
              daysOfWeekHeight: PickerMetrics.weekdayRowHeight,
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: weekday(weekdays.weekdayStyle),
                weekendStyle: weekday(weekdays.weekendStyle),
              ),
              locale: l10n.localeName,
              availableGestures: AvailableGestures.horizontalSwipe,
              loadEventsForDisabledDays: true,
              calendarStyle: const CalendarStyle(
                markersMaxCount: 0,
                // The focus line of a picked day stands out of its cell.
                canMarkersOverflow: true,
              ),
              calendarBuilders: CalendarBuilders<void>(
                defaultBuilder: cell,
                todayBuilder: cell,
                selectedBuilder: cell,
                outsideBuilder: cell,
                disabledBuilder: cell,
                markerBuilder: (_, day, _) =>
                    _macMarker(day, l10n: l10n, colorScheme: colorScheme),
                weekNumberBuilder: (_, week) => SizedBox(
                  width: PickerMetrics.weekNumberWidth,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      height: PickerMetrics.cellHeight,
                      child: Center(
                        child: Text(
                          '$week',
                          style: TextStyle(
                            fontSize: PickerMetrics.weekNumberTextSize,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              onDaySelected: _onDaySelected,
              onPageChanged: _onPageChanged,
            ),
          ),
        ),
      ],
    );
  }

  /// The tallest of [year]'s twelve month titles in [style] within
  /// [maxWidth], at the ambient text scale: the height the grid's title box
  /// reserves so the navigation row is one height for the whole year
  /// (`docs/calendar-language-tier-1-roadmap.md`, D24 — "size the dependent
  /// area with an invisible template"). Twelve `TextPainter` layouts per
  /// header build, beside the forty-two cells the grid lays out anyway.
  double _monthTitleHeight(
    BuildContext context,
    DateFormat format,
    int year,
    TextStyle? style,
    double maxWidth,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var height = 0.0;
    for (var month = DateTime.january; month <= DateTime.december; month++) {
      final painter = TextPainter(
        text: TextSpan(
          text: format.format(DateTime(year, month)),
          style: style,
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: FormMetrics.periodTitleMaxLines,
      )..layout(maxWidth: maxWidth);
      if (painter.height > height) height = painter.height;
      painter.dispose();
    }
    return height;
  }

  /// The Today button in the navigation row of the month grid and the year
  /// view — `AgendaPeriodNav`'s slot, fixed so the title never shifts.
  /// Available in both modes: a single-date pick can wander months too, and
  /// there was no way back without swiping. One id serves both views, which
  /// are never mounted at once; the list view has no Today.
  Widget _todaySlot(AppLocalizations l10n) {
    return SizedBox(
      width: AgendaPeriodNav.slot,
      child: AutomationId(
        identifier: SemanticsIds.datePickerToday,
        child: IconButton(
          tooltip: l10n.datePickerToday,
          icon: const Icon(Icons.today_rounded),
          onPressed: _jumpToToday,
        ),
      ),
    );
  }

  /// Multi mode's Save. Its cue plays once the set first differs from the
  /// one this mode started with — the first pick — where a tap no longer
  /// closes the sheet and the way to finish is easy to miss.
  Widget _buildMultiSave(AppLocalizations l10n) {
    final save = _done;
    return ReadyCue(
      ready: save != null && !setEquals(_selection, _baseline),
      child: FormHeaderTextButton(
        label: l10n.save,
        identifier: SemanticsIds.datePickerSave,
        onPressed: save,
      ),
    );
  }

  /// One date | Several dates, directly under the header in both states so
  /// it never moves under the finger; the view switch's widget and padding.
  /// Its words may wrap where the view switch's one-word labels never need
  /// to: both labels are constant, so the switch is one height in both
  /// states. Their text stops growing at
  /// [FormMetrics.datePickerCountMaxTextScale], so at large text the switch
  /// stays one line high and leaves the grid its rows.
  Widget _buildCountSwitch(AppLocalizations l10n) {
    return Padding(
      padding: FormMetrics.datePickerSwitchPadding,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: FormMetrics.datePickerCountMaxTextScale,
        child: SegmentedButton<_DateCount>(
          segments: [
            for (final count in _DateCount.values)
              ButtonSegment<_DateCount>(
                value: count,
                label: Semantics(
                  identifier: SemanticsIds.datePickerCount(count.name),
                  child: Text(
                    _countLabel(l10n, count),
                    textAlign: TextAlign.center,
                    maxLines: FormMetrics.datePickerCountMaxLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
          selected: {_count},
          showSelectedIcon: false,
          onSelectionChanged: (selection) => _selectCount(selection.first),
        ),
      ),
    );
  }

  /// The list is the set's review; a span has nothing to list.
  List<CalendarDatePickerView> get _views => _isRange
      ? const [CalendarDatePickerView.month, CalendarDatePickerView.year]
      : CalendarDatePickerView.values;

  static String _countLabel(AppLocalizations l10n, _DateCount count) {
    return switch (count) {
      _DateCount.one => l10n.datePickerCountOne,
      _DateCount.several => l10n.datePickerCountSeveral,
    };
  }

  static String _viewLabel(AppLocalizations l10n, CalendarDatePickerView view) {
    return switch (view) {
      CalendarDatePickerView.month => l10n.dayListModeMonth,
      CalendarDatePickerView.year => l10n.dayListModeYear,
      CalendarDatePickerView.list => l10n.dayListModeList,
    };
  }

  /// Count and span, in every view, so the set is never out of sight while
  /// one month of it is on the grid. Clear lives here rather than in the
  /// footer, which the repeat action owns.
  Widget _buildSummary(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    List<DateTime> sorted,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              CalendarDatePickerSheet.summaryLabel(l10n, sorted),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: _selection.isEmpty
                ? null
                : () => setState(_selection.clear),
            child: Text(l10n.datePickerClear),
          ),
        ],
      ),
    );
  }

  /// Range mode's line in the summary's slot: the span and its length, or
  /// the prompt while there is no start. The slot is always two lines tall,
  /// so a span that wraps where the prompt did not never moves the grid.
  Widget _buildRangeSummary(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: FormMetrics.rangeSummaryPadding,
      child: FormCaptionSlot(
        candidates: [Text('\n', style: style, maxLines: 2)],
        child: Text(
          _rangeLabel(l10n),
          style: style,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  String _rangeLabel(AppLocalizations l10n) {
    final start = _rangeStart;
    if (start == null) return l10n.datePickerRangeNone;
    final end = _rangeEnd ?? start;
    final span = end == start
        ? DateFormat.yMMMd(l10n.localeName).format(start)
        : dateSpanLabel(l10n, start, end);
    final days = end.difference(start).inDays + 1;
    return '$span · ${l10n.upcomingPeriodDays(days)}';
  }

  Widget _buildMonth(
    AppLocalizations l10n,
    ThemeData theme,
    Color accent,
    DateTime now, {
    required double bottomPadding,
  }) {
    final scroller = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(8, 0, 8, bottomPadding),
      child: TableCalendar<void>(
        firstDay: widget.firstDate,
        lastDay: widget.lastDate,
        focusedDay: _focusedDay,
        selectedDayPredicate: _isSelected,
        calendarFormat: CalendarFormat.month,
        startingDayOfWeek: _startingDayOfWeek,
        weekendDays: CalendarWeekend.days,
        weekNumbersVisible: _appearance.showWeekNumbers,
        rowHeight: _rowHeight,
        daysOfWeekHeight: CalendarDaysOfWeek.height,
        daysOfWeekStyle: CalendarDaysOfWeek.style(
          theme,
          highlightWeekends: _appearance.highlightWeekends,
        ),
        locale: l10n.localeName,
        availableGestures: AvailableGestures.horizontalSwipe,
        headerStyle: HeaderStyle(
          formatButtonVisible: false,
          // The package pads its header 8 dp above and below two 48 dp
          // chevrons, a 64 dp row where `AgendaPeriodNav`'s is 48, and
          // margins each chevron 8 dp a side, 64 wide where the nav's stock
          // buttons are 48; both zero, so ‹ title [today] › here is the same
          // row as everywhere else — and the 32 dp the margins gave back is
          // what "September" needs to sit on one line at 200 % on a 360 dp
          // phone, so the title wraps to "September / 2026" and not mid-word.
          headerPadding: EdgeInsets.zero,
          leftChevronMargin: EdgeInsets.zero,
          rightChevronMargin: EdgeInsets.zero,
          leftChevronIcon: Icon(
            Icons.chevron_left_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          rightChevronIcon: Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        calendarStyle: const CalendarStyle(
          outsideDaysVisible: true,
          markersMaxCount: 0,
        ),
        calendarBuilders: CalendarBuilders<void>(
          headerTitleBuilder: (context, day) {
            final format = DateFormat.yMMMM(l10n.localeName);
            final title = format.format(day);
            final titleStyle = theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            );
            // The grid's own chevrons flank this row, so it reads
            // ‹ title [today] › like `AgendaPeriodNav`.
            return Row(
              children: [
                Expanded(
                  child: Center(
                    // The title is the way to the wheel and draws 32 dp high;
                    // the band around it to the row's 48 dp — the chevrons'
                    // height, so the row does not grow — takes the same tap
                    // and is the one node a screen reader meets.
                    child: Semantics(
                      container: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: _openMonthYearJump,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: kMinInteractiveDimension,
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: Tooltip(
                              message: l10n.monthYearPickerTitle,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _openMonthYearJump,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        // The title may take two lines rather than
                                        // drop the year ("Septem…" at 200 %), and the
                                        // box it sits in is as tall as the year's
                                        // tallest month title at this width — so
                                        // paging from "Juli 2026" to "September
                                        // 2026" never grows the row and moves the
                                        // grid under the finger. The builder's own
                                        // constraints are exactly the text's, which
                                        // is why the measure happens here and not
                                        // outside the row.
                                        child: LayoutBuilder(
                                          builder: (context, constraints) =>
                                              SizedBox(
                                                height: _monthTitleHeight(
                                                  context,
                                                  format,
                                                  day.year,
                                                  titleStyle,
                                                  constraints.maxWidth,
                                                ),
                                                child: Center(
                                                  widthFactor: 1,
                                                  child: Text(
                                                    title,
                                                    style: titleStyle,
                                                    textAlign: TextAlign.center,
                                                    softWrap: true,
                                                    maxLines: FormMetrics
                                                        .periodTitleMaxLines,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.arrow_drop_down_rounded,
                                        size: 20,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _todaySlot(l10n),
              ],
            );
          },
          defaultBuilder: (context, day, _) =>
              _cell(day, accent, isOutside: false, now: now),
          todayBuilder: (context, day, _) =>
              _cell(day, accent, isOutside: false, now: now),
          selectedBuilder: (context, day, _) =>
              _cell(day, accent, isOutside: false, now: now),
          outsideBuilder: (context, day, _) =>
              _cell(day, accent, isOutside: true, now: now),
          markerBuilder: (context, day, _) => _marker(
            day,
            l10n: l10n,
            busyColor: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        onDaySelected: _onDaySelected,
        onPageChanged: _onPageChanged,
      ),
    );
    return LegacyMaterialScope(child: scroller);
  }

  /// Twelve tiles with the picked days marked and a count each, paged by
  /// year. Overview and travel only — a square is too small to toggle, so a
  /// tile opens its month on the grid. In range mode a tile picks its whole
  /// month instead ([_pickRangeMonth]): a past year is then two taps away
  /// without paging the grid month by month.
  Widget _buildYear(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    Color accent,
    DateTime today, {
    required double bottomPadding,
  }) {
    final firstYear = widget.firstDate.year;
    final lastYear = widget.lastDate.year;
    final marks = List<int>.filled(13, 0);
    final counts = List<int>.filled(13, 0);
    if (_isRange) {
      _markRange(marks, counts);
    } else {
      for (final day in _selection) {
        if (day.year != _focusedYear) continue;
        marks[day.month] |= 1 << (day.day - 1);
        counts[day.month]++;
      }
    }
    // The sheet's ground is `pageGround`: the tiles take the groups' role
    // one tone off it, as the overview's and the day list's do.
    final tileBackground = colorScheme.rowGroup;
    final unmarked = colorScheme.outline.withValues(
      alpha: MonthDotMatrix.unmarkedAlpha,
    );
    final outside = colorScheme.outline.withValues(
      alpha: MonthDotMatrix.outsideAlpha,
    );
    final labelFormat = DateFormat.yMMM(l10n.localeName);
    final isMac = MacLayout.active;
    // The Mac's row over the tiles names the year, and a tile is narrow there.
    final tileFormat = isMac ? DateFormat.MMM(l10n.localeName) : labelFormat;
    final previous = _focusedYear > firstYear
        ? () => setState(() => _focusedYear--)
        : null;
    final next = _focusedYear < lastYear
        ? () => setState(() => _focusedYear++)
        : null;
    final inSight = _dayInSight(today);
    final monthInSight =
        (inSight.year == _focusedYear ? inSight : _focusedDay).month;
    Widget tiles({ScrollController? controller, Key? row}) => GridView.builder(
      controller: controller,
      padding: isMac
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      gridDelegate: YearMonthTile.gridDelegate,
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final first = DateTime.utc(_focusedYear, month, 1);
        final daysInMonth = DateTime.utc(_focusedYear, month + 1, 0).day;
        final count = counts[month];
        final label = labelFormat.format(first);
        return YearMonthTile(
          key: month == monthInSight ? row : null,
          label: tileFormat.format(first),
          count: '$count',
          countColor: count > 0 ? accent : colorScheme.onSurfaceVariant,
          semanticsLabel: '$label, ${l10n.datePickerSelectedCount(count)}',
          background: tileBackground,
          onTap: _isRange
              ? () => _pickRangeMonth(first)
              : () => _showMonthOf(first),
          matrix: MonthDotMatrix(
            daysInMonth: daysInMonth,
            firstWeekdayColumn: weekdayColumnOf(first, _appearance.weekStart),
            markedMask: marks[month],
            missedMask: 0,
            windowMask: (1 << daysInMonth) - 1,
            todayIndex: today.year == _focusedYear && today.month == month
                ? today.day - 1
                : null,
            markedColor: accent,
            missedColor: accent,
            unmarkedColor: unmarked,
            outsideColor: outside,
            todayColor: accent,
            backgroundColor: tileBackground,
            outlineColor: colorScheme.outline,
            dayColors: _isRange
                ? [
                    for (var day = 0; day < daysInMonth; day++)
                      marks[month] & (1 << day) != 0 ? accent : null,
                  ]
                : null,
          ),
        );
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isMac)
          PickerPagingRow(
            title: '$_focusedYear',
            previousTooltip: l10n.datePickerPreviousYear,
            nextTooltip: l10n.datePickerNextYear,
            todayTooltip: l10n.datePickerToday,
            todayIdentifier: SemanticsIds.datePickerToday,
            onPrevious: previous,
            onNext: next,
            onToday: _jumpToToday,
          )
        else
          SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: l10n.datePickerPreviousYear,
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: previous,
                ),
                SizedBox(
                  width: 88,
                  child: Text(
                    '$_focusedYear',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _todaySlot(l10n),
                IconButton(
                  tooltip: l10n.datePickerNextYear,
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: next,
                ),
              ],
            ),
          ),
        Expanded(
          child: isMac
              ? MediaQuery.withClampedTextScaling(
                  maxScaleFactor: PickerMetrics.maxTextScale,
                  child: _OpenedAtRow(
                    builder: (controller, row) =>
                        tiles(controller: controller, row: row),
                  ),
                )
              : tiles(),
        ),
      ],
    );
  }

  /// Marks the span's days of [_focusedYear] month by month — the overlap of
  /// the span with each month, never a walk over every day of a long span.
  void _markRange(List<int> marks, List<int> counts) {
    final start = _rangeStart;
    if (start == null) return;
    final end = _rangeEnd ?? start;
    for (var month = DateTime.january; month <= DateTime.december; month++) {
      final first = DateTime.utc(_focusedYear, month, 1);
      final last = DateTime.utc(_focusedYear, month + 1, 0);
      if (end.isBefore(first) || start.isAfter(last)) continue;
      final from = start.isAfter(first) ? start.day : 1;
      final to = end.isBefore(last) ? end.day : last.day;
      for (var day = from; day <= to; day++) {
        marks[month] |= 1 << (day - 1);
      }
      counts[month] = to - from + 1;
    }
  }

  /// Every picked date in order, grouped by month, a ✕ each. Past dates read
  /// muted and today in the accent; a row tap opens its month on the grid.
  Widget _buildList(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    List<DateTime> sorted,
    DateTime today,
  ) {
    if (sorted.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.datePickerListEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final monthFormat = DateFormat.yMMMM(l10n.localeName);
    final dayFormat = DateFormat.MMMEd(l10n.localeName);
    final months = <List<DateTime>>[];
    final firstIndex = <int>[];
    for (var i = 0; i < sorted.length; i++) {
      final day = sorted[i];
      final open = months.isEmpty ? null : months.last.first;
      if (open == null || open.year != day.year || open.month != day.month) {
        months.add([day]);
        firstIndex.add(i);
      } else {
        months.last.add(day);
      }
    }
    final inSight = _dayInSight(today);
    Widget monthAt(int index, {Key? row}) {
      final days = months[index];
      final offset = firstIndex[index];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormSectionLabel(text: monthFormat.format(days.first)),
          FormRowGroup(
            children: [
              for (var i = 0; i < days.length; i++)
                _listRow(
                  l10n,
                  colorScheme,
                  dayFormat,
                  days[i],
                  key: days[i] == inSight ? row : null,
                  position: offset + i + 1,
                  count: sorted.length,
                  today: today,
                ),
            ],
          ),
        ],
      );
    }

    if (MacLayout.active) {
      // Every row is laid out: where a row lies is known by those before it.
      return _OpenedAtRow(
        builder: (controller, row) => SingleChildScrollView(
          controller: controller,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < months.length; index++)
                monthAt(index, row: row),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      itemCount: months.length,
      itemBuilder: (context, index) => monthAt(index),
    );
  }

  /// The date whose row the Mac's year and list open with: the picked one the
  /// grid was at, else the first of that year's, else the first of all. Today
  /// where none is picked.
  DateTime _dayInSight(DateTime today) {
    final picked = _isRange ? [?_rangeStart, ?_rangeEnd] : _sortedSelection;
    if (picked.contains(_focusedDay)) return _focusedDay;
    return picked.where((day) => day.year == _focusedDay.year).firstOrNull ??
        picked.firstOrNull ??
        today;
  }

  Widget _listRow(
    AppLocalizations l10n,
    ColorScheme colorScheme,
    DateFormat dayFormat,
    DateTime day, {
    required Key? key,
    required int position,
    required int count,
    required DateTime today,
  }) {
    final Color? labelColor;
    if (day == today) {
      labelColor = colorScheme.primary;
    } else if (day.isBefore(today)) {
      labelColor = colorScheme.onSurfaceVariant;
    } else {
      labelColor = null;
    }
    return FormPickerRow(
      key: key,
      label: dayFormat.format(day),
      value: l10n.datePickerListIndex(position, count),
      labelColor: labelColor,
      dividerIndent: FormMetrics.dividerIndentPlain,
      onTap: () => _showMonthOf(day),
      trailingButton: FormTrailingButton(
        icon: Icons.close_rounded,
        tooltip: l10n.eventRemoveDate,
        onPressed: () => setState(() => _selection.remove(day)),
      ),
    );
  }

  /// The repeat action, and the panel it expands into: a unit, a count, a
  /// caption saying exactly what would be added, and Add. The footer owns the
  /// bottom clearance in multi mode, since it is the element on that edge.
  Widget _buildFooter(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
    double bottomClearance,
  ) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 8 + bottomClearance),
      child: _repeatGroup(l10n, theme, colorScheme),
    );
  }

  Widget _repeatGroup(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
  ) => FormRowGroup(
    trailingGap: false,
    children: [
      if (_repeatOpen)
        _buildRepeatPanel(l10n, theme, colorScheme)
      else
        FormActionRow(
          glyph: Icons.repeat_rounded,
          label: l10n.datePickerRepeatPicked,
          onTap: _selection.isEmpty
              ? null
              : () => setState(() => _repeatOpen = true),
        ),
    ],
  );

  Widget _buildRepeatPanel(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final preview = DateStamp.project(
      _selection,
      _repeatUnit,
      _repeatTimes,
      lastDate: widget.lastDate,
    );
    final skipped = preview.skipped > 0
        ? l10n.datePickerRepeatSkipped(preview.skipped)
        : null;
    final String caption;
    if (preview.isEmpty) {
      caption = skipped == null
          ? l10n.datePickerRepeatNothing
          : '${l10n.datePickerRepeatNothing} · $skipped';
    } else {
      final adds = l10n.datePickerRepeatAdds(
        preview.added.length,
        DateFormat.yMMMd(l10n.localeName).format(preview.last!),
      );
      caption = skipped == null ? adds : '$adds · $skipped';
    }
    final isMac = MacLayout.active;
    final rowStyle = isMac
        ? FormLabelValue.labelStyle(colorScheme.onSurface)
        : theme.textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isMac)
            _macSwitch<DateStampUnit>(
              theme,
              values: DateStampUnit.values,
              selected: _repeatUnit,
              labelOf: (unit) => _unitLabel(l10n, unit),
              onSelected: (unit) => setState(() => _repeatUnit = unit),
            )
          else
            SegmentedButton<DateStampUnit>(
              segments: [
                for (final unit in DateStampUnit.values)
                  ButtonSegment<DateStampUnit>(
                    value: unit,
                    label: Text(
                      _unitLabel(l10n, unit),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              selected: {_repeatUnit},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  setState(() => _repeatUnit = selection.first),
            ),
          Row(
            children: [
              Expanded(
                child: Text(l10n.datePickerRepeatTimes, style: rowStyle),
              ),
              IconButton(
                tooltip: l10n.datePickerRepeatFewer,
                icon: const Icon(Icons.remove_rounded),
                onPressed: _repeatTimes > DateStamp.minTimes
                    ? () => setState(() => _repeatTimes--)
                    : null,
              ),
              SizedBox(
                width: 96,
                child: Text(
                  l10n.datePickerRepeatTimesValue(_repeatTimes),
                  textAlign: TextAlign.center,
                  style: rowStyle?.copyWith(
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.datePickerRepeatMore,
                icon: const Icon(Icons.add_rounded),
                onPressed: _repeatTimes < DateStamp.maxTimes
                    ? () => setState(() => _repeatTimes++)
                    : null,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              caption,
              style: theme.textTheme.bodySmall?.copyWith(
                color: preview.isEmpty
                    ? colorScheme.error
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                style: isMac ? _macRepeatButton(theme) : null,
                onPressed: () => setState(() => _repeatOpen = false),
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: isMac ? _macRepeatButton(theme) : null,
                onPressed: preview.isEmpty ? null : () => _applyRepeat(preview),
                child: Text(l10n.datePickerRepeatApply(preview.added.length)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// As a header's action, in the group under the grid.
  static ButtonStyle _macRepeatButton(ThemeData theme) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size(0, PickerMetrics.controlHeight),
    ),
    padding: const WidgetStatePropertyAll(FormMetrics.headerActionPadding),
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: WidgetStatePropertyAll(_macControlStyle(theme)),
  );

  static String _unitLabel(AppLocalizations l10n, DateStampUnit unit) {
    return switch (unit) {
      DateStampUnit.week => l10n.datePickerRepeatWeek,
      DateStampUnit.month => l10n.datePickerRepeatMonth,
      DateStampUnit.year => l10n.datePickerRepeatYear,
    };
  }

  /// Builds one day cell. [now] and [accent] are resolved once per grid
  /// build and threaded in: a month shows ~42 cells, and re-deriving either
  /// per cell allocated a `Color` and read the clock 42 times a frame.
  ///
  /// In range mode the span's two ends are the selected chips and every day
  /// of the span between them sits on a band behind the chip.
  Widget _cell(
    DateTime day,
    Color accent, {
    required bool isOutside,
    required DateTime now,
  }) {
    final isToday = isSameDay(day, now);
    final isSelected = _isSelected(day);
    final isWeekend = CalendarWeekend.isWeekend(day);
    final band = _isRange ? _bandOn(day, accent, isOutside: isOutside) : null;
    final Widget cell = MacLayout.active
        ? PickerCell.day(
            label: '${day.day}',
            accent: accent,
            isSelected: isSelected,
            isToday: isToday,
            todayStyle: _appearance.todayStyle,
            isOutside: isOutside,
            textColor: _appearance.highlightWeekends && isWeekend
                ? CalendarDaysOfWeek.weekendColor(Theme.of(context).colorScheme)
                : null,
            band: band,
            hasLine: _showsLine && !isOutside && isSameDay(day, _focusedDay),
            onTap: day == _clamp(day) ? () => _clickDay(day) : null,
          )
        : CalendarDayCell(
            day: day,
            isToday: isToday,
            isSelected: isSelected,
            isOutside: isOutside,
            isWeekend: isWeekend,
            todayStyle: _appearance.todayStyle,
            highlightWeekends: _appearance.highlightWeekends,
            accent: accent,
          );
    if (_isRange) {
      return band == null ? cell : _rangeBand(day, band: band, cell: cell);
    }
    if (!isOutside && _flashDay == CalendarDatePickerSheet._dateOnly(day)) {
      return _DayFlash(
        key: ValueKey(_flashSerial),
        accent: accent,
        onEnd: () {
          if (mounted) setState(() => _flashDay = null);
        },
        child: cell,
      );
    }
    return cell;
  }

  /// Where a day's disc stands in its cell.
  static double get _discSize =>
      MacLayout.active ? PickerMetrics.cellHeight : CalendarDayCell.chipSize;
  static double get _discTop => MacLayout.active ? 0 : CalendarDayCell.chipTop;

  /// How far the band fades on a neighbouring month's days: as the phone's discs
  /// do, and the Mac's resting text.
  static double get _outsideAlpha => MacLayout.active
      ? PickerMetrics.outsideTextAlpha
      : CalendarDayCell.outsideAlpha;

  /// The span's band on [day], the accent at the avatar's alpha; null off the
  /// span, and for one of a single day.
  Color? _bandOn(DateTime day, Color accent, {required bool isOutside}) {
    final start = _rangeStart;
    final end = _rangeEnd;
    if (start == null || end == null || end == start) return null;
    final date = CalendarDatePickerSheet._dateOnly(day);
    if (date.isBefore(start) || date.isAfter(end)) return null;
    return accent.withValues(
      alpha: EventAvatar.backgroundAlpha * (isOutside ? _outsideAlpha : 1),
    );
  }

  /// The span's [band] under [cell], in two halves so it runs from an end's
  /// centre outwards and is continuous from cell to cell along a row. Square
  /// inside a row; capped only on the row's outer edges, where the span leaves
  /// it — an end's own outer side is the chip's circle.
  Widget _rangeBand(DateTime day, {required Color band, required Widget cell}) {
    final date = CalendarDatePickerSheet._dateOnly(day);
    final column = weekdayColumnOf(date, _appearance.weekStart);
    final cap = Radius.circular(_discSize / 2);
    Widget half({required bool painted, required BorderRadius radius}) {
      return Expanded(
        child: painted
            ? DecoratedBox(
                decoration: BoxDecoration(color: band, borderRadius: radius),
              )
            : const SizedBox.shrink(),
      );
    }

    return Stack(
      children: [
        Positioned(
          top: _discTop,
          height: _discSize,
          left: 0,
          right: 0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              half(
                painted: date != _rangeStart,
                radius: column == 0
                    ? BorderRadius.horizontal(left: cap)
                    : BorderRadius.zero,
              ),
              half(
                painted: date != _rangeEnd,
                radius: column == DateTime.daysPerWeek - 1
                    ? BorderRadius.horizontal(right: cap)
                    : BorderRadius.zero,
              ),
            ],
          ),
        ),
        cell,
      ],
    );
  }

  /// The same bar on the Mac, clear of the day's disc, and what the grid's own
  /// label leaves out of every day: that it is a button, and its state.
  Widget _macMarker(
    DateTime day, {
    required AppLocalizations l10n,
    required ColorScheme colorScheme,
  }) {
    final isOn = day == _clamp(day);
    final isBusy =
        isOn &&
        (widget.dayLoad?.call(CalendarDatePickerSheet._dateOnly(day)) ?? 0) > 0;
    return Positioned(
      top: PickerMetrics.busyBarTop,
      left: 0,
      right: 0,
      height: PickerMetrics.busyBarSize.height,
      child: Semantics(
        button: true,
        enabled: isOn ? null : false,
        selected: _isSelected(day),
        label: isBusy ? l10n.datePickerBusyDay : null,
        child: IgnorePointer(
          child: !isBusy
              ? null
              : Center(
                  child: SizedBox.fromSize(
                    size: PickerMetrics.busyBarSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant,
                        borderRadius: BorderRadius.circular(
                          PickerMetrics.busyBarSize.height / 2,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// A single neutral bar marking a day that already carries events, so the
  /// user can see a day is busy before scheduling onto it. Deliberately not
  /// category-coloured: this is a "taken" signal, not a second calendar.
  Widget _marker(
    DateTime day, {
    required AppLocalizations l10n,
    required Color busyColor,
  }) {
    final load = widget.dayLoad;
    if (load == null) return const SizedBox.shrink();
    final count = load(CalendarDatePickerSheet._dateOnly(day));
    if (count <= 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(
          label: l10n.datePickerBusyDay,
          child: Container(
            width: 16,
            height: 3,
            decoration: BoxDecoration(
              color: busyColor,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a view that scrolls inside the Mac's window with one of its rows whole
/// in it, and leaves it alone after that. [builder] puts the key it is given on
/// that row.
///
/// Only this view is scrolled: `Scrollable.ensureVisible` would move the window's
/// own body too, and with it the switch under the pointer.
class _OpenedAtRow extends StatefulWidget {
  final Widget Function(ScrollController controller, Key? row) builder;

  const _OpenedAtRow({required this.builder});

  @override
  State<_OpenedAtRow> createState() => _OpenedAtRowState();
}

class _OpenedAtRowState extends State<_OpenedAtRow> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _row = GlobalKey();

  /// Where the row lies is known once it is laid out, so the first frame, which
  /// stands at the top, is not painted.
  bool _isPlaced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final row = _row.currentContext?.findRenderObject();
      if (row != null && _controller.hasClients) {
        _controller.position.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
      setState(() => _isPlaced = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: _isPlaced ? 1 : 0,
    child: widget.builder(_controller, _isPlaced ? null : _row),
  );
}

/// Rings the day the date wheel brought the grid to, fading once — the year
/// grid's jump flash on a day's chip — so the eye finds the day a tap now
/// confirms. The ring stands clear of the chip, which is already the accent,
/// and holds until the wheel's sheet has left before it fades. Paint only,
/// above the cell; it takes no taps.
class _DayFlash extends StatelessWidget {
  /// The ring's outer diameter: the chip, the air around it, the stroke.
  static double get _ringSize =>
      _CalendarDatePickerSheetState._discSize +
      2 * (FormMetrics.pickFlashRingGap + FormMetrics.pickFlashRingWidth);

  final Color accent;
  final VoidCallback onEnd;
  final Widget child;

  const _DayFlash({
    super.key,
    required this.accent,
    required this.onEnd,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: FormMetrics.pickFlashDuration,
      curve: const Interval(
        FormMetrics.pickFlashHoldFraction,
        1,
        curve: Curves.easeOutCubic,
      ),
      onEnd: onEnd,
      child: child,
      builder: (context, strength, child) => Stack(
        // The Mac's ring stands out of its cell, as the focus line does.
        clipBehavior: MacLayout.active ? Clip.none : Clip.hardEdge,
        children: [
          child!,
          if (strength > 0)
            Positioned(
              top:
                  _CalendarDatePickerSheetState._discTop -
                  (_ringSize - _CalendarDatePickerSheetState._discSize) / 2,
              height: _ringSize,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: SizedBox.square(
                    dimension: _ringSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accent.withValues(alpha: strength),
                          width: FormMetrics.pickFlashRingWidth,
                        ),
                        color: accent.withValues(
                          alpha: FormMetrics.pickFlashFillAlpha * strength,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
