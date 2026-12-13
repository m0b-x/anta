import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import 'support/layout_errors.dart';

/// What `ChartValueSheet.show` resolved to.
class _Outcome {
  ChartSeries? result;
  bool returned = false;
}

/// The preview seam: records every read and answers with [answer], or
/// holds the read open while [hold] is set.
class _FakePreview {
  final List<ChartSeries> asked = [];
  final List<NotesChartSource> sources = [];
  ChartPreview answer = const ChartPreviewFound();
  Completer<ChartPreview>? hold;

  Future<ChartPreview> call(ChartSeries series, NotesChartSource source) {
    asked.add(series);
    sources.add(source);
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
      values: 342,
      undated: undated,
      afterToday: afterToday,
    );

const _weight = ChartSeries(name: 'Weight', key: 'kg', goal: 90);
const _source = NotesChartSource(noteIds: ['a', 'b'], monthFirst: true);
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

  Rect previewRect(WidgetTester tester) =>
      tester.getRect(byId(SemanticsIds.chartValuePreview));

  group('leaving', () {
    testWidgets('Done returns the draft as edited', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      final outcome = await open(tester, preview: preview);

      await type(tester, SemanticsIds.chartValueName, ' Body weight ');
      await type(tester, SemanticsIds.chartValueKey, ' kgs ');
      await type(tester, SemanticsIds.chartValueGoal, '88,5');
      await pick(tester, SemanticsIds.chartValueFold, 'Average');
      await tester.tap(byId(SemanticsIds.chartValueColour(2)));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();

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

    testWidgets('a whole goal is an int, a cleared goal is none', (
      tester,
    ) async {
      final outcome = await open(tester, preview: _FakePreview());
      await type(tester, SemanticsIds.chartValueGoal, '-3');
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();
      expect(outcome.result!.goal, -3);
      expect(outcome.result!.goal, isA<int>());

      final again = await open(tester, preview: _FakePreview());
      await type(tester, SemanticsIds.chartValueGoal, '');
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();
      expect(again.result!.goal, isNull);
    });

    testWidgets('the goal keeps digits, one separator and a leading minus', (
      tester,
    ) async {
      await open(tester, preview: _FakePreview());
      await type(tester, SemanticsIds.chartValueGoal, '12.5');
      await type(tester, SemanticsIds.chartValueGoal, '12.5.1');
      await type(tester, SemanticsIds.chartValueGoal, '1-2');
      await type(tester, SemanticsIds.chartValueGoal, '12a');
      expect(
        tester
            .widget<EditableText>(field(SemanticsIds.chartValueGoal))
            .controller
            .text,
        '12.5',
      );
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

    testWidgets('is held while the pattern cannot be read, and says why', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      await type(tester, SemanticsIds.chartValueKey, r'(\d+');
      // Held at once, before the preview's pause has passed.
      expect(doneEnabled(tester), isFalse);
      await tester.pump(ChartMetrics.previewDebounce);
      await tester.pump();
      expect(find.text('This pattern cannot be read'), findsOneWidget);
      expect(preview.asked.last.key, 'kg');

      await type(tester, SemanticsIds.chartValueKey, r'(\d+)kg');
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('is held while the read says the pattern ran out', (
      tester,
    ) async {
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
        find.text('This pattern is too big — use smaller counts'),
        findsOneWidget,
      );
      expect(doneEnabled(tester), isFalse);

      // Another key is judged by its own read.
      preview.answer = _found(2);
      await type(tester, SemanticsIds.chartValueKey, r'(\d+) kg');
      expect(doneEnabled(tester), isTrue);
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

    testWidgets('the count line leaves out its zero parts', (tester) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, preview: preview);
      expect(
        find.text('342 values · 2 lines without a date · 1 after today'),
        findsOneWidget,
      );

      preview.answer = _found(3, undated: 0, afterToday: 0);
      await pick(tester, SemanticsIds.chartValueFold, 'Total');
      expect(find.text('342 values'), findsOneWidget);

      preview.answer = _found(3, undated: 1, afterToday: 0);
      await pick(tester, SemanticsIds.chartValueFold, 'Last');
      expect(find.text('342 values · 1 line without a date'), findsOneWidget);
    });

    for (final (locale, scale, height) in [
      (const Locale('en'), 1.0, 208.0),
      (const Locale('de'), 2.0, 344.0),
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
          ('a problem', const ChartPreviewProblem(CheckPatternProblem.ranOut)),
          ('five rows again', _found(5)),
        ]) {
          preview.answer = answer;
          await pick(tester, SemanticsIds.chartValueMode, pattern);
          await pick(tester, SemanticsIds.chartValueMode, label);
          expect(tester.takeException(), isNull, reason: state);
          expect(previewRect(tester), first, reason: state);
        }
        expect(preview.asked, hasLength(9));
      });
    }

    testWidgets('a mode change swaps the hint and moves nothing', (
      tester,
    ) async {
      final preview = _FakePreview()..answer = _found(5);
      await open(tester, initial: null, preview: preview);
      final key = tester.getRect(byId(SemanticsIds.chartValueKey));
      final box = previewRect(tester);
      expect(find.text('Label, like kg'), findsOneWidget);

      await pick(tester, SemanticsIds.chartValueMode, 'Pattern');
      expect(find.text('Label, like kg'), findsNothing);
      expect(find.text('Pattern'), findsWidgets);
      expect(tester.getRect(byId(SemanticsIds.chartValueKey)), key);
      expect(previewRect(tester), box);
    });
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

      await tester.tap(byId(SemanticsIds.chartValueColour(0)));
      await tester.pumpAndSettle();
      expect(swatch(tester, 1).flagsCollection.isSelected, Tristate.isTrue);

      await type(tester, SemanticsIds.chartValueName, 'Reps');
      await type(tester, SemanticsIds.chartValueKey, 'reps');
      await tester.tap(byId(SemanticsIds.chartValueColour(3)));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.chartValueDone));
      await tester.pumpAndSettle();
      expect(outcome.result!.colour, 3);
    });

    testWidgets('each target is 44 dp', (tester) async {
      await open(tester, preview: _FakePreview());
      for (var slot = 0; slot < ChartSeries.colourSlots; slot++) {
        expect(
          tester.getSize(byId(SemanticsIds.chartValueColour(slot))),
          const Size.square(FormMetrics.swatchDiameter),
        );
      }
    });
  });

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
}
