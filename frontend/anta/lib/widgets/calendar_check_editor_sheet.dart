import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../constants/calendar_icons.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import '../services/calendar_check_report_service.dart';
import '../services/event_time_formatter.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_notice_planner.dart';
import '../utils/calendar_check_rule_problem.dart';
import 'app_dialogs.dart';
import 'calendar_check_notice_sheet.dart';
import 'calendar_check_rule_sheet.dart';
import 'calendar_check_sheet_parts.dart';
import 'calendar_date_picker_sheet.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'overlay_snackbar.dart';
import 'report_category_group.dart'
    show reportCaptionLines, reportCaptionStyleOf;
import 'report_detail_cues.dart';

/// What the check editor hands back; `null` when it was left, or saved with
/// nothing changed.
sealed class CalendarCheckEditorResult {
  const CalendarCheckEditorResult();
}

/// The check as the sheet left it: a new one with the id `''` and the day
/// it was opened as its creation — the store gives both when it creates —
/// or an edit with its id, switch, position and left-out days as they were
/// stored.
final class CalendarCheckEditorSaved extends CalendarCheckEditorResult {
  final CalendarCheck check;

  /// An edit's draft as the form opened, null for a new check: what [check]
  /// is told apart from, so the Save lands on the check as it is by then
  /// and carries only what its user changed (EH, [CalendarCheck.landOn]).
  final CalendarCheck? base;

  const CalendarCheckEditorSaved(this.check, {this.base});
}

/// The check with [id] is to go — already confirmed inside the sheet.
final class CalendarCheckEditorDeleted extends CalendarCheckEditorResult {
  final String id;

  const CalendarCheckEditorDeleted(this.id);
}

/// The form a whole check is made or changed in (`sheets.md` §2): its name,
/// its rules and how they combine, its period and where its history starts,
/// and its two notices.
///
/// Writes nothing and waits for nothing: the caller's bloc writes the result
/// (record AM), as the Alerts hub does a digest's. A form sheet on
/// [FormSheetFrame]: leaving asks first once anything differs from what the
/// form opened with, and Save is held while there is no rule or a rule has
/// a problem ([checkRuleProblemOf]).
class CalendarCheckEditorSheet extends StatefulWidget {
  /// The check to edit, or null for a new one. Never a check this build
  /// cannot read: such a check opens its page, where Delete is the one live
  /// action (AC).
  final CalendarCheck? initial;

  /// A check to copy (a check page's Duplicate), never with [initial]: the
  /// form is a new check's, opened filled with what the template says the
  /// check judges — its name, rules, match, period and start — and nothing
  /// it holds as a check of its own: no id, no left-out day, no notice (a
  /// new check arms nothing), the switch on, created on the sheet's today.
  final CalendarCheck? template;

  /// The caller's snapshot of the calendar: its day is the sheet's today —
  /// a new check's creation, a new check's "this week", the date picker's
  /// bounds — and the rule sheet's number preview reads it.
  final CheckReportInput input;

  /// What the date picker draws its grid with, passed in rather than re-read
  /// (the picker's own rule).
  final CalendarAppearance appearance;

  CalendarCheckEditorSheet({
    super.key,
    required this.initial,
    this.template,
    required this.input,
    required this.appearance,
  }) : assert(initial?.isReadable ?? true, 'an unreadable check is not edited'),
       assert(initial == null || template == null, 'an edit or a copy'),
       assert(
         template?.isReadable ?? true,
         'an unreadable check is not copied',
       );

  static Future<CalendarCheckEditorResult?> show(
    BuildContext context, {
    required CalendarCheck? initial,
    CalendarCheck? template,
    required CheckReportInput input,
    required CalendarAppearance appearance,
  }) {
    return showModalBottomSheet<CalendarCheckEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      // The frame owns the drag (the route's own would pop past the guard)
      // and paints the ground and the radius itself.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      // It opens the rule sheet, the date picker, menus and dialogs over
      // itself.
      builder: (_) => FormSheetSemanticsRefresh(
        child: FractionallySizedBox(
          heightFactor: FormMetrics.sheetHeightFactor,
          child: CalendarCheckEditorSheet(
            initial: initial,
            template: template,
            input: input,
            appearance: appearance,
          ),
        ),
      ),
    );
  }

  @override
  State<CalendarCheckEditorSheet> createState() =>
      _CalendarCheckEditorSheetState();
}

