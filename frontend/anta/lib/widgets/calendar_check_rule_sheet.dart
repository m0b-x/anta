import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_check.dart';
import '../services/calendar_check_report_service.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_rule_problem.dart';
import 'calendar_check_number_sheet.dart';
import 'calendar_check_sheet_parts.dart';
import 'category_picker_sheet.dart';
import 'form_rows.dart';

/// What the rule sheet hands back: a rule to keep, or the one it opened on
/// taken away. Null — ✕, the barrier, back, a drag — changes nothing.
sealed class CheckRuleSheetResult {
  const CheckRuleSheetResult();
}

final class CheckRuleSaved extends CheckRuleSheetResult {
  final CheckRule rule;

  const CheckRuleSaved(this.rule);
}

final class CheckRuleRemoved extends CheckRuleSheetResult {
  const CheckRuleRemoved();
}

/// One rule of a check (`sheets.md` §3): which categories, what is counted,
/// at least or at most how much, read back in words under the target.
///
/// A sub-sheet's draft: Done returns the rule, and Done is held while the
/// read-back names a problem — the same problems, in the same order, the
/// editor's rule rows hold its Save on ([checkRuleProblemOf]). The sheet
/// keeps one height in every state: the rows whose value changes are sized
/// over their values and the read-back over every sentence and problem, so
/// nothing moves under the finger.
class CalendarCheckRuleSheet extends StatefulWidget {
  /// The rule the sheet opens on; null for a new one, which has no Remove.
  final CheckRule? initial;

  /// The check's period, which a `days` target is judged against and the
  /// read-back names.
  final TargetPeriod period;

  /// False on a check's only rule: Remove stays, disabled.
  final bool canRemove;

  /// The caller's snapshot of the calendar, handed on to the number sheet's
  /// preview.
  final CheckReportInput input;

  const CalendarCheckRuleSheet({
    super.key,
    required this.initial,
    required this.period,
    required this.canRemove,
    required this.input,
  });

  static Future<CheckRuleSheetResult?> show(
    BuildContext context, {
    required CheckRule? initial,
    required TargetPeriod period,
    required bool canRemove,
    required CheckReportInput input,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<CheckRuleSheetResult>(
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
      // It opens the category picker and the number sheet over itself.
      builder: (context) => FormSheetSemanticsRefresh(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                MediaQuery.sizeOf(context).height *
                FormMetrics.sheetHeightFactor,
          ),
          child: CalendarCheckRuleSheet(
            initial: initial,
            period: period,
            canRemove: canRemove,
            input: input,
          ),
        ),
      ),
    );
  }

  @override
  State<CalendarCheckRuleSheet> createState() => _CalendarCheckRuleSheetState();
}

