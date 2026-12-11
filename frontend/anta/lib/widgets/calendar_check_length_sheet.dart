import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import 'calendar_check_sheet_parts.dart';
import 'form_rows.dart';

/// What [CalendarCheckLengthSheet] asks for: how long a repeat's period is,
/// or how long a timeframe lasts until its last day (EX).
enum CheckLengthForm { every, lasts }

/// A count of days, weeks, months or years (record §11.3.7, the look's §3):
/// a custom period's length in its Every form, a duration that fills a last
/// day in its Lasts form. A sub-sheet that hands back `(count, unit)`, or
/// null on a cancel, and reads nothing but what it is handed — no store, no
/// bloc.
///
/// The number is typed or stepped, never autofocused (the look's E): the
/// seed is usually right, and −/+ reach the common few. A number past the
/// unit's ceiling stays as typed and holds Done with the reason (D). One
/// height in every state: the Unit row is sized over its four words and the
/// read-back over every sentence and reason its form can say.
class CalendarCheckLengthSheet extends StatefulWidget {
  final CheckLengthForm form;

  /// The number the sheet opens on.
  final int count;

  /// The unit the sheet opens on.
  final TargetPeriod unit;

  /// In the Every form the day the periods are counted from (EU), in the
  /// Lasts form the day the duration runs from (EX); date-only UTC, null
  /// for [today].
  final DateTime? from;

  /// The Every form's day periods of a count and a unit would be counted
  /// from, asked again as either changes; over [from]. The editor answers
  /// it with what its Save would store — a first-event check keeps its
  /// stored day only on the length it was stored with — so the period read
  /// here is the one the form then reads back.
  final DateTime Function(int count, TargetPeriod unit)? fromOf;

  /// Whether the Every form's day is also the check's first day — a date
  /// start, or one "when it was made", which a custom length turns into a
  /// date — so a period ahead of [today] is read back as the first. A
  /// first-event start's day is only what periods are counted from, both
  /// ways (EU), and the period holding [today] is read back, as the form's
  /// own read-back does after Done.
  final bool fromIsFirstDay;

  /// Date-only UTC: what "This period" is told from "The first period" by,
  /// and the Until row's bound ([untilBound]).
  final DateTime today;

  /// `DateTime.monday..sunday`: where a week's period starts.
  final int weekStart;

  /// Whether the Lasts form fills a one-time timeframe, which is held past
  /// `CheckMetrics.onceMaxDays` too; any last day is held past [untilBound]
  /// (FW), a one-time timeframe's from a start ahead included.
  final bool once;

  const CalendarCheckLengthSheet({
    super.key,
    required this.form,
    required this.count,
    required this.unit,
    this.from,
    this.fromOf,
    this.fromIsFirstDay = true,
    required this.today,
    required this.weekStart,
    this.once = false,
  });

  static Future<(int, TargetPeriod)?> show(
    BuildContext context, {
    required CheckLengthForm form,
    required int count,
    required TargetPeriod unit,
    DateTime? from,
    DateTime Function(int count, TargetPeriod unit)? fromOf,
    bool fromIsFirstDay = true,
    required DateTime today,
    required int weekStart,
    bool once = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<(int, TargetPeriod)>(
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
      // It opens only a sized menu over itself (the look's P).
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor,
        ),
        child: CalendarCheckLengthSheet(
          form: form,
          count: count,
          unit: unit,
          from: from,
          fromOf: fromOf,
          fromIsFirstDay: fromIsFirstDay,
          today: today,
          weekStart: weekStart,
          once: once,
        ),
      ),
    );
  }

  /// The last day of [count] [unit]s from [base] (EX): "today for 3 months"
  /// from Dec 11 ends Mar 10 — the day before the same day of the month,
  /// [count] months or years on. Where that month has no such day, its
  /// last day: Jan 29, 30 and 31 and one month all end Feb 28 (Feb 29 in a
  /// leap year for the 30th and 31st), Nov 30 and three months ends Feb 28.
  /// A month counted from the 31st should not stop a day short of the
  /// month it ends in, as clamping to Feb 28 and stepping back would. Days
  /// and weeks are that many days on, less one. On calendar constructors
  /// over date-only UTC days, never a `Duration` added to a midnight.
  static DateTime lastDayOf(DateTime base, int count, TargetPeriod unit) {
    final months = switch (unit) {
      TargetPeriod.day || TargetPeriod.week => null,
      TargetPeriod.month => count,
      TargetPeriod.year => count * DateTime.monthsPerYear,
    };
    if (months == null) {
      final days = unit == TargetPeriod.week
          ? count * DateTime.daysPerWeek
          : count;
      return DateTime.utc(base.year, base.month, base.day + days - 1);
    }
    final month = DateTime.utc(base.year, base.month + months);
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    return base.day > length
        ? DateTime.utc(month.year, month.month, length)
        : DateTime.utc(month.year, month.month, base.day - 1);
  }

  /// The latest last day a check may have: today and
  /// `CheckMetrics.untilMaxYears` years, the Until date picker's bound.
  static DateTime untilBound(DateTime today) =>
      _addMonths(today, CheckMetrics.untilMaxYears * DateTime.monthsPerYear);

  static DateTime _addMonths(DateTime day, int months) {
    final month = DateTime.utc(day.year, day.month + months);
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    return DateTime.utc(month.year, month.month, math.min(day.day, length));
  }

  @override
  State<CalendarCheckLengthSheet> createState() =>
      _CalendarCheckLengthSheetState();
}

