import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_rule_problem.dart';
import 'package:anta/widgets/calendar_check_number_sheet.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_number_robot.dart';
import 'support/calendar_check_rule_robot.dart';
import 'support/layout_errors.dart';

/// The rule sheet (`sheets.md` §3, record BB): what Done hands back, one
/// height in every state, the read-back's problems in their order, the
/// target per measure, the rows and the sub-sheets they open, the keyboard,
/// semantics and the three languages.
void main() {
  // Real glyphs: the keyboard's figures and the heights are the spec's
  // measurements, which the test font's square glyphs would not reproduce.
  setUpAll(loadGoldenFonts);

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 4);

  // A run with minutes in its text, the preview's one row.
  final run = CalendarEvent(
    id: 'run',
    title: 'Morning run',
    categoryId: 'cardio',
    startDate: day(2026, 12, 2),
    rule: const OneTimeRecurrence(),
    description: 'minutes 40',
  );
  final input = CheckReportInput(
    events: List.unmodifiable([run]),
    today: today,
    weekStart: CalendarWeekStart.monday,
  );

  CalendarCategory category(String id, String name, int order) =>
      CalendarCategory(
        id: id,
        name: name,
        colorValue: 0xFF3949AB,
        iconKey: 'event',
        sortOrder: order,
        isBuiltIn: false,
      );
  final catalogue = [
    category('cardio', 'Cardio', 0),
    category('running', 'Running', 1),
    category('swim', 'Swim', 2),
  ];

  const minutes = CheckNumber(key: 'minutes');
  const slow = CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d).*x|(\d)');
  const cardio5 = CheckRule(categoryIds: {'cardio'}, target: 5);

  /// Spends [slow] for the session (AW).
  void spend() {
    final reader = CheckNumberReader.of(slow);
    for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
      reader.read('${'1' * 1000}$i');
    }
    expect(reader.problem, CheckPatternProblem.ranOut);
  }

  setUp(() {
    CheckNumberReader.resetForTesting();
    CalendarCategories.updateCache(catalogue);
  });
  tearDown(() {
    CalendarCategories.updateCache(const []);
    CheckNumberReader.resetForTesting();
  });

  group('Done', () {
    const seeds = {
      CheckMeasure.times: 1,
      CheckMeasure.days: 1,
      CheckMeasure.hours: 1,
      CheckMeasure.minutes: 30,
      CheckMeasure.missed: 1,
      CheckMeasure.tasks: 1,
    };
    for (final MapEntry(key: measure, value: seed) in seeds.entries) {
      testWidgets('returns a new $measure rule at its seed', (tester) async {
        final robot = CheckRuleRobot(tester);
        final outcome = await robot.show(input: input);
        if (measure != CheckMeasure.times) await robot.pickMeasure(measure);
        await robot.done();
        expect(outcome.returned, isTrue);
        expect(outcome.saved, CheckRule(measure: measure, target: seed));
      });
    }

    testWidgets('returns the text number with the number the number sheet '
        'gave', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.pickMeasure(CheckMeasure.number);
      expect(robot.numberSheetOpen, isTrue);
      final number = CheckNumberRobot(tester);
      await number.typeLabel('minutes');
      await number.settle();
      await number.done();
      await robot.typeTarget('150');
      await robot.done();
      expect(
        outcome.saved,
        const CheckRule(
          measure: CheckMeasure.number,
          target: 150,
          number: minutes,
        ),
      );
    });

    testWidgets('returns at most and at least', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.atMost();
      await robot.done();
      expect(
        outcome.saved,
        cardio5.copyWith(comparison: CheckComparison.atMost),
      );

      final again = await robot.show(
        initial: cardio5.copyWith(comparison: CheckComparison.atMost),
        input: input,
      );
      await robot.atLeast();
      await robot.done();
      expect(again.saved, cardio5);
    });

    for (final typed in ['2,5', '2.5']) {
      testWidgets('returns hours typed as $typed', (tester) async {
        final robot = CheckRuleRobot(tester);
        final outcome = await robot.show(input: input);
        await robot.pickMeasure(CheckMeasure.hours);
        await robot.typeTarget(typed);
        await robot.done();
        expect(
          outcome.saved,
          const CheckRule(measure: CheckMeasure.hours, target: 2.5),
        );
      });
    }

    testWidgets('returns the filter trimmed', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.typeContains('  legs ');
      await robot.done();
      expect(outcome.saved, cardio5.copyWith(contains: 'legs'));
    });

    testWidgets('returns every category as the empty set', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.pickCategories(['Cardio']);
      expect(robot.categories, 'Every category');
      await robot.done();
      expect(outcome.saved, const CheckRule(target: 5));
    });

    testWidgets('drops a draft number under another measure', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 150,
          number: minutes,
        ),
        input: input,
      );
      await robot.pickMeasure(CheckMeasure.times);
      expect(robot.numberRow.value, 'minutes, total', reason: 'kept, dimmed');
      await robot.done();
      expect(outcome.saved, const CheckRule());
      expect(outcome.saved!.number, isNull);
    });

    testWidgets('judges the rule at the press: a category deleted with no '
        'rebuild keeps the sheet and is named', (tester) async {
      // A sync can change the catalogue under the sheet without drawing it
      // again (SC6).
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      CalendarCategories.updateCache([catalogue[1], catalogue[2]]);
      await robot.done();
      expect(outcome.returned, isFalse);
      expect(robot.isOpen, isTrue);
      expect(robot.readBack, 'Needs a category');
      expect(robot.readBackIsError, isTrue);
      expect(robot.canDone, isFalse);
    });

    testWidgets('Remove returns the removal', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.remove();
      expect(outcome.result, isA<CheckRuleRemoved>());
    });

    testWidgets('✕, the barrier and system back return null', (tester) async {
      final robot = CheckRuleRobot(tester);
      for (final leave in [robot.close, robot.tapBarrier, robot.systemBack]) {
        final outcome = await robot.show(initial: cardio5, input: input);
        await robot.atMost();
        await leave();
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
        expect(robot.isOpen, isFalse);
      }
    });

    testWidgets('a new rule has no Remove; the only rule\'s is disabled and '
        'says so', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      expect(robot.byId(SemanticsIds.checkRuleRemove), findsNothing);
      expect(find.text('New rule'), findsOneWidget);

      final handle = tester.ensureSemantics();
      final outcome = await robot.show(
        initial: cardio5,
        canRemove: false,
        input: input,
      );
      expect(find.text('Edit rule'), findsOneWidget);
      expect(
        tester.getSemantics(robot.byId(SemanticsIds.checkRuleRemove)),
        isSemantics(
          label: 'Remove rule',
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      await tester.tap(robot.byId(SemanticsIds.checkRuleRemove));
      await tester.pumpAndSettle();
      expect(outcome.returned, isFalse);
      handle.dispose();
    });
  });

  group('heights (BO, BP)', () {
    const phone = Size(360, 780);
    // Long names, so the Categories value and the read-back reach their
    // widest; "endurance" is never on a rule the sheet opens with.
    final longCatalogue = [
      category('cardio', 'Cardio', 0),
      category('strength', 'Krafttraining im Studio', 1),
      category('mobility', 'Mobilität und Dehnen', 2),
      category('endurance', 'Ausdauertraining draußen', 3),
    ];
    const withMinutes = CheckRule(
      categoryIds: {'cardio'},
      target: 5,
      number: minutes,
    );

    Finder ofSheet(Type type) => find.descendant(
      of: find.byType(CalendarCheckRuleSheet),
      matching: find.byType(type),
    );
    Finder rowOf(CheckRuleRobot robot, String id, Type type) =>
        find.ancestor(of: robot.byId(id), matching: find.byType(type)).first;

    /// Each part of the sheet, top to bottom, by its drawn height.
    Map<String, double> partsOf(WidgetTester tester, CheckRuleRobot robot) {
      double of(Finder finder) => tester.getSize(finder).height;
      final labels = ofSheet(FormSectionLabel);
      return {
        'handle': of(ofSheet(FormSheetHandle)),
        'header': of(ofSheet(FormSheetHeader)),
        'counted': of(labels.at(0)),
        'categories': of(
          rowOf(robot, SemanticsIds.checkRuleCategories, FormPickerRow),
        ),
        'contains': of(
          rowOf(robot, SemanticsIds.checkRuleContains, FormEntryRow),
        ),
        'count': of(rowOf(robot, SemanticsIds.checkRuleMeasure, CheckSizedRow)),
        'number': of(rowOf(robot, SemanticsIds.checkRuleNumber, FormPickerRow)),
        'target': of(labels.at(1)),
        'chips': of(ofSheet(FormChipRow)),
        'stepper': of(
          rowOf(robot, SemanticsIds.checkRuleTarget, FormStepperRow),
        ),
        'read-back': robot.readBackSlotRect.height,
        if (robot.byId(SemanticsIds.checkRuleRemove).evaluate().isNotEmpty)
          'remove': of(
            rowOf(robot, SemanticsIds.checkRuleRemove, FormActionRow),
          ),
      };
    }

    /// The sheet's content height from its parts and the named gaps: two
    /// groups of four and two rows with their hairlines, the first one's
    /// trailing gap, the read-back, and Remove's gap and row when editing.
    double sumOf(Map<String, double> parts) {
      final remove = parts['remove'];
      return parts['handle']! +
          parts['header']! +
          FormMetrics.bodyTop +
          parts['counted']! +
          parts['categories']! +
          parts['contains']! +
          parts['count']! +
          parts['number']! +
          3 * RowMetrics.dividerThickness +
          RowMetrics.groupGap +
          parts['target']! +
          parts['chips']! +
          RowMetrics.dividerThickness +
          parts['stepper']! +
          parts['read-back']! +
          (remove == null ? 0 : RowMetrics.groupGap + remove) +
          FormMetrics.bodyBottom;
    }

    String describe(Map<String, double> parts, double sheet) => [
      for (final MapEntry(:key, :value) in parts.entries)
        if (key != 'handle' && key != 'header')
          '$key ${value.toStringAsFixed(1)}',
      'sheet ${sheet.toStringAsFixed(1)}',
    ].join(', ');

    // As built, per row (the record's table). The header and the handle are
    // the shared chrome's and summed as drawn.
    const built = {
      'en 1.0 360':
          'counted 20.0, categories 48.0, contains 48.0, count 48.0, '
          'number 48.0, target 20.0, chips 48.0, stepper 48.0, '
          'read-back 62.0, remove 48.0, sheet 580.0',
      'en 1.3 360':
          'counted 24.0, categories 48.0, contains 54.0, count 48.0, '
          'number 48.0, target 24.0, chips 48.0, stepper 48.0, '
          'read-back 77.0, remove 48.0, sheet 609.0',
      'en 2.0 360':
          'counted 34.0, categories 94.0, contains 68.0, count 94.0, '
          'number 52.0, target 34.0, chips 48.0, stepper 100.0, '
          'read-back 116.0, remove 52.0, sheet 717.6',
      'de 1.0 360':
          'counted 20.0, categories 48.0, contains 48.0, count 48.0, '
          'number 48.0, target 20.0, chips 48.0, stepper 48.0, '
          'read-back 62.0, remove 48.0, sheet 580.0',
      'de 1.3 360':
          'counted 24.0, categories 48.0, contains 54.0, count 66.0, '
          'number 48.0, target 24.0, chips 48.0, stepper 48.0, '
          'read-back 77.0, remove 48.0, sheet 627.0',
      'ro 1.0 360':
          'counted 20.0, categories 48.0, contains 48.0, count 48.0, '
          'number 48.0, target 20.0, chips 48.0, stepper 48.0, '
          'read-back 62.0, remove 48.0, sheet 580.0',
      'en 1.0 412':
          'counted 20.0, categories 48.0, contains 48.0, count 48.0, '
          'number 48.0, target 20.0, chips 48.0, stepper 48.0, '
          'read-back 62.0, remove 48.0, sheet 580.0',
    };

    for (final (locale, scale, size) in [
      ('en', 1.0, phone),
      ('en', 1.3, phone),
      ('en', 2.0, phone),
      ('de', 1.0, phone),
      ('de', 1.3, phone),
      ('ro', 1.0, phone),
      ('en', 1.0, const Size(412, 915)),
    ]) {
      testWidgets('$locale at $scale on ${size.width}: the sheet is its parts, '
          'a new rule exactly the Remove group shorter', (tester) async {
        final robot = CheckRuleRobot(tester);
        final clamp = size.height * FormMetrics.sheetHeightFactor;
        Future<void> open(CheckRule? initial) => robot.show(
          initial: initial,
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: size,
        );

        await open(cardio5);
        final edit = partsOf(tester, robot);
        final editHeight = robot.sheetRect.height;
        expect(
          editHeight,
          moreOrLessEquals(math.min(sumOf(edit), clamp), epsilon: 0.01),
        );
        expect(
          describe(edit, editHeight),
          built['$locale $scale ${size.width.toInt()}'],
        );

        // Against the rule a new sheet starts on, edited: the same values,
        // so the Categories row — sized by its own — is the same row.
        await open(const CheckRule());
        final same = partsOf(tester, robot);
        final sameHeight = robot.sheetRect.height;
        await open(null);
        final fresh = partsOf(tester, robot);
        expect(fresh.containsKey('remove'), isFalse);
        expect(
          robot.sheetRect.height,
          moreOrLessEquals(math.min(sumOf(fresh), clamp), epsilon: 0.01),
        );
        final removeGroup = RowMetrics.groupGap + same['remove']!;
        expect(
          sumOf(same) - sumOf(fresh),
          moreOrLessEquals(removeGroup, epsilon: 0.01),
        );
        if (sumOf(same) <= clamp) {
          expect(
            sameHeight - robot.sheetRect.height,
            moreOrLessEquals(removeGroup, epsilon: 0.01),
          );
        }
      });
    }

    for (final (locale, scale) in [('en', 1.0), ('de', 1.3), ('de', 2.0)]) {
      testWidgets('$locale at $scale: one height under the finger, in one '
          'open, with long names and a category gone', (tester) async {
        CalendarCategories.updateCache(longCatalogue);
        final robot = CheckRuleRobot(tester);
        const initial = CheckRule(
          categoryIds: {'strength', 'mobility', 'gone'},
          target: 5,
          number: minutes,
        );
        Future<void> open(CheckRule rule, {bool canRemove = true}) =>
            robot.show(
              initial: rule,
              canRemove: canRemove,
              input: input,
              locale: Locale(locale),
              textScale: scale,
              surface: phone,
            );
        final errors = await layoutErrorsDuring(() async {
          await open(initial);
          final height = robot.sheetRect.height;
          Future<void> expectHeight(String state, {bool? error}) async {
            await tester.pumpAndSettle();
            if (error != null) {
              expect(robot.readBackIsError, error, reason: state);
            }
            expect(robot.sheetRect.height, height, reason: state);
          }

          for (final measure in CheckMeasure.values) {
            await robot.pickMeasure(measure);
            await expectHeight(measure.name);
          }
          await robot.atMost();
          await expectHeight('at most');
          await robot.atLeast();
          await expectHeight('at least');
          await robot.pickMeasure(CheckMeasure.days);
          await robot.typeTarget('10');
          await expectHeight('days 10 refused', error: true);
          await robot.typeTarget('');
          await expectHeight('target emptied, asked for', error: false);
          await robot.pickMeasure(CheckMeasure.times);
          await robot.typeTarget('0');
          await expectHeight('at least 0', error: true);
          await robot.typeTarget('123456');
          await expectHeight('the widest target', error: false);
          await robot.typeContains('a filter far longer than its clip');
          await expectHeight('a long filter', error: false);
          await robot.typeContains('');
          await expectHeight('no filter', error: false);

          await open(initial, canRemove: false);
          await expectHeight('Remove disabled');

          // The problems that come only with the rule a sheet opens on move
          // nothing but the two rows whose own values they are — and the
          // read-back's reserve, whose templates read the number on show
          // (sheets §3.4); only Remove sits below it.
          final base = partsOf(tester, robot);
          double rest(Map<String, double> parts) =>
              sumOf(parts) -
              parts['categories']! -
              parts['number']! -
              parts['read-back']! -
              parts['remove']!;
          spend();
          for (final (state, rule) in [
            ('all gone', const CheckRule(categoryIds: {'gone'}, target: 5)),
            (
              'a number missing',
              const CheckRule(measure: CheckMeasure.number, target: 5),
            ),
            (
              'a pattern spent',
              const CheckRule(
                measure: CheckMeasure.number,
                target: 5,
                number: slow,
              ),
            ),
          ]) {
            await open(rule);
            expect(robot.readBackIsError, isTrue, reason: state);
            expect(
              rest(partsOf(tester, robot)),
              moreOrLessEquals(rest(base), epsilon: 0.01),
              reason: state,
            );
          }
        });
        expect(errors, isEmpty);
      });
    }

    testWidgets('a pick that wraps the Categories value grows that row and '
        'moves nothing above it', (tester) async {
      CalendarCategories.updateCache(longCatalogue);
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(categoryIds: {'strength'}, target: 5),
        input: input,
        surface: phone,
      );
      Rect inSheet(Finder finder) =>
          tester.getRect(finder).shift(-robot.sheetRect.topLeft);
      final categories = rowOf(
        robot,
        SemanticsIds.checkRuleCategories,
        FormPickerRow,
      );
      final header = inSheet(ofSheet(FormSheetHeader));
      final label = inSheet(ofSheet(FormSectionLabel).first);
      final before = inSheet(categories);
      await robot.pickCategories([
        'Mobilität und Dehnen',
        'Ausdauertraining draußen',
      ]);
      expect(robot.categories, contains('+1'));
      expect(inSheet(categories).top, before.top);
      expect(inSheet(categories).height, greaterThan(before.height));
      expect(inSheet(ofSheet(FormSheetHeader)), header);
      expect(inSheet(ofSheet(FormSectionLabel).first), label);
    });

    testWidgets('a long number label grows the Number row and moves nothing '
        'above it', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: withMinutes.copyWith(measure: CheckMeasure.number),
        input: input,
        locale: const Locale('de'),
        surface: phone,
      );
      Rect inSheet(Finder finder) =>
          tester.getRect(finder).shift(-robot.sheetRect.topLeft);
      final above = [
        ofSheet(FormSheetHeader),
        ofSheet(FormSectionLabel).first,
        rowOf(robot, SemanticsIds.checkRuleCategories, FormPickerRow),
        rowOf(robot, SemanticsIds.checkRuleContains, FormEntryRow),
        rowOf(robot, SemanticsIds.checkRuleMeasure, CheckSizedRow),
      ];
      final number = rowOf(robot, SemanticsIds.checkRuleNumber, FormPickerRow);
      final rects = [for (final finder in above) inSheet(finder)];
      final before = inSheet(number);
      await robot.tapNumber();
      final sheet = CheckNumberRobot(tester);
      await sheet.typeLabel('Körpergewicht nach dem Training');
      await sheet.settle();
      await sheet.done();
      expect(robot.numberRow.value, contains('Körpergewicht'));
      expect(inSheet(number).top, before.top);
      expect(inSheet(number).height, greaterThan(before.height));
      expect([for (final finder in above) inSheet(finder)], rects);
    });

    // The menu's answers decide beside or under "Count" together (BO). One
    // answer wraps at German 2.0 — "Abgehakte Aufgaben" — and the sizer
    // keeps its second line: every other answer is the stacked row one
    // value line shorter, centred in the slot.
    for (final (locale, scale, wrapping) in [
      ('en', 1.0, const <CheckMeasure>{}),
      ('en', 1.3, const <CheckMeasure>{}),
      ('de', 1.3, const <CheckMeasure>{}),
      ('de', 2.0, const {CheckMeasure.tasks}),
      ('ro', 2.0, const <CheckMeasure>{}),
    ]) {
      testWidgets('$locale at $scale: the Count row fills its slot under '
          'every measure that does not wrap', (tester) async {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: withMinutes,
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: phone,
        );
        final live = rowOf(robot, SemanticsIds.checkRuleMeasure, FormPickerRow);
        final slot = rowOf(robot, SemanticsIds.checkRuleMeasure, CheckSizedRow);
        final valueLine = TextScaler.linear(
          scale,
        ).scale(FormMetrics.labelLineHeight);
        final forms = <bool>{};
        for (final measure in CheckMeasure.values) {
          await robot.pickMeasure(measure);
          final pair = tester.widget<FormLabelValue>(
            find.descendant(of: live, matching: find.byType(FormLabelValue)),
          );
          Rect textRect(String text) => tester.getRect(
            find.descendant(of: live, matching: find.text(text)),
          );
          forms.add(textRect(pair.value!).top >= textRect(pair.label).bottom);
          final height = tester.getSize(live).height;
          final slotHeight = tester.getSize(slot).height;
          expect(
            height,
            wrapping.isEmpty || wrapping.contains(measure)
                ? slotHeight
                : slotHeight - valueLine,
            reason: measure.name,
          );
          if (locale == 'en' && scale == 1.0) {
            expect(height, FormMetrics.rowMinHeight, reason: measure.name);
          }
        }
        expect(forms, hasLength(1), reason: 'one form for every answer');
      });
    }

    testWidgets('the read-back is never cut: a sentence past the reserve '
        'grows the slot; at en 1.0 the slot keeps its three lines', (
      tester,
    ) async {
      CalendarCategories.updateCache(longCatalogue);
      final robot = CheckRuleRobot(tester);
      RenderParagraph sentence() => tester.renderObject<RenderParagraph>(
        find.descendant(
          of: robot.byId(SemanticsIds.checkRuleReadBack),
          matching: find.byType(RichText),
        ),
      );
      await robot.show(
        initial: const CheckRule(
          categoryIds: {'strength', 'mobility', 'endurance'},
          target: 5,
          contains: 'Beine und Rücken gedehnt',
        ),
        input: input,
        locale: const Locale('de'),
        textScale: 2.0,
        surface: phone,
      );
      expect(robot.readBack, endsWith('„Beine und Rücken gedehnt“'));
      expect(sentence().didExceedMaxLines, isFalse);
      expect(
        robot.readBackSlotRect.height,
        greaterThanOrEqualTo(
          sentence().size.height + FormMetrics.groupCaptionPadding.vertical,
        ),
      );

      CalendarCategories.updateCache(catalogue);
      await robot.show(initial: cardio5, input: input, surface: phone);
      expect(sentence().size.height, FormMetrics.captionLineHeight);
      expect(
        robot.readBackSlotRect.height,
        FormMetrics.groupCaptionPadding.vertical +
            CheckMetrics.readBackMaxLines * FormMetrics.captionLineHeight,
      );
    });
  });

  group('the row a problem names', () {
    final scheme = AppTheme.light().colorScheme;

    /// The colour [id]'s row draws its value in.
    Color? valueColor(WidgetTester tester, CheckRuleRobot robot, String id) {
      final row = find
          .ancestor(of: robot.byId(id), matching: find.byType(FormPickerRow))
          .first;
      final value = tester
          .widget<FormLabelValue>(
            find.descendant(of: row, matching: find.byType(FormLabelValue)),
          )
          .value!;
      return tester
          .widget<Text>(find.descendant(of: row, matching: find.text(value)))
          .style!
          .color;
    }

    void expectRed(
      WidgetTester tester,
      CheckRuleRobot robot, {
      required bool categories,
      required bool number,
      required String reason,
    }) {
      expect(
        valueColor(tester, robot, SemanticsIds.checkRuleCategories),
        categories ? scheme.error : scheme.onSurfaceVariant,
        reason: '$reason: Categories',
      );
      expect(
        valueColor(tester, robot, SemanticsIds.checkRuleNumber),
        number ? scheme.error : scheme.onSurfaceVariant,
        reason: '$reason: Number',
      );
    }

    testWidgets('every category gone: Categories, until one is picked', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(categoryIds: {'gone'}, target: 5),
        input: input,
      );
      expect(robot.readBack, 'Needs a category');
      expectRed(tester, robot, categories: true, number: false, reason: 'gone');
      await robot.pickCategories(['Cardio']);
      expect(robot.readBackIsError, isFalse);
      expectRed(tester, robot, categories: false, number: false, reason: 'ok');
    });

    testWidgets('no number set: Number, until one is set; never while '
        'another measure is chosen', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(measure: CheckMeasure.number, target: 5),
        input: input,
      );
      expect(robot.readBack, 'Choose the number to read');
      expectRed(tester, robot, categories: false, number: true, reason: 'none');
      await robot.pickMeasure(CheckMeasure.times);
      expect(robot.numberRow.enabled, isFalse);
      expectRed(tester, robot, categories: false, number: false, reason: 'off');
      await robot.pickMeasure(CheckMeasure.number);
      await CheckNumberRobot(tester).close();
      expectRed(tester, robot, categories: false, number: true, reason: 'back');
      await robot.tapNumber();
      final sheet = CheckNumberRobot(tester);
      await sheet.typeLabel('minutes');
      await sheet.settle();
      await sheet.done();
      expect(robot.readBackIsError, isFalse);
      expectRed(tester, robot, categories: false, number: false, reason: 'set');
    });

    testWidgets("the number's own problems: Number; the target's mark "
        'nothing', (tester) async {
      final robot = CheckRuleRobot(tester);
      spend();
      for (final (problem, number) in [
        (CheckRuleProblem.labelEmpty, const CheckNumber(key: '')),
        (
          CheckRuleProblem.patternEmpty,
          const CheckNumber(mode: CheckNumberMode.pattern, key: ''),
        ),
        (
          CheckRuleProblem.patternTooLong,
          CheckNumber(
            mode: CheckNumberMode.pattern,
            key: 'a' * (CheckMetrics.patternMaxLength + 1),
          ),
        ),
        (
          CheckRuleProblem.patternInvalid,
          const CheckNumber(mode: CheckNumberMode.pattern, key: '(x'),
        ),
        (
          CheckRuleProblem.patternTooSlow,
          const CheckNumber(mode: CheckNumberMode.pattern, key: 'a{101}'),
        ),
        (CheckRuleProblem.patternRanOut, slow),
      ]) {
        await robot.show(
          initial: CheckRule(
            categoryIds: const {'cardio'},
            measure: CheckMeasure.number,
            target: 5,
            number: number,
          ),
          input: input,
        );
        expect(robot.readBackIsError, isTrue, reason: problem.name);
        expectRed(
          tester,
          robot,
          categories: false,
          number: true,
          reason: problem.name,
        );
        // Under another measure the number is a draft: dimmed, never red.
        await robot.pickMeasure(CheckMeasure.times);
        expectRed(
          tester,
          robot,
          categories: false,
          number: false,
          reason: '${problem.name} off',
        );
      }

      await robot.show(
        initial: const CheckRule(
          categoryIds: {'cardio'},
          measure: CheckMeasure.number,
          target: 5,
          number: minutes,
        ),
        input: input,
      );
      await robot.typeTarget('');
      expect(robot.readBack, 'Enter a number');
      expectRed(tester, robot, categories: false, number: false, reason: '');
      await robot.typeTarget('0');
      expect(robot.readBackIsError, isTrue);
      expectRed(tester, robot, categories: false, number: false, reason: '0');
    });
  });

  group('the read-back', () {
    testWidgets('the sentence with the period, the filter quoted and '
        'clipped, in the caption role', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          categoryIds: {'cardio', 'running', 'swim'},
          target: 5,
        ),
        input: input,
      );
      expect(robot.readBack, 'Cardio, Running +1 · at least 5 times a week');
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isTrue);
      await robot.typeContains('legs and a very long tail of words');
      expect(
        robot.readBack,
        'Cardio, Running +1 · at least 5 times a week · containing '
        '“legs and a very long tai…”',
      );
    });

    testWidgets('each problem in error, Done held exactly while one shows', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      Future<void> expectProblem(String words) async {
        await tester.pumpAndSettle();
        expect(robot.readBack, words);
        expect(robot.readBackIsError, isTrue);
        expect(robot.canDone, isFalse);
      }

      // An emptied target is asked for, not refused (BS), and holds Done.
      await robot.typeTarget('');
      await tester.pumpAndSettle();
      expect(robot.readBack, 'Enter a number');
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isFalse);
      await robot.typeTarget('0');
      await expectProblem('At least 0 is always kept — set more');
      await robot.atMost();
      expect(robot.readBack, 'Cardio · at most 0 times a week');
      expect(robot.canDone, isTrue);
      await robot.atLeast();
      await robot.pickMeasure(CheckMeasure.days);
      await robot.typeTarget('8');
      await expectProblem('A week has only 7 days');
      await robot.typeTarget('7');
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isTrue);
    });

    testWidgets('the order: categories gone over an empty target', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(categoryIds: {'gone'}, target: 5),
        input: input,
      );
      expect(robot.readBack, 'Needs a category');
      await robot.typeTarget('');
      expect(robot.readBack, 'Needs a category');
      expect(robot.readBackIsError, isTrue, reason: 'refused, never asked');
      expect(robot.canDone, isFalse);
    });

    testWidgets('the order: a missing number over an empty target', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(measure: CheckMeasure.number, target: 5),
        input: input,
      );
      expect(robot.readBack, 'Choose the number to read');
      await robot.typeTarget('');
      expect(robot.readBack, 'Choose the number to read');
      expect(robot.readBackIsError, isTrue, reason: 'refused, never asked');
      expect(robot.canDone, isFalse);
    });

    testWidgets('the order: a pattern problem over at least 0', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 0,
          number: CheckNumber(mode: CheckNumberMode.pattern, key: '(a{500}'),
        ),
        input: input,
      );
      expect(robot.readBack, 'This pattern cannot be read');
      expect(robot.readBackIsError, isTrue);
      expect(robot.canDone, isFalse);
    });

    testWidgets('the 999999.99 hours typed are read back as Done stores '
        'them', (tester) async {
      // The field takes two decimals past the six digits; the most a target
      // can be has none (SC4).
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.pickMeasure(CheckMeasure.hours);
      await robot.typeTarget('999999.99');
      expect(robot.targetText, '999999.99');
      expect(robot.readBack, 'Cardio · at least 999,999 h a week');
      await robot.done();
      expect(outcome.saved!.target, CheckMetrics.targetMax);
    });
  });

  group('spoken (BT)', () {
    void expectSpoken(
      WidgetTester tester,
      CheckRuleRobot robot,
      String label, {
      required bool live,
      required String reason,
    }) {
      expect(robot.byId(SemanticsIds.checkRuleReadBack), findsOneWidget);
      final data = tester
          .getSemantics(robot.byId(SemanticsIds.checkRuleReadBack))
          .getSemanticsData();
      expect(data.label.replaceAll(' ', ' '), label, reason: reason);
      expect(data.flagsCollection.isLiveRegion, live, reason: reason);
    }

    String doneHint(WidgetTester tester, CheckRuleRobot robot) => tester
        .getSemantics(robot.byId(SemanticsIds.checkRuleDone))
        .getSemanticsData()
        .hint;

    testWidgets('never per keystroke; a problem is, and so is the first '
        'sentence after it', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 5 times a week',
        live: false,
        reason: 'opened healthy',
      );
      expect(doneHint(tester, robot), isEmpty);
      for (final digits in ['6', '60']) {
        await robot.typeTarget(digits);
        expectSpoken(
          tester,
          robot,
          'Cardio · at least $digits times a week',
          live: false,
          reason: digits,
        );
      }
      await robot.typeTarget('0');
      const zero = 'At least 0 is always kept — set more';
      expectSpoken(tester, robot, zero, live: true, reason: 'a problem');
      expect(doneHint(tester, robot), zero);
      await robot.typeTarget('8');
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 8 times a week',
        live: true,
        reason: 'it cleared',
      );
      expect(doneHint(tester, robot), isEmpty);
      await robot.typeTarget('9');
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 9 times a week',
        live: false,
        reason: 'one keystroke more',
      );
      handle.dispose();
    });

    testWidgets('a sheet that opens on a problem speaks it at once, and its '
        'Done says why', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(categoryIds: {'gone'}, target: 5),
        input: input,
      );
      expectSpoken(tester, robot, 'Needs a category', live: true, reason: '');
      expect(doneHint(tester, robot), 'Needs a category');
      handle.dispose();
    });

    testWidgets('the ask is never spoken; the sentence after a problem and an '
        'ask is, once', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      await robot.typeTarget('');
      expectSpoken(tester, robot, 'Enter a number', live: false, reason: 'ask');
      expect(doneHint(tester, robot), 'Enter a number');
      await robot.typeTarget('6');
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 6 times a week',
        live: false,
        reason: 'no problem was shown',
      );
      await robot.typeTarget('0');
      await robot.typeTarget('');
      expectSpoken(
        tester,
        robot,
        'Enter a number',
        live: false,
        reason: 'ask after a problem',
      );
      await robot.typeTarget('7');
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 7 times a week',
        live: true,
        reason: 'the problem is gone',
      );
      await robot.typeTarget('8');
      expectSpoken(
        tester,
        robot,
        'Cardio · at least 8 times a week',
        live: false,
        reason: 'once',
      );
      handle.dispose();
    });
  });

  group('an emptied target (BS)', () {
    testWidgets('asks while it has the focus: the caption ink, Done held', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      await robot.typeTarget('');
      expect(robot.readBack, 'Enter a number');
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isFalse);
    });

    // Decided (BS): the tap that lands on a held Done is a tap outside the
    // field; the value comes back and Done turns live under the finger,
    // but the press began on a held button and does nothing. A frame runs
    // between the finger's down and up, as on a phone.
    testWidgets('a tap on the held Done gives the value back and leaves the '
        'sheet open; a second tap returns the rule with it', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(initial: cardio5, input: input);
      await robot.typeTarget('');
      expect(robot.canDone, isFalse);

      final press = await tester.startGesture(
        tester.getCenter(robot.byId(SemanticsIds.checkRuleDone)),
      );
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();
      expect(robot.isOpen, isTrue);
      expect(outcome.returned, isFalse);
      expect(robot.targetText, '5');
      expect(robot.canDone, isTrue);

      await robot.done();
      expect(outcome.saved, cardio5);
    });

    testWidgets('takes back what was typed last when the focus leaves — for '
        'the filter, and for the Count menu before the measure keeps it', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      await robot.typeTarget('7');
      await robot.typeTarget('');
      await robot.tapContains();
      expect(robot.targetText, '7', reason: 'typed last, not the opening 5');
      expect(robot.readBack, 'Cardio · at least 7 times a week');
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isTrue);

      await robot.typeTarget('');
      await robot.pickMeasure(CheckMeasure.minutes);
      expect(robot.targetText, '30');
      await robot.pickMeasure(CheckMeasure.times);
      expect(robot.targetText, '7', reason: 'restored before it was kept');
    });

    testWidgets('− and + step from the last readable value and are held by '
        'it', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      await robot.typeTarget('');
      expect(robot.target.onDecrement, isNotNull);
      // A screen reader's activation moves no pointer, so the field keeps
      // the focus and stays empty until the step writes it.
      robot.target.onIncrement!();
      await tester.pump();
      expect(robot.targetText, '6');
      await robot.typeTarget('');
      robot.target.onDecrement!();
      await tester.pump();
      expect(robot.targetText, '5');
      // A tap is a tap outside the field: it takes its value back first.
      await robot.typeTarget('');
      await robot.more();
      expect(robot.targetText, '6');
      await robot.typeTarget('0');
      await robot.typeTarget('');
      expect(robot.target.onDecrement, isNull);
      expect(robot.target.onIncrement, isNotNull);
    });

    testWidgets('a held ".5" cut by a "times" use takes the last value cut', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          categoryIds: {'cardio'},
          measure: CheckMeasure.number,
          target: 5,
          number: minutes,
        ),
        input: input,
      );
      await robot.typeTarget('.5');
      expect(robot.targetText, '.5');
      await robot.tapNumber();
      final number = CheckNumberRobot(tester);
      await number.pickUse(CheckNumberUse.timesAtLeast);
      await number.done();
      expect(robot.targetText, '0');
      expect(robot.readBack, 'At least 0 is always kept — set more');
    });
  });

  group('a pattern spent for the session', () {
    testWidgets('names it and holds Done; a number sheet visit whose preview '
        'reads clean frees it', (tester) async {
      spend();
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 5,
          number: slow,
        ),
        input: input,
      );
      expect(robot.readBack, 'This pattern takes too long on your events');
      expect(robot.canDone, isFalse);
      // Typed first, so the target's rewrite on the way back changes
      // nothing and cannot be what draws the sheet again (SC3).
      await robot.typeTarget('5');
      await robot.tapNumber();
      final number = CheckNumberRobot(tester);
      await number.settle();
      await number.close();
      expect(
        robot.readBackIsError,
        isFalse,
        reason: 'judged again after a cancel too',
      );
      expect(robot.canDone, isTrue);
      await robot.done();
      expect(outcome.saved!.number, slow);
    });

    testWidgets('a rule whose every category is gone previews no text, so a '
        'visit to the number sheet frees nothing (BU)', (tester) async {
      spend();
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          categoryIds: {'gone'},
          measure: CheckMeasure.number,
          target: 5,
          number: slow,
        ),
        input: input,
      );
      await robot.typeTarget('5');
      await robot.tapNumber();
      final number = CheckNumberRobot(tester);
      await number.settle();
      expect(number.blank, isFalse, reason: 'the read has landed');
      expect(number.rows, isEmpty);
      await number.close();
      expect(CheckNumberReader.of(slow).problem, CheckPatternProblem.ranOut);
      expect(robot.canDone, isFalse);
    });
  });

  group('the target', () {
    testWidgets('seeds each measure on its first visit and keeps what was '
        'typed for each', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      expect(robot.targetText, '1');
      await robot.typeTarget('7');
      await robot.pickMeasure(CheckMeasure.minutes);
      expect(robot.targetText, '30');
      await robot.typeTarget('45');
      await robot.pickMeasure(CheckMeasure.hours);
      expect(robot.targetText, '1');
      await robot.pickMeasure(CheckMeasure.times);
      expect(robot.targetText, '7');
      await robot.pickMeasure(CheckMeasure.minutes);
      expect(robot.targetText, '45');
    });

    testWidgets('steps 1, 5 minutes, 0.5 hours', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      await robot.more();
      expect(robot.targetText, '2');
      await robot.pickMeasure(CheckMeasure.minutes);
      await robot.more();
      expect(robot.targetText, '35');
      await robot.less();
      await robot.less();
      expect(robot.targetText, '25');
      await robot.pickMeasure(CheckMeasure.hours);
      await robot.more();
      expect(robot.targetText, '1.5');
      await robot.less();
      await robot.less();
      await robot.less();
      expect(robot.targetText, '0');
    });

    testWidgets('− stops at 0 and + at the most a target can be', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      await robot.typeTarget('0');
      expect(robot.target.onDecrement, isNull);
      expect(robot.target.onIncrement, isNotNull);
      await robot.typeTarget('${CheckMetrics.targetMax}');
      expect(robot.target.onIncrement, isNull);
      expect(robot.target.onDecrement, isNotNull);
    });

    for (final period in TargetPeriod.values) {
      testWidgets('days stop at the $period\'s longest length', (tester) async {
        final most = checkPeriodMostDays(period);
        final robot = CheckRuleRobot(tester);
        await robot.show(period: period, input: input);
        await robot.pickMeasure(CheckMeasure.days);
        await robot.typeTarget('${most - 1}');
        expect(robot.target.onIncrement, isNotNull);
        await robot.more();
        expect(robot.targetText, '$most');
        expect(robot.target.onIncrement, isNull);
        expect(robot.canDone, isTrue);
        await robot.typeTarget('${most + 1}');
        expect(robot.readBackIsError, isTrue, reason: 'typed past it');
        expect(robot.canDone, isFalse);
      });
    }

    testWidgets('a whole measure refuses a decimal mark; hours and the text '
        'number take two decimals', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      expect(robot.target.decimals, 0);
      await robot.typeTarget('2.5');
      expect(robot.targetText, '25');
      await robot.pickMeasure(CheckMeasure.hours);
      expect(robot.target.decimals, CheckMetrics.targetDecimals);
      expect(robot.target.label, 'Hours');
    });

    testWidgets('a "times" use is whole and labelled as times; a held '
        'decimal is cut', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 2.5,
          number: minutes,
        ),
        input: input,
      );
      expect(robot.target.decimals, CheckMetrics.targetDecimals);
      expect(robot.target.label, 'Value');
      expect(robot.targetText, '2.5');
      await robot.tapNumber();
      final number = CheckNumberRobot(tester);
      await number.pickUse(CheckNumberUse.timesAtLeast);
      await number.done();
      expect(robot.target.decimals, 0);
      expect(robot.target.label, 'Times');
      expect(robot.targetText, '2');
      await robot.done();
      expect(outcome.saved!.target, 2);
    });

    testWidgets('a stored decimal under a whole measure shows cut', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: const CheckRule(target: 2.5), input: input);
      expect(robot.targetText, '2');
    });

    testWidgets('German writes and reads its own decimal mark', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(measure: CheckMeasure.hours, target: 1.5),
        input: input,
        locale: const Locale('de'),
      );
      expect(robot.targetText, '1,5');
      await robot.more();
      expect(robot.targetText, '2');
      await robot.more();
      await robot.less();
      await robot.typeTarget('2,25');
      await robot.done();
      expect(outcome.saved!.target, 2.25);
    });

    testWidgets('Romanian reads "2,5", writes it back with the comma and says '
        'it its own way', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(
          categoryIds: {'cardio'},
          measure: CheckMeasure.hours,
          target: 1,
        ),
        input: input,
        locale: const Locale('ro'),
      );
      await robot.typeTarget('2,5');
      expect(robot.readBack, contains('2,5'));
      expect(robot.readBack, isNot(contains('2.5')));
      await robot.more();
      await robot.less();
      expect(robot.targetText, '2,5');
      await robot.done();
      expect(outcome.saved!.target, 2.5);
    });

    testWidgets('a value off the step steps by the step from where it is, '
        'never to the step\'s grid', (tester) async {
      // Pinned as built (SC10): `sheets.md` §3.2 names the steps and says
      // nothing of a value between them.
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(measure: CheckMeasure.hours, target: 1),
        input: input,
      );
      await robot.typeTarget('2.25');
      await robot.more();
      expect(robot.targetText, '2.75');
      await robot.less();
      await robot.less();
      expect(robot.targetText, '1.75');
    });
  });

  group('the templates (SC8)', () {
    List<Widget> readBackCandidates(
      WidgetTester tester,
      CheckRuleRobot robot,
    ) => tester
        .widget<FormCaptionSlot>(
          find
              .ancestor(
                of: robot.byId(SemanticsIds.checkRuleReadBack),
                matching: find.byType(FormCaptionSlot),
              )
              .first,
        )
        .candidates;

    List<Widget> countCandidates(WidgetTester tester, CheckRuleRobot robot) =>
        tester
            .widget<CheckSizedRow>(
              find
                  .ancestor(
                    of: robot.byId(SemanticsIds.checkRuleMeasure),
                    matching: find.byType(CheckSizedRow),
                  )
                  .first,
            )
            .candidates;

    bool same(List<Widget> a, List<Widget> b) =>
        a.length == b.length &&
        [
          for (var i = 0; i < a.length; i++) identical(a[i], b[i]),
        ].every((each) => each);

    testWidgets('a keystroke builds none of them again', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      final readBack = readBackCandidates(tester, robot);
      final count = countCandidates(tester, robot);
      await robot.typeTarget('6');
      await robot.typeContains('legs');
      await robot.atMost();
      expect(same(readBackCandidates(tester, robot), readBack), isTrue);
      expect(same(countCandidates(tester, robot), count), isTrue);
    });

    testWidgets('a new number, a catalogue change and a locale change each '
        'build them again', (tester) async {
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder<Locale>(
          valueListenable: locale,
          builder: (context, value, _) => MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: value,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CalendarCheckRuleSheet.show(
                    context,
                    initial: const CheckRule(
                      categoryIds: {'cardio'},
                      measure: CheckMeasure.number,
                      target: 5,
                      number: minutes,
                    ),
                    period: TargetPeriod.week,
                    canRemove: true,
                    input: input,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final robot = CheckRuleRobot(tester);

      var before = readBackCandidates(tester, robot);
      await robot.tapNumber();
      final number = CheckNumberRobot(tester);
      await number.pickUse(CheckNumberUse.highest);
      await number.done();
      expect(same(readBackCandidates(tester, robot), before), isFalse);

      before = readBackCandidates(tester, robot);
      CalendarCategories.updateCache([...catalogue]);
      await robot.typeTarget('6');
      expect(
        same(readBackCandidates(tester, robot), before),
        isFalse,
        reason: 'a catalogue change',
      );

      before = readBackCandidates(tester, robot);
      final count = countCandidates(tester, robot);
      locale.value = const Locale('de');
      await tester.pumpAndSettle();
      expect(robot.measure, 'Zahl im Text');
      expect(same(readBackCandidates(tester, robot), before), isFalse);
      expect(same(countCandidates(tester, robot), count), isFalse);
    });
  });

  group('the rows', () {
    testWidgets('the Categories value: none, some, some gone, all gone', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      for (final (ids, value) in [
        (<String>{}, 'Every category'),
        ({'running', 'cardio'}, 'Cardio, Running'),
        ({'gone', 'cardio'}, 'Cardio · 1 deleted'),
        ({'gone', 'old'}, '2 deleted'),
      ]) {
        await robot.show(
          initial: CheckRule(categoryIds: ids, target: 5),
          input: input,
        );
        expect(robot.categories, value);
      }
    });

    testWidgets('the picker opens on the live ids; its answer replaces the '
        'set and drops the gone ones', (tester) async {
      final robot = CheckRuleRobot(tester);
      final outcome = await robot.show(
        initial: const CheckRule(categoryIds: {'gone', 'cardio'}, target: 5),
        input: input,
      );
      await robot.tapCategories();
      expect(
        find.bySemanticsIdentifier(SemanticsIds.checkRuleCategoriesPicker),
        findsOneWidget,
      );
      expect(find.text('None ticked counts every category'), findsOneWidget);
      await tester.tap(find.text('Swim'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.categoryPickDone),
      );
      await tester.pumpAndSettle();
      expect(robot.categories, 'Cardio, Swim');
      await robot.done();
      expect(outcome.saved!.categoryIds, {'cardio', 'swim'});
    });

    testWidgets('a cancelled picker still draws the catalogue it changed '
        'under it', (tester) async {
      // A rename and a delete while the picker is up — a sync (SC2).
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(categoryIds: {'cardio', 'swim'}, target: 5),
        input: input,
      );
      expect(robot.categories, 'Cardio, Swim');
      await robot.tapCategories();
      CalendarCategories.updateCache([
        category('cardio', 'Endurance', 0),
        catalogue[1],
      ]);
      await robot.systemBack();
      expect(robot.categories, 'Endurance · 1 deleted');
      expect(robot.readBack, startsWith('Endurance'));
    });

    testWidgets('the number sheet is handed the stored ids, the gone ones '
        'kept, and the filter trimmed', (tester) async {
      // An empty set would mean every category: the gone ones are never
      // dropped on the way (SC7).
      final robot = CheckRuleRobot(tester);
      for (final ids in [
        {'gone', 'cardio'},
        {'gone'},
        <String>{},
      ]) {
        await robot.show(
          initial: CheckRule(
            categoryIds: ids,
            measure: CheckMeasure.number,
            target: 5,
            number: minutes,
            contains: ' legs  ',
          ),
          input: input,
        );
        await robot.tapNumber();
        final sheet = tester.widget<CalendarCheckNumberSheet>(
          find.byType(CalendarCheckNumberSheet),
        );
        expect(sheet.categoryIds, ids);
        expect(sheet.contains, 'legs');
        await CheckNumberRobot(tester).close();
      }
    });

    testWidgets('the Count menu: seven items by id, the short value against '
        'the longer item', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      expect(robot.measure, 'Times');
      await robot.openMeasureMenu();
      for (final measure in CheckMeasure.values) {
        expect(
          find.bySemanticsIdentifier(
            SemanticsIds.checkRuleMeasureItem(measure.name),
          ),
          findsOneWidget,
        );
      }
      expect(find.text('Missed sessions'), findsOneWidget);
      expect(find.text('A number in the text'), findsOneWidget);
      await tester.tap(find.text('Missed sessions'));
      await tester.pumpAndSettle();
      expect(robot.measure, 'Missed');
      await robot.pickMeasure(CheckMeasure.number);
      await CheckNumberRobot(tester).close();
      expect(robot.measure, 'Text number');
    });

    testWidgets('the text number opens the number sheet only while none is '
        'set; its cancel keeps the measure', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input);
      await robot.pickMeasure(CheckMeasure.number);
      expect(robot.numberSheetOpen, isTrue);
      await CheckNumberRobot(tester).close();
      expect(robot.numberSheetOpen, isFalse);
      expect(robot.measure, 'Text number');
      expect(robot.numberRow.value, 'Not set');
      expect(robot.numberRow.enabled, isTrue);

      await robot.show(
        initial: const CheckRule(number: minutes, target: 5),
        input: input,
      );
      await robot.pickMeasure(CheckMeasure.number);
      expect(robot.numberSheetOpen, isFalse);
      expect(robot.numberRow.value, 'minutes, total');
    });

    testWidgets('the Number row is disabled, its value kept, unless the text '
        'number is counted', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 5,
          number: CheckNumber(
            key: 'minutes',
            use: CheckNumberUse.timesAtLeast,
            threshold: 30,
          ),
        ),
        input: input,
      );
      expect(robot.numberRow.enabled, isTrue);
      expect(robot.numberRow.value, 'minutes at least 30');
      await robot.pickMeasure(CheckMeasure.tasks);
      expect(robot.numberRow.enabled, isFalse);
      expect(robot.numberRow.value, 'minutes at least 30');
      await tester.tap(robot.byId(SemanticsIds.checkRuleNumber));
      await tester.pumpAndSettle();
      expect(robot.numberSheetOpen, isFalse);
    });

    testWidgets('the chips: one selected, one tap', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      expect(robot.chip(SemanticsIds.checkRuleAtLeast).selected, isTrue);
      expect(robot.chip(SemanticsIds.checkRuleAtMost).selected, isFalse);
      await robot.atMost();
      expect(robot.chip(SemanticsIds.checkRuleAtLeast).selected, isFalse);
      expect(robot.chip(SemanticsIds.checkRuleAtMost).selected, isTrue);
    });
  });

  group('the keyboard', () {
    ScrollPosition scrollOf(WidgetTester tester) => tester
        .widget<SingleChildScrollView>(
          find.descendant(
            of: find.byType(CalendarCheckRuleSheet),
            matching: find.byType(SingleChildScrollView),
          ),
        )
        .controller!
        .position;
    Rect containsRow(WidgetTester tester) => tester.getRect(
      find.ancestor(
        of: find.descendant(
          of: find.byType(CalendarCheckRuleSheet),
          matching: find.bySemanticsIdentifier(SemanticsIds.checkRuleContains),
        ),
        matching: find.byType(FormEntryRow),
      ),
    );
    // The target's own field, the box its focus node reveals and keeps.
    Finder targetField(CheckRuleRobot robot) => find.descendant(
      of: robot.byId(SemanticsIds.checkRuleTarget),
      matching: find.byType(EditableText),
    );
    // A tap where the filter is on show, with no scroll to bring it there.
    Future<void> focusContains(WidgetTester tester) async {
      await tester.tap(
        find.descendant(
          of: find.bySemanticsIdentifier(SemanticsIds.checkRuleContains),
          matching: find.byType(EditableText),
        ),
      );
      await tester.pumpAndSettle();
    }

    // The offsets are measured: up with the keyboard, then where the
    // keyboard's going down leaves the sheet, then up again on the same
    // field — the reveal lands where it did the first time.
    for (final (scale, up, down) in [
      (1.0, 72.4, 0.0),
      (1.3, 101.4, 0.0),
      (2.0, 322.4, 116.4),
    ]) {
      testWidgets('at $scale on 360 × 780 the target and the read-back stay '
          'above a 300 dp keyboard, which lands at the same offset each '
          'time it rises', (tester) async {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: cardio5,
          input: input,
          textScale: scale,
          surface: const Size(360, 780),
        );
        await robot.focusTarget();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        const top = 780.0 - 300;
        expect(
          robot.rectOf(SemanticsIds.checkRuleTarget).bottom,
          lessThanOrEqualTo(top),
        );
        expect(robot.readBackSlotRect.bottom, lessThanOrEqualTo(top));
        expect(robot.readBackSlotRect.top, greaterThan(0));
        expect(scrollOf(tester).pixels, moreOrLessEquals(up, epsilon: 0.01));

        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(scrollOf(tester).pixels, moreOrLessEquals(down, epsilon: 0.01));

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(scrollOf(tester).pixels, moreOrLessEquals(up, epsilon: 0.01));
      });
    }

    // BY: the filter's own row, which the framework's caret reveal would
    // leave under the keyboard (the clearance is padding in the viewport).
    // Measured: a 300 dp keyboard leaves it clear at every scale (its row
    // ends at 257.4, 267.4 and 337.4), so nothing scrolls; a 480 dp one
    // reaches it at 2.0.
    // The last two are measured offsets: where the keyboard's going down
    // leaves the sheet, and where it lands when it rises again on the same
    // field.
    for (final (scale, keyboard, down, again) in [
      (1.0, 300.0, 0.0, 0.0),
      (1.3, 300.0, 0.0, 0.0),
      (2.0, 300.0, 0.0, 0.0),
      (2.0, 480.0, 37.4, 37.4),
    ]) {
      final under = keyboard > 300;
      testWidgets('at $scale on 360 × 780 the filter row is '
          '${under ? 'revealed above' : 'left clear of'} a '
          '${keyboard.toInt()} dp keyboard that rises while it has the '
          'focus, and lands where it did when it rises again', (tester) async {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: cardio5,
          input: input,
          textScale: scale,
          surface: const Size(360, 780),
        );
        await focusContains(tester);
        final before = scrollOf(tester).pixels;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final row = containsRow(tester);
        expect(scrollOf(tester).pixels, under ? greaterThan(before) : before);
        if (under) {
          expect(row.bottom, moreOrLessEquals(780.0 - keyboard, epsilon: 0.5));
        }
        expect(row.bottom, lessThanOrEqualTo(780.0 - keyboard + 0.01));
        expect(
          row.top,
          greaterThanOrEqualTo(
            robot.rectOf(SemanticsIds.checkRuleClose).bottom,
          ),
        );

        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(scrollOf(tester).pixels, moreOrLessEquals(down, epsilon: 0.01));
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(scrollOf(tester).pixels, moreOrLessEquals(again, epsilon: 0.01));
      });
    }

    // The target reveals the read-back under it, but never so far that its
    // own field leaves the viewport at the top. Measured: at de 2.0 on
    // 360 × 640 and at de 1.3 in landscape the two do not both fit above
    // the keyboard, the field's top meets the viewport's (180.2, 98.8) and
    // the read-back is cut short by 0.2 and 9.8 dp; at 1.0 in landscape
    // both fit (field 102–122 under a viewport from 98.8, the read-back
    // ending on the keyboard's top at 180).
    for (final (locale, scale, surface, keyboard, offset) in [
      (const Locale('de'), 2.0, const Size(360, 640), 300.0, 640.0),
      (const Locale('de'), 1.3, const Size(780, 360), 180.0, 335.0),
      (const Locale('en'), 1.0, const Size(780, 360), 180.0, 320.8),
    ]) {
      testWidgets('${locale.languageCode} at $scale on '
          '${surface.width.toInt()} × ${surface.height.toInt()} a '
          '${keyboard.toInt()} dp keyboard keeps the target\'s field whole '
          'and reveals the read-back as far as that allows', (tester) async {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: cardio5,
          input: input,
          locale: locale,
          textScale: scale,
          surface: surface,
        );
        await robot.focusTarget();
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        final viewport = tester.getRect(
          find.descendant(
            of: find.byType(CalendarCheckRuleSheet),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        final field = tester.getRect(targetField(robot));
        final keyboardTop = surface.height - keyboard;
        expect(field.top, greaterThanOrEqualTo(viewport.top - 0.01));
        expect(field.bottom, lessThanOrEqualTo(keyboardTop));
        expect(
          scrollOf(tester).pixels,
          moreOrLessEquals(offset, epsilon: 0.01),
        );
      });
    }

    testWidgets('at 412 × 915 a 336 dp keyboard needs no scroll', (
      tester,
    ) async {
      for (final filter in [false, true]) {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: cardio5,
          input: input,
          surface: const Size(412, 915),
        );
        if (filter) {
          await focusContains(tester);
        } else {
          await robot.focusTarget();
        }
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        expect(
          (filter ? containsRow(tester) : robot.readBackSlotRect).bottom,
          lessThanOrEqualTo(915.0 - 336),
        );
        expect(scrollOf(tester).pixels, 0, reason: 'filter: $filter');
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      }
    });

    for (final filter in [false, true]) {
      testWidgets('a sheet gone before the reveal\'s frame throws nothing, '
          '${filter ? 'the filter' : 'the target'} focused', (tester) async {
        final robot = CheckRuleRobot(tester);
        await robot.show(
          initial: cardio5,
          input: input,
          surface: const Size(360, 780),
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        // The focus's listener asks for the reveal after the next frame; the
        // sheet is gone in that very frame.
        await tester.tap(
          find.descendant(
            of: robot.byId(
              filter
                  ? SemanticsIds.checkRuleContains
                  : SemanticsIds.checkRuleTarget,
            ),
            matching: find.byType(EditableText),
          ),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('semantics', () {
    testWidgets('every id once, the sizers\' twins excluded', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: const CheckRule(
          measure: CheckMeasure.number,
          target: 5,
          number: minutes,
        ),
        input: input,
      );
      for (final id in [
        SemanticsIds.checkRuleClose,
        SemanticsIds.checkRuleDone,
        SemanticsIds.checkRuleCategories,
        SemanticsIds.checkRuleContains,
        SemanticsIds.checkRuleMeasure,
        SemanticsIds.checkRuleNumber,
        SemanticsIds.checkRuleAtLeast,
        SemanticsIds.checkRuleAtMost,
        SemanticsIds.checkRuleTarget,
        SemanticsIds.checkRuleLess,
        SemanticsIds.checkRuleMore,
        SemanticsIds.checkRuleReadBack,
        SemanticsIds.checkRuleRemove,
      ]) {
        expect(
          find.semantics.byPredicate(
            (node) =>
                !node.isMergedIntoParent &&
                node.getSemanticsData().identifier == id,
          ),
          findsOne,
          reason: '$id, one node',
        );
      }
      // The stepper is three nodes: −, the field named by its unit, +.
      expect(
        tester.getSemantics(robot.byId(SemanticsIds.checkRuleTarget)),
        isSemantics(label: 'Value', isTextField: true),
      );
      handle.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets('the guidelines, ${dark ? 'dark' : 'light'}', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = CheckRuleRobot(tester);
        // Every control live: a disabled Done or Number row is 38 % by
        // design, which the contrast guideline would flag.
        await robot.show(
          initial: const CheckRule(
            categoryIds: {'cardio'},
            measure: CheckMeasure.number,
            target: 150,
            number: minutes,
          ),
          input: input,
          surface: const Size(360, 780),
          dark: dark,
        );
        expect(robot.canDone, isTrue);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });

  group('languages', () {
    testWidgets('en, de and ro titles and rows', (tester) async {
      final robot = CheckRuleRobot(tester);
      for (final (locale, title, counted, every) in [
        ('en', 'Edit rule', 'WHAT IS COUNTED', 'Every category'),
        ('de', 'Regel bearbeiten', 'WAS GEZÄHLT WIRD', 'Jede Kategorie'),
        ('ro', 'Editează regula', 'CE SE NUMĂRĂ', 'Orice categorie'),
      ]) {
        await robot.show(
          initial: const CheckRule(target: 5),
          input: input,
          locale: Locale(locale),
        );
        expect(find.text(title), findsOneWidget, reason: locale);
        expect(find.text(counted), findsOneWidget, reason: locale);
        expect(robot.categories, every, reason: locale);
      }
    });

    testWidgets('de at 2.0 on 360 × 780: nothing overflows, no label is '
        'cut', (tester) async {
      final robot = CheckRuleRobot(tester);
      final errors = await layoutErrorsDuring(() async {
        await robot.show(
          initial: cardio5,
          input: input,
          locale: const Locale('de'),
          textScale: 2.0,
          surface: const Size(360, 780),
        );
      });
      expect(errors, isEmpty);
      for (final text in [
        'Regel bearbeiten',
        'Mindestens',
        'Höchstens',
        'Wie oft',
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(text).first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      }
      // The chips stack: Höchstens sits under Mindestens.
      expect(
        tester.getRect(robot.byId(SemanticsIds.checkRuleAtMost)).top,
        greaterThanOrEqualTo(
          tester.getRect(robot.byId(SemanticsIds.checkRuleAtLeast)).bottom,
        ),
      );
    });
  });
}
