import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/calendar_checks/calendar_check_detail_state.dart';
import '../bloc/calendar_checks/calendar_checks_event.dart'
    show CheckLeaveOutOutcome;
import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../services/day_summary_resolver.dart' show EventSummaryProvider;
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/lru_cache.dart';
import 'automation_id.dart';
import 'calendar_check_list_row.dart' show CheckStateGlyph;
import 'calendar_check_rule_row.dart';
import 'calendar_check_sheet_parts.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'overlay_snackbar.dart';
import 'report_category_group.dart'
    show ReportTagCaptions, reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart' show reportLabelEnd;

/// What one period of a check counted (`docs/calendar-checks-specs/pages.md`
/// §4): rule by rule, each rule's row as the page draws it, then the events
/// behind its figure in day order — and the one write a period takes,
/// leaving it out (N) or counting it again. A filler: the form sheet's box,
/// route drag, no `PopScope`.
///
/// It draws the page's bloc's state and judges nothing: the evidence is the
/// bloc's, read with the read the page shows, so the sheet never disagrees
/// with the row it was opened from. The write goes through the page, which
/// hands it to the list's bloc; the sheet learns its outcome as the page
/// does, from the read that follows.
class CalendarCheckPeriodSheet extends StatefulWidget {
  const CalendarCheckPeriodSheet({
    super.key,
    required this.states,
    required this.period,
    required this.kind,
    required this.eventOf,
    required this.onLeaveOut,
    required this.onOpenEvent,
  });

  /// The page's bloc: the sheet shows its [CheckDetailShown.evidence] for
  /// [period], and closes when the check goes.
  final StateStreamable<CheckDetailState> states;

  /// The period tapped: its start names it, and the title is drawn from it
  /// before the evidence lands.
  final CheckPeriodResult period;

  /// What [period] was judged per, as the page drew it when it opened the
  /// sheet ([CheckDetailShown.kind]). The sheet is one period of one kind:
  /// its title, its action's words and its rule rows read this, never the
  /// check's newest period, and a read landed under another kind closes it.
  /// A one-time check's sheet has no action: its one period is never left
  /// out (FE).
  final PeriodShape kind;

  /// The calendar's event of an id; null for one it no longer holds, whose
  /// row then opens nothing.
  final CalendarEvent? Function(String eventId) eventOf;

  /// Leaves the period out (`true`) or counts it again. A refusal is said
  /// aloud and gives the row back after; nothing sent gives it back at once
  /// — under another kind the state itself holds it (DZ), and the read
  /// under that kind closes the sheet; a write the store took holds it
  /// until a settled state shows where the period stands.
  final Future<CheckLeaveOutOutcome> Function(bool leaveOut) onLeaveOut;

  /// Opens [event]'s detail sheet on [day], over this sheet.
  final void Function(CalendarEvent event, DateTime day) onOpenEvent;

  /// Resolves when the sheet has closed.
  static Future<void> show(
    BuildContext context, {
    required StateStreamable<CheckDetailState> states,
    required CheckPeriodResult period,
    required PeriodShape kind,
    required CalendarEvent? Function(String eventId) eventOf,
    required Future<CheckLeaveOutOutcome> Function(bool leaveOut) onLeaveOut,
    required void Function(CalendarEvent event, DateTime day) onOpenEvent,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: colorScheme.pageGround,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      // It opens an event's detail sheet over itself.
      builder: (_) => FormSheetSemanticsRefresh(
        child: FractionallySizedBox(
          heightFactor: FormMetrics.sheetHeightFactor,
          child: CalendarCheckPeriodSheet(
            states: states,
            period: period,
            kind: kind,
            eventOf: eventOf,
            onLeaveOut: onLeaveOut,
            onOpenEvent: onOpenEvent,
          ),
        ),
      ),
    );
  }

  @override
  State<CalendarCheckPeriodSheet> createState() =>
      _CalendarCheckPeriodSheetState();
}

class _CalendarCheckPeriodSheetState extends State<CalendarCheckPeriodSheet> {
  final CalendarCheckRuleCaptionLines _ruleLines =
      CalendarCheckRuleCaptionLines();
  final _SampleCaptionLines _sampleLines = _SampleCaptionLines();

  /// The labels and what they were built for: a rename of a category is
  /// the only state that builds them again.
  ({AppLocalizations l10n, int revision, CheckLabels labels})? _labels;