class _CalendarCheckLengthSheetState extends State<CalendarCheckLengthSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();
  late final TextEditingController _count = TextEditingController(
    text: '${widget.count}',
  );
  final FocusNode _focus = FocusNode();
  final GlobalKey _readBackKey = GlobalKey();

  late TargetPeriod _unit = widget.unit;

  /// The field's text as last built: a caret moved or a selection made
  /// changes the controller and not the sheet.
  late String _text;

  List<Widget> _readBackCandidates = const [];
  Object? _readBackFor;

  bool get _lasts => widget.form == CheckLengthForm.lasts;

  DateTime get _from => widget.from ?? widget.today;

  /// The day [count] [unit]s are counted from in the Every form.
  DateTime _everyFrom(int count) => widget.fromOf?.call(count, _unit) ?? _from;

  /// The number typed, or null while the field holds none.
  int? get _value => int.tryParse(_count.text);

  int get _ceiling => CheckMetrics.everyMaxOf(_unit);

  @override
  void initState() {
    super.initState();
    _text = _count.text;
    _count.addListener(_onChanged);
    _focus.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reveal.insetChanged(
      context,
      _focus.hasFocus ? _readBackKey : null,
      keep: _focus.hasFocus ? _focus.context : null,
    );
  }

  @override
  void dispose() {
    _count.removeListener(_onChanged);
    _focus.removeListener(_onFocus);
    _count.dispose();
    _focus.dispose();
    _reveal.dispose();
    _hairline.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_count.text == _text) return;
    setState(() => _text = _count.text);
  }

  /// The field reveals the read-back, not itself: the sentence under the
  /// number says whether it is taken (BY) — as far as the field stays on
  /// show.
  void _onFocus() {
    if (_focus.hasFocus) {
      _reveal.afterFrame(context, _readBackKey, keep: _focus.context);
    }
  }

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  /// Rewrites the field with the caret at its end, where the next typed
  /// digit goes.
  void _step(int by) {
    final text = '${(_value ?? 0) + by}';
    _count.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// A unit keeps the number typed and judges it against its own ceiling
  /// (the look's D): nothing rewrites the number under the finger.
  void _selectUnit(TargetPeriod unit) => setState(() => _unit = unit);

  /// What the sheet says under the number and whether it holds Done: the
  /// period or the last day the number makes, or why it is refused — no
  /// number, past the unit's ceiling, a duration too long.
  ({String text, bool held}) _readBack(CheckLabels labels) {
    final value = _value;
    if (value == null || value < 1) {
      return (text: labels.lengthEmpty, held: true);
    }
    if (value > _ceiling) {
      return (text: labels.lengthMax(_ceiling, _unit), held: true);
    }
    final today = widget.today;
    if (_lasts) {
      final last = CalendarCheckLengthSheet.lastDayOf(_from, value, _unit);
      if (widget.once &&
          last.difference(_from).inDays + 1 > CheckMetrics.onceMaxDays) {
        return (text: labels.tooLong, held: true);
      }
      final bound = CalendarCheckLengthSheet.untilBound(today);
      if (last.isAfter(bound)) {
        return (text: labels.untilTooLate(bound), held: true);
      }
      return (text: labels.untilDayReadBack(last), held: false);
    }
    final from = _everyFrom(value);
    final periods = CalendarCheckPeriods.of(
      CalendarCheck(
        id: '',
        period: _unit,
        every: value,
        startDay: from,
        createdAt: today,
      ),
      weekStart: widget.weekStart,
    );
    final start = periods.startOf(
      widget.fromIsFirstDay && from.isAfter(today) ? from : today,
    );
    return (
      text: labels.periodSpanReadBack(
        start,
        periods.endOf(start),
        today: today,
      ),
      held: false,
    );
  }

  /// Every read-back of the open form at its widest — a sheet keeps the form
  /// it opened in, so the other's longest sentence would only be ground
  /// left empty — built again only when the locale or the day moves.
  List<Widget> _readBackCandidatesFor(CheckLabels labels) {
    final key = (labels.l10n.localeName, widget.today, widget.form);
    if (key != _readBackFor) {
      _readBackFor = key;
      _readBackCandidates = [
        for (final text in labels.lengthReadBackTemplates(
          widget.today,
          lasts: _lasts,
        ))
          _buildReadBack(text, error: false),
      ];
    }
    return _readBackCandidates;
  }

  static Widget _buildReadBack(String text, {required bool error}) =>
      FormCaption(
        text: text,
        error: error,
        padding: FormMetrics.groupCaptionPadding,
      );

  void _done() {
    final value = _value;
    if (value == null) return;
    _blur();
    Navigator.of(context).pop((value, _unit));
  }

  Widget _buildUnit(
    CheckLabels labels,
    TargetPeriod unit, {
    required bool live,
  }) => FormMenuRow<TargetPeriod>(
    glyph: Icons.date_range_rounded,
    label: labels.l10n.calendarCheckLengthUnit,
    value: labels.unitWord(unit),
    valueTemplates: [
      for (final each in TargetPeriod.values) labels.unitWord(each),
    ],
    selected: unit,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkLengthUnit : null,
    items: [
      for (final item in TargetPeriod.values)
        FormMenuItem(
          value: item,
          label: labels.unitWord(item),
          identifier: SemanticsIds.checkLengthUnitItem(item.name),
        ),
    ],
    onSelected: live ? _selectUnit : null,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = CheckLabels.fromCatalogue(l10n);
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final readBack = _readBack(labels);
    final value = _value ?? 0;
    final label = _lasts
        ? l10n.calendarCheckLengthLasts
        : l10n.calendarCheckLengthEvery;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.checkLengthClose,
          onLeading: () {
            _blur();
            Navigator.of(context).pop();
          },
          title: _lasts
              ? l10n.calendarCheckDurationTitle
              : l10n.calendarCheckRepeats,
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.checkLengthDone,
            // A screen reader that reaches a dimmed Done after the live
            // region spoke would hear no reason.
            semanticsHint: readBack.held ? readBack.text : null,
            onPressed: readBack.held ? null : _done,
          ),
        ),
        Flexible(
          child: _hairline.watch(
            child: Semantics(
              identifier: SemanticsIds.checkLengthBody,
              child: SingleChildScrollView(
                controller: _reveal.controller,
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
                      trailingGap: false,
                      children: [
                        FormStepperRow(
                          label: label,
                          // Bound whole, as the notice sheet's "Days before":
                          // "La fiecare" at Romanian 2.0 would break beside
                          // the stepper, so the stepper drops under it.
                          widestLabel: label.replaceAll(' ', '\u00a0'),
                          value: _count.text,
                          widestValue: CheckMetrics.lengthTemplate,
                          controller: _count,
                          focusNode: _focus,
                          maxDigits: CheckMetrics.lengthMaxDigits,
                          fieldIdentifier: SemanticsIds.checkLengthField,
                          decrementTooltip: l10n.categoryGoalLess,
                          incrementTooltip: l10n.categoryGoalMore,
                          decrementIdentifier: SemanticsIds.checkLengthLess,
                          incrementIdentifier: SemanticsIds.checkLengthMore,
                          onDecrement: value > 1
                              ? () => _step(-CheckMetrics.targetStep)
                              : null,
                          onIncrement: value < _ceiling
                              ? () => _step(CheckMetrics.targetStep)
                              : null,
                        ),
                        CheckSizedRow(
                          dividerIndent: FormMetrics.dividerIndentGlyph,
                          candidates: [
                            for (final unit in TargetPeriod.values)
                              _buildUnit(labels, unit, live: false),
                          ],
                          child: _buildUnit(labels, _unit, live: true),
                        ),
                      ],
                    ),
                    FormCaptionSlot(
                      key: _readBackKey,
                      candidates: _readBackCandidatesFor(labels),
                      child: Semantics(
                        liveRegion: true,
                        identifier: SemanticsIds.checkLengthReadBack,
                        child: _buildReadBack(
                          readBack.text,
                          error: readBack.held,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
