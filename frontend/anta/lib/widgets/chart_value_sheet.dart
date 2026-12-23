import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/chart_limits.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/saved_list_name.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_preview.dart';
import '../models/saved_chart.dart';
import '../utils/calendar_check_pattern.dart';
import '../utils/note_chart_numbers.dart';
import 'automation_id.dart';
import 'calendar_check_sheet_parts.dart' show CheckKeyboardReveal;
import 'charts/chart_words.dart' show ChartNumbers, chartPatternProblemText;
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
/// in the key or the leave-out phrases (`dates.md` §4) and at once on a mode
/// or a fold change.
class ChartValueSheet extends StatefulWidget {
  /// The value to edit, or null for a new one.
  final ChartSeries? initial;

  /// The slots the chart's other values draw in (L28): dimmed in place, and
  /// a new value takes the first slot outside them.
  final Set<int> takenSlots;

  /// The chart's notes and date format, as the setup holds them now.
  final NotesChartSource source;

  final ChartPreviewReader readPreview;

  /// The chart's grouping as the setup holds it now: the fold row names a
  /// week or a month where the chart folds one (§14). The preview stays
  /// daily (DF).
  final ChartBucket bucket;

  const ChartValueSheet({
    super.key,
    required this.initial,
    required this.takenSlots,
    required this.source,
    required this.readPreview,
    this.bucket = ChartBucket.day,
  });

  static Future<ChartSeries?> show(
    BuildContext context, {
    required ChartSeries? initial,
    Set<int> takenSlots = const {},
    required NotesChartSource source,
    required ChartPreviewReader readPreview,
    ChartBucket bucket = ChartBucket.day,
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
          bucket: bucket,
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
  late final TextEditingController _skip;
  final FocusNode _keyFocus = FocusNode();
  final FocusNode _skipFocus = FocusNode();
  final GlobalKey _keyRow = GlobalKey();
  final GlobalKey _skipRow = GlobalKey();
  final GlobalKey _previewBox = GlobalKey();
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  late ChartSeriesMode _mode;
  late ChartFold _fold;
  late int _colour;

  /// The key the other mode holds while this one is on show, so a switch
  /// and back finds what was typed in each; a pattern left blank starts
  /// from the label (AU).
  String _otherKey = '';

  /// The key's text as last seen: a caret move or a composing change fires
  /// the controller without changing it, and must not read the notes.
  String _keySeen = '';

  /// The leave-out phrases' text as last seen, for the same reason.
  String _skipSeen = '';

  /// What stops the key from running as a pattern, judged once per change
  /// of the mode or the key by an uncached compile: the checks' program
  /// cache keeps their own patterns, never a chart's prefixes (§4.4).
  CheckPatternProblem? _problem;

  /// The goal as the field first showed it: while it reads the same, Done
  /// hands back the stored goal exactly, never a rounded copy of it.
  late final String _goalShownAtOpen;

  /// The draft as the sheet opened, its text trimmed: Done on an untouched
  /// value hands back the value itself, so the setup is not made dirty.
  late final ChartSeries _openedAs;

  /// The last answer drawn, null until the first lands; a later read keeps
  /// it on show until its own answer replaces it (L25).
  ChartPreview? _shown;

  /// Bumped by every read and every keystroke in the key, so an answer that
  /// lands after either is dropped.
  int _request = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _key = TextEditingController(text: initial?.key ?? '');
    _goal = TextEditingController();
    _skip = TextEditingController(text: initial?.skip.join(', ') ?? '');
    _mode = initial?.mode ?? ChartSeriesMode.label;
    _fold = initial?.fold ?? ChartFold.last;
    _colour = initial?.colour ?? _firstFreeSlot(widget.takenSlots);
    _keySeen = _key.text;
    _skipSeen = _skip.text;
    _judgeShape();
    _name.addListener(_changed);
    _key.addListener(_onKeyChanged);
    _skip.addListener(_onSkipChanged);
    _keyFocus.addListener(_onKeyFocus);
    _skipFocus.addListener(_onSkipFocus);
  }

  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_opened) {
      // The goal is written in the locale the sheet opens in, so its first
      // look waits for the context.
      _opened = true;
      _goal.text = _goalText(
        widget.initial?.goal,
        AppLocalizations.of(context)!.localeName,
      );
      _goalShownAtOpen = _goal.text;
      _goal.addListener(_changed);
      _openedAs = _draft;
      if (_answerHere() case final answer?) {
        _shown = answer;
      } else {
        _read();
      }
    }
    final skipFocused = _skipFocus.hasFocus;
    _reveal.insetChanged(
      context,
      _keyFocus.hasFocus || skipFocused ? _previewBox : null,
      keep: (skipFocused ? _skipRow : _keyRow).currentContext,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _key.dispose();
    _goal.dispose();
    _skip.dispose();
    _keyFocus.dispose();
    _skipFocus.dispose();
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

  /// A stored goal as the field shows it: the app's number format in the
  /// sheet's locale — its decimal mark, at most two decimals, never an
  /// exponent — which the field reads back as the same number (U). Rounded
  /// first, as [ChartNumbers] does, so a goal that shows as nothing opens as
  /// `0` and never as `-0`.
  static String _goalText(num? goal, String locale) {
    if (goal == null || !goal.isFinite) return '';
    final rounded = double.parse(
      goal.toStringAsFixed(ChartMetrics.valueDecimals),
    );
    return (NumberFormat.decimalPattern(locale)
          ..maximumFractionDigits = ChartMetrics.valueDecimals)
        .format(rounded == 0 ? 0 : rounded);
  }

  /// The goal field read as a value in a note is (U, DZ): `10,000` is ten
  /// thousand, `92,5` and `92.5` are 92.5, `-5` is below zero. Null for an
  /// empty field, and for text that reads as no finite number — which holds
  /// Done rather than being dropped while its digits show.
  num? get _goalValue {
    final text = _goal.text.trim();
    if (text == _goalShownAtOpen) return widget.initial?.goal;
    final value = NoteChartNumbers.parse(text);
    if (value == null || !value.isFinite) return null;
    if (value is int) {
      return value.abs() < ChartMetrics.goalWholeLimit
          ? value
          : value.toDouble();
    }
    return value == value.truncateToDouble() &&
            value.abs() < ChartMetrics.goalWholeLimit
        ? value.toInt()
        : value;
  }

  bool get _goalReadable =>
      _goal.text.trim().isEmpty ||
      _goal.text.trim() == _goalShownAtOpen ||
      _goalValue != null;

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
    skip: _skipPhrases(_skip.text),
    unread: widget.initial?.unread ?? const {},
  );

