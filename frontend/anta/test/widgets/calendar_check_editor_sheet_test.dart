import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_editor_robot.dart';
import 'support/calendar_check_rule_robot.dart';
import 'support/layout_errors.dart';

/// The check editor (`sheets.md` §2, record §4.10): what Save and Delete hand
/// back, the leave guard, the cap, the rules and their problems, the period
/// and where a check counts from, one height under every answer, semantics
/// and the three languages.
void main() {
  // Real glyphs: the heights are the spec's measurements, which the test
  // font's square glyphs would not reproduce.
  setUpAll(loadGoldenFonts);

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 4);
  final input = CheckReportInput(
    events: const [],
    today: today,
    weekStart: CalendarWeekStart.monday,
  );
  final en = lookupAppLocalizations(const Locale('en'));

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

  const cardio5 = CheckRule(categoryIds: {'cardio'}, target: 5);
  const running10Days = CheckRule(
    categoryIds: {'running'},
    measure: CheckMeasure.days,
    target: 10,
  );
  const running3Days = CheckRule(
    categoryIds: {'running'},
    measure: CheckMeasure.days,
    target: 3,
  );
  final stored = CalendarCheck(
    id: 'c1',
    name: 'Gym',
    period: TargetPeriod.month,
    match: CheckMatch.any,
    rules: const [cardio5, running3Days],
    start: CheckStart.date,
    startDay: day(2026, 3, 3),
    excused: {day(2026, 11, 2)},
    result: const CheckNotice(on: true, offset: 1, minute: 1200),
    reminder: const CheckNotice(on: true, offset: 20, minute: 1080),
    enabled: false,
    sortOrder: 7,
    createdAt: day(2026, 1, 5),
  );
  CalendarCheck withRules(List<CheckRule> rules) =>
      stored.copyWith(rules: rules);

  setUp(() {
    CheckNumberReader.resetForTesting();
    CalendarCategories.updateCache(catalogue);
  });
  tearDown(() {
    CalendarCategories.updateCache(const []);
    CalendarChecks.resetCache();
    CheckNumberReader.resetForTesting();
  });

  /// Everything an edit keeps that the form does not edit.
  void expectKept(CalendarCheck saved) {
    expect(saved.id, stored.id);
    expect(saved.result, stored.result);
    expect(saved.excused, stored.excused);
    expect(saved.enabled, stored.enabled);
    expect(saved.sortOrder, stored.sortOrder);
    expect(saved.createdAt, stored.createdAt);
  }

  group('a new check', () {
    testWidgets('opens with no rule: "0 of 4", the hint "Name", Save held, '
        'Kept when disabled, every week from the first event', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(input: input);
      expect(find.text('New check'), findsOneWidget);
      expect(robot.ruleCount, 0);
      expect(robot.rulesCount, '0 of 4');
      expect(robot.nameHint, 'Name');
      expect(robot.nameFocused, isFalse, reason: 'never autofocused (B)');
      expect(robot.canSave, isFalse);
      expect(robot.enabled(SemanticsIds.checkEditorMatch), isFalse);
      expect(robot.valueOf(SemanticsIds.checkEditorMatch), 'All rules');
      expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Week');
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'The first event');
      expect(robot.hasDelete, isFalse);
      expect(robot.carrier(SemanticsIds.checkEditorResult), findsNothing);
      expect(robot.carrier(SemanticsIds.checkEditorReminder), findsNothing);
    });

    testWidgets('a rule added through the rule sheet enables Save, which '
        'returns exactly the draft on screen', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.tapAddRule();
      expect(robot.ruleSheetOpen, isTrue);
      final rule = CheckRuleRobot(tester);
      await rule.pickCategories(['Cardio']);
      await rule.done();
      expect(robot.canSave, isTrue);
      expect(robot.rulesCount, '1 of 4');
      expect(robot.rule(0).label, 'Cardio');
      await robot.typeName('  Cardio week  ');
      await robot.save();
      expect(outcome.returned, isTrue);
      expect(
        outcome.saved,
        CalendarCheck(
          id: '',
          name: 'Cardio week',
          rules: const [
            CheckRule(categoryIds: {'cardio'}),
          ],
          createdAt: today,
        ),
      );
    });

    testWidgets('Save judges the rules again at the press: a category deleted '
        'since the last build holds it', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.tapAddRule();
      final rule = CheckRuleRobot(tester);
      await rule.pickCategories(['Cardio']);
      await rule.done();
      expect(robot.canSave, isTrue);
      // Gone from the catalogue with no rebuild of the sheet.
      CalendarCategories.updateCache(catalogue.sublist(1));
      await tester.tap(robot.byId(SemanticsIds.checkEditorSave));
      await tester.pumpAndSettle();
      expect(outcome.returned, isFalse);
      expect(robot.isOpen, isTrue);
    });
  });

  group('an edit', () {
    testWidgets('shows every field as stored', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      expect(find.text('Edit check'), findsOneWidget);
      expect(robot.name, 'Gym');
      expect(robot.nameFocused, isFalse, reason: 'never autofocused (B)');
      expect(robot.ruleCount, 2);
      expect(robot.rulesCount, '2 of 4');
      expect(robot.rule(0).label, 'Cardio');
      expect(
        CheckEditorRobot.plain(robot.rule(0).caption!),
        'at least 5 times',
      );
      expect(robot.rule(1).label, 'Running');
      expect(CheckEditorRobot.plain(robot.rule(1).caption!), 'at least 3 days');
      expect(robot.valueOf(SemanticsIds.checkEditorMatch), 'Any rule');
      expect(robot.enabled(SemanticsIds.checkEditorMatch), isTrue);
      expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Month');
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Mar 3, 2026');
      expect(robot.hasDelete, isTrue);
      expect(robot.canSave, isTrue, reason: 'an unchanged save is allowed');
    });

    testWidgets('Save with nothing changed returns null', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.save();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    final changes =
        <
          String,
          (
            Future<void> Function(WidgetTester tester, CheckEditorRobot robot),
            CalendarCheck,
          )
        >{
          'the name': (
            (tester, robot) => robot.typeName(' Gym days '),
            stored.copyWith(name: 'Gym days'),
          ),
          'a rule replaced': (
            (tester, robot) async {
              await robot.tapRule(0);
              final rule = CheckRuleRobot(tester);
              await rule.atMost();
              await rule.done();
            },
            withRules([
              cardio5.copyWith(comparison: CheckComparison.atMost),
              running3Days,
            ]),
          ),
          'a rule removed': (
            (tester, robot) async {
              await robot.tapRule(1);
              await CheckRuleRobot(tester).remove();
            },
            withRules([cardio5]),
          ),
          'a rule added': (
            (tester, robot) async {
              await robot.tapAddRule();
              await CheckRuleRobot(tester).done();
            },
            withRules([cardio5, running3Days, const CheckRule()]),
          ),
          'the match': (
            (tester, robot) => robot.pickMatch(CheckMatch.all),
            stored.copyWith(match: CheckMatch.all),
          ),
          'the period': (
            (tester, robot) => robot.pickPeriod(TargetPeriod.year),
            stored.copyWith(period: TargetPeriod.year),
          ),
          'the start': (
            (tester, robot) => robot.pickStart(CheckStart.created),
            stored.copyWith(start: CheckStart.created, clearStartDay: true),
          ),
          'the start day': (
            (tester, robot) async {
              await robot.pickStart(CheckStart.date);
              await robot.pickDay(day(2026, 3, 10));
            },
            stored.copyWith(startDay: day(2026, 3, 10)),
          ),
        };
    for (final MapEntry(key: change, value: (act, expected))
        in changes.entries) {
      testWidgets('$change alone is saved, and nothing else', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(initial: stored, input: input);
        await act(tester, robot);
        await robot.save();
        expect(outcome.returned, isTrue);
        final saved = outcome.saved!;
        expect(saved, expected);
        expect(saved.reminder, stored.reminder);
        expectKept(saved);
      });
    }
  });

  group('leaving', () {
    final ways = <String, Future<void> Function(CheckEditorRobot robot)>{
      '✕': (robot) => robot.close(),
      'system back': (robot) => robot.systemBack(),
      'the barrier': (robot) => robot.tapBarrier(),
      'a drag': (robot) => robot.flingDown(),
    };
    for (final MapEntry(key: way, value: leave) in ways.entries) {
      testWidgets('$way on a clean form returns null without asking', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        for (final initial in [null, stored]) {
          final outcome = await robot.show(initial: initial, input: input);
          await leave(robot);
          expect(robot.isAskingToDiscard, isFalse);
          expect(outcome.returned, isTrue, reason: '$initial');
          expect(outcome.result, isNull);
        }
      });

      testWidgets('$way on a dirty form asks: Keep editing stays with the '
          'draft, Discard returns null', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(initial: stored, input: input);
        await robot.pickPeriod(TargetPeriod.week);
        await robot.typeName('Gym days');
        await leave(robot);
        expect(robot.isAskingToDiscard, isTrue);
        await robot.keepEditing();
        expect(robot.isOpen, isTrue);
        expect(outcome.returned, isFalse);
        expect(robot.name, 'Gym days');
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Week');
        await leave(robot);
        expect(robot.isAskingToDiscard, isTrue);
        await robot.discard();
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }
  });

  group('the cap', () {
    List<CalendarCheck> full() => List.unmodifiable([
      for (var i = 0; i < CheckMetrics.maxChecks; i++)
        CalendarCheck(id: 'k$i', rules: const [cardio5], createdAt: today),
    ]);

    testWidgets('a new check at 50 says so and keeps the form', (tester) async {
      CalendarChecks.updateCache(full());
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.typeName('Swim');
      await robot.save();
      expect(
        find.text(en.calendarCheckAddFull(CheckMetrics.maxChecks)),
        findsOneWidget,
      );
      expect(outcome.returned, isFalse);
      expect(robot.isOpen, isTrue);
      expect(robot.ruleCount, 1);
      expect(robot.name, 'Swim');
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
    });

    testWidgets('an edit at 50 saves', (tester) async {
      CalendarChecks.updateCache(full());
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.typeName('Gym days');
      await robot.save();
      expect(outcome.saved, stored.copyWith(name: 'Gym days'));
    });
  });

  group('rules', () {
    testWidgets('four rules disable Add, announced disabled', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([cardio5, running3Days, cardio5, running3Days]),
        input: input,
      );
      expect(robot.rulesCount, '4 of 4');
      expect(robot.addRule.onTap, isNull);
      expect(
        tester.getSemantics(robot.byId(SemanticsIds.checkEditorAddRule)),
        isSemantics(hasEnabledState: true, isEnabled: false, isButton: true),
      );
      await robot.tapAddRule();
      expect(robot.ruleSheetOpen, isFalse);
      handle.dispose();
    });

    testWidgets('the rule sheet is handed the rule, the period, whether it may '
        'go and the same calendar', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      await robot.tapRule(1);
      expect(robot.ruleSheet.initial, running3Days);
      expect(robot.ruleSheet.period, TargetPeriod.month);
      expect(robot.ruleSheet.canRemove, isTrue);
      expect(robot.ruleSheet.input, same(input));
      await CheckRuleRobot(tester).close();

      await robot.tapAddRule();
      expect(robot.ruleSheet.initial, isNull);
      expect(robot.ruleSheet.canRemove, isFalse);
      expect(robot.ruleSheet.input, same(input));
      await CheckRuleRobot(tester).close();
      expect(robot.ruleCount, 2, reason: 'a cancel keeps');

      await robot.show(initial: withRules([cardio5]), input: input);
      await robot.tapRule(0);
      expect(robot.ruleSheet.canRemove, isFalse, reason: 'the only rule');
      await CheckRuleRobot(tester).close();
    });

    testWidgets('the count follows the rules', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      await robot.tapRule(0);
      await CheckRuleRobot(tester).remove();
      expect(robot.rulesCount, '1 of 4');
      expect(robot.rule(0).label, 'Running');
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      expect(robot.rulesCount, '3 of 4');
    });
  });

  group('a rule with a problem', () {
    final scheme = AppTheme.light().colorScheme;
    final labels = CheckLabels(en, categories: catalogue);

    Future<void> expectHeld(
      CheckEditorRobot robot, {
      required String caption,
      required IconData glyph,
    }) async {
      expect(robot.canSave, isFalse);
      expect(CheckEditorRobot.plain(robot.rule(0).caption!), caption);
      expect(robot.ruleGlyph(0)?.icon, glyph);
      expect(robot.ruleGlyph(0)?.color, scheme.error);
    }

    void expectWhole(CheckEditorRobot robot) {
      expect(robot.canSave, isTrue);
      expect(robot.ruleGlyph(0), isNull);
    }

    testWidgets('every category gone: "Needs a category", the measure kept '
        'as the caption; fixed through the rule sheet', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([
          const CheckRule(categoryIds: {'gone'}, target: 5),
        ]),
        input: input,
      );
      expect(robot.rule(0).label, 'Needs a category');
      await expectHeld(
        robot,
        caption: 'at least 5 times',
        glyph: Icons.link_off_rounded,
      );
      await robot.tapRule(0);
      final rule = CheckRuleRobot(tester);
      await rule.pickCategories(['Cardio']);
      await rule.done();
      expectWhole(robot);
    });

    testWidgets('days above the period after Every moved from month to week; '
        'fixed by the Every row or through the rule sheet', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: withRules([running10Days]), input: input);
      expectWhole(robot);
      await robot.pickPeriod(TargetPeriod.week);
      await expectHeld(
        robot,
        caption: 'A week has only 7 days',
        glyph: Icons.warning_amber_rounded,
      );
      await robot.pickPeriod(TargetPeriod.month);
      expectWhole(robot);

      await robot.pickPeriod(TargetPeriod.week);
      await robot.tapRule(0);
      final rule = CheckRuleRobot(tester);
      await rule.typeTarget('5');
      await rule.done();
      expectWhole(robot);
    });

    for (final (what, number, words) in [
      ('a text number with none set', null, 'Choose the number to read'),
      (
        'a pattern that cannot be read',
        const CheckNumber(mode: CheckNumberMode.pattern, key: '('),
        'This pattern cannot be read',
      ),
    ]) {
      testWidgets('$what holds Save until the rule sheet fixes it', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: withRules([
            CheckRule(
              categoryIds: const {'cardio'},
              measure: CheckMeasure.number,
              target: 5,
              number: number,
            ),
          ]),
          input: input,
        );
        await expectHeld(
          robot,
          caption: words,
          glyph: Icons.warning_amber_rounded,
        );
        await robot.tapRule(0);
        final rule = CheckRuleRobot(tester);
        await rule.pickMeasure(CheckMeasure.times);
        await rule.done();
        expectWhole(robot);
      });
    }

    testWidgets('a problem is spoken after the sentence; every category gone '
        'says it once, first', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([
          running10Days,
          const CheckRule(
            categoryIds: {'gone'},
            measure: CheckMeasure.missed,
            comparison: CheckComparison.atMost,
          ),
        ]),
        input: input,
      );
      await robot.pickPeriod(TargetPeriod.week);
      String spoken(int n) => CheckEditorRobot.plain(
        tester.getSemantics(robot.byId(SemanticsIds.checkEditorRule(n))).label,
      );
      expect(
        spoken(0),
        CheckEditorRobot.plain(
          '${labels.sentenceWithPeriod(running10Days, TargetPeriod.week)}. '
          'A week has only 7 days',
        ),
      );
      expect(spoken(0), startsWith('Running · at least 10 days a week. '));
      expect(spoken(1), 'Needs a category: at most 1 missed a week');
      handle.dispose();
    });
  });

  group('Every', () {
    testWidgets('the hint\'s derived name and a new check\'s "Counts from" '
        'follow the period', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(input: input);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.pickStart(CheckStart.created);
      final labels = CheckLabels(en, categories: catalogue);
      for (final (period, words) in [
        (TargetPeriod.day, 'Today'),
        (TargetPeriod.week, 'This week'),
        (TargetPeriod.month, 'This month'),
        (TargetPeriod.year, 'This year'),
      ]) {
        await robot.pickPeriod(period);
        expect(
          robot.nameHint,
          CheckEditorRobot.plain(
            labels.derivedName(
              CalendarCheck(
                id: '',
                period: period,
                rules: const [CheckRule()],
                createdAt: today,
              ),
            ),
          ),
        );
        expect(robot.valueOf(SemanticsIds.checkEditorStart), words);
      }
    });

    testWidgets('a stored check\'s start reads "When it was made" in every '
        'period', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: stored.copyWith(
          start: CheckStart.created,
          clearStartDay: true,
        ),
        input: input,
      );
      for (final period in TargetPeriod.values) {
        await robot.pickPeriod(period);
        expect(
          robot.valueOf(SemanticsIds.checkEditorStart),
          'When it was made',
        );
      }
    });

    testWidgets('a stored reminder above the new period\'s ceiling is '
        'clamped; one under it is untouched', (tester) async {
      final robot = CheckEditorRobot(tester);
      for (final (offset, period, expected) in [
        (20, TargetPeriod.week, 6),
        (20, TargetPeriod.day, 0),
        (3, TargetPeriod.week, 3),
        (6, TargetPeriod.week, 6),
        (20, TargetPeriod.year, 20),
      ]) {
        // A times rule, which every period can keep.
        final initial = withRules([
          cardio5,
        ]).copyWith(reminder: stored.reminder.copyWith(offset: offset));
        final outcome = await robot.show(initial: initial, input: input);
        await robot.pickPeriod(period);
        await robot.save();
        expect(
          outcome.saved!.reminder,
          stored.reminder.copyWith(offset: expected),
          reason: '$offset under $period',
        );
        expect(outcome.saved!.result, stored.result);
      }
    });
  });

  group('Counts from', () {
    testWidgets('three items by id, worded for a new or a stored check', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      for (final (initial, created) in [
        (null, 'This week'),
        (stored, 'When it was made'),
      ]) {
        await robot.show(initial: initial, input: input);
        await robot.openMenu(SemanticsIds.checkEditorStart);
        for (final (start, words) in [
          (CheckStart.firstEvent, 'The first event'),
          (CheckStart.created, created),
          (CheckStart.date, 'A date…'),
        ]) {
          final item = find.bySemanticsIdentifier(
            SemanticsIds.checkEditorStartItem(start.name),
          );
          expect(item, findsOneWidget, reason: start.name);
          expect(
            find.descendant(of: item, matching: find.text(words)),
            findsOneWidget,
            reason: start.name,
          );
        }
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('"A date…" opens the picker within five years of today; a '
        'pick stores the date and the row reads it', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.pickStart(CheckStart.date);
      expect(robot.datePickerOpen, isTrue);
      expect(robot.datePicker.initialSelection, {today});
      expect(robot.datePicker.firstDate, day(2021, 12, 4));
      expect(robot.datePicker.lastDate, day(2031, 12, 4));
      await robot.pickDay(day(2026, 12, 1));
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 1, 2026');
      await robot.save();
      expect(outcome.saved!.start, CheckStart.date);
      expect(outcome.saved!.startDay, day(2026, 12, 1));
    });

    testWidgets('a cancel keeps the start the check had', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.pickStart(CheckStart.date);
      expect(robot.datePicker.initialSelection, {day(2026, 3, 3)});
      await robot.cancelDatePicker();
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Mar 3, 2026');

      await robot.pickStart(CheckStart.firstEvent);
      await robot.pickStart(CheckStart.date);
      await robot.cancelDatePicker();
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'The first event');
      await robot.save();
      expect(
        outcome.saved,
        stored.copyWith(start: CheckStart.firstEvent, clearStartDay: true),
      );
    });

    testWidgets('leaving a date drops its day', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.pickStart(CheckStart.created);
      await robot.pickStart(CheckStart.firstEvent);
      await robot.save();
      expect(outcome.saved!.start, CheckStart.firstEvent);
      expect(outcome.saved!.startDay, isNull);
    });
  });

  group('Kept when', () {
    testWidgets('disabled under two rules, enabled with two, its items by id', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: withRules([cardio5]), input: input);
      expect(robot.enabled(SemanticsIds.checkEditorMatch), isFalse);
      await robot.openMenu(SemanticsIds.checkEditorMatch);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.checkEditorMatchItem('all')),
        findsNothing,
        reason: 'a disabled row opens no menu',
      );

      await robot.show(initial: stored, input: input);
      expect(robot.enabled(SemanticsIds.checkEditorMatch), isTrue);
      await robot.openMenu(SemanticsIds.checkEditorMatch);
      for (final match in CheckMatch.values) {
        expect(
          find.bySemanticsIdentifier(
            SemanticsIds.checkEditorMatchItem(match.name),
          ),
          findsOneWidget,
        );
      }
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.checkEditorMatchItem('all')),
      );
      await tester.pumpAndSettle();
      expect(robot.valueOf(SemanticsIds.checkEditorMatch), 'All rules');
    });

    testWidgets('keeps its stored value while disabled', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.tapRule(1);
      await CheckRuleRobot(tester).remove();
      expect(robot.enabled(SemanticsIds.checkEditorMatch), isFalse);
      expect(robot.valueOf(SemanticsIds.checkEditorMatch), 'Any rule');
      await robot.save();
      expect(outcome.saved!.match, CheckMatch.any);
    });
  });

  group('Delete', () {
    testWidgets('absent for a new check', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(input: input);
      expect(robot.hasDelete, isFalse);
    });

    testWidgets('confirmed, returns the id; cancelled, keeps the form', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.delete(confirm: false);
      expect(outcome.returned, isFalse);
      expect(robot.isOpen, isTrue);
      await robot.delete();
      expect(outcome.returned, isTrue);
      expect(outcome.deleted, 'c1');
    });

    testWidgets('asks in the page\'s words', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      await tester.ensureVisible(robot.byId(SemanticsIds.checkEditorDelete));
      await tester.pumpAndSettle();
      await tester.tap(robot.byId(SemanticsIds.checkEditorDelete));
      await tester.pumpAndSettle();
      expect(find.text('Delete this check?'), findsOneWidget);
      expect(
        find.text('Its history goes with it. Your events stay.'),
        findsOneWidget,
      );
    });
  });

  group('nothing moves', () {
    const phone = Size(360, 780);
    final dated = stored.copyWith(startDay: day(2026, 3, 3));

    Finder ofSheet(Type type) => find.descendant(
      of: find.byType(CalendarCheckEditorSheet),
      matching: find.byType(type),
    );

    /// Each part of the form, top to bottom, by its drawn height.
    Map<String, double> partsOf(WidgetTester tester, CheckEditorRobot robot) {
      double of(Finder finder) => tester.getSize(finder).height;
      final labels = ofSheet(FormSectionLabel);
      return {
        'handle': of(ofSheet(FormSheetHandle)),
        'header': of(ofSheet(FormSheetHeader)),
        'name': of(ofSheet(FormTitleRow)),
        'rules': of(labels.at(0)),
        for (var i = 0; i < robot.ruleCount; i++)
          'rule $i': of(robot.ruleFinder(i)),
        'add': of(
          find
              .ancestor(
                of: robot.byId(SemanticsIds.checkEditorAddRule),
                matching: find.byType(FormActionRow),
              )
              .first,
        ),
        'kept when': of(robot.slotOf(SemanticsIds.checkEditorMatch)),
        'period': of(labels.at(1)),
        'every': of(robot.slotOf(SemanticsIds.checkEditorPeriod)),
        'counts from': of(robot.slotOf(SemanticsIds.checkEditorStart)),
      };
    }

    // As built, per part (the spec's §2.4 and §9.1). "The first event" is
    // drawn under its label from en 1.3 on a 360 phone, so Counts from is
    // the stacked 66 there.
    const built = {
      'new 1.0':
          'handle 22.0, header 48.0, name 56.0, rules 20.0, add 48.0, '
          'kept when 48.0, period 20.0, every 48.0, counts from 48.0',
      'new 1.3':
          'handle 22.0, header 48.0, name 57.0, rules 24.0, add 48.0, '
          'kept when 48.0, period 24.0, every 48.0, counts from 66.0',
      'three rules 1.0':
          'handle 22.0, header 48.0, name 56.0, rules 20.0, rule 0 62.0, '
          'rule 1 62.0, rule 2 62.0, add 48.0, kept when 48.0, period 20.0, '
          'every 48.0, counts from 48.0',
    };

    for (final (form, scale) in [
      ('new', 1.0),
      ('new', 1.3),
      ('three rules', 1.0),
    ]) {
      testWidgets('$form at $scale on 360 × 780: the fixed box, the form its '
          'parts, unscrolled', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: form == 'new'
              ? null
              : withRules([cardio5, running3Days, cardio5]),
          input: input,
          surface: phone,
          textScale: scale,
        );
        expect(
          robot.sheetRect.height,
          moreOrLessEquals(
            phone.height * FormMetrics.sheetHeightFactor,
            epsilon: 0.01,
          ),
        );
        final parts = partsOf(tester, robot);
        expect(
          [
            for (final MapEntry(:key, :value) in parts.entries)
              '$key ${value.toStringAsFixed(1)}',
          ].join(', '),
          built['$form $scale'],
        );
        // The rows of three groups with their hairlines, two group gaps,
        // and Delete's gap and row while editing.
        final column = tester.getSize(
          find
              .descendant(
                of: find.byType(SingleChildScrollView),
                matching: find.byType(Column),
              )
              .first,
        );
        final rows = parts.entries
            .where((part) => part.key != 'handle' && part.key != 'header')
            .fold(0.0, (sum, part) => sum + part.value);
        final hairlines = parts.length - 2 - 5;
        final delete = form == 'new'
            ? 0.0
            : RowMetrics.groupGap + FormMetrics.rowMinHeight;
        expect(
          column.height,
          moreOrLessEquals(
            rows +
                hairlines * RowMetrics.dividerThickness +
                2 * RowMetrics.groupGap +
                delete,
            epsilon: 0.01,
          ),
        );
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: robot.carrier(SemanticsIds.checkEditorBody),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        expect(position.maxScrollExtent, 0, reason: 'it fits the box');
      });
    }

    for (final (locale, scale) in [
      ('en', 1.0),
      ('en', 1.3),
      ('de', 1.3),
      ('de', 2.0),
      ('ro', 2.0),
    ]) {
      testWidgets('$locale at $scale: the three menu rows keep one height and '
          'one form under every answer', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: dated,
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: phone,
        );
        final answers = <String, List<Future<void> Function()>>{
          SemanticsIds.checkEditorMatch: [
            for (final match in CheckMatch.values) () => robot.pickMatch(match),
          ],
          SemanticsIds.checkEditorPeriod: [
            for (final period in TargetPeriod.values)
              () => robot.pickPeriod(period),
          ],
          SemanticsIds.checkEditorStart: [
            () => robot.pickStart(CheckStart.firstEvent),
            () => robot.pickStart(CheckStart.created),
            () async {
              await robot.pickStart(CheckStart.date);
              // The day was dropped: the picker opens on today's month.
              await robot.pickDay(day(2026, 12, 30));
            },
          ],
        };
        for (final MapEntry(key: id, value: picks) in answers.entries) {
          final heights = <double>{};
          final forms = <bool>{};
          final below = <double>{};
          for (final pick in picks) {
            await pick();
            heights.add(tester.getSize(robot.slotOf(id)).height);
            forms.add(robot.stacked(id));
            below.add(tester.getRect(robot.slotOf(id)).bottom);
          }
          expect(heights, hasLength(1), reason: '$id: one height');
          expect(forms, hasLength(1), reason: '$id: one form');
          expect(below, hasLength(1), reason: '$id: nothing under it moves');
          if (locale == 'en' && scale == 1.0) {
            expect(heights.single, FormMetrics.rowMinHeight, reason: id);
          }
        }
      });
    }

    for (final (locale, scale) in [('en', 1.0), ('en', 1.3), ('de', 2.0)]) {
      testWidgets('$locale at $scale: a rule row is as tall with a problem as '
          'without', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: withRules([running10Days, cardio5]),
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: phone,
        );
        // The width the categories wrap in: the state glyph's box is held
        // on a healthy rule too, so a problem never re-wraps the label.
        double labelWidth() => tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: robot.ruleFinder(0),
                matching: find.text('Running'),
              ),
            )
            .constraints
            .maxWidth;
        final healthy = tester.getSize(robot.ruleFinder(0)).height;
        final width = labelWidth();
        await robot.pickPeriod(TargetPeriod.week);
        expect(robot.canSave, isFalse, reason: 'the problem is on');
        expect(tester.getSize(robot.ruleFinder(0)).height, healthy);
        expect(labelWidth(), width);
        // The lines were reserved for the refusal before it came: its words
        // are whole.
        final caption = robot.rule(0).caption!;
        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(
                  of: robot.ruleFinder(0),
                  matching: find.text(caption),
                ),
              )
              .didExceedMaxLines,
          isFalse,
          reason: caption,
        );
        // A days rule reserves its refusal's lines, which wrap at 2.0
        // where a times rule's caption does not.
        if (scale < 2.0) {
          expect(
            tester.getSize(robot.ruleFinder(1)).height,
            tester.getSize(robot.ruleFinder(0)).height,
            reason: 'a one-line rule row is one height',
          );
        }
      });
    }
  });

  group('semantics', () {
    testWidgets('every id once, one node per row, the title its own', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      for (final id in [
        SemanticsIds.checkEditorClose,
        SemanticsIds.checkEditorSave,
        SemanticsIds.checkEditorBody,
        SemanticsIds.checkEditorName,
        SemanticsIds.checkEditorRule(0),
        SemanticsIds.checkEditorRule(1),
        SemanticsIds.checkEditorAddRule,
        SemanticsIds.checkEditorMatch,
        SemanticsIds.checkEditorPeriod,
        SemanticsIds.checkEditorStart,
        SemanticsIds.checkEditorDelete,
      ]) {
        await tester.ensureVisible(robot.carrier(id).first);
        await tester.pumpAndSettle();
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
      for (final (id, label) in [
        (SemanticsIds.checkEditorMatch, 'Kept when'),
        (SemanticsIds.checkEditorPeriod, 'Every'),
        (SemanticsIds.checkEditorStart, 'Counts from'),
      ]) {
        final node = find.semantics
            .byPredicate(
              (node) =>
                  !node.isMergedIntoParent &&
                  node.getSemanticsData().identifier == id,
            )
            .evaluate()
            .single;
        expect(node.getSemanticsData().label, contains(label), reason: id);
      }
      expect(
        find.semantics.byPredicate(
          (node) =>
              !node.isMergedIntoParent &&
              node.getSemanticsData().label == 'Edit check',
        ),
        findsOne,
      );
      handle.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets('the guidelines, ${dark ? 'dark' : 'light'}', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = CheckEditorRobot(tester);
        // Every control live: a held Save or a disabled Kept when is 38 % by
        // design, which the contrast guideline would flag.
        await robot.show(
          initial: stored,
          input: input,
          surface: const Size(360, 780),
          dark: dark,
        );
        expect(robot.canSave, isTrue);
        // The name field's node is its one text line: the title row around
        // it focuses the field from anywhere in its 56 dp (`FormTitleRow`),
        // so the row is the target, and the guideline may name that node
        // alone.
        final name = tester.getSemantics(
          robot.byId(SemanticsIds.checkEditorName),
        );
        expect(
          tester.getSize(find.byType(FormTitleRow)).height,
          greaterThanOrEqualTo(kMinInteractiveDimension),
        );
        final targets = await androidTapTargetGuideline.evaluate(tester);
        final named = RegExp(
          r'SemanticsNode#(\d+)\(',
        ).allMatches(targets.reason ?? '').map((match) => match.group(1));
        expect(targets.passed || named.isNotEmpty, isTrue);
        expect(named.toSet(), everyElement('${name.id}'));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });

  group('languages', () {
    testWidgets('en, de and ro titles and rows', (tester) async {
      final robot = CheckEditorRobot(tester);
      for (final (locale, title, rules, every) in [
        ('en', 'Edit check', 'RULES', 'Month'),
        ('de', 'Check bearbeiten', 'REGELN', 'Monat'),
        ('ro', 'Editează verificarea', 'REGULI', 'Lună'),
      ]) {
        await robot.show(initial: stored, input: input, locale: Locale(locale));
        expect(find.text(title), findsOneWidget, reason: locale);
        expect(find.text(rules), findsOneWidget, reason: locale);
        expect(
          robot.valueOf(SemanticsIds.checkEditorPeriod),
          every,
          reason: locale,
        );
      }
    });

    testWidgets('de at 2.0 on 360 × 780: nothing overflows, no label is cut, '
        'the title stacks under ✕ · Speichern', (tester) async {
      final robot = CheckEditorRobot(tester);
      final errors = await layoutErrorsDuring(() async {
        await robot.show(
          initial: stored,
          input: input,
          locale: const Locale('de'),
          textScale: 2.0,
          surface: const Size(360, 780),
        );
      });
      expect(errors, isEmpty);
      for (final text in [
        'Check bearbeiten',
        'Eingehalten, wenn',
        'Zählt ab',
        'Regel hinzufügen',
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(text).first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      }
      expect(
        tester.getRect(find.text('Check bearbeiten')).top,
        greaterThanOrEqualTo(
          tester.getRect(robot.byId(SemanticsIds.checkEditorClose)).bottom,
        ),
      );
      final scroll = find.descendant(
        of: robot.carrier(SemanticsIds.checkEditorBody),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        robot.byId(SemanticsIds.checkEditorDelete),
        200,
        scrollable: scroll.first,
      );
      await tester.pumpAndSettle();
      final delete = tester.renderObject<RenderParagraph>(
        find.text('Check löschen'),
      );
      expect(delete.didExceedMaxLines, isFalse);
    });
  });
}