class _CalendarCheckEditorSheetState extends State<CalendarCheckEditorSheet> {
  late final TextEditingController _nameController;
  final FormHeaderHairline _hairline = FormHeaderHairline();

  /// What the form opened on; every field it does not edit passes through
  /// from here.
  late final CalendarCheck _base;
  late final CalendarCheck _initialDraft;

  late List<CheckRule> _rules;
  late CheckMatch _match;
  late TargetPeriod _period;
  late CheckStart _start;
  DateTime? _startDay;

  late CheckNotice _result;

  /// The reminder as stored, its offset never lowered here: the draft clamps
  /// it under the period's ceiling, so a period tried and taken back leaves
  /// the offset — and the form — as they were.
  late CheckNotice _reminder;

  bool _leaving = false;

  /// Set by the Save that pops: a second press before the route has gone
  /// would pop the page under the sheet.
  bool _saved = false;

  /// Held while a sub-sheet is up, so a second tap during its opening
  /// animation cannot stack a second one.
  bool _sheetOpen = false;

  /// Each rule's caption lines, measured once per rule while the width, the
  /// scale, the style and the locale they were measured in hold.
  final Map<CheckRule, int> _captionLines = {};
  Object? _captionLinesIn;

  /// The Result and the Reminder rows as last built, with every string they
  /// draw or are sized over, and the text scale and bold text the widest of
  /// those were ranked under. The form is built again on each frame of the
  /// keyboard's slide — its clearance reads the inset — and these two
  /// measure every value they are sized over and lay out invisible rows:
  /// the same widgets are handed back while those strings stand, so that
  /// work stays out of the slide.
  List<Widget>? _noticeRows;
  List<String>? _noticeRowsOf;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    _base =
        widget.initial ??
        (template == null
            ? CalendarCheck(id: '', createdAt: widget.input.today)
            // Field by field, never the template's copyWith: a field the
            // model gains later must not ride along into the copy unseen.
            : CalendarCheck(
                id: '',
                name: template.name,
                period: template.period,
                match: template.match,
                rules: template.rules,
                start: template.start,
                startDay: template.startDay,
                createdAt: widget.input.today,
              ));
    _nameController = TextEditingController(text: _base.name);
    _rules = [..._base.rules];
    _match = _base.match;
    _period = _base.period;
    _start = _base.start;
    _startDay = _base.startDay;
    _result = _base.result;
    _reminder = _base.reminder;
    _initialDraft = _buildDraft();
  }

  /// A hot reload may have changed how the kept rows are built.
  @override
  void reassemble() {
    super.reassemble();
    _noticeRows = null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _hairline.dispose();
    super.dispose();
  }

  /// Everything the form edits, as the check it would save; the reminder's
  /// offset under the period's ceiling, on or off, since a higher one is not
  /// storable.
  CalendarCheck _buildDraft() => _base.copyWith(
    name: _nameController.text.trim(),
    period: _period,
    match: _match,
    rules: List.unmodifiable(_rules),
    start: _start,
    startDay: _startDay,
    clearStartDay: _startDay == null,
    result: _result,
    reminder: _reminder.reminderWithin(_period),
  );

  /// The form's fingerprint: [CalendarCheck] compares by every stored field.
  bool get _isDirty => _buildDraft() != _initialDraft;

  CheckRuleProblem? _problemOf(CheckRule rule, CheckLabels labels) =>
      checkRuleProblemOf(rule, _period, needsCategory: labels.needsCategory);

  /// What holds Save, in words — no rule yet, or the first rule's problem —
  /// or null while it may save. Save's hint too: a dimmed Save gives a
  /// screen reader's user no reason.
  String? _heldBy(CheckLabels labels) {
    if (_rules.isEmpty) return labels.l10n.calendarCheckSaveNeedsRule;
    for (final rule in _rules) {
      if (_problemOf(rule, labels) case final problem?) {
        return labels.ruleProblem(problem, _period);
      }
    }
    return null;
  }

  // --- Leaving and saving -------------------------------------------------

  /// Serves ✕, back, the system back gesture, the barrier and a dismissing
  /// drag.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      final leave = !_isDirty || await AppDialogs.confirmDiscard(context);
      if (!leave || !mounted) return;
      Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  /// Never through the guard: saving is the one exit that keeps what was
  /// entered. The draft and its problems are judged again here, never taken
  /// from the last build: a category deleted while the sheet stood open
  /// holds it, and the form is drawn again so the rule wears its problem and
  /// Save is held, rather than a live Save that does nothing. An edit that
  /// changed nothing hands back `null`, so no write bumps the check's
  /// version for nothing. A new check past the cap is refused here, in the
  /// overlay — a restore or a sync may have filled the list since the
  /// caller's + was live — and the form stays.
  void _onSave() {
    if (_saved) return;
    final l10n = AppLocalizations.of(context)!;
    final draft = _buildDraft();
    if (_heldBy(CheckLabels.fromCatalogue(l10n)) != null) {
      setState(() {});
      return;
    }
    if (_isEditing) {
      _saved = true;
      Navigator.of(context).pop(
        draft != _initialDraft
            ? CalendarCheckEditorSaved(draft, base: _initialDraft)
            : null,
      );
      return;
    }
    if (CalendarChecks.all.length >= CheckMetrics.maxChecks) {
      OverlaySnackbar.show(
        context,
        l10n.calendarCheckAddFull(CheckMetrics.maxChecks),
        duration: AppConstants.snackbarDuration,
      );
      return;
    }
    _saved = true;
    Navigator.of(context).pop(CalendarCheckEditorSaved(draft));
  }

  Future<void> _delete() async {
    final id = widget.initial?.id;
    if (id == null) return;
    _blur();
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.calendarCheckDeleteTitle,
      content: l10n.calendarCheckDeleteBody,
      confirmText: l10n.delete,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop(CalendarCheckEditorDeleted(id));
  }

  // --- Sub-sheets and choices ----------------------------------------------

  /// Before every sub-sheet and dialog: a name field left focused takes the
  /// focus back when it closes, and the keyboard comes up over a form the
  /// user had finished typing in.
  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  /// The rule sheet on the rule at [index], or on a new rule when null:
  /// Done replaces or appends, Remove deletes, a cancel keeps — and draws
  /// the form again, since its preview may have spent a pattern or the
  /// catalogue moved while it stood open.
  Future<void> _openRule(int? index) async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final CheckRuleSheetResult? result;
    try {
      result = await CalendarCheckRuleSheet.show(
        context,
        initial: index == null ? null : _rules[index],
        period: _period,
        canRemove: index != null && _rules.length > 1,
        input: widget.input,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted) return;
    switch (result) {
      case CheckRuleSaved(:final rule):
        setState(() {
          if (index == null) {
            _rules.add(rule);
          } else {
            _rules[index] = rule;
          }
        });
      case CheckRuleRemoved():
        if (index != null) setState(() => _rules.removeAt(index));
      case null:
        setState(() {});
    }
  }

  /// The notice sheet on the draft's notices — the reminder as the draft
  /// clamps it. Done replaces what changed in the form's memory, a cancel
  /// keeps both; a reminder handed back with the offset it went in with
  /// keeps the remembered one and takes only its switch and time, so a
  /// reminder touched under a shorter period keeps its days for a longer
  /// one (CH).
  ///
  /// Whether a notice may be switched on is read here, from the list as it
  /// stands, by the planner's rule (DX, EC): a check that came into the
  /// editor without a place while ten others count is held; one that came
  /// in counting keeps live switches all session, since its stored row
  /// still holds its place.
  Future<void> _openNotices() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final draft = _buildDraft();
    final place = CheckNotifyingRule.placeOf(_base.id, CalendarChecks.all);
    final (CheckNotice, CheckNotice)? picked;
    try {
      picked = await CalendarCheckNoticeSheet.show(
        context,
        result: draft.result,
        reminder: draft.reminder,
        // Judged before the clamp: a reminder set at 3 days before 09:00
        // reads under Day as one never set, and would take the seed.
        resultSet: _result != const CheckNotice(),
        reminderSet: _reminder != const CheckNotice(),
        period: _period,
        weekStart: widget.input.weekStart,
        canRemind: _canRemind,
        held: place.full && !CheckNotifyingRule.counts(_base),
        waits: place.waits,
        paused: !_base.enabled,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted || picked == null) return;
    final (result, reminder) = picked;
    setState(() {
      _result = result;
      _reminder = reminder.offset == draft.reminder.offset
          ? _reminder.copyWith(on: reminder.on, minute: reminder.minute)
          : reminder;
    });
  }

  /// Some rule is "at least": a reminder speaks only while something is
  /// still to do (§5.3).
  bool get _canRemind =>
      _rules.any((rule) => rule.comparison == CheckComparison.atLeast);

  /// A period re-judges every rule against its length (a days target can
  /// become refused); the draft clamps the reminder under its ceiling.
  void _selectPeriod(TargetPeriod period) => setState(() => _period = period);

  /// "A date…" opens the picker at once; a cancel keeps the start and the
  /// day the check had. Leaving a date drops its day.
  Future<void> _selectStart(CheckStart start) async {
    if (start != CheckStart.date) {
      setState(() {
        _start = start;
        _startDay = null;
      });
      return;
    }
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final today = widget.input.today;
    final DateTime? picked;
    try {
      picked = await CalendarDatePickerSheet.pickSingle(
        context,
        initialDate: _startDay ?? today,
        firstDate: DateTime.utc(
          today.year - CheckMetrics.historyYears,
          today.month,
          today.day,
        ),
        lastDate: DateTime.utc(
          today.year + CheckMetrics.historyYears,
          today.month,
          today.day,
        ),
        appearance: widget.appearance,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted || picked == null) return;
    setState(() {
      _start = CheckStart.date;
      _startDay = picked;
    });
  }

  // --- Words ----------------------------------------------------------------

  static String _periodWord(AppLocalizations l10n, TargetPeriod period) =>
      switch (period) {
        TargetPeriod.day => l10n.categoryGoalPeriodDay,
        TargetPeriod.week => l10n.categoryGoalPeriodWeek,
        TargetPeriod.month => l10n.categoryGoalPeriodMonth,
        TargetPeriod.year => l10n.categoryGoalPeriodYear,
      };

  static String _matchWord(AppLocalizations l10n, CheckMatch match) =>
      switch (match) {
        CheckMatch.all => l10n.calendarCheckMatchAll,
        CheckMatch.any => l10n.calendarCheckMatchAny,
      };

  /// A new check is not made yet, so its own start is the period it would
  /// be made in; a stored one's is the day it was made (AG).
  String _createdWord(AppLocalizations l10n, TargetPeriod period) => _isEditing
      ? l10n.calendarCheckStartCreated
      : l10n.calendarCheckStartThisPeriod(period.name);

  String _startItem(AppLocalizations l10n, CheckStart start) => switch (start) {
    CheckStart.firstEvent => l10n.calendarCheckStartFirstEvent,
    CheckStart.created => _createdWord(l10n, _period),
    CheckStart.date => l10n.calendarCheckStartDate,
  };

  String _startValue(AppLocalizations l10n) {
    final day = _startDay;
    if (_start == CheckStart.date && day != null) {
      return DateFormat.yMMMd(l10n.localeName).format(day);
    }
    return _startItem(l10n, _start);
  }

  /// The day of this year the locale's short date writes longest, on a
  /// two-digit day; ties keep September, the spec's template (§2.2).
  String _widestDate(AppLocalizations l10n) {
    final format = DateFormat.yMMMd(l10n.localeName);
    final year = widget.input.today.year;
    const september = 9;
    var widest = '';
    for (var i = 0; i < DateTime.monthsPerYear; i++) {
      final month = (september - 1 + i) % DateTime.monthsPerYear + 1;
      final text = format.format(DateTime.utc(year, month, _twoDigitDay));
      if (text.length > widest.length) widest = text;
    }
    return widest;
  }

  /// A day every month has, written in two digits.
  static const int _twoDigitDay = 28;

  /// What a screen reader hears for a rule (sheets §8): the sentence with the
  /// period, then the problem; a rule whose every category is gone says its
  /// problem once, as the sentence's first words in the categories' place.
  String _spoken(
    CheckRule rule,
    CheckRuleProblem? problem,
    CheckLabels labels,
  ) {
    final sentence = labels.sentenceWithPeriodSpoken(rule, _period);
    if (problem == null || problem == CheckRuleProblem.needsCategory) {
      return sentence;
    }
    return '$sentence. ${labels.ruleProblem(problem, _period)}';
  }

  // --- Rows -----------------------------------------------------------------

  /// The caption's width in a group [groupWidth] wide: the text column of a
  /// row with a leading box, which narrows at a large scale.
  static double _captionWidthOf(double groupWidth, TextScaler scaler) =>
      groupWidth -
      RowMetrics.groupInset -
      (FormMeterRow.isCompact(scaler)
          ? RowMetrics.glyphSize
          : FormMetrics.rowLeadingSize) -
      FormMetrics.gap -
      FormMetrics.rowEndPadding;

  /// What [rule]'s caption can say until the rule sheet hands back another
  /// rule: the rest of its sentence, and the problem it would have under
  /// each period — a days target another period refuses — or once its custom
  /// pattern is spent this session (AW), which only a rule that counts the
  /// number reads. Every other problem is fixed by the rule itself, and an
  /// all-gone rule keeps its caption.
  Set<String> _captionTemplates(CheckRule rule, CheckLabels labels) => {
    labels.ruleCaption(rule),
    for (final period in TargetPeriod.values)
      if (checkRuleProblemOf(rule, period, needsCategory: (_) => false)
          case final problem?)
        labels.ruleProblem(problem, period),
    if (rule.measure == CheckMeasure.number &&
        rule.number?.mode == CheckNumberMode.pattern)
      labels.ruleProblem(CheckRuleProblem.patternRanOut, _period),
  };

  /// The most lines [_captionTemplates] take at the caption's width, capped:
  /// a problem coming or going — a category deleted elsewhere, the Every
  /// row — never moves the row.
  int _captionLinesOf(
    BuildContext context,
    CheckRule rule,
    CheckLabels labels, {
    required double groupWidth,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = reportCaptionStyleOf(context);
    final direction = Directionality.of(context);
    final width = _captionWidthOf(groupWidth, scaler);
    final measuredIn = (
      width,
      scaler,
      style,
      direction,
      labels.l10n.localeName,
    );
    if (measuredIn != _captionLinesIn) {
      _captionLinesIn = measuredIn;
      _captionLines.clear();
    }
    return _captionLines.putIfAbsent(
      rule,
      () => math.min(
        reportCaptionLines(
          _captionTemplates(rule, labels),
          style: style,
          scaler: scaler,
          direction: direction,
          width: width,
        ),
        CheckMetrics.ruleCaptionMaxLines,
      ),
    );
  }

  /// One rule (sheets §2.3, D): its categories as the label, the rest of its
  /// sentence as the caption — or the problem's words — and the problem's
  /// glyph before the chevron. Sized by its own value: it changes only
  /// behind the rule sheet (BP).
  Widget _buildRule(
    BuildContext context,
    int index,
    CheckLabels labels, {
    required double groupWidth,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final rule = _rules[index];
    final problem = _problemOf(rule, labels);
    final gone = problem == CheckRuleProblem.needsCategory;
    final categoryId = labels.firstCategoryId(rule);
    final Widget leading;
    final Widget compactLeading;
    if (categoryId == null) {
      leading = FormGlyph(
        icon: Icons.category_rounded,
        color: scheme.onSurfaceVariant,
      );
      compactLeading = leading;
    } else {
      final category = CalendarCategories.resolve(categoryId);
      final icon =
          CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;
      leading = EventAvatar(icon: icon, color: category.color);
      compactLeading = FormGlyph(icon: icon, color: category.color);
    }
    return FormMeterRow(
      leading: leading,
      compactLeading: compactLeading,
      label: labels.categories(rule),
      unbindLabelToFit: true,
      // The state's box is held on a healthy rule too, so the label wraps
      // the same with or without a problem.
      labelTrailing: reportLabelEnd(
        state: problem == null
            ? const SizedBox.square(dimension: FormMetrics.trailingIconSize)
            : FormTrailingGlyph(
                icon: gone
                    ? Icons.link_off_rounded
                    : Icons.warning_amber_rounded,
                color: scheme.error,
              ),
        opens: true,
      ),
      // "Needs a category" is the label already; its caption keeps the
      // measure.
      caption: problem == null || gone
          ? labels.ruleCaption(rule)
          : labels.ruleProblem(problem, _period),
      captionColor: problem == null || gone ? null : scheme.error,
      captionLines: _captionLinesOf(
        context,
        rule,
        labels,
        groupWidth: groupWidth,
      ),
      onTap: () => _openRule(index),
      semanticsLabel: _spoken(rule, problem, labels),
      identifier: SemanticsIds.checkEditorRule(index),
    );
  }

  Widget _buildMatch(
    AppLocalizations l10n,
    CheckMatch match, {
    required bool live,
  }) => FormMenuRow<CheckMatch>(
    glyph: Icons.rule_rounded,
    label: l10n.calendarCheckKeptWhen,
    value: _matchWord(l10n, match),
    // Every answer decides beside or under the label together (BO).
    valueTemplates: [
      for (final each in CheckMatch.values) _matchWord(l10n, each),
    ],
    selected: match,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorMatch : null,
    semanticsHint: live && _rules.length < 2
        ? l10n.calendarCheckMatchNeedsRules
        : null,
    items: [
      for (final item in CheckMatch.values)
        FormMenuItem(
          value: item,
          label: _matchWord(l10n, item),
          identifier: SemanticsIds.checkEditorMatchItem(item.name),
        ),
    ],
    // One rule has nothing to combine; the stored answer stays.
    onSelected: live && _rules.length > 1
        ? (match) => setState(() => _match = match)
        : null,
  );

  Widget _buildPeriod(
    AppLocalizations l10n,
    TargetPeriod period, {
    required bool live,
  }) => FormMenuRow<TargetPeriod>(
    glyph: Icons.repeat_rounded,
    label: l10n.digestEvery,
    value: _periodWord(l10n, period),
    valueTemplates: [
      for (final each in TargetPeriod.values) _periodWord(l10n, each),
    ],
    selected: period,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorPeriod : null,
    items: [
      for (final item in TargetPeriod.values)
        FormMenuItem(
          value: item,
          label: _periodWord(l10n, item),
          identifier: SemanticsIds.checkEditorPeriodItem(item.name),
        ),
    ],
    onSelected: live ? _selectPeriod : null,
  );

  /// Every value the Counts from row can show: the three items' words — a
  /// new check's "This week" in each period — and the widest date.
  List<String> _startTemplates(AppLocalizations l10n) => [
    l10n.calendarCheckStartFirstEvent,
    if (_isEditing)
      l10n.calendarCheckStartCreated
    else
      for (final period in TargetPeriod.values) _createdWord(l10n, period),
    l10n.calendarCheckStartDate,
    _widestDate(l10n),
  ];

  Widget _buildStart(
    AppLocalizations l10n,
    String value,
    List<String> templates, {
    required bool live,
  }) => FormMenuRow<CheckStart>(
    glyph: Icons.start_rounded,
    label: l10n.calendarCheckCountsFrom,
    value: value,
    valueTemplates: templates,
    selected: _start,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorStart : null,
    items: [
      for (final item in CheckStart.values)
        FormMenuItem(
          value: item,
          label: _startItem(l10n, item),
          identifier: SemanticsIds.checkEditorStartItem(item.name),
        ),
    ],
    onSelected: live ? _selectStart : null,
  );

  /// The Result or the Reminder row's value (§5.4) under [period], the
  /// reminder's offset read under that period's ceiling as the draft clamps
  /// it.
  String _noticeValue(
    CheckLabels labels,
    TargetPeriod period, {
    required bool reminder,
  }) {
    final notice = reminder ? _reminder : _result;
    final weekStart = widget.input.weekStart.weekday;
    final time = EventTimeFormatter.formatMinute(notice.minute, context);
    return reminder
        ? labels.reminderValue(
            notice,
            period,
            weekStart: weekStart,
            time: time,
            canRemind: _canRemind,
          )
        : labels.resultValue(notice, period, weekStart: weekStart, time: time);
  }

  /// Every value the Result and the Reminder rows judge their form by, as
  /// one set (EE, EJ): "Off"; for each shape a notice's value can take, the
  /// instances that can be widest — both of the result's days, each weekday
  /// of a week's reminder, the days before in each plural class and at the
  /// period's ceiling — each at a morning's and an evening's two-digit
  /// hour, through the labels' own functions; and both rows' present values,
  /// so the reminder's no-"at least" reason counts only while it is shown
  /// (a rule's edit moves the group anyway). Whatever the notice sheet,
  /// Every or a switch makes of them so moves nothing below.
  List<String> _noticeTemplates(CheckLabels labels) {
    final weekStart = widget.input.weekStart.weekday;
    final templates = {
      labels.l10n.calendarCheckNoticeOff,
      _noticeValue(labels, _period, reminder: false),
      _noticeValue(labels, _period, reminder: true),
    };
    for (final minute in CheckMetrics.noticeTemplateMinutes) {
      final time = EventTimeFormatter.formatMinute(minute, context);
      for (final period in TargetPeriod.values) {
        for (var offset = 0; offset <= CheckNotice.maxResultOffset; offset++) {
          templates.add(
            labels.resultValue(
              CheckNotice(on: true, offset: offset),
              period,
              weekStart: weekStart,
              time: time,
            ),
          );
        }
        // A week's days before name a weekday: every one of them.
        final most = CheckNotice.maxReminderOffset(period);
        final offsets = {
          if (period == TargetPeriod.week)
            for (var offset = 0; offset <= most; offset++) offset,
          ...CheckMetrics.noticeTemplateDays,
          most,
        };
        for (final offset in offsets) {
          if (offset > most) continue;
          templates.add(
            labels.reminderValue(
              CheckNotice(on: true, offset: offset),
              period,
              weekStart: weekStart,
              time: time,
              canRemind: true,
            ),
          );
        }
      }
    }
    return templates.toList();
  }

  /// The Result and the Reminder rows (§2.2): either opens the notice sheet.
  /// Both judge their form over one set of values under both labels, so
  /// they keep one height and one form in every state (EE, EJ). The height
  /// is reserved by a few rows laid out unseen — "Off" and the widest values
  /// by measure, under each label — where a row per value would measure
  /// every value again at every change (EJ). By measure, not by characters
  /// (EP): German at 1.5 drew "Am Tag danach · 20:00", 21 characters, wider
  /// than the 22-character values chosen, and its row grew a line under the
  /// thumb. Built once per set of strings and what their widths read beside
  /// them, the text scale and bold text ([_noticeRows]).
  List<Widget> _buildNotices(AppLocalizations l10n, CheckLabels labels) {
    final templates = _noticeTemplates(labels);
    final labelTemplates = [
      l10n.calendarCheckResult,
      l10n.calendarCheckReminder,
    ];
    final values = [
      for (final reminder in [false, true])
        _noticeValue(labels, _period, reminder: reminder),
    ];
    final drawn = [
      ...labelTemplates,
      ...values,
      ...templates,
      '${MediaQuery.textScalerOf(context)}',
      '${MediaQuery.boldTextOf(context)}',
    ];
    final built = _noticeRows;
    if (built != null && listEquals(drawn, _noticeRowsOf)) return built;
    Widget row(String value, {required bool reminder, required bool live}) =>
        FormPickerRow(
          glyph: reminder
              ? Icons.notifications_outlined
              : Icons.fact_check_outlined,
          label: reminder
              ? l10n.calendarCheckReminder
              : l10n.calendarCheckResult,
          value: value,
          valueTemplates: templates,
          labelTemplates: labelTemplates,
          identifier: !live
              ? null
              : reminder
              ? SemanticsIds.checkEditorReminder
              : SemanticsIds.checkEditorResult,
          onTap: live ? _openNotices : null,
        );
    final off = l10n.calendarCheckNoticeOff;
    final widths = {
      for (final value in templates)
        if (value != off) value: FormLabelValue.valueWidth(context, value),
    };
    final widest = widths.keys.toList()
      ..sort((a, b) {
        final byWidth = widths[b]!.compareTo(widths[a]!);
        return byWidth != 0 ? byWidth : a.compareTo(b);
      });
    final sized = [off, ...widest.take(CheckMetrics.noticeSizedValues)];
    _noticeRowsOf = drawn;
    return _noticeRows = [
      for (final reminder in [false, true])
        CheckSizedRow(
          dividerIndent: FormMetrics.dividerIndentGlyph,
          candidates: [
            for (final value in sized)
              row(value, reminder: reminder, live: false),
          ],
          child: row(values[reminder ? 1 : 0], reminder: reminder, live: true),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = CheckLabels.fromCatalogue(l10n);
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final draft = _buildDraft();
    final heldBy = _heldBy(labels);
    final startTemplates = _startTemplates(l10n);
    return FormSheetFrame(
      onLeave: _leave,
      isClean: () => !_isDirty,
      onDismiss: () => Navigator.of(context).pop(),
      chrome: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FormSheetHandle(),
          FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.cancel,
            leadingIdentifier: SemanticsIds.checkEditorClose,
            onLeading: _leave,
            title: _isEditing ? l10n.calendarCheckEdit : l10n.calendarCheckNew,
            stackTitleAtLargeText: true,
            scrolled: _hairline.scrolled,
            trailingInset: FormMetrics.headerActionInset,
            trailing: FormHeaderTextButton(
              label: l10n.save,
              identifier: SemanticsIds.checkEditorSave,
              semanticsHint: heldBy,
              onPressed: heldBy == null ? _onSave : null,
            ),
          ),
        ],
      ),
      body: [
        Expanded(
          child: _hairline.watch(
            child: Semantics(
              identifier: SemanticsIds.checkEditorBody,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  RowMetrics.groupInset,
                  FormMetrics.bodyTop,
                  RowMetrics.groupInset,
                  FormMetrics.bodyBottom + clearance,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FormRowGroup(
                        children: [
                          FormTitleRow(
                            leading: const FormGlyph(
                              icon: Icons.drive_file_rename_outline_rounded,
                            ),
                            controller: _nameController,
                            // The name the check takes while it has none.
                            hint: _rules.isEmpty
                                ? l10n.calendarCheckNameHint
                                : labels.derivedName(draft),
                            hintMaxLines: CheckMetrics.nameHintMaxLines,
                            maxLength: CheckMetrics.nameMaxLength,
                            counterFrom: CheckMetrics.nameCounterFrom,
                            counterLabel: l10n.eventTitleCount,
                            textCapitalization: TextCapitalization.sentences,
                            identifier: SemanticsIds.checkEditorName,
                          ),
                        ],
                      ),
                      FormSectionLabel(
                        text: l10n.calendarCheckRules,
                        trailing: l10n.reportOfTotal(
                          '${_rules.length}',
                          '${CheckMetrics.maxRules}',
                        ),
                      ),
                      FormRowGroup(
                        children: [
                          for (var i = 0; i < _rules.length; i++)
                            _buildRule(
                              context,
                              i,
                              labels,
                              groupWidth: constraints.maxWidth,
                            ),
                          FormActionRow(
                            glyph: Icons.add_rounded,
                            label: l10n.calendarCheckAddRule,
                            identifier: SemanticsIds.checkEditorAddRule,
                            onTap: _rules.length < CheckMetrics.maxRules
                                ? () => _openRule(null)
                                : null,
                          ),
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final match in CheckMatch.values)
                                _buildMatch(l10n, match, live: false),
                            ],
                            child: _buildMatch(l10n, _match, live: true),
                          ),
                        ],
                      ),
                      FormSectionLabel(text: l10n.overviewPeriod),
                      FormRowGroup(
                        children: [
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final period in TargetPeriod.values)
                                _buildPeriod(l10n, period, live: false),
                            ],
                            child: _buildPeriod(l10n, _period, live: true),
                          ),
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final value in startTemplates)
                                _buildStart(
                                  l10n,
                                  value,
                                  startTemplates,
                                  live: false,
                                ),
                            ],
                            child: _buildStart(
                              l10n,
                              _startValue(l10n),
                              startTemplates,
                              live: true,
                            ),
                          ),
                        ],
                      ),
                      FormSectionLabel(text: l10n.alertsNotifications),
                      FormRowGroup(
                        trailingGap: false,
                        children: _buildNotices(l10n, labels),
                      ),
                      if (_isEditing) ...[
                        const SizedBox(height: RowMetrics.groupGap),
                        FormRowGroup(
                          trailingGap: false,
                          children: [
                            FormActionRow(
                              glyph: Icons.delete_outline_rounded,
                              label: l10n.calendarCheckDelete,
                              destructive: true,
                              identifier: SemanticsIds.checkEditorDelete,
                              onTap: _delete,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
