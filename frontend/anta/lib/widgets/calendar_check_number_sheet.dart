import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../services/calendar_check_report_service.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_numbers.dart';
import 'calendar_check_sheet_parts.dart';
import 'form_rows.dart';

/// Why the preview reads nothing for the number as typed: an empty label,
/// or a pattern the guard refuses.
enum _Refusal { labelEmpty, patternEmpty, tooLong, invalid, tooSlow }

/// "Number in the text" (`sheets.md` §4): how a `number` rule finds its
/// number in an event's text — by a label or by a custom pattern — and what
/// it makes of the numbers, under a preview of what the number as typed
/// finds in the owner's own events, so a wrong label is seen before it is
/// saved.
///
/// A sub-sheet's draft: Done returns the number, null changes nothing. The
/// preview reads the rule's categories and filter through a report service
/// of the sheet's own — its memos follow one input, and the page's must
/// not be made to forget its own — a slice per frame (AZ), and in pattern
/// mode Done waits for it (BA): what a pattern costs on these events is
/// known only once they are read, so a fast thumb cannot store a pattern
/// the page would then stop.
class CalendarCheckNumberSheet extends StatefulWidget {
  final CheckNumber? initial;
  final Set<String> categoryIds;
  final String contains;

  /// The caller's snapshot of the calendar, which the preview reads.
  final CheckReportInput input;

  final CalendarCheckReportService? service;

  /// The slices' clock: a stopwatch, or a test's.
  final Duration Function()? sliceClock;

  const CalendarCheckNumberSheet({
    super.key,
    required this.initial,
    required this.categoryIds,
    required this.contains,
    required this.input,
    this.service,
    this.sliceClock,
  });

  /// [service] and [sliceClock] are a test's seams, as the quick alarm
  /// sheet's `now` is: a service that counts its reads, a clock that ends
  /// a slice after one text.
  static Future<CheckNumber?> show(
    BuildContext context, {
    required CheckNumber? initial,
    required Set<String> categoryIds,
    required String contains,
    required CheckReportInput input,
    CalendarCheckReportService? service,
    Duration Function()? sliceClock,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<CheckNumber>(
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
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor,
        ),
        child: CalendarCheckNumberSheet(
          initial: initial,
          categoryIds: categoryIds,
          contains: contains,
          input: input,
          service: service,
          sliceClock: sliceClock,
        ),
      ),
    );
  }

  @override
  State<CalendarCheckNumberSheet> createState() =>
      _CalendarCheckNumberSheetState();
}

