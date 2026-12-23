import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

/// What `ChartValueSheet.show` resolved to.
class _Outcome {
  ChartSeries? result;
  bool returned = false;
}

/// The preview seam: records every read and answers with [answer], throws
/// [error], or holds the read open while [hold] is set.
class _FakePreview {
  final List<ChartSeries> asked = [];
  final List<NotesChartSource> sources = [];
  ChartPreview answer = const ChartPreviewFound();
  Object? error;
  Completer<ChartPreview>? hold;

  Future<ChartPreview> call(ChartSeries series, NotesChartSource source) {
    asked.add(series);
    sources.add(source);
    if (error case final error?) return Future.error(error);
    return hold?.future ?? Future.value(answer);
  }
}

ChartPreviewFound _found(int rows, {int undated = 2, int afterToday = 1}) =>
    ChartPreviewFound(
      readings: [
        for (var i = 0; i < rows; i++)
          ChartPreviewReading(
            day: DateTime(2026, 12, 13 - i),
            value: 92.5 + i / 10,
          ),
      ],
      values: rows == 0 ? 0 : 342,
      undated: undated,
      afterToday: afterToday,
    );

const _weight = ChartSeries(name: 'Weight', key: 'kg', goal: 90);
const _source = NotesChartSource(noteIds: ['a', 'b'], dates: 'MM/dd/yyyy');
const _phone = Size(360, 780);

