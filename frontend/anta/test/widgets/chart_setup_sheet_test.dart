import 'package:flutter/rendering.dart' show RenderParagraph;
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

import 'support/layout_errors.dart';

/// What `ChartSetupSheet.show` resolved to.
class _Outcome {
  SavedChart? result;
  bool returned = false;
}

/// The notes seam: names what it knows, records every question.
class _FakeNotes {
  _FakeNotes(this.known);

  final Map<String, ChartNoteEntry> known;
  final List<List<String>> asked = [];

  Future<List<ChartNoteEntry>> call(List<String> ids) async {
    asked.add(ids);
    return [for (final id in ids) ?known[id]];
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
  });

  group('leaving', () {
    for (final (how, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('✕', (tester) => tester.tap(byId(SemanticsIds.chartSetupClose))),
      ('the barrier', (tester) => tester.tapAt(const Offset(10, 10))),
      ('back', (tester) => tester.binding.handlePopRoute()),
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
          monthFirst: true,
        ),
      ),
    );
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
  });

  testWidgets('de at 2.0 on 360 × 780: nothing overflows, no label is cut, '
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
    // The title is left out: the test's box font draws "bearbeiten" wider
    // than the line, which Roboto does not (checked in a real-font render).
    for (final text in [
      'Weight log 2026',
      'Notiz nicht gefunden',
      'Noch nicht verfügbar',
      'Notiz hinzufügen',
      'Wert hinzufügen',
      '7-Tage-Schnitt',
      'Daten wie 03/04',
      'Tag zuerst',
      'Öffnet mit',
      '1J',
    ]) {
      final target = find.text(text).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: text);
      expect(
        tester.renderObject<RenderParagraph>(target).didExceedMaxLines,
        isFalse,
        reason: text,
      );
    }
    // The name field's node is its one text line: the title row around it
    // focuses the field from anywhere in its 56 dp, so the row is the
    // target and the guideline may name that node alone.
    final name = tester.getSemantics(byId(SemanticsIds.chartSetupName));
    final targets = await androidTapTargetGuideline.evaluate(tester);
    final named = RegExp(
      r'SemanticsNode#(\d+)\(',
    ).allMatches(targets.reason ?? '').map((match) => match.group(1));
    expect(targets.passed || named.isNotEmpty, isTrue);
    expect(named.toSet(), everyElement('${name.id}'));
    handle.dispose();
  });
}
