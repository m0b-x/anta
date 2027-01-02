import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/chart_limits.dart';
import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_note_entry.dart';
import '../models/chart_preview.dart';
import '../models/calendar_appearance.dart';
import '../models/chart_series_data.dart' show chartDayOfDate, chartWindowOf;
import '../models/note_metadata.dart';
import '../models/saved_chart.dart';
import '../utils/note_chart_date_format.dart';
import '../utils/note_chart_reader.dart';
import 'app_dialogs.dart';
import 'automation_id.dart';
import 'calendar_check_sheet_parts.dart' show CheckKeyboardReveal;
import 'chart_dates_sheet.dart';
import 'chart_line_sheet.dart';
import 'chart_timeframe_sheet.dart';
import 'chart_value_sheet.dart';
import 'charts/chart_words.dart'
    show
        ChartNumbers,
        chartBucketLabel,
        chartDatesExample,
        chartKindLabel,
        chartDatesExampleDay,
        chartLaterLabel,
        chartRangeShort,
        chartRangeSpoken,
        chartWindowLabel,
        chartWindowSpoken;
import 'charts/computed_line_sample.dart';
import 'charts/series_plot_painters.dart' show SeriesPlotInks;
import 'form_rows.dart';
import 'own_routes.dart';

/// Offers the person's own notes to add to a chart (M): production passes
/// `showNotePickerDialog(context, ownOnly: true)`, a test a fake.
typedef ChartNotePicker = Future<NoteMetadata?> Function(BuildContext context);

/// How many dates [noteIds] hold in each premade format, keyed by the
/// format (§11, BX): production's is `ChartDataService.dateCounts`.
typedef ChartDateCounter =
    Future<Map<String, int>> Function(List<String> noteIds);

/// The calendar's look, for the Timeframe sheet's week and day picker:
/// production's is `SettingsService.getCalendarAppearance`.
typedef ChartCalendarAppearance = Future<CalendarAppearance> Function();

/// The form a chart is made or changed in (`docs/note-charts-specs/sheets.md`
/// §2, `dates.md` §2, `bars.md` §8, `lines.md` §9): its name, the notes it
/// reads, its values, the lines it works out beside them — a trend over a
/// number of days, flat ones at the average, the median, the lowest and the
/// highest — its reference lines, whether it draws a line or bars and by day,
/// week or month, how its dates are written and the range it opens on.
///
/// Writes nothing and reads no note: it hands back the draft, and the notes'
/// titles, the picker, a value's preview and the dates' counts come in
/// through [show] — the caller owns the one door to the notes. A form sheet
/// on [FormSheetFrame]: leaving asks first once anything differs from what
/// the form opened with.
class ChartSetupSheet extends StatefulWidget {
  /// The chart to edit, or null for a new one. Never a chart this build
  /// cannot read: such a chart can only be deleted (§4.1).
  final SavedChart? initial;

  /// The note a new chart is opened from: the chart reads it and takes its
  /// title as the name, selected so a word replaces it.
  final ({String id, String title})? fromNote;

  final ChartNotesResolver resolveNotes;
  final ChartNotePicker pickNote;
  final ChartPreviewReader readPreview;
  final ChartDateCounter countDates;
  final ChartCalendarAppearance calendarAppearance;

  /// The day the examples and the windows are written from; null reads the
  /// clock each time one is.
  final DateTime? today;

  ChartSetupSheet({
    super.key,
    required this.initial,
    this.fromNote,
    required this.resolveNotes,
    required this.pickNote,
    required this.readPreview,
    required this.countDates,
    required this.calendarAppearance,
    this.today,
  }) : assert(initial?.isReadable ?? true, 'an unreadable chart is not edited'),
       assert(initial == null || fromNote == null, 'an edit or a new chart');

  /// Hands back the chart as the form left it — a new one with the id `''`,
  /// which the store gives when it creates — or `null` when it was left.
  /// [today] is for tests.
  static Future<SavedChart?> show(
    BuildContext context, {
    SavedChart? initial,
    ({String id, String title})? fromNote,
    required ChartNotesResolver resolveNotes,
    required ChartNotePicker pickNote,
    required ChartPreviewReader readPreview,
    required ChartDateCounter countDates,
    required ChartCalendarAppearance calendarAppearance,
    DateTime? today,
  }) {
    return showFormSheet<SavedChart>(
      context,
      kind: FormSheetKind.form,
      // It opens a value's sheet, the note picker and menus over itself.
      builder: (_) => FormSheetSemanticsRefresh(
        child: ChartSetupSheet(
          initial: initial,
          fromNote: fromNote,
          resolveNotes: resolveNotes,
          pickNote: pickNote,
          readPreview: readPreview,
          countDates: countDates,
          calendarAppearance: calendarAppearance,
          today: today,
        ),
      ),
    );
  }

