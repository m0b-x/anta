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
  final GlobalKey _labelKey = GlobalKey();
  final GlobalKey _patternKey = GlobalKey();
  final GlobalKey _thresholdKey = GlobalKey();
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  late final CalendarCheckReportService _service =
      widget.service ?? CalendarCheckReportService();
  late final Duration Function() _sliceClock =
      widget.sliceClock ?? _stopwatch();

  late bool _custom;
  late CheckNumberUse _use;

  /// What the running or last-started read is of; a keystroke that changes
  /// it makes that read stale.
  late CheckNumber _subject;

  /// The read under way. A change of subject, a pop and dispose drop it and
  /// cancel its next slice together, so no slice of a stale read runs.
  CheckSlicedRead<CheckPreview>? _read;
  Timer? _debounce;
  int? _frame;

  /// The last preview that landed, and what it was of. It stays on screen
  /// while a newer read runs.
  CheckPreview? _landed;
  CheckNumber? _landedSubject;

  /// Why [_subject] cannot be read, known with the subject itself: it shows
  /// in the frame of the edit that makes it and starts no read.
  _Refusal? _refusal;

  /// Whether each field has held text in this sheet, opened with it or
  /// typed (BG): until then an empty one asks for its text, in the caption's
  /// neutral style and unannounced; once emptied, it refuses it.
  bool _labelEdited = false;
  bool _patternEdited = false;

  /// The threshold's last readable value: what − and + step from while the
  /// field is unreadable, and what it takes back when the focus leaves it
  /// so (BJ).
  late num _lastThreshold;

  /// Built in [didChangeDependencies], never per keystroke: they read only
  /// the locale, the theme and the text scale, and an identical widget is
  /// not rebuilt.
  late DateFormat _day;
  late CheckLabels _labels;
  late List<Widget> _countCandidates;
  late List<Widget> _slotCandidates;
  late List<Widget> _useCandidates;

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
    _labelEdited = _label.text.isNotEmpty;
    _patternEdited = _pattern.text.isNotEmpty;
    _subject = _subjectNow;
    _refusal = _refusalOf(_subject);
    if (_refusal == null) _startRead();
    _label.addListener(_onLabelChanged);
    _pattern.addListener(_onPatternChanged);
    _labelFocus.addListener(_onLabelFocus);
    _patternFocus.addListener(_onPatternFocus);
    _thresholdFocus.addListener(_onThresholdFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context)!;
    _reveal.insetChanged(
      context,
      _labelFocus.hasFocus
          ? _labelKey
          : _patternFocus.hasFocus
          ? _patternKey
          : _thresholdFocus.hasFocus
          ? _thresholdKey
          : null,
    );
    // A large text scale writes the day short, so the title keeps room.
    _day = FormMeterRow.isCompact(MediaQuery.textScalerOf(context))
        ? DateFormat.Md(l10n.localeName)
        : DateFormat.MMMEd(l10n.localeName);
    _labels = CheckLabels(l10n, categories: const []);
    _countCandidates = [
      for (final count in CheckMetrics.previewCountTemplates)
        FormSectionLabel(
          text: l10n.calendarCheckPreviewSection,
          trailing: l10n.calendarCheckPreviewCount(count),
        ),
    ];
    _slotCandidates = [
      _buildRows(l10n, null),
      for (final refusal in _Refusal.values)
        _buildProblem(_refusalText(l10n, refusal)),
      _buildProblem(l10n.calendarCheckPatternRanOut),
      _buildCaption(l10n.calendarCheckPreviewNothing),
    ];
    _useCandidates = [
      for (final use in CheckNumberUse.values)
        _buildUse(l10n, use, live: false),
    ];
    if (_plain != null) return;
    // The threshold is written once, in the locale the sheet opens in.
    _plain = NumberFormat(
      '0.${'#' * CheckMetrics.targetDecimals}',
      l10n.localeName,
    );
    final initial = widget.initial;
    _lastThreshold = initial != null && _isTimes(initial.use)
        ? initial.threshold
        : CheckMetrics.thresholdSeed;
    _threshold.text = _format(_lastThreshold);
    _threshold.addListener(_onThresholdChanged);
  }

  @override
  void dispose() {
    _stale();
    _label.removeListener(_onLabelChanged);
    _pattern.removeListener(_onPatternChanged);
    _threshold.removeListener(_onThresholdChanged);
    _labelFocus.removeListener(_onLabelFocus);
    _patternFocus.removeListener(_onPatternFocus);
    _thresholdFocus.removeListener(_onThresholdFocus);
    _label.dispose();
    _pattern.dispose();
    _threshold.dispose();
    _labelFocus.dispose();
    _patternFocus.dispose();
    _thresholdFocus.dispose();
    _reveal.dispose();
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

  void _onLabelChanged() {
    if (!_labelEdited && _label.text.isNotEmpty) {
      setState(() => _labelEdited = true);
    }
    _onKeyChanged();
  }

  void _onPatternChanged() {
    if (!_patternEdited && _pattern.text.isNotEmpty) {
      setState(() => _patternEdited = true);
    }
    _onKeyChanged();
  }

  void _onKeyChanged() {
    if (_subjectNow == _subject) return;
    _changeSubject();
  }

  void _onThresholdChanged() {
    if (_thresholdValue case final value?) _lastThreshold = value;
    setState(() {});
  }

  void _onLabelFocus() {
    if (_labelFocus.hasFocus) _reveal.afterFrame(context, _labelKey);
  }

  void _onPatternFocus() {
    if (_patternFocus.hasFocus) _reveal.afterFrame(context, _patternKey);
  }

  void _onThresholdFocus() {
    if (_thresholdFocus.hasFocus) {
      _reveal.afterFrame(context, _thresholdKey);
    } else {
      _restoreThreshold();
    }
  }

  /// Gives an unreadable threshold back its last readable value, once
  /// nothing more is being typed into it: an empty field holds Done only
  /// while it has the focus (BJ).
  void _restoreThreshold() {
    if (_thresholdValue != null) return;
    final text = _format(_lastThreshold);
    _threshold.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// A new subject: the read under way goes stale at once. A refusal needs
  /// no read, so it shows in this frame and starts none; otherwise the next
  /// read starts [CheckMetrics.previewDebounce] after the last change, and
  /// the last landed result stays until it lands.
  void _changeSubject() {
    _stale();
    _subject = _subjectNow;
    _refusal = _refusalOf(_subject);
    if (_refusal == null) {
      _debounce = Timer(CheckMetrics.previewDebounce, () {
        _debounce = null;
        if (mounted) setState(_startRead);
      });
    }
    setState(() {});
  }

  void _stale() {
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

  /// Starts reading the preview of [_subject], which has no refusal — the
  /// first slice at once, then one a frame.
  void _startRead() {
    final rule = CheckRule(
      categoryIds: widget.categoryIds,
      measure: CheckMeasure.number,
      contains: widget.contains,
      number: _subject,
    );
    _read = CheckSlicedRead(
      () =>
          _service.preview(rule, widget.input, rows: CheckMetrics.previewRows),
    );
    _slice();
  }

  void _slice() {
    _frame = null;
    final read = _read;
    if (read == null) return;
    final started = _sliceClock();
    final whole = read.advance(
      () => _sliceClock() - started >= CheckMetrics.readSlice,
    );
    if (!whole) {
      _frame = SchedulerBinding.instance.scheduleFrameCallback((_) => _slice());
      SchedulerBinding.instance.scheduleFrame();
      return;
    }
    _read = null;
    final preview = read.answer;
    // A clean read of a pattern spent this session is how the owner's fix
    // earns it back (AW): of its texts or of the pattern itself. A read of
    // no text has not run it, so it earns nothing (BU).
    if (preview.textsRead > 0 && preview.ranOut == 0) {
      _service.forgive(_subject);
    }
    void land() {
      _landed = preview;
      _landedSubject = _subject;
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

  /// The words of what holds Done, which a held Done speaks (BT): the
  /// preview slot's first, as the sheet shows them top down — a refusal or
  /// a field's first ask, a read not landed, a text run out on — then an
  /// unreadable threshold's. Null while Done is live.
  String? _heldBy(AppLocalizations l10n) {
    final subject = _subjectNow;
    if (_refusalOf(subject) case final refusal?) {
      return _refusalText(l10n, refusal);
    }
    if (subject.mode == CheckNumberMode.pattern) {
      final landed = _landed;
      if (_landedSubject != subject || landed == null) {
        return l10n.calendarCheckReading;
      }
      if (landed.ranOut > 0) return l10n.calendarCheckPatternRanOut;
    }
    if (_isTimes(_use) && _thresholdValue == null) {
      return l10n.calendarCheckTargetEmpty;
    }
    return null;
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
    final next = ((_thresholdValue ?? _lastThreshold) + by).clamp(
      0,
      CheckMetrics.targetMax,
    );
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
    // A condition in one and not the other would hold Done with no reason,
    // or give a live Done one.
    assert((draft == null) == (_heldBy(l10n) != null));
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
            semanticsHint: draft == null ? _heldBy(l10n) : null,
            onPressed: draft == null ? null : () => _done(draft),
          ),
        ),
        Flexible(
          child: _hairline.watch(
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
                  // The count comes and goes with the rows, and at a large
                  // scale it pushes the label to a second line: the label
                  // is sized with the counts that wrap it most, so the
                  // slot below never moves.
                  FormCaptionSlot(
                    candidates: _countCandidates,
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
                      candidates: _slotCandidates,
                      child: _buildNow(l10n),
                    ),
                  ),
                  const SizedBox(height: RowMetrics.groupGap),
                  FormSectionLabel(text: l10n.calendarCheckReadBySection),
                  FormRowGroup(
                    children: [
                      FormEntryRow(
                        key: _labelKey,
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
                        key: _patternKey,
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
                        candidates: _useCandidates,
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
    if (refusal != null) {
      final text = _refusalText(l10n, refusal);
      return _asking(refusal) ? _buildCaption(text) : _buildProblem(text);
    }
    final landed = _landed;
    if (landed == null) return const SizedBox.shrink();
    if (landed.ranOut > 0) {
      return _buildProblem(l10n.calendarCheckPatternRanOut);
    }
    if (landed.rows.isEmpty) {
      return _buildCaption(l10n.calendarCheckPreviewNothing);
    }
    return _buildRows(l10n, landed.rows);
  }

  /// Whether [refusal] is a field's first ask rather than a problem: its
  /// field is empty and has not been edited in this sheet (BG).
  bool _asking(_Refusal refusal) => switch (refusal) {
    _Refusal.labelEmpty => !_labelEdited,
    _Refusal.patternEmpty => !_patternEdited,
    _ => false,
  };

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

  /// A state rather than a problem — nothing found, or a field's first ask:
  /// the problem's words in its padding, so it takes no other height.
  Widget _buildCaption(String text) =>
      FormCaption(text: text, padding: FormMetrics.groupCaptionPadding);

  /// The preview's rows, read and never tapped — or, with [rows] null, the
  /// slot's template of [CheckMetrics.previewRows] of them.
  Widget _buildRows(AppLocalizations l10n, List<CheckPreviewRow>? rows) {
    const figureOf = CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(),
    );
    // The rows carry no glyph, so their hairlines start at the plain inset.
    FormPickerRow row(String label, String value) => FormPickerRow(
      label: label,
      value: value,
      valueColor: Theme.of(context).colorScheme.onSurface,
      singleLine: true,
      showChevron: false,
      dividerIndent: FormMetrics.dividerIndentPlain,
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
                  found.title.trim().isEmpty
                      ? _day.format(found.day)
                      : '${_day.format(found.day)} · ${found.title}',
                  _labels.figure(figureOf, found.value),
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
    // Every use decides beside or under the label together, so a short one
    // never sits one line high in the sizer's two-line slot (BO).
    valueTemplates: [
      for (final each in CheckNumberUse.values) _useName(l10n, each),
    ],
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
    // The menu takes the focus first, so a threshold left unreadable is
    // given back before a use that takes none disables its field (BJ).
    onSelected: live ? (picked) => setState(() => _use = picked) : null,
  );

  Widget _buildThreshold(AppLocalizations l10n) {
    // While the field is unreadable the buttons step from the last value,
    // so − is live under a finger that comes down on it from the field.
    final value = _thresholdValue ?? _lastThreshold;
    return FormStepperRow(
      key: _thresholdKey,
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