class _CalendarCheckNumberSheetState extends State<CalendarCheckNumberSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final TextEditingController _label = TextEditingController();
  final TextEditingController _pattern = TextEditingController();
  final TextEditingController _threshold = TextEditingController();
  final FocusNode _labelFocus = FocusNode();
  final FocusNode _patternFocus = FocusNode();
  final FocusNode _thresholdFocus = FocusNode();

  late final CalendarCheckReportService _service =
      widget.service ?? CalendarCheckReportService();
  late final Duration Function() _sliceClock =
      widget.sliceClock ?? _stopwatch();

  late bool _custom;
  late CheckNumberUse _use;

  /// What the running or last-started read is of; a keystroke that changes
  /// it makes that read stale.
  late CheckNumber _subject;

  /// Bumped by every change of subject and by dispose: a read of an older
  /// generation advances no more and shows nothing.
  int _generation = 0;
  CheckSlicedRead<CheckPreview>? _read;
  Timer? _debounce;
  int? _frame;

  /// The last preview that landed, and what it was of. It stays on screen
  /// while a newer read runs.
  CheckPreview? _landed;
  CheckNumber? _landedSubject;

  /// The refusal on show, set when a recompute finds the number as typed
  /// cannot be read; a landed preview clears it.
  _Refusal? _refusal;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _custom = initial?.mode == CheckNumberMode.pattern;
    _use = initial?.use ?? CheckNumberUse.total;
    if (initial != null) {
      (_custom ? _pattern : _label).text = initial.key;
    }
    _subject = _subjectNow;
    _recompute();
    _label.addListener(_onKeyChanged);
    _pattern.addListener(_onKeyChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_plain != null) return;
    // The threshold is written once, in the locale the sheet opens in.
    _plain = NumberFormat(
      '0.${'#' * CheckMetrics.targetDecimals}',
      AppLocalizations.of(context)!.localeName,
    );
    final initial = widget.initial;
    _threshold.text = _format(
      initial != null && _isTimes(initial.use)
          ? initial.threshold
          : CheckMetrics.thresholdSeed,
    );
    _threshold.addListener(_onThresholdChanged);
  }

  @override
  void dispose() {
    _stale();
    _label.removeListener(_onKeyChanged);
    _pattern.removeListener(_onKeyChanged);
    _threshold.removeListener(_onThresholdChanged);
    _label.dispose();
    _pattern.dispose();
    _threshold.dispose();
    _labelFocus.dispose();
    _patternFocus.dispose();
    _thresholdFocus.dispose();
    _hairline.dispose();
    super.dispose();
  }

  static bool _isTimes(CheckNumberUse use) =>
      use == CheckNumberUse.timesAtLeast || use == CheckNumberUse.timesAtMost;

  /// The threshold as the field writes it: the locale's decimal mark, never
  /// a grouping separator, which the field would refuse back.
  NumberFormat? _plain;

  String _format(num value) => _plain!.format(value);

  num? get _thresholdValue =>
      num.tryParse(_threshold.text.replaceAll(',', '.'));

  /// The number as typed, by what decides the preview's rows — the mode and
  /// the key; a use or a threshold decides none.
  CheckNumber get _subjectNow => _custom
      ? CheckNumber(mode: CheckNumberMode.pattern, key: _pattern.text)
      : CheckNumber(key: _label.text.trim());

  void _onKeyChanged() {
    if (_subjectNow == _subject) return;
    _changeSubject();
  }

  void _onThresholdChanged() => setState(() {});

  /// A new subject: the read under way goes stale at once and the next
  /// starts [CheckMetrics.previewDebounce] after the last change.
  void _changeSubject() {
    _stale();
    _subject = _subjectNow;
    _debounce = Timer(CheckMetrics.previewDebounce, () {
      _debounce = null;
      if (mounted) setState(_recompute);
    });
    setState(() {});
  }

  void _stale() {
    _generation++;
    _read = null;
    _debounce?.cancel();
    _debounce = null;
    final frame = _frame;
    if (frame != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
      _frame = null;
    }
  }

  _Refusal? _refusalOf(CheckNumber number) {
    if (number.mode == CheckNumberMode.label) {
      return number.key.isEmpty ? _Refusal.labelEmpty : null;
    }
    return switch (CheckPattern.problemOf(number.key)) {
      null || CheckPatternProblem.ranOut => null,
      CheckPatternProblem.empty => _Refusal.patternEmpty,
      CheckPatternProblem.tooLong => _Refusal.tooLong,
      CheckPatternProblem.invalid => _Refusal.invalid,
      CheckPatternProblem.tooSlow => _Refusal.tooSlow,
    };
  }

  /// Shows the subject's refusal, or starts reading its preview — the
  /// first slice at once, then one a frame.
  void _recompute() {
    final subject = _subject;
    final refusal = _refusalOf(subject);
    if (refusal != null) {
      _refusal = refusal;
      return;
    }
    final rule = CheckRule(
      categoryIds: widget.categoryIds,
      measure: CheckMeasure.number,
      contains: widget.contains,
      number: subject,
    );
    _read = CheckSlicedRead(
      () =>
          _service.preview(rule, widget.input, rows: CheckMetrics.previewRows),
    );
    _slice(_generation);
  }

  void _slice(int generation) {
    _frame = null;
    final read = _read;
    if (read == null || generation != _generation) return;
    final started = _sliceClock();
    final whole = read.advance(
      () => _sliceClock() - started >= CheckMetrics.readSlice,
    );
    if (!whole) {
      _frame = SchedulerBinding.instance.scheduleFrameCallback(
        (_) => _slice(generation),
      );
      SchedulerBinding.instance.scheduleFrame();
      return;
    }
    _read = null;
    final preview = read.answer;
    // A clean read of a pattern spent this session is how the owner's fix
    // earns it back (AW): of its texts or of the pattern itself.
    if (preview.ranOut == 0) {
      final reader = CheckNumberReader.of(_subject);
      if (reader.problem == CheckPatternProblem.ranOut) reader.forgive();
    }
    void land() {
      _landed = preview;
      _landedSubject = _subject;
      _refusal = null;
    }

    // The first slice runs inside initState or a setState already.
    if (SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.transientCallbacks &&
        mounted) {
      setState(land);
    } else {
      land();
    }
  }

  /// What Done stores, or null while it would store something the page
  /// could not read: an empty label; a pattern the guard refuses, whose
  /// preview has not landed, or that ran out on a text in it (BA).
  CheckNumber? get _draft {
    final times = _isTimes(_use);
    final threshold = _thresholdValue;
    if (times && threshold == null) return null;
    final subject = _subjectNow;
    if (_refusalOf(subject) != null) return null;
    if (subject.mode == CheckNumberMode.pattern) {
      final landed = _landed;
      if (_landedSubject != subject || landed == null || landed.ranOut > 0) {
        return null;
      }
    }
    return subject.copyWith(
      use: _use,
      // Kept only where it is read, so two numbers that judge alike are
      // equal.
      threshold: times
          ? math.min(threshold!, CheckMetrics.targetMax)
          : const CheckNumber().threshold,
    );
  }

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  void _done(CheckNumber number) {
    _blur();
    Navigator.of(context).pop(number);
  }

  void _setCustom(bool custom) {
    // Switching on with no pattern starts from what the label reads (AU).
    // The mode turns first, so the seed is a change of subject once.
    setState(() => _custom = custom);
    if (custom && _pattern.text.isEmpty) {
      _pattern.text = CheckPattern.seedFrom(_label.text);
    }
    if (_subjectNow != _subject) _changeSubject();
  }

  void _step(int by) {
    final next = ((_thresholdValue ?? 0) + by).clamp(0, CheckMetrics.targetMax);
    final text = _format(next);
    _threshold.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  String _useName(AppLocalizations l10n, CheckNumberUse use) => switch (use) {
    CheckNumberUse.total => l10n.reportDetailTotal,
    CheckNumberUse.average => l10n.reportDetailAverage,
    CheckNumberUse.highest => l10n.calendarCheckUseHighest,
    CheckNumberUse.lowest => l10n.calendarCheckUseLowest,
    CheckNumberUse.timesAtLeast => l10n.calendarCheckUseTimesAtLeast,
    CheckNumberUse.timesAtMost => l10n.calendarCheckUseTimesAtMost,
  };

  String _refusalText(AppLocalizations l10n, _Refusal refusal) =>
      switch (refusal) {
        _Refusal.labelEmpty => l10n.calendarCheckLabelEmpty,
        _Refusal.patternEmpty => l10n.calendarCheckPatternEmpty,
        _Refusal.tooLong => l10n.calendarCheckPatternTooLong(
          CheckMetrics.patternMaxLength,
        ),
        _Refusal.invalid => l10n.calendarCheckPatternInvalid,
        _Refusal.tooSlow => l10n.calendarCheckPatternTooSlow,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final draft = _draft;
    final refusal = _refusal;
    final landed = _landed;
    // The count names rows on show: none over a caption or a blank slot.
    final found = refusal == null && landed != null && landed.ranOut == 0
        ? landed.found
        : 0;
    // However the sheet leaves — Done, ✕, back, the barrier, a drag — its
    // read stops there, not when the route has finished sliding out.
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stale();
      },
      child: _buildBody(l10n, clearance, draft, found),
    );
  }

  Widget _buildBody(
    AppLocalizations l10n,
    double clearance,
    CheckNumber? draft,
    int found,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.checkNumberClose,
          onLeading: () {
            _blur();
            Navigator.of(context).pop();
          },
          title: l10n.calendarCheckNumberTitle,
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.checkNumberDone,
            onPressed: draft == null ? null : () => _done(draft),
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
                  // The count comes and goes with the rows, and at a large
                  // scale it pushes the label to a second line: the label
                  // is sized with the widest count, so the slot below
                  // never moves.
                  FormCaptionSlot(
                    candidates: [
                      FormSectionLabel(
                        text: l10n.calendarCheckPreviewSection,
                        trailing: l10n.calendarCheckPreviewCount(
                          CheckMetrics.targetMax,
                        ),
                      ),
                    ],
                    child: FormSectionLabel(
                      text: l10n.calendarCheckPreviewSection,
                      trailing: found > 0
                          ? l10n.calendarCheckPreviewCount(found)
                          : null,
                    ),
                  ),
                  Semantics(
                    container: true,
                    identifier: SemanticsIds.checkNumberPreview,
                    child: FormCaptionSlot(
                      candidates: [
                        _buildRows(l10n, null),
                        for (final refusal in _Refusal.values)
                          _buildProblem(_refusalText(l10n, refusal)),
                        _buildProblem(l10n.calendarCheckPatternRanOut),
                        _buildNothing(l10n),
                      ],
                      child: _buildNow(l10n),
                    ),
                  ),
                  const SizedBox(height: RowMetrics.groupGap),
                  FormSectionLabel(text: l10n.calendarCheckReadBySection),
                  FormRowGroup(
                    children: [
                      FormEntryRow(
                        glyph: Icons.label_outline_rounded,
                        controller: _label,
                        focusNode: _labelFocus,
                        hint: l10n.calendarCheckLabelHint,
                        maxLength: CheckMetrics.labelMaxLength,
                        enabled: !_custom,
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.checkNumberLabel,
                      ),
                      FormEntryRow(
                        glyph: Icons.code_rounded,
                        controller: _pattern,
                        focusNode: _patternFocus,
                        hint: l10n.calendarCheckPatternHint,
                        maxLength: CheckMetrics.patternMaxLength,
                        enabled: _custom,
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.checkNumberPattern,
                      ),
                      FormSwitchRow(
                        glyph: Icons.tune_rounded,
                        label: l10n.calendarCheckCustomPattern,
                        value: _custom,
                        identifier: SemanticsIds.checkNumberCustom,
                        onChanged: _setCustom,
                      ),
                    ],
                  ),
                  FormSectionLabel(text: l10n.calendarCheckCountAsSection),
                  FormRowGroup(
                    children: [
                      CheckSizedRow(
                        dividerIndent: FormMetrics.dividerIndentGlyph,
                        candidates: [
                          for (final use in CheckNumberUse.values)
                            _buildUse(l10n, use, live: false),
                        ],
                        child: _buildUse(l10n, _use, live: true),
                      ),
                      _buildThreshold(l10n),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The slot's state now: the refusal, the pattern's running out, nothing
  /// found, the rows — or blank before the first preview lands.
  Widget _buildNow(AppLocalizations l10n) {
    final refusal = _refusal;
    if (refusal != null) return _buildProblem(_refusalText(l10n, refusal));
    final landed = _landed;
    if (landed == null) return const SizedBox.shrink();
    if (landed.ranOut > 0) {
      return _buildProblem(l10n.calendarCheckPatternRanOut);
    }
    if (landed.rows.isEmpty) return _buildNothing(l10n);
    return _buildRows(l10n, landed.rows);
  }

  /// A problem is announced as it appears, without moving focus (WCAG
  /// 4.1.3); the rows change per keystroke and are not.
  Widget _buildProblem(String text) => Semantics(
    liveRegion: true,
    child: FormCaption(
      text: text,
      error: true,
      padding: FormMetrics.groupCaptionPadding,
    ),
  );

  Widget _buildNothing(AppLocalizations l10n) => FormCaption(
    text: l10n.calendarCheckPreviewNothing,
    padding: FormMetrics.groupCaptionPadding,
  );

  /// The preview's rows, read and never tapped — or, with [rows] null, the
  /// slot's template of [CheckMetrics.previewRows] of them.
  Widget _buildRows(AppLocalizations l10n, List<CheckPreviewRow>? rows) {
    final day = DateFormat.MMMEd(l10n.localeName);
    final labels = CheckLabels(l10n, categories: const []);
    const figureOf = CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(),
    );
    FormPickerRow row(String label, String value) => FormPickerRow(
      label: label,
      value: value,
      valueColor: Theme.of(context).colorScheme.onSurface,
      singleLine: true,
      showChevron: false,
      onTap: null,
    );
    return FormRowGroup(
      trailingGap: false,
      children: rows == null
          ? [
              for (var i = 0; i < CheckMetrics.previewRows; i++)
                row(
                  l10n.calendarCheckPreviewSection,
                  CheckMetrics.targetTemplate,
                ),
            ]
          : [
              for (final found in rows)
                row(
                  '${day.format(found.day)} · ${found.title}',
                  labels.figure(figureOf, found.value),
                ),
            ],
    );
  }

  Widget _buildUse(
    AppLocalizations l10n,
    CheckNumberUse use, {
    required bool live,
  }) => FormMenuRow<CheckNumberUse>(
    glyph: Icons.functions_rounded,
    label: l10n.calendarCheckUse,
    value: _useName(l10n, use),
    selected: use,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkNumberUse : null,
    items: [
      for (final item in CheckNumberUse.values)
        FormMenuItem(
          value: item,
          label: _useName(l10n, item),
          identifier: SemanticsIds.checkNumberUseItem(item.name),
        ),
    ],
    onSelected: live ? (picked) => setState(() => _use = picked) : null,
  );

  Widget _buildThreshold(AppLocalizations l10n) {
    final value = _thresholdValue ?? 0;
    return FormStepperRow(
      label: l10n.calendarCheckThreshold,
      value: _threshold.text,
      widestValue: CheckMetrics.targetTemplate,
      controller: _threshold,
      focusNode: _thresholdFocus,
      maxDigits: CheckMetrics.targetMaxDigits,
      decimals: CheckMetrics.targetDecimals,
      enabled: _isTimes(_use),
      fieldIdentifier: SemanticsIds.checkNumberThreshold,
      decrementTooltip: l10n.categoryGoalLess,
      incrementTooltip: l10n.categoryGoalMore,
      decrementIdentifier: SemanticsIds.checkNumberLess,
      incrementIdentifier: SemanticsIds.checkNumberMore,
      onDecrement: value > 0 ? () => _step(-CheckMetrics.targetStep) : null,
      onIncrement: value < CheckMetrics.targetMax
          ? () => _step(CheckMetrics.targetStep)
          : null,
    );
  }
}
