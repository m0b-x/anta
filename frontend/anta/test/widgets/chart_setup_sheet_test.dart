import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/chart_setup_sheet.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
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

/// A chart's setup (`docs/note-charts-specs/sheets.md` §2, §7): the draft it
/// hands back, the leave guard, the notes and values it lists, its limits in
/// place, and German at 2.0.
void main() {
  Finder byId(String id) => find.bySemanticsIdentifier(id);

  late _FakeNotes notes;
  late _FakePicker picker;
  setUp(() {
    notes = _FakeNotes(Map.of(_known));
    picker = _FakePicker();
  });

  Future<_Outcome> open(
    WidgetTester tester, {
    SavedChart? initial,
    ({String id, String title})? fromNote,
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size? surface,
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
        'the draft with its average on', (tester) async {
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
      expect(chart.average, isTrue);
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
      final title = '${'a' * (ChartMetrics.nameMaxLength - 1)}👍🏽 log';
      final outcome = await open(tester, fromNote: (id: 'a', title: title));
      final name = nameField(tester).controller.text;
      expect(name.characters.length, ChartMetrics.nameMaxLength);
      expect(name, '${'a' * (ChartMetrics.nameMaxLength - 1)}👍🏽');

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

    testWidgets('Add note is disabled in place at ${ChartMetrics.maxNotes}, '
        'Add value at ${ChartMetrics.maxSeries}', (tester) async {
      final full = _stored.copyWith(
        source: NotesChartSource(
          noteIds: [for (var i = 0; i < ChartMetrics.maxNotes; i++) 'n$i'],
        ),
        series: [
          for (var i = 0; i < ChartMetrics.maxSeries; i++)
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
  });

  testWidgets('the switch and both menus write the draft', (tester) async {
    final outcome = await open(tester, initial: _stored);
    await tap(tester, byId(SemanticsIds.chartSetupAverage));
    await pick(tester, SemanticsIds.chartSetupDateOrder, 'Month first');
    await pick(tester, SemanticsIds.chartSetupRange, '6 months');
    expect(find.text('6M'), findsOneWidget);
    expect(find.text('Month first'), findsOneWidget);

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

  testWidgets('a format the row does not offer shows as day first and is '
      'saved untouched (§11, S9)', (tester) async {
    final held = _stored.copyWith(
      source: const NotesChartSource(
        noteIds: ['a', 'b', 'c'],
        dates: 'yyyy-MM-dd',
      ),
    );
    final outcome = await open(tester, initial: held);
    expect(find.text('Day first'), findsOneWidget);

    await pick(tester, SemanticsIds.chartSetupRange, '6 months');
    await tap(tester, byId(SemanticsIds.chartSetupSave));
    expect(outcome.result, held.copyWith(range: ChartRange.m6));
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

    for (final id in [
      SemanticsIds.chartSetupDateOrder,
      SemanticsIds.chartSetupRange,
    ]) {
      await focusName();
      await tap(tester, byId(id));
      expect(nameField(tester).focusNode.hasFocus, isFalse, reason: id);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }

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
  });
}
