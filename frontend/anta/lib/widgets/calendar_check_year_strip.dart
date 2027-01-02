import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../bloc/calendar_checks/calendar_check_detail_bloc.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/report_labels.dart';
import 'calendar_check_strip.dart';
import 'focus_ring.dart';
import 'form_rows.dart';
import 'report_category_group.dart'
    show reportCaptionLines, reportCaptionStyleOf;

/// What one mark of a check's strip stands for where it can be read: a period
/// that has begun, or the month of a check whose marks are months. A mark to
/// come has none.
final class CheckMarkReading {
  const CheckMarkReading.period(this.slot, CheckPeriodResult this.period)
    : month = null,
      kept = 0,
      decided = 0;

  const CheckMarkReading.month(
    this.slot,
    DateTime this.month, {
    required this.kept,
    required this.decided,
  }) : period = null;

  final int slot;

  /// The one period of the mark; null for a month's.
  final CheckPeriodResult? period;

  /// The first day of the month the mark stands for; null for a period's.
  final DateTime? month;

  /// A month's tally, as its label in the list says it.
  final int kept;
  final int decided;

  /// The first day of what the mark stands for.
  DateTime get start => month ?? period!.start;
}

/// One year of a check's periods as marks on fixed slots (the pages spec
/// §3.4, AS): a week by its index in the year by its middle day on
/// [CheckMetrics.yearWeekSlots], a month on twelve, a daily check's days as
/// twelve month shares (the Checks page's form 3), a yearly check's years
/// on [CheckMetrics.historyYears] + 1, oldest first. The running year's
/// slots after today wear the ring of a period to come, as the Checks
/// page's year does.
final class CheckYearMarks {
  const CheckYearMarks._({
    required this.marks,
    required this.slots,
    required this.axis,
    required this.toCome,
    required this.open,
    required this.readings,
  });

  final List<CheckMark> marks;
  final int slots;

  /// The axis's names, oldest first: a month's at its first slot, a year's
  /// at its own. A strip of weeks or of a custom shape's periods names a
  /// month at the first period whose middle day it holds, so its row stands
  /// as a weekly check's does.
  final List<({int slot, String short, String narrow})> axis;

  /// What the strip row says is still to come: the slots after today, a
  /// daily check's days after it.
  final int toCome;

  /// The running period is in [CheckDetailShown.year] and still open.
  final bool open;

  /// The marks that stand for something already begun, oldest first, one to a
  /// slot: what the Mac's strip reads and opens.
  final List<CheckMarkReading> readings;

