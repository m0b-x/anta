import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../bloc/calendar_checks/calendar_check_detail_bloc.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_row_state.dart';
import '../utils/no_break_fit.dart';
import '../utils/report_labels.dart';
import 'calendar_check_list_row.dart' show CheckStateGlyph;
import 'calendar_check_rule_row.dart';
import 'calendar_check_year_list.dart';
import 'card_columns.dart';
import 'form_rows.dart';
import 'report_category_group.dart' show reportCaptionStyleOf;
import 'report_detail_cues.dart' show reportDetailHint;
import 'report_detail_scroll.dart';
import 'report_group_stack.dart' show EndSlackSliver;

/// A check's page's body (`docs/calendar-checks-specs/pages.md` §3), drawn
/// from its bloc's [state] alone: the page computes no verdict and reads no
/// service. Loading is empty, saying so once it lasts; a blocked check is
/// its block's words; a check whose first period is still to come says from
/// when it counts; otherwise Now, So far and a year of periods. A check
/// that has ended says so in place of Now; a one-time check draws its
/// timeframe in place of So far and the year (FE).
///
/// The geometry is `ReportDetailScroll`'s — the groups inset from the
/// page's edges, padded above the larger of the keyboard and the system
/// inset — under the page's own container id.
///
/// On the Mac a check with a year stands in two columns of the one scroll
/// where the body fits two ([SliverCardColumns]): the year's periods at the
/// end, all else before them. Anything else is one column at every width, in
/// the phone's order.
class CalendarCheckDetailBody extends StatefulWidget {
  const CalendarCheckDetailBody({
    super.key,
    required this.state,
    required this.labels,
    required this.bottomClearance,
    this.onOpenPeriod,
    this.onOpenMark,
    this.openPeriod,
    this.onYearStepped,
    this.onYearHome,
  });

  /// Loading or Shown; Gone never reaches the body, which keeps its last
  /// frame while the route leaves.
  final CheckDetailState state;

  final CheckLabels labels;

  /// The larger of the keyboard and the system inset.
  final double bottomClearance;

  /// What a tap on a rule row or a period row opens — the period's sheet
  /// (S4c). Null draws every such row with its state glyph alone, no
  /// chevron, no button and no hint.
  final void Function(CheckPeriodResult period)? onOpenPeriod;

  /// What a click on a mark of the Mac's strip opens, [mark] being the
  /// context of its target, to stand beside. Null is what the period's row
  /// opens, [onOpenPeriod].
  final void Function(CheckPeriodResult period, BuildContext mark)? onOpenMark;

  /// The first day of the period that is open, whose mark on the Mac's strip
  /// wears a ring for as long; null while none is.
  final DateTime? openPeriod;

  /// The year nav's ◄ (−1) and ► (1), and its Today: the page sends the
  /// bloc's events. Null leaves the control disabled.
  final ValueChanged<int>? onYearStepped;
  final VoidCallback? onYearHome;

  @override
  State<CalendarCheckDetailBody> createState() =>
      _CalendarCheckDetailBodyState();
}

class _CalendarCheckDetailBodyState extends State<CalendarCheckDetailBody> {
  /// Armed when the page starts loading: a first read that lands inside
  /// [CheckMetrics.readingCueDelay] never shows the cue.
  Timer? _loadingTimer;
  bool _loadingCue = false;

  final CalendarCheckRuleCaptionLines _ruleLines =
      CalendarCheckRuleCaptionLines();
  final ReportDetailCaptionLines _streakLines = ReportDetailCaptionLines();
  final ReportDetailCaptionLines _keptLines = ReportDetailCaptionLines();
  final ReportDetailCaptionLines _sinceLines = ReportDetailCaptionLines();

  /// Until, Ended and From: the Since row's templates, apart from it so the
  /// Counts from row beside them keeps its own measure.
  final ReportDetailCaptionLines _dateLines = ReportDetailCaptionLines();
  final ReportDetailCaptionLines _lengthLines = ReportDetailCaptionLines();
  final CheckDetailHeadingHeight _nowHeading = CheckDetailHeadingHeight();
  final CalendarCheckYearList _yearList = CalendarCheckYearList();

  /// Every state the Now heading can name: a paused check's, then each a
  /// running period can wear.
  static const List<CheckRowState> _nowStates = [
    CheckRowState.paused,
    CheckRowState.kept,
    CheckRowState.missed,
    CheckRowState.open,
    CheckRowState.onCourse,
    CheckRowState.behind,
    CheckRowState.notCounted,
  ];

