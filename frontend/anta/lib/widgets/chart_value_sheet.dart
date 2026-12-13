import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/saved_list_name.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_preview.dart';
import '../models/saved_chart.dart';
import '../utils/calendar_check_pattern.dart';
import 'automation_id.dart';
import 'calendar_check_sheet_parts.dart' show CheckKeyboardReveal;
import 'charts/series_plot_painters.dart' show SeriesPlotInks;
import 'form_rows.dart';

/// One value of a chart (`docs/note-charts-specs/sheets.md` §3): its name,
/// how it is found on a line, what a day of several becomes, its goal and
/// its colour — and **Found in your notes**, where a way of writing is
/// tried before it is saved.
///
/// A sub-sheet: content-tall, unguarded, Done hands back the draft and ✕,
/// the barrier and back hand back `null`. It reads no note itself: the
/// preview is [readPreview]'s answer, asked 250 ms after the last keystroke
/// in the key and at once on a mode or a fold change.
class ChartValueSheet extends StatefulWidget {
  /// The value to edit, or null for a new one.
  final ChartSeries? initial;

  /// The slots the chart's other values draw in (L28): dimmed in place, and
  /// a new value takes the first slot outside them.
  final Set<int> takenSlots;

  /// The chart's notes and date order, as the setup holds them now.
  final NotesChartSource source;

  final ChartPreviewReader readPreview;

  const ChartValueSheet({
    super.key,
    required this.initial,
    required this.takenSlots,
    required this.source,
    required this.readPreview,
  });

  static Future<ChartSeries?> show(
    BuildContext context, {
    required ChartSeries? initial,
    Set<int> takenSlots = const {},
    required NotesChartSource source,
    required ChartPreviewReader readPreview,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<ChartSeries>(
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
        child: ChartValueSheet(
          initial: initial,
          takenSlots: takenSlots,
          source: source,
          readPreview: readPreview,
        ),
      ),
    );
  }

  @override
  State<ChartValueSheet> createState() => _ChartValueSheetState();
}

class _ChartValueSheetState extends State<ChartValueSheet> {
  late final TextEditingController _name;
  late final TextEditingController _key;
  late final TextEditingController _goal;
  final FocusNode _keyFocus = FocusNode();
  final GlobalKey _keyRow = GlobalKey();
  final GlobalKey _previewBox = GlobalKey();
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  late ChartSeriesMode _mode;
  late ChartFold _fold;
  late int _colour;

  /// The last answer drawn, null until the first lands; a later read keeps
  /// it on show until its own answer replaces it (L25).
  ChartPreview? _shown;

  /// The mode and key [_shown] answered, so a problem holds Done only while
  /// the key it was found in is still the one typed.
  (ChartSeriesMode, String)? _shownFor;

  /// Bumped by every read, so an answer that lands after a newer read was
  /// asked is dropped.
  int _request = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _key = TextEditingController(text: initial?.key ?? '');
    _goal = TextEditingController(text: _goalText(initial?.goal));
    _mode = initial?.mode ?? ChartSeriesMode.label;
    _fold = initial?.fold ?? ChartFold.last;
    _colour = initial?.colour ?? _firstFreeSlot(widget.takenSlots);
    _name.addListener(_changed);
    _goal.addListener(_changed);
    _key.addListener(_onKeyChanged);
    _keyFocus.addListener(_onKeyFocus);
    final draft = _draft;
    if (_answerHere(draft) case final answer?) {
      _shown = answer;
      _shownFor = (draft.mode, draft.key);
    } else {
      _read();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reveal.insetChanged(
      context,
      _keyFocus.hasFocus ? _previewBox : null,
      keep: _keyRow.currentContext,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _key.dispose();
    _goal.dispose();
    _keyFocus.dispose();
    _hairline.dispose();
    _reveal.dispose();
    super.dispose();
  }

  static int _firstFreeSlot(Set<int> taken) {
    for (var slot = 0; slot < ChartSeries.colourSlots; slot++) {
      if (!taken.contains(slot)) return slot;
    }
    return 0;
  }

  /// A stored goal as the field shows it: a whole number without its `.0`.
  static String _goalText(num? goal) {
    if (goal == null) return '';
    return goal == goal.truncate() ? '${goal.truncate()}' : '$goal';
  }

  /// The goal field read as a number; empty, or a lone sign or separator,
  /// is no goal.
  num? get _goalValue {
    final value = double.tryParse(_goal.text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite) return null;
    return value == value.truncateToDouble() ? value.toInt() : value;
  }

  /// A label is matched as a word, so the white space around it is no part
  /// of it; a pattern is the owner's expression to the character.
  String get _keyText =>
      _mode == ChartSeriesMode.label ? _key.text.trim() : _key.text;

  ChartSeries get _draft => ChartSeries(
    name: _name.text.trim(),
    mode: _mode,
    key: _keyText,
    fold: _fold,
    goal: _goalValue,
    colour: _colour,
  );

  /// What stops the pattern from running, judged on its shape as typed —
  /// the same verdict the reader's guard gives it.
  CheckPatternProblem? get _shapeProblem =>
      _mode == ChartSeriesMode.pattern && _keyText.trim().isNotEmpty
      ? CheckPattern.problemOf(_keyText)
      : null;

  bool get _canFinish {
    if (_name.text.trim().isEmpty || _keyText.trim().isEmpty) return false;
    if (_shapeProblem != null) return false;
    return !(_shown is ChartPreviewProblem && _shownFor == (_mode, _keyText));
  }

  void _changed() => setState(() {});

  void _onKeyChanged() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(ChartMetrics.previewDebounce, _read);
  }