  /// Whether the sheet has shown this period's evidence: its turning null
  /// afterwards — the check can no longer be judged there — closes it.
  bool _hadEvidence = false;

  bool _closed = false;

  /// The route the sheet sits in, taken outside a listener or a tap, which
  /// may not read an inherited widget.
  ModalRoute<dynamic>? _route;

  /// From the press until the write's outcome shows: the action row is
  /// disabled in place. Released by a refusal, by an answer that nothing
  /// was sent, by evidence that shows what was asked for, or — once the
  /// write was taken — by a later state no longer reading, whose read
  /// ended without showing it, or by the answer itself when a settled state
  /// was heard since the press ([_settledSincePress]). A read landing before
  /// the write has answered releases nothing on its own: it may be one that
  /// has nothing to do with the write, and a second press would send a
  /// second write.
  bool _writing = false;

  /// The write was taken: a later state no longer reading has seen it.
  bool _taken = false;

  /// A settled state — shown, not reading — was heard since the press. The
  /// listener hears only new states, so this is never the one that stood
  /// at the press. Kept from before the answer, because the read after the
  /// write can land before the answer arrives — on evidence that need not
  /// show the asked state, when a pull or another edit landed in between —
  /// and nothing would release the row after it. A reading mark cannot be
  /// the signal: the bloc shows a short history's read, and puts a state
  /// back after a read that threw, with no mark before it. A settled state
  /// from a read already in flight at the press releases early at the
  /// answer: the lesser error than a row held for good, since a second
  /// press finds the row as the table holds it and sends nothing.
  bool _settledSincePress = false;

  /// Whether the write held asks to leave the period out.
  bool _leavingOut = false;

  CheckEvidence? _evidenceIn(CheckDetailState state) {
    if (state is! CheckDetailShown) return null;
    final evidence = state.evidence;
    return evidence != null && evidence.period.start == widget.period.start
        ? evidence
        : null;
  }

  /// Whether [evidence] shows the period as the write held asked for.
  bool _shows(CheckEvidence? evidence) =>
      evidence != null &&
      (evidence.period.state == CheckPeriodState.excused) == _leavingOut;

  /// Whether the page's bloc has answered this period with nothing: there
  /// is no period to show, and the sheet would stay titled and empty.
  bool _answeredNothing(CheckDetailState state) =>
      state is CheckDetailShown &&
      state.evidenceFor == widget.period.start &&
      _evidenceIn(state) == null;

  /// Whether a read under another period has landed — an edit changed what
  /// the check is judged per: a week's sheet must not turn into a month's
  /// under its title. While that read runs the state keeps the sheet's kind.
  bool _otherKind(CheckDetailState state) =>
      state is CheckDetailShown && !state.reading && state.kind != widget.kind;

  static int _revisionOf(CheckDetailState state) => state is CheckDetailShown
      ? state.categoriesRevision
      : CalendarCategories.revision;

  /// The title last drawn from a shown state.
  ({DateTime today, int revision})? _shownTitle;

  /// What the title reads of [state], so the header rebuilds when the day
  /// moves — a closed week starts naming its year at New Year — and on no
  /// other state. Before the first shown state the period's middle day
  /// stands for today: the title then names no year it might drop a frame
  /// later. After it a state that shows nothing — the check gone, the
  /// sheet closing — keeps the title last drawn, its year included.
  ({DateTime today, int revision}) _titleOf(CheckDetailState state) {
    if (state is CheckDetailShown) {
      return _shownTitle = (
        today: state.today,
        revision: state.categoriesRevision,
      );
    }
    return _shownTitle ??
        (today: _middleDay, revision: CalendarCategories.revision);
  }

  /// The period's middle day; a custom or one-time period's from its own
  /// ends, since its unit alone does not say where it ends.
  DateTime get _middleDay {
    final kind = widget.kind;
    final start = widget.period.start;
    if (kind is TargetPeriod) {
      return CalendarCheckPeriods(
        kind,
        weekStart: start.weekday,
      ).middleOf(start);
    }
    final days = CalendarCheckPeriods.dayCount(start, widget.period.end);
    return DateTime.utc(start.year, start.month, start.day + (days - 1) ~/ 2);
  }

  CheckLabels _labelsFor(AppLocalizations l10n, int revision) {
    final kept = _labels;
    if (kept != null &&
        identical(kept.l10n, l10n) &&
        kept.revision == revision) {
      return kept.labels;
    }
    final labels = CheckLabels.fromCatalogue(l10n);
    _labels = (l10n: l10n, revision: revision, labels: labels);
    return labels;
  }