  /// Armed when a read over a shown page begins, cancelled when it lands:
  /// past [CheckMetrics.readingCueDelay] the period list's label says so
  /// and is a live region until the rows land, so an ordinary step says
  /// nothing (CA, BM).
  Timer? _readingTimer;
  bool _readingCue = false;

  static bool _reading(CheckDetailState state) =>
      state is CheckDetailShown && state.reading;

  /// Moved on every update that hands over another year to draw, before
  /// the frame that lays it out: a shorter year would shrink the content
  /// under the nav, and the clamped offset would slide the nav from under
  /// the finger that stepped (the year review's finding 1). The slack keeps
  /// the room until the user scrolls back up; a longer year needs none.
  int _yearLandings = 0;

  /// Moved when the year goes away — the check blocked, or its first
  /// period moved past today: the body shrinks to its top group, and room
  /// kept for a nav that is gone would leave blank ground on screen with
  /// that group scrolled out above it. A release drops the room at once,
  /// whatever an arm before it kept.
  int _yearReleases = 0;

  /// The year the body draws, null where it draws none.
  static CheckHistoryYear? _yearOf(CheckDetailState state) =>
      state is CheckDetailShown && _hasYear(state) ? state.year : null;

  /// Whether the body of [state] has a year, read already or still to come.
  static bool _hasYear(CheckDetailShown state) =>
      state.block == null &&
      !state.kind.isOnce &&
      (state.now != null || state.ended);

  @override
  void initState() {
    super.initState();
    if (widget.state is CheckDetailLoading) _armLoading();
    if (_reading(widget.state)) _armReading();
  }

  @override
  void didUpdateWidget(CalendarCheckDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final loading = widget.state is CheckDetailLoading;
    if (loading && oldWidget.state is! CheckDetailLoading) {
      _armLoading();
    } else if (!loading) {
      _loadingTimer?.cancel();
      _loadingTimer = null;
      _loadingCue = false;
    }
    final year = _yearOf(widget.state);
    final drawnBefore = _yearOf(oldWidget.state);
    if (year == null) {
      if (drawnBefore != null) _yearReleases++;
    } else if (!identical(year, drawnBefore)) {
      _yearLandings++;
    }
    final reading = _reading(widget.state);
    if (reading && !_reading(oldWidget.state)) {
      _armReading();
    } else if (!reading) {
      _readingTimer?.cancel();
      _readingTimer = null;
      _readingCue = false;
    }
  }

  void _armReading() {
    _readingTimer?.cancel();
    _readingTimer = Timer(CheckMetrics.readingCueDelay, () {
      if (mounted) setState(() => _readingCue = true);
    });
  }

