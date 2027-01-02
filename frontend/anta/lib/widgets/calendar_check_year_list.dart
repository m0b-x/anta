import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../bloc/calendar_checks/calendar_check_detail_bloc.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/calendar_check_row_state.dart';
import '../utils/report_labels.dart';
import 'agenda_period_nav.dart';
import 'calendar_check_detail_body.dart' show CheckDetailHeading;
import 'calendar_check_list_row.dart'
    show CalendarCheckListRow, CheckStateGlyph;
import 'calendar_check_year_strip.dart';
import 'card_columns.dart';
import 'form_rows.dart';
import 'report_category_group.dart'
    show ReportTagCaptions, reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart';

/// The refold's dim (`ReportRefoldDim`) over a check's page's slivers (CA):
/// while a read lasts the slivers [before] and [after] the year nav, and
/// [below] the period list's [label], dim after
/// [ReportMetrics.refoldDimDelay] and take no taps, and un-dim at once when
/// it lands. The [nav] stays live at full ink, so a second step is never
/// absorbed — the bloc retargets it. One timer for the whole body.
///
/// On the Mac the slivers are columns of cards ([columns]): with two, [label]
/// and [below] are the end one. A read changes neither their number nor what
/// stands in them, so nothing moves to another parent there either.
class CheckReadingDim extends StatefulWidget {
  const CheckReadingDim({
    super.key,
    required this.reading,
    required this.before,
    this.nav,
    this.after = const [],
    this.label,
    this.below = const [],
    this.columns,
  });

  /// The columns of the Mac's body, 1 or 2; null is the phone's one, which is
  /// as wide as the page.
  final int? columns;

  /// [CheckDetailShown.reading].
  final bool reading;
  final List<Widget> before;
  final Widget? nav;
  final List<Widget> after;

  /// The period list's label, at full ink between [after] and [below]: the
  /// one line that says why the rest is dim (DF). It takes no taps either
  /// way. The slivers keep one structure whether a read runs or not, so
  /// none moves to another parent when [reading] flips.
  final Widget? label;
  final List<Widget> below;

  @override
  State<CheckReadingDim> createState() => _CheckReadingDimState();
}

class _CheckReadingDimState extends State<CheckReadingDim> {
  Timer? _timer;
  bool _dim = false;

  @override
  void initState() {
    super.initState();
    if (widget.reading) _arm();
  }

