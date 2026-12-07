import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/widgets/form_rows.dart';

import 'support/calendar_check_number_robot.dart';
import 'support/layout_errors.dart';

/// A report service that counts the preview's reads: one per slice.
class _CountingService extends CalendarCheckReportService {
  int reads = 0;

  @override
  CheckPreview preview(
    CheckRule rule,
    CheckReportInput input, {
    required int rows,
  }) {
    reads++;
    return super.preview(rule, input, rows: rows);
  }
}

/// "Number in the text" (`sheets.md` §4, record BA): the preview of what the
/// number as typed finds in the owner's events, read a slice per frame,
/// Done held in pattern mode until it lands clean, and a sheet that never
/// changes height.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 4); // a Friday

  // A morning run every day since 24 November, each day its own minutes
  // (30 on the 24th … 40 today), skipped on the 3rd; the intervals on the
  // 3rd with a long title; a bike ride in kilometres on the 1st.
  final run = CalendarEvent(
    id: 'run',
    title: 'Morning run',
    categoryId: 'friends',
    startDate: day(2026, 11, 24),
    rule: const DailyRecurrence(),
    perOccurrenceDescriptions: true,
  );
  final runTexts = {
    for (var i = 0; i < 11; i++) day(2026, 11, 24 + i): 'minutes: ${30 + i}',
  };
  final intervals = CalendarEvent(
    id: 'intervals',
    title: 'Intervals in the park with the running club on the long loop',
    categoryId: 'friends',
    startDate: day(2026, 12, 3),
    rule: const OneTimeRecurrence(),
    description: 'minutes 42.5',
  );
  final bike = CalendarEvent(
    id: 'bike',
    title: 'Bike',
    categoryId: 'friends',
    startDate: day(2026, 12, 1),
    rule: const OneTimeRecurrence(),
    description: 'km 12',
  );
  // The distinct texts the calendar holds: the run's ten, the intervals'
  // and the bike's — each a slice of its own under a one-text clock.
  const texts = 12;
  // Up to twenty days of a log a pattern runs out of budget on.
  final logTexts = {
    for (var i = 0; i < 20; i++) day(2026, 12, 4 - i): '${'1' * 1000}$i',
  };

  CheckReportInput inputOf(List<CalendarEvent> events) => CheckReportInput(
    events: List.unmodifiable(events),
    today: today,
    weekStart: CalendarWeekStart.monday,
    isMissed: (_, _) => false,
    skipsFor: (id) => id == 'run' ? {day(2026, 12, 3)} : const {},
    descriptionsFor: (id) => switch (id) {
      'run' => runTexts,
      'log' => logTexts,
      _ => const {},
    },
  );
  final calendar = inputOf([run, intervals, bike]);

  // A log a pattern runs out of budget on, every day of its texts.
  CalendarEvent log(int days) => CalendarEvent(
    id: 'log',
    title: 'Log',
    categoryId: 'friends',
    startDate: day(2026, 12, 4 - days + 1),
    rule: const DailyRecurrence(),
    perOccurrenceDescriptions: true,
  );
  const slow = CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d).*x|(\d)');

  const minutes = CheckNumber(key: 'minutes');
  const minutesPattern = CheckNumber(
    mode: CheckNumberMode.pattern,
    key: r'minutes:?\s*(\d+(?:\.\d+)?)',
  );
  const rows = [
    'Fri, Dec 4 · Morning run|40',
    'Thu, Dec 3 · Intervals in the park with the running club on the long '
        'loop|42.5',
    'Wed, Dec 2 · Morning run|38',
  ];

  Duration Function() oneTextClock() {
    var now = Duration.zero;
    return () => now += CheckMetrics.readSlice;
  }

  setUp(() {
    CheckNumberReader.resetForTesting();
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: CalendarCategories.builtInSeedName(seed.kind),
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
      const CalendarCategory(
        id: 'friends',
        name: 'Friends',
        colorValue: 0xFF3949AB,
        iconKey: 'event',
        sortOrder: 9,
        isBuiltIn: false,
      ),
    ]);
  });
  tearDown(() {
    CalendarCategories.updateCache(const []);
    CheckNumberReader.resetForTesting();
  });

  group('Done', () {
    testWidgets('returns the label, trimmed, with its use; the threshold '
        'is the model\'s own under a use that reads none', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await robot.show(input: calendar);
      expect(robot.canDone, isFalse, reason: 'no label yet');
      await robot.typeLabel(' minutes ');
      expect(robot.canDone, isTrue, reason: 'a label never waits');
      await robot.pickUse(CheckNumberUse.highest);
      await robot.done();
      expect(outcome.returned, isTrue);
      expect(
        outcome.result,
        const CheckNumber(key: 'minutes', use: CheckNumberUse.highest),
      );
    });

    testWidgets('returns the pattern as typed once its preview has landed', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await robot.show(
        initial: minutesPattern,
        input: calendar,
      );
      expect(robot.canDone, isTrue);
      await robot.done();
      expect(outcome.result, minutesPattern);
    });

    for (final use in CheckNumberUse.values) {
      testWidgets('stores ${use.name}', (tester) async {
        final robot = CheckNumberRobot(tester);
        final outcome = await robot.show(initial: minutes, input: calendar);
        await robot.pickUse(use);
        await robot.done();
        expect(
          outcome.result,
          CheckNumber(
            key: 'minutes',
            use: use,
            threshold: use.name.startsWith('times')
                ? CheckMetrics.thresholdSeed
                : 0,
          ),
        );
      });
    }

    for (final (typed, stored) in [('12,5', 12.5), ('7.25', 7.25)]) {
      testWidgets('a threshold typed as $typed is $stored', (tester) async {
        final robot = CheckNumberRobot(tester);
        final outcome = await robot.show(initial: minutes, input: calendar);
        await robot.pickUse(CheckNumberUse.timesAtMost);
        await robot.typeThreshold(typed);
        await robot.done();
        expect(
          outcome.result,
          CheckNumber(
            key: 'minutes',
            use: CheckNumberUse.timesAtMost,
            threshold: stored,
          ),
        );
      });
    }

    testWidgets('✕, back and the barrier return null', (tester) async {
      final robot = CheckNumberRobot(tester);
      for (final leave in [robot.close, robot.systemBack, robot.tapBarrier]) {
        final outcome = await robot.show(initial: minutes, input: calendar);
        await robot.typeLabel('km');
        await leave();
        expect(robot.isOpen, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }
    });

    testWidgets('a stored number opens as stored: its key in its own field, '
        'its use, its threshold — the seed under a use that takes none', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: 2.5,
        ),
        input: calendar,
      );
      expect(robot.label, 'minutes');
      expect(robot.pattern, isEmpty);
      expect(robot.threshold.controller!.text, '2.5');
      expect(robot.threshold.enabled, isTrue);
      expect(
        find.descendant(
          of: robot.byId(SemanticsIds.checkNumberUse),
          matching: find.text('Times at least'),
        ),
        findsOneWidget,
      );
      await robot.close();

      await robot.show(
        initial: const CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(\d+) min',
          use: CheckNumberUse.average,
        ),
        input: calendar,
      );
      expect(robot.pattern, r'(\d+) min');
      expect(robot.label, isEmpty);
      expect(robot.threshold.controller!.text, '30');
      expect(robot.threshold.enabled, isFalse);
    });

    testWidgets('in German the threshold is written with a comma and read '
        'either way', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await robot.show(
        initial: const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: 2.5,
        ),
        input: calendar,
        locale: const Locale('de'),
      );
      expect(robot.threshold.controller!.text, '2,5');
      await robot.more();
      expect(robot.threshold.controller!.text, '3,5');
      await robot.done();
      expect(outcome.result!.threshold, 3.5);
    });
  });

  group('the preview', () {
    testWidgets('three rows newest first, one line each, the title cut and '
        'the value never; the count on the section label', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        surface: const Size(360, 780),
      );
      expect(robot.rows, rows);
      expect(robot.count, '11 found');
      final shown = tester.widgetList<FormPickerRow>(
        find.descendant(
          of: robot.byId(SemanticsIds.checkNumberPreview),
          matching: find.byWidgetPredicate(
            (w) => w is FormPickerRow && w.label.startsWith('Thu, Dec 3'),
          ),
        ),
      );
      expect(shown.single.singleLine, isTrue);
      expect(shown.single.showChevron, isFalse);
      expect(shown.single.onTap, isNull);
      RenderParagraph paragraph(String text) => tester.renderObject(
        find
            .descendant(
              of: robot.byId(SemanticsIds.checkNumberPreview),
              matching: find.text(text),
            )
            .last,
      );
      expect(paragraph(rows[1].split('|').first).didExceedMaxLines, isTrue);
      expect(paragraph('42.5').didExceedMaxLines, isFalse);
    });

    testWidgets('fewer found: those rows; none: one plain caption and no '
        'count', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: const CheckNumber(key: 'km'),
        input: calendar,
      );
      expect(robot.rows, ['Tue, Dec 1 · Bike|12']);
      expect(robot.count, '1 found');

      await robot.typeLabel('pages');
      await robot.settle();
      expect(robot.rows, isEmpty);
      expect(robot.caption, (
        text: 'Nothing found in the last year',
        error: false,
      ));
      expect(robot.count, isNull);
    });

    testWidgets('each refusal in its own words, in the error style, with no '
        'count', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar);
      expect(robot.caption, (text: 'Enter a label', error: true));
      expect(robot.count, isNull);

      await robot.custom();
      await robot.settle();
      expect(robot.caption, (text: 'Enter a pattern', error: true));
      for (final (pattern, words) in [
        ('(minutes', 'This pattern cannot be read'),
        ('a{101}', 'This pattern is too big — use smaller counts'),
      ]) {
        await robot.typePattern(pattern);
        await robot.settle();
        expect(robot.caption, (text: words, error: true));
        expect(robot.canDone, isFalse);
      }
      await robot.close();

      await robot.show(
        initial: CheckNumber(mode: CheckNumberMode.pattern, key: 'a' * 201),
        input: calendar,
      );
      expect(robot.caption, (
        text: 'The pattern is longer than 200 characters',
        error: true,
      ));
      expect(robot.canDone, isFalse);
    });

    for (final (locale, scale) in [('en', 1.0), ('de', 1.0), ('en', 1.3)]) {
      testWidgets('$locale at $scale on 360 × 780: one height in every '
          'state', (tester) async {
        final robot = CheckNumberRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          await robot.show(
            initial: minutes,
            input: inputOf([run, intervals, bike, log(1)]),
            locale: Locale(locale),
            textScale: scale,
            surface: const Size(360, 780),
          );
          final height = robot.sheetRect.height;
          Future<void> expectHeight(String state) async {
            await robot.settle();
            expect(robot.sheetRect.height, height, reason: state);
          }

          await robot.typeLabel('km');
          await expectHeight('one row');
          await robot.typeLabel('pages');
          await expectHeight('nothing found');
          await robot.typeLabel('');
          await expectHeight('label empty');
          await robot.custom();
          await expectHeight('pattern empty');
          for (final pattern in ['(x', 'a{101}', slow.key, 'a' * 200]) {
            await robot.typePattern(pattern);
            await expectHeight(pattern);
          }
        });
        expect(errors, isEmpty);
      });
    }
  });

  group('the read', () {
    testWidgets('starts at once when the sheet opens, and a keystroke\'s '
        'only after the debounce, which a second keystroke restarts', (
      tester,
    ) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        service: service,
        settle: false,
      );
      expect(service.reads, 1);
      expect(robot.rows, rows, reason: 'read whole in its first slice');
      await robot.settle();
      final reads = service.reads;

      await robot.typeLabel('km');
      await tester.pump(
        CheckMetrics.previewDebounce - const Duration(milliseconds: 1),
      );
      expect(service.reads, reads);
      await robot.typeLabel('kmh');
      await tester.pump(
        CheckMetrics.previewDebounce - const Duration(milliseconds: 1),
      );
      expect(service.reads, reads, reason: 'the second keystroke restarted it');
      await tester.pump(const Duration(milliseconds: 1));
      expect(service.reads, reads + 1);
    });

    testWidgets('a slice a frame: blank before the first preview, the last '
        'one on show while the next is read, Done live in label mode', (
      tester,
    ) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        service: service,
        sliceClock: oneTextClock(),
        settle: false,
      );
      expect(robot.blank, isTrue);
      expect(robot.count, isNull);
      for (var frame = 1; frame < texts; frame++) {
        expect(robot.rows, isEmpty, reason: 'frame $frame');
        await tester.pump();
      }
      expect(service.reads, texts);
      expect(robot.rows, rows);
      await robot.settle();
      final reads = service.reads;

      await robot.typeLabel('km');
      expect(service.reads, reads);
      // The debounce's own slice, and the frame that pump draws.
      await tester.pump(CheckMetrics.previewDebounce);
      expect(service.reads, reads + 2);
      for (var frame = 2; frame < texts; frame++) {
        expect(robot.rows, rows, reason: 'frame $frame');
        expect(robot.canDone, isTrue);
        await tester.pump();
      }
      expect(service.reads, reads + texts);
      expect(robot.rows, ['Tue, Dec 1 · Bike|12']);
    });

    testWidgets('in pattern mode Done waits for the preview of the pattern '
        'as typed', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutesPattern,
        input: calendar,
        sliceClock: oneTextClock(),
      );
      expect(robot.canDone, isTrue);
      await robot.typePattern(r'minutes:\s*(\d+(?:\.\d+)?)');
      expect(robot.canDone, isFalse, reason: 'held from the keystroke on');
      await tester.pump(CheckMetrics.previewDebounce);
      for (var frame = 2; frame < texts; frame++) {
        expect(robot.canDone, isFalse, reason: 'frame $frame');
        expect(robot.rows, isNotEmpty);
        await tester.pump();
      }
      expect(robot.canDone, isTrue);
    });

    testWidgets('a newer keystroke makes the read under way stale: it reads '
        'no further and its rows never show', (tester) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        service: service,
        sliceClock: oneTextClock(),
      );
      await robot.typeLabel('km');
      await tester.pump(CheckMetrics.previewDebounce);
      await tester.pump();
      await robot.typeLabel('pages');
      final reads = service.reads;
      await tester.pump();
      await tester.pump();
      expect(service.reads, reads, reason: 'the stale read stopped');
      await tester.pump(CheckMetrics.previewDebounce);
      while (robot.caption == null) {
        expect(robot.rows, rows, reason: 'never the km rows');
        await tester.pump();
      }
      expect(robot.caption!.text, 'Nothing found in the last year');
    });

    testWidgets('closing during a read leaves nothing running', (tester) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        service: service,
        sliceClock: oneTextClock(),
        settle: false,
      );
      await tester.pump();
      await tester.binding.handlePopRoute();
      final reads = service.reads;
      await tester.pumpAndSettle();
      expect(robot.isOpen, isFalse);
      expect(service.reads, reads);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);

      await robot.show(initial: minutes, input: calendar, service: service);
      await robot.typeLabel('km');
      final typed = service.reads;
      await robot.close();
      await tester.pump(CheckMetrics.previewDebounce * 2);
      expect(service.reads, typed, reason: 'the debounce went with it');
    });
  });

  group('a pattern that runs out (BA, AW, AY)', () {
    testWidgets('one text it runs out on holds Done and says so in place of '
        'the rows, with no count', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: slow,
        input: inputOf([run, intervals, bike, log(1)]),
      );
      expect(robot.caption, (
        text: 'This pattern takes too long on your events',
        error: true,
      ));
      expect(robot.rows, isEmpty);
      expect(robot.count, isNull);
      expect(robot.canDone, isFalse);
    });

    testWidgets('reading twenty texts it runs out on spends nothing', (
      tester,
    ) async {
      final revision = CheckNumberReader.spentRevision;
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: slow, input: inputOf([log(20)]));
      expect(robot.caption!.text, 'This pattern takes too long on your events');
      expect(CheckNumberReader.of(slow).problem, isNull);
      expect(CheckNumberReader.spentRevision, revision);
    });

    void spend() {
      final reader = CheckNumberReader.of(slow);
      for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
        reader.read('${'1' * 1000}spent $i');
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
    }

    testWidgets('a pattern spent this session is forgiven by a preview that '
        'lands clean', (tester) async {
      spend();
      final revision = CheckNumberReader.spentRevision;
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: slow, input: calendar);
      expect(robot.rows, isNotEmpty);
      expect(robot.canDone, isTrue);
      expect(CheckNumberReader.of(slow).problem, isNull);
      expect(CheckNumberReader.spentRevision, greaterThan(revision));
    });

    testWidgets('and not by one that still runs out', (tester) async {
      spend();
      final revision = CheckNumberReader.spentRevision;
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: slow, input: inputOf([log(20)]));
      expect(robot.canDone, isFalse);
      expect(CheckNumberReader.of(slow).problem, CheckPatternProblem.ranOut);
      expect(CheckNumberReader.spentRevision, revision);
    });
  });

  group('the seed (AU)', () {
    testWidgets('switching on with no pattern seeds it from the label, and '
        'the seed reads what the label read', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      await robot.custom();
      await robot.settle();
      expect(robot.pattern, CheckPattern.seedFrom('minutes'));
      expect(robot.label, 'minutes');
      expect(robot.rows, rows);
      expect(robot.canDone, isTrue);
    });

    testWidgets('a blank label seeds nothing', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar);
      await robot.typeLabel('   ');
      await robot.custom();
      await robot.settle();
      expect(robot.pattern, isEmpty);
      expect(robot.caption, (text: 'Enter a pattern', error: true));
    });

    testWidgets('a pattern already typed is kept, flips keep both texts, '
        'and Done stores the live mode\'s', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await robot.show(
        initial: minutesPattern,
        input: calendar,
      );
      await robot.custom();
      await robot.settle();
      expect(robot.patternEnabled, isFalse);
      await robot.typeLabel('km');
      await robot.custom();
      await robot.settle();
      expect(robot.pattern, minutesPattern.key, reason: 'not seeded over');
      expect(robot.label, 'km');
      await robot.custom();
      await robot.settle();
      expect(robot.pattern, minutesPattern.key);
      await robot.done();
      expect(outcome.result, const CheckNumber(key: 'km'));
    });
  });

  group('disabled, not absent', () {
    testWidgets('the field the mode does not read is dimmed in place', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      expect(robot.labelEnabled, isTrue);
      expect(robot.patternEnabled, isFalse);
      expect(
        opacityOf(tester, robot.byId(SemanticsIds.checkNumberPattern)),
        FormMetrics.disabledOpacity,
      );
      await robot.custom();
      expect(robot.labelEnabled, isFalse);
      expect(robot.patternEnabled, isTrue);
      expect(
        opacityOf(tester, robot.byId(SemanticsIds.checkNumberLabel)),
        FormMetrics.disabledOpacity,
      );
    });

    testWidgets('the threshold is live under a "times" use only and keeps '
        'its value; − stops at 0 and + at the ceiling', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      expect(robot.threshold.enabled, isFalse);
      expect(robot.threshold.controller!.text, '30');
      await robot.pickUse(CheckNumberUse.timesAtLeast);
      expect(robot.threshold.enabled, isTrue);
      await robot.typeThreshold('0');
      expect(robot.threshold.onDecrement, isNull);
      expect(robot.threshold.onIncrement, isNotNull);
      await robot.typeThreshold('${CheckMetrics.targetMax}');
      expect(robot.threshold.onIncrement, isNull);
      await robot.less();
      expect(robot.threshold.controller!.text, '${CheckMetrics.targetMax - 1}');
      await robot.pickUse(CheckNumberUse.total);
      expect(robot.threshold.enabled, isFalse);
      expect(robot.threshold.controller!.text, '${CheckMetrics.targetMax - 1}');
    });
  });

  semanticsAndSizes(calendar: () => calendar, minutes: minutes);
}