  void _armLoading() {
    _loadingTimer?.cancel();
    _loadingTimer = Timer(CheckMetrics.readingCueDelay, () {
      if (mounted) setState(() => _loadingCue = true);
    });
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    _readingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final state = widget.state;
        final body = constraints.maxWidth;
        final mac = MacLayout.active;
        final side = mac ? SliverCardColumns.sideInset : RowMetrics.groupInset;
        final columns = !mac
            ? null
            : state is CheckDetailShown &&
                  _hasYear(state) &&
                  SliverCardColumns.fitsTwo(body)
            ? 2
            : 1;
        final slivers = switch (state) {
          CheckDetailShown() => _shown(
            context,
            l10n,
            state,
            columns == null ? body : _columnPage(body, columns),
            columns,
          ),
          _ => [
            if (_loadingCue)
              SliverToBoxAdapter(
                child: Semantics(
                  liveRegion: true,
                  child: FormCaption(
                    text: l10n.calendarCheckReading,
                    padding: FormMetrics.groupCaptionPadding,
                  ),
                ),
              ),
          ],
        };
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(
                left: side,
                right: side,
                top: FormMetrics.bodyTop,
                bottom: FormMetrics.bodyBottom + widget.bottomClearance,
              ),
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
            EndSlackSliver(
              arms: _yearLandings,
              releases: _yearReleases,
              clearance: widget.bottomClearance,
            ),
          ],
        );
      },
    );
  }

  /// The phone's page whose groups are as wide as one of the [columns] of a
  /// [body] this wide is, for what measures by the page: as
  /// [RenderSliverCardColumns] lays a column out.
  static double _columnPage(double body, int columns) {
    final inner = body - 2 * SliverCardColumns.sideInset;
    final column = columns == 2
        ? math.min(
            ((inner - SliverCardColumns.columnGap) / 2).floorToDouble(),
            SliverCardColumns.maxColumnWidth,
          )
        : math.min(inner.floorToDouble(), SliverCardColumns.maxSingleWidth);
    return column + 2 * RowMetrics.groupInset;
  }

  /// The body of a check that was read, in a page [width] wide or, on the
  /// Mac, in [columns] as wide as that page's groups.
  List<Widget> _shown(
    BuildContext context,
    AppLocalizations l10n,
    CheckDetailShown state,
    double width,
    int? columns,
  ) {
    final block = state.block;
    final now = state.now;
    final once = state.kind.isOnce;
    final List<Widget> before;
    if (block != null) {
      before = [_group(_BlockRow(block: block, labels: widget.labels))];
    } else if (once) {
      // FE: the timeframe's rules — once ended, the one period's last
      // figures — then the timeframe itself, in place of So far and a year.
      final period = now ?? (state.ended ? _onePeriod(state) : null);
      before = [
        if (period != null)
          ..._now(context, state, period, width)
        else if (!state.ended)
          _group(_countsFrom(context, l10n, state, width)),
        ..._timeframe(context, l10n, state, now ?? _onePeriod(state), width),
      ];
    } else if (state.ended) {
      before = [
        _group(_ended(context, l10n, state, width)),
        ..._soFar(context, l10n, state, null, width),
      ];
    } else if (now == null) {
      before = [_group(_countsFrom(context, l10n, state, width))];
    } else {
      before = [
        ..._now(context, state, now, width),
        ..._soFar(context, l10n, state, now, width),
      ];
    }
    final year = state.year;
    final open = widget.onOpenPeriod;
    final drawsYear = _hasYear(state);
    final drawn = drawsYear && year != null
        ? _yearList.slivers(
            context,
            state: state,
            year: year,
            labels: widget.labels,
            width: width,
            cue: _readingCue,
            onOpenPeriod: open,
            onOpenMark:
                widget.onOpenMark ??
                (open == null ? null : (period, _) => open(period)),
            openPeriod: widget.openPeriod,
          )
        : null;
    return [
      CheckReadingDim(
        columns: columns,
        reading: state.reading,
        before: before,
        nav: drawsYear && state.hasYearNav
            ? CalendarCheckYearNav(
                state: state,
                onStepped: widget.onYearStepped,
                onHome: widget.onYearHome,
              )
            : null,
        after: drawn == null ? const [] : [drawn.strip],
        label: drawn?.label,
        below: drawn == null ? const [] : [drawn.rows],
      ),
    ];
  }

  static Widget _group(Widget row) =>
      SliverToBoxAdapter(child: FormRowGroup(children: [row]));

  /// A check whose first period is still to come: from when it counts.
  Widget _countsFrom(
    BuildContext context,
    AppLocalizations l10n,
    CheckDetailShown state,
    double width,
  ) {
    final labels = widget.labels;
    final since = state.since;
    return ReportDetailReadRow(
      glyph: Icons.history_rounded,
      label: l10n.calendarCheckCountsFrom,
      value: since == null
          ? l10n.calendarCheckStartFirstEvent
          : labels.longDate(since),
      captionLines: _sinceLines.measure(
        context,
        width: _glyphWidth(context, width),
        subject: (labels, state.today.year, 'countsFrom'),
        templates: () => [
          ...labels.longDateTemplates(
            state.today,
            widest: _ruleLines.widestIn(context),
          ),
          l10n.calendarCheckStartFirstEvent,
        ],
      ),
      identifier: SemanticsIds.checkDetailSince,
    );
  }

  /// Now (§3.2): the running period's name with the check's state word,
  /// and one rule row per rule. A one-time check that has ended draws its
  /// one period here under "Ended" (the look's K as amended).
  List<Widget> _now(
    BuildContext context,
    CheckDetailShown state,
    CheckPeriodResult now,
    double width,
  ) {
    final labels = widget.labels;
    final kind = state.kind;
    // An ended check says its verdict whatever the switch says, as its row
    // on the Checks page does: nothing is left to pause.
    final paused = !state.check.enabled && !state.ended;
    final word = labels.stateWord(
      paused ? CheckRowState.paused : checkPeriodRowState(now),
    );
    final name = labels.runningPeriodName(kind, ended: state.ended);
    final open = widget.onOpenPeriod;
    return [
      SliverToBoxAdapter(
        child: CheckDetailHeading(
          text: name,
          trailing: word,
          minHeight: _nowHeading.heightOf(
            context,
            width: width - 2 * RowMetrics.groupInset,
            text: name,
            trailings: [
              for (final state in _nowStates) labels.stateWord(state),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: FormRowGroup(
          children: [
            for (var i = 0; i < now.rules.length; i++)
              CalendarCheckRuleRow(
                result: now.rules[i],
                period: now,
                kind: kind,
                today: state.today,
                labels: labels,
                captionLines: _ruleLines.linesFor(
                  context,
                  result: now.rules[i],
                  period: now,
                  kind: kind,
                  today: state.today,
                  labels: labels,
                  bodyWidth: width,
                ),
                paused: paused,
                identifier: SemanticsIds.checkDetailRule(i),
                onTap: open == null ? null : () => open(now),
              ),
          ],
        ),
      ),
    ];
  }

  /// So far (§3.3): the streak, the share kept and the first period's
  /// start, then the last period's end for a check with one (EW), each row
  /// sized over its templates from the first frame, so a figure landing
  /// later moves nothing. [now] is null once the check has ended.
  List<Widget> _soFar(
    BuildContext context,
    AppLocalizations l10n,
    CheckDetailShown state,
    CheckPeriodResult? now,
    double width,
  ) {
    final labels = widget.labels;
    final period = state.kind;
    final glyphWidth = _glyphWidth(context, width);
    final since = state.since;
    // The drawn values and the templates their lines are measured from
    // give back their binds by one rule (EA), so the reserve stays right.
    String fit(String value) => _fitValue(context, value, glyphWidth);
    return [
      SliverToBoxAdapter(
        child: CheckDetailHeading(text: l10n.calendarCheckSoFar),
      ),
      SliverToBoxAdapter(
        child: FormRowGroup(
          children: [
            ReportDetailReadRow(
              glyph: Icons.local_fire_department_rounded,
              label: l10n.calendarCheckStreak,
              value: fit(
                labels.streakValue(state.streak, state.bestStreak, period),
              ),
              captionLines: _streakLines.measure(
                context,
                width: glyphWidth,
                subject: (labels, period),
                templates: () =>
                    labels.streakTemplates(period).map(fit).toList(),
              ),
              identifier: SemanticsIds.checkDetailStreak,
            ),
            ReportDetailReadRow(
              glyph: Icons.pie_chart_outline_rounded,
              label: l10n.calendarCheckStateKept,
              value: fit(
                labels.keptValue(
                  kept: state.kept,
                  decided: state.decided,
                  share: state.shareKept,
                  period: period,
                  open:
                      now?.state == CheckPeriodState.open &&
                      state.check.enabled,
                ),
              ),
              captionLines: _keptLines.measure(
                context,
                width: glyphWidth,
                subject: (labels, period),
                templates: () => labels.keptTemplates(period).map(fit).toList(),
              ),
              identifier: SemanticsIds.checkDetailKept,
            ),
            ReportDetailReadRow(
              glyph: Icons.history_rounded,
              label: l10n.calendarCheckSince,
              value: since == null ? '' : labels.longDate(since),
              captionLines: _sinceLines.measure(
                context,
                width: glyphWidth,
                subject: (labels, state.today.year),
                templates: () => labels.longDateTemplates(
                  state.today,
                  widest: _ruleLines.widestIn(context),
                ),
              ),
              identifier: SemanticsIds.checkDetailSince,
            ),
            if (_lastDayOf(state) case final lastDay?)
              _dateRow(
                context,
                state,
                glyph: Icons.keyboard_tab_rounded,
                label: l10n.calendarCheckUntil,
                day: lastDay,
                width: width,
                identifier: SemanticsIds.checkDetailUntil,
              ),
          ],
        ),
      ),
    ];
  }

  /// A check that has ended, in place of Now (EW, the look's J): the day
  /// its last period ended.
  Widget _ended(
    BuildContext context,
    AppLocalizations l10n,
    CheckDetailShown state,
    double width,
  ) => _dateRow(
    context,
    state,
    glyph: Icons.stop_circle_outlined,
    label: l10n.calendarCheckStateEnded,
    day: state.until,
    width: width,
    identifier: SemanticsIds.checkDetailEnded,
  );

  /// The last day the check stores, as the editor's Until row shows it —
  /// never [CheckDetailShown.until], the last day of the period holding it,
  /// which Ended names. The judged check's, so the row agrees with the
  /// figures drawn beside it.
  static DateTime? _lastDayOf(CheckDetailShown state) =>
      (state.judged ?? state.check).endDay;

  /// A read row of a date, its lines from the Since row's templates.
  Widget _dateRow(
    BuildContext context,
    CheckDetailShown state, {
    required IconData glyph,
    required String label,
    required DateTime? day,
    required double width,
    required String identifier,
  }) {
    final labels = widget.labels;
    return ReportDetailReadRow(
      glyph: glyph,
      label: label,
      value: day == null ? '' : labels.longDate(day),
      captionLines: _dateLines.measure(
        context,
        width: _glyphWidth(context, width),
        subject: (labels, state.today.year),
        templates: () => labels.longDateTemplates(
          state.today,
          widest: _ruleLines.widestIn(context),
        ),
      ),
      identifier: identifier,
    );
  }

  /// A one-time check's one period, as its history holds it: null before
  /// its first day and until the year holding it is read.
  static CheckPeriodResult? _onePeriod(CheckDetailShown state) =>
      state.year?.periods.lastOrNull;

  /// A one-time check's Timeframe (FE): its first and last day, its length
  /// in days (M), and What counted, which opens the period's sheet — held
  /// in place while there is no judged period to open.
  List<Widget> _timeframe(
    BuildContext context,
    AppLocalizations l10n,
    CheckDetailShown state,
    CheckPeriodResult? period,
    double width,
  ) {
    final labels = widget.labels;
    final open = widget.onOpenPeriod;
    final days = state.kind.onceDays!;
    final opens = open != null && period != null;
    return [
      SliverToBoxAdapter(
        child: CheckDetailHeading(text: l10n.calendarCheckTimeframe),
      ),
      SliverToBoxAdapter(
        child: FormRowGroup(
          children: [
            _dateRow(
              context,
              state,
              glyph: Icons.start_rounded,
              label: l10n.calendarCheckFrom,
              day: state.since,
              width: width,
              identifier: SemanticsIds.checkDetailFrom,
            ),
            _dateRow(
              context,
              state,
              glyph: Icons.keyboard_tab_rounded,
              label: l10n.calendarCheckUntil,
              day: _lastDayOf(state),
              width: width,
              identifier: SemanticsIds.checkDetailUntil,
            ),
            ReportDetailReadRow(
              glyph: Icons.date_range_rounded,
              label: l10n.calendarCheckLength,
              value: labels.lengthValue(days),
              captionLines: _lengthLines.measure(
                context,
                width: _glyphWidth(context, width),
                subject: labels,
                templates: () => [labels.lengthValue(_lengthTemplate)],
              ),
              identifier: SemanticsIds.checkDetailLength,
            ),
            FormPickerRow(
              glyph: Icons.checklist_rounded,
              label: l10n.calendarCheckWhatCounted,
              onTap: opens ? () => open(period) : null,
              enabled: period != null,
              semanticsHint: reportDetailHint(ReportLabels(l10n), opens: opens),
              identifier: SemanticsIds.checkDetailWhatCounted,
            ),
          ],
        ),
      ),
    ];
  }

  /// The longest a one-time timeframe runs, in 8s: its Length row's lines.
  static final int _lengthTemplate = int.parse(
    ReportMetrics.goalTemplateDigit * '${CheckMetrics.onceMaxDays}'.length,
  );

  static double _glyphWidth(BuildContext context, double width) =>
      ReportDetailScroll.glyphRowTextWidth(
        width,
        MediaQuery.textScalerOf(context),
      );

  /// [value] with each bound run too wide for a read row's caption given
  /// back its breaks ("Respectat 4 din 5 săptămâni" broke "săp|tămâni" in
  /// Romanian at 2.0), measured as `reportCaptionLines` lays a caption out.
  static String _fitValue(BuildContext context, String value, double width) {
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return unbindToFit(
      value,
      maxWidth: width,
      widthOf: (run) {
        final painter = TextPainter(
          text: TextSpan(text: run, style: style),
          textScaler: scaler,
          textDirection: direction,
        )..layout();
        final drawn = painter.width;
        painter.dispose();
        return drawn;
      },
    );
  }
}

/// A section label of a check's page as a level-2 heading (default K):
/// TalkBack's heading navigation walks the groups, and the label is spoken
/// as written, then its [trailing], rather than in its capitals. [live]
/// makes the node a polite live region.
class CheckDetailHeading extends StatelessWidget {
  const CheckDetailHeading({
    super.key,
    required this.text,
    this.trailing,
    this.live = false,
    this.singleLine = false,
    this.wrapTrailing = false,
    this.level = 2,
    this.minHeight,
  });

  final String text;
  final String? trailing;
  final bool live;

  /// From [CheckDetailHeadingHeight]: the tallest the heading takes over
  /// every trailing it can show, the words set on its foot, by the group
  /// they head. Null lays the heading out at its own height.
  final double? minHeight;

  /// Keeps the label and its trailing on one line, for a label whose
  /// trailing comes and goes.
  final bool singleLine;

  /// Drops the trailing under the label where the two do not fit one line,
  /// the label kept whole on its own (`FormSectionLabel.wrapTrailing`): a
  /// month's name must not be cut for its tally.
  final bool wrapTrailing;

  /// A daily check's month labels sit one level under the period list's.
  final int level;

  @override
  Widget build(BuildContext context) {
    final tail = trailing;
    final height = minHeight;
    final label = FormSectionLabel(
      text: text,
      trailing: tail,
      singleLine: singleLine,
      wrapTrailing: wrapTrailing,
    );
    return Semantics(
      container: true,
      header: true,
      headingLevel: level,
      liveRegion: live,
      label: tail == null ? text : '$text${ReportLabels.spokenSeparator}$tail',
      child: ExcludeSemantics(
        child: height == null
            ? label
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  heightFactor: 1,
                  child: label,
                ),
              ),
      ),
    );
  }
}

