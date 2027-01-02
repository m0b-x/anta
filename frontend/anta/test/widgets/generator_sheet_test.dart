import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/config/default_markdown_shortcuts.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/form_rows.dart'
    show FormCaptionSlot, FormPickerRow, FormStepperRow;
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/generator_sheet_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

/// The Generator's sheet (`docs/bar-generator-roadmap.md` §3.5, §3.6): what
/// every way out hands back, what each control does to the draft, and that no
/// choice moves what is under it.
void main() {
  // The heights and the cuts are measured, and the test font's square glyphs
  // measure nothing a phone draws.
  setUpAll(loadGoldenFonts);

  final today = GeneratorSheetRobot.today;
  const pushups = GeneratorCounterChoice(id: 'a', name: 'Push-ups', step: 1);
  const squats = GeneratorCounterChoice(id: 'b', name: 'Squats', step: 10);

  /// The bar of a fresh install, as the note page hands it over.
  final barShortcuts = [
    for (final shortcut in DefaultMarkdownShortcuts.shortcuts)
      if (shortcut.isVisible &&
          shortcut.insertType != CustomMarkdownShortcut.generatorType)
        shortcut,
  ];

  group('leaving', () {
    testWidgets('Insert returns the request and hands the draft over once', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.type(SemanticsIds.generatorBefore, '- [ ] ');
      expect(outcome.drafts, isEmpty, reason: 'not while the sheet is open');
      await robot.insert();

      const draft = GeneratorConfig(beforeText: '- [ ] ');
      expect(robot.isOpen, isFalse);
      expect(outcome.request, GeneratorRequest(config: draft, start: today));
      expect(outcome.drafts, [draft]);
    });

    final waysOut = <String, Future<void> Function(GeneratorSheetRobot)>{
      'the close button': (robot) => robot.close(),
      'the barrier': (robot) => robot.tapBarrier(),
      'system back': (robot) => robot.systemBack(),
      'the drag': (robot) => robot.dragDown(),
    };
    for (final MapEntry(key: name, value: leave) in waysOut.entries) {
      testWidgets('$name returns null at once and hands the draft over once', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await robot.open();
        await robot.type(SemanticsIds.generatorAfter, ' set {k}');
        await robot.stepUp(SemanticsIds.generatorEach);
        await leave(robot);

        expect(robot.isOpen, isFalse, reason: 'nothing asks first');
        expect(outcome.isDone, isTrue);
        expect(outcome.request, isNull);
        expect(outcome.drafts, [
          const GeneratorConfig(afterText: ' set {k}', repeatEach: 2),
        ]);
      });
    }

    testWidgets('a visit that changed nothing hands back what it opened on', (
      tester,
    ) async {
      const stored = GeneratorConfig(
        beforeText: 'a',
        middle: GeneratorMiddle.number,
        numberStart: 5,
      );
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(initial: stored);
      await robot.close();
      expect(outcome.drafts, [stored]);
    });

    testWidgets('it opens with the keyboard down', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(robot.stripShown, isFalse);
    });
  });

  group('the limit', () {
    testWidgets('a config stored under a higher limit is fitted on opening: '
        'the copies first, then the count', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(count: 80, repeatEach: 20),
        maxLines: 50,
      );
      expect(robot.stepperValue(SemanticsIds.generatorEach), '20 times');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '2');
      expect(robot.previewCount, '40 lines');
      await robot.close();
      expect(outcome.drafts.single.count, 2);

      await robot.open(
        initial: const GeneratorConfig(count: 80, repeatEach: 200),
        maxLines: 50,
      );
      expect(robot.stepperValue(SemanticsIds.generatorEach), '50 times');
      expect(robot.previewCount, '50 lines');
      expect(robot.canInsert, isTrue);
      await robot.close();
    });

    testWidgets('both steppers stop where count times copies meets it', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(count: 4, repeatEach: 2),
        maxLines: 10,
      );
      expect(robot.canStepUp(SemanticsIds.generatorCount), isTrue);
      expect(robot.canStepUp(SemanticsIds.generatorEach), isFalse);

      await robot.stepUp(SemanticsIds.generatorCount);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '5');
      expect(robot.previewCount, '10 lines');
      expect(robot.canStepUp(SemanticsIds.generatorCount), isFalse);

      await robot.stepDown(SemanticsIds.generatorEach);
      expect(robot.stepperValue(SemanticsIds.generatorEach), 'once');
      expect(robot.canStepDown(SemanticsIds.generatorEach), isFalse);
      expect(robot.canStepUp(SemanticsIds.generatorCount), isTrue);
      expect(robot.canStepUp(SemanticsIds.generatorEach), isTrue);
      await robot.close();
    });

    testWidgets('the label says so only when the series was really cut', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(initial: const GeneratorConfig(count: 20), maxLines: 20);
      expect(robot.previewCount, '20 lines', reason: 'exactly the limit');

      await robot.type(SemanticsIds.generatorCount, '21');
      expect(robot.previewCount, '20 lines · limit');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '21');

      await robot.done();
      expect(robot.stepperValue(SemanticsIds.generatorCount), '20');
      expect(robot.previewCount, '20 lines');
      await robot.close();
    });

    testWidgets('an end past the limit cuts the series', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(maxLines: 10);
      await robot.pickDay(SemanticsIds.generatorUntil, 15, months: 1);
      expect(robot.previewCount, '10 lines · limit');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '10');
      await robot.insert();
      expect(outcome.request!.until, DateTime(2027, 1, 15));
    });
  });

  group('the count is refitted to the limit', () {
    // Six values, three of them written while the 27th is pinned, and three
    // copies of each: nine lines of ten.
    Future<GeneratorOutcome> openPinned(GeneratorSheetRobot robot) async {
      final outcome = await robot.open(
        initial: const GeneratorConfig(count: 6),
        maxLines: 10,
      );
      await robot.pickDay(SemanticsIds.generatorUntil, 27);
      await robot.stepUp(SemanticsIds.generatorEach);
      await robot.stepUp(SemanticsIds.generatorEach);
      expect(robot.previewCount, '9 lines');
      return outcome;
    }

    final waysToUnpin = <String, Future<void> Function(GeneratorSheetRobot)>{
      'its cross': (robot) => robot.tap(SemanticsIds.generatorUntilClear),
      'the middle switch': (robot) => robot.pickMiddle(GeneratorMiddle.number),
      'a start past it': (robot) =>
          robot.pickDay(SemanticsIds.generatorStart, 29),
      'Backwards': (robot) async {
        await robot.toggleMore();
        await robot.tap(SemanticsIds.generatorBackwards);
      },
    };
    for (final MapEntry(key: name, value: unpin) in waysToUnpin.entries) {
      testWidgets('when Until is left by $name', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await openPinned(robot);
        await unpin(robot);
        expect(robot.untilPinned, isFalse);
        expect(robot.stepperValue(SemanticsIds.generatorCount), '3');
        expect(robot.previewCount, '9 lines');
        await robot.insert();
        final config = outcome.request!.config;
        expect((config.count, config.repeatEach), (3, 3));
        expect(outcome.drafts, [config]);
      });
    }
  });

  group('typed numbers', () {
    for (final id in [
      SemanticsIds.generatorCount,
      SemanticsIds.generatorStep,
    ]) {
      testWidgets('$id: an empty field and a 0 keep the last number and '
          'restore it when the field is left', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await robot.open(
          initial: const GeneratorConfig(count: 5, step: 5),
        );
        final lines = robot.previewLines;
        for (final typed in ['', '0', '00']) {
          await robot.type(id, typed);
          expect(robot.stepperValue(id), typed, reason: 'the user is typing');
          expect(robot.previewLines, lines);
          await robot.done();
          expect(robot.stepperValue(id), '5');
        }
        await robot.close();
        expect(outcome.drafts, [const GeneratorConfig(count: 5, step: 5)]);
      });
    }

    testWidgets('a number is read as it is typed, and Insert while it is '
        'typed takes it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.type(SemanticsIds.generatorCount, '12');
      expect(robot.previewCount, '12 lines');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '12');
      await robot.insert();
      expect(outcome.request!.config.count, 12);
    });

    testWidgets('a paste keeps its digits, and no more than the field takes', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.type(SemanticsIds.generatorStep, '1a2 b');
      expect(robot.stepperValue(SemanticsIds.generatorStep), '12');
      await robot.type(SemanticsIds.generatorCount, '123456');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '1234');
      expect(robot.previewCount, '100 lines · limit');
      await robot.close();
      expect(outcome.drafts, [const GeneratorConfig(count: 100, step: 12)]);
    });

    testWidgets('a count typed past the limit is clamped by Insert, and one '
        'typed back under it is not cut', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(repeatEach: 3),
      );
      final scheme = Theme.of(tester.element(robot.sheet)).colorScheme;
      expect(robot.previewCountColor, scheme.onSurfaceVariant);
      await robot.type(SemanticsIds.generatorCount, '600');
      expect(robot.previewCount, '99 lines · limit');
      expect(robot.previewCountColor, scheme.error);
      await robot.type(SemanticsIds.generatorCount, '33');
      expect(robot.previewCount, '99 lines');
      expect(robot.previewCountColor, scheme.onSurfaceVariant);
      await robot.type(SemanticsIds.generatorCount, '600');
      await robot.type(SemanticsIds.generatorCount, '');
      expect(robot.previewCount, '99 lines');

      await robot.type(SemanticsIds.generatorCount, '600');
      await robot.activate(SemanticsIds.generatorInsert);
      expect(outcome.request!.config.count, 33);
      expect(outcome.drafts.single.count, 33);
    });

    group('are settled by an action that takes no focus:', () {
      final actions = <String, (String, String)>{
        'More': (SemanticsIds.generatorMore(SemanticsIds.generatorCount), '6'),
        'Less': (SemanticsIds.generatorLess(SemanticsIds.generatorCount), '4'),
        'another row': (
          SemanticsIds.generatorMore(SemanticsIds.generatorEach),
          '5',
        ),
        'the middle switch': (SemanticsIds.generatorMiddle('number'), '5'),
        'Reset': (SemanticsIds.generatorReset, '7'),
        'More options': (SemanticsIds.generatorMoreOptions, '5'),
      };
      for (final MapEntry(key: name, value: (id, count)) in actions.entries) {
        testWidgets(name, (tester) async {
          final robot = GeneratorSheetRobot(tester);
          await robot.open(initial: const GeneratorConfig(count: 5));
          await robot.type(SemanticsIds.generatorCount, '');
          await robot.activate(id);
          expect(robot.stepperValue(SemanticsIds.generatorCount), count);
          await robot.close();
        });
      }

      testWidgets('Undo', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(initial: const GeneratorConfig(count: 5));
        await robot.reset();
        await robot.type(SemanticsIds.generatorCount, '');
        final undo = tester.getSemantics(
          find.bySemanticsIdentifier(SemanticsIds.snackbarUndo),
        );
        undo.owner!.performAction(undo.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(robot.stepperValue(SemanticsIds.generatorCount), '5');
        await robot.close();
      });
    });

    testWidgets('a number series may start at 0', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(middle: GeneratorMiddle.number),
      );
      await robot.type(SemanticsIds.generatorNumberStart, '0');
      await robot.done();
      expect(robot.stepperValue(SemanticsIds.generatorNumberStart), '0');
      expect(robot.previewLines, ['0', '1', '6']);
      expect(robot.canStepDown(SemanticsIds.generatorNumberStart), isFalse);
      await robot.stepUp(SemanticsIds.generatorNumberStart);
      expect(robot.previewLines, ['1', '2', '7']);
      await robot.close();
    });
  });

  group('the middle switch', () {
    testWidgets('disables in place what the middle does not read', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(counters: const [pushups]);
      await robot.toggleMore();

      expect(robot.startEnabled, isTrue);
      expect(robot.stepLabel, 'Step in days');
      expect(robot.stepperEnabled(SemanticsIds.generatorStep), isTrue);
      expect(robot.untilEnabled, isTrue);
      expect(robot.untilValue, 'Thu, Dec 31, 2026');
      expect(robot.menuEnabled(SemanticsIds.generatorUnit), isTrue);
      expect(robot.backwardsEnabled, isTrue);
      expect(robot.weekdaysEnabled, isTrue);
      expect(robot.menuEnabled(SemanticsIds.generatorFormat), isTrue);

      await robot.pickMiddle(GeneratorMiddle.number);
      expect(robot.stepperValue(SemanticsIds.generatorNumberStart), '1');
      expect(robot.stepLabel, 'Step');
      expect(robot.stepperEnabled(SemanticsIds.generatorStep), isTrue);
      expect(robot.untilEnabled, isFalse);
      expect(robot.untilValue, '–');
      expect(robot.menuEnabled(SemanticsIds.generatorUnit), isFalse);
      expect(robot.backwardsEnabled, isTrue);
      expect(robot.weekdaysEnabled, isFalse);
      expect(robot.weekdaysCaption.text, 'Only with a step in days');
      expect(robot.menuEnabled(SemanticsIds.generatorFormat), isFalse);

      await robot.pickMiddle(GeneratorMiddle.none);
      expect(robot.startEnabled, isFalse);
      expect(robot.stepperEnabled(SemanticsIds.generatorStep), isFalse);
      expect(robot.untilEnabled, isFalse);
      expect(robot.backwardsEnabled, isFalse);
      expect(robot.weekdaysEnabled, isFalse);
      expect(robot.menuEnabled(SemanticsIds.generatorSeparator), isTrue);
      await robot.close();
    });

    for (final (locale, scale) in [('en', 1.0), ('de', 1.3), ('ro', 1.3)]) {
      testWidgets('no choice moves a row: $locale at $scale', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(
          locale: locale,
          textScale: scale,
          counters: const [pushups, squats],
        );
        await robot.toggleMore();
        // Relative to a row above every change, so a scroll does not count.
        Map<String, double> tops() {
          final tops = robot.rowTops;
          final top = tester
              .getTopLeft(robot.carrier(SemanticsIds.generatorBefore))
              .dy;
          return tops.map((id, y) => MapEntry(id, y - top));
        }

        final atRest = tops();
        void expectStill(String after) {
          final now = tops();
          for (final MapEntry(key: id, value: top) in atRest.entries) {
            expect(now[id], moreOrLessEquals(top), reason: '$id after $after');
          }
        }

        for (final middle in [
          GeneratorMiddle.number,
          GeneratorMiddle.none,
          GeneratorMiddle.date,
        ]) {
          await robot.pickMiddle(middle);
          expectStill(middle.name);
        }
        for (final unit in [
          GeneratorUnit.weeks,
          GeneratorUnit.months,
          GeneratorUnit.years,
          GeneratorUnit.days,
        ]) {
          await robot.pick(
            SemanticsIds.generatorUnit,
            SemanticsIds.generatorUnitItem(unit.name),
          );
          expectStill(unit.name);
        }
        await robot.tapWeekday(DateTime.sunday);
        expectStill('six weekdays');
        await robot.stepUp(SemanticsIds.generatorEach);
        expectStill('two copies');
        await robot.pickLabel(SemanticsIds.generatorCounter(1), 'Push-ups');
        expectStill('a counter');
        await robot.close();
      });
    }

    for (final (id, from, to) in [
      (
        SemanticsIds.generatorNumberStart,
        GeneratorMiddle.number,
        GeneratorMiddle.date,
      ),
      (
        SemanticsIds.generatorNumberStart,
        GeneratorMiddle.number,
        GeneratorMiddle.none,
      ),
      (SemanticsIds.generatorStep, GeneratorMiddle.date, GeneratorMiddle.none),
    ]) {
      testWidgets('takes the focus from $id as ${to.name} switches it off', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(initial: GeneratorConfig(middle: from));
        // The field the focus used to fall back to.
        await robot.focus(SemanticsIds.generatorBefore);
        await robot.focus(id);
        await robot.pickMiddle(to);
        expect(robot.isTyping, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        await robot.close();
      });
    }

    testWidgets('keeps the field and its keyboard', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.focus(SemanticsIds.generatorBefore);
      await robot.pickMiddle(GeneratorMiddle.number);
      expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(robot.previewLines, ['1', '2', '7']);
      await robot.close();
    });
  });

  group('Until', () {
    testWidgets('reads the last day back, pins the picked one, and returns to '
        'the count', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(count: 3),
      );
      expect(robot.untilValue, 'Sun, Dec 27, 2026');
      expect(robot.untilPinned, isFalse);

      await robot.pickDay(SemanticsIds.generatorUntil, 29);
      expect(robot.untilPinned, isTrue);
      expect(robot.untilValue, 'Tue, Dec 29, 2026');
      expect(robot.stepperValue(SemanticsIds.generatorCount), '5');
      expect(robot.previewCount, '5 lines');

      await robot.tap(SemanticsIds.generatorUntilClear);
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '3');

      await robot.pickDay(SemanticsIds.generatorUntil, 29);
      await robot.stepUp(SemanticsIds.generatorCount);
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '6');

      await robot.pickDay(SemanticsIds.generatorUntil, 29);
      await robot.insert();
      expect(outcome.request!.until, DateTime(2026, 12, 29));
      expect(outcome.request!.config.count, 6, reason: 'the count is kept');
    });

    testWidgets('a series that ends today says so', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(initial: const GeneratorConfig(count: 1));
      expect(robot.untilValue, 'Today');
      expect(robot.untilPinned, isFalse);
      await robot.close();
    });

    testWidgets('a start past it unpins it, one before it does not', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.pickDay(SemanticsIds.generatorUntil, 28);
      await robot.pickDay(SemanticsIds.generatorStart, 21);
      expect(robot.startValue, 'Mon, Dec 21, 2026');
      expect(robot.untilPinned, isTrue);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '8');

      await robot.pickDay(SemanticsIds.generatorStart, 29);
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '7');
      await robot.insert();
      expect(outcome.request!.start, DateTime(2026, 12, 29));
      expect(outcome.request!.until, isNull);
    });

    testWidgets('its picker offers no day before the start, and Backwards '
        'unpins it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.pickDay(SemanticsIds.generatorUntil, 22);
      expect(robot.untilPinned, isFalse, reason: 'the 22nd takes no tap');
      await robot.systemBack();

      await robot.pickDay(SemanticsIds.generatorUntil, 28);
      expect(robot.untilPinned, isTrue);
      await robot.toggleMore();
      await robot.tap(SemanticsIds.generatorBackwards);
      expect(robot.untilPinned, isFalse);
      expect(robot.untilValue, 'Sat, Dec 19, 2026');

      await robot.pickDay(SemanticsIds.generatorUntil, 22);
      expect(robot.untilPinned, isTrue);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '4');
      await robot.close();
    });

    testWidgets('running backwards, a start before it unpins it', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(initial: const GeneratorConfig(backwards: true));
      await robot.pickDay(SemanticsIds.generatorUntil, 21);
      await robot.pickDay(SemanticsIds.generatorStart, 22);
      expect(robot.untilPinned, isTrue);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '2');
      await robot.pickDay(SemanticsIds.generatorStart, 18);
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '7');
      await robot.close();
    });

    testWidgets('a pinned day is not part of a number series', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.pickDay(SemanticsIds.generatorUntil, 28);
      await robot.pickMiddle(GeneratorMiddle.number);
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '7');
      await robot.insert();
      expect(outcome.request!.until, isNull);
    });
  });

  // F23 and F27 of `docs/macos-calendar-forms.md`.
  group('the keys around the day picker', () {
    const window = Size(1280, 800);

    for (final id in [
      SemanticsIds.generatorStart,
      SemanticsIds.generatorUntil,
    ]) {
      testWidgets('the phone drops them from the field typed in, $id', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open();
        await robot.focus(SemanticsIds.generatorBefore);
        await robot.activate(id);
        expect(find.byType(CalendarDatePickerSheet), findsOneWidget);
        await robot.systemBack();
        expect(find.byType(CalendarDatePickerSheet), findsNothing);
        expect(robot.isTyping, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
      });

      testWidgets('on the Mac the picker stands at its row, which has them '
          'again after it, $id', (tester) async {
        useMacLayout(tester, surface: window);
        final robot = GeneratorSheetRobot(tester);
        await robot.open(size: window);
        await robot.focus(SemanticsIds.generatorBefore);
        final row = tester.getRect(robot.carrier(id));
        await robot.tap(id);
        final popover = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.identifier == SemanticsIds.popover,
        );
        expect(popover, findsOneWidget);
        expect(tester.getRect(popover).left, greaterThan(row.right));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(popover, findsNothing);
        expect(robot.isOpen, isTrue);
        expect(
          find.descendant(
            of: robot.carrier(id),
            matching: find.byElementPredicate(
              (e) => e == FocusManager.instance.primaryFocus?.context,
            ),
          ),
          findsOneWidget,
        );
      });
    }
  });

  group('Reset', () {
    testWidgets('returns everything at once, and its Undo brings it back', (
      tester,
    ) async {
      const stored = GeneratorConfig(
        beforeText: '- ',
        count: 3,
        repeatEach: 2,
        separator: ', ',
      );
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(initial: stored);
      await robot.pickDay(SemanticsIds.generatorStart, 21);
      await robot.pickDay(SemanticsIds.generatorUntil, 28);
      await robot.focus(SemanticsIds.generatorBefore);

      await robot.reset();
      expect(robot.hasFocus(SemanticsIds.generatorBefore), isFalse);
      expect(robot.textIn(SemanticsIds.generatorBefore), '');
      expect(robot.startValue, 'Today');
      expect(robot.untilPinned, isFalse);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '7');
      expect(robot.previewLines, ['2026-12-25', '2026-12-26', '2026-12-31']);
      expect(robot.canReset, isFalse);
      expect(find.text('Generator reset'), findsOneWidget);

      await robot.undoReset();
      expect(robot.textIn(SemanticsIds.generatorBefore), '- ');
      expect(robot.startValue, 'Mon, Dec 21, 2026');
      expect(robot.untilPinned, isTrue);
      expect(robot.stepperValue(SemanticsIds.generatorCount), '8');
      expect(robot.canReset, isTrue);
      await robot.insert();
      expect(outcome.request!.config, stored);
      expect(outcome.request!.until, DateTime(2026, 12, 28));
    });

    testWidgets('its message leaves with the sheet, and leaving hands the '
        'fresh config over', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(beforeText: 'x'),
      );
      await robot.reset();
      await robot.close();
      expect(find.text('Generator reset'), findsNothing);
      expect(outcome.drafts, [GeneratorConfig.fresh]);
    });

    testWidgets('a sheet popped from outside takes its message along', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(beforeText: 'x'),
      );
      await robot.reset();
      await robot.popFromOutside();
      expect(find.text('Generator reset'), findsNothing);
      expect(tester.takeException(), isNull);
      expect(outcome.drafts, [GeneratorConfig.fresh]);
    });

    testWidgets('a message raised as the sheet leaves outlives it', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(initial: const GeneratorConfig(beforeText: 'x'));
      await robot.reset();
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.generatorClose));
      await tester.pump();
      OverlaySnackbar.show(tester.element(find.text('open')), 'next');
      await tester.pumpAndSettle();
      expect(robot.isOpen, isFalse);
      expect(find.text('next'), findsOneWidget);
      OverlaySnackbar.hide();
    });

    testWidgets('is off on a fresh sheet and on after a start alone', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      expect(robot.canReset, isFalse);
      await robot.pickDay(SemanticsIds.generatorStart, 21);
      expect(robot.canReset, isTrue);
      await robot.close();
    });
  });

  group('an empty series', () {
    testWidgets('dates that never fall on the chosen weekdays hold Insert '
        'and say why', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(step: 7, weekdays: {DateTime.monday}),
      );
      const reason = 'No date falls on the chosen weekdays';
      expect(robot.previewCount, '0 lines');
      expect(robot.previewLines, [reason]);
      expect(robot.canInsert, isFalse);
      expect(robot.insertHint, reason);
      expect(robot.untilValue, '–');

      await robot.stepDown(SemanticsIds.generatorStep);
      expect(robot.canInsert, isTrue);
      expect(robot.insertHint, '');
      await robot.close();
    });

    testWidgets('the last weekday may be turned off on the way to another, '
        'and a sheet left there keeps all seven', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(weekdays: {DateTime.friday}),
      );
      await robot.toggleMore();
      await robot.tapWeekday(DateTime.friday);
      expect(robot.weekdays, isEmpty);
      expect(robot.weekdaysCaption.error, isTrue);
      expect(robot.previewLines, [robot.weekdaysCaption.text]);
      expect(robot.canInsert, isFalse);

      await robot.tapWeekday(DateTime.monday);
      expect(robot.weekdays, {DateTime.monday});
      expect(robot.previewLines.first, '2026-12-28');
      expect(robot.canInsert, isTrue);

      await robot.tapWeekday(DateTime.monday);
      await robot.close();
      expect(outcome.drafts.single.weekdays, GeneratorConfig.everyWeekday);
    });

    testWidgets('a unit that reads no weekday ends the wait for one', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(weekdays: {DateTime.friday}),
      );
      await robot.toggleMore();
      await robot.tapWeekday(DateTime.friday);
      expect(robot.canInsert, isFalse);
      await robot.pick(
        SemanticsIds.generatorUnit,
        SemanticsIds.generatorUnitItem('weeks'),
      );
      expect(robot.canInsert, isTrue);
      expect(robot.previewLines[1], '2027-01-01');
      expect(robot.weekdaysCaption.text, 'Only with a step in days');
      await robot.insert();
      expect(outcome.request!.config.weekdays, GeneratorConfig.everyWeekday);
    });
  });

  group('the preview', () {
    testWidgets('shows the first two lines and the last, a text around the '
        'series counted in neither number', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          beforeText: '{n}. ',
          afterText: ' ({k})',
          middle: GeneratorMiddle.none,
          count: 3,
          repeatEach: 2,
          beforeSeriesText: '# Plan',
        ),
      );
      expect(robot.previewCount, '6 lines');
      expect(robot.previewLines, ['# Plan', '1.  (1)', '3.  (2)']);
      await robot.close();
    });

    testWidgets('a separator without a line break shows one run of items', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          middle: GeneratorMiddle.number,
          count: 4,
        ),
      );
      await robot.toggleMore();
      await robot.pick(
        SemanticsIds.generatorSeparator,
        SemanticsIds.generatorSeparatorItem('comma'),
      );
      expect(robot.previewCount, '4 items');
      expect(robot.previewLines, ['1, 2, 3, 4']);
      await robot.close();
    });

    testWidgets('a run is written with its texts, and no further than the '
        'card can show', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          beforeText: '{n}',
          middle: GeneratorMiddle.none,
          count: 3,
          repeatEach: 2,
          separator: ' ',
          beforeSeriesText: '<',
          afterSeriesText: '>',
        ),
      );
      expect(robot.previewLines, ['<1 1 2 2 3 3>']);
      await robot.close();

      await robot.open(
        initial: const GeneratorConfig(
          middle: GeneratorMiddle.number,
          numberStart: 1000,
          count: 1000,
          separator: ', ',
        ),
        maxLines: 1000,
      );
      expect(robot.previewCount, '1000 items');
      expect(robot.previewLines.single.length, 1000);
      expect(robot.previewLines.single, startsWith('1000, 1001, 1002'));
      await robot.close();
    });

    testWidgets('draws a line break in a value as a mark on the value\'s one '
        'row, and says it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          beforeText: '- [ ] {n}\n',
          middle: GeneratorMiddle.none,
          afterText: 'a\r\nb',
        ),
      );
      final ink = Theme.of(
        tester.element(robot.sheet),
      ).colorScheme.onSurfaceVariant;
      expect(robot.previewCount, '7 lines');
      expect(robot.previewLines, [
        for (final n in [1, 2, 7]) '- [ ] $n New line a New line b',
      ]);
      expect(robot.previewMarks, List.filled(6, ink));
      final texts = robot.previewTexts;
      expect(texts, hasLength(6));
      expect(
        texts[5].bottom - texts[1].bottom,
        moreOrLessEquals(44),
        reason: 'three rows, a line each',
      );

      await robot.toggleMore();
      await robot.pick(
        SemanticsIds.generatorSeparator,
        SemanticsIds.generatorSeparatorItem('comma'),
      );
      expect(robot.previewCount, '7 items');
      expect(
        robot.previewLines.single,
        startsWith('- [ ] 1 New line a New line b, - [ ] 2 New line a'),
      );
      expect(robot.previewMarks, List.filled(14, ink));
      await robot.close();
    });

    final states = {
      'line breaks in the values': const GeneratorConfig(afterText: ' x\ny'),
      'a text before the series': const GeneratorConfig(
        beforeSeriesText: '# Plan',
      ),
      'texts around it': const GeneratorConfig(
        count: 1,
        beforeSeriesText: 'a',
        afterSeriesText: 'b',
      ),
      'empty lines': const GeneratorConfig(middle: GeneratorMiddle.none),
      'an emoji': const GeneratorConfig(
        middle: GeneratorMiddle.none,
        beforeText: '\u{1F3CB}',
        beforeSeriesText: 'x',
      ),
      'dates': GeneratorConfig.fresh,
    };
    for (final MapEntry(key: name, value: config) in states.entries) {
      testWidgets('its rows are evenly spaced with $name', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(initial: config);
        final texts = robot.previewTexts;
        expect(texts, hasLength(6));
        for (final (i, text) in texts.indexed) {
          // A number and its line each, 22 dp under the row above.
          expect(
            text.bottom - texts[i % 2].bottom,
            moreOrLessEquals(i ~/ 2 * 22.0),
            reason: 'text $i',
          );
          expect(
            text.bottom,
            moreOrLessEquals(texts[i ~/ 2 * 2].bottom),
            reason: 'text $i against its row',
          );
        }
        await robot.close();
      });
    }

    testWidgets('writes the dates in the app language, and picking the bar\'s '
        'own format keeps following it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(dateFormat: 'EEEE d MMMM yyyy'),
        locale: 'de',
      );
      expect(robot.previewLines.first, 'Freitag 25 Dezember 2026');
      await robot.toggleMore();
      expect(
        robot.menuValue(SemanticsIds.generatorFormat),
        'Freitag 25 Dezember 2026',
      );
      await robot.pickLabel(SemanticsIds.generatorFormat, '2026-12-25');
      expect(robot.previewLines.first, '2026-12-25');
      await robot.close();
      expect(outcome.drafts.single.dateFormat, isNull);
    });

    testWidgets('scrolls with the form while a keyboard in landscape leaves '
        'no room under it, and stands above it again after', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(size: const Size(780, 360));
      expect(robot.previewPinned, isTrue);
      await robot.focus(SemanticsIds.generatorBefore);
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pumpAndSettle();
      expect(robot.previewPinned, isFalse);
      expect(robot.stripShown, isFalse, reason: 'no room for it either');
      expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(robot.previewPinned, isTrue);
      expect(robot.stripShown, isTrue);
      expect(tester.takeException(), isNull);
      await robot.close();
    });

    testWidgets('a series text is whole above the keyboard without a strip', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.toggleMore();
      await robot.focus(SemanticsIds.generatorBeforeSeries);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(robot.stripShown, isFalse);
      final (row, view) = robot.rowAndView(SemanticsIds.generatorBeforeSeries);
      expect(row.top, greaterThanOrEqualTo(view.top));
      expect(row.bottom, lessThanOrEqualTo(view.bottom));
      await robot.close();
    });

    for (final keyboard in [180.0, 200.0]) {
      testWidgets('in landscape the field typed in is whole above a '
          '$keyboard dp keyboard', (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(size: const Size(780, 360));
        await robot.toggleMore();
        for (final id in [
          SemanticsIds.generatorBefore,
          SemanticsIds.generatorAfter,
          SemanticsIds.generatorCount,
          SemanticsIds.generatorAfterSeries,
        ]) {
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          await robot.focus(id);
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          final (row, view) = robot.rowAndView(id);
          expect(row.top, greaterThanOrEqualTo(view.top), reason: id);
          expect(row.bottom, lessThanOrEqualTo(view.bottom), reason: id);
        }
        await robot.close();
      });
    }
  });

  group('the texts', () {
    testWidgets('a marker and a token go in at the caret and keep the focus', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.type(SemanticsIds.generatorBefore, 'set');
      final controller = robot.controllerOf(SemanticsIds.generatorBefore);

      controller.selection = const TextSelection.collapsed(offset: 0);
      await robot.tap(SemanticsIds.generatorMarker('task'));
      expect(controller.text, '- [ ] set');
      expect(controller.selection, const TextSelection.collapsed(offset: 6));

      controller.selection = const TextSelection(
        baseOffset: 6,
        extentOffset: 9,
      );
      await robot.tap(SemanticsIds.generatorToken('n'));
      expect(controller.text, '- [ ] {n}');
      expect(controller.selection, const TextSelection.collapsed(offset: 9));

      expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(robot.previewLines.first, '- [ ] 12026-12-25');
      await robot.close();
      expect(outcome.drafts.single.beforeText, '- [ ] {n}');
    });

    testWidgets('a chip replaces a selection made backwards, and writes at '
        'the end when there is no caret', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(initial: const GeneratorConfig(beforeText: 'a bcd'));
      await robot.focus(SemanticsIds.generatorBefore);
      final controller = robot.controllerOf(SemanticsIds.generatorBefore);
      controller.selection = const TextSelection(
        baseOffset: 5,
        extentOffset: 2,
      );
      await robot.tap(SemanticsIds.generatorToken('k'));
      expect(controller.text, 'a {k}');

      controller.selection = const TextSelection.collapsed(offset: -1);
      await robot.tap(SemanticsIds.generatorToken('n'));
      expect(controller.text, 'a {k}{n}');
      expect(controller.selection, const TextSelection.collapsed(offset: 8));
      await robot.close();
    });

    testWidgets('what a chip writes at the end of a long text is in sight', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: GeneratorConfig(beforeText: 'long words ' * 10),
      );
      await robot.focus(SemanticsIds.generatorBefore);
      final controller = robot.controllerOf(SemanticsIds.generatorBefore);
      for (final offset in [0, controller.text.length, 0]) {
        controller.selection = TextSelection.collapsed(offset: offset);
        await robot.tap(SemanticsIds.generatorToken('n'));
        final (caret, field) = robot.caretIn(SemanticsIds.generatorBefore);
        expect(caret.left, greaterThanOrEqualTo(0), reason: 'at $offset');
        expect(caret.left, lessThanOrEqualTo(field.width));
      }
      await robot.close();
    });

    testWidgets('a field that is folded away gives up the focus', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.focus(SemanticsIds.generatorBefore);
      await robot.toggleMore();
      expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
      for (final id in [
        SemanticsIds.generatorBeforeSeries,
        SemanticsIds.generatorAfterSeries,
      ]) {
        await robot.focus(SemanticsIds.generatorBefore);
        await robot.focus(id);
        await robot.toggleMore();
        expect(robot.isTyping, isFalse, reason: id);
        expect(tester.testTextInput.isVisible, isFalse, reason: id);
        await robot.toggleMore();
      }
      await robot.close();
    });

    testWidgets('a menu or a picker does not hand the focus back', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.toggleMore();
      for (final id in [
        SemanticsIds.generatorSeparator,
        SemanticsIds.generatorStart,
      ]) {
        await robot.focus(SemanticsIds.generatorBefore);
        await robot.tap(id);
        await robot.systemBack();
        expect(robot.isOpen, isTrue);
        expect(robot.isTyping, isFalse, reason: id);
        expect(tester.testTextInput.isVisible, isFalse, reason: id);
      }
      await robot.close();
    });

    testWidgets('a paste from Windows brings plain line breaks, the caret '
        'behind it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.toggleMore();
      const pasted = 'foo\r\nbar\rbaz';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => {'text': pasted},
          'Clipboard.hasStrings' => {'value': true},
          _ => null,
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      for (final id in [
        SemanticsIds.generatorBefore,
        SemanticsIds.generatorAfter,
        SemanticsIds.generatorBeforeSeries,
        SemanticsIds.generatorAfterSeries,
      ]) {
        await robot.type(id, 'x|y');
        final controller = robot.controllerOf(id);
        controller.selection = const TextSelection(
          baseOffset: 1,
          extentOffset: 2,
        );
        await tester
            .state<EditableTextState>(
              find.descendant(
                of: robot.carrier(id),
                matching: find.byType(EditableText),
              ),
            )
            .pasteText(SelectionChangedCause.keyboard);
        await tester.pumpAndSettle();
        expect(controller.text, 'xfoo\nbar\nbazy', reason: id);
        expect(
          controller.selection,
          const TextSelection.collapsed(offset: 12),
          reason: id,
        );
      }
      await robot.close();
      expect(outcome.drafts.single.beforeText, 'xfoo\nbar\nbazy');
    });

    testWidgets('the numbered marker writes the value\'s own number, and '
        'reads as what it writes', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.focus(SemanticsIds.generatorBefore);
      expect(robot.chipLabel(SemanticsIds.generatorMarker('number')), '{n}.');
      await robot.tap(SemanticsIds.generatorMarker('number'));
      expect(robot.textIn(SemanticsIds.generatorBefore), '{n}. ');
      expect(robot.previewLines, [
        '1. 2026-12-25',
        '2. 2026-12-26',
        '7. 2026-12-31',
      ]);
      await robot.close();
    });

    testWidgets('the strip offers in each field what means something there', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          counters: [CounterBinding(counterId: 'a')],
        ),
        counters: const [pushups],
      );
      await robot.toggleMore();
      Map<String, bool> enabled() => {
        for (final id in [
          SemanticsIds.generatorMarker('task'),
          SemanticsIds.generatorMarker('bullet'),
          SemanticsIds.generatorMarker('number'),
          SemanticsIds.generatorToken('n'),
          SemanticsIds.generatorToken('k'),
          SemanticsIds.generatorToken('c1'),
          SemanticsIds.generatorToken('c2'),
        ])
          id: robot.chipEnabled(id),
      };

      await robot.focus(SemanticsIds.generatorBefore);
      expect(enabled().values, [true, true, true, true, true, true, false]);
      expect(
        robot.chipLabel(SemanticsIds.generatorToken('c1')),
        'Push-ups {c1}',
      );
      expect(
        robot.chipLabel(SemanticsIds.generatorToken('c2')),
        'Counter 2 {c2}',
      );
      await robot.focus(SemanticsIds.generatorAfter);
      expect(enabled().values, [false, false, false, true, true, true, false]);
      await robot.focus(SemanticsIds.generatorBeforeSeries);
      expect(enabled().values, [
        false,
        false,
        false,
        false,
        false,
        true,
        false,
      ]);

      // The chips that are off there are scrolled past.
      final live = tester.getRect(
        robot.carrier(SemanticsIds.generatorToken('c1')),
      );
      expect(live.left, greaterThanOrEqualTo(0));
      expect(live.right, lessThanOrEqualTo(360));
      await robot.focus(SemanticsIds.generatorBefore);
      expect(
        tester
            .getRect(robot.carrier(SemanticsIds.generatorMarker('task')))
            .left,
        16,
      );
      await robot.focus(SemanticsIds.generatorAfterSeries);
      expect(robot.stripShown, isTrue);
      await robot.done();
      expect(robot.stripShown, isFalse);
      await robot.focus(SemanticsIds.generatorCount);
      expect(robot.stripShown, isFalse, reason: 'a number takes no token');
      await robot.close();
    });

    testWidgets('no strip where no chip is live', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(counters: const [pushups]);
      await robot.toggleMore();
      await robot.focus(SemanticsIds.generatorBeforeSeries);
      expect(robot.stripShown, isFalse);
      await robot.focus(SemanticsIds.generatorBefore);
      expect(robot.stripShown, isTrue);
      await robot.close();
    });

    testWidgets('every chip is a full target, and a long name is cut before '
        'its token', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          counters: [
            CounterBinding(counterId: 'long'),
            CounterBinding(counterId: 'a'),
          ],
        ),
        counters: [
          GeneratorCounterChoice(id: 'long', name: 'Bulgarian ' * 9, step: 1),
          pushups,
        ],
      );
      await robot.focus(SemanticsIds.generatorBefore);
      for (final id in GeneratorSheetRobot.stripChips) {
        final size = tester.getSize(robot.carrier(id));
        expect(size.width, greaterThanOrEqualTo(48), reason: id);
        expect(size.height, greaterThanOrEqualTo(48), reason: id);
      }
      final chip = tester.getRect(
        robot.carrier(SemanticsIds.generatorToken('c1')),
      );
      expect(chip.width, FormMetrics.generatorCounterChipMaxWidth);
      expect(tester.getRect(find.text(' {c1}')).right, lessThan(chip.right));
      await robot.close();
    });

    testWidgets('spaces at the edges are underlined and stay ordinary in the '
        'value; only a live token wears primary', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(afterText: '  a {k} {c1} '),
      );
      final span = robot.drawnSpan(SemanticsIds.generatorAfter);
      final primary = Theme.of(tester.element(robot.sheet)).colorScheme.primary;
      final parts = span.children!.cast<TextSpan>();
      expect(
        [
          for (final part in parts)
            if (part.style?.decoration == TextDecoration.underline)
              (part.text, part.semanticsLabel, part.style?.decorationColor),
        ],
        [('\u00A0\u00A0', '  ', primary), ('\u00A0', ' ', primary)],
      );
      expect(
        [
          for (final part in parts)
            if (part.style?.color == primary) part.text,
        ],
        ['{k}'],
        reason: 'no counter is bound, so {c1} stays as typed',
      );
      // The caret and the selection are offsets into the drawn text.
      expect(span.toPlainText(includeSemanticsLabels: false).length, 13);

      expect(robot.textIn(SemanticsIds.generatorAfter), '  a {k} {c1} ');
      await robot.type(SemanticsIds.generatorAfter, ' b ');
      await robot.close();
      expect(outcome.drafts.single.afterText, ' b ');
      expect(outcome.drafts.single.afterText.contains('\u00A0'), isFalse);
    });

    testWidgets('what is composed keeps its own underline, and nothing is '
        'cut at an emoji or in a field of spaces', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      await robot.focus(SemanticsIds.generatorBefore);
      final controller = robot.controllerOf(SemanticsIds.generatorBefore);
      final primary = Theme.of(tester.element(robot.sheet)).colorScheme.primary;
      List<(String?, bool, bool)> parts(TextEditingValue value) {
        controller.value = value;
        final span = robot.drawnSpan(SemanticsIds.generatorBefore);
        expect(
          span.toPlainText(includeSemanticsLabels: false).length,
          value.text.length,
          reason: 'the caret counts in the drawn text',
        );
        return [
          for (final part in span.children!.cast<TextSpan>())
            (
              part.text,
              part.style?.decoration == TextDecoration.underline,
              part.style?.decorationColor == primary,
            ),
        ];
      }

      expect(
        parts(
          const TextEditingValue(
            text: 'ab cde ',
            selection: TextSelection.collapsed(offset: 6),
            composing: TextRange(start: 3, end: 6),
          ),
        ),
        [('ab ', false, false), ('cde', true, false), ('\u00A0', true, true)],
      );
      expect(parts(const TextEditingValue(text: ' \u{1F3CB}')), [
        ('\u00A0', true, true),
        ('\u{1F3CB}', false, false),
      ]);
      expect(parts(const TextEditingValue(text: '   ')), [
        ('\u00A0\u00A0\u00A0', true, true),
      ]);
      expect(parts(TextEditingValue.empty), isEmpty);
      await robot.close();
    });

    testWidgets('Enter writes a line break in all four, and Insert hands it '
        'over', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open();
      await robot.toggleMore();
      for (final id in [
        SemanticsIds.generatorBefore,
        SemanticsIds.generatorAfter,
        SemanticsIds.generatorBeforeSeries,
        SemanticsIds.generatorAfterSeries,
      ]) {
        await robot.focus(id);
        final keyboard = tester.testTextInput.setClientArgs!;
        expect(keyboard['inputAction'], 'TextInputAction.newline', reason: id);
        expect(
          (keyboard['inputType'] as Map)['name'],
          'TextInputType.multiline',
          reason: id,
        );
        await robot.type(id, 'a\nb');
        expect(robot.textIn(id), 'a\nb');
        expect(robot.hasFocus(id), isTrue);
      }
      await robot.insert();
      final config = outcome.request!.config;
      expect(
        {
          config.beforeText,
          config.afterText,
          config.beforeSeriesText,
          config.afterSeriesText,
        },
        {'a\nb'},
      );
    });

    testWidgets('a field grows with its lines to four and moves only what is '
        'under it', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open();
      double height() =>
          robot.rowAndView(SemanticsIds.generatorBefore).$1.height;
      await robot.focus(SemanticsIds.generatorBefore);
      final top = robot.rowAndView(SemanticsIds.generatorBefore).$1.top;
      final oneLine = height();
      expect(oneLine, 48);
      for (final (text, lines) in [
        ('- [ ] ', 1),
        ('- [ ] \n', 2),
        ('a\nb\nc\nd', 4),
        ('a\nb\nc\nd\ne\nf', 4),
      ]) {
        await tester.enterText(
          find.descendant(
            of: robot.carrier(SemanticsIds.generatorBefore),
            matching: find.byType(EditableText),
          ),
          text,
        );
        await tester.pumpAndSettle();
        expect(height(), oneLine + (lines - 1) * 20, reason: text);
        expect(robot.rowAndView(SemanticsIds.generatorBefore).$1.top, top);
      }
      // The line typed in is the one in sight.
      final (caret, field) = robot.caretIn(SemanticsIds.generatorBefore);
      expect(caret.center.dy, inInclusiveRange(60, field.height));
      await robot.close();
    });

    testWidgets('the space marks stand on the two edges of the whole text, '
        'and a token keeps its colour on every line', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(beforeText: ' a \n {n} \n{k} '),
      );
      final primary = Theme.of(tester.element(robot.sheet)).colorScheme.primary;
      final span = robot.drawnSpan(SemanticsIds.generatorBefore);
      expect(
        [
          for (final part in span.children!.cast<TextSpan>())
            (
              part.text,
              part.style?.decorationColor == primary,
              part.style?.color == primary,
            ),
        ],
        [
          ('\u00A0', true, false),
          ('a \n ', false, false),
          ('{n}', false, true),
          (' \n', false, false),
          ('{k}', false, true),
          ('\u00A0', true, false),
        ],
      );
      await robot.close();
    });
  });

  group('the markdown bar', () {
    testWidgets('and the strip stand under one hairline, with none between', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(barShortcuts: barShortcuts);
      await robot.focus(SemanticsIds.generatorBefore);
      final ground = Theme.of(tester.element(robot.sheet)).colorScheme;
      final line = find.descendant(
        of: robot.dock,
        matching: find.byType(Divider),
      );
      expect(line, findsOneWidget);
      expect(tester.widget<Divider>(line).color, ground.rowDivider);
      expect(tester.getRect(line).height, 1);
      expect(tester.getTopLeft(line), tester.getTopLeft(robot.dock));
      expect(
        find.descendant(
          of: robot.dock,
          matching: find.byType(MarkdownBarDivider),
        ),
        findsNothing,
      );
      // The bar's own line is part of the background it is drawn without.
      expect(
        tester
            .widget<Container>(
              find
                  .descendant(
                    of: robot.carrier(SemanticsIds.generatorBar),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration,
        isNull,
      );
      // Both rows fade at their edges into the sheet's ground.
      expect(
        [
          for (final fade in tester.widgetList<MarkdownBarEdgeFade>(
            find.descendant(
              of: robot.dock,
              matching: find.byType(MarkdownBarEdgeFade),
            ),
          ))
            fade.ground,
        ],
        [ground.pageGround, ground.pageGround],
      );
      await robot.close();
    });

    // On a desktop a press outside a text field takes its focus; the dock is
    // no outside.
    testWidgets(
      'a mouse on a chip or a button leaves the focus in the field',
      (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(barShortcuts: barShortcuts);
        await robot.focus(SemanticsIds.generatorBefore);
        await tester.tap(
          robot.carrier(SemanticsIds.generatorMarker('task')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(robot.textIn(SemanticsIds.generatorBefore), '- [ ] ');
        expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);

        await robot.tapShortcut('default_bold', kind: PointerDeviceKind.mouse);
        expect(robot.textIn(SemanticsIds.generatorBefore), '- [ ] ****');
        expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
        await robot.close();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.windows,
        TargetPlatform.macOS,
      }),
    );

    for (final id in [
      SemanticsIds.generatorBeforeSeries,
      SemanticsIds.generatorAfterSeries,
    ]) {
      testWidgets('a tap writes into $id, on its caret\'s line', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await robot.open(barShortcuts: barShortcuts);
        await robot.toggleMore();
        await robot.type(id, 'Plan\n');
        await robot.tapShortcut('default_bold');
        expect(robot.textIn(id), 'Plan\n****');
        expect(
          robot.controllerOf(id).selection,
          const TextSelection.collapsed(offset: 7),
        );
        expect(robot.hasFocus(id), isTrue);
        await robot.close();
        final draft = outcome.drafts.single;
        expect(
          id == SemanticsIds.generatorBeforeSeries
              ? draft.beforeSeriesText
              : draft.afterSeriesText,
          'Plan\n****',
        );
      });
    }

    testWidgets('stands under the strip while a text is typed, and nowhere '
        'else', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(barShortcuts: barShortcuts);
      await robot.toggleMore();
      expect(robot.barShown, isFalse);

      for (final keyboard in [0.0, 300.0, 0.0]) {
        await robot.focus(SemanticsIds.generatorBefore);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(robot.stripShown, isTrue);
        expect(robot.bar.top, robot.strip.bottom);
        expect(robot.bar.bottom, 780 - keyboard);
        expect(robot.previewPinned, isTrue);
      }

      await robot.focus(SemanticsIds.generatorBeforeSeries);
      expect(robot.stripShown, isFalse, reason: 'no counter to offer');
      expect(robot.barShown, isTrue);
      await robot.focus(SemanticsIds.generatorCount);
      expect(robot.barShown, isFalse);
      await robot.focus(SemanticsIds.generatorAfter);
      expect(robot.barShown, isTrue);
      await robot.done();
      expect(robot.barShown, isFalse);
      expect(robot.stripShown, isFalse);
      await robot.close();

      await robot.open();
      await robot.focus(SemanticsIds.generatorBefore);
      expect(robot.stripShown, isTrue);
      expect(robot.barShown, isFalse, reason: 'no shortcuts handed over');
      await robot.close();
    });

    testWidgets('draws the shortcuts and none of the note\'s own buttons', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        barShortcuts: [
          ...barShortcuts.take(2),
          DefaultMarkdownShortcuts.shortcuts
              .singleWhere(
                (s) => s.insertType == CustomMarkdownShortcut.generatorType,
              )
              .copyWith(isVisible: true),
        ],
      );
      await robot.focus(SemanticsIds.generatorBefore);
      expect(
        find.descendant(
          of: robot.carrier(SemanticsIds.generatorBar),
          matching: find.byType(Tooltip),
        ),
        findsNWidgets(2),
      );
      await robot.close();
    });

    for (final id in [
      SemanticsIds.generatorBefore,
      SemanticsIds.generatorAfter,
    ]) {
      testWidgets('a tap writes into $id and keeps the keyboard', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await robot.open(barShortcuts: barShortcuts);
        await robot.type(id, 'one\ntwo');
        final controller = robot.controllerOf(id);

        controller.selection = const TextSelection(
          baseOffset: 4,
          extentOffset: 7,
        );
        await robot.tapShortcut('default_bold');
        expect(controller.text, 'one\n**two**');
        expect(controller.selection, const TextSelection.collapsed(offset: 11));

        controller.selection = const TextSelection.collapsed(offset: 3);
        await robot.tapShortcut('default_italic');
        final (before, after) = switch (barShortcuts.singleWhere(
          (s) => s.id == 'default_italic',
        )) {
          final s => (s.beforeText, s.afterText),
        };
        expect(controller.text, 'one$before$after\n**two**');
        expect(
          controller.selection,
          TextSelection.collapsed(offset: 3 + before.length),
        );

        expect(robot.hasFocus(id), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(robot.previewLines.first, contains('New line **two**'));
        await robot.close();
        final draft = outcome.drafts.single;
        expect(
          id == SemanticsIds.generatorBefore
              ? draft.beforeText
              : draft.afterText,
          controller.text,
        );
      });
    }

    testWidgets('a shortcut\'s own {c1} becomes the Generator\'s token', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          middle: GeneratorMiddle.none,
          counters: [CounterBinding(counterId: 'a')],
        ),
        counters: const [pushups],
        counterValues: {'a': 4},
        barShortcuts: const [
          CustomMarkdownShortcut(
            id: 'mine',
            label: 'Set',
            iconCodePoint: 0xe145,
            iconFontFamily: 'MaterialIcons',
            beforeText: 'Set {c1}',
            afterText: '',
          ),
        ],
      );
      await robot.focus(SemanticsIds.generatorBefore);
      await robot.tapShortcut('mine');
      expect(robot.previewLines.first, 'Set 5');
      await robot.close();
    });

    // On a desktop the menu takes the focus while it is open.
    testWidgets(
      'the heading menu\'s pick lands in the field, at the level picked',
      (tester) async {
        final robot = GeneratorSheetRobot(tester);
        await robot.open(barShortcuts: barShortcuts);
        await robot.type(SemanticsIds.generatorBefore, 'Day');
        for (final (level, text) in [
          (3, '### Day'),
          (2, '## Day'),
          (2, 'Day'),
        ]) {
          await robot.tapShortcut('default_header');
          expect(robot.barShown, isTrue);
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.editorHeadingLevel(level)),
          );
          await tester.pumpAndSettle();
          expect(robot.textIn(SemanticsIds.generatorBefore), text);
          expect(robot.hasFocus(SemanticsIds.generatorBefore), isTrue);
        }
        await robot.close();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );

    testWidgets('gives way in landscape before the strip does, and the line '
        'typed in stays in view as the keyboard comes and goes', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(size: const Size(780, 360), barShortcuts: barShortcuts);
      for (final id in [
        SemanticsIds.generatorBefore,
        SemanticsIds.generatorAfter,
      ]) {
        await robot.type(id, 'a\nb\nc');
        for (final (keyboard, strip, bar) in [
          (0.0, true, true),
          (120.0, true, false),
          (160.0, false, false),
          (120.0, true, false),
          (70.0, true, true),
          (160.0, false, false),
          (0.0, true, true),
        ]) {
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          expect((robot.stripShown, robot.barShown), (strip, bar));
          final (_, view) = robot.rowAndView(id);
          if (strip) expect(view.height, greaterThanOrEqualTo(84));
          final caret = robot.caretOnScreen(id);
          expect(caret.top, greaterThanOrEqualTo(view.top), reason: id);
          expect(caret.bottom, lessThanOrEqualTo(view.bottom), reason: id);
        }
        // And as it grows, with nothing but the keyboard under it.
        tester.view.viewInsets = const FakeViewPadding(bottom: 160);
        await tester.pumpAndSettle();
        for (final text in ['a', 'a\nb', 'a\nb\nc\nd', 'a\nb\nc\nd\ne']) {
          await tester.enterText(
            find.descendant(
              of: robot.carrier(id),
              matching: find.byType(EditableText),
            ),
            text,
          );
          await tester.pumpAndSettle();
          final (_, view) = robot.rowAndView(id);
          final caret = robot.caretOnScreen(id);
          expect(caret.top, greaterThanOrEqualTo(view.top), reason: text);
          expect(caret.bottom, lessThanOrEqualTo(view.bottom), reason: text);
        }
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await robot.close();
    });

    testWidgets('a form scrolled on past the field stays there as the '
        'keyboard closes', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(barShortcuts: barShortcuts);
      await robot.toggleMore();
      await robot.focus(SemanticsIds.generatorBefore);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(robot.carrier(SemanticsIds.generatorUnit));
      await tester.pumpAndSettle();
      double top() =>
          tester.getTopLeft(robot.carrier(SemanticsIds.generatorUnit)).dy;
      final before = top();
      for (final keyboard in [200.0, 100.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(top(), before, reason: 'at $keyboard');
      }
      expect(robot.barShown, isTrue);
      await robot.close();
    });

    testWidgets('the preview stands or scrolls by the room there is, whatever '
        'is typed', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(barShortcuts: barShortcuts);
      for (final (keyboard, pinned) in [(300.0, true), (340.0, false)]) {
        await robot.focus(SemanticsIds.generatorBefore);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        for (final text in ['', 'a', 'a\nb', 'a\nb\nc\nd\ne', 'a']) {
          await tester.enterText(
            find.descendant(
              of: robot.carrier(SemanticsIds.generatorBefore),
              matching: find.byType(EditableText),
            ),
            text,
          );
          await tester.pumpAndSettle();
          expect(robot.previewPinned, pinned, reason: '"$text" at $keyboard');
          expect((robot.stripShown, robot.barShown), (true, true));
        }
      }
      await robot.close();
    });

    testWidgets('a field that grows on a phone keeps its line above the dock', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      await robot.open(barShortcuts: barShortcuts);
      await robot.toggleMore();
      for (final id in [
        SemanticsIds.generatorBefore,
        SemanticsIds.generatorAfter,
        SemanticsIds.generatorAfterSeries,
      ]) {
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await robot.focus(id);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        for (var text = 'a'; text.length < 12; text = '$text\na') {
          await tester.enterText(
            find.descendant(
              of: robot.carrier(id),
              matching: find.byType(EditableText),
            ),
            text,
          );
          await tester.pumpAndSettle();
          final (_, view) = robot.rowAndView(id);
          expect(view.bottom, lessThan(robot.bar.top));
          final caret = robot.caretOnScreen(id);
          expect(caret.top, greaterThanOrEqualTo(view.top), reason: id);
          expect(caret.bottom, lessThanOrEqualTo(view.bottom), reason: id);
        }
      }
      await robot.close();
    });
  });

  group('the counters', () {
    testWidgets('are previewed from one read, and no keystroke reads again', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(
          middle: GeneratorMiddle.none,
          count: 3,
          counters: [CounterBinding(counterId: 'a')],
        ),
        counters: const [pushups, squats],
        counterValues: {'a': 4, 'b': 50},
      );
      expect(outcome.reads, ['a']);

      await robot.type(SemanticsIds.generatorBefore, '{c1}');
      await robot.type(SemanticsIds.generatorAfter, ' of {c2}');
      expect(robot.previewLines, ['5 of {c2}', '6 of {c2}', '7 of {c2}']);
      expect(outcome.reads, ['a']);

      await robot.toggleMore();
      await robot.pickLabel(SemanticsIds.generatorCounter(2), 'Squats');
      expect(outcome.reads, ['a', 'b']);
      expect(robot.previewLines, ['5 of 60', '6 of 70', '7 of 80']);

      await robot.pickLabel(SemanticsIds.generatorCounterOp(2), 'Decrement');
      expect(robot.previewLines, ['5 of 40', '6 of 30', '7 of 20']);
      expect(outcome.reads, ['a', 'b']);
      await robot.insert();
      expect(outcome.request!.config.counters, const [
        CounterBinding(counterId: 'a'),
        CounterBinding(counterId: 'b', op: CounterOp.decrement),
      ]);
    });

    testWidgets('{c2} waits for {c1}, which stays bound under it', (
      tester,
    ) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(counters: const [pushups, squats]);
      await robot.toggleMore();
      expect(robot.menuEnabled(SemanticsIds.generatorCounter(1)), isTrue);
      expect(robot.menuEnabled(SemanticsIds.generatorCounterOp(1)), isFalse);
      expect(robot.menuEnabled(SemanticsIds.generatorCounter(2)), isFalse);

      await robot.pickLabel(SemanticsIds.generatorCounter(1), 'Push-ups');
      expect(robot.menuEnabled(SemanticsIds.generatorCounterOp(1)), isTrue);
      await robot.pickLabel(SemanticsIds.generatorCounter(2), 'Squats');
      expect(
        await robot.itemEnabled(SemanticsIds.generatorCounter(1), 'None'),
        isFalse,
      );
      await robot.pickLabel(SemanticsIds.generatorCounter(2), 'None');
      await robot.pickLabel(SemanticsIds.generatorCounter(1), 'None');
      expect(robot.menuValue(SemanticsIds.generatorCounter(1)), 'None');
      await robot.close();
      expect(outcome.drafts.single.counters, isEmpty);
    });

    testWidgets('one picked over a counter that is gone starts from '
        'Increment', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(
          afterText: '{c1}',
          counters: [
            CounterBinding(counterId: 'gone', op: CounterOp.decrement),
            CounterBinding(counterId: 'b', op: CounterOp.keep),
          ],
        ),
        counters: const [pushups, squats],
        counterValues: {'a': 4},
      );
      await robot.toggleMore();
      expect(robot.menuValue(SemanticsIds.generatorCounter(1)), 'None');
      expect(robot.menuValue(SemanticsIds.generatorCounter(2)), 'Squats');
      await robot.pickLabel(SemanticsIds.generatorCounter(1), 'Push-ups');
      expect(robot.menuValue(SemanticsIds.generatorCounterOp(1)), 'Increment');
      expect(robot.previewLines.first, '2026-12-255');

      // A live counter swapped for another keeps what its row shows.
      await robot.pickLabel(SemanticsIds.generatorCounter(2), 'Push-ups');
      await robot.close();
      expect(outcome.drafts.single.counters, const [
        CounterBinding(counterId: 'a'),
        CounterBinding(counterId: 'a', op: CounterOp.keep),
      ]);
    });

    testWidgets('the first can be taken away over a second that is gone, '
        'which does not move up', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(
        initial: const GeneratorConfig(
          counters: [
            CounterBinding(counterId: 'a'),
            CounterBinding(counterId: 'gone'),
          ],
        ),
        counters: const [pushups],
      );
      await robot.toggleMore();
      expect(robot.menuValue(SemanticsIds.generatorCounter(2)), 'None');
      await robot.pickLabel(SemanticsIds.generatorCounter(1), 'None');
      await robot.close();
      expect(outcome.drafts.single.counters, isEmpty);
    });

    testWidgets('a value read late counts for its own counter only', (
      tester,
    ) async {
      final late = Completer<int?>();
      final robot = GeneratorSheetRobot(tester);
      await robot.open(
        initial: const GeneratorConfig(
          middle: GeneratorMiddle.none,
          afterText: '{c1}',
          counters: [CounterBinding(counterId: 'a')],
        ),
        counters: const [pushups, squats],
        readCounter: (id) => id == 'a' ? late.future : Future.value(50),
      );
      expect(robot.previewLines.first, '{c1}');
      await robot.toggleMore();
      await robot.pickLabel(SemanticsIds.generatorCounter(1), 'Squats');
      expect(robot.previewLines.first, '60');
      late.complete(4);
      await tester.pumpAndSettle();
      expect(robot.previewLines.first, '60');
      await robot.close();
    });

    testWidgets('are off without a counter, and a binding to one that is gone '
        'is kept as it stands', (tester) async {
      const stored = GeneratorConfig(
        afterText: '{c1}',
        counters: [CounterBinding(counterId: 'gone')],
      );
      final robot = GeneratorSheetRobot(tester);
      final outcome = await robot.open(initial: stored);
      await robot.toggleMore();
      expect(robot.menuEnabled(SemanticsIds.generatorCounter(1)), isFalse);
      expect(robot.menuValue(SemanticsIds.generatorCounter(1)), 'None');
      expect(robot.previewLines.first, '2026-12-25{c1}');
      await robot.close();
      expect(outcome.reads, isEmpty);
      expect(outcome.drafts, [stored]);
    });
  });

  group('popped from outside', () {
    for (final (name, id) in [
      ('the day picker', SemanticsIds.generatorStart),
      ('a menu', SemanticsIds.generatorSeparator),
    ]) {
      testWidgets('with $name open, it hands the draft over once', (
        tester,
      ) async {
        final robot = GeneratorSheetRobot(tester);
        final outcome = await robot.open(
          initial: const GeneratorConfig(count: 3),
        );
        await robot.toggleMore();
        await robot.tap(id);
        await robot.popFromOutside();
        expect(robot.isOpen, isFalse);
        expect(tester.takeException(), isNull);
        expect(outcome.request, isNull);
        expect(outcome.drafts, [const GeneratorConfig(count: 3)]);
      });
    }
  });

  testWidgets('Start and Step stand in the middle of the slot that is as '
      'tall as their taller words', (tester) async {
    final robot = GeneratorSheetRobot(tester);
    await robot.open(locale: 'ro', textScale: 1.3);
    for (final middle in GeneratorMiddle.values) {
      await robot.pickMiddle(middle);
      for (final live in [
        find.byWidgetPredicate(
          (widget) =>
              widget is FormPickerRow &&
                  widget.identifier == SemanticsIds.generatorStart ||
              widget is FormStepperRow &&
                  widget.fieldIdentifier == SemanticsIds.generatorNumberStart,
        ),
        find.byWidgetPredicate(
          (widget) =>
              widget is FormStepperRow &&
              widget.fieldIdentifier == SemanticsIds.generatorStep,
        ),
      ]) {
        final slot = find
            .ancestor(of: live, matching: find.byType(FormCaptionSlot))
            .first;
        expect(
          tester.getCenter(live).dy,
          moreOrLessEquals(tester.getCenter(slot).dy),
          reason: middle.name,
        );
      }
    }
    expect(robot.stepperValue(SemanticsIds.generatorEach), 'o singură dată');
    await robot.toggleMore();
    expect(find.text('În ordine inversă'), findsOneWidget);
    await robot.close();
  });

  testWidgets('the title is a heading and every stepper button says whose it '
      'is', (tester) async {
    final robot = GeneratorSheetRobot(tester);
    await robot.open(
      initial: const GeneratorConfig(
        middle: GeneratorMiddle.number,
        repeatEach: 3,
      ),
    );
    final title = tester
        .getSemantics(find.text('Generator'))
        .getSemanticsData();
    expect(title.headingLevel, 1);
    expect(
      {
        for (final id in [
          SemanticsIds.generatorNumberStart,
          SemanticsIds.generatorStep,
          SemanticsIds.generatorCount,
          SemanticsIds.generatorEach,
        ])
          robot.stepperTooltips(id),
      },
      {
        ('Less, Start', 'More, Start'),
        ('Less, Step', 'More, Step'),
        ('Less, How many', 'More, How many'),
        ('Less, Each value', 'More, Each value'),
      },
    );
    expect(
      tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.generatorEach))
          .label,
      'Each value\n3 times',
    );
    await robot.close();
  });

  testWidgets('More options opens folded, counts what it hides, and stays '
      'where it is', (tester) async {
    final robot = GeneratorSheetRobot(tester);
    await robot.open(
      initial: const GeneratorConfig(
        beforeText: 'not one of them',
        unit: GeneratorUnit.weeks,
        backwards: true,
        counters: [CounterBinding(counterId: 'a', op: CounterOp.keep)],
      ),
      counters: const [pushups],
    );
    expect(robot.moreLabel, 'More options · 4 changed');
    expect(robot.carrier(SemanticsIds.generatorUnit), findsNothing);

    double top() =>
        tester.getTopLeft(robot.carrier(SemanticsIds.generatorMoreOptions)).dy;
    await tester.ensureVisible(
      robot.carrier(SemanticsIds.generatorMoreOptions),
    );
    await tester.pumpAndSettle();
    final before = top();
    await robot.toggleMore();
    expect(top(), before);
    expect(robot.moreLabel, 'Fewer options');
    expect(robot.menuValue(SemanticsIds.generatorUnit), 'Weeks');
    expect(robot.weekdaysEnabled, isFalse);

    await robot.reset();
    await robot.toggleMore();
    expect(robot.moreLabel, 'More options');
    await robot.close();
  });

  testWidgets('where nothing has to scroll the row stays put when the options '
      'fold as well', (tester) async {
    final robot = GeneratorSheetRobot(tester);
    await robot.open(size: const Size(412, 1800));
    double top() =>
        tester.getTopLeft(robot.carrier(SemanticsIds.generatorMoreOptions)).dy;
    final before = top();
    await robot.toggleMore();
    expect(top(), before);
    await robot.toggleMore();
    expect(top(), before);
    await robot.close();
  });

  // At 2.0 a text row and a second line of it no longer fit between the
  // preview and the two rows over the keyboard, so the preview scrolls away.
  for (final (locale, scale, dark, pinned) in [
    ('de', 2.0, false, false),
    ('ro', 2.0, true, false),
    ('en', 1.0, false, true),
  ]) {
    testWidgets('$locale at text scale $scale on 360 by 780: nothing '
        'overflows and no word is cut', (tester) async {
      final robot = GeneratorSheetRobot(tester);
      final errors = await layoutErrorsDuring(() async {
        await robot.open(
          initial: const GeneratorConfig(
            beforeText: '- [ ] ',
            count: 30,
            repeatEach: 3,
          ),
          counters: const [pushups, squats],
          barShortcuts: barShortcuts,
          locale: locale,
          textScale: scale,
          dark: dark,
        );
        await robot.toggleMore();
        for (final middle in GeneratorMiddle.values) {
          await robot.pickMiddle(middle);
          expect(
            // The title's line is a few dp taller than the 48 dp header at
            // 2.0, on every sheet with this header; its glyphs stand whole.
            textCuts(tester, robot.sheet, except: {'Generator'}),
            isEmpty,
            reason: middle.name,
          );
        }
        await robot.focus(SemanticsIds.generatorBefore);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(robot.stripShown, isTrue);
        expect(robot.barShown, isTrue);
        expect(robot.previewPinned, pinned);
        await robot.type(SemanticsIds.generatorBefore, 'a\nb\nc\nd\ne');
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(robot.barShown, isTrue);
        expect(robot.previewPinned, isTrue);
      });
      expect(errors.map((error) => error.exceptionAsString()), isEmpty);
      await robot.close();
    });
  }

  // The weekday circles are the recorded exception: seven full targets do
  // not fit the phone, and their cells are taller instead.
  testWidgets('every control a finger aims at is 48 by 48 dp, named and one '
      'node', (tester) async {
    final robot = GeneratorSheetRobot(tester);
    await robot.open(
      initial: const GeneratorConfig(
        counters: [CounterBinding(counterId: 'a')],
      ),
      counters: const [pushups, squats],
      barShortcuts: barShortcuts,
    );
    await robot.toggleMore();
    await robot.pickDay(SemanticsIds.generatorUntil, 28);
    await robot.focus(SemanticsIds.generatorBefore);
    for (final id in [
      SemanticsIds.generatorClose,
      SemanticsIds.generatorInsert,
      SemanticsIds.generatorBefore,
      SemanticsIds.generatorMiddle('date'),
      SemanticsIds.generatorMiddle('number'),
      SemanticsIds.generatorMiddle('none'),
      SemanticsIds.generatorAfter,
      SemanticsIds.generatorStart,
      for (final stepper in [
        SemanticsIds.generatorStep,
        SemanticsIds.generatorCount,
        SemanticsIds.generatorEach,
      ]) ...[
        SemanticsIds.generatorLess(stepper),
        SemanticsIds.generatorMore(stepper),
      ],
      SemanticsIds.generatorStep,
      SemanticsIds.generatorCount,
      SemanticsIds.generatorUntil,
      SemanticsIds.generatorUntilClear,
      SemanticsIds.generatorReset,
      SemanticsIds.generatorMoreOptions,
      SemanticsIds.generatorUnit,
      SemanticsIds.generatorBackwards,
      SemanticsIds.generatorFormat,
      SemanticsIds.generatorSeparator,
      SemanticsIds.generatorBeforeSeries,
      SemanticsIds.generatorAfterSeries,
      SemanticsIds.generatorCounter(1),
      SemanticsIds.generatorCounterOp(1),
      SemanticsIds.generatorCounter(2),
      SemanticsIds.generatorCounterOp(2),
      ...GeneratorSheetRobot.stripChips,
      for (final shortcut in barShortcuts)
        SemanticsIds.markdownBarShortcut(shortcut.id),
    ]) {
      await tester.ensureVisible(robot.carrier(id));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsIdentifier(id));
      final SemanticsData data = node.getSemanticsData();
      expect(node.rect.height, greaterThanOrEqualTo(48), reason: id);
      expect(node.rect.width, greaterThanOrEqualTo(48), reason: id);
      expect(
        node.mergeAllDescendantsIntoThisNode || node.childrenCount == 0,
        isTrue,
        reason: '$id is one node',
      );
      expect(
        '${data.label}${data.tooltip}${data.hint}',
        isNotEmpty,
        reason: id,
      );
    }
    await robot.close();
  });
}
