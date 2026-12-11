import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_state.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/calendar_check_list_row.dart' show CheckStateGlyph;
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_period_robot.dart';
import 'support/layout_errors.dart';

/// The period sheet (`docs/calendar-checks-specs/pages.md` §4, §7): its
/// title per kind, how it closes, the one write and its outcome, the rule
/// rows and the event rows in every form, the lazy list, the three
/// languages at large text and the guidelines. States are built by hand;
/// the page's suite drives the real bloc under it.
void main() {
  final en = AppLocalizationsEn();
  final de = AppLocalizationsDe();
  final ro = AppLocalizationsRo();

  final today = DateTime.utc(2026, 12, 9); // a Wednesday
  final lastWeek = DateTime.utc(2026, 11, 30);
  final lastWeekEnd = DateTime.utc(2026, 12, 6);
  final thisWeek = DateTime.utc(2026, 12, 7);
  final thisWeekEnd = DateTime.utc(2026, 12, 13);
  const gym = CalendarCategory(
    id: 'gym',
    name: 'Gym',
    colorValue: 0xFF3366CC,
    iconKey: 'fitness_center',
    sortOrder: 0,
    isBuiltIn: false,
  );

  const three = CheckRule(categoryIds: {'gym'}, target: 3);
  const minutes = CheckRule(
    categoryIds: {'gym'},
    measure: CheckMeasure.minutes,
    target: 150,
  );

  CalendarEvent event(String id, String title) => CalendarEvent(
    id: id,
    title: title,
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 11, 1),
  );
  final events = {'e1': event('e1', 'Gym'), 'e2': event('e2', 'Run')};

  late CheckPeriodStates states;

  setUpAll(() async {
    await initializeDateFormatting();
    await loadGoldenFonts();
  });

  setUp(() {
    CalendarCategories.updateCache(const [gym]);
    states = CheckPeriodStates();
  });

  tearDown(() => states.close());

  CheckLabels labelsOf(AppLocalizations l10n) =>
      CheckLabels(l10n, categories: const [gym]);

  final weekly = CalendarCheck(
    id: 'c',
    rules: const [three, minutes],
    createdAt: DateTime.utc(2026),
  );

  CheckRuleResult result(CheckRule rule, num? value, CheckRuleState state) =>
      CheckRuleResult(
        rule: rule,
        value: value,
        target: rule.target,
        state: state,
      );

  CheckPeriodResult period(
    List<CheckRuleResult> rules, {
    DateTime? start,
    DateTime? end,
    CheckPeriodState state = CheckPeriodState.kept,
    bool running = false,
  }) => CheckPeriodResult(
    start: start ?? lastWeek,
    end: end ?? lastWeekEnd,
    state: state,
    running: running,
    rules: rules,
    fraction: rules.first.fraction,
  );

  CheckEvidenceRow sample(
    String eventId,
    int day, {
    num? added = 1,
    bool missed = false,
    bool planned = false,
    bool noValue = false,
    String? title,
  }) => CheckEvidenceRow(
    day: DateTime.utc(2026, 12, day),
    eventId: eventId,
    title: title ?? events[eventId]?.title ?? eventId,
    added: added,
    missed: missed,
    planned: planned,
    noValue: noValue,
  );

  /// Last week, kept under both rules: three gym days, 160 minutes.
  CheckEvidence kept({CheckPeriodState state = CheckPeriodState.kept}) {
    final rules = [
      result(three, 3, CheckRuleState.satisfied),
      result(minutes, 160, CheckRuleState.satisfied),
    ];
    return CheckEvidence(
      period: period(rules, state: state),
      rules: [
        CheckRuleEvidence(
          result: rules[0],
          rows: [sample('e1', 1), sample('e2', 3), sample('e1', 5)],
        ),
        CheckRuleEvidence(
          result: rules[1],
          rows: [sample('e1', 1, added: 60), sample('e1', 5, added: 100)],
        ),
      ],
    );
  }

  CheckDetailShown shown(
    CheckEvidence? evidence, {
    CalendarCheck? check,
    bool reading = false,
    DateTime? evidenceFor,
    TargetPeriod? kind,
  }) => CheckDetailShown(
    check: check ?? weekly,
    kind: kind ?? (check ?? weekly).period,
    today: today,
    appearance: const CalendarAppearance(),
    hapticFeedback: false,
    categoriesRevision: 0,
    reading: reading,
    evidence: evidence,
    evidenceFor: evidenceFor ?? evidence?.period.start,
  );

  /// Opens the sheet on [evidence]'s period over a state carrying it.
  Future<CheckPeriodOutcome> open(
    WidgetTester tester,
    CheckEvidence evidence, {
    CalendarCheck? check,
    TargetPeriod kind = TargetPeriod.week,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface,
    bool dark = false,
  }) {
    states.set(shown(evidence, check: check));
    return CheckPeriodRobot(tester).show(
      states: states,
      period: evidence.period,
      kind: kind,
      events: events,
      locale: locale,
      textScale: textScale,
      surface: surface,
      dark: dark,
    );
  }

  String plain(String text) => text.replaceAll(' ', ' ');

  group('the title', () {
    // The week's span is the period rows' (`ReportLabels.weekSpan`), read
    // in the body: the locale data loads in `setUpAll`.
    final cases = <(TargetPeriod, DateTime, DateTime, String?)>[
      (TargetPeriod.day, today, today, 'Wednesday, December 9'),
      (TargetPeriod.week, lastWeek, lastWeekEnd, null),
      (
        TargetPeriod.month,
        DateTime.utc(2026, 11),
        DateTime.utc(2026, 11, 30),
        'November 2026',
      ),
      (
        TargetPeriod.year,
        DateTime.utc(2025),
        DateTime.utc(2025, 12, 31),
        '2025',
      ),
      // Of another year than today's, a day and a week name theirs.
      (
        TargetPeriod.day,
        DateTime.utc(2025, 12, 9),
        DateTime.utc(2025, 12, 9),
        'Tuesday, December 9, 2025',
      ),
      (
        TargetPeriod.week,
        DateTime.utc(2025, 12),
        DateTime.utc(2025, 12, 7),
        null,
      ),
    ];
    for (final (kind, start, end, title) in cases) {
      testWidgets('a ${kind.name} of ${start.year}', (tester) async {
        final rules = [result(three, 3, CheckRuleState.satisfied)];
        await open(
          tester,
          CheckEvidence(
            period: period(rules, start: start, end: end),
            rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
          ),
          check: CalendarCheck(
            id: 'c',
            period: kind,
            rules: const [three],
            createdAt: DateTime.utc(2026),
          ),
          kind: kind,
        );
        expect(
          find.descendant(
            of: find.byType(FormSheetHeader),
            matching: find.text(
              title ??
                  (start.year == today.year
                      ? ReportLabels(en).weekSpan(start, end)
                      : en.calendarCheckSpanOfYear(
                          ReportLabels(en).weekSpan(start, end),
                          '${start.year}',
                        )),
            ),
          ),
          findsOneWidget,
        );
      });
    }

    String titleOf(WidgetTester tester) => plain(
      tester.widget<FormSheetHeader>(find.byType(FormSheetHeader)).title,
    );

    testWidgets('a new day reaches the title, and nothing else rebuilds the '
        'header', (tester) async {
      // A closed week wholly inside 2026, on New Year's Eve and the day
      // after.
      final rules = [result(three, 3, CheckRuleState.satisfied)];
      final evidence = CheckEvidence(
        period: period(
          rules,
          start: DateTime.utc(2026, 12, 14),
          end: DateTime.utc(2026, 12, 20),
        ),
        rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
      );
      final eve = shown(evidence).copyWith(today: DateTime.utc(2026, 12, 31));
      states.set(eve);
      await CheckPeriodRobot(
        tester,
      ).show(states: states, period: evidence.period, events: events);
      expect(titleOf(tester), isNot(contains('2026')));

      final header = tester.widget<FormSheetHeader>(
        find.byType(FormSheetHeader),
      );
      states.set(eve.copyWith(reading: true));
      await tester.pumpAndSettle();
      states.set(
        eve.copyWith(
          evidence: CheckEvidence(
            period: period(
              rules,
              start: DateTime.utc(2026, 12, 14),
              end: DateTime.utc(2026, 12, 20),
              state: CheckPeriodState.excused,
            ),
            rules: evidence.rules,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<FormSheetHeader>(find.byType(FormSheetHeader)),
        same(header),
        reason: 'reading and evidence are not the title\'s',
      );

      states.set(eve.copyWith(today: DateTime.utc(2027)));
      await tester.pumpAndSettle();
      expect(titleOf(tester), endsWith('2026'));
    });

    testWidgets('a week of another year keeps its year while the sheet closes '
        'on the check gone', (tester) async {
      final start = DateTime.utc(2025, 12, 8);
      final end = DateTime.utc(2025, 12, 14);
      final rules = [result(three, 3, CheckRuleState.satisfied)];
      await open(
        tester,
        CheckEvidence(
          period: period(rules, start: start, end: end),
          rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
        ),
      );
      final title = plain(
        en.calendarCheckSpanOfYear(
          ReportLabels(en).weekSpan(start, end),
          '2025',
        ),
      );
      expect(titleOf(tester), title);
      states.set(const CheckDetailGone());
      await tester.pump();
      expect(titleOf(tester), title);
      await tester.pump(const Duration(milliseconds: 50));
      expect(CheckPeriodRobot(tester).sheet, findsOneWidget);
      expect(titleOf(tester), title);
      await tester.pumpAndSettle();
      expect(CheckPeriodRobot(tester).sheet, findsNothing);
    });
  });

  group('closing', () {
    testWidgets('✕ closes it', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.close();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('the barrier closes it', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('back closes it', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('the check gone closes it', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      states.set(const CheckDetailGone());
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('evidence turning null after it had one closes it', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      states.set(shown(null));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('before its evidence lands the body is empty under the '
        'header, and stays open', (tester) async {
      final robot = CheckPeriodRobot(tester);
      states.set(shown(null));
      await robot.show(states: states, period: kept().period, events: events);
      expect(robot.sheet, findsOneWidget);
      expect(find.byType(FormSheetHeader), findsOneWidget);
      expect(robot.exclude, findsNothing);
      expect(find.byType(FormMeterRow), findsNothing);
      states.set(shown(kept()));
      await tester.pumpAndSettle();
      expect(robot.exclude, findsOneWidget);
      expect(find.byType(CalendarCheckPeriodSheet), findsOneWidget);
    });

    testWidgets('answered with nothing — no period there, or a read that '
        'threw — closes it', (tester) async {
      final robot = CheckPeriodRobot(tester);
      states.set(shown(null));
      final outcome = await robot.show(
        states: states,
        period: kept().period,
        events: events,
      );
      expect(robot.sheet, findsOneWidget, reason: 'not answered yet');
      states.set(shown(null, evidenceFor: lastWeek));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('answered with nothing before it listened: closed after its '
        'first frame', (tester) async {
      final robot = CheckPeriodRobot(tester);
      states.set(shown(null, evidenceFor: lastWeek));
      final outcome = await robot.show(
        states: states,
        period: kept().period,
        events: events,
      );
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });

    testWidgets('another period answered with nothing leaves it open', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      states.set(shown(null));
      await robot.show(states: states, period: kept().period, events: events);
      states.set(shown(null, evidenceFor: thisWeek));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsOneWidget);
    });

    testWidgets('an edit to the period: open and a week\'s sheet while the '
        'read runs, closed once it lands under the new kind', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      final monthly = weekly.copyWith(period: TargetPeriod.month);
      final title = labelsOf(
        en,
      ).periodTitle(kept().period, TargetPeriod.week, today: today);
      states.set(
        shown(kept(), check: monthly, kind: TargetPeriod.week, reading: true),
      );
      await tester.pumpAndSettle();
      expect(robot.sheet, findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
      expect(robot.action.onTap, isNull, reason: 'held under a month (DZ)');

      states.set(shown(kept(), check: monthly));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsNothing);
      expect(outcome.returned, isTrue);
    });
  });

  group('the action', () {
    testWidgets('its two forms', (tester) async {
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept());
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
      expect(robot.action.glyph, Icons.remove_circle_outline_rounded);
      states.set(shown(kept(state: CheckPeriodState.excused)));
      await tester.pumpAndSettle();
      expect(robot.action.label, en.calendarCheckCountAgain('week'));
      expect(robot.action.glyph, Icons.add_circle_outline_rounded);
    });

    testWidgets('disabled while its write runs, flipped by the read that '
        'follows', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      expect(outcome.writes, [true]);
      expect(robot.action.onTap, isNull);
      // A second press while it runs asks nothing.
      await tester.tap(robot.exclude);
      await tester.pump();
      expect(outcome.writes, [true]);
      outcome.answer(true);
      await tester.pump();
      expect(robot.action.onTap, isNull, reason: 'the outcome is not shown');
      states.set(shown(kept(state: CheckPeriodState.excused)));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckCountAgain('week'));
      await robot.tapExclude();
      expect(outcome.writes, [true, false]);
    });

    testWidgets('a read that lands before the write answers releases the row '
        'at the answer', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      states.set(shown(kept(state: CheckPeriodState.excused)));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull);
      outcome.answer(true);
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
    });

    testWidgets('a read landing between the press and the answer that does '
        'not show the outcome keeps the row held until the answer: no second '
        'write; a read in flight at the press then releases early', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      // A read under way at the press, landing before the write answers.
      states.set(shown(kept(), reading: true));
      await tester.pump();
      await robot.tapExclude();
      states.set(shown(kept()));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull);
      await tester.tap(robot.exclude);
      await tester.pump();
      expect(outcome.writes, [true]);
      outcome.answer(true);
      await tester.pumpAndSettle();
      // A settled state heard since the press, though its read was under
      // way before it: the early release, the lesser error than a row held
      // for good — a second press finds the row as the table holds it.
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
      states.set(shown(kept(state: CheckPeriodState.excused)));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckCountAgain('week'));
    });

    testWidgets('a read that begins after the press and settles before the '
        'answer, its evidence not showing the outcome — a pull landed in '
        'between — gives the row back at the answer', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      states.set(shown(kept(), reading: true));
      await tester.pump();
      states.set(shown(kept()));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull, reason: 'the write has not answered');
      outcome.answer(true);
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
    });

    // The bloc shows a short history's read with no reading mark before it.
    testWidgets('a settled state heard after the press with no reading mark '
        'before it, its evidence not showing the outcome, gives the row back '
        'at the answer', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept(state: CheckPeriodState.missed));
      await robot.tapExclude();
      states.set(shown(kept()));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull, reason: 'the write has not answered');
      outcome.answer(true);
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
    });

    testWidgets('the settled state that stood at the press releases nothing at '
        'the answer: the row is held until the read after the write lands', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      outcome.answer(true);
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull, reason: 'the read is still owed');
      states.set(shown(kept(), reading: true));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull, reason: 'its read is under way');
      states.set(shown(kept(state: CheckPeriodState.excused)));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckCountAgain('week'));
    });

    testWidgets('a taken write whose read ends without the outcome — the '
        'same evidence put back — gives the row back', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final evidence = kept();
      final outcome = await open(tester, evidence);
      await robot.tapExclude();
      outcome.answer(true);
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull);
      states.set(shown(evidence, reading: true));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNull, reason: 'its read is under way');
      states.set(shown(evidence));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
    });

    testWidgets('evidence that shows the outcome gives the row back, while '
        'the state is still reading', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      outcome.answer(true);
      await tester.pumpAndSettle();
      states.set(shown(kept(state: CheckPeriodState.excused), reading: true));
      await tester.pumpAndSettle();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckCountAgain('week'));
    });

    testWidgets('a refused write is said once and gives the row back', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      outcome.answer(false);
      await tester.pump();
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('nothing sent gives the row back at once and says nothing; a '
        'second press asks again', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      expect(robot.action.onTap, isNull);
      outcome.answerNothingSent();
      await tester.pump();
      expect(robot.action.onTap, isNotNull);
      expect(robot.action.label, en.calendarCheckLeaveOut('week'));
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      await robot.tapExclude();
      expect(outcome.writes, [true, true]);
    });

    // The review's case (R3, point 2): the store moved to another period
    // and back before the page's bloc heard the first move, so its re-read
    // found the check it had and emitted nothing — no state follows the
    // press that sent nothing.
    testWidgets('nothing sent, and the page\'s bloc emits nothing after: the '
        'row is not left held', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      await robot.tapExclude();
      outcome.answerNothingSent();
      // The same state again: the bloc's re-read found the check it had.
      states.set(shown(kept()));
      await tester.pumpAndSettle();
      expect(robot.sheet, findsOneWidget);
      expect(robot.action.onTap, isNotNull);
    });

    group('held while the check is not judged per the sheet\'s kind (DZ)', () {
      final monthly = weekly.copyWith(period: TargetPeriod.month);

      testWidgets('Don\'t count: held in the week\'s words, a press asks '
          'nothing; live again once the week is put back', (tester) async {
        final robot = CheckPeriodRobot(tester);
        final outcome = await open(tester, kept());
        states.set(
          shown(kept(), check: monthly, kind: TargetPeriod.week, reading: true),
        );
        await tester.pumpAndSettle();
        expect(robot.action.onTap, isNull);
        expect(robot.action.label, en.calendarCheckLeaveOut('week'));
        await tester.tap(robot.exclude);
        await tester.pump();
        expect(outcome.writes, isEmpty);
        // The period put back before the read landed: its own kind, settled.
        states.set(shown(kept()));
        await tester.pumpAndSettle();
        expect(robot.sheet, findsOneWidget);
        expect(robot.action.onTap, isNotNull);
        await robot.tapExclude();
        expect(outcome.writes, [true]);
      });

      testWidgets('Count again: held alike', (tester) async {
        final robot = CheckPeriodRobot(tester);
        final outcome = await open(
          tester,
          kept(state: CheckPeriodState.excused),
        );
        expect(robot.action.onTap, isNotNull);
        states.set(
          shown(
            kept(state: CheckPeriodState.excused),
            check: monthly,
            kind: TargetPeriod.week,
            reading: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(robot.action.onTap, isNull);
        expect(robot.action.label, en.calendarCheckCountAgain('week'));
        await tester.tap(robot.exclude);
        await tester.pump();
        expect(outcome.writes, isEmpty);
      });
    });

    // Between the suite's scales one form can wrap where the other does
    // not: the slot sized over both adds air around the shorter (decision
    // G), so the slot and the groups below hold, the live row need not.
    for (final locale in ['en', 'de', 'ro']) {
      for (final scale in [1.15, 1.5, 1.6, 1.8]) {
        testWidgets('one slot height in both forms, $locale at $scale', (
          tester,
        ) async {
          final robot = CheckPeriodRobot(tester);
          await open(
            tester,
            kept(),
            locale: Locale(locale),
            textScale: scale,
            surface: const Size(360, 780),
          );
          final slot = find.ancestor(
            of: robot.exclude,
            matching: find.byType(CheckSizedRow),
          );
          final before = tester.getRect(slot);
          final firstRule = tester.getRect(
            robot.byId(SemanticsIds.checkPeriodRule(0)),
          );
          states.set(shown(kept(state: CheckPeriodState.excused)));
          await tester.pumpAndSettle();
          expect(tester.getRect(slot), before);
          expect(
            tester.getRect(robot.byId(SemanticsIds.checkPeriodRule(0))),
            firstRule,
          );
        });
      }
    }

    for (final (locale, scale) in [('en', 1.0), ('de', 2.0)]) {
      testWidgets('one height in both forms, $locale at $scale', (
        tester,
      ) async {
        final robot = CheckPeriodRobot(tester);
        await open(
          tester,
          kept(),
          locale: Locale(locale),
          textScale: scale,
          surface: const Size(360, 780),
        );
        final before = tester.getRect(robot.exclude);
        final firstRule = tester.getRect(
          robot.byId(SemanticsIds.checkPeriodRule(0)),
        );
        states.set(shown(kept(state: CheckPeriodState.excused)));
        await tester.pumpAndSettle();
        expect(tester.getRect(robot.exclude), before);
        expect(
          tester.getRect(robot.byId(SemanticsIds.checkPeriodRule(0))),
          firstRule,
        );
      });
    }
  });

  group('the rule rows', () {
    testWidgets('a rule row is no button and wears no chevron', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept());
      final rule = robot.byId(SemanticsIds.checkPeriodRule(0));
      final data = tester.getSemantics(rule).getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.hint, isEmpty);
      expect(
        find.descendant(of: rule, matching: find.byType(FormChevron)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: rule,
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    final forms =
        <(String, CheckRuleState, CheckPeriodState, bool, num, String)>[
          (
            'kept',
            CheckRuleState.satisfied,
            CheckPeriodState.kept,
            false,
            3,
            '3 of 3 · Kept',
          ),
          (
            'missed',
            CheckRuleState.unsatisfied,
            CheckPeriodState.missed,
            false,
            1,
            '1 of 3 · Missed',
          ),
          (
            'left out',
            CheckRuleState.unsatisfied,
            CheckPeriodState.excused,
            false,
            1,
            '1 of 3 · Not counted',
          ),
          ('running', CheckRuleState.open, CheckPeriodState.open, true, 1, ''),
        ];
    for (final (what, ruleState, periodState, running, value, closed)
        in forms) {
      testWidgets('its caption for the $what period', (tester) async {
        final rules = [result(three, value, ruleState)];
        final evidence = CheckEvidence(
          period: period(
            rules,
            state: periodState,
            running: running,
            start: running ? thisWeek : lastWeek,
            end: running ? thisWeekEnd : lastWeekEnd,
          ),
          rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
        );
        await open(
          tester,
          evidence,
          check: CalendarCheck(
            id: 'c',
            rules: const [three],
            createdAt: DateTime.utc(2026),
          ),
        );
        final caption = CheckPeriodRobot(
          tester,
        ).captionOf(SemanticsIds.checkPeriodRule(0));
        expect(
          caption,
          plain(
            labelsOf(en).ruleResultCaption(
              rules[0],
              evidence.period,
              TargetPeriod.week,
              today: today,
            ),
          ),
        );
        // A closed period's rule row says its count first, the way round
        // the period row the sheet opens from reads.
        if (closed.isNotEmpty) expect(plain(caption), closed);
      });
    }

    for (final (what, state, quiet) in const [
      ('kept', CheckPeriodState.kept, false),
      ('left out', CheckPeriodState.excused, true),
    ]) {
      testWidgets('over a period $what the rule rows\' meter is '
          '${quiet ? '' : 'not '}quiet (BN)', (tester) async {
        final robot = CheckPeriodRobot(tester);
        await open(tester, kept(state: state));
        final primary = Theme.of(
          tester.element(robot.sheet),
        ).colorScheme.primary;
        final expected = quiet
            ? primary.withValues(
                alpha: primary.a * CheckMetrics.quietMeterAlpha,
              )
            : primary;
        for (var i = 0; i < 2; i++) {
          final id = SemanticsIds.checkPeriodRule(i);
          expect(robot.row(id).meterColor, expected, reason: id);
        }
      });
    }

    testWidgets('a rule with no sample: its row, then "Nothing counted"', (
      tester,
    ) async {
      final robot = CheckPeriodRobot(tester);
      final rules = [
        result(three, 0, CheckRuleState.unsatisfied),
        result(minutes, 60, CheckRuleState.unsatisfied),
      ];
      await open(
        tester,
        CheckEvidence(
          period: period(rules, state: CheckPeriodState.missed),
          rules: [
            CheckRuleEvidence(result: rules[0], rows: const []),
            CheckRuleEvidence(
              result: rules[1],
              rows: [sample('e1', 2, added: 60)],
            ),
          ],
        ),
      );
      final empty = robot.byId(SemanticsIds.checkPeriodEmpty(0));
      expect(empty, findsOneWidget);
      expect(
        find.descendant(
          of: empty,
          matching: find.text(en.calendarCheckNothingCounted),
        ),
        findsOneWidget,
      );
      expect(robot.byId(SemanticsIds.checkPeriodEmpty(1)), findsNothing);
      expect(
        tester.getRect(empty).top,
        greaterThanOrEqualTo(
          tester.getRect(robot.byId(SemanticsIds.checkPeriodRule(0))).bottom,
        ),
      );
      expect(
        tester.getRect(robot.byId(SemanticsIds.checkPeriodRule(1))).top,
        greaterThan(tester.getRect(empty).bottom),
      );
    });
  });

  group('the event rows', () {
    CheckRule numberRule(CheckNumberUse use) => CheckRule(
      categoryIds: const {'gym'},
      measure: CheckMeasure.number,
      target: 30,
      number: CheckNumber(key: 'km', use: use),
    );
    // One rule per measure, each with its forms: (rule, rows, captions).
    final forms = <(CheckRule, List<(CheckEvidenceRow, String)>)>[
      (
        three,
        [
          (sample('t1', 1), 'Tue, Dec 1 · +1'),
          (sample('t2', 2, added: null, missed: true), 'Wed, Dec 2 · missed'),
          (sample('t3', 8, planned: true), 'Tue, Dec 8 · planned · +1'),
        ],
      ),
      (
        const CheckRule(
          categoryIds: {'gym'},
          measure: CheckMeasure.days,
          target: 3,
        ),
        [
          (sample('d1', 1), 'Tue, Dec 1 · +1'),
          (sample('d2', 1, added: 0), 'Tue, Dec 1'),
        ],
      ),
      (minutes, [(sample('m1', 3, added: 35), 'Thu, Dec 3 · +35 min')]),
      (
        const CheckRule(
          categoryIds: {'gym'},
          measure: CheckMeasure.hours,
          target: 5,
        ),
        [(sample('h1', 3, added: 1.5), 'Thu, Dec 3 · +1.5 h')],
      ),
      (
        const CheckRule(
          categoryIds: {'gym'},
          measure: CheckMeasure.tasks,
          target: 10,
        ),
        [(sample('k1', 4, added: 3), 'Fri, Dec 4 · +3 ticked')],
      ),
      (
        numberRule(CheckNumberUse.total),
        [
          (sample('n1', 4, added: 35), 'Fri, Dec 4 · +35'),
          (
            sample('n2', 5, added: null, noValue: true),
            'Sat, Dec 5 · no number found',
          ),
        ],
      ),
      (
        numberRule(CheckNumberUse.average),
        [(sample('a1', 4, added: 35), 'Fri, Dec 4 · 35')],
      ),
      (
        const CheckRule(
          categoryIds: {'gym'},
          measure: CheckMeasure.missed,
          comparison: CheckComparison.atMost,
          target: 1,
        ),
        [(sample('x1', 2, missed: true), 'Wed, Dec 2 · +1 missed')],
      ),
    ];

    testWidgets('every caption form, with its spoken label and its id', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = CheckPeriodRobot(tester);
      final results = [
        for (final (rule, _) in forms)
          result(rule, 1, CheckRuleState.satisfied),
      ];
      await open(
        tester,
        CheckEvidence(
          period: period(results),
          rules: [
            for (var i = 0; i < forms.length; i++)
              CheckRuleEvidence(
                result: results[i],
                rows: [for (final (row, _) in forms[i].$2) row],
              ),
          ],
        ),
        surface: const Size(360, 4000),
      );
      final labels = labelsOf(en);
      for (final (i, (rule, rows)) in forms.indexed) {
        for (final (row, caption) in rows) {
          final id = SemanticsIds.checkPeriodSample(i, row.eventId, row.day);
          expect(robot.byId(id), findsOneWidget, reason: id);
          expect(robot.captionOf(id), caption, reason: id);
          expect(
            tester.getSemantics(robot.byId(id)).getSemanticsData().label,
            labels.sampleSpoken(rule, row),
            reason: id,
          );
        }
      }
      expect(
        plain(
          tester
              .getSemantics(
                robot.byId(
                  SemanticsIds.checkPeriodSample(
                    2,
                    'm1',
                    DateTime.utc(2026, 12, 3),
                  ),
                ),
              )
              .getSemanticsData()
              .label,
        ),
        'm1, Thu, Dec 3, added 35 minutes',
      );
      handle.dispose();
    });

    testWidgets('an event row: the event\'s look, its title, the chevron, a '
        'button; a tap calls back with its event and day', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckPeriodRobot(tester);
      final outcome = await open(tester, kept());
      final id = SemanticsIds.checkPeriodSample(
        0,
        'e2',
        DateTime.utc(2026, 12, 3),
      );
      final row = robot.row(id);
      expect(row.label, 'Run');
      expect(row.leading, isA<EventAvatar>());
      expect(row.labelTrailing, isA<FormChevron>());
      expect(row.fraction, isNull);
      final data = tester.getSemantics(robot.byId(id)).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      await robot.tapSample(id);
      expect(outcome.opened, [(events['e2']!, DateTime.utc(2026, 12, 3))]);
      handle.dispose();
    });

    testWidgets('one occurrence counted under two rules: two rows, each '
        'with its own id', (tester) async {
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept());
      final day = DateTime.utc(2026, 12, 1);
      final first = SemanticsIds.checkPeriodSample(0, 'e1', day);
      final second = SemanticsIds.checkPeriodSample(1, 'e1', day);
      expect(first, isNot(second));
      expect(robot.byId(first), findsOneWidget);
      expect(robot.byId(second), findsOneWidget);
      expect(robot.captionOf(first), 'Tue, Dec 1 · +1');
      expect(robot.captionOf(second), 'Tue, Dec 1 · +60 min');
    });

    testWidgets('the hint is said on Android only', (tester) async {
      final handle = tester.ensureSemantics();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept());
      final id = SemanticsIds.checkPeriodSample(
        0,
        'e2',
        DateTime.utc(2026, 12, 3),
      );
      expect(
        tester.getSemantics(robot.byId(id)).getSemanticsData().hint,
        en.calendarCheckOpensEventHint,
      );
      debugDefaultTargetPlatformOverride = null;
      handle.dispose();
    });

    testWidgets('an event the calendar no longer holds: a plain row, no '
        'tap, no chevron', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckPeriodRobot(tester);
      final rules = [result(three, 1, CheckRuleState.unsatisfied)];
      final outcome = await open(
        tester,
        CheckEvidence(
          period: period(rules, state: CheckPeriodState.missed),
          rules: [
            CheckRuleEvidence(
              result: rules[0],
              rows: [sample('gone', 2, title: 'Swim')],
            ),
          ],
        ),
      );
      final id = SemanticsIds.checkPeriodSample(
        0,
        'gone',
        DateTime.utc(2026, 12, 2),
      );
      final row = robot.row(id);
      expect(row.label, 'Swim');
      expect(row.onTap, isNull);
      expect(row.labelTrailing, isNull);
      expect(row.leading, isNot(isA<EventAvatar>()));
      expect(
        tester
            .getSemantics(robot.byId(id))
            .getSemanticsData()
            .flagsCollection
            .isButton,
        isFalse,
      );
      await tester.tap(robot.byId(id));
      await tester.pump();
      expect(outcome.opened, isEmpty);
      handle.dispose();
    });

    group('a missed and a planned occurrence wear their glyph', () {
      final rules = [result(three, 1, CheckRuleState.unsatisfied)];
      final evidence = CheckEvidence(
        period: period(rules, state: CheckPeriodState.missed),
        rules: [
          CheckRuleEvidence(
            result: rules[0],
            rows: [
              sample('e1', 1),
              sample('e2', 2, added: null, missed: true),
              sample('gone', 8, planned: true, title: 'Swim'),
            ],
          ),
        ],
      );
      String idOf(String eventId, int day) => SemanticsIds.checkPeriodSample(
        0,
        eventId,
        DateTime.utc(2026, 12, day),
      );

      testWidgets('counted: the chevron alone; missed: its glyph and the '
          'chevron; planned with its event gone: its glyph alone', (
        tester,
      ) async {
        final robot = CheckPeriodRobot(tester);
        await open(tester, evidence);
        Finder within(String id, Finder finder) =>
            find.descendant(of: robot.byId(id), matching: finder);

        final counted = idOf('e1', 1);
        expect(robot.row(counted).labelTrailing, isA<FormChevron>());
        expect(within(counted, find.byType(FormTrailingGlyph)), findsNothing);

        final missed = idOf('e2', 2);
        expect(
          within(missed, find.byIcon(CheckStateGlyph.missed.icon)),
          findsOneWidget,
        );
        expect(within(missed, find.byType(FormChevron)), findsOneWidget);

        final planned = idOf('gone', 8);
        expect(
          within(planned, find.byIcon(Icons.schedule_rounded)),
          findsOneWidget,
        );
        expect(within(planned, find.byType(FormChevron)), findsNothing);
        expect(robot.row(planned).onTap, isNull);
      });

      for (final dark in [false, true]) {
        testWidgets('their colours keep 3 : 1 on the row\'s ground, and no '
            'node is added, ${dark ? 'dark' : 'light'}', (tester) async {
          final handle = tester.ensureSemantics();
          final robot = CheckPeriodRobot(tester);
          await open(
            tester,
            evidence,
            surface: const Size(360, 780),
            dark: dark,
          );
          final scheme = Theme.of(tester.element(robot.sheet)).colorScheme;
          for (final (glyph, id) in [
            (CheckStateGlyph.missed, idOf('e2', 2)),
            (CheckStateGlyph.planned, idOf('gone', 8)),
          ]) {
            final drawn = tester.widget<FormTrailingGlyph>(
              find.descendant(
                of: robot.byId(id),
                matching: find.byType(FormTrailingGlyph),
              ),
            );
            expect(drawn.icon, glyph.icon);
            expect(drawn.color, glyph.colorIn(scheme));
            expect(
              MarkerContrast.contrastRatio(
                drawn.color!.computeLuminance(),
                scheme.rowGroup.computeLuminance(),
              ),
              greaterThanOrEqualTo(3),
              reason: glyph.name,
            );
          }
          // The spoken label already says missed or planned: the glyph is
          // inside the row's one node.
          expect(
            tester
                .getSemantics(robot.byId(idOf('e2', 2)))
                .getSemanticsData()
                .label,
            labelsOf(en).sampleSpoken(three, evidence.rules[0].rows[1]),
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          handle.dispose();
        });
      }
    });

    testWidgets('a 400-row period builds a screenful', (tester) async {
      final robot = CheckPeriodRobot(tester);
      final rule = result(three, 400, CheckRuleState.satisfied);
      final year = CheckPeriodResult(
        start: DateTime.utc(2025),
        end: DateTime.utc(2025, 12, 31),
        state: CheckPeriodState.kept,
        running: false,
        rules: [rule],
        fraction: 1,
      );
      await open(
        tester,
        CheckEvidence(
          period: year,
          rules: [
            CheckRuleEvidence(
              result: rule,
              rows: [
                for (var i = 0; i < 400; i++)
                  CheckEvidenceRow(
                    day: DateTime.utc(2025, 1, 1 + i % 365),
                    eventId: 'y$i',
                    title: 'Row $i',
                    added: 1,
                  ),
              ],
            ),
          ],
        ),
        check: CalendarCheck(
          id: 'c',
          period: TargetPeriod.year,
          rules: const [three],
          createdAt: DateTime.utc(2025),
        ),
        kind: TargetPeriod.year,
        surface: const Size(360, 780),
      );
      final built = find.byType(FormMeterRow).evaluate().length;
      expect(built, greaterThan(5));
      expect(built, lessThan(40));
      expect(find.text('Row 0'), findsOneWidget);
      expect(find.text('Row 399'), findsNothing);
      await tester.dragUntilVisible(
        find.text('Row 399'),
        find.byType(CustomScrollView),
        const Offset(0, -3000),
      );
      expect(find.text('Row 399'), findsOneWidget);
      expect(robot.sheet, findsOneWidget);
    });
  });

  group('languages, scale and the guidelines', () {
    // 2.0 and the scales between the suite's three, where a line laid out
    // on whole pixels can outgrow a reserve computed in fractions.
    final scales = [
      ('de', 2.0),
      for (final locale in ['en', 'de', 'ro'])
        for (final scale in [1.15, 1.5, 1.6, 1.8]) (locale, scale),
    ];
    AppLocalizations l10nOf(String locale) => switch (locale) {
      'de' => de,
      'ro' => ro,
      _ => en,
    };

    for (final (locale, scale) in scales) {
      testWidgets('$locale at $scale on 360 × 780: nothing overflows, the '
          'title is not cut', (tester) async {
        final l10n = l10nOf(locale);
        final errors = await layoutErrorsDuring(() async {
          await open(
            tester,
            kept(),
            locale: Locale(locale),
            textScale: scale,
            surface: const Size(360, 780),
          );
        });
        expect(errors, isEmpty);
        final title = labelsOf(
          l10n,
        ).periodTitle(kept().period, TargetPeriod.week, today: today);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(FormSheetHeader),
            matching: find.text(title),
          ),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
          find.text(l10n.calendarCheckLeaveOut('week')),
          findsNWidgets(2),
          reason: 'the live row and its sizer\'s candidate',
        );
      });
    }

    testWidgets('a week across New Year at German 2.0 on 360 × 780: its '
        'title dates both ends and is whole, nothing overflows', (
      tester,
    ) async {
      final rules = [result(three, 3, CheckRuleState.satisfied)];
      final evidence = CheckEvidence(
        period: period(
          rules,
          start: DateTime.utc(2025, 12, 29),
          end: DateTime.utc(2026, 1, 4),
        ),
        rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
      );
      // Two years on, so the week names both its years under either rule.
      final later = DateTime.utc(2027, 6, 1);
      states.set(shown(evidence).copyWith(today: later));
      final errors = await layoutErrorsDuring(() async {
        await CheckPeriodRobot(tester).show(
          states: states,
          period: evidence.period,
          events: events,
          locale: const Locale('de'),
          textScale: 2.0,
          surface: const Size(360, 780),
        );
      });
      expect(errors, isEmpty);
      final title = labelsOf(
        de,
      ).periodTitle(evidence.period, TargetPeriod.week, today: later);
      expect(plain(title), contains('2025'));
      expect(plain(title), contains('2026'));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(FormSheetHeader),
          matching: find.text(title),
        ),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    });

    for (final (locale, scale) in scales) {
      testWidgets('$locale at $scale on 360 × 780: a rule\'s sentence, short '
          'or long, is never cut (T2)', (tester) async {
        CalendarCategories.updateCache(const [
          gym,
          CalendarCategory(
            id: 'strength',
            name: 'Krafttraining im Studio',
            colorValue: 0xFF884400,
            iconKey: 'fitness_center',
            sortOrder: 1,
            isBuiltIn: false,
          ),
          CalendarCategory(
            id: 'swim',
            name: 'Schwimmen',
            colorValue: 0xFF006688,
            iconKey: 'fitness_center',
            sortOrder: 2,
            isBuiltIn: false,
          ),
        ]);
        const long = CheckRule(
          categoryIds: {'gym', 'strength', 'swim'},
          measure: CheckMeasure.number,
          number: CheckNumber(key: 'Gewicht', use: CheckNumberUse.timesAtLeast),
          target: 5,
          contains: 'Beine und Rücken, schwer',
        );
        final rules = [
          result(three, 3, CheckRuleState.satisfied),
          result(long, 5, CheckRuleState.satisfied),
        ];
        final errors = await layoutErrorsDuring(() async {
          await open(
            tester,
            CheckEvidence(
              period: period(rules),
              rules: [
                for (final r in rules)
                  CheckRuleEvidence(result: r, rows: const []),
              ],
            ),
            check: weekly.copyWith(rules: const [three, long]),
            locale: Locale(locale),
            textScale: scale,
            surface: const Size(360, 780),
          );
        });
        expect(errors, isEmpty);
        final labels = CheckLabels.fromCatalogue(l10nOf(locale));
        for (final (i, rule) in [(0, three), (1, long)]) {
          await tester.ensureVisible(
            find.bySemanticsIdentifier(SemanticsIds.checkPeriodRule(i)),
          );
          await tester.pumpAndSettle();
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.checkPeriodRule(i)),
              // As drawn: a bound run too wide for the line is given back
              // its breaks (EA).
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Text &&
                    w.data != null &&
                    plain(w.data!) == plain(labels.sentence(rule)),
              ),
            ),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: 'rule $i');
        }
      });
    }

    testWidgets('a day\'s title at German 2.0 is whole', (tester) async {
      final rules = [result(three, 3, CheckRuleState.satisfied)];
      final evidence = CheckEvidence(
        period: period(rules, start: today, end: today),
        rules: [CheckRuleEvidence(result: rules[0], rows: const [])],
      );
      await open(
        tester,
        evidence,
        check: CalendarCheck(
          id: 'c',
          period: TargetPeriod.day,
          rules: const [three],
          createdAt: DateTime.utc(2026),
        ),
        kind: TargetPeriod.day,
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(360, 780),
      );
      final title = labelsOf(
        de,
      ).periodTitle(evidence.period, TargetPeriod.day, today: today);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(FormSheetHeader),
          matching: find.text(title),
        ),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dark', (tester) async {
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept(), dark: true);
      expect(robot.exclude, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Romanian', (tester) async {
      final robot = CheckPeriodRobot(tester);
      await open(tester, kept(), locale: const Locale('ro'));
      expect(robot.action.label, ro.calendarCheckLeaveOut('week'));
      expect(
        robot.captionOf(
          SemanticsIds.checkPeriodSample(0, 'e2', DateTime.utc(2026, 12, 3)),
        ),
        plain(labelsOf(ro).sampleCaption(three, sample('e2', 3))),
      );
    });

    for (final dark in [false, true]) {
      testWidgets('the guidelines, ${dark ? 'dark' : 'light'}', (tester) async {
        final handle = tester.ensureSemantics();
        await open(tester, kept(), surface: const Size(360, 780), dark: dark);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });

  group('custom timeframes (T6)', () {
    final twoWeeks = CalendarCheck(
      id: 'c',
      every: 2,
      startDay: DateTime.utc(2026, 1, 5),
      rules: const [three],
      createdAt: DateTime.utc(2026),
    );
    final once = CalendarCheck(
      id: 'c',
      period: TargetPeriod.day,
      once: true,
      start: CheckStart.date,
      startDay: DateTime.utc(2026, 11, 1),
      endDay: DateTime.utc(2027, 1, 29),
      rules: const [three],
      createdAt: DateTime.utc(2026),
    );

    Future<CheckPeriodOutcome> openOn(
      WidgetTester tester,
      CalendarCheck check,
      DateTime start,
      DateTime end, {
      Locale locale = const Locale('en'),
      double? textScale,
    }) {
      final rules = [result(three, 3, CheckRuleState.satisfied)];
      final evidence = CheckEvidence(
        period: period(rules, start: start, end: end),
        rules: [
          CheckRuleEvidence(result: rules[0], rows: [sample('e1', 1)]),
        ],
      );
      states.set(
        CheckDetailShown(
          check: check,
          kind: check.shape,
          judged: check,
          today: today,
          appearance: const CalendarAppearance(),
          hapticFeedback: false,
          categoriesRevision: 0,
          evidence: evidence,
          evidenceFor: start,
        ),
      );
      return CheckPeriodRobot(tester).show(
        states: states,
        period: evidence.period,
        kind: check.shape,
        events: events,
        locale: locale,
        textScale: textScale,
      );
    }

    String titleOf(WidgetTester tester) =>
        tester.widget<FormSheetHeader>(find.byType(FormSheetHeader)).title;

    testWidgets('a custom period: its range as the title, the other '
        'branch\'s words, and a press is sent', (tester) async {
      final start = DateTime.utc(2026, 11, 23);
      final end = DateTime.utc(2026, 12, 6);
      final outcome = await openOn(tester, twoWeeks, start, end);
      final robot = CheckPeriodRobot(tester);
      expect(titleOf(tester), labelsOf(en).range(start, end, today: today));
      expect(robot.action.label, en.calendarCheckLeaveOut('other'));
      await robot.tapExclude();
      expect(outcome.writes, [true]);
    });

    testWidgets('a custom period whose stored day moved elsewhere: the shape '
        'stays, the period is no longer one of the check\'s, the action is '
        'held and a press sends nothing', (tester) async {
      final start = DateTime.utc(2026, 11, 23);
      final end = DateTime.utc(2026, 12, 6);
      final outcome = await openOn(tester, twoWeeks, start, end);
      final robot = CheckPeriodRobot(tester);
      expect(robot.action.onTap, isNotNull);
      final moved = twoWeeks.copyWith(startDay: DateTime.utc(2026, 1, 12));
      expect(moved.shape, twoWeeks.shape);
      states.set(
        CheckDetailShown(
          check: moved,
          kind: twoWeeks.shape,
          judged: twoWeeks,
          today: today,
          appearance: const CalendarAppearance(),
          hapticFeedback: false,
          categoriesRevision: 0,
          evidence: (states.state as CheckDetailShown).evidence,
          evidenceFor: start,
        ),
      );
      await tester.pumpAndSettle();
      expect(robot.sheet, findsOneWidget);
      expect(robot.action.onTap, isNull);
      await tester.tap(robot.exclude);
      await tester.pump();
      expect(outcome.writes, isEmpty);
    });

    testWidgets('a one-time period: no action row; the body starts with the '
        'rule groups', (tester) async {
      final start = DateTime.utc(2026, 11, 1);
      final end = DateTime.utc(2027, 1, 29);
      await openOn(tester, once, start, end);
      final robot = CheckPeriodRobot(tester);
      expect(titleOf(tester), labelsOf(en).range(start, end, today: today));
      expect(robot.exclude, findsNothing);
      expect(robot.byId(SemanticsIds.checkPeriodRule(0)), findsOneWidget);
      expect(
        tester.getTopLeft(robot.byId(SemanticsIds.checkPeriodRule(0))).dy,
        lessThan(
          tester.getBottomLeft(find.byType(FormSheetHeader)).dy +
              FormMetrics.bodyTop +
              1,
        ),
      );
    });

    for (final locale in const ['en', 'de', 'ro']) {
      testWidgets('a one-time period\'s range title in $locale at 2.0: '
          'wrapped, never clipped', (tester) async {
        await openOn(
          tester,
          once,
          DateTime.utc(2026, 11, 1),
          DateTime.utc(2027, 1, 29),
          locale: Locale(locale),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(FormSheetHeader),
            matching: find.byType(RichText),
          ),
        )) {
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      });
    }
  });
}