  @override
  void didUpdateWidget(CheckReadingDim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reading && !oldWidget.reading) {
      _arm();
    } else if (!widget.reading) {
      _timer?.cancel();
      _timer = null;
      _dim = false;
    }
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer(ReportMetrics.refoldDimDelay, () {
      if (mounted) setState(() => _dim = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _dimmed(List<Widget> slivers) => SliverIgnorePointer(
    ignoring: _dim,
    sliver: SliverOpacity(
      opacity: _dim ? ReportMetrics.refoldOpacity : 1,
      sliver: SliverMainAxisGroup(slivers: slivers),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final start = [
      _dimmed(widget.before),
      if (widget.nav case final nav?) SliverToBoxAdapter(child: nav),
      _dimmed(widget.after),
    ];
    final end = [?widget.label, _dimmed(widget.below)];
    final columns = widget.columns;
    if (columns == 2) {
      return SliverCardColumns(
        start: SliverMainAxisGroup(slivers: start),
        end: SliverMainAxisGroup(slivers: end),
      );
    }
    final one = SliverMainAxisGroup(slivers: [...start, ...end]);
    return columns == null ? one : SliverCardColumns(start: one);
  }
}

/// A check's page's year nav (§3.4): the year shown, ◄ back to the year of
/// the check's first period, ► up to the running year, Today back to it. A
/// press clicks behind the haptics setting, as the Checks page's do.
class CalendarCheckYearNav extends StatelessWidget {
  const CalendarCheckYearNav({
    super.key,
    required this.state,
    required this.onStepped,
    required this.onHome,
  });

  final CheckDetailShown state;
  final ValueChanged<int>? onStepped;
  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final year = DateFormat.y(l10n.localeName);
    final stepped = onStepped;
    final home = onHome;
    VoidCallback? press(VoidCallback? action) => action == null
        ? null
        : () {
            if (state.hapticFeedback) HapticFeedback.selectionClick();
            action();
          };
    return AgendaPeriodNav(
      title: year.format(DateTime.utc(state.yearShown!)),
      previousTooltip: l10n.overviewPeriodPrevious,
      nextTooltip: l10n.overviewPeriodNext,
      todayTooltip: l10n.overviewPeriodHome(
        year.format(DateTime.utc(state.runningYear!)),
      ),
      previousIdentifier: SemanticsIds.checkDetailNavPrevious,
      nextIdentifier: SemanticsIds.checkDetailNavNext,
      todayIdentifier: SemanticsIds.checkDetailNavToday,
      titleIdentifier: SemanticsIds.checkDetailNavTitle,
      onPrevious: press(
        stepped != null && state.canStepBack ? () => stepped(-1) : null,
      ),
      onNext: press(
        stepped != null && state.canStepForward ? () => stepped(1) : null,
      ),
      onToday: press(!state.isHome ? home : null),
    );
  }
}

/// One period of a check's year (§3.4 "Period rows"): its name, the running
/// one's in `primary`, its state glyph at the name's end, "{value} of
/// {target} · {state}", and the meter of form 1 — `onSurfaceVariant` when
/// missed, quiet when left out or paused (BN).
class CalendarCheckPeriodRow extends FormDividedRow {
  const CalendarCheckPeriodRow({
    super.key,
    required this.period,
    required this.check,
    required this.kind,
    required this.labels,
    required this.captionLines,
    this.height,
    this.onTap,
  });

  final CheckPeriodResult period;
  final CalendarCheck check;

  /// What [period] was judged per: the drawn read's
  /// ([CheckDetailShown.kind]), which [check] may no longer be.
  final PeriodShape kind;
  final CheckLabels labels;

  /// From [CalendarCheckYearList]: every row of the year is one height.
  final int captionLines;

  /// The row's slot in the list, its content centred in it: a label shorter
  /// than the widest of its kind leaves its air above and below the words,
  /// never as a band under the hairline. Null lays the row out at its own
  /// height.
  final double? height;

  /// What a tap opens. Null draws the state glyph alone, speaks no hint and
  /// is no button, as a rule row does.
  final VoidCallback? onTap;

  @override
  double get dividerIndent => RowMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glyph = CheckStateGlyph.of(checkPeriodRowState(period));
    final fill = period.state == CheckPeriodState.missed
        ? scheme.onSurfaceVariant
        : scheme.primary;
    final quiet = !check.enabled || period.state == CheckPeriodState.excused;
    final opens = onTap != null;
    final row = FormMeterRow(
      label: labels.periodLabel(period, kind),
      labelColor: period.running ? scheme.primary : null,
      labelTrailing: reportLabelEnd(
        state: FormTrailingGlyph(
          icon: glyph.icon,
          color: glyph.colorIn(scheme),
        ),
        opens: opens,
      ),
      caption: labels.periodCaption(period, check),
      captionLines: captionLines,
      reserveUnderLabel: true,
      fraction: period.fraction,
      meterColor: quiet
          ? fill.withValues(alpha: fill.a * CheckMetrics.quietMeterAlpha)
          : fill,
      onTap: onTap,
      semanticsLabel: labels.periodSpoken(period, check, kind: kind),
      semanticsHint: reportDetailHint(ReportLabels(labels.l10n), opens: opens),
      identifier: SemanticsIds.checkDetailPeriod(period.start),
    );
    final slot = height;
    return slot == null ? row : SizedBox(height: slot, child: row);
  }
}

/// An item of the period list: a daily check's month label, or a row.
sealed class _Item {
  const _Item();
}

final class _MonthLabel extends _Item {
  const _MonthLabel(this.year, this.month, this.kept, this.decided);

  final int year;
  final int month;
  final int kept;
  final int decided;
}

final class _Row extends _Item {
  const _Row(this.period, {required this.first, required this.last});

  final CheckPeriodResult period;

  /// The row opens or closes its shell run.
  final bool first;
  final bool last;
}

/// The heights of a check's year at one layout: a period row's, its caption
/// lines, a month label's.
typedef _Extents = ({
  double row,
  int captionLines,
  double label,
  int labelLines,
});

/// The year below a check's nav (§3.4) — the strip row, the period list's
/// label and the list, newest first — kept by the body across rebuilds.
///
/// The list is lazy at exact extents: a daily year is 365 rows and twelve
/// labels, and only what is near the screen is built. Every row of a year
/// is one height and every label another, measured once per width, scale,
/// locale, style and check from templates — the widest label of the kind,
/// the caption's forms in 8s — never from a value, so a year landing, a
/// period's verdict changing or a step moves nothing under the finger.
class CalendarCheckYearList {
  Object? _extentsKey;
  late _Extents _extents;

  Object? _stripKey;
  int _stripLines = 1;

  CheckHistoryYear? _itemsOf;
  Object? _itemsKey;
  List<_Item> _items = const [];

  CheckHistoryYear? _marksOf;
  Object? _marksKey;
  CheckYearMarks? _marks;

  /// On the list, which [revealMonth] looks for in the scroll.
  final GlobalKey _rowsKey = GlobalKey();

  /// The slivers after the nav for [state]'s [year] in a body [width]
  /// wide: the strip row's group, the period list's label and the list,
  /// apart so the label can stay out of the dim (DF). [cue] puts the
  /// reading line on the label and makes it a live region (CA, BM). The
  /// Mac's strip asks for a mark's period by [onOpenMark], and rings the one
  /// of [openPeriod].
  ({Widget strip, Widget label, Widget rows}) slivers(
    BuildContext context, {
    required CheckDetailShown state,
    required CheckHistoryYear year,
    required CheckLabels labels,
    required double width,
    required bool cue,
    required void Function(CheckPeriodResult period)? onOpenPeriod,
    void Function(CheckPeriodResult period, BuildContext mark)? onOpenMark,
    DateTime? openPeriod,
  }) {
    final l10n = labels.l10n;
    final check = state.check;
    final kind = state.kind;
    final extents = _extentsOf(
      context,
      check: check,
      kind: kind,
      today: state.today,
      labels: labels,
      width: width,
      opens: onOpenPeriod != null,
    );
    final items = _itemsFor(state, year);
    return (
      strip: SliverToBoxAdapter(
        child: FormRowGroup(
          children: [
            CalendarCheckYearStripRow(
              state: state,
              year: year,
              labels: labels,
              captionLines: _stripLinesOf(context, labels, state, width),
              captionWidth: _textWidthOf(width),
              marks: _marksFor(state, year, l10n.localeName),
              onOpen: onOpenMark,
              onOpenMonth: (month) => revealMonth(month.month),
              openPeriod: openPeriod,
            ),
          ],
        ),
      ),
      label: SliverToBoxAdapter(
        child: CheckDetailHeading(
          text: !kind.isCalendar
              ? labels.periodsHeading
              : switch (kind.unit) {
                  TargetPeriod.day => l10n.reportDetailDays,
                  TargetPeriod.week => l10n.reportDetailWeeks,
                  TargetPeriod.month => l10n.reportDetailMonths,
                  TargetPeriod.year => l10n.calendarCheckYears,
                },
          trailing: cue ? l10n.calendarCheckReading : null,
          live: cue,
          singleLine: true,
        ),
      ),
      rows: SliverVariedExtentList.builder(
        key: _rowsKey,
        itemCount: items.length,
        itemExtentBuilder: (index, _) =>
            index >= items.length ? null : _extentOf(items[index], extents),
        itemBuilder: (context, index) => switch (items[index]) {
          // Sized for the widest month and tally: a pair that fits one line
          // where those take two sits on the slot's foot, by its rows.
          _MonthLabel(:final year, :final month, :final kept, :final decided) =>
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CheckDetailHeading(
                  text: labels.monthName(year, month),
                  trailing: decided == 0
                      ? null
                      : l10n.calendarCheckKeptCount(kept, decided),
                  singleLine: extents.labelLines == 1,
                  wrapTrailing: true,
                  level: 3,
                ),
              ],
            ),
          _Row(:final period, :final first, :final last) => FormRowShell(
            first: first,
            last: last,
            child: CalendarCheckPeriodRow(
              period: period,
              check: check,
              kind: kind,
              labels: labels,
              captionLines: extents.captionLines,
              height: extents.row,
              onTap: onOpenPeriod == null ? null : () => onOpenPeriod(period),
            ),
          ),
        },
      ),
    );
  }

