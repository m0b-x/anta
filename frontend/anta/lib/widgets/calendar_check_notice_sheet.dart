import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import '../services/event_time_formatter.dart';
import '../utils/calendar_check_labels.dart';
import 'calendar_check_sheet_parts.dart';
import 'form_rows.dart';
import 'time_pad_sheet.dart';

/// A check's two notices (`sheets.md` §5): the result, when the period
/// ends, and the reminder, so many days before it while something is still
/// to do — each headed by its switch, what will be sent read back under
/// them.
///
/// A sub-sheet's draft: Done returns both notices, ✕, the barrier and back
/// return null. One height in every state: the rows a switch turns off are
/// dimmed in place, the When row is sized over its answers and the
/// read-back over every sentence it can say.
class CalendarCheckNoticeSheet extends StatefulWidget {
  final CheckNotice result;

  /// As the editor's draft clamps it under [period]'s ceiling.
  final CheckNotice reminder;

  /// Whether each notice was ever set, judged by the editor on what it
  /// remembers before any clamp: a reminder stored off at 3 days before
  /// 09:00 comes in under Day as `const CheckNotice()`, which is not one
  /// never set. Only a notice never set shows and takes its seed (§5.1, EG).
  final bool resultSet;
  final bool reminderSet;

  /// The check's period as the editor's draft has it: a custom length or a
  /// one-time timeframe sets the reminder's ceiling and the seed by its own
  /// shortest length (FF) and reads its When items as a month's (§11.3.6).
  final PeriodShape period;
  final CalendarWeekStart weekStart;

  /// Some rule is "at least": with none there is nothing still to do, so a
  /// reminder arms nothing (§5.3) and its switch cannot be turned on — one
  /// that is on can still be turned off.
  final bool canRemind;

  /// Ten other checks count and this one came into the editor without a
  /// place (`CheckNotifyingRule.counts`, EC): a switch that is off is
  /// disabled and the read-back says why (DX); one that is on can still be
  /// turned off.
  final bool held;

  /// Ten others that notify stand before this check: with a notice on, the
  /// read-back says it waits for a place (DX).
  final bool waits;

  /// The check is paused: the read-back says nothing is sent, in place of
  /// every other sentence (ED), while the rows still show what is set.
  final bool paused;

  /// The draft's last day has passed: the read-back says only that nothing
  /// is sent because the check has ended, before even [paused] (§11.3.6,
  /// ED's twin), while the rows still show what is set and a switch that is
  /// on can still be turned off.
  final bool ended;

  const CalendarCheckNoticeSheet({
    super.key,
    required this.result,
    required this.reminder,
    required this.resultSet,
    required this.reminderSet,
    required this.period,
    required this.weekStart,
    required this.canRemind,
    required this.held,
    required this.waits,
    this.paused = false,
    this.ended = false,
  });

  static Future<(CheckNotice result, CheckNotice reminder)?> show(
    BuildContext context, {
    required CheckNotice result,
    required CheckNotice reminder,
    required bool resultSet,
    required bool reminderSet,
    required PeriodShape period,
    required CalendarWeekStart weekStart,
    required bool canRemind,
    required bool held,
    required bool waits,
    bool paused = false,
    bool ended = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<(CheckNotice, CheckNotice)>(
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
      // It opens the time pad over itself.
      builder: (context) => FormSheetSemanticsRefresh(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                MediaQuery.sizeOf(context).height *
                FormMetrics.sheetHeightFactor,
          ),
          child: CalendarCheckNoticeSheet(
            result: result,
            reminder: reminder,
            resultSet: resultSet,
            reminderSet: reminderSet,
            period: period,
            weekStart: weekStart,
            canRemind: canRemind,
            held: held,
            waits: waits,
            paused: paused,
            ended: ended,
          ),
        ),
      ),
    );
  }

  @override
  State<CalendarCheckNoticeSheet> createState() =>
      _CalendarCheckNoticeSheetState();
}