  @override
  State<ChartSetupSheet> createState() => _ChartSetupSheetState();
}

class _ChartSetupSheetState extends State<ChartSetupSheet> {
  late final TextEditingController _name;
  final FormHeaderHairline _hairline = FormHeaderHairline();

  /// What the form opened on; every field it does not edit passes through
  /// from here.
  late final SavedChart _initialDraft;

  late List<String> _noteIds;

  /// The source's date format, null for Any date; the Dates sheet replaces
  /// it, and nothing else does.
  late String? _dates;
  late List<ChartSeries> _series;
  late List<ChartReferenceLine> _lines;
  late ChartKind _kind;
  late ChartBucket _bucket;

  /// The person's choice, kept and saved as chosen while a week or a month
  /// shows the switch off (L72): it returns with Day.
  late bool _average;

  /// The trend's days as typed, which may be no number the chart can hold:
  /// [_averageDays] is what the draft reads.
  late final TextEditingController _days;

  /// The text of [_days] the form was last built for.
  late String _seenDays;
  final FocusNode _daysFocus = FocusNode();
  final GlobalKey _daysRow = GlobalKey();

  /// The days stand halfway down the form, where the keyboard they raise
  /// would cover them.
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  /// The number the field held when it was last left, so the one it took
  /// focus with: what an emptied field goes back to. Never the last one typed
  /// — clearing 30 passes through 3.
  late int _heldDays;
  late Set<ChartStat> _stats;
  late ChartLater _later;
  late ChartRange _range;

  /// The saved window, set exactly while [_range] is custom.
  late ChartSpan? _span;

  /// The notes as the resolver last named them; an id it has not answered
  /// for yet is listed with no title until it does.
  Map<String, ChartNoteEntry> _entries = const {};
  int _resolving = 0;

  bool _leaving = false;
  bool _sheetOpen = false;

  /// What the form has opened over itself, which goes with it.
  final OwnRoutes _own = OwnRoutes();

  /// The row whose Custom… opens the Timeframe sheet, and the three that add:
  /// what a popover stands beside.
  final GlobalKey _rangeRow = GlobalKey();
  final GlobalKey _addNoteRow = GlobalKey();
  final GlobalKey _addValueRow = GlobalKey();
  final GlobalKey _addLineRow = GlobalKey();

  /// The tap of a row that adds, as a row's own `onOpen` makes it.
  static VoidCallback _opens(GlobalKey row, FormRowOpener open) => () {
    final anchor = row.currentContext!;
    settleFormFocus(anchor);
    open(anchor);
  };