  /// The leave-out field read as phrases: split at its commas, trimmed, the
  /// empty ones and a repeat — case folded — dropped.
  static List<String> _skipPhrases(String text) {
    final seen = <String>{};
    return List.unmodifiable([
      for (final part in text.split(','))
        if (part.trim() case final phrase
            when phrase.isNotEmpty && seen.add(phrase.toLowerCase()))
          phrase,
    ]);
  }

  /// The verdict the reader's guard gives the key's shape, the same words.
  void _judgeShape() {
    final key = _keyText;
    _problem = _mode == ChartSeriesMode.pattern && key.trim().isNotEmpty
        ? CheckPattern.compile(key).problem
        : null;
  }

  /// A pattern that runs out on these notes does not hold Done: that is a
  /// verdict on the notes, not on what was typed, and it may land late.
  bool get _canFinish =>
      _name.text.trim().isNotEmpty &&
      _keyText.trim().isNotEmpty &&
      _problem == null &&
      _goalReadable;

  void _changed() => setState(() {});

  void _onKeyChanged() {
    if (_key.text == _keySeen) return;
    _keySeen = _key.text;
    _request++;
    setState(_judgeShape);
    _debounce?.cancel();
    _debounce = Timer(ChartMetrics.previewDebounce, _read);
  }

  void _onKeyFocus() {
    if (_keyFocus.hasFocus) {
      _reveal.afterFrame(context, _previewBox, keep: _keyRow.currentContext);
    }
  }

  /// As the key: a phrase changes what the preview finds, so the notes are
  /// read again after the same pause.
  void _onSkipChanged() {
    if (_skip.text == _skipSeen) return;
    _skipSeen = _skip.text;
    _request++;
    _debounce?.cancel();
    _debounce = Timer(ChartMetrics.previewDebounce, _read);
  }