  /// Takes the sheet's route away — popped when on top, removed from under
  /// an event's sheet otherwise; once.
  void _close() {
    if (_closed || !mounted) return;
    final route = _route;
    if (route == null || !route.isActive) return;
    _closed = true;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  @override
  void initState() {
    super.initState();
    // A period opened over a shown page has its evidence before the sheet
    // listens.
    _hadEvidence = _evidenceIn(widget.states.state) != null;
    // One answered before the sheet listened is heard here.
    if (_answeredNothing(widget.states.state)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  void _heard(BuildContext context, CheckDetailState state) {
    if (state is CheckDetailGone ||
        _answeredNothing(state) ||
        _otherKind(state)) {
      _close();
      return;
    }
    final evidence = _evidenceIn(state);
    if (evidence == null) {
      if (_hadEvidence) _close();
      return;
    }
    _hadEvidence = true;
    if (_writing && state is CheckDetailShown && !state.reading) {
      _settledSincePress = true;
    }
    if (_writing &&
        _taken &&
        (_shows(evidence) || (state is CheckDetailShown && !state.reading))) {
      setState(() => _writing = false);
    }
  }

  Future<void> _press({required bool leaveOut}) async {
    if (_writing) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _writing = true;
      _taken = false;
      _settledSincePress = false;
      _leavingOut = leaveOut;
    });
    CheckLeaveOutOutcome outcome;
    try {
      outcome = await widget.onLeaveOut(leaveOut);
    } catch (e, st) {
      debugPrint('[CalendarCheckPeriodSheet] write failed: $e\n$st');
      outcome = CheckLeaveOutOutcome.refused;
    }
    if (!mounted || _closed) return;
    switch (outcome) {
      case CheckLeaveOutOutcome.refused:
        OverlaySnackbar.show(context, l10n.calendarCheckSaveFailed);
        setState(() => _writing = false);
        return;
      // Nothing was written, so no read owes the sheet a state: a hold
      // waiting on one could last for good (CU).
      case CheckLeaveOutOutcome.nothingToSend:
        setState(() => _writing = false);
        return;
      case CheckLeaveOutOutcome.written:
        break;
    }
    _taken = true;
    // The read after the write may already have landed: showing the asked
    // state, or settled and heard since the press, whatever it shows. The
    // state that stood at the press is never heard.
    final now = widget.states.state;
    if (_shows(_evidenceIn(now)) ||
        (_settledSincePress && now is CheckDetailShown && !now.reading)) {
      setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        // Live-apply: the one write is the action row, so ✕ closes and the
        // trailing slot stays empty. No hairline (the filler's rule).
        BlocSelector<
          StateStreamable<CheckDetailState>,
          CheckDetailState,
          ({DateTime today, int revision})
        >(
          bloc: widget.states,
          selector: _titleOf,
          builder: (context, title) => FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.close,
            onLeading: _close,
            leadingIdentifier: SemanticsIds.checkPeriodClose,
            title: _labelsFor(
              l10n,
              title.revision,
            ).periodTitle(widget.period, widget.kind, today: title.today),
            trailing: const SizedBox.shrink(),
            trailingInset: FormMetrics.headerActionInset,
            stackTitleAtLargeText: true,
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) =>
                BlocConsumer<
                  StateStreamable<CheckDetailState>,
                  CheckDetailState
                >(
                  bloc: widget.states,
                  listener: _heard,
                  buildWhen: (_, state) => state is CheckDetailShown,
                  builder: (context, state) => CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          RowMetrics.groupInset,
                          FormMetrics.bodyTop,
                          RowMetrics.groupInset,
                          FormMetrics.bodyBottom + clearance,
                        ),
                        sliver: SliverMainAxisGroup(
                          slivers: _body(
                            context,
                            l10n,
                            _labelsFor(l10n, _revisionOf(state)),
                            state,
                            constraints.maxWidth,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ),
        ),
      ],
    );
  }