  bool get _isEditing => widget.initial != null;

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final note = widget.fromNote;
    // A new chart starts with no computed line (§18 ET), the model's own
    // default. A note's title is cut to the name's limit by whole characters.
    final base =
        widget.initial ??
        SavedChart(
          id: '',
          name: note == null
              ? ''
              : note.title
                    .trim()
                    .characters
                    .take(ChartLimits.nameMaxLength)
                    .toString()
                    .trimRight(),
          source: NotesChartSource(noteIds: [?note?.id]),
          createdAt: DateTime.now(),
        );
    final source = switch (base.source) {
      final NotesChartSource notes => notes,
    };
    // The draft trims the name, so the form opens on a trimmed one: a name
    // stored with a space around it must not make an untouched form dirty.
    _initialDraft = base.copyWith(name: base.name.trim());
    _name = TextEditingController(text: base.name);
    if (note != null) {
      _name.selection = TextSelection(
        baseOffset: 0,
        extentOffset: base.name.length,
      );
      _entries = {note.id: ChartNoteEntry(id: note.id, title: note.title)};
    }
    _noteIds = List.of(source.noteIds);
    _dates = source.dates;
    _series = List.of(base.series);
    _lines = List.of(base.lines);
    _kind = base.kind;
    _bucket = base.bucket;
    _average = base.average;
    _heldDays = base.averageDays;
    _seenDays = '$_heldDays';
    _days = TextEditingController(text: _seenDays)..addListener(_onDaysChanged);
    _daysFocus.addListener(_onDaysFocus);
    _stats = Set.of(base.stats);
    _later = base.later;
    _range = base.range;
    _span = base.span;
    _resolve();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reveal.insetChanged(context, _daysFocus.hasFocus ? _daysRow : null);
  }

  @override
  void dispose() {
    _own.closeAfterFrame();
    _name.dispose();
    _days.removeListener(_onDaysChanged);
    _daysFocus.removeListener(_onDaysFocus);
    _days.dispose();
    _daysFocus.dispose();
    _reveal.dispose();
    _hairline.dispose();
    super.dispose();
  }

  /// The source as edited, with what this build does not read in it as it
  /// opened (DN).
  NotesChartSource get _source => NotesChartSource(
    noteIds: List.unmodifiable(_noteIds),
    dates: _dates,
    unread: switch (_initialDraft.source) {
      NotesChartSource(:final unread) => unread,
    },
  );

  SavedChart _buildDraft() => _initialDraft.copyWith(
    name: _name.text.trim(),
    source: _source,
    range: _range,
    span: _span,
    kind: _kind,
    bucket: _bucket,
    average: _average,
    averageDays: _averageDays,
    stats: Set.unmodifiable(_stats),
    later: _later,
    series: List.unmodifiable(_series),
    lines: List.unmodifiable(_lines),
  );

  bool get _isDirty => _buildDraft() != _initialDraft;

  /// A chart with no value is one no build can read back (§4.1), so Save
  /// waits for a value as well as a name.
  bool get _canSave => _name.text.trim().isNotEmpty && _series.isNotEmpty;

  /// Names the chart's notes; an answer that lands after a newer question
  /// is dropped.
  Future<void> _resolve() async {
    final request = ++_resolving;
    final ids = List<String>.unmodifiable(_noteIds);
    if (ids.isEmpty) return;
    final List<ChartNoteEntry> entries;
    try {
      entries = await widget.resolveNotes(ids);
    } catch (e, st) {
      debugPrint('[ChartSetupSheet] Notes not named: $e\n$st');
      return;
    }
    if (!mounted || request != _resolving) return;
    setState(() => _entries = {for (final entry in entries) entry.id: entry});
  }

  // --- Leaving and saving -------------------------------------------------

  /// Serves ✕, back, the system back gesture, the barrier and a dismissing
  /// drag.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      // A phone's keyboard would stand under the question. On the Mac Keep
      // editing hands the keys back to where they were.
      if (!MacLayout.active) FocusManager.instance.primaryFocus?.unfocus();
      final leave =
          !_isDirty ||
          await _own.hold(context, () => AppDialogs.confirmDiscard(context));
      if (!leave || !mounted) return;
      Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  void _onSave() {
    if (!_canSave) return;
    Navigator.of(context).pop(_buildDraft());
  }

  // --- The computed lines --------------------------------------------------

  static int _boundedDays(int days) =>
      days.clamp(ChartLimits.averageDaysMin, ChartLimits.averageDaysMax);

  /// The trend's days as the field will read once it is left: the number in
  /// it, brought within bounds, or the one it was last left with when empty.
  /// The draft and the two buttons read this and never the text, so a Save
  /// over a field half typed stores what leaving it would have shown — a
  /// draft must not hold a number the payload cannot.
  int get _averageDays => switch (int.tryParse(_days.text)) {
    final int typed => _boundedDays(typed),
    null => _heldDays,
  };

  /// The controller notifies for a moved caret too, which changes nothing the
  /// form draws.
  void _onDaysChanged() {
    if (_days.text == _seenDays) return;
    setState(() => _seenDays = _days.text);
  }

  void _onDaysFocus() {
    if (_daysFocus.hasFocus) {
      _reveal.afterFrame(context, _daysRow);
    } else {
      _writeDays(_averageDays);
    }
  }

  /// The field as leaving it shows it.
  void _writeDays(int days) {
    _heldDays = days;
    final text = '$days';
    if (_days.text == text) return;
    _days.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// Bounded here too: two taps in one frame both land on a button the first
  /// has yet to disable.
  void _stepDays(int by) => _writeDays(_boundedDays(_averageDays + by));

  void _setAverage(bool on) => setState(() => _average = on);

  /// A switch leaves the days' field as any tap does — written out here,
  /// since a screen reader's tap lands with no pointer to blur the field.
  void _setStat(ChartStat stat, bool on) {
    _writeDays(_averageDays);
    setState(() => on ? _stats.add(stat) : _stats.remove(stat));
  }

  // --- Notes, values and choices -------------------------------------------

  /// From the row, as every sub-sheet and picker of the form: it has settled the
  /// focus, or a name field left focused would take it back when this closes,
  /// and raise the keyboard over a form the user had finished typing in.
  Future<void> _addNote(BuildContext _) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final NoteMetadata? picked;
    try {
      picked = await _own.hold(context, () => widget.pickNote(context));
    } finally {
      _sheetOpen = false;
    }
    if (picked == null || !mounted) return;
    if (_noteIds.contains(picked.id) ||
        _noteIds.length >= ChartLimits.maxNotes) {
      return;
    }
    setState(() {
      _noteIds.add(picked!.id);
      _entries = {
        ..._entries,
        picked.id: ChartNoteEntry(id: picked.id, title: picked.title),
      };
    });
    _resolve();
  }

  /// By the note's id, not its place: two taps in one frame land on the
  /// same row, and the second must not take the row that moved up.
  void _removeNote(String id) {
    setState(() => _noteIds.remove(id));
  }

  /// The sheet of [series], or of a new value when null: Done replaces or
  /// appends, a cancel keeps. By the value itself and never its place, as
  /// [_removeValue]: a ✕ tapped in the same frame has moved the values
  /// already, and one that took this very value leaves Done nothing to
  /// replace.
  Future<void> _openValue(ChartSeries? series, BuildContext anchor) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final ChartSeries? result;
    try {
      result = await _own.hold(
        context,
        () => ChartValueSheet.show(
          context,
          anchor: anchor,
          initial: series,
          takenSlots: {
            for (final each in _series)
              if (!identical(each, series)) each.colour,
          },
          source: _source,
          readPreview: widget.readPreview,
          bucket: _bucket,
        ),
      );
    } finally {
      _sheetOpen = false;
    }
    if (result == null || !mounted) return;
    setState(() {
      if (series == null) {
        if (_series.length < ChartLimits.maxSeries) _series.add(result!);
      } else {
        final at = _series.indexWhere((each) => identical(each, series));
        if (at >= 0) _series[at] = result!;
      }
    });
  }

  /// By the value itself, as [_removeNote] removes by id.
  void _removeValue(ChartSeries series) {
    final index = _series.indexWhere((each) => identical(each, series));
    if (index < 0) return;
    setState(() => _series.removeAt(index));
  }

  /// The sheet of [line], or of a new one when null, as [_openValue] opens a
  /// value's.
  Future<void> _openLine(ChartReferenceLine? line, BuildContext anchor) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final ChartReferenceLine? result;
    try {
      result = await _own.hold(
        context,
        () => ChartLineSheet.show(context, anchor: anchor, initial: line),
      );
    } finally {
      _sheetOpen = false;
    }
    if (result == null || !mounted) return;
    setState(() {
      if (line == null) {
        if (_lines.length < ChartLimits.maxLines) _lines.add(result!);
      } else {
        final at = _lines.indexWhere((each) => identical(each, line));
        if (at >= 0) _lines[at] = result!;
      }
    });
  }

  /// By the line itself, as [_removeValue]: two lines may stand at one
  /// number, and only the one tapped goes.
  void _removeLine(ChartReferenceLine line) {
    final index = _lines.indexWhere((each) => identical(each, line));
    if (index < 0) return;
    setState(() => _lines.removeAt(index));
  }

  /// The Dates sheet on the chart's format, counted over its notes as they
  /// stand: Done replaces the format, a cancel keeps it.
  Future<void> _openDates(BuildContext anchor) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final ({String? dates})? result;
    try {
      result = await _own.hold(
        context,
        () => ChartDatesSheet.show(
          context,
          anchor: anchor,
          dates: _dates,
          counts: _noteIds.isEmpty
              ? null
              : widget.countDates(List.of(_noteIds)),
          today: widget.today,
        ),
      );
    } finally {
      _sheetOpen = false;
    }
    if (result == null || !mounted) return;
    setState(() => _dates = result!.dates);
  }

  /// Opens on: a preset is taken at once and drops a saved window; Custom…
  /// opens the Timeframe sheet on the saved window, or on the window the
  /// preset covers today. Done saves its window; a cancel keeps the row as
  /// it was, a preset or an older window alike.
  Future<void> _pickRange(ChartRange range) async {
    if (range != ChartRange.custom) {
      setState(() {
        _range = range;
        _span = null;
      });
      return;
    }
    if (_sheetOpen) return;
    _sheetOpen = true;
    final ChartSpan? picked;
    try {
      final appearance = await _calendarAppearance();
      if (!mounted) return;
      picked = await _own.hold(
        context,
        () => ChartTimeframeSheet.show(
          context,
          anchor: _rangeRow.currentContext,
          initial:
              _span ?? chartWindowOf(_range, today: chartDayOfDate(_today)),
          appearance: appearance,
          today: widget.today,
        ),
      );
    } finally {
      _sheetOpen = false;
    }
    if (picked == null || !mounted) return;
    setState(() {
      _range = ChartRange.custom;
      _span = picked;
    });
  }

  /// The Opens on row (`timeframe.md` §5): a preset's word, or the saved
  /// window's days. Its templates are the five words and the value shown,
  /// so a preset's row keeps its height and only a long window stacks.
  Widget _buildOpensOn(AppLocalizations l10n) {
    final span = _span;
    final today = chartDayOfDate(_today);
    final custom = _range == ChartRange.custom && span != null;
    final value = custom
        ? chartWindowLabel(l10n, span, today: today)
        : chartRangeShort(l10n, _range);
    final spoken = custom
        ? chartWindowSpoken(l10n, span, today: today)
        : chartRangeSpoken(l10n, _range);
    return FormMenuRow<ChartRange>(
      key: _rangeRow,
      glyph: Icons.history_rounded,
      label: l10n.chartOpensOn,
      value: value,
      valueTemplates: [
        for (final range in ChartRange.presets) chartRangeShort(l10n, range),
        if (custom) value,
      ],
      semanticsLabel: '${l10n.chartOpensOn}, $spoken',
      selected: _range,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.chartSetupRange,
      items: [
        for (final range in ChartRange.presets)
          FormMenuItem(value: range, label: chartRangeSpoken(l10n, range)),
        FormMenuItem(
          value: ChartRange.custom,
          label: l10n.chartRangeCustomItem,
          identifier: SemanticsIds.chartSetupRangeCustom,
        ),
      ],
      onSelected: (range) => _pickRange(range),
    );
  }

  /// The After today row (§13.6 CU): last of the options, so choosing it
  /// moves no row above it. Its templates are the three words, so the row
  /// keeps one height whichever is chosen.
  Widget _buildLater(AppLocalizations l10n) {
    final value = chartLaterLabel(l10n, _later);
    return FormMenuRow<ChartLater>(
      glyph: Icons.update_rounded,
      label: l10n.chartLater,
      value: value,
      valueTemplates: [
        for (final later in ChartLater.values) chartLaterLabel(l10n, later),
      ],
      selected: _later,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.chartSetupLater,
      items: [
        for (final later in ChartLater.values)
          FormMenuItem(
            value: later,
            label: chartLaterLabel(l10n, later),
            identifier: SemanticsIds.chartSetupLaterItem(later.name),
          ),
      ],
      onSelected: (later) => setState(() => _later = later),
    );
  }

  /// The Type row (`bars.md` §8, L71): first of the options. Its templates
  /// are both words.
  Widget _buildKind(AppLocalizations l10n) {
    return FormMenuRow<ChartKind>(
      glyph: Icons.insert_chart_outlined_rounded,
      label: l10n.chartKind,
      value: chartKindLabel(l10n, _kind),
      valueTemplates: [
        for (final kind in ChartKind.values) chartKindLabel(l10n, kind),
      ],
      selected: _kind,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.chartSetupKind,
      items: [
        for (final kind in ChartKind.values)
          FormMenuItem(
            value: kind,
            label: chartKindLabel(l10n, kind),
            identifier: SemanticsIds.chartSetupKindItem(kind.name),
          ),
      ],
      onSelected: (kind) => setState(() => _kind = kind),
    );
  }

  /// The Group by row, whose week and month disable the trend's rows in the
  /// Lines group above (DB, L88). Its templates are the three words.
  Widget _buildBucket(AppLocalizations l10n) {
    return FormMenuRow<ChartBucket>(
      glyph: Icons.workspaces_outlined,
      label: l10n.chartBucket,
      value: chartBucketLabel(l10n, _bucket),
      valueTemplates: [
        for (final bucket in ChartBucket.values) chartBucketLabel(l10n, bucket),
      ],
      selected: _bucket,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.chartSetupBucket,
      items: [
        for (final bucket in ChartBucket.values)
          FormMenuItem(
            value: bucket,
            label: chartBucketLabel(l10n, bucket),
            identifier: SemanticsIds.chartSetupBucketItem(bucket.name),
          ),
      ],
      onSelected: (bucket) => setState(() => _bucket = bucket),
    );
  }

  /// The calendar's look, or its defaults when it cannot be read: the sheet
  /// still opens, on a Monday week.
  Future<CalendarAppearance> _calendarAppearance() async {
    try {
      return await widget.calendarAppearance();
    } catch (e, st) {
      debugPrint('[ChartSetupSheet] Calendar look not read: $e\n$st');
      return const CalendarAppearance();
    }
  }

  /// The chart's format compiled, null for Any date; [_datesReadable] says
  /// whether a stored one compiled at all (BZ, L44).
  NoteChartDateFormat? get _format =>
      _dates == null ? null : NoteChartDateFormat.compile(_dates!).format;

  bool get _datesReadable => _dates == null || _format != null;

  /// The setup's day in the chart's format: `dd.MM.yyyy` under Any date,
  /// which every reading reads (BY).
  String _exampleDay(String locale) =>
      chartDatesExample(_format ?? _anyDateFormat, locale, _today);

  static final NoteChartDateFormat _anyDateFormat = NoteChartDateFormat.compile(
    NoteChartDateFormat.premade.first,
  ).format!;

  /// The Dates row's value and everything it may say, so the row is one
  /// height whatever is chosen (L38).
  ({String value, List<String> templates}) _datesValue(AppLocalizations l10n) {
    final today = _today;
    String example(String format) => chartDatesExample(
      NoteChartDateFormat.compile(format).format!,
      l10n.localeName,
      today,
    );
    final dates = _dates;
    final value = dates == null
        ? l10n.chartDatesAny
        : _datesReadable
        ? example(dates)
        : dates;
    return (
      value: value,
      templates: [
        l10n.chartDatesAny,
        for (final format in NoteChartDateFormat.premade) example(format),
        if (dates != null && !NoteChartDateFormat.premade.contains(dates))
          value,
      ],
    );
  }

  /// The last line [_readsBack] read, so a rebuild does not read it again.
  ({String line, ChartSeries series, String? dates, bool reads})? _hintRead;

  /// Whether the chart reads [line] as [series]' one sample value on the
  /// example day: the hint never offers a line the chart would not read —
  /// a phrase that leaves out the label itself, a key the reader refuses.
  bool _readsBack(String line, ChartSeries series) {
    final memo = _hintRead;
    if (memo != null &&
        memo.line == line &&
        memo.series == series &&
        memo.dates == _dates) {
      return memo.reads;
    }
    final readings = NoteChartReader.readOnce(
      noteId: '',
      text: line,
      series: [series],
      format: _format,
    ).single.readings.readings;
    final reads =
        readings.length == 1 &&
        readings.single.value == ChartMetrics.hintSampleValue &&
        readings.single.day == chartDayOfDate(chartDatesExampleDay(_today));
    _hintRead = (line: line, series: series, dates: _dates, reads: reads);
    return reads;
  }

  /// The hint line under the options (L39): a line the chart reads, or a
  /// date when its first value is found by a pattern, there is none, or the
  /// line would not be read.
  Widget _buildHint(AppLocalizations l10n, ColorScheme colorScheme) {
    final Widget caption;
    if (!_datesReadable) {
      caption = FormCaption(
        text: l10n.chartDatesUnreadable,
        error: true,
        padding: FormMetrics.groupCaptionPadding,
      );
    } else {
      final day = _exampleDay(l10n.localeName);
      final first = _series.isEmpty ? null : _series.first;
      final value = ChartNumbers(
        l10n.localeName,
      ).value(ChartMetrics.hintSampleValue);
      final line = first == null ? '' : '$day $value ${first.key.trim()}';
      final String sample;
      final String sentence;
      if (first != null &&
          first.mode == ChartSeriesMode.label &&
          _readsBack(line, first)) {
        sample = line;
        sentence = l10n.chartDatesHintLine(sample);
      } else {
        sample = day;
        sentence = l10n.chartDatesHintDate(sample);
      }
      caption = FormCaption(
        text: sentence,
        span: chartDatesSampleSpan(sentence, sample, colorScheme.onSurface),
        padding: FormMetrics.groupCaptionPadding,
      );
    }
    return Semantics(identifier: SemanticsIds.chartSetupHint, child: caption);
  }

  Widget _buildNote(AppLocalizations l10n, ColorScheme colorScheme, int i) {
    final id = _noteIds[i];
    final entry = _entries[id];
    // Not named yet — the resolver has not answered, or failed — reads as
    // not available, never as a blank row.
    final unnamed = entry == null;
    final missing = entry?.state == ChartNoteState.missing;
    final title = entry == null
        ? l10n.chartNotAvailableYet
        : entry.title.isEmpty
        ? l10n.untitledNote
        : entry.title;
    return FormPickerRow(
      glyph: Icons.description_outlined,
      label: missing ? l10n.chartNoteNotFound : title,
      labelColor: missing || unnamed ? colorScheme.onSurfaceVariant : null,
      labelMaxLines: ChartMetrics.noteTitleMaxLines,
      caption: entry?.state == ChartNoteState.notAvailable
          ? l10n.chartNotAvailableYet
          : null,
      showChevron: false,
      identifier: SemanticsIds.chartSetupNote(i),
      onTap: null,
      trailingButton: FormTrailingButton(
        icon: Icons.close_rounded,
        tooltip: l10n.remove,
        identifier: SemanticsIds.chartSetupNoteRemove(i),
        onPressed: () => _removeNote(id),
      ),
    );
  }

  Widget _buildValue(AppLocalizations l10n, SeriesPlotInks inks, int i) {
    final series = _series[i];
    return FormPickerRow(
      glyph: Icons.show_chart_rounded,
      glyphColor: inks.of(series.colour),
      label: series.name.isEmpty ? series.key : series.name,
      value: series.key,
      singleLine: true,
      showChevron: false,
      identifier: SemanticsIds.chartSetupValue(i),
      onOpen: (row) => _openValue(series, row),
      trailingButton: FormTrailingButton(
        icon: Icons.close_rounded,
        tooltip: l10n.remove,
        identifier: SemanticsIds.chartSetupValueRemove(i),
        onPressed: () => _removeValue(series),
      ),
    );
  }

  /// The Lines group (`lines.md` §9): always its five rows, each switch with
  /// its own stroke for a glyph (L86). A week or a month draws no trend (DB):
  /// its switch shows off and says why (L88) and its days stay in place,
  /// while [_average] and the number are kept for Day.
  Widget _buildComputedLines(AppLocalizations l10n, ColorScheme colorScheme) {
    final byDay = _bucket == ChartBucket.day;
    final days = _averageDays;
    const widest = '${ChartLimits.averageDaysMax}';
    Widget sample(ComputedLineKind kind) =>
        ComputedLineSample.glyph(kind: kind, ink: colorScheme.primary);
    FormSwitchRow flat(
      ChartStat stat,
      ComputedLineKind kind, {
      required String label,
      required String hint,
      required String identifier,
    }) => FormSwitchRow(
      leading: sample(kind),
      label: label,
      subtitle: hint,
      value: _stats.contains(stat),
      identifier: identifier,
      onChanged: (on) => _setStat(stat, on),
    );
    return FormRowGroup(
      children: [
        FormSwitchRow(
          leading: sample(ComputedLineKind.trend),
          label: l10n.chartTrend,
          subtitle: byDay ? l10n.chartTrendHint : l10n.chartTrendByDayOnly,
          subtitleTemplates: [l10n.chartTrendHint, l10n.chartTrendByDayOnly],
          value: byDay && _average,
          identifier: SemanticsIds.chartSetupAverage,
          onChanged: byDay ? _setAverage : null,
        ),
        FormStepperRow(
          key: _daysRow,
          label: l10n.chartTrendDays,
          value: _days.text,
          widestValue: widest,
          controller: _days,
          focusNode: _daysFocus,
          maxDigits: widest.length,
          enabled: byDay && _average,
          fieldIdentifier: SemanticsIds.chartSetupAverageDays,
          decrementTooltip: l10n.chartTrendDaysLess,
          incrementTooltip: l10n.chartTrendDaysMore,
          decrementIdentifier: SemanticsIds.chartSetupAverageDaysLess,
          incrementIdentifier: SemanticsIds.chartSetupAverageDaysMore,
          onDecrement: days > ChartLimits.averageDaysMin
              ? () => _stepDays(-1)
              : null,
          onIncrement: days < ChartLimits.averageDaysMax
              ? () => _stepDays(1)
              : null,
        ),
        flat(
          ChartStat.mean,
          ComputedLineKind.mean,
          label: l10n.chartFactAverage,
          hint: l10n.chartAverageLineHint,
          identifier: SemanticsIds.chartSetupStatMean,
        ),
        flat(
          ChartStat.median,
          ComputedLineKind.median,
          label: l10n.chartMedian,
          hint: l10n.chartMedianLineHint,
          identifier: SemanticsIds.chartSetupStatMedian,
        ),
        flat(
          ChartStat.extremes,
          ComputedLineKind.extremes,
          label: l10n.chartExtremes,
          hint: l10n.chartExtremesLineHint,
          identifier: SemanticsIds.chartSetupStatExtremes,
        ),
      ],
    );
  }

  /// A line without a name is known by its number, which then stands once,
  /// as the label; a stored name of spaces is none, as on the plot. Spoken
  /// as the plot's sentence names it, since a bare "82.5" says nothing of
  /// what it is.
  Widget _buildLine(AppLocalizations l10n, int i) {
    final line = _lines[i];
    final name = line.name.trim();
    final at = ChartNumbers(l10n.localeName).value(line.at);
    final named = name.isNotEmpty;
    return FormPickerRow(
      // Not a rule: before a number it reads as its minus.
      glyph: Icons.line_style_rounded,
      label: named ? name : at,
      value: named ? at : null,
      semanticsLabel: named
          ? l10n.chartSpokenReference(name, at)
          : l10n.chartSpokenReferenceUnnamed(at),
      singleLine: true,
      showChevron: false,
      identifier: SemanticsIds.chartSetupLine(i),
      onOpen: (row) => _openLine(line, row),
      trailingButton: FormTrailingButton(
        icon: Icons.close_rounded,
        tooltip: l10n.remove,
        identifier: SemanticsIds.chartSetupLineRemove(i),
        onPressed: () => _removeLine(line),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final inks = SeriesPlotInks.of(colorScheme);
    final dates = _datesValue(l10n);
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return FormSheetFrame(
      onLeave: _leave,
      isClean: () => !_isDirty,
      onDismiss: () => Navigator.of(context).pop(),
      primaryAction: () => _canSave ? _onSave : null,
      chrome: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FormSheetHandle(),
          FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.cancel,
            leadingIdentifier: SemanticsIds.chartSetupClose,
            onLeading: _leave,
            title: _isEditing ? l10n.chartEdit : l10n.chartNew,
            stackTitleAtLargeText: true,
            scrolled: _hairline.scrolled,
            trailing: ListenableBuilder(
              listenable: _name,
              builder: (context, _) => AutomationId(
                identifier: SemanticsIds.chartSetupSave,
                // A held Save says why to a screen reader.
                child: Semantics(
                  hint: _name.text.trim().isEmpty
                      ? l10n.chartSaveNeedsName
                      : _series.isEmpty
                      ? l10n.chartSaveNeedsValue
                      : null,
                  child: FilledButton(
                    onPressed: _canSave ? _onSave : null,
                    child: Text(
                      l10n.save,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: [
        Flexible(
          fit: MacLayout.active ? FlexFit.loose : FlexFit.tight,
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
                children: [
                  FormRowGroup(
                    children: [
                      FormTitleRow(
                        leading: ExcludeSemantics(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(
                              dimension: FormMetrics.rowLeadingSize,
                              child: Center(
                                child: FormGlyph(
                                  icon: Icons.show_chart_rounded,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ),
                        controller: _name,
                        hint: l10n.chartNameHint,
                        maxLength: ChartLimits.nameMaxLength,
                        counterFrom: ChartMetrics.nameCounterFrom,
                        counterLabel: l10n.eventTitleCount,
                        autofocus: !_isEditing,
                        textCapitalization: TextCapitalization.sentences,
                        identifier: SemanticsIds.chartSetupName,
                      ),
                    ],
                  ),
                  FormSectionLabel(text: l10n.notes),
                  FormRowGroup(
                    children: [
                      for (var i = 0; i < _noteIds.length; i++)
                        _buildNote(l10n, colorScheme, i),
                      FormActionRow(
                        key: _addNoteRow,
                        glyph: Icons.add_rounded,
                        label: l10n.chartAddNote,
                        identifier: SemanticsIds.chartSetupAddNote,
                        onTap: _noteIds.length < ChartLimits.maxNotes
                            ? _opens(_addNoteRow, _addNote)
                            : null,
                      ),
                    ],
                  ),
                  FormSectionLabel(text: l10n.chartValues),
                  FormRowGroup(
                    children: [
                      for (var i = 0; i < _series.length; i++)
                        _buildValue(l10n, inks, i),
                      FormActionRow(
                        key: _addValueRow,
                        glyph: Icons.add_rounded,
                        label: l10n.chartAddValue,
                        identifier: SemanticsIds.chartSetupAddValue,
                        onTap: _series.length < ChartLimits.maxSeries
                            ? _opens(
                                _addValueRow,
                                (row) => _openValue(null, row),
                              )
                            : null,
                      ),
                    ],
                  ),
                  FormSectionLabel(text: l10n.chartLines),
                  _buildComputedLines(l10n, colorScheme),
                  FormSectionLabel(text: l10n.chartReferenceLines),
                  FormRowGroup(
                    children: [
                      for (var i = 0; i < _lines.length; i++)
                        _buildLine(l10n, i),
                      FormActionRow(
                        key: _addLineRow,
                        glyph: Icons.add_rounded,
                        label: l10n.chartReferenceAdd,
                        identifier: SemanticsIds.chartSetupAddLine,
                        onTap: _lines.length < ChartLimits.maxLines
                            ? _opens(
                                _addLineRow,
                                (row) => _openLine(null, row),
                              )
                            : null,
                      ),
                    ],
                  ),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      _buildKind(l10n),
                      _buildBucket(l10n),
                      FormPickerRow(
                        glyph: Icons.event_outlined,
                        label: l10n.chartDates,
                        value: dates.value,
                        valueTemplates: dates.templates,
                        valueColor: _datesReadable ? null : colorScheme.error,
                        onOpen: _openDates,
                        identifier: SemanticsIds.chartSetupDates,
                      ),
                      _buildOpensOn(l10n),
                      _buildLater(l10n),
                    ],
                  ),
                  _buildHint(l10n, colorScheme),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
