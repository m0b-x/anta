import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderBox, RenderParagraph;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/widgets/calendar_check_number_sheet.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_number_robot.dart';
import 'support/layout_errors.dart';

/// A report service that counts the preview's reads, one per slice, and
/// keeps what the sheet forgave.
class _CountingService extends CalendarCheckReportService {
  int reads = 0;
  final List<CheckNumber> forgiven = [];

  @override
  CheckPreview preview(
    CheckRule rule,
    CheckReportInput input, {
    required int rows,
  }) {
    reads++;
    return super.preview(rule, input, rows: rows);
  }

  @override
  void forgive(CheckNumber number) {
    forgiven.add(number);
    super.forgive(number);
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
  // An event with no title, older than the run: with it the run's minutes
  // are found twelve times.
  final untitled = CalendarEvent(
    id: 'untitled',
    title: '',
    categoryId: 'friends',
    startDate: day(2026, 11, 20),
    rule: const OneTimeRecurrence(),
    description: 'minutes: 7',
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

    testWidgets('a held Done says why in its hint, and a live one says '
        'nothing (BT)', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNumberRobot(tester);
      String hint() => tester
          .getSemantics(robot.byId(SemanticsIds.checkNumberDone))
          .getSemanticsData()
          .hint;
      void expectHeld(String words, String reason) {
        expect(robot.canDone, isFalse, reason: reason);
        expect(hint(), words, reason: reason);
      }

      void expectLive(String reason) {
        expect(robot.canDone, isTrue, reason: reason);
        expect(hint(), isEmpty, reason: reason);
      }

      await robot.show(input: calendar);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CalendarCheckNumberSheet)),
      )!;
      expectHeld('Enter a label', 'the label\'s first ask');
      await robot.typeLabel('minutes');
      expectLive('a label');
      await robot.typeLabel('');
      expectHeld('Enter a label', 'the label refused');
      await robot.typeLabel('minutes');
      await robot.pickUse(CheckNumberUse.timesAtLeast);
      await robot.typeThreshold('');
      expectHeld('Enter a number', 'an emptied threshold');
      await robot.typeThreshold('3');
      expectLive('a threshold');
      await robot.custom();
      await robot.typePattern('(x');
      expectHeld(l10n.calendarCheckPatternInvalid, 'a pattern refused');
      await robot.typePattern(r'minutes:?\s*(\d+)');
      expectHeld('Reading…', 'a preview not landed');
      await robot.settle();
      expectLive('a pattern read clean');
      await robot.close();

      await robot.show(initial: slow, input: inputOf([run, log(1)]));
      expectHeld(
        'This pattern takes too long on your events',
        'a text run out on',
      );
      await robot.close();

      await robot.show(input: calendar);
      await robot.custom();
      expectHeld('Enter a pattern', 'the pattern\'s first ask');
      await robot.close();
      handle.dispose();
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

    testWidgets('each refusal in its own words, with no count: a field not '
        'yet edited asks, every other refusal is in the error style', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar);
      expect(robot.caption, (text: 'Enter a label', error: false));
      expect(robot.count, isNull);

      await robot.custom();
      await robot.settle();
      expect(robot.caption, (text: 'Enter a pattern', error: false));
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