  static double _extentOf(_Item item, _Extents extents) => switch (item) {
    _MonthLabel() => extents.label,
    _Row(:final last) =>
      extents.row + (last ? RowMetrics.groupGap : RowMetrics.dividerThickness),
  };

  /// Scrolls the page to the label of [month] in a year that has one for each
  /// month, as near to the top as the page goes.
  void revealMonth(int month) {
    final context = _rowsKey.currentContext;
    final rows = context?.findRenderObject();
    final index = _items.indexWhere(
      (item) => item is _MonthLabel && item.month == month,
    );
    if (context == null || rows == null || index < 0) return;
    final position = Scrollable.of(context).position;
    final before = _items
        .take(index)
        .fold(0.0, (sum, item) => sum + _extentOf(item, _extents));
    final to =
        (RenderAbstractViewport.of(rows).getOffsetToReveal(rows, 0).offset +
                before)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(to);
    } else {
      unawaited(
        position.animateTo(
          to,
          duration: Durations.medium2,
          curve: Curves.easeInOut,
        ),
      );
    }
  }

  /// [year]'s strip marks, computed again only when something they read
  /// moved: the drawn year (by identity, as the items are), the kind, the
  /// check its periods are counted by, the day, the first period's start,
  /// the last day, the week start or the locale.
  CheckYearMarks _marksFor(
    CheckDetailShown state,
    CheckHistoryYear year,
    String locale,
  ) {
    final key = (
      kind: state.kind,
      judged: state.judged,
      today: state.today,
      since: state.since,
      until: state.until,
      weekStart: state.appearance.weekStart,
      locale: locale,
    );
    final marks = _marks;
    if (marks != null && identical(year, _marksOf) && key == _marksKey) {
      return marks;
    }
    _marksOf = year;
    _marksKey = key;
    return _marks = CheckYearMarks.of(state, year, locale: locale);
  }

  /// [year]'s items, newest first; a daily year's — and one of any period
  /// shorter than a week (FA) — under a label per month. Built again when
  /// the drawn year, the kind or what [CheckYearMarks.monthOf] reads moved:
  /// the day, which places the running period, and the judged check and the
  /// week start, which lay the others out.
  List<_Item> _itemsFor(CheckDetailShown state, CheckHistoryYear year) {
    final kind = state.kind;
    final key = (
      kind: kind,
      judged: state.judged,
      today: state.today,
      weekStart: state.appearance.weekStart,
    );
    if (identical(year, _itemsOf) && key == _itemsKey) return _items;
    _itemsOf = year;
    _itemsKey = key;
    final periods = year.periods.reversed.toList();
    if (!_countsMonths(kind)) {
      return _items = [
        for (var i = 0; i < periods.length; i++)
          _Row(periods[i], first: i == 0, last: i == periods.length - 1),
      ];
    }
    final items = <_Item>[];
    var i = 0;
    final layout = state.periods;
    final months = [
      for (final p in periods)
        CheckYearMarks.monthOf(state, p, periods: layout),
    ];
    while (i < periods.length) {
      final month = months[i];
      var end = i;
      var kept = 0, decided = 0;
      while (end < periods.length && months[end] == month) {
        if (periods[end].state == CheckPeriodState.kept) kept++;
        if (periods[end].decided) decided++;
        end++;
      }
      items.add(_MonthLabel(year.year, month, kept, decided));
      for (var j = i; j < end; j++) {
        items.add(_Row(periods[j], first: j == i, last: j == end - 1));
      }
      i = end;
    }
    return _items = items;
  }

  /// Whether a year of [kind] is told by its months, in the list and on the
  /// strip: a day's, and any other period shorter than a week (FA).
  static bool _countsMonths(PeriodShape kind) =>
      kind == TargetPeriod.day ||
      !kind.isCalendar &&
          CalendarCheckPeriods.isShorter(kind, TargetPeriod.week);

  _Extents _extentsOf(
    BuildContext context, {
    required CalendarCheck check,
    required PeriodShape kind,
    required DateTime today,
    required CheckLabels labels,
    required double width,
    required bool opens,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final captionStyle = reportCaptionStyleOf(context);
    final labelStyle = _labelStyleOf(context);
    final sectionStyle = _sectionStyleOf(context);
    final captions = labels.periodCaptionTemplates(check);
    final key = (
      width: width,
      scaler: scaler,
      direction: direction,
      captionStyle: captionStyle,
      labelStyle: labelStyle,
      sectionStyle: sectionStyle,
      locale: labels.l10n.localeName,
      kind: kind,
      year: today.year,
      opens: opens,
      captions: captions.join('\n'),
    );
    if (key == _extentsKey) return _extents;
    _extentsKey = key;
    final textWidth = _textWidthOf(width);
    final labelWidth =
        textWidth -
        FormMetrics.gap -
        FormMetrics.trailingIconSize -
        (opens ? ReportMetrics.cueGap + FormMetrics.chevronSize : 0);
    final widest = ReportTagCaptions.widestOf(
      labels.periodLabelTemplates(kind, today),
      labelStyle,
      scaler,
      direction,
    );
    final captionLines = reportCaptionLines(
      captions,
      style: captionStyle,
      scaler: scaler,
      direction: direction,
      width: textWidth,
    );
    // `FormMeterRow` holds the larger of each reserve and its words as laid
    // out — the label's line beside its end glyph's box, the caption's lines
    // padded to their reserve — and the engine lays a line out on a whole
    // pixel, above a fractional reserve at some scales (1.15, 1.6).
    final row =
        RowMetrics.twoLinePadding.vertical +
        math.max(
          scaler.scale(FormMetrics.labelLineHeight),
          _height(
            widest,
            labelStyle,
            scaler,
            direction,
            labelWidth,
            lines: FormMetrics.meterLabelMaxLines,
          ),
        ) +
        math.max(
          scaler.scale(FormMetrics.captionLineHeight) * captionLines,
          _height(
            List.filled(captionLines, 'M').join('\n'),
            captionStyle,
            scaler,
            direction,
            textWidth,
            lines: captionLines,
          ),
        ) +
        FormMetrics.meterGap +
        FormMetrics.meterHeight;
    // A month label and its tally share a line where the widest of each
    // fit beside each other; else the tally drops under the name.
    final line = _height('M', sectionStyle, scaler, direction, width, lines: 1);
    double drawn(String text) {
      final painter = TextPainter(
        text: TextSpan(
          text: FormSectionLabel.capitals(text),
          style: sectionStyle,
        ),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final measured = painter.width;
      painter.dispose();
      return measured;
    }

    final month = ReportTagCaptions.widestOf(
      [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          FormSectionLabel.capitals(labels.monthName(today.year, m)),
      ],
      sectionStyle,
      scaler,
      direction,
    );
    final most = _monthTallyTemplate;
    final oneLine =
        drawn(month) +
            FormMetrics.gap +
            drawn(labels.l10n.calendarCheckKeptCount(most, most)) <=
        width - 2 * (RowMetrics.groupInset + RowMetrics.sectionLabelInset);
    return _extents = (
      row: math.max(FormMetrics.twoLineRowMinHeight, row),
      captionLines: captionLines,
      labelLines: oneLine ? 1 : 2,
      label:
          (oneLine ? line : 2 * line + FormMetrics.pairRunSpacing) +
          RowMetrics.sectionLabelBottomPadding,
    );
  }

  /// A month's tally in 8s: at most 31 days, two digits.
  static final int _monthTallyTemplate = int.parse(
    ReportMetrics.goalTemplateDigit * '${CheckMetrics.monthDaySlots}'.length,
  );

  /// The strip row's caption lines, from its templates at the caption's
  /// width, and on the Mac from those of a mark's reading.
  int _stripLinesOf(
    BuildContext context,
    CheckLabels labels,
    CheckDetailShown state,
    double width,
  ) {
    final kind = state.kind;
    final captions = MacLayout.active
        ? labels.periodCaptionTemplates(state.check)
        : const <String>[];
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final style = reportCaptionStyleOf(context);
    final key = (
      width: width,
      scaler: scaler,
      direction: direction,
      style: style,
      locale: labels.l10n.localeName,
      kind: kind,
      year: state.today.year,
      captions: captions.join('\n'),
    );
    if (key == _stripKey) return _stripLines;
    _stripKey = key;
    return _stripLines = reportCaptionLines(
      [
        ...labels.yearStripTemplates(kind).captions,
        if (MacLayout.active)
          ..._readingTemplates(
            labels,
            state,
            captions,
            (names) =>
                ReportTagCaptions.widestOf(names, style, scaler, direction),
          ),
      ],
      style: style,
      scaler: scaler,
      direction: direction,
      width: _textWidthOf(width),
    );
  }

  /// What a mark of the strip can read at its longest: the [widest] name of
  /// its period or month before each of the [captions] of a row, or before a
  /// month's tally.
  static List<String> _readingTemplates(
    CheckLabels labels,
    CheckDetailShown state,
    List<String> captions,
    String Function(List<String> names) widest,
  ) {
    final kind = state.kind;
    final year = state.today.year;
    final (names, facts) = _countsMonths(kind)
        ? (
            [
              for (var month = 1; month <= DateTime.monthsPerYear; month++)
                labels.monthName(year, month),
            ],
            [
              labels.l10n.calendarCheckKeptCount(
                _monthTallyTemplate,
                _monthTallyTemplate,
              ),
            ],
          )
        : (labels.periodLabelTemplates(kind, state.today), captions);
    final name = widest(names);
    return [for (final fact in facts) '$name${ReportLabels.separator}$fact'];
  }

  /// The text column of a row with no leading box in a body [width] wide.
  static double _textWidthOf(double width) =>
      CalendarCheckListRow.captionWidthOf(width - 2 * RowMetrics.groupInset);

  /// A period row's label as `FormMeterRow` draws it, over the ambient
  /// style, bold under the bold-text setting.
  static TextStyle _labelStyleOf(BuildContext context) => _ambient(
    context,
    TextStyle(
      fontSize: FormMetrics.labelSize,
      height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
      fontWeight: FontWeight.w500,
    ),
  );

  static TextStyle _sectionStyleOf(BuildContext context) =>
      _ambient(context, FormSectionLabel.textStyle(Theme.of(context)));

  static TextStyle _ambient(BuildContext context, TextStyle? style) {
    final merged = DefaultTextStyle.of(context).style.merge(style);
    return MediaQuery.boldTextOf(context)
        ? merged.merge(const TextStyle(fontWeight: FontWeight.bold))
        : merged;
  }

  static double _height(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    double width, {
    required int lines,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: scaler,
      textDirection: direction,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }
}
