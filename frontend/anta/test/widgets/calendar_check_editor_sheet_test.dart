import 'dart:convert' show jsonDecode;
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_colors.dart';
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
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/calendar_check_length_sheet.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_editor_robot.dart';
import 'support/calendar_check_length_robot.dart';
import 'support/calendar_check_notice_robot.dart';
import 'support/calendar_check_rule_robot.dart';
import 'support/layout_errors.dart';
import 'support/time_pad_support.dart';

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
      expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every week');
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'The first event');
      expect(robot.hasDelete, isFalse);
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');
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
        'since the last build holds it, and the form shows why', (
      tester,
    ) async {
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
      // Drawn again: the rule wears its problem and Save is held.
      expect(robot.rule(0).label, 'Needs a category');
      expect(robot.ruleGlyph(0)?.icon, Icons.link_off_rounded);
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, 'Needs a category');
      await tester.tap(robot.byId(SemanticsIds.checkEditorSave));
      await tester.pumpAndSettle();
      expect(outcome.returned, isFalse, reason: 'a second press does nothing');
      expect(robot.isOpen, isTrue);
      expect(robot.rule(0).label, 'Needs a category');
    });

    testWidgets('a rule sheet cancelled after the catalogue changed under it '
        'draws the rule again', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: withRules([cardio5]), input: input);
      await robot.tapRule(0);
      CalendarCategories.updateCache(catalogue.sublist(1));
      await CheckRuleRobot(tester).close();
      expect(robot.ruleSheetOpen, isFalse);
      expect(robot.rule(0).label, 'Needs a category');
      expect(robot.ruleGlyph(0)?.icon, Icons.link_off_rounded);
      expect(robot.canSave, isFalse);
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
      expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every month');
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

    testWidgets('a changed Save hands back, beside the draft, the draft the '
        'form opened with: its reminder under the period\'s ceiling, as the '
        'draft clamps it (EH); a new check and a copy hand back none', (
      tester,
    ) async {
      final weekly = withRules([cardio5]).copyWith(period: TargetPeriod.week);
      final robot = CheckEditorRobot(tester);
      var outcome = await robot.show(initial: weekly, input: input);
      await robot.typeName('Gym days');
      await robot.save();
      final edit = outcome.result! as CalendarCheckEditorSaved;
      expect(
        edit.base,
        weekly.copyWith(
          reminder: weekly.reminder.copyWith(
            offset: CheckNotice.maxReminderOffset(TargetPeriod.week),
          ),
        ),
      );
      expect(edit.check, edit.base!.copyWith(name: 'Gym days'));

      outcome = await robot.show(template: stored, input: input);
      await robot.save();
      expect((outcome.result! as CalendarCheckEditorSaved).base, isNull);

      outcome = await robot.show(input: input);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.save();
      expect((outcome.result! as CalendarCheckEditorSaved).base, isNull);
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
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every week');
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

  group('a copy (Duplicate)', () {
    testWidgets('a paused template with left-out days and both notices on '
        'opens "New check" filled with what it judges, no Delete', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(template: stored, input: input);
      expect(find.text('New check'), findsOneWidget);
      expect(robot.name, 'Gym');
      expect(robot.ruleCount, 2);
      expect(robot.rule(0).label, 'Cardio');
      expect(robot.rule(1).label, 'Running');
      expect(robot.valueOf(SemanticsIds.checkEditorMatch), 'Any rule');
      expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every month');
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Mar 3, 2026');
      expect(robot.hasDelete, isFalse);
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');
      expect(robot.canSave, isTrue, reason: 'an untouched copy may save');
    });

    testWidgets('Save untouched hands back a new check: no id, today\'s '
        'creation, on, no left-out day, notices off', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(template: stored, input: input);
      await robot.save();
      final saved = outcome.saved!;
      expect(saved.id, '');
      expect(saved.createdAt, today);
      expect(saved.enabled, isTrue);
      expect(saved.excused, isEmpty);
      expect(saved.result, const CheckNotice());
      expect(saved.reminder, const CheckNotice());
      expect(saved.sortOrder, 0);
      expect(saved.name, stored.name);
      expect(saved.rules, stored.rules);
      expect(saved.match, stored.match);
      expect(saved.period, stored.period);
      expect(saved.start, stored.start);
      expect(saved.startDay, stored.startDay);
    });

    testWidgets('✕ on an untouched copy leaves without asking and returns '
        'null', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(template: stored, input: input);
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a changed copy asks before leaving', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(template: stored, input: input);
      await robot.typeName('Gym copy');
      await robot.close();
      expect(robot.isAskingToDiscard, isTrue);
      await robot.discard();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a template whose rule has a problem holds Save with the '
        'reason', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(
        template: withRules([
          const CheckRule(categoryIds: {'gone'}, target: 5),
        ]),
        input: input,
      );
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, 'Needs a category');
      expect(outcome.returned, isFalse);
    });

    testWidgets('at the cap Save says the cap\'s sentence and the form '
        'stays', (tester) async {
      CalendarChecks.updateCache(
        List.unmodifiable([
          for (var i = 0; i < CheckMetrics.maxChecks; i++)
            CalendarCheck(id: 'k$i', rules: const [cardio5], createdAt: today),
        ]),
      );
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(template: stored, input: input);
      await robot.save();
      expect(
        find.text(en.calendarCheckAddFull(CheckMetrics.maxChecks)),
        findsOneWidget,
      );
      expect(outcome.returned, isFalse);
      expect(robot.isOpen, isTrue);
      expect(robot.name, 'Gym');
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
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

    testWidgets('a problem is spoken after the sentence, its parts paused '
        'rather than dotted; every category gone says it once, first', (
      tester,
    ) async {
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
          '${labels.sentenceWithPeriodSpoken(running10Days, TargetPeriod.week)}'
          '. A week has only 7 days',
        ),
      );
      expect(
        spoken(0),
        'Running, at least 10 days a week. A week has only 7 '
        'days',
      );
      expect(spoken(1), 'Needs a category, at most 1 missed a week');
      expect(spoken(0), isNot(contains('·')));
      handle.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets('a problem\'s words are written in error, '
          '${dark ? 'dark' : 'light'}; a healthy caption and an all-gone '
          'rule\'s measure are not', (tester) async {
        final scheme = (dark ? AppTheme.dark() : AppTheme.light()).colorScheme;
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: withRules([
            running10Days,
            const CheckRule(categoryIds: {'gone'}, target: 5),
          ]),
          input: input,
          dark: dark,
        );
        Color? captionColor(int n) => tester
            .widget<Text>(
              find.descendant(
                of: robot.ruleFinder(n),
                matching: find.text(robot.rule(n).caption!),
              ),
            )
            .style
            ?.color;
        expect(captionColor(0), scheme.onSurfaceVariant, reason: 'healthy');
        expect(robot.rule(0).captionColor, isNull);
        expect(captionColor(1), scheme.onSurfaceVariant, reason: 'all gone');
        await robot.pickPeriod(TargetPeriod.week);
        expect(
          CheckEditorRobot.plain(robot.rule(0).caption!),
          'A week has only 7 days',
        );
        expect(captionColor(0), scheme.error);
        expect(captionColor(1), scheme.onSurfaceVariant, reason: 'all gone');
        expect(
          MarkerContrast.contrastRatio(
            scheme.error.computeLuminance(),
            scheme.rowGroup.computeLuminance(),
          ),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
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
      // A year's 30 moved to a month reads the month's ceiling, 27 (AH).
      final yearly = withRules([cardio5]).copyWith(
        period: TargetPeriod.year,
        reminder: stored.reminder.copyWith(offset: 30),
      );
      final outcome = await robot.show(initial: yearly, input: input);
      await robot.pickPeriod(TargetPeriod.month);
      await robot.save();
      expect(outcome.saved!.reminder, stored.reminder.copyWith(offset: 27));
    });

    testWidgets('a period tried and taken back leaves the reminder and the '
        'form as they were', (tester) async {
      final robot = CheckEditorRobot(tester);
      // Stored at 20 under a month.
      var outcome = await robot.show(initial: stored, input: input);
      await robot.pickPeriod(TargetPeriod.week);
      await robot.pickPeriod(TargetPeriod.month);
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse, reason: 'a clean form');
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);

      outcome = await robot.show(initial: stored, input: input);
      await robot.pickPeriod(TargetPeriod.week);
      await robot.pickPeriod(TargetPeriod.month);
      await robot.save();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull, reason: 'nothing changed');
    });

    testWidgets('the ceiling clamps the saved offset only: a week\'s 6 moved '
        'to a month stays 6; a reminder that is off is clamped the same', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final week = withRules([cardio5]).copyWith(
        period: TargetPeriod.week,
        reminder: stored.reminder.copyWith(offset: 6),
      );
      var outcome = await robot.show(initial: week, input: input);
      await robot.pickPeriod(TargetPeriod.month);
      await robot.save();
      expect(outcome.saved!.reminder, stored.reminder.copyWith(offset: 6));

      final off = withRules([
        cardio5,
      ]).copyWith(reminder: stored.reminder.copyWith(on: false));
      outcome = await robot.show(initial: off, input: input);
      await robot.pickPeriod(TargetPeriod.week);
      await robot.save();
      expect(
        outcome.saved!.reminder,
        stored.reminder.copyWith(on: false, offset: 6),
      );
    });
  });

  group('Notifications (§2.2, §5.4)', () {
    const atMost = CheckRule(
      categoryIds: {'cardio'},
      comparison: CheckComparison.atMost,
      target: 5,
    );
    const evening = CheckNotice(on: true, minute: 1200);

    /// [count] checks that notify, before whatever the test lists.
    List<CalendarCheck> notifying(int count) => [
      for (var i = 0; i < count; i++)
        CalendarCheck(
          id: 'n$i',
          rules: const [cardio5],
          result: evening,
          createdAt: today,
        ),
    ];

    testWidgets("the rows' values off and on, in each period", (tester) async {
      final robot = CheckEditorRobot(tester);
      // Stored: the result the day after at 20:00, the reminder 20 days
      // before at 18:00.
      for (final (period, result, reminder) in [
        (TargetPeriod.day, 'The day after', 'The same day'),
        (TargetPeriod.week, 'Monday', 'Monday'),
        (TargetPeriod.month, 'The day after', '20 days before'),
        (TargetPeriod.year, 'The day after', '20 days before'),
      ]) {
        await robot.show(
          initial: withRules([cardio5]).copyWith(period: period),
          input: input,
        );
        expect(
          robot.noticeValue(SemanticsIds.checkEditorResult),
          '$result · ${robot.time(1200)}',
          reason: period.name,
        );
        expect(
          robot.noticeValue(SemanticsIds.checkEditorReminder),
          '$reminder · ${robot.time(1080)}',
          reason: period.name,
        );
      }

      await robot.show(
        initial: withRules([
          cardio5,
        ]).copyWith(result: const CheckNotice(), reminder: const CheckNotice()),
        input: input,
      );
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');

      await robot.show(initial: withRules([atMost]), input: input);
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        'No "at least" rule',
        reason: 'a stored reminder that arms nothing says so',
      );
    });

    testWidgets('a new check and a copy open with both off', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(input: input);
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');
      final outcome = await robot.show(template: stored, input: input);
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');
      await robot.save();
      expect(outcome.saved!.result, const CheckNotice());
      expect(outcome.saved!.reminder, const CheckNotice());
    });

    testWidgets('a notice switched on makes the form dirty and is in the '
        'saved check', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final outcome = await robot.show(input: input);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.tapResult();
      expect(robot.noticeSheetOpen, isTrue);
      await notices.tapResult();
      await notices.done();
      expect(
        robot.noticeValue(SemanticsIds.checkEditorResult),
        'Sunday · ${robot.time(1200)}',
      );
      await robot.close();
      expect(robot.isAskingToDiscard, isTrue);
      await robot.keepEditing();
      await robot.save();
      expect(outcome.saved!.result, evening);
      expect(outcome.saved!.reminder, const CheckNotice());
    });

    testWidgets('both rows open the one sheet on the draft; a cancel of it '
        'changes nothing', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      for (final open in [robot.tapResult, robot.tapReminder]) {
        await open();
        expect(robot.noticeSheet.result, stored.result);
        expect(robot.noticeSheet.reminder, stored.reminder);
        expect(robot.noticeSheet.period, TargetPeriod.month);
        expect(robot.noticeSheet.canRemind, isTrue);
        await notices.tapResult();
        await notices.close();
      }
      expect(
        robot.noticeValue(SemanticsIds.checkEditorResult),
        'The day after · ${robot.time(1200)}',
      );
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(outcome.result, isNull);
    });

    testWidgets('Done replaces both notices in the draft; under Day the '
        'sheet gets the clamped reminder, and Month gives the offset back '
        '(CH)', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final outcome = await robot.show(
        initial: withRules([cardio5]),
        input: input,
      );
      await robot.pickPeriod(TargetPeriod.day);
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        'The same day · ${robot.time(1080)}',
      );
      await robot.tapReminder();
      expect(robot.noticeSheet.reminder.offset, 0);
      await notices.done();
      await robot.pickPeriod(TargetPeriod.month);
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        '20 days before · ${robot.time(1080)}',
        reason: 'a reminder handed back unchanged keeps its offset',
      );

      await robot.tapReminder();
      await notices.later();
      await notices.tapResult();
      await notices.done();
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        '19 days before · ${robot.time(1080)}',
      );
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      await robot.save();
      expect(outcome.saved!.result, stored.result.copyWith(on: false));
      expect(outcome.saved!.reminder, stored.reminder.copyWith(offset: 19));
    });

    testWidgets('held and waits reach the sheet from the facade (DX)', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      Future<(bool, bool)> placeOf(CalendarCheck? initial) async {
        await robot.show(initial: initial, input: input);
        if (initial == null) {
          await robot.tapAddRule();
          await CheckRuleRobot(tester).done();
        }
        await robot.tapResult();
        final sheet = robot.noticeSheet;
        return (sheet.held, sheet.waits);
      }

      final silent = withRules([
        cardio5,
      ]).copyWith(result: const CheckNotice(), reminder: const CheckNotice());
      final loud = withRules([cardio5]).copyWith(enabled: true);

      CalendarChecks.updateCache(List.unmodifiable(notifying(9)));
      expect(await placeOf(null), (false, false), reason: 'nine notify');

      CalendarChecks.updateCache(List.unmodifiable(notifying(10)));
      expect(await placeOf(null), (true, true), reason: 'a new check');

      CalendarChecks.updateCache(List.unmodifiable([silent, ...notifying(10)]));
      expect(await placeOf(silent), (
        true,
        false,
      ), reason: 'silent, before the ten');

      CalendarChecks.updateCache(List.unmodifiable([...notifying(10), loud]));
      expect(await placeOf(loud), (
        false,
        true,
      ), reason: 'came in notifying, behind ten others');
      // Both switched off and the sheet opened again: still live.
      await notices.tapResult();
      await notices.tapReminder();
      await notices.done();
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      await robot.tapResult();
      expect(robot.noticeSheet.held, isFalse);
    });

    testWidgets('a reminder on under "at most" rules alone holds no place: '
        'with ten others counting it opens held, and its switch turns off '
        '(EC)', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final mute = withRules([
        atMost,
      ]).copyWith(result: const CheckNotice(), enabled: true);
      CalendarChecks.updateCache(List.unmodifiable([mute, ...notifying(10)]));
      final outcome = await robot.show(initial: mute, input: input);
      await robot.tapReminder();
      expect(robot.noticeSheet.held, isTrue);
      expect(notices.reminderSwitch.value, isTrue);
      expect(notices.reminderSwitch.onChanged, isNotNull);
      await notices.tapReminder();
      await notices.done();
      expect(robot.noticeValue(SemanticsIds.checkEditorReminder), 'Off');
      await robot.save();
      expect(outcome.saved!.reminder, stored.reminder.copyWith(on: false));
    });

    testWidgets("a paused check's sheet reads the paused line; a running "
        "one's and a new one's do not (ED)", (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      for (final (initial, paused) in [
        (stored, true),
        (stored.copyWith(enabled: true), false),
        (null, false),
      ]) {
        await robot.show(initial: initial, input: input);
        await robot.tapResult();
        expect(robot.noticeSheet.paused, paused);
        expect(
          notices.readBack == en.calendarCheckReadPaused,
          paused,
          reason: notices.readBack,
        );
      }
    });

    testWidgets("the sheet opens on the draft's shape: 9 days before under "
        '10 days survives opening and closing it untouched; one changed '
        'there lands (FF)', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final tenDays = withRules([cardio5]).copyWith(
        period: TargetPeriod.day,
        every: 10,
        reminder: const CheckNotice(on: true, offset: 9, minute: 1080),
      );
      var outcome = await robot.show(initial: tenDays, input: input);
      await robot.tapReminder();
      expect(
        robot.noticeSheet.period,
        const CheckShape(unit: TargetPeriod.day, every: 10),
      );
      expect(notices.daysBefore.value, '9');
      await notices.done();
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        '9 days before · ${robot.time(1080)}',
      );
      await robot.save();
      expect(outcome.result, isNull, reason: 'nothing changed');

      outcome = await robot.show(initial: tenDays, input: input);
      await robot.tapReminder();
      await notices.later();
      await notices.done();
      await robot.save();
      expect(outcome.saved!.reminder, tenDays.reminder.copyWith(offset: 8));
    });

    testWidgets('the sheet says ended only once nothing can arrive: not on '
        'the last day nor the day after, from the second day after (EW)', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      // A daily check, so the last day is the last period's; today is Dec 4.
      for (final (endDay, ended) in [
        (day(2026, 12, 4), false),
        (day(2026, 12, 3), false),
        (day(2026, 12, 2), true),
        (day(2026, 11, 1), true),
        (day(2026, 12, 31), false),
      ]) {
        final check = withRules([
          cardio5,
        ]).copyWith(period: TargetPeriod.day, enabled: true, endDay: endDay);
        await robot.show(initial: check, input: input);
        await robot.tapResult();
        expect(robot.noticeSheet.ended, ended, reason: '$endDay');
        expect(
          notices.readBack == en.calendarCheckReadEnded,
          ended,
          reason: notices.readBack,
        );
      }
    });

    testWidgets('ten others notify and one of them ended three days ago: '
        'the switches are live; with all ten running they are held (EW)', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      final silent = withRules([
        cardio5,
      ]).copyWith(result: const CheckNotice(), reminder: const CheckNotice());
      final ten = notifying(10);
      final endedOne = ten.first.copyWith(
        period: TargetPeriod.day,
        endDay: day(2026, 12, 1),
      );
      for (final (others, held) in [
        ([endedOne, ...ten.skip(1)], false),
        (ten, true),
      ]) {
        CalendarChecks.updateCache(List.unmodifiable([silent, ...others]));
        await robot.show(initial: silent, input: input);
        await robot.tapResult();
        expect(robot.noticeSheet.held, held);
        expect(notices.resultSwitch.onChanged == null, held);
        expect(notices.reminderSwitch.onChanged == null, held);
      }
    });

    testWidgets('a reminder touched under a shorter period keeps its days '
        'for the longer one (CH, S3); an offset changed there is taken', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      // The review's path: a month's 20 days, Every set to Week, the
      // reminder switched off in the sheet, back to Month.
      var outcome = await robot.show(
        initial: withRules([cardio5]),
        input: input,
      );
      await robot.pickPeriod(TargetPeriod.week);
      await robot.tapReminder();
      expect(robot.noticeSheet.reminder.offset, 6);
      await notices.tapReminder();
      await notices.done();
      await robot.pickPeriod(TargetPeriod.month);
      await robot.save();
      expect(outcome.saved!.reminder, stored.reminder.copyWith(on: false));

      // A day fewer under Week replaces the memory.
      outcome = await robot.show(initial: withRules([cardio5]), input: input);
      await robot.pickPeriod(TargetPeriod.week);
      await robot.tapReminder();
      await notices.later();
      await notices.done();
      await robot.pickPeriod(TargetPeriod.month);
      expect(
        robot.noticeValue(SemanticsIds.checkEditorReminder),
        '5 days before · ${robot.time(1080)}',
      );
      await robot.save();
      expect(outcome.saved!.reminder, stored.reminder.copyWith(offset: 5));
    });

    /// The Result and the Reminder rows' slot heights and whether each
    /// stands stacked.
    ({double result, double reminder, bool resultStacked, bool reminderStacked})
    rowsOf(WidgetTester tester, CheckEditorRobot robot) => (
      result: tester
          .getSize(robot.slotOf(SemanticsIds.checkEditorResult))
          .height,
      reminder: tester
          .getSize(robot.slotOf(SemanticsIds.checkEditorReminder))
          .height,
      resultStacked: robot.stacked(SemanticsIds.checkEditorResult),
      reminderStacked: robot.stacked(SemanticsIds.checkEditorReminder),
    );

    for (final (locale, scale) in [('en', 1.0), ('en', 1.5), ('de', 2.0)]) {
      testWidgets('$locale at $scale on 360 × 780: Result and Reminder keep '
          'one height and one form off and on, under every period (EE)', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final notices = CheckNoticeRobot(tester);
        await robot.show(
          initial: withRules([cardio5]).copyWith(
            result: const CheckNotice(),
            reminder: const CheckNotice(),
            enabled: true,
          ),
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: const Size(360, 780),
        );
        final first = rowsOf(tester, robot);
        expect(first.reminder, first.result, reason: 'one height');
        expect(first.resultStacked, first.reminderStacked, reason: 'one form');
        if (locale == 'en' && scale == 1.0) {
          expect(first.resultStacked, isTrue);
          expect(first.result, 54);
        }
        Future<void> everyPeriod(String state) async {
          for (final period in TargetPeriod.values) {
            await robot.pickPeriod(period);
            expect(rowsOf(tester, robot), first, reason: '$state, $period');
          }
        }

        await everyPeriod('off');
        await robot.tapResult();
        await notices.tapResult();
        await notices.tapReminder();
        await notices.done();
        expect(
          robot.noticeValue(SemanticsIds.checkEditorReminder),
          isNot('Off'),
        );
        expect(rowsOf(tester, robot), first, reason: 'switched on');
        await everyPeriod('on');
      });
    }

    testWidgets('en at 1.0 on 412 × 915: both values stand beside their '
        'labels, off and on (EE)', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([cardio5]).copyWith(result: const CheckNotice()),
        input: input,
        surface: const Size(412, 915),
      );
      final rows = rowsOf(tester, robot);
      expect(rows.resultStacked, isFalse);
      expect(rows.reminderStacked, isFalse);
      expect(rows.reminder, rows.result);
    });

    /// The two rows' heights and forms, and how far below the Result row's
    /// top Delete stands.
    /// Delete's offset to the nearest hundredth: a scroll to a fractional
    /// offset — the Period read-back's height at 1.5 — leaves the difference
    /// of two scrolled positions a rounding error off.
    (Object, double) groupOf(WidgetTester tester, CheckEditorRobot robot) => (
      rowsOf(tester, robot),
      ((tester.getRect(robot.carrier(SemanticsIds.checkEditorDelete)).top -
                      tester
                          .getRect(robot.slotOf(SemanticsIds.checkEditorResult))
                          .top) *
                  100)
              .round() /
          100,
    );

    /// The rows as drawn: their group's geometry and both values.
    (Object, String, String) keptOf(
      WidgetTester tester,
      CheckEditorRobot robot,
    ) => (
      groupOf(tester, robot),
      robot.noticeValue(SemanticsIds.checkEditorResult),
      robot.noticeValue(SemanticsIds.checkEditorReminder),
    );

    /// 22:00 on the open time pad, which closes on the last digit of a
    /// 24-hour time and on the period of a 12-hour one.
    Future<void> typeTenPm(
      WidgetTester tester, {
      required bool use24Hour,
    }) async {
      if (!use24Hour) {
        return typeOnTimePad(tester, const TimeOfDay(hour: 22, minute: 0));
      }
      for (final digit in [2, 2, 0, 0]) {
        await tester.tap(
          find.bySemanticsIdentifier(
            SemanticsIds.timePadDigit(digit),
            skipOffstage: false,
          ),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    for (final use24Hour in [true, false]) {
      testWidgets('en at 1.0 on 360 × 780, ${use24Hour ? 24 : 12}-hour clock: '
          'a change made in the notice sheet moves nothing — every weekday of '
          "a week's reminder, 27 days before under Month, a time of 22:00 "
          '(EJ)', (tester) async {
        final robot = CheckEditorRobot(tester);
        final notices = CheckNoticeRobot(tester);
        await robot.show(
          initial: withRules([cardio5]).copyWith(
            period: TargetPeriod.week,
            reminder: const CheckNotice(
              on: true,
              offset: CheckMetrics.reminderSeedOffset,
              minute: CheckMetrics.reminderSeedMinute,
            ),
            enabled: true,
          ),
          input: input,
          surface: const Size(360, 780),
          use24Hour: use24Hour,
        );
        final first = groupOf(tester, robot);
        expect(rowsOf(tester, robot).resultStacked, isTrue);
        expect(rowsOf(tester, robot).result, 54);
        String reminder() =>
            robot.noticeValue(SemanticsIds.checkEditorReminder);
        Future<void> step(
          Future<void> Function() change, {
          int times = 1,
        }) async {
          await robot.tapReminder();
          for (var i = 0; i < times; i++) {
            await change();
          }
          await notices.done();
          expect(groupOf(tester, robot), first, reason: reminder());
        }

        // Friday, two days before; back to Sunday, then on to Monday.
        final weekdays = <String>{};
        for (final change in [
          notices.later,
          notices.later,
          for (var i = 0; i < 6; i++) notices.earlier,
        ]) {
          await step(change);
          weekdays.add(reminder());
        }
        expect(weekdays, hasLength(DateTime.daysPerWeek));

        await robot.pickPeriod(TargetPeriod.month);
        expect(groupOf(tester, robot), first, reason: 'Month');
        await step(
          notices.earlier,
          times:
              CheckMetrics.reminderMonthMaxOffset - (DateTime.daysPerWeek - 1),
        );
        expect(
          reminder(),
          '${CheckMetrics.reminderMonthMaxOffset} days before · '
          '${robot.time(CheckMetrics.reminderSeedMinute)}',
        );

        await robot.tapResult();
        await notices.tapResultTime();
        await typeTenPm(tester, use24Hour: use24Hour);
        await notices.done();
        expect(
          robot.noticeValue(SemanticsIds.checkEditorResult),
          'The day after · ${robot.time(22 * 60)}',
        );
        expect(groupOf(tester, robot), first, reason: '22:00');
      });
    }

    testWidgets('the kept rows follow a locale and a text scale changed under '
        'the open editor: en 1.0 → de 2.0 draws what a fresh de 2.0 editor '
        'draws', (tester) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final robot = CheckEditorRobot(tester);
      final initial = withRules([
        cardio5,
      ]).copyWith(period: TargetPeriod.week, enabled: true);
      void platform(String locale, double scale) {
        tester.platformDispatcher.localesTestValue = [Locale(locale)];
        tester.platformDispatcher.textScaleFactorTestValue = scale;
      }

      Future<void> open() => robot.show(
        initial: initial,
        input: input,
        locale: null,
        surface: const Size(360, 780),
      );

      platform('de', 2.0);
      await open();
      final fresh = keptOf(tester, robot);
      platform('en', 1.0);
      await open();
      expect(keptOf(tester, robot), isNot(fresh));
      platform('de', 2.0);
      await tester.pumpAndSettle();
      expect(keptOf(tester, robot), fresh);
    });

    testWidgets('the kept rows follow a week start that arrives with a new '
        'input: they draw what a fresh editor on that week draws', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      final robot = CheckEditorRobot(tester);
      final initial = withRules([
        cardio5,
      ]).copyWith(period: TargetPeriod.week, enabled: true);
      final sundays = CheckReportInput(
        events: const [],
        today: today,
        weekStart: CalendarWeekStart.sunday,
      );
      final inputs = ValueNotifier(input);
      addTearDown(inputs.dispose);
      // The sheet hosted on its own, so a new input reaches its state the
      // way a rebuilt parent hands it one.
      Future<void> host() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: ValueListenableBuilder<CheckReportInput>(
                valueListenable: inputs,
                builder: (context, value, _) => CalendarCheckEditorSheet(
                  initial: initial,
                  input: value,
                  appearance: const CalendarAppearance(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      inputs.value = sundays;
      await host();
      final fresh = keptOf(tester, robot);
      // The stored result comes the day after: the next week's first day.
      expect(fresh.$2, 'Sunday · ${robot.time(1200)}');

      inputs.value = input;
      await host();
      expect(keptOf(tester, robot), isNot(fresh));
      inputs.value = sundays;
      await tester.pumpAndSettle();
      expect(keptOf(tester, robot), fresh);
    });

    testWidgets("the kept rows follow a rule's comparison: a reminder that "
        'loses its "at least" rule draws what a fresh editor on that rule '
        'draws', (tester) async {
      final robot = CheckEditorRobot(tester);
      final initial = withRules([
        cardio5,
      ]).copyWith(period: TargetPeriod.week, enabled: true);
      await robot.show(
        initial: initial.copyWith(rules: const [atMost]),
        input: input,
        surface: const Size(360, 780),
      );
      final fresh = keptOf(tester, robot);
      expect(fresh.$3, 'No "at least" rule');

      await robot.show(
        initial: initial,
        input: input,
        surface: const Size(360, 780),
      );
      expect(keptOf(tester, robot), isNot(fresh));
      await robot.tapRule(0);
      await CheckRuleRobot(tester).atMost();
      await CheckRuleRobot(tester).done();
      expect(keptOf(tester, robot), fresh);
    });

    testWidgets('a reminder that was set is never taken for one never set '
        'when Every clamps the draft to the default: the sheet shows its own '
        'time and a switch-on keeps it; one truly never set still shows and '
        'takes its seed (EG)', (tester) async {
      final robot = CheckEditorRobot(tester);
      final notices = CheckNoticeRobot(tester);
      // The review's probe: off, 3 days before at the default time, under
      // Week — under Day the draft clamps it to `const CheckNotice()`.
      const set = CheckNotice(offset: 3);
      var outcome = await robot.show(
        initial: withRules([
          cardio5,
        ]).copyWith(period: TargetPeriod.week, reminder: set),
        input: input,
      );
      await robot.pickPeriod(TargetPeriod.day);
      await robot.tapReminder();
      expect(robot.noticeSheet.reminder, const CheckNotice());
      String reminderTime() =>
          notices.picker(SemanticsIds.checkNoticeReminderTime).value!;
      expect(reminderTime(), robot.time(set.minute));
      await notices.tapReminder();
      expect(reminderTime(), robot.time(set.minute));
      await notices.done();
      await robot.pickPeriod(TargetPeriod.week);
      await robot.save();
      expect(outcome.saved!.reminder, set.copyWith(on: true));

      outcome = await robot.show(
        initial: withRules([
          cardio5,
        ]).copyWith(period: TargetPeriod.day, reminder: const CheckNotice()),
        input: input,
      );
      await robot.tapReminder();
      expect(reminderTime(), robot.time(CheckMetrics.reminderSeedMinute));
      await notices.tapReminder();
      await notices.done();
      await robot.save();
      expect(
        outcome.saved!.reminder,
        CheckNotice.reminderSeed(TargetPeriod.day),
      );
    });

    testWidgets('the two rows are built once per set of strings: the same '
        'widgets while the keyboard slides, new ones with a new value', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([
          cardio5,
        ]).copyWith(result: const CheckNotice(on: true)),
        input: input,
      );
      List<Widget> slots() => [
        for (final id in [
          SemanticsIds.checkEditorResult,
          SemanticsIds.checkEditorReminder,
        ])
          tester.widget(robot.slotOf(id)),
      ];
      final before = slots();
      addTearDown(tester.view.resetViewInsets);
      for (final inset in [120.0, 300.0]) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: inset * tester.view.devicePixelRatio,
        );
        await tester.pump();
        final during = slots();
        expect(during[0], same(before[0]), reason: 'Result at $inset');
        expect(during[1], same(before[1]), reason: 'Reminder at $inset');
      }
      tester.view.resetViewInsets();
      await tester.pump();
      final notices = CheckNoticeRobot(tester);
      await robot.tapResult();
      await notices.tapResult();
      await notices.done();
      expect(robot.noticeValue(SemanticsIds.checkEditorResult), 'Off');
      expect(slots()[0], isNot(same(before[0])));
    });

    // The review's mutation left the strings sized over out of the key: a
    // clock flipped under the open editor changes those and nothing drawn.
    testWidgets('the kept rows follow a clock flipped under the open editor: '
        'with both notices off, en at 1.3 on 360 × 780, 92 → 66 → 92, each '
        "time a fresh editor's", (tester) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final robot = CheckEditorRobot(tester);
      Future<void> open({required bool use24Hour}) {
        tester.platformDispatcher.alwaysUse24HourFormatTestValue = use24Hour;
        return robot.show(
          initial: withRules([cardio5]).copyWith(
            result: const CheckNotice(),
            reminder: const CheckNotice(),
            enabled: true,
          ),
          input: input,
          textScale: 1.3,
          surface: const Size(360, 780),
        );
      }

      // The setter fires no callback of its own.
      Future<void> flip({required bool use24Hour}) async {
        tester.platformDispatcher.alwaysUse24HourFormatTestValue = use24Hour;
        tester.platformDispatcher.onMetricsChanged?.call();
        await tester.pumpAndSettle();
      }

      await open(use24Hour: true);
      final fresh24 = keptOf(tester, robot);
      expect(rowsOf(tester, robot).result, 66);
      await open(use24Hour: false);
      final fresh12 = keptOf(tester, robot);
      expect(rowsOf(tester, robot).result, 92);

      await flip(use24Hour: true);
      expect(keptOf(tester, robot), fresh24);
      await flip(use24Hour: false);
      expect(keptOf(tester, robot), fresh12);
    });

    // The review's failing cell (EP): "Am Tag danach · 20:00" has fewer
    // characters than the three values the rows were sized over by length,
    // and is wider than they are: it wrapped, and the Result row grew under
    // the thumb.
    for (final use24Hour in [true, false]) {
      testWidgets('de at 1.5 on 360 × 780, ${use24Hour ? 24 : 12}-hour clock, '
          'under Month: the notices off, the Result on the last day and on '
          'the day after at 20:00 — both rows one height, Delete unmoved '
          '(EP)', (tester) async {
        final robot = CheckEditorRobot(tester);
        final notices = CheckNoticeRobot(tester);
        await robot.show(
          initial: stored.copyWith(
            result: const CheckNotice(),
            reminder: const CheckNotice(),
            enabled: true,
          ),
          input: input,
          locale: const Locale('de'),
          textScale: 1.5,
          surface: const Size(360, 780),
          use24Hour: use24Hour,
        );
        final labels = CheckLabels.fromCatalogue(
          lookupAppLocalizations(const Locale('de')),
        );
        String result(int offset) => CheckEditorRobot.plain(
          labels.resultValue(
            CheckNotice(on: true, offset: offset),
            TargetPeriod.month,
            weekStart: input.weekStart.weekday,
            time: robot.time(CheckMetrics.resultSeedMinute),
          ),
        );
        final first = groupOf(tester, robot);
        final rows = rowsOf(tester, robot);
        expect(rows.reminder, rows.result, reason: 'off');
        expect(robot.hasDelete, isTrue);

        await robot.tapResult();
        await notices.tapResult();
        await notices.done();
        expect(robot.noticeValue(SemanticsIds.checkEditorResult), result(0));
        expect(groupOf(tester, robot), first, reason: result(0));

        await robot.tapResult();
        await notices.pickWhen(CheckNotice.maxResultOffset);
        await notices.done();
        expect(
          robot.noticeValue(SemanticsIds.checkEditorResult),
          result(CheckNotice.maxResultOffset),
        );
        expect(
          groupOf(tester, robot),
          first,
          reason: result(CheckNotice.maxResultOffset),
        );
      });
    }

    /// Every value the Result and the Reminder rows can show under [input]:
    /// every period, every offset each allows, every hour at :00 and at :59,
    /// on the open sheet's own clock.
    Set<String> everyNoticeValue(CheckEditorRobot robot, Locale locale) {
      final labels = CheckLabels.fromCatalogue(lookupAppLocalizations(locale));
      final weekStart = input.weekStart.weekday;
      final values = <String>{};
      for (var hour = 0; hour < Duration.hoursPerDay; hour++) {
        for (final minute in [0, Duration.minutesPerHour - 1]) {
          final time = robot.time(hour * Duration.minutesPerHour + minute);
          for (final period in TargetPeriod.values) {
            for (
              var offset = 0;
              offset <= CheckNotice.maxResultOffset;
              offset++
            ) {
              values.add(
                labels.resultValue(
                  CheckNotice(on: true, offset: offset),
                  period,
                  weekStart: weekStart,
                  time: time,
                ),
              );
            }
            final most = CheckNotice.maxReminderOffset(period);
            for (var offset = 0; offset <= most; offset++) {
              values.add(
                labels.reminderValue(
                  CheckNotice(on: true, offset: offset),
                  period,
                  weekStart: weekStart,
                  time: time,
                  canRemind: true,
                ),
              );
            }
          }
        }
      }
      return values;
    }

    /// The values of [values] that would stand the open editor's notice row
    /// [id] taller than its slot reserves. Each is laid out as the live row
    /// lays out its value — that paragraph's style, scale, line cap and
    /// width — and not as a pumped row, so the sweep costs seconds: stacked,
    /// the row grows by what its value grows; beside, a value that would
    /// drop under the label grows it.
    List<String> tallerThanReserved(
      WidgetTester tester,
      CheckEditorRobot robot,
      AppLocalizations l10n,
      String id,
      Iterable<String> values,
    ) {
      final live = robot.pickerOf(id);
      RenderParagraph paragraph(Finder row, String text) =>
          tester.renderObject<RenderParagraph>(
            find.descendant(of: row, matching: find.text(text)),
          );
      final value = paragraph(live, l10n.calendarCheckNoticeOff);
      final width = value.constraints.maxWidth;
      final reserved = tester.getSize(robot.slotOf(id)).height;
      final rest = tester.getSize(live).height - value.size.height;
      final stacked = robot.stacked(id);
      var labelWidth = 0.0;
      for (final (row, label) in [
        (SemanticsIds.checkEditorResult, l10n.calendarCheckResult),
        (SemanticsIds.checkEditorReminder, l10n.calendarCheckReminder),
      ]) {
        labelWidth = math.max(
          labelWidth,
          math.min(
            paragraph(
              robot.pickerOf(row),
              label,
            ).getMaxIntrinsicWidth(double.infinity),
            width,
          ),
        );
      }
      final taller = <String>[];
      for (final text in values) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: value.text.style),
          textDirection: value.textDirection,
          textScaler: value.textScaler,
          maxLines: value.maxLines,
          locale: value.locale,
          strutStyle: value.strutStyle,
          textHeightBehavior: value.textHeightBehavior,
          textWidthBasis: value.textWidthBasis,
        )..layout(maxWidth: width);
        final grows = stacked
            ? rest + painter.height - reserved > precisionErrorTolerance
            : labelWidth +
                      FormMetrics.gap +
                      math.min(painter.maxIntrinsicWidth, width) -
                      width >
                  precisionErrorTolerance;
        painter.dispose();
        if (grows) taller.add(text);
      }
      return taller;
    }

    // EJ's claim made durable (EP): whatever the notice sheet makes, no
    // value stands taller than the row the editor reserved for it — on the
    // two phones, and on a 320-wide one below the app's sizes.
    for (final phone in const [
      Size(320, 640),
      Size(360, 780),
      Size(412, 915),
    ]) {
      for (final scale in [1.0, 1.3, 1.5, 2.0]) {
        testWidgets('${phone.width.round()} wide at $scale, en, de and ro, '
            'both clocks: no value the notice sheet can make stands taller '
            'than the reserved rows (EP)', (tester) async {
          final robot = CheckEditorRobot(tester);
          for (final locale in const [
            Locale('en'),
            Locale('de'),
            Locale('ro'),
          ]) {
            final l10n = lookupAppLocalizations(locale);
            for (final use24Hour in [true, false]) {
              await robot.show(
                initial: withRules([cardio5]).copyWith(
                  period: TargetPeriod.month,
                  result: const CheckNotice(),
                  reminder: const CheckNotice(),
                  enabled: true,
                ),
                input: input,
                locale: locale,
                textScale: scale,
                surface: phone,
                use24Hour: use24Hour,
              );
              final values = everyNoticeValue(robot, locale);
              for (final id in [
                SemanticsIds.checkEditorResult,
                SemanticsIds.checkEditorReminder,
              ]) {
                expect(
                  tallerThanReserved(tester, robot, l10n, id, values),
                  isEmpty,
                  reason:
                      '$locale, ${use24Hour ? 24 : 12}-hour, $id: '
                      '${rowsOf(tester, robot)}',
                );
              }
            }
          }
        });
      }
    }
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

  group('a held control says why', () {
    SemanticsData matchNode(WidgetTester tester) => find.semantics
        .byPredicate(
          (node) =>
              !node.isMergedIntoParent &&
              node.getSemanticsData().identifier ==
                  SemanticsIds.checkEditorMatch,
        )
        .evaluate()
        .single
        .getSemanticsData();

    testWidgets('Save: no rule, then the first rule\'s problem; nothing '
        'while it may save', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(input: input);
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, 'Add a rule first');

      await robot.show(
        initial: withRules([cardio5, running10Days]),
        input: input,
      );
      expect(robot.canSave, isTrue);
      expect(robot.saveHint, isEmpty);
      await robot.pickPeriod(TargetPeriod.week);
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, 'A week has only 7 days');

      await robot.show(
        initial: withRules([
          const CheckRule(categoryIds: {'gone'}, target: 5),
          running10Days,
        ]),
        input: input,
      );
      await robot.pickPeriod(TargetPeriod.week);
      expect(robot.saveHint, 'Needs a category', reason: 'the first rule');
    });

    testWidgets('Kept when: disabled under two rules, it says what it needs '
        'on its one node; with two, nothing', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: withRules([cardio5]), input: input);
      var node = matchNode(tester);
      expect(node.hint, 'Needs two rules');
      expect(node.label, contains('Kept when'));
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);

      await robot.show(initial: stored, input: input);
      node = matchNode(tester);
      expect(node.hint, isEmpty);
      expect(node.flagsCollection.isEnabled, isNot(Tristate.isFalse));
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
        'repeats': of(robot.slotOf(SemanticsIds.checkEditorPeriod)),
        'counts from': of(robot.slotOf(SemanticsIds.checkEditorStart)),
        'until': of(robot.slotOf(SemanticsIds.checkEditorUntil)),
        'read-back': of(robot.readBackSlot),
        'notifications': of(labels.at(2)),
        'result': of(robot.slotOf(SemanticsIds.checkEditorResult)),
        'reminder': of(robot.slotOf(SemanticsIds.checkEditorReminder)),
      };
    }

    // As built, per part (the spec's §2.4 and §9.1). "The first event" is
    // drawn under its label from en 1.3 on a 360 phone, so Counts from is
    // the stacked 66 there; Result and Reminder stand stacked on a 360
    // phone whatever their notices say (EE), and at en 1.3 on a 12-hour
    // clock they keep two lines for "20 days before · 10:00 AM" (EJ).
    // Repeats stacks from en 1.3 for its whole phrases, and the read-back
    // reserves 2 and 3 lines (timeframes.md §2, N and F).
    const built = {
      'new 1.0':
          'handle 22.0, header 48.0, name 56.0, rules 20.0, add 48.0, '
          'kept when 48.0, period 20.0, repeats 48.0, counts from 48.0, '
          'until 48.0, read-back 44.0, '
          'notifications 20.0, result 54.0, reminder 54.0',
      'new 1.3':
          'handle 22.0, header 48.0, name 57.0, rules 24.0, add 48.0, '
          'kept when 48.0, period 24.0, repeats 66.0, counts from 66.0, '
          'until 48.0, read-back 77.0, '
          'notifications 24.0, result 92.0, reminder 92.0',
      'three rules 1.0':
          'handle 22.0, header 48.0, name 56.0, rules 20.0, rule 0 62.0, '
          'rule 1 62.0, rule 2 62.0, add 48.0, kept when 48.0, period 20.0, '
          'repeats 48.0, counts from 48.0, until 48.0, read-back 44.0, '
          'notifications 20.0, result 54.0, reminder 54.0',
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
        // The rows of four groups with their hairlines, the Period
        // read-back, three group gaps, and Delete's gap and row while
        // editing.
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
        final hairlines = parts.length - 2 - 8;
        final delete = form == 'new'
            ? 0.0
            : RowMetrics.groupGap + FormMetrics.rowMinHeight;
        expect(
          column.height,
          moreOrLessEquals(
            rows +
                hairlines * RowMetrics.dividerThickness +
                3 * RowMetrics.groupGap +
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
        // Three rules with the notices and Delete scroll, as the spec's
        // content of 783 dp in a 647.6 box does (§9.1); a new check still
        // fits at 1.0 with Until and the read-back, and scrolls at 1.3.
        if (form == 'new' && scale == 1.0) {
          expect(position.maxScrollExtent, 0, reason: 'it fits the box');
        }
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
            // Within the form, not the screen: a phrase shorter than the
            // Repeats slot sits centred in it, and the robot scrolls its
            // row's own top into view (timeframes.md §2).
            below.add(
              tester.getRect(robot.slotOf(id)).bottom -
                  tester.getRect(robot.formColumn).top,
            );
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

  group('reserved caption lines', () {
    testWidgets('a rule that counts times but keeps a pattern from another '
        'measure reserves no lines for the pattern running out', (
      tester,
    ) async {
      const pattern = CheckNumber(mode: CheckNumberMode.pattern, key: r'\d+');
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([
          cardio5.copyWith(number: pattern),
          cardio5,
          cardio5.copyWith(measure: CheckMeasure.number, number: pattern),
        ]),
        input: input,
        textScale: 2.0,
        surface: const Size(360, 780),
      );
      expect(robot.rule(0).captionLines, robot.rule(1).captionLines);
      expect(
        robot.rule(2).captionLines,
        greaterThan(robot.rule(1).captionLines!),
        reason: 'a number rule does reserve them',
      );
    });
  });

  group('the name row', () {
    const phone = Size(360, 780);
    // A rule whose derived name runs past one line on a 360 phone.
    final long = withRules([
      const CheckRule(
        categoryIds: {'cardio', 'running', 'swim'},
        target: 5,
        contains: 'legs and core',
      ),
    ]).copyWith(name: '');

    for (final (locale, scale) in [
      ('en', 1.0),
      ('en', 1.3),
      ('en', 2.0),
      ('de', 2.0),
    ]) {
      testWidgets('$locale at $scale: as tall empty, its hint one line, as '
          'with a one-line name typed; a cleared name moves no rule', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: long,
          input: input,
          locale: Locale(locale),
          textScale: scale,
          surface: phone,
        );
        final row = find.descendant(
          of: find.byType(CalendarCheckEditorSheet),
          matching: find.byType(FormTitleRow),
        );
        final hint = tester.widget<FormTitleRow>(row).hint;
        final drawn = tester.widget<Text>(
          find.descendant(of: row, matching: find.text(hint)),
        );
        expect(drawn.maxLines, 1);
        expect(drawn.overflow, TextOverflow.ellipsis);
        final named = tester
            .getSemantics(robot.byId(SemanticsIds.checkEditorName))
            .getSemanticsData();
        expect(
          '${named.label} ${named.hint}',
          contains(hint),
          reason: 'the accessible name is the whole derived name',
        );
        final empty = tester.getSize(row).height;
        final ruleTop = tester.getRect(robot.ruleFinder(0)).top;

        await robot.typeName('Gym');
        expect(tester.getSize(row).height, empty);
        expect(tester.getRect(robot.ruleFinder(0)).top, ruleTop);
        await robot.typeName('');
        expect(tester.getSize(row).height, empty);
        expect(tester.getRect(robot.ruleFinder(0)).top, ruleTop);
        handle.dispose();
      });
    }
  });

  group('behaviours the review pinned', () {
    const phone = Size(360, 780);
    const slow = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d).*x|(\d)',
    );

    /// Spends [slow] for the session (AW), as the rule sheet's preview can.
    void spend() {
      final reader = CheckNumberReader.of(slow);
      for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
        reader.read('${'1' * 1000}$i');
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
    }

    testWidgets('a name typed and restored is a clean form: Save returns '
        'null and ✕ leaves without asking', (tester) async {
      final robot = CheckEditorRobot(tester);
      var outcome = await robot.show(initial: stored, input: input);
      await robot.typeName('Gym days');
      await robot.typeName('Gym');
      await robot.save();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);

      outcome = await robot.show(initial: stored, input: input);
      await robot.typeName('Gym days');
      await robot.typeName('Gym');
      await robot.close();
      expect(robot.isAskingToDiscard, isFalse);
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('the rule sheet opens with the period now chosen', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      await robot.pickPeriod(TargetPeriod.week);
      await robot.tapRule(0);
      expect(robot.ruleSheet.period, TargetPeriod.week);
      await CheckRuleRobot(tester).close();
      await robot.tapAddRule();
      expect(robot.ruleSheet.period, TargetPeriod.week);
      await CheckRuleRobot(tester).close();
    });

    testWidgets('a rule row and Add rule called twice before a frame open '
        'one rule sheet', (tester) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      for (final open in [robot.rule(0).onTap!, robot.addRule.onTap!]) {
        open();
        open();
        await tester.pumpAndSettle();
        expect(find.byType(CalendarCheckRuleSheet), findsOneWidget);
        await CheckRuleRobot(tester).close();
        expect(robot.ruleSheetOpen, isFalse);
        expect(robot.isOpen, isTrue);
      }
    });

    testWidgets('✕ pressed twice in one frame on a dirty form asks once', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.typeName('Gym days');
      final close = tester
          .widget<IconButton>(
            find.descendant(
              of: find.byType(CalendarCheckEditorSheet),
              matching: find.widgetWithIcon(IconButton, Icons.close_rounded),
            ),
          )
          .onPressed!;
      close();
      close();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await robot.discard();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
      expect(find.text('open check'), findsOneWidget);
    });

    testWidgets('Save pressed twice in one frame pops once', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(initial: stored, input: input);
      await robot.typeName('Gym days');
      final save = tester
          .widget<TextButton>(
            find.descendant(
              of: robot.byId(SemanticsIds.checkEditorSave),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed!;
      save();
      save();
      await tester.pumpAndSettle();
      expect(outcome.saved, stored.copyWith(name: 'Gym days'));
      expect(
        find.text('open check'),
        findsOneWidget,
        reason: 'the page under the sheet stays',
      );
    });

    testWidgets('with the name focused, a rule, the date picker and Delete '
        'each drop the focus, and it stays dropped when they close', (
      tester,
    ) async {
      final robot = CheckEditorRobot(tester);
      await robot.show(initial: stored, input: input);
      Future<void> focusName() async {
        await tester.showKeyboard(
          find.descendant(
            of: find.byType(CalendarCheckEditorSheet),
            matching: find.byType(EditableText),
          ),
        );
        await tester.pumpAndSettle();
        expect(robot.nameFocused, isTrue);
      }

      await focusName();
      await robot.tapRule(0);
      expect(robot.ruleSheetOpen, isTrue);
      expect(robot.nameFocused, isFalse, reason: 'a rule');
      await CheckRuleRobot(tester).close();
      expect(robot.nameFocused, isFalse, reason: 'a rule closed');

      await focusName();
      await robot.pickStart(CheckStart.date);
      expect(robot.datePickerOpen, isTrue);
      expect(robot.nameFocused, isFalse, reason: 'the date picker');
      await robot.cancelDatePicker();
      expect(robot.nameFocused, isFalse, reason: 'the date picker closed');

      await focusName();
      await robot.delete(confirm: false);
      expect(robot.isOpen, isTrue);
      expect(robot.nameFocused, isFalse, reason: 'Delete answered');
    });

    testWidgets('a pattern spent this session shows on its rule, and Save is '
        'held saying why', (tester) async {
      spend();
      final robot = CheckEditorRobot(tester);
      await robot.show(
        initial: withRules([
          const CheckRule(
            categoryIds: {'cardio'},
            measure: CheckMeasure.number,
            target: 5,
            number: slow,
          ),
        ]),
        input: input,
      );
      const words = 'This pattern takes too long on your events';
      expect(CheckEditorRobot.plain(robot.rule(0).caption!), words);
      expect(robot.ruleGlyph(0)?.icon, Icons.warning_amber_rounded);
      expect(robot.canSave, isFalse);
      expect(robot.saveHint, words);
    });

    testWidgets('a stored start day older than the picker\'s first day opens '
        'it without an error; a cancel keeps the day', (tester) async {
      final robot = CheckEditorRobot(tester);
      final outcome = await robot.show(
        initial: stored.copyWith(startDay: day(2015, 6, 1)),
        input: input,
      );
      await robot.pickStart(CheckStart.date);
      expect(tester.takeException(), isNull);
      expect(robot.datePickerOpen, isTrue);
      await robot.cancelDatePicker();
      expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Jun 1, 2015');
      await robot.save();
      expect(outcome.returned, isTrue);
      expect(outcome.result, isNull);
    });

    testWidgets('a text scale and a locale changed under the open sheet '
        're-measure the rows: no overflow, no stale caption lines', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final robot = CheckEditorRobot(tester);
      final initial = withRules([running10Days, cardio5]);
      void platform(String locale, double scale) {
        tester.platformDispatcher.localesTestValue = [Locale(locale)];
        tester.platformDispatcher.textScaleFactorTestValue = scale;
      }

      List<(double, int?)> rows() => [
        for (var i = 0; i < robot.ruleCount; i++)
          (
            tester.getSize(robot.ruleFinder(i)).height,
            robot.rule(i).captionLines,
          ),
      ];

      platform('de', 2.0);
      await robot.show(
        initial: initial,
        input: input,
        locale: null,
        surface: phone,
      );
      final fresh = rows();

      platform('en', 1.0);
      await robot.show(
        initial: initial,
        input: input,
        locale: null,
        surface: phone,
      );
      expect(rows(), isNot(fresh));
      final errors = await layoutErrorsDuring(() async {
        platform('de', 2.0);
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty);
      expect(find.text('Check bearbeiten'), findsOneWidget);
      expect(rows(), fresh);
      // The refusal's lines were measured in the new language and scale.
      await robot.pickPeriod(TargetPeriod.week);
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
    });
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
        (SemanticsIds.checkEditorPeriod, 'Repeats'),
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
        ('en', 'Edit check', 'RULES', 'Every month'),
        ('de', 'Check bearbeiten', 'REGELN', 'Jeden Monat'),
        ('ro', 'Editează verificarea', 'REGULI', 'În fiecare lună'),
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
      for (final text in ['Ergebnis', 'Erinnerung', 'Am Tag danach']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.textContaining(text).first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      }
    });
  });

  group('custom timeframes (record §11.3.7, timeframes.md §2)', () {
    final labels = CheckLabels.fromCatalogue(en);
    String plain(String text) => CheckEditorRobot.plain(text);

    /// A weekly check with one times rule from its first event, copied into
    /// a new check: Save hands it back untouched.
    final weekly = CalendarCheck(
      id: 'w1',
      rules: const [cardio5],
      createdAt: today,
    );

    /// A stored check of every 2 weeks from its first event, counted from
    /// June 1.
    final fortnightly = CalendarCheck(
      id: 'f1',
      name: 'Swim',
      rules: const [cardio5],
      every: 2,
      startDay: day(2026, 6, 1),
      createdAt: day(2026, 1, 5),
    );

    int versionOf(CalendarCheck check) =>
        (jsonDecode(check.encodePayload()) as Map<String, Object?>)['v']!
            as int;

    group('Repeats', () {
      testWidgets('the menu: four units, a divider, Custom… and Doesn\'t '
          'repeat; the tick follows the shape', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(template: weekly, input: input);
        expect(robot.menuRow(SemanticsIds.checkEditorPeriod).label, 'Repeats');
        Future<String> ticked() async {
          await robot.openMenu(SemanticsIds.checkEditorPeriod);
          final names = [
            for (final name in [
              'day',
              'week',
              'month',
              'year',
              'custom',
              'once',
            ])
              if (robot
                  .menuItem(SemanticsIds.checkEditorPeriodItem(name))
                  .checked)
                name,
          ];
          expect(find.byType(PopupMenuDivider), findsOneWidget);
          expect(
            tester.getRect(find.byType(PopupMenuDivider)).top,
            greaterThanOrEqualTo(
              tester
                  .getRect(
                    find.bySemanticsIdentifier(
                      SemanticsIds.checkEditorPeriodItem('year'),
                    ),
                  )
                  .bottom,
            ),
          );
          await robot.dismissMenu();
          return names.single;
        }

        expect(await ticked(), 'week');
        expect(find.text('Custom…'), findsNothing, reason: 'menu closed');
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every 2 weeks');
        expect(await ticked(), 'custom');
        await robot.pickRepeats('once');
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), "Doesn't repeat");
        expect(await ticked(), 'once');
      });

      testWidgets('a unit stores that unit once, repeating, no day or end, '
          'and encodes as version 1', (tester) async {
        final robot = CheckEditorRobot(tester);
        for (final unit in TargetPeriod.values) {
          final outcome = await robot.show(template: weekly, input: input);
          await robot.pickRepeats(unit.name);
          expect(
            robot.valueOf(SemanticsIds.checkEditorPeriod),
            plain(labels.repeatEvery(1, unit)),
          );
          await robot.save();
          final saved = outcome.saved!;
          expect(
            (
              saved.period,
              saved.every,
              saved.once,
              saved.startDay,
              saved.endDay,
            ),
            (unit, 1, false, null, null),
            reason: unit.name,
          );
          expect(versionOf(saved), 1, reason: unit.name);
        }
      });

      testWidgets('Custom… every 2 weeks from the first event stores today '
          'as the day it counts from, reads this period, and is version 2', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(template: weekly, input: input);
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'The first event');
        // Today is Friday Dec 4: two weeks from the week of Nov 30.
        expect(
          robot.readBack,
          plain(
            labels.periodSpanReadBack(
              day(2026, 11, 30),
              day(2026, 12, 13),
              today: today,
            ),
          ),
        );
        await robot.save();
        final saved = outcome.saved!;
        expect(
          (saved.period, saved.every, saved.once, saved.start, saved.startDay),
          (TargetPeriod.week, 2, false, CheckStart.firstEvent, today),
        );
        expect(saved.endDay, isNull);
        expect(versionOf(saved), 2);
      });

      testWidgets('Custom… seeds 2 of the unit shown, else the check\'s own '
          'count; a cancel keeps; a count of 1 is the unit\'s own row', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final length = CheckLengthRobot(tester);
        await robot.show(
          template: weekly.copyWith(period: TargetPeriod.month),
          input: input,
        );
        await robot.pickRepeats('custom');
        expect((length.count, length.unit), ('2', 'Months'));
        expect(length.sheet.form, CheckLengthForm.every);
        await length.close();
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every month');

        await robot.repeatEvery(3, TargetPeriod.month);
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every 3 months');
        await robot.pickRepeats('custom');
        expect((length.count, length.unit), ('3', 'Months'));
        await length.type('1');
        await length.done();
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every month');
      });

      testWidgets('a "this period" start that arrives at a custom length '
          'becomes a date start: today new, the day it was made stored', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        var outcome = await robot.show(template: weekly, input: input);
        await robot.pickStart(CheckStart.created);
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');
        await robot.save();
        expect(
          (outcome.saved!.start, outcome.saved!.startDay),
          (CheckStart.date, today),
        );

        // Made at noon on Jan 5: its local day is Jan 5 in every zone.
        final made = CalendarCheck(
          id: 'm1',
          rules: const [cardio5],
          period: TargetPeriod.month,
          start: CheckStart.created,
          createdAt: DateTime.utc(2026, 1, 5, 12),
        );
        outcome = await robot.show(initial: made, input: input);
        await robot.repeatEvery(2, TargetPeriod.month);
        await robot.save();
        expect(
          (outcome.saved!.start, outcome.saved!.startDay),
          (CheckStart.date, day(2026, 1, 5)),
        );
      });

      testWidgets('the length sheet reads the periods Save will store: the '
          'stored blocks on the stored length, today\'s on another', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final length = CheckLengthRobot(tester);
        String span(DateTime start, DateTime end) =>
            plain(labels.periodSpanReadBack(start, end, today: today));
        // Fortnights from June 8 hold today (Friday Dec 4) in Nov 23 – Dec
        // 6; from today's own week they would be Nov 30 – Dec 13.
        final shifted = fortnightly.copyWith(startDay: day(2026, 6, 8));
        final outcome = await robot.show(initial: shifted, input: input);
        await robot.pickRepeats('custom');
        expect(length.readBack, span(day(2026, 11, 23), day(2026, 12, 6)));
        await length.type('3');
        expect(length.readBack, span(day(2026, 11, 30), day(2026, 12, 20)));
        await length.type('2');
        final said = length.readBack;
        expect(said, span(day(2026, 11, 23), day(2026, 12, 6)));
        await length.done();
        expect(robot.readBack, said);
        await robot.save();
        expect(outcome.result, isNull, reason: 'the stored length, unchanged');

        // A start "when it was made" counts from that day, Jan 5, a Monday.
        final made = CalendarCheck(
          id: 'm1',
          rules: const [cardio5],
          start: CheckStart.created,
          createdAt: DateTime.utc(2026, 1, 5, 12),
        );
        await robot.show(initial: made, input: input);
        await robot.pickRepeats('custom');
        final fromJan5 = length.readBack;
        expect(fromJan5, span(day(2026, 11, 23), day(2026, 12, 6)));
        await length.done();
        expect(robot.readBack, fromJan5);
      });

      testWidgets('a date ahead made the first event: the length sheet reads '
          'the period holding today, as the form does after Done', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final length = CheckLengthRobot(tester);
        String span(DateTime start, DateTime end) =>
            plain(labels.periodSpanReadBack(start, end, today: today));
        // Fortnights from Monday Jan 4, 2027 hold today in Nov 23 – Dec 6;
        // as a first day it would read "The first period: Jan 4 – 17".
        final ahead = fortnightly.copyWith(
          start: CheckStart.date,
          startDay: day(2027, 1, 4),
        );
        await robot.show(initial: ahead, input: input);
        await robot.pickStart(CheckStart.firstEvent);
        await robot.pickRepeats('custom');
        final said = length.readBack;
        expect(said, span(day(2026, 11, 23), day(2026, 12, 6)));
        await length.done();
        expect(robot.readBack, said);
      });

      testWidgets('a start "when it was made" comes back with a calendar '
          'repeat; a choice in Counts from meanwhile keeps the date', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final made = CalendarCheck(
          id: 'm1',
          rules: const [cardio5],
          start: CheckStart.created,
          createdAt: DateTime.utc(2026, 1, 5, 12),
        );
        var outcome = await robot.show(initial: made, input: input);
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Jan 5, 2026');
        await robot.pickRepeats('week');
        expect(
          robot.valueOf(SemanticsIds.checkEditorStart),
          'When it was made',
        );
        await robot.close();
        expect(robot.isAskingToDiscard, isFalse, reason: 'a clean form');
        expect(outcome.result, isNull);
        outcome = await robot.show(initial: made, input: input);
        await robot.repeatEvery(2, TargetPeriod.week);
        await robot.pickRepeats('week');
        await robot.save();
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull, reason: 'Save hands back nothing');

        // A new check's "This week", through a custom length and through
        // Doesn't repeat.
        await robot.show(template: weekly, input: input);
        await robot.pickStart(CheckStart.created);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'This week');
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');
        await robot.pickRepeats('week');
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'This week');
        await robot.pickRepeats('once');
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');
        await robot.pickRepeats('month');
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'This month');

        // Chosen in Counts from under the custom length: the user's date.
        outcome = await robot.show(template: weekly, input: input);
        await robot.pickStart(CheckStart.created);
        await robot.repeatEvery(2, TargetPeriod.week);
        await robot.pickStart(CheckStart.created);
        await robot.pickRepeats('week');
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');
        await robot.save();
        expect(
          (outcome.saved!.start, outcome.saved!.startDay),
          (CheckStart.date, today),
        );
      });

      testWidgets('a stored custom length keeps its day for the first event; '
          'a changed one counts from today; taken back, it is clean', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        var outcome = await robot.show(initial: fortnightly, input: input);
        expect(robot.valueOf(SemanticsIds.checkEditorPeriod), 'Every 2 weeks');
        await robot.typeName('Swim more');
        await robot.save();
        expect(outcome.saved!.startDay, day(2026, 6, 1));

        outcome = await robot.show(initial: fortnightly, input: input);
        await robot.repeatEvery(3, TargetPeriod.week);
        await robot.save();
        expect((outcome.saved!.every, outcome.saved!.startDay), (3, today));

        outcome = await robot.show(initial: fortnightly, input: input);
        await robot.repeatEvery(3, TargetPeriod.week);
        await robot.repeatEvery(2, TargetPeriod.week);
        await robot.close();
        expect(robot.isAskingToDiscard, isFalse, reason: 'a clean form');
        expect(outcome.result, isNull);
      });

      testWidgets('set back to a calendar repeat, a first-event check stores '
          'no day and encodes as version 1 again', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(initial: fortnightly, input: input);
        await robot.pickRepeats('week');
        await robot.save();
        final saved = outcome.saved!;
        expect((saved.every, saved.startDay), (1, null));
        expect(versionOf(saved), 1);
        expect(
          saved.encodePayload(),
          CalendarCheck(
            id: saved.id,
            name: saved.name,
            rules: saved.rules,
            createdAt: saved.createdAt,
          ).encodePayload(),
        );
      });
    });

    group('Counts from', () {
      testWidgets('"Now" under a custom length and "Today" under a one-time '
          'check store a date start on today', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(template: weekly, input: input);
        await robot.repeatEvery(2, TargetPeriod.week);
        await robot.openMenu(SemanticsIds.checkEditorStart);
        expect(
          robot.menuLabel(
            SemanticsIds.checkEditorStartItem(CheckStart.created.name),
          ),
          'Now',
        );
        await robot.dismissMenu();
        await robot.pickStart(CheckStart.created);
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');

        await robot.pickRepeats('once');
        await robot.openMenu(SemanticsIds.checkEditorStart);
        expect(
          robot.menuLabel(
            SemanticsIds.checkEditorStartItem(CheckStart.created.name),
          ),
          'Today',
        );
        final first = robot.menuItem(
          SemanticsIds.checkEditorStartItem(CheckStart.firstEvent.name),
        );
        expect(first.enabled, isFalse, reason: 'dimmed, never dropped');
        await robot.dismissMenu();
        await robot.save();
        expect(
          (outcome.saved!.start, outcome.saved!.startDay),
          (CheckStart.date, today),
        );
      });
    });

    group("Doesn't repeat", () {
      testWidgets('a first-event check takes today and three months; No end '
          'is dimmed; a repeat chosen again keeps both days', (tester) async {
        final robot = CheckEditorRobot(tester);
        var outcome = await robot.show(template: weekly, input: input);
        await robot.pickRepeats('once');
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'Dec 4, 2026');
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'Mar 3, 2027');
        expect(robot.readBack, en.calendarCheckReadOnce(90));
        await robot.openMenu(SemanticsIds.checkEditorUntil);
        expect(
          robot.menuItem(SemanticsIds.checkEditorUntilItem('none')).enabled,
          isFalse,
        );
        await robot.dismissMenu();
        await robot.save();
        var saved = outcome.saved!;
        expect(
          (saved.once, saved.every, saved.start, saved.startDay, saved.endDay),
          (true, 1, CheckStart.date, today, day(2027, 3, 3)),
        );
        expect(versionOf(saved), 2);

        outcome = await robot.show(template: weekly, input: input);
        await robot.pickRepeats('once');
        await robot.pickRepeats('month');
        await robot.save();
        saved = outcome.saved!;
        expect(
          (saved.once, saved.start, saved.startDay, saved.endDay),
          (false, CheckStart.date, today, day(2027, 3, 3)),
        );
      });

      testWidgets('a date start keeps its day; an end kept', (tester) async {
        final robot = CheckEditorRobot(tester);
        var outcome = await robot.show(initial: stored, input: input);
        await robot.pickRepeats('once');
        await robot.save();
        expect(
          (outcome.saved!.startDay, outcome.saved!.endDay),
          (day(2026, 3, 3), day(2026, 6, 2)),
        );

        outcome = await robot.show(
          initial: stored.copyWith(endDay: day(2026, 12, 31)),
          input: input,
        );
        await robot.pickRepeats('once');
        await robot.save();
        expect(outcome.saved!.endDay, day(2026, 12, 31));
      });
    });

    group('Until', () {
      testWidgets('A date… runs the picker from the date start to today and '
          '10 years; the day is stored, read back and ticks A date…', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(initial: stored, input: input);
        await robot.openMenu(SemanticsIds.checkEditorUntil);
        expect(
          robot.menuItem(SemanticsIds.checkEditorUntilItem('none')).checked,
          isTrue,
        );
        await robot.dismissMenu();
        await robot.pickUntil('date');
        expect(robot.datePickerOpen, isTrue);
        expect(
          (robot.datePicker.firstDate, robot.datePicker.lastDate),
          (day(2026, 3, 3), day(2036, 12, 4)),
        );
        await robot.pickDay(day(2026, 12, 30));
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'Dec 30, 2026');
        // A month's last period is December's.
        expect(
          robot.readBack,
          'Each month is kept or missed on its own. The last one ends on '
          'Dec 31, 2026.',
        );
        await robot.openMenu(SemanticsIds.checkEditorUntil);
        expect(
          robot.menuItem(SemanticsIds.checkEditorUntilItem('date')).checked,
          isTrue,
        );
        await robot.dismissMenu();
        await robot.save();
        expect(outcome.saved!.endDay, day(2026, 12, 30));
        expect(versionOf(outcome.saved!), 2);
      });

      testWidgets('without a date start the picker reaches back the history '
          'years; a cancel keeps; No end clears to version 1', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(template: weekly, input: input);
        await robot.pickUntil('date');
        expect(robot.datePicker.firstDate, day(2021, 12, 4));
        await robot.cancelDatePicker();
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'No end');
        await robot.pickUntil('date');
        await robot.pickDay(day(2026, 12, 30));
        // The week holding Wednesday Dec 30 ends on Sunday Jan 3.
        expect(
          robot.readBack,
          'Each week is kept or missed on its own. The last one ends on '
          'Jan 3, 2027.',
        );
        await robot.pickUntil('none');
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'No end');
        await robot.save();
        expect(outcome.saved!.endDay, isNull);
        expect(versionOf(outcome.saved!), 1);
      });

      for (final (start, count, unit, end) in [
        (null, 3, TargetPeriod.month, day(2027, 3, 3)),
        (day(2026, 11, 30), 3, TargetPeriod.month, day(2027, 2, 28)),
        (day(2027, 12, 1), 3, TargetPeriod.month, day(2028, 2, 29)),
        (day(2028, 2, 29), 1, TargetPeriod.year, day(2029, 2, 28)),
        (day(2027, 1, 31), 1, TargetPeriod.month, day(2027, 2, 28)),
        (null, 2, TargetPeriod.week, day(2026, 12, 17)),
      ]) {
        testWidgets('A duration… of $count ${unit.name}s from '
            '${start ?? 'today'} ends $end', (tester) async {
          final robot = CheckEditorRobot(tester);
          final outcome = await robot.show(
            template: start == null
                ? weekly
                : weekly.copyWith(start: CheckStart.date, startDay: start),
            input: input,
          );
          await robot.lastFor(count, unit);
          await robot.save();
          expect(outcome.saved!.endDay, end);
        });
      }

      testWidgets('A duration… opens on 3 months, then on what the two days '
          'make; a cancel keeps the day', (tester) async {
        final robot = CheckEditorRobot(tester);
        final length = CheckLengthRobot(tester);
        await robot.show(template: weekly, input: input);
        await robot.pickUntil('duration');
        expect(length.sheet.form, CheckLengthForm.lasts);
        expect((length.count, length.unit), ('3', 'Months'));
        await length.close();
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'No end');

        await robot.lastFor(2, TargetPeriod.week);
        await robot.pickUntil('duration');
        expect((length.count, length.unit), ('2', 'Weeks'));
        await length.close();
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'Dec 17, 2026');

        await robot.lastFor(10, TargetPeriod.day);
        await robot.pickUntil('duration');
        expect((length.count, length.unit), ('10', 'Days'));
        await length.close();
      });

      testWidgets('an end made by "1 month" from Jan 31 opens as 1 month', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        final length = CheckLengthRobot(tester);
        await robot.show(
          template: weekly.copyWith(
            start: CheckStart.date,
            startDay: day(2027, 1, 31),
          ),
          input: input,
        );
        await robot.lastFor(1, TargetPeriod.month);
        expect(robot.valueOf(SemanticsIds.checkEditorUntil), 'Feb 28, 2027');
        await robot.pickUntil('duration');
        expect((length.count, length.unit), ('1', 'Months'));
        await length.close();
      });

      testWidgets('a duration under a start "when it was made" runs from that '
          'day', (tester) async {
        final robot = CheckEditorRobot(tester);
        final outcome = await robot.show(
          initial: CalendarCheck(
            id: 'm1',
            rules: const [cardio5],
            start: CheckStart.created,
            createdAt: DateTime.utc(2026, 1, 5, 12),
          ),
          input: input,
        );
        await robot.lastFor(1, TargetPeriod.year);
        await robot.save();
        expect(outcome.saved!.endDay, day(2027, 1, 4));
      });
    });

    group('held', () {
      testWidgets('an end before a date start holds Save, its reason in the '
          'read-back in the error colour and in Save\'s hint', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: stored.copyWith(endDay: day(2026, 2, 1)),
          input: input,
        );
        expect(robot.readBack, 'The end is before the start.');
        expect(robot.readBackIsError, isTrue);
        expect(robot.canSave, isFalse);
        expect(robot.saveHint, robot.readBack);
        await robot.pickUntil('none');
        expect(robot.readBackIsError, isFalse);
        expect(robot.canSave, isTrue);
        expect(robot.saveHint, isEmpty);
      });

      testWidgets('a start "when it was made" with a last day before the '
          'period it was made in holds Save; one in that period does not; '
          'the first event never does (FH, FK)', (tester) async {
        final robot = CheckEditorRobot(tester);
        final made = weekly.copyWith(start: CheckStart.created);
        // Three weeks ago, before the week of Monday Nov 30.
        await robot.show(
          template: made.copyWith(endDay: day(2026, 11, 13)),
          input: input,
        );
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'This week');
        expect(robot.readBack, 'The end is before the start.');
        expect(robot.readBackIsError, isTrue);
        expect(robot.canSave, isFalse);
        expect(robot.saveHint, robot.readBack);

        // The Monday of this week, today being Friday.
        await robot.show(
          template: made.copyWith(endDay: day(2026, 11, 30)),
          input: input,
        );
        expect(robot.readBackIsError, isFalse);
        expect(robot.canSave, isTrue);

        await robot.show(
          template: weekly.copyWith(endDay: day(2026, 11, 13)),
          input: input,
        );
        expect(robot.valueOf(SemanticsIds.checkEditorStart), 'The first event');
        expect(robot.readBack, contains('Ended'));
        expect(robot.readBackIsError, isFalse);
        expect(robot.canSave, isTrue);
      });

      testWidgets('a one-time timeframe past 3,660 days holds Save', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: withRules([cardio5]).copyWith(
            once: true,
            startDay: day(2020, 1, 1),
            endDay: day(2030, 12, 31),
          ),
          input: input,
        );
        expect(robot.readBack, 'At most 10 years.');
        expect(robot.readBackIsError, isTrue);
        expect(robot.canSave, isFalse);
        expect(robot.saveHint, robot.readBack);
      });

      testWidgets('a days rule is judged against the shape: 10 days is too '
          'many for a week and fits every 2 weeks', (tester) async {
        final robot = CheckEditorRobot(tester);
        await robot.show(
          initial: withRules([
            running10Days,
          ]).copyWith(period: TargetPeriod.week),
          input: input,
        );
        expect(robot.canSave, isFalse);
        await robot.repeatEvery(2, TargetPeriod.week);
        expect(robot.canSave, isTrue);
        expect(robot.ruleGlyph(0), isNull);
        await robot.tapRule(0);
        expect(
          robot.ruleSheet.period,
          const CheckShape(unit: TargetPeriod.week, every: 2),
        );
        await CheckRuleRobot(tester).close();
      });
    });

    group('carried', () {
      testWidgets('a copy carries every, once and the last day', (
        tester,
      ) async {
        final robot = CheckEditorRobot(tester);
        for (final template in [
          fortnightly.copyWith(endDay: day(2027, 6, 30)),
          withRules([cardio5]).copyWith(
            once: true,
            startDay: day(2026, 12, 1),
            endDay: day(2027, 2, 28),
          ),
        ]) {
          final outcome = await robot.show(template: template, input: input);
          await robot.save();
          final saved = outcome.saved!;
          expect(
            (
              saved.period,
              saved.every,
              saved.once,
              saved.startDay,
              saved.endDay,
            ),
            (
              template.period,
              template.every,
              template.once,
              template.startDay,
              template.endDay,
            ),
          );
        }
      });

      testWidgets('a Save over a stored check lands Repeats, Counts from and '
          'Until each as a unit', (tester) async {
        final robot = CheckEditorRobot(tester);
        final opened = withRules([cardio5]);
        // The store meanwhile: renamed, given an end, made every 2 months.
        final meanwhile = opened.copyWith(
          name: 'Elsewhere',
          endDay: day(2027, 1, 31),
          every: 2,
        );
        Future<CalendarCheck> landed(Future<void> Function() change) async {
          final outcome = await robot.show(initial: opened, input: input);
          await change();
          await robot.save();
          final saved = outcome.result! as CalendarCheckEditorSaved;
          return saved.check.landOn(meanwhile, from: saved.base!);
        }

        var check = await landed(() => robot.repeatEvery(3, TargetPeriod.week));
        expect(
          (check.period, check.every, check.endDay, check.name),
          (TargetPeriod.week, 3, day(2027, 1, 31), 'Elsewhere'),
        );
        expect(check.start, meanwhile.start);

        // The length was made custom elsewhere, so the day it counts from
        // is the store's (FL): a first event chosen here never leaves a
        // custom length without one.
        check = await landed(() => robot.pickStart(CheckStart.firstEvent));
        expect(meanwhile.startDay, isNotNull);
        expect(
          (check.start, check.startDay, check.every, check.endDay),
          (CheckStart.firstEvent, meanwhile.startDay, 2, day(2027, 1, 31)),
        );

        check = await landed(() => robot.lastFor(1, TargetPeriod.year));
        expect(
          (check.endDay, check.every, check.start),
          (day(2027, 3, 2), 2, meanwhile.start),
        );
      });
    });

    group('the Repeats value at large text', () {
      /// Whether a line of [painter] begins anywhere but after a space.
      bool breaksInsideAWord(TextPainter painter, String text) {
        for (final line in painter.computeLineMetrics().skip(1)) {
          final start = painter
              .getPositionForOffset(
                Offset(line.left + 0.5, line.baseline - line.ascent / 2),
              )
              .offset;
          if (start > 0 && text[start - 1] != ' ') return true;
        }
        return false;
      }

      for (final locale in ['de', 'ro']) {
        testWidgets('$locale at 2.0, 360 wide: every unit at 2, 99 and its '
            'ceiling fits the stacked value with no line ending inside a '
            'word, within the lines the row reserves', (tester) async {
          final robot = CheckEditorRobot(tester);
          await robot.show(
            template: weekly,
            input: input,
            locale: Locale(locale),
            textScale: 2.0,
            surface: const Size(360, 780),
          );
          const id = SemanticsIds.checkEditorPeriod;
          expect(robot.stacked(id), isTrue);
          // The value's width as the row lays it out.
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: robot.pickerOf(id),
              matching: find.text(robot.menuRow(id).value),
            ),
          );
          final width = paragraph.constraints.maxWidth;
          final labels = CheckLabels.fromCatalogue(
            lookupAppLocalizations(Locale(locale)),
          );
          (int, bool) layOut(String text) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: paragraph.text.style),
              textDirection: TextDirection.ltr,
              textScaler: paragraph.textScaler,
            )..layout(maxWidth: width);
            final laid = (
              painter.computeLineMetrics().length,
              breaksInsideAWord(painter, text),
            );
            painter.dispose();
            return laid;
          }

          final reserved = labels
              .repeatsTemplates()
              .map((text) => layOut(text).$1)
              .reduce(math.max);
          for (final unit in TargetPeriod.values) {
            for (final count in {2, 99, CheckMetrics.everyMaxOf(unit)}) {
              final text = labels.repeatEvery(count, unit);
              final (lines, broken) = layOut(text);
              final reason = '"${plain(text)}" in $width';
              expect(broken, isFalse, reason: reason);
              expect(lines, lessThanOrEqualTo(reserved), reason: reason);
            }
          }
        });
      }

      testWidgets('the Repeats row and the read-back are as tall as they were '
          'in en, de and ro at 1.0, 1.3 and 2.0', (tester) async {
        final robot = CheckEditorRobot(tester);
        const repeats = {
          'en': [48.0, 66.0, 94.0],
          'de': [48.0, 66.0, 94.0],
          'ro': [54.0, 92.0, 134.0],
        };
        const readBack = [44.0, 77.0, 152.0];
        for (final MapEntry(key: locale, value: heights) in repeats.entries) {
          for (final (i, scale) in [1.0, 1.3, 2.0].indexed) {
            await robot.show(
              template: weekly,
              input: input,
              locale: Locale(locale),
              textScale: scale,
              surface: const Size(360, 780),
            );
            expect(
              (
                tester
                    .getSize(robot.slotOf(SemanticsIds.checkEditorPeriod))
                    .height,
                tester.getSize(robot.readBackSlot).height,
              ),
              (heights[i], readBack[i]),
              reason: '$locale $scale',
            );
          }
        }
      });
    });

    group('one height', () {
      for (final locale in ['en', 'de', 'ro']) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('$locale at $scale: Repeats, Counts from, Until and the '
              'read-back keep their heights and places under every choice', (
            tester,
          ) async {
            final robot = CheckEditorRobot(tester);
            await robot.show(
              initial: stored,
              input: input,
              locale: Locale(locale),
              textScale: scale,
              surface: const Size(360, 780),
            );
            final ids = [
              SemanticsIds.checkEditorPeriod,
              SemanticsIds.checkEditorStart,
              SemanticsIds.checkEditorUntil,
            ];
            String shapeOf() => [
              for (final id in ids)
                '${tester.getSize(robot.slotOf(id)).height} '
                    '${robot.stacked(id)}',
              '${tester.getSize(robot.readBackSlot).height}',
              '${tester.getRect(robot.readBackSlot).bottom - tester.getRect(robot.formColumn).top}',
            ].join(' | ');
            final first = shapeOf();
            for (final (name, choose) in [
              ('every 2 weeks', () => robot.repeatEvery(2, TargetPeriod.week)),
              (
                'every 999 days',
                () => robot.repeatEvery(999, TargetPeriod.day),
              ),
              ('once', () => robot.pickRepeats('once')),
              ('year', () => robot.pickRepeats('year')),
              ('a duration', () => robot.lastFor(10, TargetPeriod.year)),
              ('no end', () => robot.pickUntil('none')),
              ('day', () => robot.pickRepeats('day')),
            ]) {
              await choose();
              expect(shapeOf(), first, reason: name);
            }
          });
        }
      }
    });
  });
}
