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
import 'calendar_check_length_sheet.dart';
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
/// form opened with, and Save is held while there is no rule, a rule has a
/// problem ([checkRuleProblemOf]) or the Period read-back refuses the
/// timeframe.
class CalendarCheckEditorSheet extends StatefulWidget {
  /// The check to edit, or null for a new one. Never a check this build
  /// cannot read: such a check opens its page, where Delete is the one live
  /// action (AC).
  final CalendarCheck? initial;

  /// A check to copy (a check page's Duplicate), never with [initial]: the
  /// form is a new check's, opened filled with what the template says the
  /// check judges — its name, rules, match, period, start and last day — and
  /// nothing it holds as a check of its own: no id, no left-out day, no
  /// notice (a new check arms nothing), the switch on, created on the
  /// sheet's today.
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
  late int _every;
  late bool _once;
  late CheckStart _start;
  DateTime? _startDay;
  DateTime? _endDay;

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

  List<Widget> _periodReadBackCandidates = const [];
  Object? _periodReadBackFor;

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
                every: template.every,
                once: template.once,
                match: template.match,
                rules: template.rules,
                start: template.start,
                startDay: template.startDay,
                endDay: template.endDay,
                createdAt: widget.input.today,
              ));
    _nameController = TextEditingController(text: _base.name);
    _rules = [..._base.rules];
    _match = _base.match;
    _period = _base.period;
    _every = _base.every;
    _once = _base.once;
    _start = _base.start;
    _startDay = _base.startDay;
    _endDay = _base.endDay;
    _result = _base.result;
    _reminder = _base.reminder;
    _leaveCreatedStart();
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
  /// offset under the shape's ceiling, on or off, since a higher one is not
  /// storable. The start's day is stored only where it means something (EU)
  /// — a date start, a custom length, a one-time check — so a check set back
  /// to a calendar repeat without a date writes version 1's bytes again.
  CalendarCheck _buildDraft() {
    final calendar = !_once && _every == 1;
    final startDay = _start == CheckStart.date || _once
        ? _startDay
        : calendar
        ? null
        : _countsFrom(_every, _period);
    final draft = _base.copyWith(
      name: _nameController.text.trim(),
      period: _period,
      every: _every,
      once: _once,
      match: _match,
      rules: List.unmodifiable(_rules),
      start: _start,
      startDay: startDay,
      clearStartDay: startDay == null,
      endDay: _endDay,
      clearEndDay: _endDay == null,
      result: _result,
    );
    return draft.copyWith(reminder: _reminder.reminderWithin(draft.shape));
  }

  /// The day periods of [count] [unit]s are counted from (EU), as Save
  /// stores it and as the length sheet reads it before Done — one answer
  /// for both, so the sheet never shows a period the form then does not
  /// keep: a date start's day; a start "when it was made", which such a
  /// length turns into a date start, that day ([_madeOn]); a first-event
  /// start the stored day while [count] and [unit] are the length it was
  /// stored with — taken back to it, too — else today, the day it is
  /// chosen.
  DateTime _countsFrom(int count, TargetPeriod unit) => switch (_start) {
    CheckStart.date => _startDay ?? widget.input.today,
    CheckStart.created => _madeOn,
    CheckStart.firstEvent =>
      !_base.once && _base.every == count && _base.period == unit
          ? _base.startDay ?? _madeOn
          : widget.input.today,
  };

  /// The day the check was made: a stored one's local day, a new check's
  /// and a copy's today — their `createdAt` is today's UTC midnight, whose
  /// local day is yesterday west of UTC.
  DateTime get _madeOn =>
      _isEditing ? _localDay(_base.createdAt) : widget.input.today;

  static DateTime _localDay(DateTime moment) {
    final local = moment.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// What Counts from held when the form itself turned a start "when it
  /// was made" into a date start; null when it has not, or the user chose
  /// in Counts from since.
  ({DateTime? startDay})? _createdLeft;

  /// A custom length or a one-time check counts from a day, never from when
  /// the check was made, whose local day moves with the reader's time zone
  /// (EU): such a start becomes a date start on the day it was made — today
  /// for a new check. The form remembers it did so ([_restoreCreatedStart]).
  void _leaveCreatedStart() {
    if (_start != CheckStart.created || (!_once && _every == 1)) return;
    _createdLeft = (startDay: _startDay);
    _start = CheckStart.date;
    _startDay = _madeOn;
  }

  /// Back on a calendar repeat, a start the form turned into a date is
  /// "when it was made" again, with what it held: a custom length tried and
  /// taken back leaves the form as it was — clean, and a new check's "This
  /// week" rather than today's date. A choice in Counts from meanwhile
  /// keeps the date ([_selectStart] forgets the conversion).
  void _restoreCreatedStart() {
    final left = _createdLeft;
    if (left == null || _once || _every != 1) return;
    _createdLeft = null;
    _start = CheckStart.created;
    _startDay = left.startDay;
  }

  /// The form's fingerprint: [CalendarCheck] compares by every stored field.
  bool get _isDirty => _buildDraft() != _initialDraft;

  CheckRuleProblem? _problemOf(
    CheckRule rule,
    CheckLabels labels,
    PeriodShape shape,
  ) => checkRuleProblemOf(rule, shape, needsCategory: labels.needsCategory);

  /// What holds Save, in words — no rule yet, or the first rule's problem —
  /// or null while it may save. Save's hint too: a dimmed Save gives a
  /// screen reader's user no reason. A period the read-back refuses holds
  /// Save as well, said there ([_periodReadBack]) and in the hint.
  String? _heldBy(CheckLabels labels, CalendarCheck draft) {
    if (_rules.isEmpty) return labels.l10n.calendarCheckSaveNeedsRule;
    for (final rule in _rules) {
      if (_problemOf(rule, labels, draft.shape) case final problem?) {
        return labels.ruleProblem(problem, draft.shape);
      }
    }
    return null;
  }

  /// The Period read-back for [draft] and whether it holds Save (the look's
  /// G): a last day before a date start or before the period the check was
  /// made in (FH), a one-time timeframe too long.
  ({String text, bool held}) _periodReadBack(
    CheckLabels labels,
    CalendarCheck draft,
  ) => labels.periodReadBack(
    draft,
    today: widget.input.today,
    weekStart: widget.input.weekStart.weekday,
    madeOn: _madeOn,
  );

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
    final labels = CheckLabels.fromCatalogue(l10n);
    if (_heldBy(labels, draft) != null || _periodReadBack(labels, draft).held) {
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
        period: _shape,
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
  /// still holds its place. Both read the sheet's today, as the planner
  /// does: a check that has ended holds no place (EW). The sheet says
  /// "ended" by the same rule ([CheckNotifyingRule.freedOn]): the day after
  /// the last day a result may still arrive.
  Future<void> _openNotices() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final draft = _buildDraft();
    final today = widget.input.today;
    final weekStart = widget.input.weekStart.weekday;
    final place = CheckNotifyingRule.placeOf(
      _base.id,
      CalendarChecks.all,
      today: today,
      weekStart: weekStart,
    );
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
        period: draft.shape,
        weekStart: widget.input.weekStart,
        canRemind: _canRemind,
        held:
            place.full &&
            !CheckNotifyingRule.counts(
              _base,
              today: today,
              weekStart: weekStart,
            ),
        waits: place.waits,
        paused: !_base.enabled,
        ended: CheckNotifyingRule.freedOn(
          draft,
          today: today,
          weekStart: weekStart,
        ),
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

  /// What the form's period is, as the draft judges it.
  PeriodShape get _shape => _buildDraft().shape;

  /// The Repeats menu's ticked item.
  _Repeats get _repeats => _once
      ? _Repeats.once
      : _every > 1
      ? _Repeats.custom
      : _Repeats.values.byName(_period.name);

  /// A period re-judges every rule against its length (a days target can
  /// become refused); the draft clamps the reminder under its ceiling. A
  /// unit is that unit once; Custom… asks for a count; Doesn't repeat
  /// gives the timeframe both its days when it lacks one (§11.3.7), and a
  /// repeat chosen again keeps them.
  void _selectRepeats(_Repeats choice) {
    switch (choice) {
      case _Repeats.custom:
        _pickEvery();
      case _Repeats.once:
        setState(() {
          _once = true;
          _every = 1;
          if (_start == CheckStart.created) {
            _createdLeft = (startDay: _startDay);
          }
          if (_start != CheckStart.date || _startDay == null) {
            _start = CheckStart.date;
            _startDay = widget.input.today;
          }
          _endDay ??= CalendarCheckLengthSheet.lastDayOf(
            _startDay!,
            CheckMetrics.durationSeedMonths,
            TargetPeriod.month,
          );
        });
      case _:
        _setLength(TargetPeriod.values.byName(choice.name), 1);
    }
  }

  /// A repeat of [count] [unit]s; a count of one is the unit's own row.
  void _setLength(TargetPeriod unit, int count) => setState(() {
    _period = unit;
    _every = count;
    _once = false;
    _restoreCreatedStart();
    _leaveCreatedStart();
  });

  /// The length sheet in its Every form, on the count the check has or the
  /// seed of the unit on show, reading each length's period from the day
  /// Save would count it from ([_countsFrom]); a cancel changes nothing.
  Future<void> _pickEvery() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final (int, TargetPeriod)? picked;
    try {
      picked = await CalendarCheckLengthSheet.show(
        context,
        form: CheckLengthForm.every,
        count: _every > 1 ? _every : CheckMetrics.everySeed,
        unit: _period,
        fromOf: _countsFrom,
        fromIsFirstDay: _start != CheckStart.firstEvent,
        today: widget.input.today,
        weekStart: widget.input.weekStart.weekday,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted || picked == null) return;
    final (count, unit) = picked;
    _setLength(unit, count);
  }

  /// The day a duration is counted from (EX): a date start's or a one-time
  /// timeframe's first day; for a start "when it was made", that day; for
  /// the first event, today.
  DateTime get _durationBase => _start == CheckStart.date || _once
      ? _startDay ?? widget.input.today
      : _start == CheckStart.created
      ? _madeOn
      : widget.input.today;

  /// No end, a day from the picker, or the day a duration fills; a cancel
  /// changes nothing.
  Future<void> _selectUntil(_Until choice) async {
    switch (choice) {
      case _Until.none:
        setState(() => _endDay = null);
      case _Until.date:
        await _pickEndDay();
      case _Until.duration:
        await _pickDuration();
    }
  }

  Future<void> _pickEndDay() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final today = widget.input.today;
    final first =
        (_start == CheckStart.date || _once ? _startDay : null) ??
        DateTime.utc(
          today.year - CheckMetrics.historyYears,
          today.month,
          today.day,
        );
    final last = CalendarCheckLengthSheet.untilBound(today);
    final shown = _endDay ?? (today.isBefore(first) ? first : today);
    final DateTime? picked;
    try {
      picked = await CalendarDatePickerSheet.pickSingle(
        context,
        initialDate: shown.isBefore(first)
            ? first
            : shown.isAfter(last)
            ? last
            : shown,
        firstDate: first,
        lastDate: last,
        appearance: widget.appearance,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted || picked == null) return;
    setState(() => _endDay = picked);
  }

  /// The length sheet in its Lasts form, on what the two days make when
  /// they make a whole count of a unit, else the seed's months; its answer
  /// fills the last day (EX).
  Future<void> _pickDuration() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final base = _durationBase;
    final (count, unit) = _durationOf(base, _endDay);
    final (int, TargetPeriod)? picked;
    try {
      picked = await CalendarCheckLengthSheet.show(
        context,
        form: CheckLengthForm.lasts,
        count: count,
        unit: unit,
        from: base,
        today: widget.input.today,
        weekStart: widget.input.weekStart.weekday,
        once: _once,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted || picked == null) return;
    final (pickedCount, pickedUnit) = picked;
    setState(
      () => _endDay = CalendarCheckLengthSheet.lastDayOf(
        base,
        pickedCount,
        pickedUnit,
      ),
    );
  }

  /// The largest unit a whole count of which runs from [base] through
  /// [endDay], within its ceiling; the seed's months when none does.
  static (int, TargetPeriod) _durationOf(DateTime base, DateTime? endDay) {
    if (endDay != null && !endDay.isBefore(base)) {
      for (final unit in TargetPeriod.values.reversed) {
        for (var count = 1; count <= CheckMetrics.everyMaxOf(unit); count++) {
          final last = CalendarCheckLengthSheet.lastDayOf(base, count, unit);
          if (last == endDay) return (count, unit);
          if (last.isAfter(endDay)) break;
        }
      }
    }
    return (CheckMetrics.durationSeedMonths, TargetPeriod.month);
  }

  /// "A date…" opens the picker at once; a cancel keeps the start and the
  /// day the check had. Leaving a date drops its day. Under a custom length
  /// or a one-time check the middle item is a date start on today ("Now",
  /// "Today"), and a first-event start keeps the day the periods count
  /// from ([_countsFrom]). A choice made here is the user's: a start the
  /// form converted no longer comes back ([_restoreCreatedStart]).
  Future<void> _selectStart(CheckStart start) async {
    if (start == CheckStart.created && (_once || _every > 1)) {
      setState(() {
        _createdLeft = null;
        _start = CheckStart.date;
        _startDay = widget.input.today;
      });
      return;
    }
    if (start != CheckStart.date) {
      setState(() {
        _createdLeft = null;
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
      _createdLeft = null;
      _start = CheckStart.date;
      _startDay = picked;
    });
  }

  // --- Words ----------------------------------------------------------------

  /// The Repeats menu's item words: the four units' phrases, then Custom…
  /// and Doesn't repeat.
  static String _repeatsItem(CheckLabels labels, _Repeats choice) =>
      switch (choice) {
        _Repeats.custom => labels.l10n.calendarCheckRepeatCustom,
        _Repeats.once => labels.l10n.calendarCheckRepeatOnce,
        _ => labels.repeatEvery(1, TargetPeriod.values.byName(choice.name)),
      };

  static String _untilItem(AppLocalizations l10n, _Until choice) =>
      switch (choice) {
        _Until.none => l10n.calendarCheckUntilNone,
        _Until.date => l10n.calendarCheckStartDate,
        _Until.duration => l10n.calendarCheckUntilDuration,
      };

  static String _matchWord(AppLocalizations l10n, CheckMatch match) =>
      switch (match) {
        CheckMatch.all => l10n.calendarCheckMatchAll,
        CheckMatch.any => l10n.calendarCheckMatchAny,
      };

  /// A new check is not made yet, so its own start is the period it would
  /// be made in; a stored one's is the day it was made (AG). A custom length
  /// or a one-time check reads the date start on today it stores, "Now" or
  /// "Today".
  String _createdWord(CheckLabels labels, PeriodShape shape) =>
      _isEditing && shape.isCalendar
      ? labels.l10n.calendarCheckStartCreated
      : labels.startCreatedWord(shape);

  String _startItem(CheckLabels labels, CheckStart start, PeriodShape shape) =>
      switch (start) {
        CheckStart.firstEvent => labels.l10n.calendarCheckStartFirstEvent,
        CheckStart.created => _createdWord(labels, shape),
        CheckStart.date => labels.l10n.calendarCheckStartDate,
      };

  String _startValue(CheckLabels labels, PeriodShape shape) {
    final day = _startDay;
    if (_start == CheckStart.date && day != null) {
      return DateFormat.yMMMd(labels.l10n.localeName).format(day);
    }
    return _startItem(labels, _start, shape);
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
    final shape = _shape;
    final sentence = labels.sentenceWithPeriodSpoken(rule, shape);
    if (problem == null || problem == CheckRuleProblem.needsCategory) {
      return sentence;
    }
    return '$sentence. ${labels.ruleProblem(problem, shape)}';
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
  /// each period — a days target another period refuses, a custom length's
  /// at the most days that still refuse it — or once its custom pattern is
  /// spent this session (AW), which only a rule that counts the number
  /// reads. Every other problem is fixed by the rule itself, and an
  /// all-gone rule keeps its caption.
  Set<String> _captionTemplates(CheckRule rule, CheckLabels labels) => {
    labels.ruleCaption(rule),
    for (final period in [...TargetPeriod.values, ?_refusing(rule)])
      if (checkRuleProblemOf(rule, period, needsCategory: (_) => false)
          case final problem?)
        labels.ruleProblem(problem, period),
    if (rule.measure == CheckMeasure.number &&
        rule.number?.mode == CheckNumberMode.pattern)
      labels.ruleProblem(CheckRuleProblem.patternRanOut, _shape),
  };

  /// The longest custom length a days [rule] is too many for, whose refusal
  /// names the most days; null for another rule, or one every length holds.
  static PeriodShape? _refusing(CheckRule rule) {
    if (rule.measure != CheckMeasure.days) return null;
    final most = math.min(rule.target.ceil() - 1, CheckMetrics.everyMaxDays);
    return most > 1 ? CheckShape(unit: TargetPeriod.day, every: most) : null;
  }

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
    final shape = _shape;
    final problem = _problemOf(rule, labels, shape);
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
          : labels.ruleProblem(problem, shape),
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

  /// Every value the Repeats row can show (the look's §2): the four units'
  /// phrases, each unit at its ceiling, "Doesn't repeat" and the value on
  /// show.
  List<String> _repeatsTemplates(CheckLabels labels, String value) => [
    ...labels.repeatsTemplates(),
    value,
  ];

  Widget _buildRepeats(
    CheckLabels labels,
    String value,
    List<String> templates, {
    required bool live,
  }) => FormMenuRow<_Repeats>(
    glyph: Icons.repeat_rounded,
    label: labels.l10n.calendarCheckRepeats,
    value: value,
    valueTemplates: templates,
    selected: _repeats,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorPeriod : null,
    items: [
      for (final item in _Repeats.values)
        FormMenuItem(
          value: item,
          label: _repeatsItem(labels, item),
          identifier: SemanticsIds.checkEditorPeriodItem(item.name),
          dividerBefore: item == _Repeats.custom,
        ),
    ],
    onSelected: live ? _selectRepeats : null,
  );

  /// Every value the Counts from row can show: the three items' words — a
  /// new check's "This week" in each period, a custom length's "Now", a
  /// one-time check's "Today" — and the widest date.
  List<String> _startTemplates(CheckLabels labels) => [
    labels.l10n.calendarCheckStartFirstEvent,
    if (_isEditing)
      labels.l10n.calendarCheckStartCreated
    else
      for (final period in TargetPeriod.values) _createdWord(labels, period),
    labels.startCreatedWord(_customSample),
    labels.startCreatedWord(_onceSample),
    labels.l10n.calendarCheckStartDate,
    _widestDate(labels.l10n),
  ];

  /// A custom length and a one-time timeframe, for the words they take.
  static const PeriodShape _customSample = CheckShape(
    unit: TargetPeriod.day,
    every: CheckMetrics.everySeed,
  );
  static const PeriodShape _onceSample = CheckShape(
    unit: TargetPeriod.day,
    onceDays: 1,
  );

  /// The first event is no start for a one-time timeframe, which runs
  /// between two days (EV): dimmed in place, never dropped.
  Widget _buildStart(
    CheckLabels labels,
    PeriodShape shape,
    String value,
    List<String> templates, {
    required bool live,
  }) => FormMenuRow<CheckStart>(
    glyph: Icons.start_rounded,
    label: labels.l10n.calendarCheckCountsFrom,
    value: value,
    valueTemplates: templates,
    selected: _start,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorStart : null,
    items: [
      for (final item in CheckStart.values)
        FormMenuItem(
          value: item,
          label: _startItem(labels, item, shape),
          identifier: SemanticsIds.checkEditorStartItem(item.name),
          enabled: !(shape.isOnce && item == CheckStart.firstEvent),
        ),
    ],
    onSelected: live ? _selectStart : null,
  );

  /// Every value the Until row can show: "No end", the locale's widest short
  /// date and the value on show — never "A duration…", which fills a day.
  List<String> _untilTemplates(CheckLabels labels, String value) => [
    ...labels.untilTemplates(widget.input.today),
    value,
  ];

  /// A one-time timeframe has a last day by definition (EV): its No end is
  /// dimmed in place. A date ticks A date… however it was filled (the look's
  /// Q).
  Widget _buildUntil(
    CheckLabels labels,
    PeriodShape shape,
    String value,
    List<String> templates, {
    required bool live,
  }) => FormMenuRow<_Until>(
    glyph: Icons.keyboard_tab_rounded,
    label: labels.l10n.calendarCheckUntil,
    value: value,
    valueTemplates: templates,
    selected: _endDay == null ? _Until.none : _Until.date,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkEditorUntil : null,
    items: [
      for (final item in _Until.values)
        FormMenuItem(
          value: item,
          label: _untilItem(labels.l10n, item),
          identifier: SemanticsIds.checkEditorUntilItem(item.name),
          enabled: !(shape.isOnce && item == _Until.none),
        ),
    ],
    onSelected: live ? _selectUntil : null,
  );

  /// Every read-back the Period group can show in this open, whatever
  /// Repeats is set to (the look's F), built again only when the locale or
  /// the day moves.
  List<Widget> _periodReadBackCandidatesFor(CheckLabels labels) {
    final key = (labels.l10n.localeName, widget.input.today);
    if (key != _periodReadBackFor) {
      _periodReadBackFor = key;
      _periodReadBackCandidates = [
        for (final text in labels.periodReadBackTemplates(widget.input.today))
          _buildPeriodReadBack(text, error: false),
      ];
    }
    return _periodReadBackCandidates;
  }

  static Widget _buildPeriodReadBack(String text, {required bool error}) =>
      FormCaption(
        text: text,
        error: error,
        padding: FormMetrics.groupCaptionPadding,
        maxLines: CheckMetrics.periodReadBackMaxLines,
      );

  /// The Result or the Reminder row's value (§5.4) under [period], the
  /// reminder's offset read under that period's ceiling as the draft clamps
  /// it.
  String _noticeValue(
    CheckLabels labels,
    PeriodShape period, {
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
    final shape = _shape;
    // A custom length or a one-time timeframe words its notices as a month
    // and a year do, up to the year's ceiling: the units cover them.
    final templates = {
      labels.l10n.calendarCheckNoticeOff,
      _noticeValue(labels, shape, reminder: false),
      _noticeValue(labels, shape, reminder: true),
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
    final shape = _shape;
    final values = [
      for (final reminder in [false, true])
        _noticeValue(labels, shape, reminder: reminder),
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
    final shape = draft.shape;
    final heldBy = _heldBy(labels, draft);
    final readBack = _periodReadBack(labels, draft);
    final repeatsValue = labels.repeatsValue(shape);
    final repeatsTemplates = _repeatsTemplates(labels, repeatsValue);
    final startTemplates = _startTemplates(labels);
    final untilValue = labels.untilValue(_endDay);
    final untilTemplates = _untilTemplates(labels, untilValue);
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
              // A period the read-back refuses says why there, as a live
              // region, and on Save too: a screen reader that reaches a
              // dimmed Save after the region spoke would hear no reason.
              semanticsHint: heldBy ?? (readBack.held ? readBack.text : null),
              onPressed: heldBy == null && !readBack.held ? _onSave : null,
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
                        trailingGap: false,
                        children: [
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final value in repeatsTemplates)
                                _buildRepeats(
                                  labels,
                                  value,
                                  repeatsTemplates,
                                  live: false,
                                ),
                            ],
                            child: _buildRepeats(
                              labels,
                              repeatsValue,
                              repeatsTemplates,
                              live: true,
                            ),
                          ),
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final value in startTemplates)
                                _buildStart(
                                  labels,
                                  shape,
                                  value,
                                  startTemplates,
                                  live: false,
                                ),
                            ],
                            child: _buildStart(
                              labels,
                              shape,
                              _startValue(labels, shape),
                              startTemplates,
                              live: true,
                            ),
                          ),
                          CheckSizedRow(
                            dividerIndent: FormMetrics.dividerIndentGlyph,
                            candidates: [
                              for (final value in untilTemplates)
                                _buildUntil(
                                  labels,
                                  shape,
                                  value,
                                  untilTemplates,
                                  live: false,
                                ),
                            ],
                            child: _buildUntil(
                              labels,
                              shape,
                              untilValue,
                              untilTemplates,
                              live: true,
                            ),
                          ),
                        ],
                      ),
                      FormCaptionSlot(
                        candidates: _periodReadBackCandidatesFor(labels),
                        child: Semantics(
                          liveRegion: true,
                          identifier: SemanticsIds.checkEditorReadBack,
                          child: _buildPeriodReadBack(
                            readBack.text,
                            error: readBack.held,
                          ),
                        ),
                      ),
                      const SizedBox(height: RowMetrics.groupGap),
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

/// The Repeats menu's items, by the names their ids take: the four units,
/// then a custom length and a one-time timeframe.
enum _Repeats { day, week, month, year, custom, once }

/// The Until menu's items, by the names their ids take.
enum _Until { none, date, duration }