/// The height of a [CheckDetailHeading] over every trailing it can show
/// (the look review's finding 3): German at 2.0 wraps "DIESER MONAT" beside
/// "NICHT GEZÄHLT" and not beside "OFFEN", so a heading that followed the
/// word shown moved the whole page when a period was left out. Measured as
/// [FormSectionLabel] lays a label and its trailing out on one row, once
/// per width, scale, style, direction and set of words — the memo shape of
/// [ReportDetailCaptionLines] — and kept by the body across rebuilds.
class CheckDetailHeadingHeight {
  ({Object key, double height})? _kept;

  /// The tallest [text] with each of [trailings] takes in a heading
  /// [width] wide, its bottom padding included.
  double heightOf(
    BuildContext context, {
    required double width,
    required String text,
    required List<String> trailings,
  }) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    // As `Text` draws it: the ambient style merged in, bold under the
    // bold-text setting.
    var style = DefaultTextStyle.of(
      context,
    ).style.merge(FormSectionLabel.textStyle(theme));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final key = (
      width: width,
      scaler: scaler,
      style: style,
      direction: direction,
      locale: locale,
      text: text,
      trailings: trailings.join('\n'),
    );
    final kept = _kept;
    if (kept != null && kept.key == key) return kept.height;
    TextPainter painter(String words) => TextPainter(
      text: TextSpan(text: FormSectionLabel.capitals(words), style: style),
      textDirection: direction,
      textScaler: scaler,
      locale: locale,
    );
    final inner = width - 2 * RowMetrics.sectionLabelInset;
    var tallest = 0.0;
    for (final trailing in trailings) {
      final count = painter(trailing)..layout();
      final label = painter(
        text,
      )..layout(maxWidth: math.max(0.0, inner - FormMetrics.gap - count.width));
      tallest = math.max(tallest, math.max(label.height, count.height));
      count.dispose();
      label.dispose();
    }
    final height = tallest + RowMetrics.sectionLabelBottomPadding;
    _kept = (key: key, height: height);
    return height;
  }
}

/// A check that is not judged (§5): its block's glyph and words, as its row
/// on the Checks page draws them, and nothing else.
class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.block, required this.labels});

  final CheckBlock block;
  final CheckLabels labels;

  @override
  Widget build(BuildContext context) {
    final state = switch (block) {
      CheckBlock.needsCategory => CheckRowState.needsCategory,
      CheckBlock.pattern => CheckRowState.badPattern,
      CheckBlock.slowPattern => CheckRowState.slowPattern,
      CheckBlock.unreadable => CheckRowState.newerVersion,
    };
    final glyph = CheckStateGlyph.of(state);
    return FormMeterRow(
      label: labels.stateWord(state),
      unbindLabelToFit: true,
      labelTrailing: FormTrailingGlyph(
        icon: glyph.icon,
        color: glyph.colorIn(Theme.of(context).colorScheme),
      ),
      onTap: null,
    );
  }
}