  void _onKeyFocus() {
    if (_keyFocus.hasFocus) {
      _reveal.afterFrame(context, _previewBox, keep: _keyRow.currentContext);
    }
  }

  /// The answer for [draft] that needs no read: nothing for a blank key,
  /// the problem of a pattern that cannot run.
  ChartPreview? _answerHere(ChartSeries draft) {
    if (draft.key.trim().isEmpty) return const ChartPreviewFound();
    if (_shapeProblem case final problem?) return ChartPreviewProblem(problem);
    return null;
  }

  /// Asks for the preview of the draft as it stands.
  Future<void> _read() async {
    _debounce?.cancel();
    _debounce = null;
    final request = ++_request;
    final draft = _draft;
    final asked = (draft.mode, draft.key);
    var answer = _answerHere(draft);
    if (answer == null) {
      try {
        answer = await widget.readPreview(draft, widget.source);
      } catch (e, st) {
        debugPrint('[ChartValueSheet] Preview failed: $e\n$st');
        answer = const ChartPreviewFound();
      }
    }
    if (!mounted || request != _request) return;
    setState(() {
      _shown = answer;
      _shownFor = asked;
    });
  }

  void _setMode(ChartSeriesMode mode) {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    _read();
  }

  void _setFold(ChartFold fold) {
    if (fold == _fold) return;
    setState(() => _fold = fold);
    _read();
  }

  void _setColour(int slot) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _colour = slot);
  }

  void _done() {
    if (!_canFinish) return;
    Navigator.of(context).pop(_draft);
  }

  static String _modeName(AppLocalizations l10n, ChartSeriesMode mode) =>
      switch (mode) {
        ChartSeriesMode.label => l10n.chartByLabel,
        ChartSeriesMode.pattern => l10n.chartByPattern,
      };

  static String _foldName(AppLocalizations l10n, ChartFold fold) =>
      switch (fold) {
        ChartFold.last => l10n.chartFoldLast,
        ChartFold.average => l10n.chartFoldAverage,
        ChartFold.highest => l10n.chartFoldHighest,
        ChartFold.lowest => l10n.chartFoldLowest,
        ChartFold.total => l10n.chartFoldTotal,
      };

  /// The checks' words for a pattern's problem. Running out of budget is
  /// the checks' "too slow" here (§4.4): their own running-out words name
  /// events, which a chart does not read.
  static String _problemText(
    AppLocalizations l10n,
    CheckPatternProblem problem,
  ) => switch (problem) {
    CheckPatternProblem.empty => l10n.calendarCheckPatternEmpty,
    CheckPatternProblem.tooLong => l10n.calendarCheckPatternTooLong(
      CheckMetrics.patternMaxLength,
    ),
    CheckPatternProblem.invalid => l10n.calendarCheckPatternInvalid,
    CheckPatternProblem.tooSlow ||
    CheckPatternProblem.ranOut => l10n.calendarCheckPatternTooSlow,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.chartValueClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.chartValue,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.chartValueDone,
            onPressed: _canFinish ? _done : null,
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
                  FormRowGroup(
                    children: [
                      FormEntryRow(
                        glyph: Icons.label_outline_rounded,
                        controller: _name,
                        hint: l10n.chartValueNameHint,
                        maxLength: kSavedListNameMaxLength,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        identifier: SemanticsIds.chartValueName,
                      ),
                    ],
                  ),
                  FormRowGroup(
                    children: [
                      FormMenuRow<ChartSeriesMode>(
                        glyph: Icons.manage_search_rounded,
                        label: l10n.chartFoundBy,
                        value: _modeName(l10n, _mode),
                        valueTemplates: [
                          for (final mode in ChartSeriesMode.values)
                            _modeName(l10n, mode),
                        ],
                        selected: _mode,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.chartValueMode,
                        items: [
                          for (final mode in ChartSeriesMode.values)
                            FormMenuItem(
                              value: mode,
                              label: _modeName(l10n, mode),
                            ),
                        ],
                        onSelected: _setMode,
                      ),
                      FormEntryRow(
                        key: _keyRow,
                        glyph: Icons.short_text_rounded,
                        controller: _key,
                        focusNode: _keyFocus,
                        hint: _mode == ChartSeriesMode.label
                            ? l10n.chartLabelHint
                            : l10n.chartPatternHint,
                        maxLength: CheckMetrics.patternMaxLength,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.chartValueKey,
                      ),
                    ],
                  ),
                  FormSectionLabel(text: l10n.chartFoundInNotes),
                  FormRowGroup(
                    children: [
                      _PreviewBox(
                        key: _previewBox,
                        shown: _shown,
                        problemText: switch (_shown) {
                          ChartPreviewProblem(:final problem) => _problemText(
                            l10n,
                            problem,
                          ),
                          _ => null,
                        },
                      ),
                    ],
                  ),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormMenuRow<ChartFold>(
                        glyph: Icons.functions_rounded,
                        label: l10n.chartSeveralADay,
                        value: _foldName(l10n, _fold),
                        valueTemplates: [
                          for (final fold in ChartFold.values)
                            _foldName(l10n, fold),
                        ],
                        selected: _fold,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.chartValueFold,
                        items: [
                          for (final fold in ChartFold.values)
                            FormMenuItem(
                              value: fold,
                              label: _foldName(l10n, fold),
                            ),
                        ],
                        onSelected: _setFold,
                      ),
                      FormEntryRow(
                        glyph: Icons.flag_outlined,
                        controller: _goal,
                        hint: l10n.chartGoal,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                          decimal: true,
                        ),
                        autocorrect: false,
                        inputFormatters: [_goalFormatter],
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.chartValueGoal,
                      ),
                      FormSwatchRow(
                        child: _SlotSwatches(
                          selected: _colour,
                          taken: widget.takenSlots,
                          onSelected: _setColour,
                        ),
                      ),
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
}

