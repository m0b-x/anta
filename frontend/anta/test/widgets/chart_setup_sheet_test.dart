import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/widgets/chart_dates_sheet.dart';
import 'package:anta/widgets/chart_line_sheet.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/widgets/chart_setup_sheet.dart';
import 'package:anta/widgets/chart_timeframe_sheet.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/widgets/charts/chart_words.dart'
    show chartDatesExample, chartWindowLabel;
import 'package:anta/widgets/charts/computed_line_sample.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_line_robot.dart';
import 'support/chart_setup_lines_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

/// What `ChartSetupSheet.show` resolved to.
class _Outcome {
  SavedChart? result;
  bool returned = false;
}

/// The notes seam: names what it knows, records every question; never
/// answers while [silent], and throws [error].
class _FakeNotes {
  _FakeNotes(this.known);

  final Map<String, ChartNoteEntry> known;
  final List<List<String>> asked = [];
  bool silent = false;
  Object? error;

  Future<List<ChartNoteEntry>> call(List<String> ids) {
    asked.add(ids);
    if (silent) return Completer<List<ChartNoteEntry>>().future;
    if (error case final error?) return Future.error(error);
    return Future.value([for (final id in ids) ?known[id]]);
  }
}

/// The picker seam: hands back [next] and notes whether a field still had
/// the focus when it was asked.
class _FakePicker {
  NoteMetadata? next;
  int calls = 0;
  bool? focusWhenAsked;

  Future<NoteMetadata?> call(BuildContext context) async {
    calls++;
    // The focus manager applies an unfocus in a microtask, as a dialog's
    // first frame would see it.
    await Future<void>.microtask(() {});
    focusWhenAsked =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
    return next;
  }
}