class _CalendarCheckNoticeSheetState extends State<CalendarCheckNoticeSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  late CheckNotice _result = widget.result;
  late CheckNotice _reminder = widget.reminder;

  /// Held while the time pad is up, so a second tap during its opening
  /// animation cannot stack a second one.
  bool _padOpen = false;

  List<Widget> _readBackCandidates = const [];
  Object? _readBackFor;

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  int get _maxOffset => CheckNotice.maxReminderOffset(widget.period);

  int get _offset => math.min(_reminder.offset, _maxOffset);

  /// Whether the user changed each notice in this opening — its switch, its
  /// time, its days (EQ). One switched on, set to 09:00 and switched off is
  /// `const CheckNotice()` again, and without this it would be taken for one
  /// never set: its time would jump to the seed's under the off switch.
  bool _resultTouched = false;
  bool _reminderTouched = false;

  /// A notice the editor says was never set, untouched here: switched on
  /// once it is the seed, and set from then on.
  bool get _resultNeverSet =>
      !widget.resultSet && !_resultTouched && _result == const CheckNotice();

  bool get _reminderNeverSet =>
      !widget.reminderSet &&
      !_reminderTouched &&
      _reminder == const CheckNotice();

  void _setResult(CheckNotice notice) => setState(() {
    _result = notice;
    _resultTouched = true;
  });

  void _setReminder(CheckNotice notice) => setState(() {
    _reminder = notice;
    _reminderTouched = true;
  });

  /// A notice never set is seeded the first time it is switched on (§5.1);
  /// one that was set keeps its day and time.
  void _switchResult(bool on) => _setResult(
    on && _resultNeverSet ? CheckNotice.resultSeed : _result.copyWith(on: on),
  );

  void _switchReminder(bool on) => _setReminder(
    on && _reminderNeverSet
        ? CheckNotice.reminderSeed(widget.period)
        : _reminder.copyWith(on: on),
  );

  Future<void> _pickTime({required bool result}) async {
    if (_padOpen) return;
    _padOpen = true;
    final l10n = AppLocalizations.of(context)!;
    try {
      final picked = await TimePadSheet.pick(
        context,
        initialMinute: result ? _result.minute : _reminder.minute,
        title: result ? l10n.calendarCheckResult : l10n.calendarCheckReminder,
      );
      if (picked == null || !mounted) return;
      if (result) {
        _setResult(_result.copyWith(minute: picked));
      } else {
        _setReminder(_reminder.copyWith(minute: picked));
      }
    } finally {
      _padOpen = false;
    }
  }

  /// Every read-back at its widest, built again only when the locale or the
  /// clock's format moves.
  List<Widget> _readBackCandidatesFor(CheckLabels labels, String widestTime) {
    final key = (labels.l10n.localeName, widestTime);
    if (key != _readBackFor) {
      _readBackFor = key;
      _readBackCandidates = [
        for (final text in labels.noticeReadBackTemplates(time: widestTime))
          _buildReadBack(text),
      ];
    }
    return _readBackCandidates;
  }

  static Widget _buildReadBack(String text) =>
      FormCaption(text: text, padding: FormMetrics.groupCaptionPadding);

  Widget _buildWhen(CheckLabels labels, int offset, {required bool live}) {
    final l10n = labels.l10n;
    final answers = [0, CheckNotice.maxResultOffset];
    return FormMenuRow<int>(
      glyph: Icons.event_outlined,
      label: l10n.calendarCheckNoticeWhen,
      value: labels.resultWhen(offset, widget.period),
      valueTemplates: [
        for (final each in answers) labels.resultWhen(each, widget.period),
      ],
      selected: offset,
      menuWidth: FormMetrics.menuWidth,
      identifier: live ? SemanticsIds.checkNoticeResultWhen : null,
      items: [
        for (final each in answers)
          FormMenuItem(
            value: each,
            label: labels.resultWhen(each, widget.period),
            identifier: SemanticsIds.checkNoticeResultWhenItem(each),
          ),
      ],
      onSelected: live && _result.on
          ? (offset) => _setResult(_result.copyWith(offset: offset))
          : null,
    );
  }

  Widget _buildTime(
    AppLocalizations l10n,
    int minute,
    String widestTime, {
    required bool enabled,
    required bool result,
  }) => FormPickerRow(
    glyph: Icons.schedule_outlined,
    label: l10n.eventTime,
    value: EventTimeFormatter.formatMinute(minute, context),
    valueTemplates: [
      EventTimeFormatter.formatMinute(minute, context),
      widestTime,
    ],
    enabled: enabled,
    identifier: result
        ? SemanticsIds.checkNoticeResultTime
        : SemanticsIds.checkNoticeReminderTime,
    onTap: () => _pickTime(result: result),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = CheckLabels.fromCatalogue(l10n);
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final widestTime = EventTimeFormatter.formatMinute(
      CheckNotice.lastMinute,
      context,
    );
    final live = !widget.held;
    // Held and a missing "at least" rule refuse only turning a switch on:
    // one that is on can always be turned off (S1).
    final resultLive = _result.on || live;
    final reminderLive = _reminder.on || (live && widget.canRemind);
    final tenFull = l10n.calendarCheckReadTenFull(CheckMetrics.maxNotifying);
    final reminding = _reminder.on && widget.canRemind;
    final offset = _offset;
    // A notice never set shows the values its switch-on gives (EG), so
    // nothing changes under the switch; Done still hands it back untouched.
    final shownResult = _resultNeverSet ? CheckNotice.resultSeed : _result;
    final shownReminder = _reminderNeverSet
        ? CheckNotice.reminderSeed(widget.period)
        : _reminder;
    final shownOffset = math.min(shownReminder.offset, _maxOffset);
    final readBack = labels.noticeReadBack(
      result: _result,
      reminder: _reminder.copyWith(offset: offset),
      period: widget.period,
      weekStart: widget.weekStart.weekday,
      canRemind: widget.canRemind,
      paused: widget.paused,
      ended: widget.ended,
      held: widget.held,
      waits: widget.waits,
      resultTime: EventTimeFormatter.formatMinute(_result.minute, context),
      reminderTime: EventTimeFormatter.formatMinute(_reminder.minute, context),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.checkNoticeClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.alertsNotifications,
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.checkNoticeDone,
            onPressed: () => Navigator.of(
              context,
            ).pop((_result, _reminder.copyWith(offset: offset))),
          ),
        ),
        Flexible(
          child: _hairline.watch(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                RowMetrics.groupInset,
                FormMetrics.bodyTop,
                RowMetrics.groupInset,
                FormMetrics.bodyBottom + clearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FormRowGroup(
                    children: [
                      FormSwitchRow(
                        glyph: Icons.fact_check_outlined,
                        label: l10n.calendarCheckResult,
                        subtitle: l10n.calendarCheckResultSub,
                        subtitleTemplates: [l10n.calendarCheckResultSub],
                        value: _result.on,
                        identifier: SemanticsIds.checkNoticeResult,
                        onChanged: resultLive ? _switchResult : null,
                        semanticsHint: resultLive ? null : tenFull,
                      ),
                      CheckSizedRow(
                        dividerIndent: FormMetrics.dividerIndentGlyph,
                        candidates: [
                          for (final each in [0, CheckNotice.maxResultOffset])
                            _buildWhen(labels, each, live: false),
                        ],
                        child: _buildWhen(
                          labels,
                          math.min(
                            shownResult.offset,
                            CheckNotice.maxResultOffset,
                          ),
                          live: true,
                        ),
                      ),
                      _buildTime(
                        l10n,
                        shownResult.minute,
                        widestTime,
                        enabled: _result.on,
                        result: true,
                      ),
                    ],
                  ),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormSwitchRow(
                        glyph: Icons.notifications_outlined,
                        label: l10n.calendarCheckReminder,
                        subtitle: widget.canRemind
                            ? l10n.calendarCheckReminderSub
                            : l10n.calendarCheckReminderNeedsAtLeast,
                        subtitleTemplates: [
                          l10n.calendarCheckReminderSub,
                          l10n.calendarCheckReminderNeedsAtLeast,
                        ],
                        value: _reminder.on,
                        identifier: SemanticsIds.checkNoticeReminder,
                        onChanged: reminderLive ? _switchReminder : null,
                        // A missing "at least" rule is said by the subtitle
                        // on this node already; a hint would say it twice.
                        semanticsHint: reminderLive || live ? null : tenFull,
                      ),
                      FormStepperRow(
                        label: l10n.calendarCheckReminderDaysBefore,
                        // §9.2: the stepper drops under its label once the
                        // label would break beside it ("Tage / vorher" at
                        // German 2.0). The row stacks when the label's widest
                        // unbreakable run does not fit, so the label is that
                        // run here, bound whole — decided by the label, never
                        // by the value.
                        widestLabel: l10n.calendarCheckReminderDaysBefore
                            .replaceAll(' ', '\u00a0'),
                        value: '$shownOffset',
                        valueInLabelNode: true,
                        widestValue: '${CheckMetrics.reminderMaxOffset}',
                        enabled: reminding,
                        onDecrement: reminding && offset > 0
                            ? () => _setReminder(
                                _reminder.copyWith(offset: offset - 1),
                              )
                            : null,
                        onIncrement: reminding && offset < _maxOffset
                            ? () => _setReminder(
                                _reminder.copyWith(offset: offset + 1),
                              )
                            : null,
                        // Fewer days before is later, more is earlier: the
                        // tooltips name what a tap does to the reminder.
                        decrementTooltip: l10n.calendarCheckReminderLater,
                        incrementTooltip: l10n.calendarCheckReminderEarlier,
                        decrementIdentifier:
                            SemanticsIds.checkNoticeReminderLater,
                        incrementIdentifier:
                            SemanticsIds.checkNoticeReminderEarlier,
                      ),
                      _buildTime(
                        l10n,
                        shownReminder.minute,
                        widestTime,
                        enabled: reminding,
                        result: false,
                      ),
                    ],
                  ),
                  FormCaptionSlot(
                    candidates: _readBackCandidatesFor(labels, widestTime),
                    child: Semantics(
                      liveRegion: true,
                      identifier: SemanticsIds.checkNoticeReadBack,
                      child: _buildReadBack(readBack),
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
}