  void _onSkipFocus() {
    if (_skipFocus.hasFocus) {
      _reveal.afterFrame(context, _previewBox, keep: _skipRow.currentContext);
    }
  }

  /// The answer that needs no read: nothing for a blank key, the problem of
  /// a pattern that cannot run.
  ChartPreview? _answerHere() {
    if (_keyText.trim().isEmpty) return const ChartPreviewFound();
    if (_problem case final problem?) return ChartPreviewProblem(problem);
    return null;
  }

  /// Asks for the preview of the draft as it stands.
  Future<void> _read() async {
    _debounce?.cancel();
    _debounce = null;
    final request = ++_request;
    var answer = _answerHere();
    if (answer == null) {
      try {
        answer = await widget.readPreview(_draft, widget.source);
      } catch (e, st) {
        debugPrint('[ChartValueSheet] Preview failed: $e\n$st');
        answer = const ChartPreviewFound();
      }
    }
    if (!mounted || request != _request) return;
    setState(() => _shown = answer);
  }

  /// Turns the key to [mode]'s. A pattern never typed starts from the label
  /// as `CheckPattern.seedFrom` writes it — the checks' seed, which reads
  /// what the label read (`kg` still finds `92.5kg`) but for a sign and a
  /// leading full stop, which no check has, and compiles nothing.
  void _setMode(ChartSeriesMode mode) {
    if (mode == _mode) return;
    final leaving = _key.text;
    var next = _otherKey;
    if (mode == ChartSeriesMode.pattern && next.isEmpty) {
      next = CheckPattern.seedFrom(leaving);
    }
    _otherKey = leaving;
    _keySeen = next;
    _key.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() {
      _mode = mode;
      _judgeShape();
    });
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
    final draft = _draft;
    final initial = widget.initial;
    Navigator.of(
      context,
    ).pop(initial != null && draft == _openedAs ? initial : draft);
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
                      // Its hint may take two lines (German at 2.0), and the
                      // row is as tall as the taller of the two. It asks no
                      // room above the caret: the keyboard reveal already
                      // stopped the scroll at the row's top, and the field's
                      // default room moved the sheet on the first keystroke.
                      FormEntryRow(
                        key: _keyRow,
                        glyph: Icons.short_text_rounded,
                        controller: _key,
                        focusNode: _keyFocus,
                        hint: _mode == ChartSeriesMode.label
                            ? l10n.chartLabelHint
                            : l10n.chartPatternHint,
                        hintMaxLines: ChartMetrics.keyHintMaxLines,
                        hintTemplates: [
                          l10n.chartLabelHint,
                          l10n.chartPatternHint,
                        ],
                        scrollPadding: EdgeInsets.zero,
                        maxLength: CheckMetrics.patternMaxLength,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        identifier: SemanticsIds.chartValueKey,
                      ),
                      FormEntryRow(
                        key: _skipRow,
                        glyph: Icons.playlist_remove_rounded,
                        controller: _skip,
                        focusNode: _skipFocus,
                        hint: l10n.chartSkipHint,
                        hintMaxLines: ChartMetrics.keyHintMaxLines,
                        scrollPadding: EdgeInsets.zero,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [_skipFormatter],
                        maxLength: ChartMetrics.skipFieldMaxLength,
                        identifier: SemanticsIds.chartValueSkip,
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
                          ChartPreviewProblem(:final problem) =>
                            chartPatternProblemText(l10n, problem),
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
                        label: switch (widget.bucket) {
                          ChartBucket.day => l10n.chartSeveralADay,
                          ChartBucket.week => l10n.chartSeveralAWeek,
                          ChartBucket.month => l10n.chartSeveralAMonth,
                        },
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

/// Keeps a goal to digits, the two marks a number is written with and the
/// minus that may lead it (DZ): a change that would leave anything else is
/// refused whole. The length is capped here and not by the row, whose cap
/// would count the minus and refuse it in front of a number already at
/// [ChartMetrics.goalMaxLength].
final TextInputFormatter _goalFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  final shape = _goalShape.firstMatch(newValue.text);
  if (shape == null) return oldValue;
  return LengthLimitingTextInputFormatter(
    ChartMetrics.goalMaxLength + shape.group(1)!.length,
  ).formatEditUpdate(oldValue, newValue);
});