  /// Empty until this period's evidence lands: the action first — none for
  /// a one-time check — then one group per rule.
  List<Widget> _body(
    BuildContext context,
    AppLocalizations l10n,
    CheckLabels labels,
    CheckDetailState state,
    double width,
  ) {
    final evidence = _evidenceIn(state);
    if (state is! CheckDetailShown || evidence == null) return const [];
    return [
      if (!widget.kind.isOnce)
        SliverToBoxAdapter(
          child: _action(l10n, evidence, held: !_isPeriodOf(state)),
        ),
      for (var i = 0; i < evidence.rules.length; i++)
        ..._rule(context, l10n, labels, state, evidence, i, width),
    ];
  }

  /// Whether the sheet's period is still one of the check's as the store
  /// holds it: the same shape, and — since a custom length whose stored day
  /// moved keeps its shape — a period of its layout starting on the sheet's
  /// first day. The newest check's layout, not the drawn read's: that is
  /// the one a write is decided on.
  bool _isPeriodOf(CheckDetailShown state) {
    final check = state.check;
    if (check.shape != widget.kind) return false;
    if (check.shape.isCalendar) return true;
    final start = widget.period.start;
    final layout = CalendarCheckPeriods.of(
      check,
      weekStart: state.appearance.weekStart.weekday,
    );
    return layout.covers(start) && layout.startOf(start) == start;
  }

  /// "Don't count this week" / "Count this week again", sized over both
  /// forms so the flip never moves the groups below (default I). [held]
  /// while the check is no longer judged per the sheet's kind — an edit
  /// whose read has not landed (DZ): a press would write a week's day into
  /// a month under a week's words — or while its period is no longer one of
  /// the check's, which the store would refuse quietly. The read that lands
  /// closes the sheet;
  /// the period put back gives the row back.
  Widget _action(
    AppLocalizations l10n,
    CheckEvidence evidence, {
    required bool held,
  }) {
    final excused = evidence.period.state == CheckPeriodState.excused;
    final kind = widget.kind.selectName;
    final leaveOut = FormActionRow(
      glyph: Icons.remove_circle_outline_rounded,
      label: l10n.calendarCheckLeaveOut(kind),
      onTap: null,
    );
    final countAgain = FormActionRow(
      glyph: Icons.add_circle_outline_rounded,
      label: l10n.calendarCheckCountAgain(kind),
      onTap: null,
    );
    final VoidCallback? onTap = _writing || held
        ? null
        : () => _press(leaveOut: !excused);
    return FormRowGroup(
      children: [
        CheckSizedRow(
          dividerIndent: FormMetrics.dividerIndentGlyph,
          candidates: [leaveOut, countAgain],
          child: FormActionRow(
            glyph: excused
                ? Icons.add_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            label: excused
                ? l10n.calendarCheckCountAgain(kind)
                : l10n.calendarCheckLeaveOut(kind),
            onTap: onTap,
            identifier: SemanticsIds.checkPeriodExclude,
          ),
        ),
      ],
    );
  }

