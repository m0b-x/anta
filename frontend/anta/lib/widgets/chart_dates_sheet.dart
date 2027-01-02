import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/chart_limits.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../utils/note_chart_date_format.dart';
import 'calendar_check_sheet_parts.dart' show CheckKeyboardReveal;
import 'charts/chart_words.dart' show chartDateProblemText, chartDatesExample;
import 'form_rows.dart';

/// How a chart's dates are written (`docs/note-charts-specs/dates.md` §3):
/// any date with a year, one of the seven premade formats, or one the person
/// types — each shown as the example day it writes, with how many dates of
/// the chart's notes are written that way.
///
/// A sub-sheet: a tap selects, Done hands back the choice, and ✕, the
/// barrier and back hand back `null` (L31). Nothing moves while the counts
/// land or a format is typed: every caption stands in a slot as tall as all
/// it may say.
class ChartDatesSheet extends StatefulWidget {
  /// The chart's format as stored: null for Any date (L43).
  final String? dates;

  /// The premade formats' counts, keyed by the format; null when the chart
  /// has no notes to count in.
  final Future<Map<String, int>>? counts;

  /// The day the examples are written from (BY).
  final DateTime today;

  const ChartDatesSheet({
    super.key,
    required this.dates,
    required this.counts,
    required this.today,
  });

  /// `(dates: null)` is Any date; `null` is a cancel. [anchor] is
  /// [showFormSheet]'s: the row whose format it is. [today] is for tests.
  static Future<({String? dates})?> show(
    BuildContext context, {
    BuildContext? anchor,
    required String? dates,
    required Future<Map<String, int>>? counts,
    DateTime? today,
  }) {
    // Made before the route is built and awaited only from the sheet's
    // first frame: a failure in between would reach the zone uncaught. The
    // sheet's own await still sees it and reads Not counted.
    counts?.ignore();
    return showFormSheet<({String? dates})>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      // Opened from the setup while it may still be settling.
      builder: (_) => FormSheetSemanticsRefresh(
        child: ChartDatesSheet(
          dates: dates,
          counts: counts,
          today: today ?? DateTime.now(),
        ),
      ),
    );
  }

  @override
  State<ChartDatesSheet> createState() => _ChartDatesSheetState();
}

class _ChartDatesSheetState extends State<ChartDatesSheet> {
  /// The choices by number: Any date, the premade formats in their order,
  /// then Custom.
  static const int _any = -1;
  static final int _custom = NoteChartDateFormat.premade.length;

  static final List<NoteChartDateFormat> _premade = [
    for (final format in NoteChartDateFormat.premade)
      NoteChartDateFormat.compile(format).format!,
  ];

  late final TextEditingController _field;
  final FocusNode _fieldFocus = FocusNode();
  final GlobalKey _fieldRow = GlobalKey();
  final GlobalKey _help = GlobalKey();
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  late int _choice;

  /// What the sheet opened on, by which a popover tells a format that was
  /// touched from one that was only looked at.
  late final (int, String) _opened;

  /// The custom field compiled as it reads now, once per keystroke.
  late CompiledNoteChartDateFormat _compiled;

  Map<String, int>? _counts;
  bool _countFailed = false;

  @override
  void initState() {
    super.initState();
    final dates = widget.dates;
    final premade = dates == null
        ? -1
        : NoteChartDateFormat.premade.indexOf(dates);
    _choice = dates == null
        ? _any
        : premade >= 0
        ? premade
        : _custom;
    _field = TextEditingController(text: _choice == _custom ? dates : '');
    _opened = (_choice, _field.text);
    _compiled = NoteChartDateFormat.compile(_field.text);
    _field.addListener(_onFieldChanged);
    _fieldFocus.addListener(_onFieldFocus);
    _count();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reveal.insetChanged(
      context,
      _fieldFocus.hasFocus ? _help : null,
      keep: _fieldRow.currentContext,
    );
  }

  @override
  void dispose() {
    _field.dispose();
    _fieldFocus.dispose();
    _hairline.dispose();
    _reveal.dispose();
    super.dispose();
  }

  /// Awaited once; an answer after the sheet closed is dropped.
  Future<void> _count() async {
    final counts = widget.counts;
    if (counts == null) return;
    try {
      final answer = await counts;
      if (!mounted) return;
      setState(() => _counts = answer);
    } catch (e, st) {
      debugPrint('[ChartDatesSheet] Dates not counted: $e\n$st');
      if (!mounted) return;
      setState(() => _countFailed = true);
    }
  }

  void _onFieldChanged() {
    final compiled = NoteChartDateFormat.compile(_field.text);
    if (compiled.format?.source == _compiled.format?.source &&
        compiled.problem == _compiled.problem) {
      return;
    }
    setState(() => _compiled = compiled);
  }

  void _onFieldFocus() {
    if (!_fieldFocus.hasFocus) return;
    if (_choice != _custom) setState(() => _choice = _custom);
    _reveal.afterFrame(context, _help, keep: _fieldRow.currentContext);
  }

  void _choose(int choice) {
    _fieldFocus.unfocus();
    if (choice != _choice) setState(() => _choice = choice);
  }

  void _chooseCustom() {
    if (_choice != _custom) setState(() => _choice = _custom);
    _fieldFocus.requestFocus();
  }

  bool get _canFinish => _choice != _custom || _compiled.format != null;