  /// [year]'s marks on [state]'s check, its axis named in [locale].
  factory CheckYearMarks.of(
    CheckDetailShown state,
    CheckHistoryYear year, {
    required String locale,
  }) {
    final kind = state.kind;
    final today = state.today;
    final open = year.periods.any(
      (p) => p.running && p.state == CheckPeriodState.open,
    );
    final months = _Months.of(locale);
    if (!kind.isCalendar) {
      return _ofShape(state, year, open: open, months: months, locale: locale);
    }
    // A period past a check's last day does not exist (EW): none of its
    // slots is still to come.
    final until = state.until;
    bool toCome(DateTime start) =>
        start.isAfter(today) && (until == null || !start.isAfter(until));
    switch (kind.unit) {
      case TargetPeriod.week:
        final weekStart = state.appearance.weekStart.weekday;
        final periods = CalendarCheckPeriods(
          TargetPeriod.week,
          weekStart: weekStart,
        );
        final timeframe = CheckTimeframe.holding(
          CheckScale.year,
          DateTime.utc(year.year, DateTime.july),
          weekStart: weekStart,
        );
        final listed = timeframe.periodsIn(periods, today: today);
        final slotOf = {for (var i = 0; i < listed.length; i++) listed[i]: i};
        // A week has no slot only while the day has moved past the read
        // that drew it (a state still reading, or put back after a read
        // that threw): the running week of New Year's Eve is listed in the
        // year after once the day turns, and one running over New Year is
        // listed by its middle day once it closes. Its tally beside the
        // strip is as old for those frames, and the read under the new day
        // redraws both, so it is left out rather than drawn on a slot that
        // is another week's.
        final placed = [
          for (final period in year.periods)
            if (slotOf[period.start] case final slot?) (slot, period),
        ];
        final ahead = [
          for (var i = 0; i < listed.length; i++)
            if (toCome(listed[i])) i,
        ];
        return CheckYearMarks._(
          marks: [
            ..._marksOf(placed),
            for (final i in ahead) CheckMark(i, CheckMarkKind.future),
          ],
          slots: CheckMetrics.yearWeekSlots,
          axis: _axisOf(listed, periods, year: year.year, months: months),
          toCome: ahead.length,
          open: open,
          readings: _readingsOf(placed),
        );
      case TargetPeriod.month:
        final ahead = [
          if (year.year == today.year)
            for (var m = today.month + 1; m <= DateTime.monthsPerYear; m++)
              if (toCome(DateTime.utc(year.year, m))) m,
        ];
        final placed = [
          for (final period in year.periods) (period.start.month - 1, period),
        ];
        return CheckYearMarks._(
          marks: [
            ..._marksOf(placed),
            for (final m in ahead) CheckMark(m - 1, CheckMarkKind.future),
          ],
          slots: DateTime.monthsPerYear,
          axis: months.everyMonth,
          toCome: ahead.length,
          open: open,
          readings: _readingsOf(placed),
        );
      case TargetPeriod.day:
        final since = state.since;
        final marks = <CheckMark>[];
        for (final share in _sharesOf(year, today, since, until)) {
          if (share.afterEnd) continue;
          if (share.afterToday) {
            if (toCome(DateTime.utc(year.year, share.month))) {
              marks.add(CheckMark(share.month - 1, CheckMarkKind.future));
            }
          } else if (!share.beforeStart) {
            marks.add(
              CheckMark.share(
                share.month - 1,
                share: share.share,
                decided: share.decided > 0,
                running: share.running,
              ),
            );
          }
        }
        return CheckYearMarks._(
          marks: marks,
          slots: DateTime.monthsPerYear,
          axis: months.everyMonth,
          toCome: _daysAfter(today, year.year, until),
          open: open,
          readings: _monthReadingsOf(year, [
            for (final period in year.periods) period.start.month,
          ]),
        );
      case TargetPeriod.year:
        final first = today.year - CheckMetrics.historyYears;
        final format = DateFormat('yy', locale);
        final placed = [
          for (final period in year.periods)
            if (period.start.year >= first) (period.start.year - first, period),
        ];
        return CheckYearMarks._(
          marks: _marksOf(placed),
          slots: CheckMetrics.historyYears + 1,
          axis: [
            for (var i = 0; i <= CheckMetrics.historyYears; i++)
              (
                slot: i,
                short: format.format(DateTime.utc(first + i)),
                narrow: format.format(DateTime.utc(first + i)),
              ),
          ],
          toCome: 0,
          open: open,
          readings: _readingsOf(placed),
        );
    }
  }

  static List<CheckMark> _marksOf(List<(int, CheckPeriodResult)> placed) => [
    for (final (slot, period) in placed)
      CheckMark(slot, CheckMark.kindOf(period)),
  ];

  /// Of two periods on one slot the later is read, as it is the one drawn
  /// over the other.
  static List<CheckMarkReading> _readingsOf(
    List<(int, CheckPeriodResult)> placed,
  ) {
    final bySlot = <int, CheckMarkReading>{
      for (final (slot, period) in placed)
        if (CheckMark.kindOf(period) != CheckMarkKind.future)
          slot: CheckMarkReading.period(slot, period),
    };
    return bySlot.values.toList()..sort((a, b) => a.slot.compareTo(b.slot));
  }

  /// The months of [year] that hold a period, counted as the list's month
  /// labels count them; [monthsOf] is each period's month.
  static List<CheckMarkReading> _monthReadingsOf(
    CheckHistoryYear year,
    List<int> monthsOf,
  ) {
    final held = List.filled(DateTime.monthsPerYear, false);
    final kept = List.filled(DateTime.monthsPerYear, 0);
    final decided = List.filled(DateTime.monthsPerYear, 0);
    for (final (i, period) in year.periods.indexed) {
      final slot = monthsOf[i] - 1;
      held[slot] = true;
      if (period.state == CheckPeriodState.kept) kept[slot]++;
      if (period.decided) decided[slot]++;
    }
    return [
      for (var slot = 0; slot < DateTime.monthsPerYear; slot++)
        if (held[slot])
          CheckMarkReading.month(
            slot,
            DateTime.utc(year.year, slot + 1),
            kept: kept[slot],
            decided: decided[slot],
          ),
    ];
  }

  /// The month names under a strip of [listed] periods, one slot each: a
  /// month's at the first slot whose period has its middle day in it — the
  /// day that put the period in the year — so a shape of two months names
  /// every second month, which is what its slots hold.
  static List<({int slot, String short, String narrow})> _axisOf(
    List<DateTime> listed,
    CalendarCheckPeriods periods, {
    required int year,
    required _Months months,
  }) {
    final axis = <({int slot, String short, String narrow})>[];
    for (var i = 0; i < listed.length; i++) {
      final middle = periods.middleOf(listed[i]);
      // The running period keeps its slot across New Year (AS), but a name
      // from the year beside would set the axis's pitch for the whole year:
      // "Dec" at slot 0 and "Jan" at 1 leave room for letters only.
      if (middle.year != year) continue;
      final month = middle.month;
      if (axis.isNotEmpty && axis.last.short == months.short[month - 1]) {
        continue;
      }
      axis.add((
        slot: i,
        short: months.short[month - 1],
        narrow: months.narrow[month - 1],
      ));
    }
    return axis;
  }