/// A value's sheet (`docs/note-charts-specs/sheets.md` §3, §7): its draft,
/// what holds Done, the preview box of one height in every state, the
/// slots, and the key kept above the keyboard with the preview under it.
void main() {
  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Future<_Outcome> open(
    WidgetTester tester, {
    ChartSeries? initial = _weight,
    Set<int> taken = const {},
    required _FakePreview preview,
    Locale locale = const Locale('en'),
    double scale = 1.0,
  }) async {
    // At 1.0 the whole sheet stands on the phone, so every row is tapped
    // where it is drawn.
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = _phone;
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
                outcome.result = await ChartValueSheet.show(
                  context,
                  initial: initial,
                  takenSlots: taken,
                  source: _source,
                  readPreview: preview.call,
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
    if (preview.hold == null) {
      await tester.pumpAndSettle();
    } else {
      // The first read's spinner never settles.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    return outcome;
  }

  bool doneEnabled(WidgetTester tester) =>
      tester
          .widget<FormHeaderTextButton>(find.byType(FormHeaderTextButton))
          .onPressed !=
      null;

  Finder field(String id) =>
      find.descendant(of: byId(id), matching: find.byType(EditableText));

  TextEditingController controllerOf(WidgetTester tester, String id) =>
      tester.widget<EditableText>(field(id)).controller;

  Future<void> type(WidgetTester tester, String id, String text) async {
    await tester.enterText(field(id), text);
    await tester.pump();
  }

  Future<void> pick(WidgetTester tester, String id, String item) async {
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  Future<void> done(WidgetTester tester) async {
    await tester.tap(byId(SemanticsIds.chartValueDone));
    await tester.pumpAndSettle();
  }

  Rect previewRect(WidgetTester tester) =>
      tester.getRect(byId(SemanticsIds.chartValuePreview));

  /// Switches the mode with a key that reads, then with a blank key — whose
  /// two hints differ in length — and finds the key's text where it was,
  /// and the box and the row under it where they were. The field itself is
  /// as tall as its own hint inside the row, which the taller hint sizes.
  Future<void> modeChangeMovesNothing(
    WidgetTester tester,
    Locale locale,
    double scale,
  ) async {
    final (label, pattern) = locale.languageCode == 'en'
        ? ('Label', 'Pattern')
        : ('Bezeichnung', 'Muster');
    final preview = _FakePreview()..answer = _found(5);
    await open(tester, preview: preview, locale: locale, scale: scale);
    // On the screen until the key is focused, so a pick that scrolled the
    // body would fail; after it, against the body's top, so the scroll that
    // brings the mode row back into view is not taken for a move: the
    // focused key reveals the preview, and at de 2.0 that scrolls Found by
    // under the header.
    Map<String, Object> rects({bool fromBody = false}) {
      final origin = fromBody
          ? tester.getTopLeft(byId(SemanticsIds.chartValueName))
          : Offset.zero;
      return {
        SemanticsIds.chartValueKey:
            tester.getTopLeft(field(SemanticsIds.chartValueKey)) - origin,
        for (final id in [
          SemanticsIds.chartValuePreview,
          SemanticsIds.chartValueFold,
        ])
          id: tester.getRect(byId(id)).shift(-origin),
      };
    }

    final before = rects();
    final asked = preview.asked.length;
    await pick(tester, SemanticsIds.chartValueMode, pattern);
    expect(preview.asked, hasLength(asked + 1));
    expect(rects(), before);

    await type(tester, SemanticsIds.chartValueKey, '');
    await tester.pumpAndSettle();
    final blank = rects(fromBody: true);
    await tester.ensureVisible(byId(SemanticsIds.chartValueMode));
    await tester.pumpAndSettle();
    await pick(tester, SemanticsIds.chartValueMode, label);
    await type(tester, SemanticsIds.chartValueKey, '');
    await tester.pumpAndSettle();
    expect(rects(fromBody: true), blank);
  }

  group('leaving', () {
    testWidgets('Done returns the draft as edited', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      final outcome = await open(tester, preview: preview);

      // The menu and the swatch first: the fields' own reveals scroll the
      // body, and the swatches stand under the fold (dates.md §4).
      await pick(tester, SemanticsIds.chartValueFold, 'Average');
      await tester.ensureVisible(byId(SemanticsIds.chartValueColour(2)));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartValueColour(2)));
      await tester.pumpAndSettle();
      await type(tester, SemanticsIds.chartValueName, ' Body weight ');
      await type(tester, SemanticsIds.chartValueKey, ' kgs ');
      await type(tester, SemanticsIds.chartValueGoal, '88,5');
      await tester.pumpAndSettle();
      await done(tester);

      expect(outcome.returned, isTrue);
      expect(
        outcome.result,
        const ChartSeries(
          name: 'Body weight',
          key: 'kgs',
          fold: ChartFold.average,
          goal: 88.5,
          colour: 2,
        ),
      );
    });

    testWidgets('Done on a value left as it opened hands back the value '
        'itself, its spaces and its stored goal kept', (tester) async {
      const stored = ChartSeries(name: ' Weight ', key: 'kg', goal: 92.555);
      final outcome = await open(
        tester,
        initial: stored,
        preview: _FakePreview(),
      );
      expect(controllerOf(tester, SemanticsIds.chartValueGoal).text, '92.56');
      await done(tester);
      expect(identical(outcome.result, stored), isTrue);
    });

    testWidgets('Done on an edited value hands back what this build does '
        'not read of it (§16 DN)', (tester) async {
      const stored = ChartSeries(
        name: 'Weight',
        key: 'kg',
        unread: {
          'unit': {
            'a': [1],
          },
        },
      );
      final outcome = await open(
        tester,
        initial: stored,
        preview: _FakePreview()..answer = _found(5),
      );
      await type(tester, SemanticsIds.chartValueName, 'Body weight');
      await tester.pumpAndSettle();
      await done(tester);
      expect(outcome.result!.name, 'Body weight');
      expect(outcome.result!.unread, stored.unread);
    });

    for (final (how, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('✕', (tester) => tester.tap(byId(SemanticsIds.chartValueClose))),
      ('the barrier', (tester) => tester.tapAt(const Offset(10, 10))),
      ('back', (tester) => tester.binding.handlePopRoute()),
    ]) {
      testWidgets('$how returns null', (tester) async {
        final outcome = await open(tester, preview: _FakePreview());
        await type(tester, SemanticsIds.chartValueName, 'Changed');
        await leave(tester);
        await tester.pumpAndSettle();
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }
  });

  group('the goal', () {
    testWidgets('reads as a value in a note reads (U)', (tester) async {
      for (final (typed, goal) in <(String, num?)>[
        ('10,000', 10000),
        ('92,5', 92.5),
        ('92.5', 92.5),
        ('92.500', 92500),
        ('85', 85),
        ('.5', 0.5),
        (',500', 0.5),
        ('-5', -5),
        ('−5', -5),
        ('-92,5', -92.5),
        ('-10,000', -10000),
        ('-.5', -0.5),
        ('-0', 0),
        ('', null),
      ]) {
        final outcome = await open(tester, preview: _FakePreview());
        await type(tester, SemanticsIds.chartValueGoal, typed);
        await done(tester);
        expect(outcome.result!.goal, goal, reason: typed);
        if (goal != null && goal == goal.truncate()) {
          expect(outcome.result!.goal, isA<int>(), reason: typed);
        }
      }
    });

    testWidgets('takes a minus only in front and refuses a letter, stops at '
        'its length, and holds Done while it reads as no number', (
      tester,
    ) async {
      final outcome = await open(tester, preview: _FakePreview());
      final goal = controllerOf(tester, SemanticsIds.chartValueGoal);
      await type(tester, SemanticsIds.chartValueGoal, '-12.5');
      for (final refused in ['--5', '5-', '1-2', '- 5', '–5', '12a']) {
        await type(tester, SemanticsIds.chartValueGoal, refused);
        expect(goal.text, '-12.5', reason: refused);
      }

      for (final unread in ['92,', '1,2,3', '.', '-', '-.', '..5']) {
        await type(tester, SemanticsIds.chartValueGoal, unread);
        expect(goal.text, unread);
        expect(doneEnabled(tester), isFalse, reason: unread);
      }

      await type(tester, SemanticsIds.chartValueGoal, '9' * 25);
      expect(goal.text, '9' * ChartLimits.goalMaxLength);
      expect(doneEnabled(tester), isTrue);
      await done(tester);
      expect(outcome.result!.goal, 999999999999999);
      expect(outcome.result!.goal, isA<int>());
    });

    testWidgets('a minus takes none of the length', (tester) async {
      final digits = '9' * ChartLimits.goalMaxLength;
      final outcome = await open(tester, preview: _FakePreview());
      final goal = controllerOf(tester, SemanticsIds.chartValueGoal);
      await type(tester, SemanticsIds.chartValueGoal, digits);
      await type(tester, SemanticsIds.chartValueGoal, '-$digits');
      expect(goal.text, '-$digits');
      await type(tester, SemanticsIds.chartValueGoal, '-${digits}9');
      expect(goal.text, '-$digits');
      await type(tester, SemanticsIds.chartValueGoal, digits);
      expect(goal.text, digits);
      await type(tester, SemanticsIds.chartValueGoal, '−$digits');
      await done(tester);
      expect(outcome.result!.goal, -999999999999999);
    });

    testWidgets('a long stored goal below zero can be edited to its last '
        'digit', (tester) async {
      final outcome = await open(
        tester,
        initial: const ChartSeries(
          name: 'Change',
          key: 'kg',
          goal: -999999999999,
        ),
        preview: _FakePreview(),
      );
      final goal = controllerOf(tester, SemanticsIds.chartValueGoal);
      expect(goal.text, '-999,999,999,999');
      await type(tester, SemanticsIds.chartValueGoal, '-999,999,999,998');
      await done(tester);
      expect(outcome.result!.goal, -999999999998);
    });

    testWidgets('its length is counted in digits: a long stored goal loses '
        'one character at a time, and its marks take none', (tester) async {
      final outcome = await open(
        tester,
        initial: const ChartSeries(
          name: 'Steps',
          key: 'steps',
          goal: 1234567890123.5,
        ),
        preview: _FakePreview(),
      );
      final goal = controllerOf(tester, SemanticsIds.chartValueGoal);
      expect(goal.text, '1,234,567,890,123.5');
      await type(tester, SemanticsIds.chartValueGoal, '1,234,567,890,123.');
      expect(goal.text, '1,234,567,890,123.');
      await type(tester, SemanticsIds.chartValueGoal, '-1,234,567,890,123.45');
      expect(goal.text, '-1,234,567,890,123.45');
      await type(tester, SemanticsIds.chartValueGoal, '-1,234,567,890,123.456');
      expect(goal.text, '-1,234,567,890,123.45');
      await done(tester);
      expect(outcome.result!.goal, -1234567890123.45);
    });

    testWidgets('a goal that rounds to nothing opens as 0 and is kept', (
      tester,
    ) async {
      for (final stored in [-0.004, 0.004, -0.0]) {
        final series = ChartSeries(name: 'Change', key: 'kg', goal: stored);
        final outcome = await open(
          tester,
          initial: series,
          preview: _FakePreview(),
        );
        expect(
          controllerOf(tester, SemanticsIds.chartValueGoal).text,
          '0',
          reason: '$stored',
        );
        await type(tester, SemanticsIds.chartValueName, 'Renamed');
        await done(tester);
        expect(outcome.result!.goal, stored, reason: '$stored');
      }
    });

    testWidgets('a stored goal opens in the locale\'s number format', (
      tester,
    ) async {
      await open(
        tester,
        initial: const ChartSeries(name: 'Weight', key: 'kg', goal: 92.5),
        locale: const Locale('de'),
        preview: _FakePreview(),
      );
      expect(controllerOf(tester, SemanticsIds.chartValueGoal).text, '92,5');
    });

    testWidgets('a goal below zero reopens as text that reads back as it, in '
        'every language', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        final outcome = await open(
          tester,
          initial: const ChartSeries(name: 'Change', key: 'kg', goal: -1250.5),
          locale: locale,
          preview: _FakePreview(),
        );
        final shown = controllerOf(tester, SemanticsIds.chartValueGoal).text;
        // Typed anew, so the field is read and not the stored goal kept.
        await type(tester, SemanticsIds.chartValueGoal, '');
        await type(tester, SemanticsIds.chartValueGoal, '${shown}0');
        await done(tester);
        expect(outcome.result!.goal, -1250.5, reason: '$locale: $shown');
      }
    });
  });

  group('Done', () {
    testWidgets('is held for a blank name and a blank key', (tester) async {
      await open(tester, preview: _FakePreview());
      expect(doneEnabled(tester), isTrue);

      await type(tester, SemanticsIds.chartValueName, '  ');
      expect(doneEnabled(tester), isFalse);
      await type(tester, SemanticsIds.chartValueName, 'Weight');
      await type(tester, SemanticsIds.chartValueKey, ' ');
      expect(doneEnabled(tester), isFalse);
      await type(tester, SemanticsIds.chartValueKey, 'kg');
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('a new value opens blank, Done held, nothing read', (
      tester,
    ) async {
      final preview = _FakePreview();
      await open(tester, initial: null, preview: preview);
      expect(doneEnabled(tester), isFalse);
      expect(preview.asked, isEmpty);
      expect(find.text('Nothing found yet'), findsOneWidget);
    });

    testWidgets('is held while the pattern cannot be read, says why and '
        'reads nothing', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      final asked = preview.asked.length;
      await type(tester, SemanticsIds.chartValueKey, r'(\d+');
      // Held at once, before the preview's pause has passed.
      expect(doneEnabled(tester), isFalse);
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pump();
      expect(find.text('This pattern cannot be read'), findsOneWidget);
      expect(preview.asked, hasLength(asked));

      await type(tester, SemanticsIds.chartValueKey, r'(\d+)kg');
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('a pattern that runs out says so in the chart\'s words and '
        'does not hold Done', (tester) async {
      final preview = _FakePreview()
        ..answer = const ChartPreviewProblem(CheckPatternProblem.ranOut);
      await open(
        tester,
        initial: const ChartSeries(
          name: 'Weight',
          mode: ChartSeriesMode.pattern,
          key: r'(\d+)kg',
        ),
        preview: preview,
      );
      expect(
        find.text('This pattern takes too long on these notes'),
        findsOneWidget,
      );
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('the sheet leaves the checks\' program cache alone', (
      tester,
    ) async {
      // Fill the checks' cache, the oldest entry first: one more pattern
      // put in it would push that one out.
      const size = 50 * 4;
      final oldest = CheckPattern.programOf(r'oldest(\d+)');
      for (var i = 1; i < size; i++) {
        CheckPattern.programOf('filler$i(\\d+)');
      }
      final preview = _FakePreview()..answer = _found(5);
      await open(
        tester,
        initial: const ChartSeries(
          name: 'Weight',
          mode: ChartSeriesMode.pattern,
          key: r'(\d+)kg',
        ),
        preview: preview,
      );
      for (final key in [r'(\d+)k', r'(\d+', r'(\d+)kgs', r'\d{999}']) {
        await type(tester, SemanticsIds.chartValueKey, key);
        await tester.pump(ChartMetrics.previewDebounce);
      }
      await pick(tester, SemanticsIds.chartValueMode, 'Label');
      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      await tester.pumpAndSettle();
      expect(identical(CheckPattern.programOf(r'oldest(\d+)'), oldest), isTrue);
    });
  });

  group('Found by', () {
    testWidgets('a switch to Pattern starts from the label, so the same '
        'lines are read; the label comes back, and a typed pattern stays', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      final key = controllerOf(tester, SemanticsIds.chartValueKey);

      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      expect(key.text, CheckPattern.seedFrom('kg'));
      expect(preview.asked.last.mode, ChartSeriesMode.pattern);
      expect(preview.asked.last.key, CheckPattern.seedFrom('kg'));
      final seeded = RegExp(CheckPattern.seedFrom('kg')).firstMatch('92.5kg');
      expect(seeded?.group(2), '92.5');

      await type(tester, SemanticsIds.chartValueKey, r'(\d+)\s*kg');
      await pick(tester, SemanticsIds.chartValueMode, 'Label');
      expect(key.text, 'kg');
      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      expect(key.text, r'(\d+)\s*kg');
    });

    testWidgets('a mode change moves nothing, en at 1.0', (tester) async {
      await modeChangeMovesNothing(tester, const Locale('en'), 1.0);
    });
  });

  group('the preview', () {
    testWidgets('reads the draft with the chart\'s notes and date order', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      expect(preview.asked, [_weight]);
      expect(preview.sources, [_source]);
      expect(find.text('Dec 13, 2026'), findsOneWidget);
      expect(find.text('92.5'), findsOneWidget);
      expect(find.text('Dec 9, 2026'), findsOneWidget);
    });

    testWidgets('reads 250 ms after the last keystroke, and at once on a '
        'mode or a fold change', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      expect(preview.asked, hasLength(1));

      await type(tester, SemanticsIds.chartValueKey, 'k');
      await tester.pump(const Duration(milliseconds: 200));
      await type(tester, SemanticsIds.chartValueKey, 'kgs');
      await tester.pump(const Duration(milliseconds: 200));
      expect(preview.asked, hasLength(1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(preview.asked, hasLength(2));
      expect(preview.asked.last.key, 'kgs');

      await pick(tester, SemanticsIds.chartValueFold, 'Highest');
      expect(preview.asked, hasLength(3));
      expect(preview.asked.last.fold, ChartFold.highest);

      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      expect(preview.asked, hasLength(4));
      expect(preview.asked.last.mode, ChartSeriesMode.pattern);
    });

    testWidgets('a caret move or a composing change reads nothing', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      final key = controllerOf(tester, SemanticsIds.chartValueKey);
      key.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump(ChartMetrics.previewDebounce * 2);
      key.value = key.value.copyWith(
        composing: const TextRange(start: 0, end: 2),
      );
      await tester.pump(ChartMetrics.previewDebounce * 2);
      expect(preview.asked, hasLength(1));
    });

    testWidgets('a recompute keeps the last rows drawn until its answer '
        'lands', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      preview.hold = Completer();
      await type(tester, SemanticsIds.chartValueKey, 'kgs');
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pump();
      expect(find.text('Dec 13, 2026'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      preview.hold!.complete(const ChartPreviewFound());
      await tester.pumpAndSettle();
      expect(find.text('Dec 13, 2026'), findsNothing);
      expect(find.text('Nothing found yet'), findsOneWidget);
    });

    testWidgets('an answer overtaken by a newer read is dropped', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      final first = preview.hold = Completer();
      await pick(tester, SemanticsIds.chartValueFold, 'Highest');
      preview.hold = null;
      preview.answer = _found(1);
      await pick(tester, SemanticsIds.chartValueFold, 'Lowest');
      first.complete(const ChartPreviewFound());
      await tester.pumpAndSettle();
      expect(find.text('Dec 13, 2026'), findsOneWidget);
      expect(find.text('Nothing found yet'), findsNothing);
    });

    testWidgets('an answer that lands after a newer keystroke is dropped', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      final first = preview.hold = Completer();
      await pick(tester, SemanticsIds.chartValueFold, 'Highest');
      await type(tester, SemanticsIds.chartValueKey, 'kgs');
      first.complete(const ChartPreviewFound());
      await tester.pump();
      expect(find.text('Dec 13, 2026'), findsOneWidget);
      expect(find.text('Nothing found yet'), findsNothing);

      preview.hold = null;
      preview.answer = _found(2);
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pumpAndSettle();
      expect(preview.asked.last.key, 'kgs');
      expect(find.text('Dec 11, 2026'), findsNothing);
    });

    testWidgets('an answer that lands after the sheet closed is dropped', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      final outcome = await open(tester, preview: preview);
      final held = preview.hold = Completer();
      await pick(tester, SemanticsIds.chartValueFold, 'Highest');
      await tester.tap(byId(SemanticsIds.chartValueClose));
      await tester.pumpAndSettle();
      expect(outcome.returned, isTrue);
      held.complete(_found(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a reader that throws leaves a quiet empty box', (
      tester,
    ) async {
      final preview = _FakePreview()..error = StateError('notes gone');
      await open(tester, preview: preview);
      expect(tester.takeException(), isNull);
      expect(find.text('Nothing found yet'), findsOneWidget);
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('the count line leaves out its zero parts, and stands under '
        'nothing found as the reason for it', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      // A no-break space before each dot: no line of it starts with one.
      expect(
        find.text('342 values · 2 lines without a date · 1 after today'),
        findsOneWidget,
      );

      preview.answer = _found(3, undated: 0, afterToday: 0);
      await pick(tester, SemanticsIds.chartValueFold, 'Total');
      expect(find.text('342 values'), findsOneWidget);

      preview.answer = _found(3, undated: 1, afterToday: 0);
      await pick(tester, SemanticsIds.chartValueFold, 'Last');
      expect(find.text('342 values · 1 line without a date'), findsOneWidget);

      preview.answer = _found(0, undated: 4, afterToday: 1);
      await pick(tester, SemanticsIds.chartValueFold, 'Average');
      expect(find.text('Nothing found yet'), findsOneWidget);
      final count = find.text('4 lines without a date · 1 after today');
      expect(count, findsOneWidget);
      expect(
        tester.getRect(count).top,
        greaterThan(tester.getRect(find.text('Nothing found yet')).bottom),
      );
    });

    for (final (locale, scale, height) in [
      (const Locale('en'), 1.0, 208.0),
      (const Locale('de'), 1.5, 276.0),
      (const Locale('de'), 2.0, 380.0),
    ]) {
      testWidgets('its rect is the same in every state, ${locale.languageCode} '
          'at $scale', (tester) async {
        final preview = _FakePreview()..hold = Completer();
        final errors = await layoutErrorsDuring(() async {
          await open(tester, preview: preview, locale: locale, scale: scale);
        });
        expect(errors, isEmpty);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        final first = previewRect(tester);
        expect(first.height, moreOrLessEquals(height, epsilon: 0.5));

        preview.hold!.complete(_found(5));
        preview.hold = null;
        await tester.pumpAndSettle();
        expect(previewRect(tester), first, reason: 'five rows');

        // Each state is asked for through Found by, which stands above the
        // box and is tapped where it is, so the body never scrolls.
        final (label, pattern) = locale.languageCode == 'en'
            ? ('Label', 'Pattern')
            : ('Bezeichnung', 'Muster');
        for (final (state, answer) in <(String, ChartPreview)>[
          ('two rows', _found(2)),
          ('nothing found', const ChartPreviewFound()),
          ('nothing found with a count', _found(0, undated: 3)),
          ('a problem', const ChartPreviewProblem(CheckPatternProblem.ranOut)),
          ('five rows again', _found(5)),
        ]) {
          preview.answer = answer;
          await pick(tester, SemanticsIds.chartValueMode, pattern);
          await pick(tester, SemanticsIds.chartValueMode, label);
          expect(tester.takeException(), isNull, reason: state);
          expect(previewRect(tester), first, reason: state);
        }
        expect(preview.asked, hasLength(11));
      });
    }
  });

  group('colours', () {
    SemanticsData swatch(WidgetTester tester, int slot) => tester
        .getSemantics(byId(SemanticsIds.chartValueColour(slot)))
        .getSemanticsData();

    testWidgets('a used slot is disabled in place and a new value takes the '
        'first free one', (tester) async {
      final outcome = await open(
        tester,
        initial: null,
        taken: {0, 2},
        preview: _FakePreview(),
      );
      for (var slot = 0; slot < ChartSeries.colourSlots; slot++) {
        expect(byId(SemanticsIds.chartValueColour(slot)), findsOneWidget);
        final data = swatch(tester, slot);
        expect(data.label, 'Colour ${slot + 1}');
        expect(
          data.flagsCollection.isEnabled,
          slot.isOdd ? Tristate.isTrue : Tristate.isFalse,
          reason: 'slot $slot',
        );
        expect(
          data.flagsCollection.isSelected,
          slot == 1 ? Tristate.isTrue : Tristate.isFalse,
          reason: 'slot $slot',
        );
      }

      // The swatches stand under the fold since the leave-out row came
      // (dates.md §4).
      await tester.ensureVisible(byId(SemanticsIds.chartValueColour(0)));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartValueColour(0)));
      await tester.pumpAndSettle();
      expect(swatch(tester, 1).flagsCollection.isSelected, Tristate.isTrue);

      await tester.tap(byId(SemanticsIds.chartValueColour(3)));
      await tester.pumpAndSettle();
      await type(tester, SemanticsIds.chartValueName, 'Reps');
      await type(tester, SemanticsIds.chartValueKey, 'reps');
      await done(tester);
      expect(outcome.result!.colour, 3);
    });

    testWidgets('each target is 48 × 48 dp, side by side with no gap', (
      tester,
    ) async {
      await open(tester, preview: _FakePreview());
      Rect? last;
      for (var slot = 0; slot < ChartSeries.colourSlots; slot++) {
        final rect = tester.getRect(byId(SemanticsIds.chartValueColour(slot)));
        expect(rect.size, const Size.square(48), reason: 'slot $slot');
        if (last != null) expect(rect.left, last.right, reason: 'slot $slot');
        last = rect;
      }
    });
  });

  group('leave out (dates.md §4)', () {
    TextEditingController skip(WidgetTester tester) =>
        controllerOf(tester, SemanticsIds.chartValueSkip);

    testWidgets('opens with the phrases joined, and the draft trims, drops '
        'empties and repeats', (tester) async {
      final outcome = await open(
        tester,
        initial: _weight.copyWith(skip: const ['goal', 'plan']),
        preview: _FakePreview(),
      );
      expect(skip(tester).text, 'goal, plan');
      await type(
        tester,
        SemanticsIds.chartValueSkip,
        ' goal ,, Plan , estimate,plan,  , GOAL',
      );
      await tester.pumpAndSettle();
      await done(tester);
      expect(outcome.result!.skip, ['goal', 'Plan', 'estimate']);
    });

    testWidgets('a ninth phrase and a 33rd character are refused as typed', (
      tester,
    ) async {
      await open(tester, preview: _FakePreview());
      const eight = 'a, b, c, d, e, f, g, h';
      await type(tester, SemanticsIds.chartValueSkip, eight);
      expect(skip(tester).text, eight);
      await type(tester, SemanticsIds.chartValueSkip, '$eight, i');
      expect(skip(tester).text, eight);
      await type(tester, SemanticsIds.chartValueSkip, '$eight,');
      expect(
        skip(tester).text,
        '$eight,',
        reason: 'an empty ninth is no phrase',
      );

      final long = 'x' * ChartLimits.skipPhraseMaxLength;
      await type(tester, SemanticsIds.chartValueSkip, long);
      expect(skip(tester).text, long);
      await type(tester, SemanticsIds.chartValueSkip, '${long}y');
      expect(skip(tester).text, long);
      expect(ChartMetrics.skipFieldMaxLength, 270);
    });

    testWidgets('a paste past the field\'s length is refused whole, never '
        'cut to fit (L40)', (tester) async {
      await open(tester, preview: _FakePreview());
      await type(tester, SemanticsIds.chartValueSkip, 'goal');
      // Eight phrases of 32, each allowed, spaced past the field's 270.
      final paste = [
        for (var i = 0; i < ChartLimits.maxSkipPhrases; i++)
          String.fromCharCode(0x61 + i) * ChartLimits.skipPhraseMaxLength,
      ].join(',   ');
      expect(paste.length, greaterThan(ChartMetrics.skipFieldMaxLength));
      await type(tester, SemanticsIds.chartValueSkip, paste);
      expect(skip(tester).text, 'goal');
    });

    testWidgets('a keystroke reads the preview again after 250 ms, and the '
        'box does not move', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      final box = previewRect(tester);
      expect(preview.asked, hasLength(1));
      await type(tester, SemanticsIds.chartValueSkip, 'go');
      await tester.pump(const Duration(milliseconds: 200));
      await type(tester, SemanticsIds.chartValueSkip, 'goal');
      await tester.pump(const Duration(milliseconds: 200));
      expect(preview.asked, hasLength(1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(preview.asked, hasLength(2));
      expect(preview.asked.last.skip, ['goal']);
      await tester.pumpAndSettle();
      expect(previewRect(tester), box);
    });

    testWidgets('the count line says how many lines were left out, only when '
        'some were', (tester) async {
      final preview = _FakePreview()
        ..answer = const ChartPreviewFound(readings: [], values: 3, skipped: 2);
      await open(tester, preview: preview);
      expect(find.text('3 values · 2 lines left out'), findsOneWidget);
      preview.answer = const ChartPreviewFound(values: 3);
      await type(tester, SemanticsIds.chartValueSkip, 'x');
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pumpAndSettle();
      expect(find.text('3 values'), findsOneWidget);
    });

    testWidgets('its focus keeps it and the whole preview above a 300 dp '
        'keyboard', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      await tester.tap(field(SemanticsIds.chartValueSkip));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      const top = 780.0 - 300;
      final row = tester.getRect(byId(SemanticsIds.chartValueSkip));
      final box = previewRect(tester);
      final header = tester.getRect(byId(SemanticsIds.chartValueClose));
      expect(box.bottom, lessThanOrEqualTo(top + 0.5));
      expect(row.top, greaterThanOrEqualTo(header.bottom));
      expect(row.bottom, lessThanOrEqualTo(box.top));

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the keyboard', () {
    testWidgets('the key does not move on the first keystroke, de at 1.3', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(
        tester,
        preview: preview,
        locale: const Locale('de'),
        scale: 1.3,
      );
      await tester.tap(field(SemanticsIds.chartValueKey));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final before = tester.getRect(byId(SemanticsIds.chartValueKey));

      await tester.enterText(field(SemanticsIds.chartValueKey), 'kgs');
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pumpAndSettle();
      expect(tester.getRect(byId(SemanticsIds.chartValueKey)), before);
    });
  });

  testWidgets('targets are 48 dp, labelled, and their text reads', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, preview: _FakePreview()..answer = _found(5));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  // Last in the file: the real fonts stay loaded for every test after them.
  group('real fonts', () {
    setUpAll(loadGoldenFonts);

    // With real fonts: the key's top to the preview's bottom is 343 dp of
    // the 347.6 a 300 dp keyboard leaves at 1.0 (dates.md §4), which the
    // test font's taller lines would not fit.
    testWidgets('the key\'s focus keeps it and the preview above a 300 dp '
        'keyboard on 360 × 780', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      await tester.tap(field(SemanticsIds.chartValueKey));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      const top = 780.0 - 300;
      final key = tester.getRect(byId(SemanticsIds.chartValueKey));
      final box = previewRect(tester);
      final header = tester.getRect(byId(SemanticsIds.chartValueClose));
      expect(box.bottom, lessThanOrEqualTo(top + 0.5));
      expect(key.top, greaterThanOrEqualTo(header.bottom));
      expect(key.bottom, lessThanOrEqualTo(box.top));
    });

    testWidgets('de at 2.0 on 360 × 780: no text is cut — the count on its '
        'three lines, the key\'s hint on two', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      final errors = await layoutErrorsDuring(() async {
        await open(
          tester,
          preview: preview,
          locale: const Locale('de'),
          scale: 2.0,
        );
      });
      expect(errors, isEmpty);
      final sheet = find.byType(ChartValueSheet);
      // The header's one row holds a 17 px title in 48 dp, so its line box
      // is a few dp taller than the row at 2.0 on every sheet with this
      // header; the glyphs stand whole in it.
      const header = {'Wert'};
      expect(
        find.text('342 Werte · 2 Zeilen ohne Datum · 1 nach heute'),
        findsOneWidget,
      );
      expect(textCuts(tester, sheet, except: header), isEmpty);

      await type(tester, SemanticsIds.chartValueKey, '');
      await tester.pumpAndSettle();
      expect(find.text('Bezeichnung, etwa kg'), findsWidgets);
      expect(textCuts(tester, sheet, except: header), isEmpty);
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} at 2.0 on 360 × 780: the count line '
          'at its longest is not cut', (tester) async {
        final preview = _FakePreview()
          ..answer = ChartPreviewFound(
            readings: [
              for (var i = 0; i < 5; i++)
                ChartPreviewReading(day: DateTime(2026, 12, 13 - i), value: 92),
            ],
            values: 9999,
            undated: 999,
            afterToday: 999,
            skipped: 999,
          );
        await open(tester, preview: preview, locale: locale, scale: 2.0);
        final count = find.descendant(
          of: byId(SemanticsIds.chartValuePreview),
          matching: find.textContaining('999'),
        );
        expect(count, findsOneWidget);
        final text = tester.widget<Text>(count).data!;
        expect(' ·'.allMatches(text), hasLength(3), reason: text);
        expect(textCuts(tester, byId(SemanticsIds.chartValuePreview)), isEmpty);
      });
    }

    testWidgets('a mode change moves nothing, de at 2.0', (tester) async {
      await modeChangeMovesNothing(tester, const Locale('de'), 2.0);
    });
  });
}