NoteMetadata _note(String id, String title) => NoteMetadata(
  id: id,
  folderId: 'f',
  title: title,
  preview: '',
  contentLength: 0,
  chunkCount: 0,
  isCompressed: false,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<ChartPreview> _preview(ChartSeries series, NotesChartSource source) =>
    Future.value(const ChartPreviewFound());

/// The dates seam: records every question and answers with [counts].
class _FakeDateCounts {
  final List<List<String>> asked = [];
  Map<String, int> counts = {
    for (final format in NoteChartDateFormat.premade) format: 0,
  };

  Future<Map<String, int>> call(List<String> noteIds) {
    asked.add(noteIds);
    return Future.value(counts);
  }
}

final _stored = SavedChart(
  id: 'c1',
  name: 'Weight',
  source: const NotesChartSource(noteIds: ['a', 'b', 'c']),
  range: ChartRange.y1,
  average: true,
  series: const [
    ChartSeries(name: 'Weight', key: 'kg'),
    ChartSeries(name: 'Waist', key: 'cm', colour: 1),
  ],
  sortOrder: 2,
  createdAt: DateTime(2026, 12, 1),
);

const _known = {
  'a': ChartNoteEntry(id: 'a', title: 'Weight log 2026'),
  'b': ChartNoteEntry(id: 'b', state: ChartNoteState.missing),
  'c': ChartNoteEntry(
    id: 'c',
    title: 'Gym',
    state: ChartNoteState.notAvailable,
  ),
  'd': ChartNoteEntry(id: 'd', title: 'Morning'),
};

/// The day every setup here is opened on, so nothing reads the clock on both
/// sides of a midnight.
final _today = DateTime(2026, 12, 13);

/// A chart's setup (`docs/note-charts-specs/sheets.md` §2, §7): the draft it
/// hands back, the leave guard, the notes and values it lists, its limits in
/// place, and German at 2.0.
void main() {
  Finder byId(String id) => find.bySemanticsIdentifier(id);

  late _FakeNotes notes;
  late _FakePicker picker;
  late _FakeDateCounts dateCounts;
  setUp(() {
    notes = _FakeNotes(Map.of(_known));
    picker = _FakePicker();
    dateCounts = _FakeDateCounts();
  });

  Future<_Outcome> open(
    WidgetTester tester, {
    SavedChart? initial,
    ({String id, String title})? fromNote,
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size? surface,
    CalendarAppearance appearance = const CalendarAppearance(),
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = _Outcome();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await ChartSetupSheet.show(
                  context,
                  initial: initial,
                  fromNote: fromNote,
                  resolveNotes: notes.call,
                  pickNote: picker.call,
                  readPreview: _preview,
                  countDates: dateCounts.call,
                  calendarAppearance: () async => appearance,
                  today: _today,
                );
                outcome.returned = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return outcome;
  }

  bool canSave(WidgetTester tester) =>
      tester
          .widget<FilledButton>(
            find.descendant(
              of: byId(SemanticsIds.chartSetupSave),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed !=
      null;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String id, String item) async {
    await tap(tester, byId(id));
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  /// [format]'s example as the Dates row and the hint line write it today.
  String example(String format, {String locale = 'en'}) => chartDatesExample(
    NoteChartDateFormat.compile(format).format!,
    locale,
    _today,
  );

  String? datesValue(WidgetTester tester) => tester
      .widget<FormPickerRow>(
        find.ancestor(
          of: byId(SemanticsIds.chartSetupDates),
          matching: find.byType(FormPickerRow),
        ),
      )
      .value;

  FormCaption hintOf(WidgetTester tester) => tester.widget<FormCaption>(
    find.descendant(
      of: byId(SemanticsIds.chartSetupHint),
      matching: find.byType(FormCaption),
    ),
  );

  /// The count each premade option of an open Dates sheet shows.
  List<String?> countsShown(WidgetTester tester) => [
    for (var i = 0; i < NoteChartDateFormat.premade.length; i++)
      tester
          .widget<FormCheckRow>(
            find.ancestor(
              of: byId(SemanticsIds.chartDatesPremade(i)),
              matching: find.byType(FormCheckRow),
            ),
          )
          .caption,
  ];

  /// Opens the Dates sheet, chooses the option [id] and takes it with Done.
  Future<void> chooseDates(WidgetTester tester, String id) async {
    await tap(tester, byId(SemanticsIds.chartSetupDates));
    await tester.ensureVisible(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(SemanticsIds.chartDatesDone));
    await tester.pumpAndSettle();
  }

  EditableText nameField(WidgetTester tester) => tester.widget<EditableText>(
    find.descendant(
      of: byId(SemanticsIds.chartSetupName),
      matching: find.byType(EditableText),
    ),
  );

  VoidCallback? onTapOf(WidgetTester tester, String id) => tester
      .widget<FormActionRow>(
        find.ancestor(of: byId(id), matching: find.byType(FormActionRow)),
      )
      .onTap;

  /// The tap-target guideline, which may name the name field's node alone:
  /// that node is its one text line, and the title row around it focuses
  /// the field from anywhere in its 56 dp, so the row is the target.
  Future<void> targetsAre48(WidgetTester tester) async {
    final name = tester.getSemantics(byId(SemanticsIds.chartSetupName));
    final targets = await androidTapTargetGuideline.evaluate(tester);
    final named = RegExp(
      r'SemanticsNode#(\d+)\(',
    ).allMatches(targets.reason ?? '').map((match) => match.group(1));
    expect(targets.passed || named.isNotEmpty, isTrue);
    expect(named.toSet(), everyElement('${name.id}'));
  }

  /// Adds a value through its sheet.
  Future<void> addValue(WidgetTester tester, String name, String key) async {
    await tap(tester, byId(SemanticsIds.chartSetupAddValue));
    await tester.enterText(
      find.descendant(
        of: byId(SemanticsIds.chartValueName),
        matching: find.byType(EditableText),
      ),
      name,
    );
    await tester.enterText(
      find.descendant(
        of: byId(SemanticsIds.chartValueKey),
        matching: find.byType(EditableText),
      ),
      key,
    );
    await tester.pumpAndSettle();
    await tester.tap(byId(SemanticsIds.chartValueDone));
    await tester.pumpAndSettle();
  }

  group('Save', () {
    testWidgets('a new chart: held until it has a name and a value, then '
        'the draft with no computed line on (§18 ET)', (tester) async {
      final outcome = await open(tester);
      expect(find.text('New chart'), findsOneWidget);
      expect(nameField(tester).focusNode.hasFocus, isTrue);
      expect(canSave(tester), isFalse);

      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartSetupName),
          matching: find.byType(EditableText),
        ),
        ' Weight ',
      );
      await tester.pump();
      expect(canSave(tester), isFalse);

      await addValue(tester, 'Weight', 'kg');
      expect(canSave(tester), isTrue);
      await tap(tester, byId(SemanticsIds.chartSetupSave));

      final chart = outcome.result!;
      expect(chart.id, '');
      expect(chart.name, 'Weight');
      expect(chart.average, isFalse);
      expect(chart.averageDays, ChartLimits.averageDaysDefault);
      expect(chart.stats, isEmpty);
      expect(chart.range, SavedChart.defaultRange);
      expect(chart.source, const NotesChartSource());
      expect(chart.series, const [ChartSeries(name: 'Weight', key: 'kg')]);
    });

    testWidgets('an edit hands back the chart with only what changed', (
      tester,
    ) async {
      final outcome = await open(tester, initial: _stored);
      expect(find.text('Edit chart'), findsOneWidget);
      expect(nameField(tester).focusNode.hasFocus, isFalse);

      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartSetupName),
          matching: find.byType(EditableText),
        ),
        '  ',
      );
      await tester.pump();
      expect(canSave(tester), isFalse);
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartSetupName),
          matching: find.byType(EditableText),
        ),
        'Body',
      );
      await tester.pump();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, _stored.copyWith(name: 'Body'));
    });

    testWidgets('opened from a note: the note is read, its title is the '
        'name and selected, and leaving asks nothing', (tester) async {
      final outcome = await open(
        tester,
        fromNote: (id: 'a', title: 'Weight log 2026'),
      );
      final name = nameField(tester);
      expect(name.controller.text, 'Weight log 2026');
      expect(
        name.controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 15),
      );
      expect(find.text('Weight log 2026'), findsNWidgets(2));
      expect(notes.asked, [
        ['a'],
      ]);

      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a note\'s long title is cut to the name\'s limit by whole '
        'characters, and leaving still asks nothing', (tester) async {
      final title = '${'a' * (ChartLimits.nameMaxLength - 1)}👍🏽 log';
      final outcome = await open(tester, fromNote: (id: 'a', title: title));
      final name = nameField(tester).controller.text;
      expect(name.characters.length, ChartLimits.nameMaxLength);
      expect(name, '${'a' * (ChartLimits.nameMaxLength - 1)}👍🏽');

      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('a held Save tells a screen reader why', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      SemanticsData save() => tester
          .getSemantics(byId(SemanticsIds.chartSetupSave))
          .getSemanticsData();
      expect(save().hint, 'Name the chart first');

      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartSetupName),
          matching: find.byType(EditableText),
        ),
        'Weight',
      );
      await tester.pump();
      expect(save().hint, 'Add a value first');

      await addValue(tester, 'Weight', 'kg');
      expect(save().hint, isEmpty);
      handle.dispose();
    });
  });

  group('leaving', () {
    for (final (how, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('✕', (tester) => tester.tap(byId(SemanticsIds.chartSetupClose))),
      ('the barrier', (tester) => tester.tapAt(const Offset(10, 10))),
      ('back', (tester) => tester.binding.handlePopRoute()),
      (
        'a dismissing drag',
        (tester) => tester.fling(
          find.byType(FormSheetHandle),
          const Offset(0, 400),
          2000,
        ),
      ),
    ]) {
      testWidgets('$how returns null at once while clean, and asks first '
          'once dirty', (tester) async {
        final clean = await open(tester, initial: _stored);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(clean.returned, isTrue);
        expect(clean.result, isNull);

        final dirty = await open(tester, initial: _stored);
        await tap(tester, byId(SemanticsIds.chartSetupAverage));
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(byId(SemanticsIds.unsavedKeepEditing));
        await tester.pumpAndSettle();
        expect(find.byType(ChartSetupSheet), findsOneWidget);
        expect(dirty.returned, isFalse);

        await leave(tester);
        await tester.pumpAndSettle();
        await tester.tap(byId(SemanticsIds.unsavedDiscard));
        await tester.pumpAndSettle();
        expect(dirty.returned, isTrue);
        expect(dirty.result, isNull);
      });
    }

    Future<void> leavesAtOnce(WidgetTester tester, _Outcome outcome) async {
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    }

    testWidgets('a new chart left as it opened asks nothing', (tester) async {
      await leavesAtOnce(tester, await open(tester));
    });

    testWidgets('a name stored with spaces around it is not a change', (
      tester,
    ) async {
      await leavesAtOnce(
        tester,
        await open(tester, initial: _stored.copyWith(name: ' Weight ')),
      );
    });

    testWidgets('a value\'s sheet closed with Done on an untouched value is '
        'not a change', (tester) async {
      final outcome = await open(
        tester,
        initial: _stored.copyWith(
          series: const [
            ChartSeries(name: ' Weight ', key: 'kg', goal: 92.555),
          ],
        ),
      );
      await tap(tester, byId(SemanticsIds.chartSetupValue(0)));
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();
      await leavesAtOnce(tester, outcome);
    });
  });

  group('notes', () {
    testWidgets('a found note by its title, a missing one as not found, one '
        'without its text by its title as not available', (tester) async {
      await open(tester, initial: _stored);
      expect(notes.asked, [
        ['a', 'b', 'c'],
      ]);
      FormPickerRow row(int i) => tester.widget<FormPickerRow>(
        find.ancestor(
          of: byId(SemanticsIds.chartSetupNote(i)),
          matching: find.byType(FormPickerRow),
        ),
      );
      expect(row(0).label, 'Weight log 2026');
      expect(row(0).caption, isNull);
      expect(row(1).label, 'Note not found');
      expect(row(1).labelColor, isNotNull);
      expect(row(2).label, 'Gym');
      expect(row(2).caption, 'Not available yet');
      for (var i = 0; i < 3; i++) {
        expect(row(i).onTap, isNull, reason: 'a read row');
      }
    });

    for (final (how, set) in <(String, void Function(_FakeNotes))>[
      ('has not answered', (notes) => notes.silent = true),
      ('failed', (notes) => notes.error = StateError('gone')),
    ]) {
      testWidgets('a note the resolver $how for reads as not available, '
          'never as a blank row', (tester) async {
        set(notes);
        await open(tester, initial: _stored);
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 3; i++) {
          final label = tester
              .widget<FormPickerRow>(
                find.ancestor(
                  of: byId(SemanticsIds.chartSetupNote(i)),
                  matching: find.byType(FormPickerRow),
                ),
              )
              .label;
          expect(label, 'Not available yet', reason: 'note $i');
        }
      });
    }

    testWidgets('a long one-word title stops at two lines with an ellipsis', (
      tester,
    ) async {
      const long = 'Körpergewichtsentwicklungsprotokoll';
      notes.known['a'] = const ChartNoteEntry(id: 'a', title: '$long $long');
      await open(tester, initial: _stored);
      final title = tester.renderObject<RenderParagraph>(
        find.text('$long $long'),
      );
      expect(title.maxLines, ChartMetrics.noteTitleMaxLines);
      expect(title.overflow, TextOverflow.ellipsis);
    });

    testWidgets('two taps on a ✕ in one frame remove one row', (tester) async {
      final outcome = await open(tester, initial: _stored);
      await tester.tap(byId(SemanticsIds.chartSetupNoteRemove(0)));
      await tester.tap(byId(SemanticsIds.chartSetupNoteRemove(0)));
      await tester.tap(byId(SemanticsIds.chartSetupValueRemove(0)));
      await tester.tap(byId(SemanticsIds.chartSetupValueRemove(0)));
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        outcome.result!.source,
        const NotesChartSource(noteIds: ['b', 'c']),
      );
      expect(outcome.result!.series, [_stored.series[1]]);
    });

    testWidgets('a row\'s ✕ removes it at once; the row itself takes no '
        'tap', (tester) async {
      final outcome = await open(tester, initial: _stored);
      await tester.tap(find.text('Weight log 2026'));
      await tester.pumpAndSettle();
      expect(picker.calls, 0);
      expect(find.byType(ChartValueSheet), findsNothing);

      await tap(tester, byId(SemanticsIds.chartSetupNoteRemove(1)));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Note not found'), findsNothing);
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        outcome.result!.source,
        const NotesChartSource(noteIds: ['a', 'c']),
      );
    });

    testWidgets('Add note goes through the picker, names the notes again '
        'and takes a note once', (tester) async {
      final outcome = await open(tester, initial: _stored);
      picker.next = _note('d', 'Morning');
      await tap(tester, byId(SemanticsIds.chartSetupAddNote));
      expect(picker.calls, 1);
      expect(find.text('Morning'), findsOneWidget);
      expect(notes.asked.last, ['a', 'b', 'c', 'd']);

      picker.next = _note('a', 'Weight log 2026');
      await tap(tester, byId(SemanticsIds.chartSetupAddNote));
      picker.next = null;
      await tap(tester, byId(SemanticsIds.chartSetupAddNote));
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        outcome.result!.source,
        const NotesChartSource(noteIds: ['a', 'b', 'c', 'd']),
      );
    });

    testWidgets('Add note is disabled in place at ${ChartLimits.maxNotes}, '
        'Add value at ${ChartLimits.maxSeries}', (tester) async {
      final full = _stored.copyWith(
        source: NotesChartSource(
          noteIds: [for (var i = 0; i < ChartLimits.maxNotes; i++) 'n$i'],
        ),
        series: [
          for (var i = 0; i < ChartLimits.maxSeries; i++)
            ChartSeries(name: 'V$i', key: 'k$i', colour: i),
        ],
      );
      await open(tester, initial: full);
      expect(byId(SemanticsIds.chartSetupAddNote), findsOneWidget);
      expect(byId(SemanticsIds.chartSetupAddValue), findsOneWidget);
      expect(onTapOf(tester, SemanticsIds.chartSetupAddNote), isNull);
      expect(onTapOf(tester, SemanticsIds.chartSetupAddValue), isNull);
      await tap(tester, byId(SemanticsIds.chartSetupAddNote));
      expect(picker.calls, 0);

      await tap(tester, byId(SemanticsIds.chartSetupValueRemove(3)));
      expect(onTapOf(tester, SemanticsIds.chartSetupAddValue), isNotNull);
      await tap(tester, byId(SemanticsIds.chartSetupNoteRemove(7)));
      expect(onTapOf(tester, SemanticsIds.chartSetupAddNote), isNotNull);
    });
  });

  group('values', () {
    testWidgets('a row opens its value\'s sheet, with the other values\' '
        'slots taken, and takes its draft', (tester) async {
      final outcome = await open(tester, initial: _stored);
      await tap(tester, byId(SemanticsIds.chartSetupValue(1)));
      final sheet = tester.widget<ChartValueSheet>(
        find.byType(ChartValueSheet),
      );
      expect(sheet.initial, _stored.series[1]);
      expect(sheet.takenSlots, {0});
      expect(sheet.source, _stored.source);

      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartValueName),
          matching: find.byType(EditableText),
        ),
        'Belly',
      );
      await tester.pump();
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();
      expect(find.text('Belly'), findsOneWidget);

      await tap(tester, byId(SemanticsIds.chartSetupValueRemove(0)));
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result!.series, const [
        ChartSeries(name: 'Belly', key: 'cm', colour: 1),
      ]);
    });

    testWidgets('a cancelled value sheet keeps the value', (tester) async {
      await open(tester, initial: _stored);
      await tap(tester, byId(SemanticsIds.chartSetupValue(0)));
      await tester.tap(byId(SemanticsIds.chartValueClose));
      await tester.pumpAndSettle();
      expect(find.byType(ChartValueSheet), findsNothing);
      expect(find.text('Weight').evaluate(), isNotEmpty);
      expect(find.text('kg'), findsOneWidget);
    });

    for (final (removed, kept) in [
      (0, [_stored.series[1].copyWith(name: 'Belly')]),
      (1, [_stored.series[0]]),
    ]) {
      testWidgets('the ✕ of value $removed tapped in the frame that opens the '
          'second\'s sheet: Done writes to the opened one or to none', (
        tester,
      ) async {
        // The ✕ first: once a sheet is pushed, the navigator takes no other
        // tap of that frame.
        final outcome = await open(
          tester,
          initial: _stored,
          surface: const Size(412, 1600),
        );
        await tester.tap(byId(SemanticsIds.chartSetupValueRemove(removed)));
        await tester.tap(byId(SemanticsIds.chartSetupValue(1)));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: byId(SemanticsIds.chartValueName),
            matching: find.byType(EditableText),
          ),
          'Belly',
        );
        await tester.pump();
        await tester.tap(byId(SemanticsIds.chartValueDone));
        await tester.pumpAndSettle();
        await tap(tester, byId(SemanticsIds.chartSetupSave));
        expect(outcome.result!.series, kept);
      });
    }
  });

  group('reference lines (§17.3)', () {
    // Not const: two lines at one number are two objects, as decoded ones
    // are.
    ChartReferenceLine line(
      String name,
      num at, {
      Map<String, Object?> unread = const {},
    }) => ChartReferenceLine(name: name, at: at, unread: unread);

    FormPickerRow rowOf(WidgetTester tester, int i) =>
        tester.widget<FormPickerRow>(
          find.ancestor(
            of: byId(SemanticsIds.chartSetupLine(i)),
            matching: find.byType(FormPickerRow),
          ),
        );

    testWidgets('the section stands between Values and the options, and is '
        'the label and Add line for a chart without one', (tester) async {
      await open(tester, initial: _stored);
      final add = byId(SemanticsIds.chartSetupAddLine);
      expect(find.text('REFERENCE LINES'), findsOneWidget);
      expect(byId(SemanticsIds.chartSetupLine(0)), findsNothing);
      expect(
        tester.getRect(add).top,
        greaterThan(
          tester.getRect(byId(SemanticsIds.chartSetupAddValue)).bottom,
        ),
      );
      expect(
        tester.getRect(add).bottom,
        lessThan(tester.getRect(byId(SemanticsIds.chartSetupKind)).top),
      );
    });

    testWidgets('Add line opens an empty sheet, once on a double tap, and its '
        'line is saved', (tester) async {
      final outcome = await open(tester, initial: _stored);
      final robot = ChartLineRobot(tester);
      final add = byId(SemanticsIds.chartSetupAddLine);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(robot.sheet, findsOneWidget);
      expect(tester.widget<ChartLineSheet>(robot.sheet).initial, isNull);

      await robot.typeName('Start');
      await robot.typeNumber('95');
      await robot.done();
      expect(rowOf(tester, 0).label, 'Start');
      expect(rowOf(tester, 0).value, '95');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, _stored.copyWith(lines: [line('Start', 95)]));
    });

    testWidgets('lines are listed as added; one without a name is known by '
        'its number, said once', (tester) async {
      await open(
        tester,
        initial: _stored.copyWith(
          lines: [line('Low', 80), line('', -2000.5), line('High', 100)],
        ),
      );
      expect(
        [
          for (var i = 0; i < 3; i++)
            (rowOf(tester, i).label, rowOf(tester, i).value),
        ],
        [('Low', '80'), ('−2,000.5', null), ('High', '100')],
      );
      expect(rowOf(tester, 1).glyph, Icons.line_style_rounded);
    });

    testWidgets('a stored name of spaces is none: the row is known by its '
        'number, and the name is left as it is', (tester) async {
      final outcome = await open(
        tester,
        initial: _stored.copyWith(lines: [line('  ', 95), line('Low', 80)]),
      );
      expect(rowOf(tester, 0).label, '95');
      expect(rowOf(tester, 0).value, isNull);
      await tap(tester, byId(SemanticsIds.chartSetupLine(0)));
      await ChartLineRobot(tester).done();
      await tap(tester, byId(SemanticsIds.chartSetupLineRemove(1)));
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result!.lines, [line('  ', 95)]);
    });

    testWidgets('a row is spoken as the plot names its line, and opens it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(
        tester,
        initial: _stored.copyWith(
          lines: [line('Start', 95), line('', 82.5), line(' ', -5)],
        ),
        surface: const Size(412, 1600),
      );
      expect(
        [
          for (var i = 0; i < 3; i++)
            tester
                .getSemantics(byId(SemanticsIds.chartSetupLine(i)))
                .getSemanticsData()
                .label,
        ],
        ['Start: line at 95.', 'Line at 82.5.', 'Line at −5.'],
      );
      tester.semantics.tap(find.semantics.byLabel('Line at 82.5.'));
      await tester.pumpAndSettle();
      expect(ChartLineRobot(tester).numberText, '82.5');
      handle.dispose();
    });

    for (final (removed, kept) in [(0, 96), (1, 95)]) {
      testWidgets('the ✕ of line $removed tapped in the frame that opens the '
          'second\'s sheet: Done writes to the opened one or to none', (
        tester,
      ) async {
        final outcome = await open(
          tester,
          initial: _stored.copyWith(lines: [line('', 95), line('', 80)]),
          surface: const Size(412, 1600),
        );
        await tester.tap(byId(SemanticsIds.chartSetupLineRemove(removed)));
        await tester.tap(byId(SemanticsIds.chartSetupLine(1)));
        await tester.pumpAndSettle();
        final robot = ChartLineRobot(tester);
        expect(robot.numberText, '80');
        await robot.typeNumber('96');
        await robot.done();
        await tap(tester, byId(SemanticsIds.chartSetupSave));
        expect(outcome.result!.lines, [line('', kept)]);
      });
    }

    testWidgets('a row opens its line; the edit replaces it in place, with '
        'what this build does not read', (tester) async {
      final outcome = await open(
        tester,
        initial: SavedChart(
          id: _stored.id,
          name: _stored.name,
          source: _stored.source,
          series: _stored.series,
          createdAt: _stored.createdAt,
          lines: [
            line('Start', 95, unread: {'dash': 'long'}),
            line('End', 80),
          ],
          unread: {
            'lines': [
              {'type': 'band'},
            ],
          },
        ),
      );
      final robot = ChartLineRobot(tester);
      await tap(tester, byId(SemanticsIds.chartSetupLine(0)));
      expect(robot.nameText, 'Start');
      expect(robot.numberText, '95');
      await robot.typeNumber('96.5');
      await robot.done();
      expect(rowOf(tester, 0).value, '96.5');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result!.lines, [
        line('Start', 96.5, unread: {'dash': 'long'}),
        line('End', 80),
      ]);
      expect(outcome.result!.unread, {
        'lines': [
          {'type': 'band'},
        ],
      });
    });

    testWidgets('two taps on a ✕ in one frame remove the one line tapped, of '
        'two at one number, and move nothing above it', (tester) async {
      final outcome = await open(
        tester,
        initial: _stored.copyWith(
          lines: [
            line('', 95, unread: {'n': 1}),
            line('', 95, unread: {'n': 2}),
            line('', 95, unread: {'n': 3}),
          ],
        ),
        // The whole form on screen: at the scroll's end a shorter form
        // comes down by the row it lost, as Notes and Values do.
        surface: const Size(412, 1600),
      );
      final remove = byId(SemanticsIds.chartSetupLineRemove(1));
      final above = tester.getRect(byId(SemanticsIds.chartSetupLine(0)));
      await tester.tap(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(tester.getRect(byId(SemanticsIds.chartSetupLine(0))), above);
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        [for (final line in outcome.result!.lines) line.unread['n']],
        [1, 3],
      );
    });

    testWidgets('Add line is disabled in place at ${ChartLimits.maxLines} and '
        'back once one is removed', (tester) async {
      await open(
        tester,
        initial: _stored.copyWith(
          lines: [
            for (var i = 0; i < ChartLimits.maxLines; i++) line('L$i', i),
          ],
        ),
      );
      expect(byId(SemanticsIds.chartSetupAddLine), findsOneWidget);
      expect(onTapOf(tester, SemanticsIds.chartSetupAddLine), isNull);
      await tap(tester, byId(SemanticsIds.chartSetupAddLine));
      expect(find.byType(ChartLineSheet), findsNothing);
      await tap(tester, byId(SemanticsIds.chartSetupLineRemove(0)));
      expect(onTapOf(tester, SemanticsIds.chartSetupAddLine), isNotNull);
    });

    testWidgets('a sheet left or closed on an untouched line is not a change; '
        'a new line is, and removing it is not', (tester) async {
      final outcome = await open(
        tester,
        initial: _stored.copyWith(lines: [line(' Start ', 92.555)]),
      );
      final robot = ChartLineRobot(tester);
      await tap(tester, byId(SemanticsIds.chartSetupLine(0)));
      await robot.done();
      await tap(tester, byId(SemanticsIds.chartSetupLine(0)));
      await robot.typeNumber('90');
      await robot.close();
      await tap(tester, byId(SemanticsIds.chartSetupAddLine));
      await robot.typeNumber('80');
      await robot.done();

      await tester.tap(byId(SemanticsIds.chartSetupClose));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tap(tester, byId(SemanticsIds.chartSetupLineRemove(1)));
      await tester.tap(byId(SemanticsIds.chartSetupClose));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('the name\'s focus is dropped before the sheet, and does not '
        'come back when it closes', (tester) async {
      await open(tester, initial: _stored, surface: const Size(360, 780));
      nameField(tester).focusNode.requestFocus();
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupAddLine));
      expect(nameField(tester).focusNode.hasFocus, isFalse);
      await ChartLineRobot(tester).close();
      expect(nameField(tester).focusNode.hasFocus, isFalse);
    });
  });

  group('Lines (lines.md §9)', () {
    /// A chart by day with its trend over a fortnight.
    final trended = _stored.copyWith(averageDays: 14);

    testWidgets('its five rows stand between Values and Reference lines, '
        'each switch with its own stroke for a glyph', (tester) async {
      await open(tester, initial: _stored);
      final robot = ChartSetupLinesRobot(tester);
      final rects = robot.rects;
      final label = tester.getRect(find.text('LINES'));
      expect(
        label.top,
        greaterThan(
          tester.getRect(byId(SemanticsIds.chartSetupAddValue)).bottom,
        ),
      );
      expect(rects.first.top, greaterThan(label.bottom));
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].top,
          moreOrLessEquals(rects[i - 1].bottom, epsilon: 1),
          reason: 'row $i',
        );
      }
      expect(
        tester.getRect(byId(SemanticsIds.chartSetupAddLine)).top,
        greaterThan(rects.last.bottom),
      );
      expect(
        [
          for (final id in ChartSetupLinesRobot.switches)
            (robot.switchRow(id).label, robot.switchRow(id).subtitle),
        ],
        [
          ('Trend', 'Smooths the ups and downs'),
          ('Average', 'Flat line at the average'),
          ('Median', 'Flat line, half above, half below'),
          ('Low and high', 'Flat lines at the low and high'),
        ],
      );
      final samples = [
        for (final id in ChartSetupLinesRobot.switches)
          robot.switchRow(id).leading! as ComputedLineSample,
      ];
      expect([for (final s in samples) s.kind], ComputedLineKind.values);
      final primary = AppTheme.light().colorScheme.primary;
      expect([for (final s in samples) s.ink], everyElement(primary));
      expect(
        samples.first.bandInk,
        primary.withValues(alpha: ChartMetrics.trendBandAlpha),
      );
      expect(robot.daysRow.label, 'Days smoothed');
      expect(robot.days, '7');
    });

    for (final (id, changed) in [
      (SemanticsIds.chartSetupAverage, _stored.copyWith(average: false)),
      (
        SemanticsIds.chartSetupStatMean,
        _stored.copyWith(stats: {ChartStat.mean}),
      ),
      (
        SemanticsIds.chartSetupStatMedian,
        _stored.copyWith(stats: {ChartStat.median}),
      ),
      (
        SemanticsIds.chartSetupStatExtremes,
        _stored.copyWith(stats: {ChartStat.extremes}),
      ),
    ]) {
      testWidgets('$id: one tap is saved and marks the form dirty, a second '
          'leaves it clean', (tester) async {
        final outcome = await open(tester, initial: _stored);
        final robot = ChartSetupLinesRobot(tester);
        final before = robot.switchRow(id).value;
        await robot.tap(id);
        expect(robot.switchRow(id).value, !before);
        await tap(tester, byId(SemanticsIds.chartSetupSave));
        expect(outcome.result, changed);

        final again = await open(tester, initial: _stored);
        await robot.tap(id);
        await tap(tester, byId(SemanticsIds.chartSetupClose));
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(byId(SemanticsIds.unsavedKeepEditing));
        await tester.pumpAndSettle();
        await robot.tap(id);
        await tap(tester, byId(SemanticsIds.chartSetupClose));
        expect(find.byType(AlertDialog), findsNothing);
        expect(again.returned, isTrue);
      });
    }

    testWidgets('the days: a number typed applies at once, − and + step it, '
        'and it is saved', (tester) async {
      final outcome = await open(tester, initial: _stored);
      final robot = ChartSetupLinesRobot(tester);
      await robot.typeDays('30');
      expect(robot.daysFocused, isTrue);
      await robot.more();
      await robot.more();
      expect(robot.days, '32');
      await robot.less();
      expect(robot.days, '31');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, _stored.copyWith(averageDays: 31));
    });

    testWidgets('the days changed mark the form dirty, and changed back '
        'leave it clean', (tester) async {
      final outcome = await open(tester, initial: _stored);
      final robot = ChartSetupLinesRobot(tester);
      await robot.more();
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(byId(SemanticsIds.unsavedKeepEditing));
      await tester.pumpAndSettle();
      await robot.less();
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('digits alone and three at most; the buttons stop at 2 and '
        'at 365, also for two taps in one frame', (tester) async {
      await open(tester, initial: _stored);
      final robot = ChartSetupLinesRobot(tester);
      await robot.typeDays('1a.2');
      expect(robot.days, '12');
      await robot.typeDays('1234');
      expect(robot.days, '123');

      await robot.typeDays('3');
      expect(robot.daysRow.onDecrement, isNotNull);
      final less = byId(SemanticsIds.chartSetupAverageDaysLess);
      await tester.tap(less);
      await tester.tap(less);
      await tester.pumpAndSettle();
      expect(robot.days, '2');
      expect(robot.daysRow.onDecrement, isNull);
      expect(robot.daysRow.onIncrement, isNotNull);

      await robot.typeDays('364');
      final more = byId(SemanticsIds.chartSetupAverageDaysMore);
      await tester.tap(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(robot.days, '365');
      expect(robot.daysRow.onIncrement, isNull);
      expect(robot.daysRow.onDecrement, isNotNull);
    });

    for (final (typed, left, minus, plus) in [
      ('', 14, 13, 15),
      ('0', 2, 2, 3),
      ('1', 2, 2, 3),
      ('007', 7, 6, 8),
      ('366', 365, 364, 365),
      ('999', 365, 364, 365),
    ]) {
      for (final (how, leave, days)
          in <(String, Future<void> Function(ChartSetupLinesRobot), int)>[
            (
              'a tap elsewhere',
              (r) => r.tester.tap(find.text('Days smoothed')),
              left,
            ),
            ('Done', (r) => r.keyboardDone(), left),
            ('a switch', (r) => r.tap(SemanticsIds.chartSetupStatMean), left),
            (
              'a switch by a screen reader',
              (r) async =>
                  r.switchRow(SemanticsIds.chartSetupStatMean).onChanged!(true),
              left,
            ),
            ('−', (r) => r.less(), minus),
            ('+', (r) => r.more(), plus),
          ]) {
        testWidgets('the days left at "$typed" by $how read $days', (
          tester,
        ) async {
          final outcome = await open(tester, initial: trended);
          final robot = ChartSetupLinesRobot(tester);
          await robot.typeDays(typed);
          expect(robot.days, typed);
          await leave(robot);
          await tester.pumpAndSettle();
          expect(robot.days, '$days');
          await tap(tester, byId(SemanticsIds.chartSetupSave));
          expect(outcome.result!.averageDays, days);
        });
      }

      testWidgets('Save over the days at "$typed" stores $left', (
        tester,
      ) async {
        final outcome = await open(tester, initial: trended);
        final robot = ChartSetupLinesRobot(tester);
        await robot.typeDays(typed);
        // The button's own call, so no tap has blurred the field first.
        tester
            .widget<FilledButton>(
              find.descendant(
                of: byId(SemanticsIds.chartSetupSave),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed!();
        await tester.pumpAndSettle();
        expect(outcome.result, _stored.copyWith(averageDays: left));
        expect(outcome.result!.encodePayload, returnsNormally);
      });
    }

    for (final (typed, left) in [
      (['30', ''], 30),
      (['30', '45', ''], 30),
      (['30', '3', ''], 30),
      (['30', '3'], 3),
    ]) {
      testWidgets('a field that held 30, then "${typed.skip(1).join('", "')}", '
          'is left at $left', (tester) async {
        final outcome = await open(tester, initial: trended);
        final robot = ChartSetupLinesRobot(tester);
        await robot.typeDays(typed.first);
        await robot.keyboardDone();
        expect(robot.daysFocused, isFalse);
        for (final text in typed.skip(1)) {
          await robot.typeDays(text);
        }
        await robot.keyboardDone();
        expect(robot.days, '$left');
        await tap(tester, byId(SemanticsIds.chartSetupSave));
        expect(outcome.result!.averageDays, left);
      });
    }

    for (final (typed, left) in [('999', '365'), ('1', '2')]) {
      testWidgets('"$typed" corrected to $left on leaving has its caret at the '
          'end', (tester) async {
        await open(tester, initial: trended);
        final robot = ChartSetupLinesRobot(tester);
        await robot.typeDays(typed);
        await robot.keyboardDone();
        expect(robot.days, left);
        expect(
          robot.daysSelection,
          TextSelection.collapsed(offset: left.length),
        );
      });
    }

    testWidgets('a rebuild while typing leaves the caret where it is', (
      tester,
    ) async {
      await open(tester, initial: trended);
      final robot = ChartSetupLinesRobot(tester);
      await robot.typeDays('136');
      const caret = TextSelection.collapsed(offset: 1);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '136', selection: caret),
      );
      await tester.pump();
      expect(robot.daysSelection, caret);
      // The switch's own call, so no tap has blurred the field: it rebuilds
      // the form and writes the days out while they are typed in.
      robot.switchRow(SemanticsIds.chartSetupStatMean).onChanged!(true);
      await tester.pumpAndSettle();
      expect(robot.switchRow(SemanticsIds.chartSetupStatMean).value, isTrue);
      expect(robot.daysFocused, isTrue);
      expect(robot.days, '136');
      expect(robot.daysSelection, caret);
    });

    testWidgets('a stored line switched off and on again is no change, though '
        'the set then holds it last', (tester) async {
      final chart = _stored.copyWith(
        stats: {ChartStat.median, ChartStat.extremes},
      );
      final closed = await open(tester, initial: chart);
      final robot = ChartSetupLinesRobot(tester);
      await robot.tap(SemanticsIds.chartSetupStatMedian);
      expect(robot.switchRow(SemanticsIds.chartSetupStatMedian).value, isFalse);
      await robot.tap(SemanticsIds.chartSetupStatMedian);
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(closed.returned, isTrue);

      final saved = await open(tester, initial: chart);
      await robot.tap(SemanticsIds.chartSetupStatMedian);
      await robot.tap(SemanticsIds.chartSetupStatMedian);
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(saved.result, chart);
      expect(saved.result!.encodePayload(), chart.encodePayload());
    });

    testWidgets('an emptied field left again is no change', (tester) async {
      final outcome = await open(tester, initial: trended);
      await ChartSetupLinesRobot(tester).typeDays('');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('with the trend off its days stay in place, keep their '
        'number and take neither a tap nor text', (tester) async {
      final outcome = await open(tester, initial: trended);
      final robot = ChartSetupLinesRobot(tester);
      expect(robot.daysRow.enabled, isTrue);
      final rects = robot.rects;
      await robot.tap(SemanticsIds.chartSetupAverage);
      expect(robot.daysRow.enabled, isFalse);
      expect(
        [for (final r in robot.rects) r.size],
        [for (final r in rects) r.size],
      );
      await robot.more();
      await robot.tap(SemanticsIds.chartSetupAverageDays);
      expect(robot.daysFocused, isFalse);
      expect(robot.days, '14');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, trended.copyWith(average: false));
    });

    testWidgets('under a week or a month the trend says why it is off and '
        'its days are disabled; the draft keeps both, and Day brings them '
        'back (L72, L88)', (tester) async {
      final outcome = await open(tester, initial: trended);
      final robot = ChartSetupLinesRobot(tester);
      final heights = [for (final r in robot.rects) r.height];
      for (final bucket in ['week', 'month']) {
        await robot.groupBy(bucket);
        final trend = robot.switchRow(SemanticsIds.chartSetupAverage);
        expect(trend.value, isFalse);
        expect(trend.onChanged, isNull);
        expect(trend.subtitle, 'Only when grouped by day');
        expect(robot.daysRow.enabled, isFalse);
        expect(robot.days, '14');
        expect([for (final r in robot.rects) r.height], heights);
        // The flat lines are drawn over any bucket (EY).
        expect(
          robot.switchRow(SemanticsIds.chartSetupStatMean).onChanged,
          isNotNull,
        );
      }
      await robot.groupBy('day');
      final trend = robot.switchRow(SemanticsIds.chartSetupAverage);
      expect(trend.value, isTrue);
      expect(trend.subtitle, 'Smooths the ups and downs');
      expect(robot.daysRow.enabled, isTrue);

      await robot.groupBy('month');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, trended.copyWith(bucket: ChartBucket.month));
    });

    testWidgets('an edit of the name carries the lines through, a later '
        'build\'s names and days included', (tester) async {
      for (final (days, extra) in [
        ('"averageDays":30', ''),
        ('"averageDays":900', ',"later":"faded"'),
      ]) {
        final chart = SavedChart.fromRow(
          id: 'c1',
          name: 'Weight',
          payload:
              '{"v":1,"kind":"line","source":{"type":"notes","ids":["a"]},'
              '"range":"y1","average":true,$days,'
              '"stats":["median","extremes","quartiles"]$extra,'
              '"series":[{"name":"Weight","mode":"label","key":"kg",'
              '"fold":"last","colour":0}]}',
          createdAt: DateTime(2026, 12, 1),
        );
        expect(chart.unread['stats'], ['quartiles']);
        final outcome = await open(tester, initial: chart);
        await tester.enterText(
          find.descendant(
            of: byId(SemanticsIds.chartSetupName),
            matching: find.byType(EditableText),
          ),
          'Body',
        );
        await tester.pump();
        await tap(tester, byId(SemanticsIds.chartSetupSave));
        expect(outcome.result, chart.copyWith(name: 'Body'));
        expect(outcome.result!.stats, {ChartStat.median, ChartStat.extremes});
        expect(outcome.result!.encodePayload(), chart.encodePayload());
        expect(outcome.result!.encodePayload(), contains(days));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('a switch is one node with its caption and state, its glyph '
        'unspoken; the days are a labelled field between two named buttons; '
        'every target is 48 dp', (tester) async {
      final handle = tester.ensureSemantics();
      // Tall enough that no row is cut by the header, which the guideline
      // would measure as a small target.
      await open(tester, initial: _stored, surface: const Size(360, 1600));
      final robot = ChartSetupLinesRobot(tester);
      SemanticsData node(String id) =>
          tester.getSemantics(robot.byId(id)).getSemanticsData();
      final trend = node(SemanticsIds.chartSetupAverage);
      expect(trend.label, 'Trend\nSmooths the ups and downs');
      expect(trend.flagsCollection.isToggled, Tristate.isTrue);
      final days = node(SemanticsIds.chartSetupAverageDays);
      expect((days.label, days.value), ('Days smoothed', '7'));
      expect(days.flagsCollection.isTextField, isTrue);
      expect(
        node(SemanticsIds.chartSetupAverageDaysLess).tooltip,
        'Less smooth',
      );
      expect(node(SemanticsIds.chartSetupAverageDaysMore).tooltip, 'Smoother');
      await targetsAre48(tester);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  testWidgets('the switch, the Dates sheet and the range menu write the '
      'draft', (tester) async {
    final outcome = await open(tester, initial: _stored);
    await tap(tester, byId(SemanticsIds.chartSetupAverage));
    await chooseDates(tester, SemanticsIds.chartDatesPremade(3));
    await pick(tester, SemanticsIds.chartSetupRange, '6 months');
    expect(find.text('6M'), findsOneWidget);
    expect(datesValue(tester), example('MM/dd/yyyy'));

    await tap(tester, byId(SemanticsIds.chartSetupSave));
    expect(
      outcome.result,
      _stored.copyWith(
        average: false,
        range: ChartRange.m6,
        source: const NotesChartSource(
          noteIds: ['a', 'b', 'c'],
          dates: 'MM/dd/yyyy',
        ),
      ),
    );
  });

  group('Opens on a window (timeframe.md §5)', () {
    final today = chartDayOfDate(_today);
    final march = ChartSpan(
      firstDay: chartDayOfDate(DateTime(2026, 3)),
      lastDay: chartDayOfDate(DateTime(2026, 3, 31)),
    );
    final windowed = _stored.copyWith(span: march);

    String rangeValue(WidgetTester tester) => tester
        .widget<FormPickerRow>(
          find.ancestor(
            of: byId(SemanticsIds.chartSetupRange),
            matching: find.byType(FormPickerRow),
          ),
        )
        .value!;

    ChartTimeframeSheet sheet(WidgetTester tester) =>
        tester.widget<ChartTimeframeSheet>(find.byType(ChartTimeframeSheet));

    Future<void> openCustom(WidgetTester tester) async {
      await tap(tester, byId(SemanticsIds.chartSetupRange));
      await tester.tap(byId(SemanticsIds.chartSetupRangeCustom));
      await tester.pumpAndSettle();
    }

    testWidgets('Custom… is the menu\'s last item and opens the sheet on '
        'the window the preset covers today; Done saves it as a window and '
        'marks the form dirty', (tester) async {
      final outcome = await open(tester, initial: _stored);
      await openCustom(tester);
      final window = chartWindowOf(ChartRange.y1, today: today);
      expect(sheet(tester).initial, window);

      await tester.tap(byId(SemanticsIds.chartTimeframeDone));
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(rangeValue(tester), chartWindowLabel(l10n, window, today: today));

      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Keep editing').last);
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, _stored.copyWith(span: window));
      expect(outcome.result!.range, ChartRange.custom);
    });

    testWidgets('a saved window shows its days and opens the sheet on '
        'them; a shortcut and Done save the new days', (tester) async {
      final outcome = await open(tester, initial: windowed);
      expect(rangeValue(tester), 'March 2026');
      await openCustom(tester);
      expect(sheet(tester).initial, march);

      await tester.tap(
        byId(SemanticsIds.chartTimeframeShortcut(ChartShortcut.lastYear)),
      );
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartTimeframeDone));
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      final year = chartDateOfDay(today).year - 1;
      expect(
        outcome.result!.span,
        ChartSpan(
          firstDay: chartDayOfDate(DateTime(year)),
          lastDay: chartDayOfDate(DateTime(year, 12, 31)),
        ),
      );
    });

    for (final (what, initial, value) in [
      ('a preset', _stored, '1Y'),
      ('an older window', windowed, 'March 2026'),
    ]) {
      testWidgets('a cancel keeps $what', (tester) async {
        final outcome = await open(tester, initial: initial);
        await openCustom(tester);
        await tester.tap(
          byId(SemanticsIds.chartTimeframeShortcut(ChartShortcut.lastWeek)),
        );
        await tester.pumpAndSettle();
        await tester.tap(byId(SemanticsIds.chartTimeframeClose));
        await tester.pumpAndSettle();
        expect(rangeValue(tester), value);

        await tap(tester, byId(SemanticsIds.chartSetupClose));
        expect(find.byType(AlertDialog), findsNothing);
        expect(outcome.returned, isTrue);
      });
    }

    testWidgets('a preset after a window drops the window', (tester) async {
      final outcome = await open(tester, initial: windowed);
      await pick(tester, SemanticsIds.chartSetupRange, '1 year');
      expect(rangeValue(tester), '1Y');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result!.range, ChartRange.y1);
      expect(outcome.result!.span, isNull);
    });

    testWidgets('a day in another year is spoken with its year', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final day = DateTime(chartDateOfDay(today).year - 1, 9, 24);
      final window = ChartSpan(
        firstDay: chartDayOfDate(day),
        lastDay: chartDayOfDate(day),
      );
      await open(tester, initial: _stored.copyWith(span: window));
      expect(
        find.bySemanticsLabel(
          'Opens on, ${DateFormat.yMMMMEEEEd('en').format(day)}',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    for (final (what, initial, spoken) in [
      (
        'a preset\'s row stays 48 dp at 1.0 and speaks its range in words',
        _stored,
        'Opens on, 1 year',
      ),
      (
        'a window\'s row speaks its days, never the dash',
        windowed,
        'Opens on, March 2026',
      ),
    ]) {
      testWidgets(what, (tester) async {
        final handle = tester.ensureSemantics();
        await open(tester, initial: initial);
        if (initial == _stored) {
          expect(tester.getSize(byId(SemanticsIds.chartSetupRange)).height, 48);
        }
        expect(find.bySemanticsLabel(spoken), findsOneWidget);
        handle.dispose();
      });
    }
  });

  group('After today (record §13.6)', () {
    String laterValue(WidgetTester tester) => tester
        .widget<FormPickerRow>(
          find.ancestor(
            of: byId(SemanticsIds.chartSetupLater),
            matching: find.byType(FormPickerRow),
          ),
        )
        .value!;

    testWidgets('the last of the options, right under Opens on, Dashed for '
        'a chart that never chose (CU)', (tester) async {
      await open(tester, initial: _stored);
      final later = byId(SemanticsIds.chartSetupLater);
      await tester.ensureVisible(later);
      await tester.pumpAndSettle();
      expect(laterValue(tester), 'Dashed');
      final range = tester.getRect(byId(SemanticsIds.chartSetupRange));
      final row = tester.getRect(later);
      expect(row.top, moreOrLessEquals(range.bottom, epsilon: 1));
      expect(
        tester.getRect(byId(SemanticsIds.chartSetupHint)).top,
        greaterThanOrEqualTo(row.bottom),
      );
      expect(row.height, 48);
    });

    testWidgets('the menu lists the three in order, and a choice is saved', (
      tester,
    ) async {
      final outcome = await open(tester, initial: _stored);
      await tap(tester, byId(SemanticsIds.chartSetupLater));
      final tops = [
        for (final later in ChartLater.values)
          tester
              .getRect(byId(SemanticsIds.chartSetupLaterItem(later.name)))
              .top,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Like the rest'), findsOneWidget);
      expect(find.text('Not drawn'), findsOneWidget);
      await tester.tap(byId(SemanticsIds.chartSetupLaterItem('hidden')));
      await tester.pumpAndSettle();
      expect(laterValue(tester), 'Not drawn');

      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, _stored.copyWith(later: ChartLater.hidden));
    });

    testWidgets('a chart opens on its own choice; picking it again leaves '
        'the form clean, another marks it dirty', (tester) async {
      final alike = _stored.copyWith(later: ChartLater.alike);
      final outcome = await open(tester, initial: alike);
      expect(laterValue(tester), 'Like the rest');

      await pick(tester, SemanticsIds.chartSetupLater, 'Like the rest');
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);

      final again = await open(tester, initial: alike);
      await pick(tester, SemanticsIds.chartSetupLater, 'Dashed');
      await tap(tester, byId(SemanticsIds.chartSetupClose));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Keep editing').last);
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(again.result, _stored);
    });

    testWidgets('speaks its label and its choice', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, initial: _stored.copyWith(later: ChartLater.hidden));
      expect(
        find.bySemanticsLabel(RegExp(r'^After today\s+Not drawn$')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('Type and Group by (bars.md §8)', () {
    String valueOf(WidgetTester tester, String id) => tester
        .widget<FormPickerRow>(
          find.ancestor(of: byId(id), matching: find.byType(FormPickerRow)),
        )
        .value!;

    FormSwitchRow average(WidgetTester tester) => tester.widget<FormSwitchRow>(
      find.ancestor(
        of: byId(SemanticsIds.chartSetupAverage),
        matching: find.byType(FormSwitchRow),
      ),
    );

    testWidgets('the first two options, Line and Day for a chart that never '
        'chose (L71)', (tester) async {
      await open(tester, initial: _stored);
      final kind = byId(SemanticsIds.chartSetupKind);
      await tester.ensureVisible(kind);
      await tester.pumpAndSettle();
      expect(valueOf(tester, SemanticsIds.chartSetupKind), 'Line');
      expect(valueOf(tester, SemanticsIds.chartSetupBucket), 'Day');
      final ids = [
        SemanticsIds.chartSetupKind,
        SemanticsIds.chartSetupBucket,
        SemanticsIds.chartSetupDates,
        SemanticsIds.chartSetupRange,
        SemanticsIds.chartSetupLater,
      ];
      final rects = [for (final id in ids) tester.getRect(byId(id))];
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].top,
          moreOrLessEquals(rects[i - 1].bottom, epsilon: 1),
          reason: '${ids[i]} under ${ids[i - 1]}',
        );
      }
      // The first row of its own group, under the reference lines' Add line.
      expect(
        rects.first.top,
        greaterThan(
          tester.getRect(byId(SemanticsIds.chartSetupAddLine)).bottom,
        ),
      );
      expect(rects[0].height, 48);
      expect(rects[1].height, 48);
    });

    for (final (label, id, changed, back) in const [
      ('Type', SemanticsIds.chartSetupKind, 'Bars', 'Line'),
      ('Group by', SemanticsIds.chartSetupBucket, 'Week', 'Day'),
    ]) {
      testWidgets('$label changed marks the form dirty, and changed back '
          'leaves it clean', (tester) async {
        final outcome = await open(tester, initial: _stored);
        await pick(tester, id, changed);
        await tap(tester, byId(SemanticsIds.chartSetupClose));
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Keep editing').last);
        await tester.pumpAndSettle();
        expect(outcome.returned, isFalse);

        await pick(tester, id, back);
        await tap(tester, byId(SemanticsIds.chartSetupClose));
        expect(find.byType(AlertDialog), findsNothing);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }

    testWidgets('both menus list their choices in order by id, and the '
        'choices are saved', (tester) async {
      final outcome = await open(tester, initial: _stored);
      await tap(tester, byId(SemanticsIds.chartSetupKind));
      final kinds = [
        for (final kind in ChartKind.values)
          tester.getRect(byId(SemanticsIds.chartSetupKindItem(kind.name))).top,
      ];
      expect(kinds, orderedEquals([...kinds]..sort()));
      await tester.tap(byId(SemanticsIds.chartSetupKindItem('bar')));
      await tester.pumpAndSettle();
      expect(valueOf(tester, SemanticsIds.chartSetupKind), 'Bars');

      await tap(tester, byId(SemanticsIds.chartSetupBucket));
      final buckets = [
        for (final bucket in ChartBucket.values)
          tester
              .getRect(byId(SemanticsIds.chartSetupBucketItem(bucket.name)))
              .top,
      ];
      expect(buckets, orderedEquals([...buckets]..sort()));
      await tester.tap(byId(SemanticsIds.chartSetupBucketItem('month')));
      await tester.pumpAndSettle();
      expect(valueOf(tester, SemanticsIds.chartSetupBucket), 'Month');

      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        outcome.result,
        _stored.copyWith(kind: ChartKind.bar, bucket: ChartBucket.month),
      );
    });

    testWidgets('a week or a month shows the average off and disabled in '
        'place; the choice is kept, saved, and back on with Day (L72)', (
      tester,
    ) async {
      final outcome = await open(tester, initial: _stored);
      expect(average(tester).value, isTrue);
      final height = tester.getSize(byId(SemanticsIds.chartSetupAverage));

      await tap(tester, byId(SemanticsIds.chartSetupBucket));
      await tester.tap(byId(SemanticsIds.chartSetupBucketItem('week')));
      await tester.pumpAndSettle();
      expect(average(tester).value, isFalse);
      expect(average(tester).onChanged, isNull);
      expect(tester.getSize(byId(SemanticsIds.chartSetupAverage)), height);
      // A tap on a disabled switch writes nothing.
      await tap(tester, byId(SemanticsIds.chartSetupAverage));
      expect(average(tester).value, isFalse);

      await tap(tester, byId(SemanticsIds.chartSetupBucket));
      await tester.tap(byId(SemanticsIds.chartSetupBucketItem('day')));
      await tester.pumpAndSettle();
      expect(average(tester).value, isTrue);
      expect(average(tester).onChanged, isNotNull);

      await tap(tester, byId(SemanticsIds.chartSetupBucket));
      await tester.tap(byId(SemanticsIds.chartSetupBucketItem('month')));
      await tester.pumpAndSettle();
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(
        outcome.result,
        _stored.copyWith(bucket: ChartBucket.month),
        reason: 'the average is saved as chosen',
      );
    });

    testWidgets('a chart grouped by week opens with the switch off; a chart '
        'stored without the average keeps it off with Day', (tester) async {
      await open(tester, initial: _stored.copyWith(bucket: ChartBucket.week));
      expect(valueOf(tester, SemanticsIds.chartSetupBucket), 'Week');
      expect(average(tester).value, isFalse);
      expect(average(tester).onChanged, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await open(
        tester,
        initial: _stored.copyWith(bucket: ChartBucket.week, average: false),
      );
      await tap(tester, byId(SemanticsIds.chartSetupBucket));
      await tester.tap(byId(SemanticsIds.chartSetupBucketItem('day')));
      await tester.pumpAndSettle();
      expect(average(tester).value, isFalse);
      expect(average(tester).onChanged, isNotNull);
    });

    testWidgets('a value\'s sheet names the fold by the chart\'s bucket as '
        'the setup holds it', (tester) async {
      await open(tester, initial: _stored);
      for (final (id, label) in [
        ('day', 'Several on one day'),
        ('week', 'Several in one week'),
        ('month', 'Several in one month'),
      ]) {
        await tap(tester, byId(SemanticsIds.chartSetupBucket));
        await tester.tap(byId(SemanticsIds.chartSetupBucketItem(id)));
        await tester.pumpAndSettle();
        await tap(tester, byId(SemanticsIds.chartSetupValue(0)));
        expect(find.byType(ChartValueSheet), findsOneWidget);
        expect(find.text(label), findsOneWidget, reason: id);
        await tester.tap(byId(SemanticsIds.chartValueClose));
        await tester.pumpAndSettle();
      }
    });
  });

  group('Dates (dates.md §2)', () {
    testWidgets('the row shows Any date and each example, at one height, '
        'and the rows under it stay put', (tester) async {
      // Tall enough that the Dates sheet's Custom row is on the surface.
      await open(tester, initial: _stored, surface: const Size(800, 1000));
      expect(datesValue(tester), 'Any date');
      final height = tester.getSize(byId(SemanticsIds.chartSetupDates)).height;
      // Opens on stands right under the Dates row (dates.md §8).
      double opensOnGap() =>
          tester.getRect(byId(SemanticsIds.chartSetupRange)).top -
          tester.getRect(byId(SemanticsIds.chartSetupDates)).bottom;
      final gap = opensOnGap();
      for (var i = 0; i < NoteChartDateFormat.premade.length; i++) {
        await chooseDates(tester, SemanticsIds.chartDatesPremade(i));
        expect(datesValue(tester), example(NoteChartDateFormat.premade[i]));
        expect(
          tester.getSize(byId(SemanticsIds.chartSetupDates)).height,
          height,
        );
        expect(opensOnGap(), gap);
      }
      await tap(tester, byId(SemanticsIds.chartSetupDates));
      await tester.tap(byId(SemanticsIds.chartDatesCustom));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.chartDatesCustomField),
          matching: find.byType(EditableText),
        ),
        'dd-MM-yyyy',
      );
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartDatesDone));
      await tester.pumpAndSettle();
      expect(datesValue(tester), example('dd-MM-yyyy'));
      expect(tester.getSize(byId(SemanticsIds.chartSetupDates)).height, height);
    });

    testWidgets('a stored custom format shows its example and is saved '
        'untouched', (tester) async {
      final held = _stored.copyWith(
        source: const NotesChartSource(
          noteIds: ['a', 'b', 'c'],
          dates: 'd-M-yyyy',
        ),
      );
      final outcome = await open(tester, initial: held);
      expect(datesValue(tester), example('d-M-yyyy'));

      await pick(tester, SemanticsIds.chartSetupRange, '6 months');
      await tap(tester, byId(SemanticsIds.chartSetupSave));
      expect(outcome.result, held.copyWith(range: ChartRange.m6));
    });

    testWidgets('it drops focus, opens one sheet on a double tap, and a '
        'cancel keeps the form clean', (tester) async {
      final outcome = await open(
        tester,
        initial: _stored,
        surface: const Size(360, 780),
      );
      nameField(tester).focusNode.requestFocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(byId(SemanticsIds.chartSetupDates));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartSetupDates));
      await tester.tap(byId(SemanticsIds.chartSetupDates), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ChartDatesSheet), findsOneWidget);
      expect(nameField(tester).focusNode.hasFocus, isFalse);
      expect(dateCounts.asked, hasLength(1));

      await tester.tap(byId(SemanticsIds.chartDatesClose));
      await tester.pumpAndSettle();
      expect(find.byType(ChartDatesSheet), findsNothing);
      await tester.tap(byId(SemanticsIds.chartSetupClose));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a format chosen marks the form dirty', (tester) async {
      await open(tester, initial: _stored);
      await chooseDates(tester, SemanticsIds.chartDatesPremade(0));
      await tester.tap(byId(SemanticsIds.chartSetupClose));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('the counts are asked for with the chart\'s notes, and not '
        'at all with none', (tester) async {
      dateCounts.counts = {
        for (final format in NoteChartDateFormat.premade) format: 0,
        'dd.MM.yyyy': 38,
      };
      await open(tester, initial: _stored);
      await tap(tester, byId(SemanticsIds.chartSetupDates));
      expect(dateCounts.asked, [
        ['a', 'b', 'c'],
      ]);
      expect(countsShown(tester), [
        '38 dates found',
        for (var i = 1; i < NoteChartDateFormat.premade.length; i++)
          'None found',
      ]);
    });

    testWidgets('a chart with no notes counts nothing', (tester) async {
      await open(tester);
      await tap(tester, byId(SemanticsIds.chartSetupDates));
      expect(dateCounts.asked, isEmpty);
      expect(countsShown(tester), everyElement('No notes yet'));
    });

    testWidgets('the hint line writes a line for a label, a date for a '
        'pattern or no value, in the chart\'s format', (tester) async {
      await open(tester, initial: _stored);
      expect(
        hintOf(tester).text,
        'Write lines like ${example('dd.MM.yyyy')} 92.5 kg',
      );
      // The sample stands apart from its sentence by weight as well as ink:
      // in dark the two greys are close.
      final sample = (hintOf(tester).span! as TextSpan).children![1];
      expect(sample.style!.fontWeight, FontWeight.w500);
      await chooseDates(tester, SemanticsIds.chartDatesPremade(4));
      expect(
        hintOf(tester).text,
        'Write lines like ${example('yyyy-MM-dd')} 92.5 kg',
      );
    });

    testWidgets('a line the chart would not read is never offered: a value '
        'that leaves out its own label gives the date alone', (tester) async {
      await open(
        tester,
        initial: _stored.copyWith(
          series: const [
            ChartSeries(name: 'Weight', key: 'kg', skip: ['kg']),
          ],
        ),
      );
      expect(hintOf(tester).text, 'Write dates like ${example('dd.MM.yyyy')}');

      await tester.pumpWidget(const SizedBox.shrink());
      await open(
        tester,
        initial: _stored.copyWith(
          series: const [ChartSeries(name: 'Weight', key: 'kg')],
        ),
      );
      expect(
        hintOf(tester).text,
        'Write lines like ${example('dd.MM.yyyy')} 92.5 kg',
      );
    });

    testWidgets('a value found by a pattern, or none, gives a date', (
      tester,
    ) async {
      await open(
        tester,
        initial: _stored.copyWith(
          series: const [
            ChartSeries(
              name: 'Weight',
              mode: ChartSeriesMode.pattern,
              key: r'(\d+)kg',
            ),
          ],
        ),
      );
      expect(hintOf(tester).text, 'Write dates like ${example('dd.MM.yyyy')}');
      await tap(tester, byId(SemanticsIds.chartSetupValueRemove(0)));
      expect(hintOf(tester).text, 'Write dates like ${example('dd.MM.yyyy')}');
    });

    testWidgets('German writes the sample with its decimal comma', (
      tester,
    ) async {
      await open(tester, initial: _stored, locale: const Locale('de'));
      expect(
        hintOf(tester).text,
        'Zeilen so schreiben: ${example('dd.MM.yyyy', locale: 'de')} 92,5 kg',
      );
    });

    testWidgets('a stored format this build cannot read reads in error '
        '(L44)', (tester) async {
      await open(
        tester,
        initial: _stored.copyWith(
          source: const NotesChartSource(
            noteIds: ['a', 'b', 'c'],
            dates: 'ddMMyyyy',
          ),
        ),
      );
      final error = Theme.of(
        tester.element(find.byType(ChartSetupSheet)),
      ).colorScheme.error;
      final row = tester.widget<FormPickerRow>(
        find.ancestor(
          of: byId(SemanticsIds.chartSetupDates),
          matching: find.byType(FormPickerRow),
        ),
      );
      expect(row.value, 'ddMMyyyy');
      expect(row.valueColor, error);
      expect(hintOf(tester).text, "This date format can't be read");
      expect(hintOf(tester).error, isTrue);
    });

    testWidgets('chart-setup-date-order is gone', (tester) async {
      await open(tester, initial: _stored);
      expect(byId('chart-setup-date-order'), findsNothing);
      expect(byId(SemanticsIds.chartSetupDates), findsOneWidget);
    });
  });

  testWidgets('focus is dropped before each menu, the picker and a value\'s '
      'sheet', (tester) async {
    await open(tester, initial: _stored, surface: const Size(360, 780));
    // Asked for in place: a tap would scroll the body back to the name.
    Future<void> focusName() async {
      nameField(tester).focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(nameField(tester).focusNode.hasFocus, isTrue);
    }

    await focusName();
    await tap(tester, byId(SemanticsIds.chartSetupRange));
    expect(nameField(tester).focusNode.hasFocus, isFalse);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await focusName();
    await tap(tester, byId(SemanticsIds.chartSetupAddNote));
    expect(picker.focusWhenAsked, isFalse);

    await focusName();
    await tap(tester, byId(SemanticsIds.chartSetupValue(0)));
    expect(find.byType(ChartValueSheet), findsOneWidget);
    expect(nameField(tester).focusNode.hasFocus, isFalse);
    // A route hands the focus back to the field that had it when it was
    // pushed: dropped first, the name stays unfocused when the sheet closes.
    await tester.tap(byId(SemanticsIds.chartValueClose));
    await tester.pumpAndSettle();
    expect(find.byType(ChartValueSheet), findsNothing);
    expect(nameField(tester).focusNode.hasFocus, isFalse);
  });

  testWidgets('targets are 48 dp, labelled, and their text reads', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, initial: _stored, surface: const Size(360, 780));
    await targetsAre48(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  // Last in the file: the real fonts stay loaded for every test after them.
  group('real fonts', () {
    setUpAll(loadGoldenFonts);

    testWidgets('de at 2.0 on 360 × 780: nothing overflows, no text is cut, '
        'the title stacks under ✕ · Speichern, every target is 48 dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final errors = await layoutErrorsDuring(() async {
        await open(
          tester,
          initial: _stored,
          locale: const Locale('de'),
          scale: 2.0,
          surface: const Size(360, 780),
        );
      });
      expect(errors, isEmpty);
      expect(
        tester.getRect(find.text('Diagramm bearbeiten')).top,
        greaterThanOrEqualTo(
          tester.getRect(byId(SemanticsIds.chartSetupClose)).bottom,
        ),
      );
      final sheet = find.byType(ChartSetupSheet);
      expect(textCuts(tester, sheet), isEmpty);
      await targetsAre48(tester);
      // The body scrolls at 2.0: what stands under the first screen is
      // judged where it is drawn.
      await tester.ensureVisible(find.text('Öffnet mit'));
      await tester.pumpAndSettle();
      expect(textCuts(tester, sheet), isEmpty);
      handle.dispose();
    });

    testWidgets('de at 2.0 on 360 × 780: the reference lines overflow '
        'nothing, and a long name gives way to its number', (tester) async {
      const long = 'Gewicht am Anfang des Jahres 26';
      final errors = await layoutErrorsDuring(() async {
        await open(
          tester,
          initial: _stored.copyWith(
            lines: const [
              ChartReferenceLine(name: long, at: 95.25),
              ChartReferenceLine(at: 80),
            ],
          ),
          locale: const Locale('de'),
          scale: 2.0,
          surface: const Size(360, 780),
        );
        await tester.ensureVisible(byId(SemanticsIds.chartSetupAddLine));
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty);
      expect(
        textCuts(tester, find.byType(ChartSetupSheet), except: {long}),
        isEmpty,
      );
    });

    testWidgets('at 2.0 on 360 × 780 a window in another year shows whole '
        'in Opens on, its year included, in en, de and ro', (tester) async {
      final year = _today.year;
      final day = DateTime(year - 1, 9, 24);
      final windows = [
        ChartSpan(firstDay: chartDayOfDate(day), lastDay: chartDayOfDate(day)),
        ChartSpan(
          firstDay: chartDayOfDate(DateTime(year - 1, 9, 28)),
          lastDay: chartDayOfDate(DateTime(year, 9, 28)),
        ),
      ];
      for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
        for (final window in windows) {
          await tester.pumpWidget(const SizedBox.shrink());
          await open(
            tester,
            initial: _stored.copyWith(span: window),
            locale: locale,
            scale: 2.0,
            surface: const Size(360, 780),
          );
          final row = byId(SemanticsIds.chartSetupRange);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          final reason = '$locale ${window.firstDay}';
          expect(textCuts(tester, row), isEmpty, reason: reason);
          expect(
            find.descendant(
              of: row,
              matching: find.textContaining('${year - 1}'),
            ),
            findsOneWidget,
            reason: reason,
          );
        }
      }
    });

    testWidgets('at 2.0 the Dates row is one height whatever it says, in '
        'en, de and ro (L38)', (tester) async {
      for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
        final heights = <String, double>{};
        for (final dates in [
          null,
          ...NoteChartDateFormat.premade,
          'dd --- MMMM --- yyyy',
        ]) {
          await tester.pumpWidget(const SizedBox.shrink());
          await open(
            tester,
            initial: _stored.copyWith(
              source: NotesChartSource(
                noteIds: const ['a', 'b', 'c'],
                dates: dates,
              ),
            ),
            locale: locale,
            scale: 2.0,
            surface: const Size(360, 780),
          );
          heights['$dates'] = tester
              .getSize(byId(SemanticsIds.chartSetupDates))
              .height;
        }
        expect(
          heights.values.toSet(),
          hasLength(1),
          reason: '${locale.languageCode}: $heights',
        );
      }
    });

    testWidgets('at 2.0 on 360 × 780 the After today row shows each choice '
        'whole, at one height, in en, de and ro (§13.6)', (tester) async {
      for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
        final heights = <ChartLater, double>{};
        for (final later in ChartLater.values) {
          await tester.pumpWidget(const SizedBox.shrink());
          final errors = await layoutErrorsDuring(() async {
            await open(
              tester,
              initial: _stored.copyWith(later: later),
              locale: locale,
              scale: 2.0,
              surface: const Size(360, 780),
            );
          });
          final reason = '${locale.languageCode} ${later.name}';
          expect(errors, isEmpty, reason: reason);
          final row = byId(SemanticsIds.chartSetupLater);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          expect(textCuts(tester, row), isEmpty, reason: reason);
          heights[later] = tester.getSize(row).height;
        }
        expect(
          heights.values.toSet(),
          hasLength(1),
          reason: '${locale.languageCode}: $heights',
        );
      }
    });

    testWidgets('at 2.0 on 360 × 780 Type and Group by show each choice '
        'whole, at one height, in en, de and ro (§14)', (tester) async {
      for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
        final heights = <String, List<double>>{};
        for (final (kind, bucket) in [
          for (final kind in ChartKind.values)
            for (final bucket in ChartBucket.values) (kind, bucket),
        ]) {
          await tester.pumpWidget(const SizedBox.shrink());
          final errors = await layoutErrorsDuring(() async {
            await open(
              tester,
              initial: _stored.copyWith(kind: kind, bucket: bucket),
              locale: locale,
              scale: 2.0,
              surface: const Size(360, 780),
            );
          });
          final reason = '${locale.languageCode} ${kind.name} ${bucket.name}';
          expect(errors, isEmpty, reason: reason);
          final sizes = <double>[];
          for (final id in [
            SemanticsIds.chartSetupKind,
            SemanticsIds.chartSetupBucket,
            SemanticsIds.chartSetupAverage,
          ]) {
            final row = byId(id);
            await tester.ensureVisible(row);
            await tester.pumpAndSettle();
            expect(textCuts(tester, row), isEmpty, reason: '$reason $id');
            sizes.add(tester.getSize(row).height);
          }
          heights[reason] = sizes;
        }
        expect(
          {for (final sizes in heights.values) sizes.join(' ')},
          hasLength(1),
          reason: '${locale.languageCode}: $heights',
        );
      }
    });

    for (final (locale, scale, expected) in const [
      ('en', 1.0, [62.0, 48.0, 62.0, 62.0, 62.0]),
      // The hint takes two lines here and the reason one: only the reserved
      // templates keep Month as tall as Day.
      ('ro', 1.0, [76.0, 48.0, 62.0, 76.0, 62.0]),
      ('ro', 1.3, [92.0, 48.0, 69.0, 92.0, 92.0]),
      ('de', 2.0, [132.0, 100.0, 132.0, 168.0, 208.0]),
    ]) {
      testWidgets('$locale at $scale on 360: the Lines group is one height '
          'with the trend on, off and under Month, with nothing cut '
          '(lines.md §9)', (tester) async {
        final states = <List<Rect>>[];
        for (final chart in [
          _stored,
          _stored.copyWith(average: false),
          _stored.copyWith(bucket: ChartBucket.month),
        ]) {
          await tester.pumpWidget(const SizedBox.shrink());
          final errors = await layoutErrorsDuring(() async {
            await open(
              tester,
              initial: chart,
              locale: Locale(locale),
              scale: scale,
              surface: const Size(360, 780),
            );
          });
          expect(errors, isEmpty);
          final robot = ChartSetupLinesRobot(tester);
          states.add(robot.rects);
          for (final id in ChartSetupLinesRobot.switches) {
            expect(textCuts(tester, robot.byId(id)), isEmpty, reason: id);
          }
        }
        expect(states[1], states[0]);
        expect(states[2], states[0]);
        final heights = [for (final rect in states[0]) rect.height];
        for (var i = 0; i < expected.length; i++) {
          expect(
            heights[i],
            moreOrLessEquals(expected[i], epsilon: 1),
            reason: 'row $i of $heights',
          );
        }
      });
    }
  });
}
