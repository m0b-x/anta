import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_rule_problem.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';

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

  group('one height in every state', () {
    for (final (locale, scale, size) in [
      ('en', 1.0, const Size(360, 780)),
      ('en', 1.3, const Size(360, 780)),
      ('de', 1.0, const Size(360, 780)),
      ('en', 1.0, const Size(412, 915)),
    ]) {
      testWidgets('$locale at $scale on ${size.width} × ${size.height}', (
        tester,
      ) async {
        final robot = CheckRuleRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          Future<void> open(CheckRule initial) => robot.show(
            initial: initial,
            input: input,
            locale: Locale(locale),
            textScale: scale,
            surface: size,
          );

          // Two states come only with the rule a sheet opens on: a pattern
          // spent for the session, every category gone.
          spend();
          await open(
            const CheckRule(
              categoryIds: {'cardio'},
              measure: CheckMeasure.number,
              target: 5,
              number: slow,
            ),
          );
          expect(robot.readBackIsError, isTrue);
          final height = robot.sheetRect.height;
          await open(const CheckRule(categoryIds: {'gone', 'old'}, target: 5));
          expect(robot.readBackIsError, isTrue);
          expect(robot.sheetRect.height, height, reason: 'all gone');

          await open(cardio5);
          expect(robot.sheetRect.height, height, reason: 'times');
          Future<void> expectHeight(String state, {bool error = true}) async {
            await tester.pumpAndSettle();
            expect(robot.readBackIsError, error, reason: state);
            expect(robot.sheetRect.height, height, reason: state);
          }

          await robot.pickMeasure(CheckMeasure.hours);
          await robot.typeTarget('2.5');
          await expectHeight('hours 2.5', error: false);
          await robot.pickMeasure(CheckMeasure.number);
          await CheckNumberRobot(tester).close();
          await expectHeight('a number missing');
          await robot.tapNumber();
          final number = CheckNumberRobot(tester);
          await number.typeLabel('minutes');
          await number.settle();
          await number.done();
          await expectHeight('a text number', error: false);
          await robot.pickMeasure(CheckMeasure.days);
          await robot.typeTarget('10');
          await expectHeight('days 10 refused');
          await robot.typeTarget('0');
          await expectHeight('at least 0');
        });
        expect(errors, isEmpty);
      });
    }

    testWidgets('a new rule is the Remove group shorter', (tester) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(input: input, surface: const Size(360, 780));
      final fresh = robot.sheetRect.height;
      await robot.show(
        initial: cardio5,
        input: input,
        surface: const Size(360, 780),
      );
      expect(robot.sheetRect.height, greaterThan(fresh));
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
        '"legs and a very long tai…"',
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

      await robot.typeTarget('');
      await expectProblem('Enter a number');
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

    testWidgets('a live region, one node', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckRuleRobot(tester);
      await robot.show(initial: cardio5, input: input);
      expect(
        tester.getSemantics(robot.byId(SemanticsIds.checkRuleReadBack)),
        isSemantics(isLiveRegion: true),
      );
      expect(
        tester
            .getSemantics(robot.byId(SemanticsIds.checkRuleReadBack))
            .label
            .replaceAll(' ', ' '),
        'Cardio · at least 5 times a week',
      );
      handle.dispose();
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
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('at $scale on 360 × 780 the target and the read-back stay '
          'above a 300 dp keyboard', (tester) async {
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
      });
    }

    testWidgets('at 412 × 915 a 336 dp keyboard needs no scroll', (
      tester,
    ) async {
      final robot = CheckRuleRobot(tester);
      await robot.show(
        initial: cardio5,
        input: input,
        surface: const Size(412, 915),
      );
      await robot.focusTarget();
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(robot.readBackSlotRect.bottom, lessThanOrEqualTo(915.0 - 336));
      final scroll = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: find.byType(CalendarCheckRuleSheet),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scroll.controller!.offset, 0);
    });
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