    for (final (locale, scale, label) in [
      ('en', 1.0, 'Fri, Dec 4 · Morning run\n40'),
      ('en', 2.0, '12/4 · Morning run\n40'),
      ('de', 1.0, 'Fr., 4. Dez. · Morning run\n40'),
      ('de', 2.0, '4.12. · Morning run\n40'),
    ]) {
      testWidgets('$locale at $scale a row reads its day '
          '${scale > 1 ? 'short' : 'with its weekday'}, its title and its '
          'value', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: minutes,
          input: calendar,
          locale: Locale(locale),
          textScale: scale,
        );
        final day = label.split('\n').first;
        expect(robot.rows.first, '$day|40');
        expect(
          tester.getSemantics(find.text(day).last).getSemanticsData().label,
          label,
        );
        handle.dispose();
      });
    }

    testWidgets('an event with no title reads its day alone', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: inputOf([untitled]));
      expect(robot.rows, ['Fri, Nov 20|7']);
    });

    testWidgets('the rows carry no glyph: every hairline starts at the plain '
        'inset', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      final hairlines = tester.widgetList<Divider>(
        find.descendant(
          of: robot.byId(SemanticsIds.checkNumberPreview),
          matching: find.byType(Divider),
        ),
      );
      expect(hairlines, isNotEmpty);
      for (final hairline in hairlines) {
        expect(hairline.indent, FormMetrics.dividerIndentPlain);
      }
    });

    testWidgets('a keystroke builds no new candidate: the slots keep the '
        'lists the sheet built for its locale, theme and text scale', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      List<List<Widget>> candidates() => [
        for (final slot in tester.widgetList<FormCaptionSlot>(
          find.descendant(
            of: find.byType(CalendarCheckNumberSheet),
            matching: find.byType(FormCaptionSlot),
          ),
        ))
          slot.candidates,
      ];
      final before = candidates();
      expect(before, hasLength(3), reason: 'the count, the preview, the use');
      await robot.typeLabel('km');
      await robot.settle();
      await robot.typeLabel('');
      final after = candidates();
      for (var i = 0; i < before.length; i++) {
        expect(identical(before[i], after[i]), isTrue, reason: 'slot $i');
      }
    });
  });

  group('the first screen asks, it does not accuse (BG)', () {
    bool live(WidgetTester tester, String text) => tester
        .getSemantics(find.text(text).last)
        .getSemanticsData()
        .flagsCollection
        .isLiveRegion;

    testWidgets('a new number opens on a neutral ask, not announced, with '
        'Done held', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar);
      expect(robot.caption, (text: 'Enter a label', error: false));
      expect(live(tester, 'Enter a label'), isFalse);
      expect(robot.canDone, isFalse);
      handle.dispose();
    });

    testWidgets('a stored number opens on its rows', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar);
      expect(robot.caption, isNull);
      expect(robot.rows, rows);
    });

    testWidgets('typing then emptying the label refuses it at once, in the '
        'error style and announced; typing again clears it in that frame '
        'and the last rows stay until the new read lands', (tester) async {
      final handle = tester.ensureSemantics();
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar, service: service);
      await robot.typeLabel('minutes');
      await robot.settle();
      expect(robot.rows, rows);
      await robot.typeLabel('');
      expect(robot.caption, (text: 'Enter a label', error: true));
      expect(live(tester, 'Enter a label'), isTrue);
      expect(robot.rows, isEmpty);
      expect(robot.canDone, isFalse);
      final reads = service.reads;
      await tester.pump(CheckMetrics.previewDebounce * 2);
      expect(service.reads, reads, reason: 'a refusal starts no read');

      await robot.typeLabel('km');
      expect(robot.caption, isNull);
      expect(robot.rows, rows, reason: 'the last result stays');
      expect(robot.canDone, isTrue);
      await robot.settle();
      expect(robot.rows, ['Tue, Dec 1 · Bike|12']);
      handle.dispose();
    });

    testWidgets('pattern mode the same: a flip with nothing to seed from '
        'asks; an emptied or broken pattern is refused at once', (
      tester,
    ) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(input: calendar, service: service);
      await robot.custom();
      expect(robot.caption, (text: 'Enter a pattern', error: false));
      await robot.typePattern(minutesPattern.key);
      await robot.settle();
      expect(robot.rows, rows);
      await robot.typePattern('');
      expect(robot.caption, (text: 'Enter a pattern', error: true));
      await robot.typePattern('(minutes');
      expect(robot.caption, (text: 'This pattern cannot be read', error: true));
      final reads = service.reads;
      await tester.pump(CheckMetrics.previewDebounce * 2);
      expect(service.reads, reads, reason: 'a refusal starts no read');
      await robot.typePattern('km (\\d+)');
      expect(robot.caption, isNull);
      expect(robot.rows, rows, reason: 'the last result stays');
      expect(robot.canDone, isFalse, reason: 'a pattern waits for its own');
    });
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

    testWidgets('a read made stale before its next slice leaves that slice '
        'nowhere: the next read takes one slice a frame', (tester) async {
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
      // A keystroke with no frame after it: the stale read's next slice is
      // still scheduled when the next read starts.
      await tester.enterText(
        find.descendant(
          of: robot.byId(SemanticsIds.checkNumberLabel),
          matching: find.byType(EditableText),
        ),
        'kmh',
      );
      final reads = service.reads;
      await tester.pump(CheckMetrics.previewDebounce);
      expect(service.reads, reads + 2, reason: 'its own slice and one frame');
      for (var frame = 1; frame < 4; frame++) {
        await tester.pump();
        expect(service.reads, reads + 2 + frame, reason: 'frame $frame');
      }
    });

    testWidgets('a whole, clean read forgives through the service — never a '
        'read still in slices, nor one that ran out', (tester) async {
      final service = _CountingService();
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar,
        service: service,
        sliceClock: oneTextClock(),
        settle: false,
      );
      for (var frame = 1; frame < texts; frame++) {
        expect(service.forgiven, isEmpty, reason: 'frame $frame');
        await tester.pump();
      }
      expect(service.forgiven, [minutes]);
      await robot.close();

      final ranOut = _CountingService();
      await robot.show(
        initial: slow,
        input: inputOf([run, intervals, bike, log(1)]),
        service: ranOut,
      );
      expect(robot.caption!.text, 'This pattern takes too long on your events');
      expect(ranOut.forgiven, isEmpty);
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

    // BU: a read of no text has not run the pattern, so it earns nothing.
    final blank = CalendarEvent(
      id: 'blank',
      title: 'Blank',
      categoryId: 'friends',
      startDate: day(2026, 12, 2),
      rule: const OneTimeRecurrence(),
      description: '',
    );
    final bare = CalendarEvent(
      id: 'bare',
      title: 'Bare',
      categoryId: 'friends',
      startDate: day(2026, 12, 1),
      rule: const OneTimeRecurrence(),
    );
    for (final (name, events, forgiven) in [
      ('one clean text', [bike], true),
      ('no text at all', <CalendarEvent>[], false),
      ('only empty texts', [blank, bare], false),
    ]) {
      testWidgets('a spent pattern whose preview reads $name is '
          '${forgiven ? '' : 'not '}forgiven (BU)', (tester) async {
        spend();
        final service = _CountingService();
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: slow,
          input: inputOf(events),
          service: service,
        );
        expect(robot.blank, isFalse, reason: 'the read has landed');
        expect(service.forgiven, forgiven ? [slow] : isEmpty);
        expect(
          CheckNumberReader.of(slow).problem,
          forgiven ? isNull : CheckPatternProblem.ranOut,
        );
      });
    }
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
      expect(robot.caption, (text: 'Enter a pattern', error: false));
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

  group('the threshold (BJ)', () {
    Future<CheckNumberOutcome> open(CheckNumberRobot robot) async {
      final outcome = await robot.show(
        initial: const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: 12,
        ),
        input: calendar,
      );
      return outcome;
    }

    void blur() => FocusManager.instance.primaryFocus?.unfocus();

    for (final typed in ['', '.', ',']) {
      testWidgets('"$typed" holds Done while the field has the focus; the '
          'focus leaving gives back the last value', (tester) async {
        final robot = CheckNumberRobot(tester);
        await open(robot);
        await robot.typeThreshold('7');
        await robot.typeThreshold(typed);
        expect(robot.canDone, isFalse);
        blur();
        await tester.pump();
        expect(robot.threshold.controller!.text, '7');
        expect(robot.canDone, isTrue);
      });
    }

    // Decided (BJ): the tap that lands on a held Done is a tap outside the
    // field; the value comes back and Done turns live under the finger,
    // but the press began on a held button and does nothing. A frame runs
    // between the finger's down and up, as on a phone.
    testWidgets('a tap on the held Done gives the value back and leaves the '
        'sheet open; a second tap returns the number with it', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await open(robot);
      await robot.typeThreshold('7');
      await robot.typeThreshold('');
      expect(robot.canDone, isFalse);

      final press = await tester.startGesture(
        tester.getCenter(robot.byId(SemanticsIds.checkNumberDone)),
      );
      await tester.pump();
      await press.up();
      await tester.pumpAndSettle();
      expect(robot.isOpen, isTrue);
      expect(outcome.returned, isFalse);
      expect(robot.threshold.controller!.text, '7');
      expect(robot.canDone, isTrue);

      await robot.done();
      expect(
        outcome.result,
        const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: 7,
        ),
      );
    });

    testWidgets('− and + from an emptied field step from the last value', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await open(robot);
      await robot.typeThreshold('');
      expect(robot.threshold.onDecrement, isNotNull);
      await robot.more();
      expect(robot.threshold.controller!.text, '13');
      await robot.typeThreshold('');
      await robot.less();
      expect(robot.threshold.controller!.text, '12');
    });

    testWidgets('a use that takes none gives an emptied field its value '
        'back', (tester) async {
      final robot = CheckNumberRobot(tester);
      await open(robot);
      await robot.typeThreshold('');
      await robot.pickUse(CheckNumberUse.total);
      expect(robot.threshold.controller!.text, '12');
      await robot.pickUse(CheckNumberUse.timesAtMost);
      expect(robot.canDone, isTrue);
    });

    testWidgets('one typed past the ceiling is stored as the ceiling, and + '
        'is off there', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await open(robot);
      await robot.typeThreshold('${CheckMetrics.targetMax}.5');
      expect(robot.threshold.onIncrement, isNull);
      await robot.done();
      expect(outcome.result!.threshold, CheckMetrics.targetMax);
    });

    testWidgets('999999.99 under a "times" use shows as typed and is stored '
        'as the ceiling (SC4)', (tester) async {
      final robot = CheckNumberRobot(tester);
      final outcome = await open(robot);
      await robot.typeThreshold(CheckMetrics.targetTemplate);
      expect(robot.threshold.controller!.text, '999999.99');
      expect(robot.threshold.value, '999999.99');
      expect(robot.threshold.onIncrement, isNull);
      expect(robot.canDone, isTrue);
      await robot.done();
      expect(
        outcome.result,
        const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: CheckMetrics.targetMax,
        ),
      );
    });
  });

  semanticsAndSizes(
    calendar: () => calendar,
    withLog: () => inputOf([run, intervals, bike, log(1)]),
    twelve: () => inputOf([run, intervals, bike, untitled]),
    minutes: minutes,
    slow: slow,
  );
}