  /// Rule [i]'s group: its row, then its events lazily — a yearly check's
  /// period can hold several hundred — or "Nothing counted".
  List<Widget> _rule(
    BuildContext context,
    AppLocalizations l10n,
    CheckLabels labels,
    CheckDetailShown state,
    CheckEvidence evidence,
    int i,
    double width,
  ) {
    final check = state.check;
    final rule = evidence.rules[i];
    final rows = rule.rows;
    final header = CalendarCheckRuleRow(
      result: rule.result,
      period: evidence.period,
      kind: widget.kind,
      today: state.today,
      labels: labels,
      captionLines: _ruleLines.linesFor(
        context,
        result: rule.result,
        period: evidence.period,
        kind: widget.kind,
        today: state.today,
        labels: labels,
        bodyWidth: width,
      ),
      paused: !check.enabled,
      identifier: SemanticsIds.checkPeriodRule(i),
    );
    if (rows.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: FormRowShell(
            first: true,
            last: true,
            trailingGap: false,
            child: header,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: RowMetrics.groupGap),
            child: AutomationId(
              identifier: SemanticsIds.checkPeriodEmpty(i),
              child: FormCaption(
                text: l10n.calendarCheckNothingCounted,
                padding: FormMetrics.groupCaptionPadding,
              ),
            ),
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: rows.length + 1,
        itemBuilder: (context, index) => FormRowShell(
          first: index == 0,
          last: index == rows.length,
          child: index == 0
              ? header
              : _sample(
                  context,
                  l10n,
                  labels,
                  i,
                  rule.result.rule,
                  rows[index - 1],
                  state.today,
                  width,
                ),
        ),
      ),
    ];
  }

  Widget _sample(
    BuildContext context,
    AppLocalizations l10n,
    CheckLabels labels,
    int ruleIndex,
    CheckRule rule,
    CheckEvidenceRow row,
    DateTime today,
    double width,
  ) {
    final event = widget.eventOf(row.eventId);
    final caption = labels.sampleCaption(rule, row);
    final Widget leading;
    final Widget compactLeading;
    if (event == null) {
      // The calendar no longer holds it: no look to draw and nothing to
      // open, so the row names the field, as a rule with no category does.
      leading = compactLeading = FormGlyph(
        icon: Icons.event_rounded,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      );
    } else {
      final icon = CalendarCategories.iconFor(event);
      final color = EventSummaryProvider.colorFor(
        event,
        CalendarCategories.resolve(event.categoryId),
      );
      leading = EventAvatar(icon: icon, color: color);
      compactLeading = FormGlyph(icon: icon, color: color);
    }
    final opens = event != null;
    // A missed or a planned occurrence wears its shape at the title's end,
    // as a counted one would look the same but for a word in the caption.
    // Decoration: the spoken label already says missed or planned.
    final state = row.missed
        ? CheckStateGlyph.missed
        : row.planned
        ? CheckStateGlyph.planned
        : null;
    return FormMeterRow(
      leading: leading,
      compactLeading: compactLeading,
      label: row.title,
      labelTrailing: reportLabelEnd(
        state: state == null
            ? null
            : FormTrailingGlyph(
                icon: state.icon,
                color: state.colorIn(Theme.of(context).colorScheme),
              ),
        opens: opens,
      ),
      caption: caption,
      captionLines: _sampleLines.linesFor(
        context,
        rule: rule,
        caption: caption,
        today: today,
        labels: labels,
        bodyWidth: width,
      ),
      onTap: opens ? () => widget.onOpenEvent(event, row.day) : null,
      semanticsLabel: labels.sampleSpoken(rule, row),
      // The button role alone does not say an event's sheet opens; Android
      // only, as `reportDetailHint`.
      semanticsHint: opens && defaultTargetPlatform == TargetPlatform.android
          ? l10n.calendarCheckOpensEventHint
          : null,
      identifier: SemanticsIds.checkPeriodSample(
        ruleIndex,
        row.eventId,
        row.day,
      ),
    );
  }
}

/// The caption lines of a rule's event rows: the most any caption the
/// rule's rows can take wraps to at the caption width, or the caption shown
/// where a value its templates did not foresee wraps further — as
/// [CalendarCheckRuleCaptionLines] sizes a rule row.
class _SampleCaptionLines {
  final LruCache<Object, int> _templates = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );
  final LruCache<Object, int> _shown = LruCache(
    maxSize: CheckMetrics.captionLayoutCacheSize,
  );

  int linesFor(
    BuildContext context, {
    required CheckRule rule,
    required String caption,
    required DateTime today,
    required CheckLabels labels,
    required double bodyWidth,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = reportCaptionStyleOf(context);
    final direction = Directionality.of(context);
    final width = CalendarCheckRuleCaptionLines.widthOf(bodyWidth, scaler);
    final layout = (
      width: width,
      scaler: scaler,
      style: style,
      direction: direction,
      labels: labels,
    );
    final templateKey = (layout: layout, rule: rule, year: today.year);
    var lines = _templates.get(templateKey);
    if (lines == null) {
      lines = _measure(
        labels.sampleCaptionTemplates(
          rule,
          today,
          widest: (days, format) {
            final names = [for (final day in days) format.format(day)];
            final widest = ReportTagCaptions.widestOf(
              names,
              style,
              scaler,
              direction,
            );
            return days[names.indexOf(widest)];
          },
        ),
        width: width,
        scaler: scaler,
        style: style,
        direction: direction,
      );
      _templates.put(templateKey, lines);
    }
    final shownKey = (layout: layout, caption: caption);
    var shown = _shown.get(shownKey);
    if (shown == null) {
      shown = _measure(
        [caption],
        width: width,
        scaler: scaler,
        style: style,
        direction: direction,
      );
      _shown.put(shownKey, shown);
    }
    return math.max(lines, shown);
  }

  static int _measure(
    List<String> templates, {
    required double width,
    required TextScaler scaler,
    required TextStyle style,
    required TextDirection direction,
  }) => reportCaptionLines(
    templates,
    style: style,
    scaler: scaler,
    direction: direction,
    width: width,
  );
}