/// Keeps a goal to digits, one separator and a leading minus: a change that
/// would leave anything else is refused whole.
final TextInputFormatter _goalFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      _goalShape.hasMatch(newValue.text) ? newValue : oldValue,
);

final RegExp _goalShape = RegExp(r'^-?\d*([.,]\d*)?$');

/// Found in your notes (L25): five reading rows and a two-line count slot in
/// a box of one height. The rows and the slot are always laid out; nothing
/// found, a problem and the first read are drawn over them, so the box is
/// the same height in every state and nothing under it moves when the
/// answer changes.
class _PreviewBox extends StatelessWidget {
  /// The answer on show; null until the first lands.
  final ChartPreview? shown;

  /// [shown]'s problem in words, when it is one.
  final String? problemText;

  const _PreviewBox({super.key, required this.shown, this.problemText});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final labelLine =
        scaler.scale(FormMetrics.labelSize) *
        FormMetrics.labelLineHeight /
        FormMetrics.labelSize;
    final captionLine =
        scaler.scale(FormMetrics.captionSize) *
        FormMetrics.captionLineHeight /
        FormMetrics.captionSize;
    final rowHeight = math.max(
      ChartMetrics.previewRowHeight,
      labelLine + ChartMetrics.previewRowAir,
    );
    final found = shown is ChartPreviewFound
        ? shown! as ChartPreviewFound
        : const ChartPreviewFound();
    final readings = found.readings;
    final showsRows = readings.isNotEmpty;
    final day = DateFormat.yMMMd(l10n.localeName);
    final number = NumberFormat.decimalPattern(l10n.localeName)
      ..maximumFractionDigits = 2;
    final dayStyle = FormLabelValue.labelStyle(colorScheme.onSurface);
    final valueStyle = dayStyle.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final captionStyle = TextStyle(
      fontSize: FormMetrics.captionSize,
      height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
      color: colorScheme.onSurfaceVariant,
    );
    final count = [
      l10n.chartPreviewValues(found.values),
      if (found.undated > 0) l10n.chartPreviewNoDate(found.undated),
      if (found.afterToday > 0) l10n.chartPreviewAfterToday(found.afterToday),
    ].join(' · ');
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < ChartMetrics.previewRows; i++)
          SizedBox(
            height: rowHeight,
            child: i < readings.length
                ? MergeSemantics(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            day.format(readings[i].day),
                            style: dayStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: FormMetrics.gap),
                        Text(
                          number.format(readings[i].value),
                          style: valueStyle,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  )
                : null,
          ),
        const SizedBox(height: ChartMetrics.previewCountGap),
        SizedBox(
          height: captionLine * ChartMetrics.previewCountLines,
          child: Text(
            count,
            style: captionStyle,
            maxLines: ChartMetrics.previewCountLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final Widget? over = switch (shown) {
      null => const SizedBox.square(
        dimension: FormMetrics.rowBusyIndicatorSize,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      ChartPreviewProblem() => Semantics(
        liveRegion: true,
        child: Text(
          problemText ?? '',
          textAlign: TextAlign.center,
          style: captionStyle.copyWith(color: colorScheme.error),
        ),
      ),
      ChartPreviewFound() when !showsRows => Text(
        l10n.chartNothingFound,
        textAlign: TextAlign.center,
        style: FormLabelValue.labelStyle(colorScheme.onSurfaceVariant),
      ),
      ChartPreviewFound() => null,
    };
    const padding = EdgeInsets.fromLTRB(
      ChartMetrics.previewPaddingHorizontal,
      ChartMetrics.previewPaddingTop,
      ChartMetrics.previewPaddingHorizontal,
      ChartMetrics.previewPaddingBottom,
    );
    return Semantics(
      container: true,
      identifier: SemanticsIds.chartValuePreview,
      child: Stack(
        children: [
          Padding(
            padding: padding,
            child: Visibility(
              visible: over == null,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: rows,
            ),
          ),
          if (over != null)
            Positioned.fill(
              child: Padding(
                padding: padding,
                child: Center(child: over),
              ),
            ),
        ],
      ),
    );
  }
}

/// The four ink slots (L28): a circle for slots 1 and 3, a rounded square
/// for 2 and 4, the plot's own shapes. A slot another value holds is dimmed
/// in place and takes no tap; the selected one wears two rings.
class _SlotSwatches extends StatelessWidget {
  final int selected;
  final Set<int> taken;
  final ValueChanged<int> onSelected;

  const _SlotSwatches({
    required this.selected,
    required this.taken,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final inks = SeriesPlotInks.of(colorScheme);
    return Row(
      children: [
        for (var slot = 0; slot < ChartSeries.colourSlots; slot++) ...[
          if (slot > 0) const SizedBox(width: FormMetrics.swatchSpacing),
          _SlotSwatch(
            ink: inks.of(slot),
            ring: colorScheme.onSurface,
            square: slot.isOdd,
            selected: slot == selected,
            enabled: slot == selected || !taken.contains(slot),
            label: l10n.chartColour(slot + 1),
            identifier: SemanticsIds.chartValueColour(slot),
            onTap: () => onSelected(slot),
          ),
        ],
      ],
    );
  }
}

class _SlotSwatch extends StatelessWidget {
  final Color ink;
  final Color ring;
  final bool square;
  final bool selected;
  final bool enabled;
  final String label;
  final String identifier;
  final VoidCallback onTap;

  const _SlotSwatch({
    required this.ink,
    required this.ring,
    required this.square,
    required this.selected,
    required this.enabled,
    required this.label,
    required this.identifier,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const inset = ChartMetrics.swatchRingGap + ChartMetrics.swatchRingWidth;
    BoxDecoration shaped(Color? fill, {BoxBorder? border, double grow = 0}) =>
        BoxDecoration(
          color: fill,
          border: border,
          shape: square ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: square
              ? BorderRadius.circular(ChartMetrics.swatchMarkCorner + grow)
              : null,
        );
    final Widget mark = SizedBox.square(
      dimension: ChartMetrics.swatchMarkSize,
      child: DecoratedBox(decoration: shaped(ink)),
    );
    final Widget drawn = selected
        ? Container(
            width: ChartMetrics.swatchMarkSize + 2 * inset,
            height: ChartMetrics.swatchMarkSize + 2 * inset,
            alignment: Alignment.center,
            decoration: shaped(
              null,
              border: Border.all(
                color: ring,
                width: ChartMetrics.swatchRingWidth,
              ),
              grow: inset,
            ),
            child: mark,
          )
        : mark;
    final target = SizedBox.square(
      dimension: FormMetrics.swatchDiameter,
      child: Center(child: drawn),
    );
    return AutomationId(
      identifier: identifier,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        child: enabled
            ? InkWell(
                onTap: onTap,
                customBorder: square
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          ChartMetrics.swatchMarkCorner + inset,
                        ),
                      )
                    : const CircleBorder(),
                child: target,
              )
            : Opacity(opacity: FormMetrics.disabledOpacity, child: target),
      ),
    );
  }
}