/// [withLog] adds a log the slow pattern runs out on; [twelve] an untitled
/// event that makes the minutes found twelve times.
void semanticsAndSizes({
  required CheckReportInput Function() calendar,
  required CheckReportInput Function() withLog,
  required CheckReportInput Function() twelve,
  required CheckNumber minutes,
  required CheckNumber slow,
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

  // In Roboto, as on a phone (`sheets.md` §4.2, §4.3): the test font's
  // wider glyphs stack the stepper and wrap the labels, so its heights say
  // nothing of the sheet's. Last in the file: the fonts stay loaded.
  group('sizes, in the real fonts', () {
    setUpAll(loadGoldenFonts);

    const phone = Size(360, 780);
    final clamp = phone.height * FormMetrics.sheetHeightFactor;
    const slot = 146.0;
    const slotLarge = 158.0;

    Finder sheet() => find.byType(CalendarCheckNumberSheet);

    for (final (locale, scale, surface, expected) in [
      ('en', 1.0, phone, 605.0),
      ('de', 1.0, phone, 605.0),
      ('ro', 1.0, phone, null),
      ('en', 1.0, const Size(412, 915), 605.0),
      ('en', 1.3, phone, 629.0),
      ('de', 1.3, phone, 647.0),
      ('ro', 1.3, phone, null),
      ('en', 2.0, phone, clamp),
      ('de', 2.0, phone, clamp),
      ('ro', 2.0, phone, clamp),
    ]) {
      testWidgets('$locale at $scale on $surface: '
          '${expected?.toStringAsFixed(1) ?? 'one height'} in every state of '
          'the slot and under every use, no overflow', (tester) async {
        final robot = CheckNumberRobot(tester);
        late double height;
        final errors = await layoutErrorsDuring(() async {
          await robot.show(
            input: withLog(),
            locale: Locale(locale),
            textScale: scale,
            surface: surface,
          );
          height = robot.sheetRect.height;
          if (expected != null) {
            expect(height, moreOrLessEquals(expected, epsilon: 0.5));
          }
          expect(
            tester.getSize(robot.byId(SemanticsIds.checkNumberPreview)).height,
            moreOrLessEquals(scale < 2 ? slot : slotLarge, epsilon: 0.5),
          );
          Future<void> expectHeight(String state) async {
            await robot.settle();
            expect(robot.sheetRect.height, height, reason: state);
          }

          await robot.typeLabel('minutes');
          await expectHeight('rows');
          await robot.typeLabel('km');
          await expectHeight('one row');
          await robot.typeLabel('pages');
          await expectHeight('nothing found');
          await robot.typeLabel('');
          await expectHeight('label refused');
          await robot.custom();
          await expectHeight('pattern asked');
          for (final pattern in ['(x', 'a{101}', slow.key, '']) {
            await robot.typePattern(pattern);
            await expectHeight(pattern);
          }
          for (final use in CheckNumberUse.values) {
            await robot.pickUse(use);
            expect(robot.sheetRect.height, height, reason: use.name);
          }
        });
        expect(errors, isEmpty);
        // The field's own cap cuts a typed pattern at the limit, so one too
        // long comes only from a stored number.
        await robot.close();
        await robot.show(
          initial: CheckNumber(
            mode: CheckNumberMode.pattern,
            key: 'a' * (CheckMetrics.patternMaxLength + 1),
          ),
          input: withLog(),
          locale: Locale(locale),
          textScale: scale,
          surface: surface,
        );
        expect(robot.caption!.error, isTrue);
        expect(robot.sheetRect.height, height, reason: 'too long');
      });
    }

    for (final locale in ['en', 'de', 'ro']) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('$locale at $scale: the section label is one height with '
            'a count of 12, of 1, with none, and in its 9,999 template', (
          tester,
        ) async {
          final robot = CheckNumberRobot(tester);
          await robot.show(
            initial: minutes,
            input: twelve(),
            locale: Locale(locale),
            textScale: scale,
            surface: phone,
          );
          final box = find
              .descendant(of: sheet(), matching: find.byType(FormCaptionSlot))
              .first;
          FormCaptionSlot label() => tester.widget<FormCaptionSlot>(box);
          double heightOf(Widget widget) =>
              tester.getSize(find.byWidget(widget)).height;
          // The box is its tallest template's, and no count outgrows it.
          final height = tester.getSize(box).height;
          expect(label().candidates.map(heightOf).reduce(math.max), height);
          expect(robot.count, contains('12'));
          expect(heightOf(label().child), lessThanOrEqualTo(height));
          await robot.typeLabel('km');
          await robot.settle();
          expect(robot.count, contains('1'));
          expect(tester.getSize(box).height, height, reason: '1');
          await robot.typeLabel('pages');
          await robot.settle();
          expect(robot.count, isNull);
          expect(tester.getSize(box).height, height, reason: 'none');
          if (locale == 'de' && scale == 1.3) {
            expect(robot.sheetRect.height, moreOrLessEquals(647, epsilon: 0.5));
            for (final paragraph in tester.renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byWidget(label().child),
                matching: find.byType(RichText),
              ),
            )) {
              // One line: the height the text takes with no width bound.
              final line = TextPainter(
                text: paragraph.text,
                textDirection: paragraph.textDirection,
                textScaler: paragraph.textScaler,
              )..layout();
              expect(paragraph.size.height, line.height);
              line.dispose();
            }
          }
        });
      }
    }

    for (final locale in ['en', 'de', 'ro']) {
      testWidgets('$locale at 2.0: no count up to 9,999 draws the label taller '
          'than its templates', (tester) async {
        late AppLocalizations l10n;
        Widget labels(Iterable<int> counts) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final count in counts)
              FormSectionLabel(
                text: l10n.calendarCheckPreviewSection,
                trailing: l10n.calendarCheckPreviewCount(count),
              ),
          ],
        );
        double tallest() => tester
            .renderObjectList<RenderBox>(find.byType(FormSectionLabel))
            .map((label) => label.size.height)
            .reduce(math.max);
        Future<double> tallestOf(Iterable<int> counts) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              locale: Locale(locale),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) {
                  l10n = AppLocalizations.of(context)!;
                  return MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: const TextScaler.linear(2.0)),
                    // The sheet's body width on 360 dp.
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: phone.width - 2 * RowMetrics.groupInset,
                        child: SingleChildScrollView(child: labels(counts)),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
          return tallest();
        }

        final templates = await tallestOf(CheckMetrics.previewCountTemplates);
        final every = await tallestOf([
          for (
            var count = 1;
            count <= CheckMetrics.previewCountTemplate;
            count++
          )
            count,
        ]);
        expect(every, templates);
      });
    }

    // The preview sits at 160–306 at 1.0; the header's larger title moves
    // it 4 dp down at 1.3. At 2.0 the label row ended under the keyboard
    // (471.4–539.4) until the sheet revealed it itself (BY): it sits at the
    // spec's 412–480.
    for (final (scale, custom, rowTop, rowBottom, previewAtSpec) in [
      (1.0, false, 344.0, 392.0, true),
      (1.0, true, 393.0, 441.0, true),
      (1.3, true, null, 461.0, false),
      (2.0, false, 412.0, 480.0, false),
    ]) {
      testWidgets('at $scale with a 300 dp keyboard on 360 × 780 the '
          '${custom ? 'pattern' : 'label'} row sits at '
          '${rowTop ?? '…'}–$rowBottom, the preview whole', (tester) async {
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: minutes,
          input: calendar(),
          textScale: scale,
          surface: phone,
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
        final row = tester.getRect(
          find.ancestor(
            of: robot.byId(id),
            matching: find.byType(FormEntryRow),
          ),
        );
        if (rowTop != null) {
          expect(row.top, moreOrLessEquals(rowTop, epsilon: 0.5));
        }
        expect(row.bottom, moreOrLessEquals(rowBottom, epsilon: 0.5));
        final preview = tester.getRect(
          robot.byId(SemanticsIds.checkNumberPreview),
        );
        if (previewAtSpec) {
          expect(preview.top, moreOrLessEquals(160, epsilon: 0.5));
          expect(preview.bottom, moreOrLessEquals(306, epsilon: 0.5));
        } else {
          final header = tester.getRect(
            robot.byId(SemanticsIds.checkNumberClose),
          );
          expect(preview.top, greaterThanOrEqualTo(header.bottom));
          expect(preview.bottom, lessThanOrEqualTo(row.top));
        }
      });
    }

    // BY: the sheet reveals the focused field's row itself, since the
    // framework's caret reveal counts the clearance under the keyboard as
    // visible. Only what was under the keyboard scrolls, and a keyboard
    // going down leaves nothing scrolled past what the content needs.
    ScrollPosition scrollOf(WidgetTester tester) => tester
        .widget<SingleChildScrollView>(
          find
              .descendant(
                of: sheet(),
                matching: find.byType(SingleChildScrollView),
              )
              .first,
        )
        .controller!
        .position;
    const timesMinutes = CheckNumber(
      key: 'minutes',
      use: CheckNumberUse.timesAtLeast,
      threshold: 12,
    );
    final fields = [
      (name: 'label', id: SemanticsIds.checkNumberLabel, row: FormEntryRow),
      (name: 'pattern', id: SemanticsIds.checkNumberPattern, row: FormEntryRow),
      (
        name: 'threshold',
        id: SemanticsIds.checkNumberThreshold,
        row: FormStepperRow,
      ),
    ];
    Future<Finder> focus(
      WidgetTester tester,
      CheckNumberRobot robot,
      ({String name, String id, Type row}) field,
    ) async {
      if (field.name == 'pattern') {
        // Tapped where it is: the robot's tap scrolls the switch to the top.
        await tester.tap(robot.byId(SemanticsIds.checkNumberCustom));
        await tester.pumpAndSettle();
      }
      final editable = find.descendant(
        of: robot.byId(field.id),
        matching: find.byType(EditableText),
      );
      // Only as far as the field's bottom edge, as a thumb would: a field on
      // show is not moved.
      await Scrollable.ensureVisible(
        tester.element(editable),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await tester.pumpAndSettle();
      await tester.tap(editable);
      await tester.pumpAndSettle();
      return find.ancestor(
        of: robot.byId(field.id),
        matching: find.byType(field.row),
      );
    }

    // Measured offsets: where the keyboard's going down leaves the sheet —
    // clamped to the content once its clearance is gone — and where it
    // lands when it rises again on the same field.
    const settled = {
      'label 1.0': (0.0, 0.0),
      'label 1.3': (0.0, 0.0),
      'label 2.0': (59.4, 59.4),
      'pattern 1.0': (0.0, 0.0),
      'pattern 1.3': (0.0, 0.0),
      'pattern 2.0': (128.4, 128.4),
      'threshold 1.0': (0.0, 145.4),
      'threshold 1.3': (0.0, 169.4),
      'threshold 2.0': (210.4, 468.4),
    };
    for (final field in fields) {
      for (final scale in [1.0, 1.3, 2.0]) {
        // Measured as built before BY: the label and the pattern rows were
        // clear of the keyboard at 1.0 and 1.3; the label at 2.0 and the
        // threshold at every scale were under it.
        final under = field.name == 'threshold' || scale == 2.0;
        testWidgets('at $scale on 360 × 780 the ${field.name} row is '
            '${under ? 'revealed above' : 'left where it is, clear of'} a '
            '300 dp keyboard, and lands where it did when it rises again', (
          tester,
        ) async {
          final robot = CheckNumberRobot(tester);
          await robot.show(
            initial: field.name == 'threshold' ? timesMinutes : minutes,
            input: calendar(),
            textScale: scale,
            surface: phone,
          );
          final row = await focus(tester, robot, field);
          final before = scrollOf(tester).pixels;
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final rect = tester.getRect(row);
          final header = tester.getRect(
            robot.byId(SemanticsIds.checkNumberClose),
          );
          expect(rect.bottom, lessThanOrEqualTo(phone.height - 300 + 0.01));
          expect(rect.top, greaterThanOrEqualTo(header.bottom));
          if (under) {
            // Just far enough: the row's bottom meets the keyboard's top.
            expect(rect.bottom, moreOrLessEquals(480, epsilon: 0.5));
            expect(scrollOf(tester).pixels, greaterThan(before));
          } else {
            expect(scrollOf(tester).pixels, before);
          }

          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          final (down, again) = settled['${field.name} $scale']!;
          expect(
            scrollOf(tester).pixels,
            moreOrLessEquals(down, epsilon: 0.01),
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          expect(
            scrollOf(tester).pixels,
            moreOrLessEquals(again, epsilon: 0.01),
          );
        });
      }
    }

    // The threshold is the sheet's last row, under the keyboard's top at 579
    // on this phone too: it is the one field revealed here.
    testWidgets('at 412 × 915 a 336 dp keyboard scrolls nothing for the '
        'label and the pattern, and reveals the threshold', (tester) async {
      for (final field in fields) {
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: field.name == 'threshold' ? timesMinutes : minutes,
          input: calendar(),
          surface: const Size(412, 915),
        );
        final row = await focus(tester, robot, field);
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(row).bottom,
          lessThanOrEqualTo(915.0 - 336),
          reason: field.name,
        );
        expect(
          scrollOf(tester).pixels,
          field.name == 'threshold' ? greaterThan(0) : 0,
          reason: field.name,
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await robot.close();
      }
    });

    testWidgets('a sheet gone before the reveal\'s frame throws nothing', (
      tester,
    ) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(initial: minutes, input: calendar(), surface: phone);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      // The focus's listener asks for the reveal after the next frame; the
      // sheet is gone in that very frame.
      await tester.tap(
        find.descendant(
          of: robot.byId(SemanticsIds.checkNumberLabel),
          matching: find.byType(EditableText),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('de at 2.0: no text of the sheet is cut but the preview '
        'rows\' titles, over rows and over nothing found', (tester) async {
      final robot = CheckNumberRobot(tester);
      await robot.show(
        initial: minutes,
        input: calendar(),
        locale: const Locale('de'),
        textScale: 2.0,
        surface: phone,
      );
      // The entry row keeps a hint to one line, and the label's is cut at
      // this size; the field holds text in these states, so it is not on
      // show.
      final hints = {
        AppLocalizations.of(tester.element(sheet()))!.calendarCheckLabelHint,
      };
      void expectNoneCut(String state) {
        final titles = tester
            .renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.descendant(
                  of: robot.byId(SemanticsIds.checkNumberPreview),
                  matching: find.byType(FormPickerRow),
                ),
                matching: find.byType(RichText),
              ),
            )
            .toSet();
        expect(
          [
            for (final paragraph in tester.renderObjectList<RenderParagraph>(
              find.descendant(of: sheet(), matching: find.byType(RichText)),
            ))
              if (!titles.contains(paragraph) &&
                  !hints.contains(paragraph.text.toPlainText()) &&
                  paragraph.didExceedMaxLines)
                paragraph.text.toPlainText(),
          ],
          isEmpty,
          reason: state,
        );
      }

      expectNoneCut('rows');
      await robot.typeLabel('pages');
      await robot.settle();
      expectNoneCut('nothing found');
    });

    // The uses decide beside or under "Use" together (BO): a short one never
    // sits one line high in the sizer's two-line slot. The two "times" uses
    // wrap at German and Romanian 2.0 and the sizer keeps their second line:
    // every other use is the stacked row one value line shorter.
    const times = {CheckNumberUse.timesAtLeast, CheckNumberUse.timesAtMost};
    for (final (locale, scale, wrapping) in [
      ('en', 1.0, const <CheckNumberUse>{}),
      ('en', 1.3, const <CheckNumberUse>{}),
      ('de', 1.3, const <CheckNumberUse>{}),
      ('de', 2.0, times),
      ('ro', 2.0, times),
    ]) {
      testWidgets('$locale at $scale: the Use row fills its slot under every '
          'use that does not wrap', (tester) async {
        final robot = CheckNumberRobot(tester);
        await robot.show(
          initial: minutes,
          input: withLog(),
          locale: Locale(locale),
          textScale: scale,
          surface: phone,
        );
        final live = find
            .ancestor(
              of: robot.byId(SemanticsIds.checkNumberUse),
              matching: find.byType(FormPickerRow),
            )
            .first;
        final slot = find
            .ancestor(of: live, matching: find.byType(CheckSizedRow))
            .first;
        final valueLine = TextScaler.linear(
          scale,
        ).scale(FormMetrics.labelLineHeight);
        final forms = <bool>{};
        for (final use in CheckNumberUse.values) {
          await robot.pickUse(use);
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
            wrapping.isEmpty || wrapping.contains(use)
                ? slotHeight
                : slotHeight - valueLine,
            reason: use.name,
          );
          if (locale == 'en' && scale == 1.0) {
            expect(height, FormMetrics.rowMinHeight, reason: use.name);
          }
        }
        expect(forms, hasLength(1), reason: 'one form for every use');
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
