import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/chart_note_entry.dart';
import '../models/chart_preview.dart';
import '../models/note_metadata.dart';
import '../models/saved_chart.dart';
import 'app_dialogs.dart';
import 'automation_id.dart';
import 'chart_value_sheet.dart';
import 'charts/series_plot_painters.dart' show SeriesPlotInks;
import 'form_rows.dart';

/// Offers the person's own notes to add to a chart (M): production passes
/// `showNotePickerDialog(context, ownOnly: true)`, a test a fake.
typedef ChartNotePicker = Future<NoteMetadata?> Function(BuildContext context);

/// The form a chart is made or changed in (`docs/note-charts-specs/sheets.md`
/// §2): its name, the notes it reads, its values, the 7-day average, how an
/// all-number date reads and the range it opens on.
///
/// Writes nothing and reads no note: it hands back the draft, and the notes'
/// titles, the picker and a value's preview come in through [show] — the
/// caller owns the one door to the notes. A form sheet on [FormSheetFrame]:
/// leaving asks first once anything differs from what the form opened with.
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

  ChartSetupSheet({
    super.key,
    required this.initial,
    this.fromNote,
    required this.resolveNotes,
    required this.pickNote,
    required this.readPreview,
  }) : assert(initial?.isReadable ?? true, 'an unreadable chart is not edited'),
       assert(initial == null || fromNote == null, 'an edit or a new chart');

  /// Hands back the chart as the form left it — a new one with the id `''`,
  /// which the store gives when it creates — or `null` when it was left.
  static Future<SavedChart?> show(
    BuildContext context, {
    SavedChart? initial,
    ({String id, String title})? fromNote,
    required ChartNotesResolver resolveNotes,
    required ChartNotePicker pickNote,
    required ChartPreviewReader readPreview,
  }) {
    return showModalBottomSheet<SavedChart>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      // The frame owns the drag (the route's own would pop past the guard)
      // and paints the ground and the radius itself.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      // It opens a value's sheet, the note picker and menus over itself.
      builder: (_) => FormSheetSemanticsRefresh(
        child: FractionallySizedBox(
          heightFactor: FormMetrics.sheetHeightFactor,
          child: ChartSetupSheet(
            initial: initial,
            fromNote: fromNote,
            resolveNotes: resolveNotes,
            pickNote: pickNote,
            readPreview: readPreview,
          ),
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
  late bool _monthFirst;
  late List<ChartSeries> _series;
  late bool _average;
  late ChartRange _range;

  /// The notes as the resolver last named them; an id it has not answered
  /// for yet is listed with no title until it does.
  Map<String, ChartNoteEntry> _entries = const {};
  int _resolving = 0;

  bool _leaving = false;
  bool _sheetOpen = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final note = widget.fromNote;
    // A new chart is drawn as E describes it: with its 7-day average. A
    // note's title is cut to the name's limit by whole characters.
    final base =
        widget.initial ??
        SavedChart(
          id: '',
          name: note == null
              ? ''
              : note.title
                    .trim()
                    .characters
                    .take(ChartMetrics.nameMaxLength)
                    .toString()
                    .trimRight(),
          source: NotesChartSource(noteIds: [?note?.id]),
          average: true,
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
    _monthFirst = source.monthFirst;
    _series = List.of(base.series);
    _average = base.average;
    _range = base.range;
    _resolve();
  }

  @override
  void dispose() {
    _name.dispose();
    _hairline.dispose();
    super.dispose();
  }

  NotesChartSource get _source => NotesChartSource(
    noteIds: List.unmodifiable(_noteIds),
    monthFirst: _monthFirst,
  );

  SavedChart _buildDraft() => _initialDraft.copyWith(
    name: _name.text.trim(),
    source: _source,
    range: _range,
    average: _average,
    series: List.unmodifiable(_series),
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
      _blur();
      final leave = !_isDirty || await AppDialogs.confirmDiscard(context);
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

  // --- Notes, values and choices -------------------------------------------

  /// Before every sub-sheet and picker: a name field left focused takes the
  /// focus back when it closes, and the keyboard comes up over a form the
  /// user had finished typing in.
  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _addNote() async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final NoteMetadata? picked;
    try {
      picked = await widget.pickNote(context);
    } finally {
      _sheetOpen = false;
    }
    if (picked == null || !mounted) return;
    if (_noteIds.contains(picked.id) ||
        _noteIds.length >= ChartMetrics.maxNotes) {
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

  /// A value's sheet on the value at [index], or on a new one when null:
  /// Done replaces or appends, a cancel keeps.
  Future<void> _openValue(int? index) async {
    if (_sheetOpen) return;
    _blur();
    _sheetOpen = true;
    final ChartSeries? result;
    try {
      result = await ChartValueSheet.show(
        context,
        initial: index == null ? null : _series[index],
        takenSlots: {
          for (var i = 0; i < _series.length; i++)
            if (i != index) _series[i].colour,
        },
        source: _source,
        readPreview: widget.readPreview,
      );
    } finally {
      _sheetOpen = false;
    }
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        if (_series.length < ChartMetrics.maxSeries) _series.add(result!);
      } else {
        _series[index] = result!;
      }
    });
  }

  /// By the value itself, as [_removeNote] removes by id.
  void _removeValue(ChartSeries series) {
    final index = _series.indexWhere((each) => identical(each, series));
    if (index < 0) return;
    setState(() => _series.removeAt(index));
  }

  static String _rangeShort(AppLocalizations l10n, ChartRange range) =>
      switch (range) {
        ChartRange.m1 => l10n.chartRange1M,
        ChartRange.m3 => l10n.chartRange3M,
        ChartRange.m6 => l10n.chartRange6M,
        ChartRange.y1 => l10n.chartRange1Y,
        ChartRange.all => l10n.chartRangeAll,
      };

  static String _rangeSpoken(AppLocalizations l10n, ChartRange range) =>
      switch (range) {
        ChartRange.m1 => l10n.chartRangeSpoken1M,
        ChartRange.m3 => l10n.chartRangeSpoken3M,
        ChartRange.m6 => l10n.chartRangeSpoken6M,
        ChartRange.y1 => l10n.chartRangeSpoken1Y,
        ChartRange.all => l10n.chartRangeSpokenAll,
      };

  static String _orderName(AppLocalizations l10n, bool monthFirst) =>
      monthFirst ? l10n.chartMonthFirst : l10n.chartDayFirst;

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
      onTap: () => _openValue(i),
      trailingButton: FormTrailingButton(
        icon: Icons.close_rounded,
        tooltip: l10n.remove,
        identifier: SemanticsIds.chartSetupValueRemove(i),
        onPressed: () => _removeValue(series),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final inks = SeriesPlotInks.of(colorScheme);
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
        Expanded(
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
                        maxLength: ChartMetrics.nameMaxLength,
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
                        glyph: Icons.add_rounded,
                        label: l10n.chartAddNote,
                        identifier: SemanticsIds.chartSetupAddNote,
                        onTap: _noteIds.length < ChartMetrics.maxNotes
                            ? _addNote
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
                        glyph: Icons.add_rounded,
                        label: l10n.chartAddValue,
                        identifier: SemanticsIds.chartSetupAddValue,
                        onTap: _series.length < ChartMetrics.maxSeries
                            ? () => _openValue(null)
                            : null,
                      ),
                    ],
                  ),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormSwitchRow(
                        glyph: Icons.ssid_chart_rounded,
                        label: l10n.chartAverage,
                        value: _average,
                        identifier: SemanticsIds.chartSetupAverage,
                        onChanged: (value) => setState(() => _average = value),
                      ),
                      FormMenuRow<bool>(
                        glyph: Icons.event_outlined,
                        label: l10n.chartDatesLike,
                        value: _orderName(l10n, _monthFirst),
                        valueTemplates: [
                          _orderName(l10n, false),
                          _orderName(l10n, true),
                        ],
                        selected: _monthFirst,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.chartSetupDateOrder,
                        items: [
                          for (final monthFirst in const [false, true])
                            FormMenuItem(
                              value: monthFirst,
                              label: _orderName(l10n, monthFirst),
                            ),
                        ],
                        onSelected: (value) =>
                            setState(() => _monthFirst = value),
                      ),
                      FormMenuRow<ChartRange>(
                        glyph: Icons.history_rounded,
                        label: l10n.chartOpensOn,
                        value: _rangeShort(l10n, _range),
                        valueTemplates: [
                          for (final range in ChartRange.values)
                            _rangeShort(l10n, range),
                        ],
                        selected: _range,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.chartSetupRange,
                        items: [
                          for (final range in ChartRange.values)
                            FormMenuItem(
                              value: range,
                              label: _rangeSpoken(l10n, range),
                            ),
                        ],
                        onSelected: (value) => setState(() => _range = value),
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
