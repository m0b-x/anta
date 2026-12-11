import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_notice_robot.dart';
import 'support/layout_errors.dart';
import 'support/time_pad_support.dart';

/// The notice sheet (`sheets.md` §5, record DX, DY, AH): what Done hands
/// back, the seeds, every row's disabled state, the stepper's bounds per
/// period, the read-back in every state, one height in all of them, and
/// the languages, text scale and guidelines.
void main() {
  // Real glyphs: the heights are the spec's measurements, which the test
  // font's square glyphs would not reproduce.
  setUpAll(loadGoldenFonts);

  const evening = CheckNotice(on: true, minute: CheckMetrics.resultSeedMinute);
  const twoBefore = CheckNotice(
    on: true,
    offset: CheckMetrics.reminderSeedOffset,
    minute: CheckMetrics.reminderSeedMinute,
  );

  group('leaving', () {
    testWidgets('Done hands back the draft', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final outcome = await robot.show();
      await robot.tapResult();
      await robot.done();

      expect(outcome.returned, isTrue);
      expect(outcome.result, (evening, const CheckNotice()));
    });

    testWidgets('✕, the barrier and back hand back null', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final leave in [robot.close, robot.tapBarrier, robot.systemBack]) {
        final outcome = await robot.show();
        await robot.tapResult();
        await leave();
        expect(robot.isOpen, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }
    });
  });

  group('the seeds (§5.1)', () {
    testWidgets('a notice never set is seeded: the result at 20:00 on the '
        'last day, the reminder at 18:00 two days before, clamped to the '
        'period', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (period, offset) in [
        (TargetPeriod.day, 0),
        (TargetPeriod.week, CheckMetrics.reminderSeedOffset),
        (TargetPeriod.month, CheckMetrics.reminderSeedOffset),
      ]) {
        final outcome = await robot.show(period: period);
        await robot.tapResult();
        await robot.tapReminder();
        await robot.done();
        expect(outcome.result, (
          evening,
          CheckNotice(
            on: true,
            offset: offset,
            minute: CheckMetrics.reminderSeedMinute,
          ),
        ), reason: period.name);
      }
    });

    testWidgets('a notice never set shows its seed under the off switch '
        '(EG), Done hands it back untouched; one set and off shows its '
        'own', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (period, days) in [
        (TargetPeriod.day, '0'),
        (TargetPeriod.month, '${CheckMetrics.reminderSeedOffset}'),
      ]) {
        final outcome = await robot.show(period: period);
        expect(
          robot.picker(SemanticsIds.checkNoticeResultTime).value,
          '20:00',
          reason: period.name,
        );
        expect(
          robot.picker(SemanticsIds.checkNoticeReminderTime).value,
          '18:00',
          reason: period.name,
        );
        expect(robot.daysBefore.value, days, reason: period.name);
        await robot.done();
        expect(outcome.result, (
          const CheckNotice(),
          const CheckNotice(),
        ), reason: period.name);
      }

      await robot.show(
        period: TargetPeriod.month,
        result: const CheckNotice(minute: 420),
        reminder: const CheckNotice(offset: 5, minute: 450),
      );
      expect(robot.picker(SemanticsIds.checkNoticeResultTime).value, '07:00');
      expect(robot.picker(SemanticsIds.checkNoticeReminderTime).value, '07:30');
      expect(robot.daysBefore.value, '5');
    });

    for (final reminder in [false, true]) {
      final which = reminder ? 'reminder' : 'result';
      testWidgets('a $which never set, switched on, set to 09:00 and switched '
          'off in this opening is the default again, yet keeps its own 09:00 '
          'under the off switch and through the next switch-on (EQ)', (
        tester,
      ) async {
        final robot = CheckNoticeRobot(tester);
        // The 12-hour pad: the one the shared typing helper drives.
        final outcome = await robot.show(
          period: TargetPeriod.day,
          use24Hour: false,
        );
        final timeId = reminder
            ? SemanticsIds.checkNoticeReminderTime
            : SemanticsIds.checkNoticeResultTime;
        String time() => robot.picker(timeId).value!;
        final seed = time();
        final toggle = reminder ? robot.tapReminder : robot.tapResult;
        await toggle();
        await (reminder ? robot.tapReminderTime() : robot.tapResultTime());
        await typeOnTimePad(tester, const TimeOfDay(hour: 9, minute: 0));
        final nine = time();
        expect(nine, isNot(seed));
        await toggle();
        expect(time(), nine, reason: 'off');
        await toggle();
        expect(time(), nine, reason: 'on again');
        await robot.done();
        const own = CheckNotice(on: true);
        expect(
          outcome.result,
          reminder ? (const CheckNotice(), own) : (own, const CheckNotice()),
        );
      });
    }

    testWidgets('a notice that was set keeps its day and time', (tester) async {
      final robot = CheckNoticeRobot(tester);
      const result = CheckNotice(offset: 1, minute: 540);
      const reminder = CheckNotice(offset: 4, minute: 420);
      final outcome = await robot.show(
        period: TargetPeriod.month,
        result: result,
        reminder: reminder,
      );
      await robot.tapResult();
      await robot.tapReminder();
      await robot.done();
      expect(outcome.result, (
        result.copyWith(on: true),
        reminder.copyWith(on: true),
      ));
    });
  });

  group('the rows', () {
    testWidgets('with both off the rows under each switch are disabled, not '
        'absent', (tester) async {
      final robot = CheckNoticeRobot(tester);
      await robot.show();
      expect(robot.resultSwitch.onChanged, isNotNull);
      expect(robot.reminderSwitch.onChanged, isNotNull);
      expect(robot.when.onSelected, isNull);
      expect(robot.picker(SemanticsIds.checkNoticeResultTime).enabled, isFalse);
      expect(robot.daysBefore.enabled, isFalse);
      expect(robot.daysBefore.onDecrement, isNull);
      expect(robot.daysBefore.onIncrement, isNull);
      expect(
        robot.picker(SemanticsIds.checkNoticeReminderTime).enabled,
        isFalse,
      );

      await robot.tapResult();
      await robot.tapReminder();
      expect(robot.when.onSelected, isNotNull);
      expect(robot.picker(SemanticsIds.checkNoticeResultTime).enabled, isTrue);
      expect(robot.daysBefore.enabled, isTrue);
      expect(
        robot.picker(SemanticsIds.checkNoticeReminderTime).enabled,
        isTrue,
      );
    });

    testWidgets('with no "at least" rule a stored reminder stays on with its '
        'switch live, says why, its rows disabled, and is handed back '
        'on', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final outcome = await robot.show(reminder: twoBefore, canRemind: false);
      expect(robot.reminderSwitch.onChanged, isNotNull);
      expect(robot.reminderSwitch.value, isTrue);
      expect(robot.reminderSwitch.subtitle, 'Needs an "at least" rule');
      expect(robot.daysBefore.enabled, isFalse);
      expect(
        robot.picker(SemanticsIds.checkNoticeReminderTime).enabled,
        isFalse,
      );
      expect(robot.resultSwitch.onChanged, isNotNull);
      await robot.done();
      expect(outcome.result, (const CheckNotice(), twoBefore));
    });

    testWidgets('held (DX): both switches disabled in place, their rows '
        'disabled, Done hands back what came in', (tester) async {
      final robot = CheckNoticeRobot(tester);
      const result = CheckNotice(offset: 1, minute: 540);
      final outcome = await robot.show(result: result, held: true);
      expect(robot.resultSwitch.onChanged, isNull);
      expect(robot.reminderSwitch.onChanged, isNull);
      expect(robot.resultSwitch.subtitle, 'When the period ends');
      expect(robot.when.onSelected, isNull);
      expect(robot.daysBefore.enabled, isFalse);
      await robot.tapResult();
      expect(robot.resultSwitch.value, isFalse);
      await robot.done();
      expect(outcome.result, (result, const CheckNotice()));
    });

    testWidgets('held with both notices on (S1): each switch stays live, '
        'turned off it cannot be turned on again, Done hands both back '
        'off', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final outcome = await robot.show(
        result: evening,
        reminder: twoBefore,
        held: true,
      );
      expect(robot.resultSwitch.onChanged, isNotNull);
      expect(robot.reminderSwitch.onChanged, isNotNull);
      expect(robot.when.onSelected, isNotNull);
      expect(robot.daysBefore.enabled, isTrue);

      await robot.tapResult();
      await robot.tapReminder();
      expect(robot.resultSwitch.onChanged, isNull);
      expect(robot.reminderSwitch.onChanged, isNull);
      expect(robot.when.onSelected, isNull);
      expect(robot.daysBefore.enabled, isFalse);
      await robot.tapResult();
      await robot.tapReminder();
      expect(robot.resultSwitch.value, isFalse);
      expect(robot.reminderSwitch.value, isFalse);

      await robot.done();
      expect(outcome.result, (
        evening.copyWith(on: false),
        twoBefore.copyWith(on: false),
      ));
    });

    testWidgets('a reminder on with no "at least" rule (S1): turned off it '
        'cannot be turned on again, Done hands it back off', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final outcome = await robot.show(reminder: twoBefore, canRemind: false);
      await robot.tapReminder();
      expect(robot.reminderSwitch.value, isFalse);
      expect(robot.reminderSwitch.onChanged, isNull);
      await robot.tapReminder();
      expect(robot.reminderSwitch.value, isFalse);

      await robot.done();
      expect(outcome.result, (
        const CheckNotice(),
        twoBefore.copyWith(on: false),
      ));
    });

    testWidgets('the days before run 0 · 6 · 27 · 30 by period (AH); Later '
        'and Earlier name what a tap does', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (period, most) in [
        (TargetPeriod.day, 0),
        (TargetPeriod.week, 6),
        (TargetPeriod.month, 27),
        (TargetPeriod.year, 30),
      ]) {
        await robot.show(
          period: period,
          reminder: CheckNotice(on: true, offset: most, minute: 1080),
        );
        final stepper = robot.daysBefore;
        expect(stepper.value, '$most', reason: period.name);
        expect(stepper.onIncrement, isNull, reason: period.name);
        expect(
          stepper.onDecrement == null,
          most == 0,
          reason: '${period.name}: a day has both buttons off',
        );
        expect(stepper.decrementTooltip, 'Later');
        expect(stepper.incrementTooltip, 'Earlier');
        expect(stepper.widestValue, '${CheckMetrics.reminderMaxOffset}');
      }

      await robot.show(
        period: TargetPeriod.month,
        reminder: const CheckNotice(on: true, minute: 1080),
      );
      expect(robot.daysBefore.onDecrement, isNull);
      await robot.earlier();
      await robot.earlier();
      expect(robot.daysBefore.value, '2');
      await robot.later();
      expect(robot.daysBefore.value, '1');
    });

    testWidgets("the When row's answers per period: a daily check's last "
        'day is the same day', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (period, last) in [
        (TargetPeriod.day, 'The same day'),
        (TargetPeriod.week, 'The last day'),
        (TargetPeriod.month, 'The last day'),
        (TargetPeriod.year, 'The last day'),
      ]) {
        await robot.show(period: period, result: evening);
        expect(robot.when.value, last, reason: period.name);
        expect(robot.when.items.map((item) => item.label), [
          last,
          'The day after',
        ], reason: period.name);
      }

      final outcome = await robot.show(result: evening);
      await robot.pickWhen(1);
      expect(robot.when.value, 'The day after');
      await robot.done();
      expect(outcome.result?.$1, evening.copyWith(offset: 1));
    });

    testWidgets('a time row opens the time pad', (tester) async {
      final robot = CheckNoticeRobot(tester);
      await robot.show(result: evening);
      expect(robot.picker(SemanticsIds.checkNoticeResultTime).value, '20:00');
      await robot.tapResultTime();
      expect(robot.timePadOpen, isTrue);
    });

    testWidgets("a pick in the time pad reaches the draft and Done's "
        'answer', (tester) async {
      final robot = CheckNoticeRobot(tester);
      // The 12-hour pad: the one the shared typing helper drives.
      final outcome = await robot.show(result: evening, use24Hour: false);
      await robot.tapResultTime();
      await typeOnTimePad(tester, const TimeOfDay(hour: 19, minute: 30));
      expect(robot.timePadOpen, isFalse);
      await robot.done();
      expect(outcome.result, (
        evening.copyWith(minute: 19 * 60 + 30),
        const CheckNotice(),
      ));
    });
  });

  group('the read-back (§5.2)', () {
    testWidgets('says what will be sent in every state, as a live region '
        'under its id', (tester) async {
      final robot = CheckNoticeRobot(tester);
      Future<String> readBackOf({
        CheckNotice result = const CheckNotice(),
        CheckNotice reminder = const CheckNotice(),
        TargetPeriod period = TargetPeriod.week,
        bool canRemind = true,
        bool held = false,
        bool waits = false,
      }) async {
        await robot.show(
          result: result,
          reminder: reminder,
          period: period,
          canRemind: canRemind,
          held: held,
          waits: waits,
        );
        expect(robot.readBackNode.properties.liveRegion, isTrue);
        return robot.readBack;
      }

      const sundayResult = 'The result arrives on Sunday at 20:00.';
      const fridayReminder =
          'A reminder on Friday at 18:00, only while something is still to '
          'do.';
      expect(
        await readBackOf(result: evening, reminder: twoBefore),
        '$sundayResult $fridayReminder',
      );
      expect(await readBackOf(result: evening), sundayResult);
      expect(await readBackOf(reminder: twoBefore), fridayReminder);
      expect(await readBackOf(), 'Nothing is sent.');
      expect(
        await readBackOf(
          result: evening.copyWith(offset: 1),
          reminder: twoBefore,
          period: TargetPeriod.day,
        ),
        "Each day's result arrives the next day at 20:00. A reminder each "
        'day at 18:00, only while something is still to do.',
      );
      expect(
        await readBackOf(
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.month,
        ),
        "The result arrives on the period's last day at 20:00. A reminder "
        '2 days before the end at 18:00, only while something is still to '
        'do.',
      );
      expect(
        await readBackOf(
          result: evening,
          reminder: twoBefore,
          canRemind: false,
        ),
        sundayResult,
        reason: 'a reminder with no "at least" rule has no sentence',
      );
      expect(
        await readBackOf(reminder: twoBefore, canRemind: false),
        'Nothing is sent.',
      );
      expect(
        await readBackOf(held: true),
        '10 checks already notify — switch one off first.',
      );
      expect(
        await readBackOf(result: evening, waits: true),
        '10 checks already notify — this one waits until one of them stops.',
      );
      expect(
        await readBackOf(waits: true),
        'Nothing is sent.',
        reason: 'waiting with nothing on is nothing sent',
      );
      expect(
        await readBackOf(
          result: evening,
          reminder: evening.copyWith(offset: 0),
        ),
        '$sundayResult The reminder falls at the same time — only the '
        'result is sent.',
        reason: 'DY: at its result\'s instant the reminder is not planned',
      );
      expect(
        await readBackOf(
          result: evening.copyWith(offset: 1),
          reminder: evening.copyWith(offset: 0),
        ),
        'The result arrives on Monday at 20:00. A reminder on Sunday at '
        '20:00, only while something is still to do.',
      );
    });

    testWidgets('a week that starts on Sunday names its own last day', (
      tester,
    ) async {
      final robot = CheckNoticeRobot(tester);
      await robot.show(
        result: evening,
        reminder: twoBefore,
        weekStart: CalendarWeekStart.sunday,
      );
      expect(
        robot.readBack,
        'The result arrives on Saturday at 20:00. A reminder on Thursday at '
        '18:00, only while something is still to do.',
      );
    });

    testWidgets('paused (ED): one line in place of every other, in en, de '
        'and ro; the rows above still show what is set, live', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (locale, line) in [
        ('en', 'Nothing is sent while the check is paused.'),
        ('de', 'Solange der Check pausiert ist, wird nichts gesendet.'),
        ('ro', 'Cât timp verificarea e în pauză, nu se trimite nimic.'),
      ]) {
        await robot.show(
          result: evening,
          reminder: twoBefore,
          paused: true,
          locale: Locale(locale),
        );
        expect(robot.readBack, line, reason: locale);
        expect(robot.readBackNode.properties.liveRegion, isTrue);
        expect(robot.resultSwitch.value, isTrue, reason: locale);
        expect(robot.resultSwitch.onChanged, isNotNull, reason: locale);
        expect(robot.when.onSelected, isNotNull, reason: locale);
        expect(robot.daysBefore.value, '2', reason: locale);
        expect(robot.daysBefore.enabled, isTrue, reason: locale);
      }
      await robot.show(paused: true, held: true, waits: true);
      expect(robot.readBack, 'Nothing is sent while the check is paused.');
      await robot.tapResult();
      expect(
        robot.readBack,
        'Nothing is sent while the check is paused.',
        reason: 'a switch moved under a paused check says the same',
      );
    });

    testWidgets('switching follows at once', (tester) async {
      final robot = CheckNoticeRobot(tester);
      await robot.show();
      await robot.tapResult();
      expect(robot.readBack, 'The result arrives on Sunday at 20:00.');
      await robot.tapResult();
      expect(robot.readBack, 'Nothing is sent.');
    });
  });

  group('a custom length (FF, §11.3.6)', () {
    const tenDays = CheckShape(unit: TargetPeriod.day, every: 10);
    const twoWeeks = CheckShape(unit: TargetPeriod.week, every: 2);

    testWidgets('the days before stop at the shortest length less one: 9 '
        'under 10 days, 13 under 2 weeks', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (shape, most) in [(tenDays, 9), (twoWeeks, 13)]) {
        final outcome = await robot.show(
          period: shape,
          reminder: CheckNotice(on: true, offset: most, minute: 1080),
        );
        expect(robot.daysBefore.value, '$most', reason: '$most');
        expect(robot.daysBefore.onIncrement, isNull, reason: '$most');
        await robot.later();
        expect(robot.daysBefore.value, '${most - 1}', reason: '$most');
        await robot.earlier();
        expect(robot.daysBefore.onIncrement, isNull, reason: '$most');
        await robot.done();
        expect(outcome.result?.$2.offset, most, reason: '$most');
      }
    });

    testWidgets('a notice never set takes the seeds: the last day at 20:00, '
        '2 days before at 18:00', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final shape in [tenDays, twoWeeks]) {
        final outcome = await robot.show(period: shape);
        await robot.tapResult();
        await robot.tapReminder();
        expect(robot.daysBefore.value, '2', reason: '${shape.leastDays}');
        await robot.done();
        expect(outcome.result, (
          CheckNotice.resultSeed,
          const CheckNotice(
            on: true,
            offset: CheckMetrics.reminderSeedOffset,
            minute: CheckMetrics.reminderSeedMinute,
          ),
        ), reason: '${shape.leastDays}');
      }
    });

    testWidgets("When reads as a month's, never a weekday: the last day and "
        'the day after', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final shape in [tenDays, twoWeeks]) {
        await robot.show(period: shape, result: evening, reminder: twoBefore);
        final reason = '${shape.leastDays}';
        expect(robot.when.value, 'The last day', reason: reason);
        expect(robot.when.items.map((item) => item.label), [
          'The last day',
          'The day after',
        ], reason: reason);
        expect(
          robot.readBack,
          "The result arrives on the period's last day at 20:00. A reminder "
          '2 days before the end at 18:00, only while something is still to '
          'do.',
          reason: reason,
        );
        await robot.pickWhen(1);
        expect(robot.when.value, 'The day after', reason: reason);
      }
    });
  });

  group('ended (EW, §11.3.6)', () {
    testWidgets('one line in place of every other, in en, de and ro; the '
        'rows above still show what is set, live', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (locale, line) in [
        ('en', 'Nothing is sent — the check has ended.'),
        ('de', 'Es wird nichts gesendet – der Check ist beendet.'),
        ('ro', 'Nu se trimite nimic — verificarea s-a încheiat.'),
      ]) {
        await robot.show(
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.month,
          ended: true,
          locale: Locale(locale),
        );
        expect(robot.readBack, line, reason: locale);
        expect(robot.readBackNode.properties.liveRegion, isTrue);
        expect(robot.resultSwitch.value, isTrue, reason: locale);
        expect(robot.resultSwitch.onChanged, isNotNull, reason: locale);
        expect(robot.when.onSelected, isNotNull, reason: locale);
        expect(robot.daysBefore.value, '2', reason: locale);
        expect(robot.daysBefore.enabled, isTrue, reason: locale);
      }
    });

    testWidgets('before paused, held and waits; a switch that is on can '
        'still be turned off, and the line stays', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final outcome = await robot.show(
        result: evening,
        ended: true,
        paused: true,
        held: true,
        waits: true,
      );
      const line = 'Nothing is sent — the check has ended.';
      expect(robot.readBack, line);
      expect(robot.resultSwitch.onChanged, isNotNull);
      await robot.tapResult();
      expect(robot.resultSwitch.value, isFalse);
      expect(robot.readBack, line);
      await robot.done();
      expect(outcome.result?.$1, evening.copyWith(on: false));
    });

    for (final locale in ['en', 'de', 'ro']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$locale $scale: live, paused and ended are one '
            'height', (tester) async {
          final robot = CheckNoticeRobot(tester);
          final heights = <String, double>{};
          final rects = <String, Rect>{};
          for (final (name, period, paused, ended) in [
            ('live', TargetPeriod.month as PeriodShape, false, false),
            (
              'live, 10 days',
              const CheckShape(unit: TargetPeriod.day, every: 10),
              false,
              false,
            ),
            ('paused', TargetPeriod.month, true, false),
            ('ended', TargetPeriod.month, false, true),
            (
              'ended, 10 days',
              const CheckShape(unit: TargetPeriod.day, every: 10),
              false,
              true,
            ),
          ]) {
            await robot.show(
              result: evening,
              reminder: twoBefore,
              period: period,
              paused: paused,
              ended: ended,
              locale: Locale(locale),
              textScale: scale,
              surface: const Size(360, 780),
            );
            heights[name] = tester.getSize(robot.body).height;
            rects[name] = robot.sheetRect;
          }
          for (final name in heights.keys) {
            expect(heights[name], heights['live'], reason: name);
            expect(rects[name], rects['live'], reason: name);
          }
        });
      }
    }
  });

  group('one height', () {
    for (final locale in ['en', 'de']) {
      testWidgets('$locale 1.0: the same rect in every state', (tester) async {
        final robot = CheckNoticeRobot(tester);
        final rects = <String, Rect>{};
        Future<void> open(
          String name, {
          CheckNotice result = const CheckNotice(),
          CheckNotice reminder = const CheckNotice(),
          TargetPeriod period = TargetPeriod.week,
          bool canRemind = true,
          bool held = false,
          bool waits = false,
          bool paused = false,
        }) async {
          await robot.show(
            result: result,
            reminder: reminder,
            period: period,
            canRemind: canRemind,
            held: held,
            waits: waits,
            paused: paused,
            locale: Locale(locale),
            surface: const Size(360, 780),
          );
          rects[name] = robot.sheetRect;
        }

        await open('neither');
        await robot.tapResult();
        rects['result'] = robot.sheetRect;
        await robot.tapReminder();
        rects['both'] = robot.sheetRect;
        await robot.tapResult();
        rects['reminder'] = robot.sheetRect;
        await open(
          'both, month',
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.month,
        );
        await open(
          'daily',
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.day,
        );
        await open('no "at least" rule', result: evening, canRemind: false);
        await open('held', held: true);
        await open('waits', result: evening, waits: true);
        await open(
          'shadowed',
          result: evening,
          reminder: evening.copyWith(offset: 0),
        );
        await open(
          'paused',
          result: evening,
          reminder: twoBefore,
          paused: true,
        );

        final first = rects.values.first;
        for (final MapEntry(:key, :value) in rects.entries) {
          expect(value, first, reason: key);
        }
      });
    }
  });

  testWidgets("the read-back's slot is the spec's 62 dp at 1.0 and 100 at "
      '1.3, on a 24-hour and a 12-hour clock (§5.2)', (tester) async {
    final robot = CheckNoticeRobot(tester);
    for (final (scale, height) in [(1.0, 62.0), (1.3, 100.0)]) {
      for (final use24Hour in [true, false]) {
        await robot.show(
          textScale: scale,
          surface: const Size(360, 780),
          use24Hour: use24Hour,
        );
        final slot = find
            .ancestor(
              of: robot.byId(SemanticsIds.checkNoticeReadBack),
              matching: find.byType(FormCaptionSlot),
            )
            .first;
        expect(
          tester.getSize(slot).height,
          height,
          reason: '$scale, 24-hour $use24Hour',
        );
      }
    }
  });

  group('languages and scale', () {
    testWidgets('de and ro titles and rows', (tester) async {
      final robot = CheckNoticeRobot(tester);
      for (final (locale, title, result, reminder, read) in [
        (
          'de',
          'Mitteilungen',
          'Ergebnis',
          'Erinnerung',
          'Es wird nichts gesendet.',
        ),
        ('ro', 'Notificări', 'Rezultat', 'Memento', 'Nu se trimite nimic.'),
      ]) {
        await robot.show(locale: Locale(locale));
        expect(find.text(title), findsOneWidget, reason: locale);
        expect(robot.resultSwitch.label, result, reason: locale);
        expect(robot.reminderSwitch.label, reminder, reason: locale);
        expect(robot.readBack, read, reason: locale);
      }
    });

    testWidgets('de at 2.0 on 360 × 780: nothing overflows, no label is '
        'cut', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final errors = await layoutErrorsDuring(() async {
        await robot.show(
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.month,
          locale: const Locale('de'),
          textScale: 2.0,
          surface: const Size(360, 780),
        );
      });
      expect(errors, isEmpty);
      for (final text in [
        'Mitteilungen',
        'Ergebnis',
        'Erinnerung',
        'Tage vorher',
        'Am letzten Tag',
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(text).first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      }
    });

    testWidgets('de at 2.0 on 360 × 780: Days before stands under its label, '
        'end-aligned, as it does with the stepper off (§9.2); the sheet keeps '
        'one height in every state', (tester) async {
      final robot = CheckNoticeRobot(tester);
      final heights = <String, double>{};
      Future<void> open(
        String name, {
        CheckNotice result = const CheckNotice(),
        CheckNotice reminder = const CheckNotice(),
        TargetPeriod period = TargetPeriod.week,
        bool canRemind = true,
        bool held = false,
      }) async {
        await robot.show(
          result: result,
          reminder: reminder,
          period: period,
          canRemind: canRemind,
          held: held,
          locale: const Locale('de'),
          textScale: 2.0,
          surface: const Size(360, 780),
        );
        // The sheet stands at its clamp here: the body it scrolls is what
        // one height means.
        heights[name] = tester.getSize(robot.body).height;
        final label = tester.getRect(
          find.descendant(
            of: find.byType(FormStepperRow),
            matching: find.text('Tage vorher'),
          ),
        );
        final later = tester.getRect(
          robot.byId(SemanticsIds.checkNoticeReminderLater),
        );
        final earlier = tester.getRect(
          robot.byId(SemanticsIds.checkNoticeReminderEarlier),
        );
        expect(later.top, greaterThanOrEqualTo(label.bottom), reason: name);
        expect(
          earlier.right,
          tester.getRect(find.byType(FormStepperRow)).right,
          reason: '$name: end-aligned',
        );
        expect(
          label.height,
          FormMetrics.labelLineHeight * 2.0,
          reason: '$name: the label on one line',
        );
      }

      await open('neither');
      await open('both', result: evening, reminder: twoBefore);
      await open(
        'both, month',
        result: evening,
        reminder: twoBefore.copyWith(offset: 27),
        period: TargetPeriod.month,
      );
      await open('daily', reminder: twoBefore, period: TargetPeriod.day);
      await open('no "at least" rule', reminder: twoBefore, canRemind: false);
      await open('held', held: true);
      final first = heights.values.first;
      for (final MapEntry(:key, :value) in heights.entries) {
        expect(value, first, reason: key);
      }
    });
  });

  group('semantics', () {
    for (final dark in [false, true]) {
      testWidgets('the guidelines, ${dark ? 'dark' : 'light'}', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = CheckNoticeRobot(tester);
        // Every control live: a disabled row is 38 % by design, which the
        // contrast guideline would flag.
        await robot.show(
          result: evening,
          reminder: twoBefore,
          period: TargetPeriod.month,
          surface: const Size(360, 780),
          dark: dark,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('a switch that cannot be turned on says why on its own node '
        '(EF); a live one carries no hint', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNoticeRobot(tester);
      const tenFull = '10 checks already notify — switch one off first.';
      String hintOf(String id) =>
          robot.nodeOf(id).hint.replaceAll('\u{a0}', ' ');

      await robot.show(held: true);
      expect(hintOf(SemanticsIds.checkNoticeResult), tenFull);
      expect(hintOf(SemanticsIds.checkNoticeReminder), tenFull);

      // Held outranks a missing "at least" rule: the subtitle says only the
      // rule, so the hold is still the hint's.
      await robot.show(held: true, canRemind: false);
      expect(hintOf(SemanticsIds.checkNoticeReminder), tenFull);

      // The subtitle on the same node already says why; a hint would say it
      // twice.
      await robot.show(canRemind: false);
      expect(hintOf(SemanticsIds.checkNoticeResult), isEmpty);
      expect(hintOf(SemanticsIds.checkNoticeReminder), isEmpty);
      expect(
        robot
            .nodeOf(SemanticsIds.checkNoticeReminder)
            .label
            .replaceAll('\u{a0}', ' '),
        contains('Needs an "at least" rule'),
      );

      await robot.show(result: evening, reminder: twoBefore, held: true);
      expect(hintOf(SemanticsIds.checkNoticeResult), isEmpty);
      expect(hintOf(SemanticsIds.checkNoticeReminder), isEmpty);

      await robot.show();
      expect(hintOf(SemanticsIds.checkNoticeResult), isEmpty);
      expect(hintOf(SemanticsIds.checkNoticeReminder), isEmpty);
      handle.dispose();
    });

    testWidgets('the days before are three nodes (§8): the label with the '
        'value, and the two buttons under their ids', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = CheckNoticeRobot(tester);
      await robot.show(reminder: twoBefore);
      expect(find.bySemanticsLabel('Days before\n2'), findsOneWidget);
      expect(find.bySemanticsLabel('Days before'), findsNothing);
      expect(find.bySemanticsLabel('2'), findsNothing);
      expect(
        robot.nodeOf(SemanticsIds.checkNoticeReminderLater).tooltip,
        'Later',
      );
      expect(
        robot.nodeOf(SemanticsIds.checkNoticeReminderEarlier).tooltip,
        'Earlier',
      );

      await robot.earlier();
      expect(find.bySemanticsLabel('Days before\n3'), findsOneWidget);
      handle.dispose();
    });
  });
}