class _CalendarCheckRuleSheetState extends State<CalendarCheckRuleSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final ScrollController _scroll = ScrollController();
  final TextEditingController _contains = TextEditingController();
  final TextEditingController _target = TextEditingController();
  final FocusNode _targetFocus = FocusNode();
  final GlobalKey _readBackKey = GlobalKey();

  /// The digits of the "+88" the read-back is sized with (sheets §3.2).
  static const int _moreTemplateDigits = 2;

  late Set<String> _categoryIds;
  late CheckMeasure _measure;
  late CheckComparison _comparison;

  /// Kept while another measure is chosen, dimmed; Done stores it only
  /// under the text number.
  CheckNumber? _number;

  /// Each measure's typed target while another is chosen, as the goal sheet
  /// keeps the amount and the days apart.
  final Map<CheckMeasure, String> _typed = {};

  /// The target as the field writes it: the locale's decimal mark, never a
  /// grouping separator, which the field would refuse back. Built once, in
  /// the locale the sheet opens in: a locale changed under an open sheet
  /// keeps the decimal mark the field already shows (SC9).
  NumberFormat? _plain;

  double? _inset;

  /// The target's last readable value: what − and + step from while the
  /// field is unreadable, and what it takes back when the focus leaves it
  /// so (BS) — what was typed last, not what the sheet opened with.
  late num _lastTarget;

  /// Whether the read-back has named a problem since it last said a
  /// sentence, and the first sentence it said after one (BT).
  bool _problemShown = false;
  String? _clearedSentence;

  /// The sizers' unseen candidates and what each set was built for (SC8).
  Object? _readBackFor;
  List<Widget> _readBackCandidates = const [];
  String? _countFor;
  List<Widget> _countCandidates = const [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initial ?? const CheckRule();
    _categoryIds = {...initial.categoryIds};
    _measure = initial.measure;
    _comparison = initial.comparison;
    _number = initial.number;
    _contains.text = initial.contains;
    _contains.addListener(_onChanged);
    _targetFocus.addListener(_onTargetFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_plain == null) {
      // The target is written once, in the locale the sheet opens in.
      _plain = NumberFormat(
        '0.${'#' * CheckMetrics.targetDecimals}',
        AppLocalizations.of(context)!.localeName,
      );
      final initial = widget.initial;
      _target.text = initial == null
          ? _seed(_measure)
          : _format(initial.target, _decimals(_measure));
      _lastTarget = _targetValue ?? 0;
      _target.addListener(_onTargetChanged);
    }
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    if (inset != _inset) {
      _inset = inset;
      if (_targetFocus.hasFocus) _revealAfterFrame();
    }
  }

  @override
  void dispose() {
    _contains.removeListener(_onChanged);
    _target.removeListener(_onTargetChanged);
    _targetFocus.removeListener(_onTargetFocus);
    _contains.dispose();
    _target.dispose();
    _targetFocus.dispose();
    _scroll.dispose();
    _hairline.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  void _onTargetChanged() {
    if (_targetValue case final value?) _lastTarget = value;
    setState(() {});
  }

  static bool _isTimes(CheckNumberUse? use) =>
      use == CheckNumberUse.timesAtLeast || use == CheckNumberUse.timesAtMost;

  /// Hours and the text number take decimals — but a text number counted
  /// "times" counts occurrences, a whole figure (BB).
  int _decimals(CheckMeasure measure) => switch (measure) {
    CheckMeasure.hours => CheckMetrics.targetDecimals,
    CheckMeasure.number =>
      _isTimes(_number?.use) ? 0 : CheckMetrics.targetDecimals,
    _ => 0,
  };

  /// A whole measure shows a held decimal truncated.
  String _format(num value, int decimals) =>
      decimals == 0 ? '${value.truncate()}' : _plain!.format(value);

  String _seed(CheckMeasure measure) => _format(
    measure == CheckMeasure.minutes
        ? CheckMetrics.targetSeedMinutes
        : CheckMetrics.targetSeed,
    0,
  );

  num? get _targetValue {
    final value = num.tryParse(_target.text.replaceAll(',', '.'));
    if (value == null || _decimals(_measure) > 0) return value;
    return value.truncate();
  }

  /// Where + stops: a `days` target at the period's longest length.
  num get _max => _measure == CheckMeasure.days
      ? checkPeriodMostDays(widget.period)
      : CheckMetrics.targetMax;

  num get _stepSize => switch (_measure) {
    CheckMeasure.minutes => CheckMetrics.targetStepMinutes,
    CheckMeasure.hours => CheckMetrics.targetStepHours,
    _ => CheckMetrics.targetStep,
  };

  /// The rule on screen.
  CheckRule get _rule => CheckRule(
    categoryIds: Set.unmodifiable(_categoryIds),
    measure: _measure,
    comparison: _comparison,
    target: math.min(_targetValue ?? 0, CheckMetrics.targetMax),
    contains: _contains.text.trim(),
    number: _measure == CheckMeasure.number ? _number : null,
  );

  CheckRuleProblem? _problemOf(CheckRule rule, CheckLabels labels) =>
      checkRuleProblemOf(
        rule,
        widget.period,
        needsCategory: labels.needsCategory,
        targetEmpty: _targetValue == null,
      );

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  /// Rewrites the field with the caret at its end, where the next typed
  /// digit goes.
  void _setTarget(String text) {
    _target.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// The field's text cut at its decimal mark where the measure on show is
  /// whole: the field lets no mark in, but one can be held from before.
  String _fit(String text) {
    if (_decimals(_measure) > 0) return text;
    final mark = text.indexOf(RegExp('[.,]'));
    return mark < 0 ? text : text.substring(0, mark);
  }

  /// [_fit] into a field that has lost the focus: a held ".5" cut for a
  /// whole measure leaves nothing, and the field takes its last readable
  /// value, cut as well (BS).
  void _setFitted(String text) {
    _setTarget(_fit(text));
    if (!_targetFocus.hasFocus) _restoreTarget();
  }

  /// Gives an unreadable target back its last readable value, written for
  /// the measure on show, once nothing more is being typed into it: an
  /// emptied field holds Done only while it has the focus (BS).
  void _restoreTarget() {
    if (_targetValue != null) return;
    _setTarget(_format(_lastTarget, _decimals(_measure)));
  }

  void _step(num by) {
    final next = ((_targetValue ?? _lastTarget) + by).clamp(0, _max);
    _setTarget(_format(next, _decimals(_measure)));
  }

  void _selectMeasure(CheckMeasure measure) {
    if (measure == _measure) return;
    // The menu dropped the focus before it opened, so an emptied field has
    // already taken its value back.
    _typed[_measure] = _target.text;
    setState(() => _measure = measure);
    _setFitted(_typed[measure] ?? _seed(measure));
    // A text number to count with none to read opens where it is chosen
    // (sheets H).
    if (measure == CheckMeasure.number && _number == null) _pickNumber();
  }

  Future<void> _pickCategories(AppLocalizations l10n) async {
    _blur();
    final picked = await CategoryPickerSheet.pickMulti(
      context,
      selected: CheckLabels.fromCatalogue(l10n).liveCategoryIds(_rule),
      caption: l10n.calendarCheckCategoriesPickerCaption,
      identifier: SemanticsIds.checkRuleCategoriesPicker,
    );
    if (!mounted) return;
    // Drawn again with an answer or without: the catalogue may have changed
    // while the picker was up — a rename, a delete, a sync (SC2).
    setState(() {
      if (picked != null) _categoryIds = {...picked};
    });
  }

  Future<void> _pickNumber() async {
    _blur();
    final picked = await CalendarCheckNumberSheet.show(
      context,
      initial: _number,
      categoryIds: _categoryIds,
      contains: _contains.text.trim(),
      input: widget.input,
    );
    if (!mounted) return;
    // Judged again with an answer or without: a clean preview there may
    // have forgiven a spent pattern (BB).
    setState(() {
      if (picked != null) _number = picked;
    });
    _setFitted(_target.text);
  }

  /// The rule and its problem are judged at the press, not taken from the
  /// last build: the catalogue can change under the sheet with nothing to
  /// rebuild it (SC6). A problem found then is drawn, and the sheet stays.
  void _done() {
    final rule = _rule;
    final labels = CheckLabels.fromCatalogue(AppLocalizations.of(context)!);
    if (_problemOf(rule, labels) != null) {
      setState(() {});
      return;
    }
    _blur();
    Navigator.of(context).pop(CheckRuleSaved(rule));
  }

  void _onTargetFocus() {
    if (_targetFocus.hasFocus) {
      _revealAfterFrame();
    } else {
      _restoreTarget();
    }
  }

  /// Scrolls the read-back above the keyboard (sheets §3.5, I). Not
  /// `Scrollable.ensureVisible`: the clearance is padding inside the
  /// viewport, so it reports the read-back visible behind the keyboard.
  void _revealAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final box = _readBackKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) return;
      final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
      final screen = MediaQuery.sizeOf(context).height;
      final over = bottom - (screen - MediaQuery.viewInsetsOf(context).bottom);
      if (over <= 0) return;
      final position = _scroll.position;
      _scroll.animateTo(
        math.min(position.pixels + over, position.maxScrollExtent),
        duration: Durations.short4,
        curve: Easing.standard,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = CheckLabels.fromCatalogue(l10n);
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final rule = _rule;
    final problem = _problemOf(rule, labels);
    // An emptied target is asked for while it is being typed, not refused
    // (BS); unfocused, it has already taken its last value back.
    final asking =
        problem == CheckRuleProblem.targetEmpty && _targetFocus.hasFocus;
    final error = problem != null && !asking;
    final readBack = problem == null
        ? labels.sentenceWithPeriod(rule, widget.period)
        : labels.ruleProblem(problem, widget.period);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.checkRuleClose,
          onLeading: () {
            _blur();
            Navigator.of(context).pop();
          },
          title: widget.initial == null
              ? l10n.calendarCheckRuleNew
              : l10n.calendarCheckRuleEdit,
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.checkRuleDone,
            semanticsHint: problem == null ? null : readBack,
            onPressed: problem == null ? _done : null,
          ),
        ),
        Flexible(
          child: _hairline.watch(
            child: SingleChildScrollView(
              controller: _scroll,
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
                  FormSectionLabel(text: l10n.calendarCheckRuleCountedSection),
                  FormRowGroup(
                    children: [
                      _buildCategories(
                        l10n,
                        labels.categoriesValue(rule),
                        error: problem == CheckRuleProblem.needsCategory,
                      ),
                      FormEntryRow(
                        glyph: Icons.filter_alt_outlined,
                        controller: _contains,
                        hint: l10n.calendarCheckContainsHint,
                        maxLength: CheckMetrics.containsMaxLength,
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.checkRuleContains,
                      ),
                      CheckSizedRow(
                        dividerIndent: FormMetrics.dividerIndentGlyph,
                        candidates: _countCandidatesFor(l10n),
                        child: _buildMeasure(l10n, _measure, live: true),
                      ),
                      _buildNumber(l10n, labels, problem),
                    ],
                  ),
                  FormSectionLabel(text: l10n.calendarCheckTargetSection),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormChipRow(
                        indented: false,
                        chips: [
                          FormChip(
                            label: l10n.categoryGoalTypeAtLeast,
                            selected: _comparison == CheckComparison.atLeast,
                            identifier: SemanticsIds.checkRuleAtLeast,
                            onTap: () => setState(
                              () => _comparison = CheckComparison.atLeast,
                            ),
                          ),
                          FormChip(
                            label: l10n.categoryGoalTypeAtMost,
                            selected: _comparison == CheckComparison.atMost,
                            identifier: SemanticsIds.checkRuleAtMost,
                            onTap: () => setState(
                              () => _comparison = CheckComparison.atMost,
                            ),
                          ),
                        ],
                      ),
                      _buildTarget(l10n),
                    ],
                  ),
                  KeyedSubtree(
                    key: _readBackKey,
                    child: FormCaptionSlot(
                      candidates: _readBackCandidatesFor(l10n, labels),
                      child: Semantics(
                        liveRegion:
                            _spoken(readBack, error: error, asking: asking)
                            ? true
                            : null,
                        identifier: SemanticsIds.checkRuleReadBack,
                        child: _buildReadBack(
                          readBack,
                          error: error,
                          live: true,
                        ),
                      ),
                    ),
                  ),
                  if (widget.initial != null) ...[
                    const SizedBox(height: RowMetrics.groupGap),
                    FormRowGroup(
                      trailingGap: false,
                      children: [
                        FormActionRow(
                          glyph: Icons.delete_outline_rounded,
                          label: l10n.calendarCheckRuleRemove,
                          destructive: true,
                          identifier: SemanticsIds.checkRuleRemove,
                          onTap: widget.canRemove
                              ? () {
                                  _blur();
                                  Navigator.of(
                                    context,
                                  ).pop(const CheckRuleRemoved());
                                }
                              : null,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Whether the read-back is a live region in this build (BT): while it
  /// names a problem, and for the first sentence after one until that
  /// sentence changes — so a screen reader hears a problem come and go,
  /// never each digit. The ask of an emptied target is never spoken and
  /// does not end a problem's turn. Kept across builds, because it depends
  /// on what was shown before, which the rule does not hold.
  bool _spoken(String text, {required bool error, required bool asking}) {
    if (error) {
      _problemShown = true;
      _clearedSentence = null;
      return true;
    }
    if (asking) return false;
    if (_problemShown) {
      _problemShown = false;
      _clearedSentence = text;
    } else if (text != _clearedSentence) {
      _clearedSentence = null;
    }
    return _clearedSentence != null;
  }

  /// Every sentence at its widest and every problem, built again only for
  /// what they read — the number on show, the locale, the catalogue, the
  /// period — never per keystroke: they sort every category's name and
  /// lay out some thirty captions (SC8). The same widgets handed back are
  /// not rebuilt.
  List<Widget> _readBackCandidatesFor(
    AppLocalizations l10n,
    CheckLabels labels,
  ) {
    final key = (
      _number,
      l10n.localeName,
      CalendarCategories.revision,
      widget.period,
    );
    if (key != _readBackFor) {
      _readBackFor = key;
      _readBackCandidates = [
        for (final text in _sentenceTemplates(
          l10n,
          labels,
          _categoriesTemplate(l10n),
        ))
          _buildReadBack(text, error: false),
        for (final each in CheckRuleProblem.values)
          _buildReadBack(labels.ruleProblem(each, widget.period), error: true),
      ];
    }
    return _readBackCandidates;
  }

  /// The Count row's every answer, which read only the locale.
  List<Widget> _countCandidatesFor(AppLocalizations l10n) {
    if (l10n.localeName != _countFor) {
      _countFor = l10n.localeName;
      _countCandidates = [
        for (final measure in CheckMeasure.values)
          _buildMeasure(l10n, measure, live: false),
      ];
    }
    return _countCandidates;
  }

  /// The two longest category names and "+88": the widest categories a pick
  /// can bring into the read-back's sentence.
  String _categoriesTemplate(AppLocalizations l10n) {
    final names = [
      for (final category in CalendarCategories.all)
        if (!category.fromPartner) CalendarCategories.labelOf(category, l10n),
    ]..sort((a, b) => b.length.compareTo(a.length));
    return l10n.calendarCheckCategoriesMore(
      names.take(2).join(', '),
      int.parse(ReportMetrics.goalTemplateDigit * _moreTemplateDigits),
    );
  }

  /// Every sentence the read-back can say at its widest: each measure, each
  /// comparison and each use of the number on show, at the widest target,
  /// under the categories' template and a filter clipped in full (sheets
  /// §3.4).
  List<String> _sentenceTemplates(
    AppLocalizations l10n,
    CheckLabels labels,
    String categoriesTemplate,
  ) {
    final every = l10n.calendarCheckEveryCategory;
    final filter = 'n' * (CheckMetrics.containsSentenceChars + 1);
    final widest = num.parse(CheckMetrics.targetTemplate);
    final number = _number ?? const CheckNumber();
    String sentence(CheckRule rule) {
      // A rule of every category starts with those words; the template
      // takes their place.
      final whole = labels.sentenceWithPeriod(rule, widget.period);
      return '$categoriesTemplate${whole.substring(every.length)}';
    }

    return [
      for (final comparison in CheckComparison.values) ...[
        for (final measure in CheckMeasure.values)
          if (measure != CheckMeasure.number)
            sentence(
              CheckRule(
                measure: measure,
                comparison: comparison,
                target: measure == CheckMeasure.hours
                    ? widest
                    : CheckMetrics.targetMax,
                contains: filter,
              ),
            ),
        for (final use in CheckNumberUse.values)
          sentence(
            CheckRule(
              measure: CheckMeasure.number,
              comparison: comparison,
              target: _isTimes(use) ? CheckMetrics.targetMax : widest,
              contains: filter,
              number: number.copyWith(use: use, threshold: widest),
            ),
          ),
      ],
    ];
  }

  /// The candidates are capped, so the reserve stays three lines; the [live]
  /// sentence is not, so one the reserve did not foresee grows the slot
  /// rather than end in an ellipsis — only Remove sits below it.
  Widget _buildReadBack(
    String text, {
    required bool error,
    bool live = false,
  }) => FormCaption(
    text: text,
    error: error,
    padding: FormMetrics.groupCaptionPadding,
    maxLines: live ? null : CheckMetrics.readBackMaxLines,
  );

  /// Sized by its own value: it changes only when the category picker
  /// returns, never under the finger (BP). [error] marks the row the
  /// read-back's problem names; the words still carry it.
  Widget _buildCategories(
    AppLocalizations l10n,
    String value, {
    required bool error,
  }) => FormPickerRow(
    glyph: Icons.category_rounded,
    label: l10n.calendarCategories,
    value: value,
    valueColor: error ? Theme.of(context).colorScheme.error : null,
    identifier: SemanticsIds.checkRuleCategories,
    onTap: () => _pickCategories(l10n),
  );

  /// The Count row's short value (G).
  String _measureValue(AppLocalizations l10n, CheckMeasure measure) =>
      switch (measure) {
        CheckMeasure.times => l10n.datePickerRepeatTimes,
        CheckMeasure.days => l10n.eventAlertUnitDays,
        CheckMeasure.hours => l10n.eventAlertUnitHours,
        CheckMeasure.minutes => l10n.eventAlertUnitMinutes,
        CheckMeasure.missed => l10n.reportTileMissed,
        CheckMeasure.tasks => l10n.calendarCheckMeasureTasks,
        CheckMeasure.number => l10n.calendarCheckMeasureNumber,
      };

  /// The Count menu's item, which may say more than the value (G).
  String _measureItem(AppLocalizations l10n, CheckMeasure measure) =>
      switch (measure) {
        CheckMeasure.missed => l10n.calendarCheckMeasureMissedItem,
        CheckMeasure.number => l10n.calendarCheckMeasureNumberItem,
        _ => _measureValue(l10n, measure),
      };

  Widget _buildMeasure(
    AppLocalizations l10n,
    CheckMeasure measure, {
    required bool live,
  }) => FormMenuRow<CheckMeasure>(
    glyph: Icons.functions_rounded,
    label: l10n.calendarCheckCount,
    value: _measureValue(l10n, measure),
    // Every answer decides beside or under the label together, so a short
    // one never sits one line high in the sizer's two-line slot (BO).
    valueTemplates: [
      for (final each in CheckMeasure.values) _measureValue(l10n, each),
    ],
    selected: measure,
    menuWidth: FormMetrics.menuWidth,
    identifier: live ? SemanticsIds.checkRuleMeasure : null,
    items: [
      for (final item in CheckMeasure.values)
        FormMenuItem(
          value: item,
          label: _measureItem(l10n, item),
          identifier: SemanticsIds.checkRuleMeasureItem(item.name),
        ),
    ],
    onSelected: live ? _selectMeasure : null,
  );

  /// Sized by its own value, as Categories is: it changes only when the
  /// number sheet returns (BP). Red while the read-back names the number —
  /// none set, or its own problem — which happens only while it is enabled.
  Widget _buildNumber(
    AppLocalizations l10n,
    CheckLabels labels,
    CheckRuleProblem? problem,
  ) {
    final number = _number;
    final enabled = _measure == CheckMeasure.number;
    final error =
        enabled &&
        switch (problem) {
          CheckRuleProblem.numberMissing ||
          CheckRuleProblem.labelEmpty ||
          CheckRuleProblem.patternEmpty ||
          CheckRuleProblem.patternTooLong ||
          CheckRuleProblem.patternInvalid ||
          CheckRuleProblem.patternTooSlow ||
          CheckRuleProblem.patternRanOut => true,
          _ => false,
        };
    return FormPickerRow(
      glyph: Icons.numbers_rounded,
      label: l10n.calendarCheckNumber,
      value: number == null
          ? l10n.calendarCheckNumberNotSet
          : labels.numberPart(number),
      valueColor: error ? Theme.of(context).colorScheme.error : null,
      enabled: enabled,
      identifier: SemanticsIds.checkRuleNumber,
      onTap: _pickNumber,
    );
  }

  String _unit(AppLocalizations l10n, CheckMeasure measure) =>
      switch (measure) {
        CheckMeasure.times => l10n.datePickerRepeatTimes,
        CheckMeasure.days => l10n.eventAlertUnitDays,
        CheckMeasure.hours => l10n.eventAlertUnitHours,
        CheckMeasure.minutes => l10n.eventAlertUnitMinutes,
        CheckMeasure.missed => l10n.reportTileMissed,
        CheckMeasure.tasks => l10n.reportTileTasks,
        CheckMeasure.number =>
          _isTimes(_number?.use)
              ? l10n.datePickerRepeatTimes
              : l10n.calendarCheckUnitValue,
      };

  Widget _buildTarget(AppLocalizations l10n) {
    final value = _targetValue ?? _lastTarget;
    final step = _stepSize;
    return FormStepperRow(
      label: _unit(l10n, _measure),
      // Every unit decides beside or stacked, so the buttons stay put on a
      // change of measure.
      widestLabel: [
        for (final measure in CheckMeasure.values) _unit(l10n, measure),
        l10n.calendarCheckUnitValue,
      ].join(' '),
      value: _target.text,
      widestValue: CheckMetrics.targetTemplate,
      controller: _target,
      focusNode: _targetFocus,
      maxDigits: CheckMetrics.targetMaxDigits,
      decimals: _decimals(_measure),
      fieldIdentifier: SemanticsIds.checkRuleTarget,
      decrementTooltip: l10n.categoryGoalLess,
      incrementTooltip: l10n.categoryGoalMore,
      decrementIdentifier: SemanticsIds.checkRuleLess,
      incrementIdentifier: SemanticsIds.checkRuleMore,
      onDecrement: value > 0 ? () => _step(-step) : null,
      onIncrement: value < _max ? () => _step(step) : null,
    );
  }
}