  /// The days of [year] after [today], up to [until] when the check has a
  /// last day: what a daily check's strip says is still to come, in the
  /// unit its tally counts — never its month shares, though a month still
  /// to come keeps its ring.
  static int _daysAfter(DateTime today, int year, DateTime? until) {
    final first = DateTime.utc(year);
    final from = today.isBefore(first)
        ? first
        : DateTime.utc(today.year, today.month, today.day + 1);
    final end = DateTime.utc(year + 1);
    final to = until != null && until.isBefore(end)
        ? DateTime.utc(until.year, until.month, until.day + 1)
        : end;
    return math.max(0, to.difference(from).inDays);
  }

  /// The month a period of [state]'s check counts in on a year drawn as
  /// month shares: a day its own, the running period today's, any other
  /// period its middle day's — the day that put it in the year. [periods]
  /// is `state.periods`, which builds the check's layout on every read: a
  /// caller asking for a year's periods reads it once and passes it.
  static int monthOf(
    CheckDetailShown state,
    CheckPeriodResult period, {
    CalendarCheckPeriods? periods,
  }) {
    if (state.kind == TargetPeriod.day) return period.start.month;
    if (period.running) return state.today.month;
    return (periods ?? state.periods).middleOf(period.start).month;
  }

  /// A custom shape's year by its length (FA): shorter than a week, the
  /// daily form's twelve month shares; from a week up to a year, one mark
  /// per period on [CheckTimeframe.slotsOf]'s slots, oldest first, over the
  /// weekly strip's month axis — each month named at the first period whose
  /// middle day it holds; a year or longer, the yearly form, each period on
  /// the year it starts in.
  static CheckYearMarks _ofShape(
    CheckDetailShown state,
    CheckHistoryYear year, {
    required bool open,
    required _Months months,
    required String locale,
  }) {
    final kind = state.kind;
    final today = state.today;
    final until = state.until;
    final periods = state.periods;
    bool toCome(DateTime start) =>
        start.isAfter(today) && (until == null || !start.isAfter(until));
    List<DateTime> listed() => CheckTimeframe.holding(
      CheckScale.year,
      DateTime.utc(year.year, DateTime.july),
      weekStart: state.appearance.weekStart.weekday,
    ).periodsIn(periods, today: today);
    if (CalendarCheckPeriods.isShorter(kind, TargetPeriod.week)) {
      // Before the start is the service's (AS): months before the one the
      // first period counts in, its middle day's — today's while it runs —
      // so a 6-day period from Jan 30 leaves January out on both.
      final since = state.since;
      final firstDay = since == null
          ? null
          : periods.holds(since, today)
          ? today
          : periods.middleOf(since);
      final marks = <CheckMark>[];
      final monthsOf = [
        for (final period in year.periods)
          monthOf(state, period, periods: periods),
      ];
      for (var month = 1; month <= DateTime.monthsPerYear; month++) {
        final first = DateTime.utc(year.year, month);
        final last = DateTime.utc(year.year, month + 1, 0);
        // After the check's last day no period exists (§11.3.3).
        if (until != null && first.isAfter(until)) continue;
        if (first.isAfter(today)) {
          if (toCome(first)) {
            marks.add(CheckMark(month - 1, CheckMarkKind.future));
          }
          continue;
        }
        if (firstDay != null &&
            first.isBefore(DateTime.utc(firstDay.year, firstDay.month))) {
          continue;
        }
        var kept = 0, decided = 0;
        for (var i = 0; i < year.periods.length; i++) {
          if (monthsOf[i] != month) continue;
          final period = year.periods[i];
          if (period.state == CheckPeriodState.kept) kept++;
          if (period.decided) decided++;
        }
        marks.add(
          CheckMark.share(
            month - 1,
            share: decided == 0 ? 0 : kept / decided,
            decided: decided > 0,
            running: _runs(first, last, today: today, until: until),
          ),
        );
      }
      return CheckYearMarks._(
        marks: marks,
        slots: DateTime.monthsPerYear,
        axis: months.everyMonth,
        toCome: listed().where(toCome).length,
        open: open,
        readings: _monthReadingsOf(year, monthsOf),
      );
    }
    final slots = CheckTimeframe.slotsOf(kind, CheckScale.year);
    if (slots != null) {
      final starts = listed();
      final slotOf = {for (var i = 0; i < starts.length; i++) starts[i]: i};
      final ahead = [
        for (var i = 0; i < starts.length; i++)
          if (toCome(starts[i])) i,
      ];
      // As a week's: a period listed under another year once the day has
      // moved past the read is left out rather than misplaced.
      final placed = [
        for (final period in year.periods)
          if (slotOf[period.start] case final slot? when slot < slots)
            (slot, period),
      ];
      return CheckYearMarks._(
        marks: [
          ..._marksOf(placed),
          for (final i in ahead)
            if (i < slots) CheckMark(i, CheckMarkKind.future),
        ],
        slots: slots,
        axis: _axisOf(starts, periods, year: year.year, months: months),
        toCome: ahead.length,
        open: open,
        readings: _readingsOf(placed),
      );
    }
    final first = today.year - CheckMetrics.historyYears;
    final format = DateFormat('yy', locale);
    // The oldest period can start before the history's first year, its first
    // day floored inside it: it sits on that year's slot.
    final placed = [
      for (final period in year.periods)
        if (!period.end.isBefore(DateTime.utc(first)))
          (math.max(period.start.year, first) - first, period),
    ];
    return CheckYearMarks._(
      marks: _marksOf(placed),
      slots: CheckMetrics.historyYears + 1,
      axis: [
        for (var i = 0; i <= CheckMetrics.historyYears; i++)
          (
            slot: i,
            short: format.format(DateTime.utc(first + i)),
            narrow: format.format(DateTime.utc(first + i)),
          ),
      ],
      toCome: 0,
      open: open,
      readings: _readingsOf(placed),
    );
  }