  void _done() {
    if (!_canFinish) return;
    final String? dates;
    if (_choice == _any) {
      dates = null;
    } else if (_choice == _custom) {
      dates = _compiled.format!.source;
    } else {
      dates = NoteChartDateFormat.premade[_choice];
    }
    Navigator.of(context).pop((dates: dates));
  }

  String _countText(AppLocalizations l10n, String format) {
    if (widget.counts == null) return l10n.chartDatesNoNotes;
    if (_countFailed) return l10n.chartDatesNotCounted;
    final counts = _counts;
    if (counts == null) return l10n.chartDatesCounting;
    return l10n.chartDatesFound(counts[format] ?? 0);
  }

  /// The example slot's line: what the typed format writes, or why it
  /// writes nothing.
  Widget _buildExample(AppLocalizations l10n, ColorScheme colorScheme) {
    final problem = _compiled.problem;
    final List<Widget> candidates = [
      for (final each in NoteChartDateProblem.values)
        FormCaption(text: chartDateProblemText(l10n, each)),
    ];
    final Widget shown;
    if (_compiled.format case final format?) {
      final example = chartDatesExample(format, l10n.localeName, widget.today);
      final sentence = l10n.chartDatesCustomExample(example);
      candidates.add(FormCaption(text: sentence));
      shown = FormCaption(
        text: sentence,
        span: chartDatesSampleSpan(sentence, example, colorScheme.onSurface),
      );
    } else {
      // Empty is no fault, so it stays the caption's grey; a problem is red
      // only while Custom is what Done would hand back.
      shown = Semantics(
        liveRegion: true,
        child: FormCaption(
          text: chartDateProblemText(l10n, problem!),
          error: problem != NoteChartDateProblem.empty && _choice == _custom,
        ),
      );
    }
    return Padding(
      padding: FormMetrics.groupCaptionPadding,
      child: Semantics(
        identifier: SemanticsIds.chartDatesCustomExample,
        child: FormCaptionSlot(candidates: candidates, child: shown),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FormPopoverName(
    title: AppLocalizations.of(context)!.chartDates,
    child: FormPopoverDraft(
      primaryAction: () => _canFinish ? _done : null,
      isClean: () => (_choice, _field.text) == _opened,
      child: _buildSheet(context),
    ),
  );

  Widget _buildSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final countTemplates = [
      l10n.chartDatesCounting,
      l10n.chartDatesNoNotes,
      l10n.chartDatesNotCounted,
      for (final count in const [0, 1, 3, 20, ChartMetrics.datesCountTemplate])
        l10n.chartDatesFound(count),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.chartDatesClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.chartDates,
          // `Datumsformat` and `Formatul datei` beside ✕ and Done at 2.0
          // would be cut.
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.chartDatesDone,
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
                  FormSectionLabel(text: l10n.chartDatesWrittenAs),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormCheckRow(
                        label: l10n.chartDatesAny,
                        caption: l10n.chartDatesAnyCaption,
                        exclusive: true,
                        checked: _choice == _any,
                        onChanged: (_) => _choose(_any),
                        identifier: SemanticsIds.chartDatesAny,
                      ),
                      for (var i = 0; i < _premade.length; i++)
                        FormCheckRow(
                          label: chartDatesExample(
                            _premade[i],
                            l10n.localeName,
                            widget.today,
                          ),
                          caption: _countText(
                            l10n,
                            NoteChartDateFormat.premade[i],
                          ),
                          captionTemplates: countTemplates,
                          exclusive: true,
                          checked: _choice == i,
                          onChanged: (_) => _choose(i),
                          identifier: SemanticsIds.chartDatesPremade(i),
                        ),
                      FormCheckRow(
                        label: l10n.chartDatesCustom,
                        exclusive: true,
                        checked: _choice == _custom,
                        onChanged: (_) => _chooseCustom(),
                        identifier: SemanticsIds.chartDatesCustom,
                      ),
                      FormEntryRow(
                        key: _fieldRow,
                        glyph: Icons.edit_calendar_outlined,
                        controller: _field,
                        focusNode: _fieldFocus,
                        hint: l10n.chartDatesCustomHint,
                        hintMaxLines: ChartMetrics.keyHintMaxLines,
                        maxLength: ChartLimits.dateFormatMaxLength,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        scrollPadding: EdgeInsets.zero,
                        identifier: SemanticsIds.chartDatesCustomField,
                      ),
                    ],
                  ),
                  _buildExample(l10n, colorScheme),
                  FormCaption(
                    key: _help,
                    text: l10n.chartDatesLetters,
                    padding: const EdgeInsets.fromLTRB(
                      RowMetrics.sectionLabelInset,
                      ChartMetrics.datesHelpGap,
                      RowMetrics.sectionLabelInset,
                      0,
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

/// [sentence] with its [sample] in [ink] and the rest in the caption's
/// grey — the Dates sheet's example and the setup's hint line (L39) — or
/// null, the plain sentence, when the words do not hold the sample as
/// written. The sample is w500 as well: in dark its ink stands at 1.32:1 to
/// the caption's grey, too close to tell by colour alone.
InlineSpan? chartDatesSampleSpan(String sentence, String sample, Color ink) {
  final at = sentence.indexOf(sample);
  if (at < 0) return null;
  return TextSpan(
    children: [
      TextSpan(text: sentence.substring(0, at)),
      TextSpan(
        text: sample,
        style: TextStyle(color: ink, fontWeight: FontWeight.w500),
      ),
      TextSpan(text: sentence.substring(at + sample.length)),
    ],
  );
}