void semanticsAndSizes({
  required CheckReportInput Function() calendar,
  required CheckNumber minutes,
}) {
  group('semantics', () {
    testWidgets('every id of the sheet, the menu\'s items among them', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar());
      for (final id in [
        SemanticsIds.checkNumberClose,
        SemanticsIds.checkNumberDone,
        SemanticsIds.checkNumberPreview,
        SemanticsIds.checkNumberLabel,
        SemanticsIds.checkNumberPattern,
        SemanticsIds.checkNumberCustom,
        SemanticsIds.checkNumberUse,
        SemanticsIds.checkNumberThreshold,
        SemanticsIds.checkNumberLess,
        SemanticsIds.checkNumberMore,
      ]) {
        expect(robot.byId(id), findsOneWidget, reason: id);
      }
      await tester.tap(robot.byId(SemanticsIds.checkNumberUse));
      await tester.pumpAndSettle();
      for (final use in CheckNumberUse.values) {
        expect(
          find.bySemanticsIdentifier(SemanticsIds.checkNumberUseItem(use.name)),
          findsOneWidget,
          reason: use.name,
        );
      }
      handle.dispose();
    });

    testWidgets('a preview row is one read node, never a button nor a live '
        'region; a problem is a live region', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar());
      final row = tester
          .getSemantics(find.text('Fri, Dec 4 · Morning run'))
          .getSemanticsData();
      expect(row.label, contains('Fri, Dec 4 · Morning run'));
      expect(row.label, contains('40'));
      expect(row.flagsCollection.isButton, isFalse);
      expect(row.flagsCollection.isLiveRegion, isFalse);
      expect(row.hasAction(SemanticsAction.tap), isFalse);

      await robot.typeLabel('');
      await robot.settle();
      final problem = tester
          .getSemantics(find.text('Enter a label').last)
          .getSemanticsData();
      expect(problem.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    for (final dark in [false, true]) {
      testWidgets('the tap-target, label and contrast guidelines, '
          '${dark ? 'dark' : 'light'}', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: minutes,
          input: calendar(),
          surface: const Size(360, 780),
          dark: dark,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  });

  group('sizes', () {
    for (final (locale, scale, surface) in [
      ('de', 2.0, const Size(360, 780)),
      ('ro', 1.0, const Size(360, 780)),
      ('en', 1.0, const Size(412, 915)),
    ]) {
      testWidgets('$locale at $scale on $surface: no overflow, and one height '
          'in every state', (tester) async {
        final robot = CheckNumberRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          await robot.show(
            initial: minutes,
            input: calendar(),
            locale: Locale(locale),
            textScale: scale,
            surface: surface,
          );
          final height = robot.sheetRect.height;
          await robot.typeLabel('');
          await robot.settle();
          expect(robot.sheetRect.height, height);
          await robot.custom();
          await robot.typePattern('(x');
          await robot.settle();
          expect(robot.sheetRect.height, height);
          await robot.pickUse(CheckNumberUse.timesAtLeast);
          expect(robot.sheetRect.height, height);
        });
        expect(errors, isEmpty);
      });
    }

    for (final custom in [false, true]) {
      testWidgets('with a 300 dp keyboard on 360 × 780 the '
          '${custom ? 'pattern' : 'label'} field is above it and the preview '
          'whole', (tester) async {
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: minutes,
          input: calendar(),
          surface: const Size(360, 780),
        );
        if (custom) await robot.custom();
        final id = custom
            ? SemanticsIds.checkNumberPattern
            : SemanticsIds.checkNumberLabel;
        await tester.tap(
          find.descendant(
            of: robot.byId(id),
            matching: find.byType(EditableText),
          ),
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        const top = 780.0 - 300;
        expect(
          tester
              .getRect(
                find.descendant(
                  of: robot.byId(id),
                  matching: find.byType(EditableText),
                ),
              )
              .bottom,
          lessThanOrEqualTo(top),
        );
        final preview = tester.getRect(
          robot.byId(SemanticsIds.checkNumberPreview),
        );
        final header = tester.getRect(
          robot.byId(SemanticsIds.checkNumberClose),
        );
        expect(preview.top, greaterThanOrEqualTo(header.bottom));
        expect(preview.bottom, lessThanOrEqualTo(top));
      });
    }
  });
}

/// The opacity the nearest [Opacity] above [finder] draws it at.
double opacityOf(WidgetTester tester, Finder finder) => tester
    .widget<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)).first,
    )
    .opacity;