  /// Whether the month from [first] to [last] is running: it holds [today]
  /// and the check has not ended by then (EW) — a check that ended on the
  /// 5th has no running month on the 20th.
  static bool _runs(
    DateTime first,
    DateTime last, {
    required DateTime today,
    required DateTime? until,
  }) =>
      !today.isBefore(first) &&
      !today.isAfter(last) &&
      (until == null || !today.isAfter(until));

  /// A daily check's twelve months as the Checks page's year shares them:
  /// a day counts in its own month, the running one in today's; a month
  /// before the first period's is before the start, one starting after
  /// [until] after the end.
  static List<CheckMonthShare> _sharesOf(
    CheckHistoryYear year,
    DateTime today,
    DateTime? since,
    DateTime? until,
  ) => [
    for (var month = 1; month <= DateTime.monthsPerYear; month++)
      () {
        var kept = 0, decided = 0;
        for (final period in year.periods) {
          if (period.start.month != month) continue;
          if (period.state == CheckPeriodState.kept) kept++;
          if (period.decided) decided++;
        }
        final first = DateTime.utc(year.year, month);
        final last = DateTime.utc(year.year, month + 1, 0);
        return CheckMonthShare(
          month: month,
          kept: kept,
          decided: decided,
          running: _runs(first, last, today: today, until: until),
          afterToday: first.isAfter(today),
          beforeStart:
              since != null &&
              first.isBefore(DateTime.utc(since.year, since.month)),
          afterEnd: until != null && first.isAfter(until),
        );
      }(),
  ];
}

/// The month names an axis draws, per locale: `MMM`, and the narrow letter
/// where those do not fit.
final class _Months {
  _Months._(String locale)
    : short = _names(DateFormat.MMM(locale)),
      narrow = _names(DateFormat('MMMMM', locale));

  static final Map<String, _Months> _byLocale = {};

  factory _Months.of(String locale) =>
      _byLocale.putIfAbsent(locale, () => _Months._(locale));

  final List<String> short;
  final List<String> narrow;

  late final List<({int slot, String short, String narrow})> everyMonth = [
    for (var i = 0; i < DateTime.monthsPerYear; i++)
      (slot: i, short: short[i], narrow: narrow[i]),
  ];

  static List<String> _names(DateFormat format) => [
    for (var month = 1; month <= DateTime.monthsPerYear; month++)
      format.format(DateTime.utc(0, month)),
  ];
}

/// The strip row of a check's page (§3.4): the year's tally, what it
/// missed and left out, and its periods as one strip over an axis. One node,
/// not a button: the period rows under it are what opens.
///
/// On the Mac each mark answers too: under the pointer or the keys the second
/// line reads its period in the words of its row, and a click or Return asks
/// for it ([onOpen], [onOpenMonth]).
class CalendarCheckYearStripRow extends FormDividedRow {
  const CalendarCheckYearStripRow({
    super.key,
    required this.state,
    required this.year,
    required this.labels,
    required this.captionLines,
    required this.captionWidth,
    required this.marks,
    this.onOpen,
    this.onOpenMonth,
    this.openPeriod,
  });