final RegExp _goalShape = RegExp(r'^([\-\u2212]?)[\d.,]*$');

/// Refuses a change to the leave-out phrases that would leave more of them
/// than [ChartLimits.maxSkipPhrases], one past
/// [ChartLimits.skipPhraseMaxLength], or more than
/// [ChartMetrics.skipFieldMaxLength] characters (L40): refused whole as
/// typed, so nothing is cut at Done without the person seeing it — and the
/// field's own length limit, which would cut a long paste, never has to.
final TextInputFormatter _skipFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  if (newValue.text.length > ChartMetrics.skipFieldMaxLength) return oldValue;
  var phrases = 0;
  for (final part in newValue.text.split(',')) {
    final phrase = part.trim();
    if (phrase.isEmpty) continue;
    if (phrase.length > ChartLimits.skipPhraseMaxLength) return oldValue;
    phrases++;
  }
  return phrases > ChartLimits.maxSkipPhrases ? oldValue : newValue;
});

/// Found in your notes (L25): five reading rows and a count slot of two
/// lines — three from `ChartMetrics.previewCountLargeFrom` — in a box of one
/// height per scale. The rows and the slot are always laid out; nothing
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
    final countLines =
        scaler.scale(FormMetrics.captionSize) / FormMetrics.captionSize >=
            ChartMetrics.previewCountLargeFrom
        ? ChartMetrics.previewCountLinesLarge
        : ChartMetrics.previewCountLines;
    final found = shown is ChartPreviewFound
        ? shown! as ChartPreviewFound
        : const ChartPreviewFound();
    final readings = found.readings;
    final showsRows = readings.isNotEmpty;
    final day = DateFormat.yMMMd(l10n.localeName);
    final number = ChartNumbers(l10n.localeName);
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
    // Only the parts that are not zero: with no reading found, what lines
    // without a date and values after today there were is the one account
    // of why. The space before each dot does not break, so no line of the
    // count starts with one.
    final count = [
      if (found.values > 0) l10n.chartPreviewValues(found.values),
      if (found.undated > 0) l10n.chartPreviewNoDate(found.undated),
      if (found.afterToday > 0) l10n.chartPreviewAfterToday(found.afterToday),
      if (found.skipped > 0) l10n.chartPreviewSkipped(found.skipped),
    ].join(' · ');
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < ChartLimits.previewRows; i++)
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
                          number.value(readings[i].value),
                          style: valueStyle,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  )
                : null,
          ),
      ],
    );
    Widget kept(bool visible, Widget child) => Visibility(
      visible: visible,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: child,
    );
    // The first read and a problem cover the whole box; nothing found
    // covers only the rows, so the count still says what was passed over.
    final Widget? over = switch (shown) {
      null => const SizedBox.square(
        dimension: FormMetrics.rowBusyIndicatorSize,
        child: CircularProgressIndicator(
          strokeWidth: FormMetrics.rowBusyIndicatorStroke,
        ),
      ),
      ChartPreviewProblem() => Semantics(
        liveRegion: true,
        child: Text(
          problemText ?? '',
          textAlign: TextAlign.center,
          style: captionStyle.copyWith(color: colorScheme.error),
        ),
      ),
      ChartPreviewFound() => null,
    };
    final nothing = over == null && !showsRows;
    final box = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            kept(over == null && !nothing, rows),
            if (nothing)
              Positioned.fill(
                child: Center(
                  child: Text(
                    l10n.chartNothingFound,
                    textAlign: TextAlign.center,
                    style: FormLabelValue.labelStyle(
                      colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ChartMetrics.previewCountGap),
        kept(
          over == null,
          SizedBox(
            height: captionLine * countLines,
            child: Text(
              count,
              style: captionStyle,
              maxLines: countLines,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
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
          Padding(padding: padding, child: box),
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
        for (var slot = 0; slot < ChartSeries.colourSlots; slot++)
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
      dimension: ChartMetrics.swatchTargetSize,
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