  final CheckDetailShown state;

  /// What is drawn — while the state reads, the year drawn before.
  final CheckHistoryYear year;
  final CheckLabels labels;

  /// From the strip's templates ([CheckLabels.yearStripTemplates]), so a
  /// year with more periods never grows the row; on the Mac over the widest
  /// reading as well.
  final int captionLines;

  /// The width the caption is laid out at.
  final double captionWidth;

  /// [CheckYearMarks.of] for [state] and [year], kept by
  /// [CalendarCheckYearList]: a daily year is a scan of its days per
  /// month, and the row builds on every emit.
  final CheckYearMarks marks;

  /// Asked for a mark's period on the Mac, with the context of its target for
  /// what opens beside it. Null leaves the marks to be read alone.
  final void Function(CheckPeriodResult period, BuildContext mark)? onOpen;

  /// Asked for a mark's month, by its first day, where the marks are months.
  final ValueChanged<DateTime>? onOpenMonth;

  /// The first day of the period that is open, whose mark wears a ring on the
  /// Mac; null while none is.
  final DateTime? openPeriod;

  @override
  double get dividerIndent => RowMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) =>
      MacLayout.active ? _ReadStrip(strip: this) : _row();

  String get _spoken => labels.yearStripSpoken(
    state.isYearly
        ? labels.l10n.calendarCheckYears
        : DateFormat.y(labels.l10n.localeName).format(DateTime.utc(year.year)),
    year,
    state.kind,
    open: marks.open,
    toCome: marks.toCome,
  );

  Widget _row({String? caption}) {
    final kind = state.kind;
    return FormMeterRow(
      label: labels.yearStripLabel(year, kind),
      // "Respectat 4 din 5 săptămâni" is one bound run: at 2.0 it broke
      // "săp|tămâni" (EA).
      unbindLabelToFit: true,
      caption: caption ?? labels.yearStripCaption(year, kind),
      captionLines: captionLines,
      reserveUnderLabel: true,
      chart: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CalendarCheckStrip(
            marks: marks.marks,
            slots: marks.slots,
            dimmed: !state.check.enabled,
          ),
          // Every form has an axis, and its line stays when this year names
          // no month (FX): a period over half a year long can be listed
          // under the year beside, and the row must not shrink under ◄.
          const SizedBox(height: ReportMetrics.yearAxisPadding),
          CheckYearAxis(entries: marks.axis, slots: marks.slots),
        ],
      ),
      onTap: null,
      semanticsLabel: _spoken,
      identifier: SemanticsIds.checkDetailStrip,
    );
  }
}

/// The Mac's strip row: [CalendarCheckYearStripRow]'s own, with the marks as
/// targets laid over it ([CheckMetrics.stripTargetHeight]). The row is drawn
/// as if they were not there, so it is no taller for them.
///
/// The marks are one stop of Tab. One of them is always the one the keys are
/// on, the newest until a key or a click says another; a target of its own
/// stands on it, which has the focus, its ring and its node, and which what
/// opens beside the mark is anchored to.
class _ReadStrip extends StatefulWidget {
  const _ReadStrip({required this.strip});

  final CalendarCheckYearStripRow strip;

  @override
  State<_ReadStrip> createState() => _ReadStripState();
}

class _ReadStripState extends State<_ReadStrip> {
  late final FocusNode _node = FocusNode(
    debugLabel: 'Check strip',
    onKeyEvent: _onKey,
  )..addListener(_onFocus);

  /// On the target of the mark being read, which moves with it.
  final GlobalKey _mark = GlobalKey();

  /// The slot under the pointer, while its mark can be read.
  int? _over;

  /// The slot the keys are on, once one was chosen.
  int? _on;

  /// What the button went down on, which is what letting it go asks for.
  CheckMarkReading? _pressed;

  /// The ring's distance from its tile: clear of it, or a ring on a kept
  /// period would be a wider tile.
  static const double _ringOutset =
      CheckMetrics.runningKeylineWidth + ShellMetrics.focusRingWidth;
  static const BorderRadius _ringCorners = BorderRadius.all(
    Radius.circular(ReportMetrics.whenCellRadius + _ringOutset),
  );

  List<CheckMarkReading> get _readings => widget.strip.marks.readings;

  CheckMarkReading? _at(int? slot) => slot == null
      ? null
      : _readings.where((mark) => mark.slot == slot).firstOrNull;

  /// The mark being read: the pointer's, else the keys'.
  CheckMarkReading? get _current =>
      _at(_over) ?? _at(_on) ?? _readings.lastOrNull;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  void _onFocus() => setState(() {});

  void _onOver(int? slot) {
    final over = _at(slot)?.slot;
    if (over != _over) setState(() => _over = over);
  }

  /// Puts the keys on the mark [by] further on, and takes the reading from a
  /// pointer that rests on another.
  void _step(int by) {
    final current = _current;
    if (current == null) return;
    final to = (_readings.indexOf(current) + by).clamp(0, _readings.length - 1);
    setState(() {
      _on = _readings[to].slot;
      _over = null;
    });
  }

  bool _opens(CheckMarkReading mark) => mark.period == null
      ? widget.strip.onOpenMonth != null
      : widget.strip.onOpen != null;

  void _ask(CheckMarkReading mark) {
    final target = _mark.currentContext;
    if (mark.period case final period?) {
      if (target != null) widget.strip.onOpen?.call(period, target);
    } else {
      widget.strip.onOpenMonth?.call(mark.start);
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // With one of these they are the menu bar's: ⌘← is the year before.
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _step(-1);
      case LogicalKeyboardKey.arrowRight:
        _step(1);
      case LogicalKeyboardKey.home:
        _step(-_readings.length);
      case LogicalKeyboardKey.end:
        _step(_readings.length);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        final current = _current;
        if (event is KeyDownEvent && current != null) _ask(current);
      case LogicalKeyboardKey.escape:
        _node.unfocus();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// [mark] in the words of its row in the list.
  String _wordsOf(CheckMarkReading mark) {
    final CalendarCheckYearStripRow(:labels, :state) = widget.strip;
    return switch (mark.period) {
      final period? =>
        '${labels.periodLabel(period, state.kind)}${ReportLabels.separator}'
            '${labels.periodCaption(period, state.check)}',
      null => _monthWords(mark, ReportLabels.separator),
    };
  }

  String _spokenOf(CheckMarkReading mark) {
    final CalendarCheckYearStripRow(:labels, :state) = widget.strip;
    return switch (mark.period) {
      final period? => labels.periodSpoken(
        period,
        state.check,
        kind: state.kind,
      ),
      null => _monthWords(mark, ReportLabels.spokenSeparator),
    };
  }

  String _monthWords(CheckMarkReading mark, String separator) {
    final labels = widget.strip.labels;
    return [
      labels.monthName(mark.start.year, mark.start.month),
      if (mark.decided > 0)
        labels.l10n.calendarCheckKeptCount(mark.kept, mark.decided),
    ].join(separator);
  }

  /// [words] with the lines they leave of the caption's under them, so that
  /// nothing over the marks moves as one that takes more lines is read.
  String _filled(BuildContext context, String words) {
    final CalendarCheckYearStripRow(:captionLines, :captionWidth) =
        widget.strip;
    if (captionLines == 1) return words;
    final taken = reportCaptionLines(
      [words],
      style: reportCaptionStyleOf(context),
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      width: captionWidth,
    );
    return taken < captionLines ? words + '\n' * (captionLines - taken) : words;
  }

  @override
  Widget build(BuildContext context) {
    final strip = widget.strip;
    final current = _current;
    final isRead = current != null && (_over != null || _node.hasFocus);
    final row = strip._row(
      caption: _filled(
        context,
        isRead
            ? _wordsOf(current)
            : strip.labels.yearStripCaption(strip.year, strip.state.kind),
      ),
    );
    if (current == null) return row;
    final at = _readings.indexOf(current);
    final before = at > 0 ? _readings[at - 1] : null;
    final after = at < _readings.length - 1 ? _readings[at + 1] : null;
    VoidCallback? step(CheckMarkReading? to, int by) => to == null
        ? null
        : () {
            _step(by);
            _node.requestFocus();
          };
    return Semantics(
      container: true,
      explicitChildNodes: true,
      slider: true,
      focusable: true,
      focused: _node.hasFocus,
      identifier: SemanticsIds.checkDetailStrip,
      label: strip._spoken,
      value: _spokenOf(current),
      increasedValue: after == null ? null : _spokenOf(after),
      decreasedValue: before == null ? null : _spokenOf(before),
      onIncrease: step(after, 1),
      onDecrease: step(before, -1),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ExcludeSemantics(child: row),
          Positioned(
            left: RowMetrics.groupInset,
            right: FormMetrics.rowEndPadding,
            // The strip's middle, counted up from the row's end.
            bottom:
                RowMetrics.twoLinePadding.bottom +
                CheckYearAxis.heightOf(
                  MediaQuery.textScalerOf(context),
                  CheckYearAxis.styleOf(context),
                ) +
                ReportMetrics.yearAxisPadding +
                (CheckMetrics.markHeight - CheckMetrics.stripTargetHeight) / 2,
            height: CheckMetrics.stripTargetHeight,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _targets(context, constraints.maxWidth, current),
            ),
          ),
        ],
      ),
    );
  }

  Widget _targets(
    BuildContext context,
    double width,
    CheckMarkReading current,
  ) {
    final strip = widget.strip;
    final slots = strip.marks.slots;
    final size = Size(width, CheckMetrics.markHeight);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    Rect tileOf(int slot) => CalendarCheckStripPainter.tileOf(
      slot,
      slots: slots,
      size: size,
      devicePixelRatio: ratio,
    );
    int slotAt(Offset at) => CalendarCheckStripPainter.slotAt(
      at.dx,
      slots: slots,
      size: size,
      devicePixelRatio: ratio,
    );
    final over = _at(_over);
    final opens = _opens(current);
    final tile = tileOf(current.slot);
    final openPeriod = strip.openPeriod;
    final open = openPeriod == null
        ? null
        : _readings
              .where((mark) => mark.period?.start == openPeriod)
              .firstOrNull;
    return MouseRegion(
      cursor: over != null && opens
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (event) => _onOver(slotAt(event.localPosition)),
      onHover: (event) => _onOver(slotAt(event.localPosition)),
      onExit: (_) => _onOver(null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (details) {
          final pressed = _at(slotAt(details.localPosition));
          _pressed = pressed;
          if (pressed != null) setState(() => _on = pressed.slot);
        },
        onTap: () {
          if (_pressed case final pressed?) _ask(pressed);
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (open != null)
              Positioned.fromRect(
                rect: tileOf(open.slot)
                    .shift(
                      const Offset(
                        0,
                        (CheckMetrics.stripTargetHeight -
                                CheckMetrics.markHeight) /
                            2,
                      ),
                    )
                    .inflate(_ringOutset),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: _ringCorners,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.primary,
                      width: ShellMetrics.focusRingWidth,
                    ),
                  ),
                ),
              ),
            Positioned(
              key: const ValueKey(#mark),
              left: tile.left - _ringOutset,
              width: tile.width + 2 * _ringOutset,
              top: 0,
              height: CheckMetrics.stripTargetHeight,
              child: Semantics(
                key: _mark,
                container: true,
                identifier: SemanticsIds.checkDetailMark(current.start),
                label: _spokenOf(current),
                button: opens,
                selected: identical(current, open),
                onTap: opens ? () => _ask(current) : null,
                child: FocusRing(
                  borderRadius: _ringCorners,
                  child: Focus(
                    focusNode: _node,
                    includeSemantics: false,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: _ringCorners,
                        color: over != null && opens
                            ? Theme.of(context).hoverColor
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The names under a check's strip — the Months card's axis rule, but for
/// one step (DJ): the short names at the smallest of
/// [ReportMetrics.yearAxisSteps] whose names keep
/// [ReportMetrics.axisLabelMinGap] where they are drawn, else the narrow
/// ones — except that once the axis steps, the short names scaled down to
/// no less than [CheckMetrics.yearAxisMinScale] come before the letters.
/// Each is centred on its tile and kept inside the strip, in a box of one
/// line it shrinks to. Measured once per width, scale, style, pixel ratio
/// and names.
/// Decoration: the row's spoken label is its twin.
class CheckYearAxis extends StatefulWidget {
  const CheckYearAxis({super.key, required this.entries, required this.slots});

  final List<({int slot, String short, String narrow})> entries;
  final int slots;

  /// The axis's line style: the section label's size and line, in
  /// `onSurfaceVariant`.
  static TextStyle styleOf(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: RowMetrics.sectionLabelFontSize,
        height: FormSectionLabel.textStyle(theme)?.height,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  /// The axis's height at [scaler] in [style]: one line.
  static double heightOf(TextScaler scaler, TextStyle style) =>
      scaler.scale(style.fontSize!) * (style.height ?? 1);

  @override
  State<CheckYearAxis> createState() => _CheckYearAxisState();
}

class _CheckYearAxisState extends State<CheckYearAxis> {
  Object? _key;
  List<({int slot, String name, double width})> _shown = const [];

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = CheckYearAxis.styleOf(context);
    final line = CheckYearAxis.heightOf(scaler, style);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: line,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (width <= 0 || widget.entries.isEmpty) {
              return const SizedBox.shrink();
            }
            final direction = Directionality.of(context);
            final key = (
              width: width,
              scaler: scaler,
              style: style,
              direction: direction,
              slots: widget.slots,
              ratio: ratio,
              names: widget.entries.map((e) => '${e.slot} ${e.short}').join(),
            );
            final size = Size(width, CheckMetrics.markHeight);
            if (key != _key) {
              _key = key;
              _shown = _layOut(size, scaler, style, direction, ratio);
            }
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final shown in _shown)
                  _name(
                    shown.name,
                    textWidth: math.min(shown.width, width),
                    centre: CalendarCheckStripPainter.tileOf(
                      shown.slot,
                      slots: widget.slots,
                      size: size,
                      devicePixelRatio: ratio,
                    ).center.dx,
                    width: width,
                    line: line,
                    style: style,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<({int slot, String name, double width})> _layOut(
    Size size,
    TextScaler scaler,
    TextStyle style,
    TextDirection direction,
    double ratio,
  ) {
    final width = size.width;
    final widths = <String, double>{};
    double measure(String text) => widths.putIfAbsent(text, () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final measured = painter.width;
      painter.dispose();
      return measured;
    });

    final entries = widget.entries;
    final pitch = (width + ReportMetrics.columnGap) / widget.slots;
    // Weeks name a month every four or five slots: the closest two decide.
    var apart = widget.slots;
    for (var i = 1; i < entries.length; i++) {
      apart = math.min(apart, entries[i].slot - entries[i - 1].slot);
    }
    final namePitch = apart * pitch;
    final shortWidest = entries.map((e) => measure(e.short)).reduce(math.max);
    final narrowWidest = entries.map((e) => measure(e.narrow)).reduce(math.max);
    bool fits(double widest, int step) =>
        step * namePitch >= widest + ReportMetrics.axisLabelMinGap;
    double centreOf(int slot) => CalendarCheckStripPainter.tileOf(
      slot,
      slots: widget.slots,
      size: size,
      devicePixelRatio: ratio,
    ).center.dx;
    // The largest scale, at most 1, at which the names of a form [step]
    // apart keep the gap where they are drawn: each centred on its tile, an
    // end one pushed inside the strip. A name's near edge is the nearer of
    // those two places, so all four pairings of a neighbour's must hold.
    double drawnScale(int step, String Function(int i) nameOf) {
      var scale = 1.0;
      for (var i = step; i < entries.length; i += step) {
        final ca = centreOf(entries[i - step].slot);
        final cb = centreOf(entries[i].slot);
        final wa = measure(nameOf(i - step));
        final wb = measure(nameOf(i));
        for (final (room, span) in [
          (cb - ca, (wa + wb) / 2),
          (cb, wa + wb / 2),
          (width - ca, wa / 2 + wb),
          (width, wa + wb),
        ]) {
          scale = math.min(
            scale,
            (room - ReportMetrics.axisLabelMinGap) / span,
          );
        }
      }
      return scale;
    }

    String shortOf(int i) => entries[i].short;
    String narrowOf(int i) => entries[i].narrow;
    // The pitch estimate misses the push inside the strip: a form is taken
    // at full size only where it also keeps the gap as drawn.
    bool drawnFits(int step, String Function(int i) nameOf) =>
        drawnScale(step, nameOf) >= 1;

    var short = false;
    var scale = 1.0;
    var step = ReportMetrics.yearAxisSteps.last;
    for (final candidate in ReportMetrics.yearAxisSteps) {
      if (fits(shortWidest, candidate) && drawnFits(candidate, shortOf)) {
        (short, step) = (true, candidate);
        break;
      }
      // Once the axis steps, a month's name a little smaller reads better
      // than its letter, which names two months alike (DJ).
      if (candidate > ReportMetrics.yearAxisSteps.first) {
        final scaled = drawnScale(candidate, shortOf);
        if (scaled >= CheckMetrics.yearAxisMinScale) {
          (short, scale, step) = (true, math.min(1.0, scaled), candidate);
          break;
        }
      }
      if (fits(narrowWidest, candidate) && drawnFits(candidate, narrowOf)) {
        (short, step) = (false, candidate);
        break;
      }
    }
    return [
      for (var i = 0; i < entries.length; i += step)
        () {
          final name = short ? entries[i].short : entries[i].narrow;
          return (
            slot: entries[i].slot,
            name: name,
            width: measure(name) * scale,
          );
        }(),
    ];
  }

  static Widget _name(
    String text, {
    required double textWidth,
    required double centre,
    required double width,
    required double line,
    required TextStyle style,
  }) => Positioned(
    left: (centre - textWidth / 2).clamp(0.0, math.max(0.0, width - textWidth)),
    top: 0,
    width: textWidth,
    height: line,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, maxLines: 1, softWrap: false),
    ),
  );
}
