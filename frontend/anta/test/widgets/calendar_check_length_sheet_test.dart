import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/widgets/calendar_check_length_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_length_robot.dart';

/// The length sheet (record §11.3.7, timeframes.md §3): its two forms, the
/// typed number and its ceilings, the unit, the read-backs and what holds
/// Done, one height in every state, the keyboard, and what it hands back.
void main() {
  // Real glyphs: the heights compared are the real fonts' lines.
  setUpAll(loadGoldenFonts);

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 11);
  final en = lookupAppLocalizations(const Locale('en'));
  final labels = CheckLabels.fromCatalogue(en);
  String plain(String text) => text.replaceAll('\u00a0', ' ');

  group('the Every form', () {
    testWidgets('opens on the count and unit handed, unfocused, titled '
        'Repeats, reading the period they make from today', (tester) async {
      final robot = CheckLengthRobot(tester);
      await robot.show(today: today);
      expect(find.text('Repeats'), findsOneWidget);
      expect(robot.count, '2');
      expect(robot.unit, 'Weeks');
      expect(robot.fieldFocused, isFalse, reason: 'never autofocused (E)');
      // Two calendar weeks on a Monday week start, from today's week.
      expect(
        robot.readBack,
        plain(
          labels.periodSpanReadBack(
            day(2026, 12, 7),
            day(2026, 12, 20),
            today: today,
          ),
        ),
      );
      expect(robot.readBackIsError, isFalse);
      expect(robot.canDone, isTrue);
    });

    testWidgets('a start ahead reads the first period from it', (tester) async {
      final robot = CheckLengthRobot(tester);
      await robot.show(
        count: 10,
        unit: TargetPeriod.day,
        from: day(2027, 1, 4),
        today: today,
      );
      expect(
        robot.readBack,
        plain(
          labels.periodSpanReadBack(
            day(2027, 1, 4),
            day(2027, 1, 13),
            today: today,
          ),
        ),
      );
      expect(robot.readBack, startsWith('The first period'));
    });

    testWidgets('− is off at 1 and + at the unit\'s ceiling; each steps by '
        'one', (tester) async {
      final robot = CheckLengthRobot(tester);
      await robot.show(today: today);
      await robot.less();
      expect(robot.count, '1');
      expect(robot.canLess, isFalse);
      expect(robot.canMore, isTrue);
      await robot.more();
      expect(robot.count, '2');
      for (final unit in TargetPeriod.values) {
        await robot.pickUnit(unit);
        await robot.type('${CheckMetrics.everyMaxOf(unit)}');
        expect(robot.canMore, isFalse, reason: unit.name);
        expect(robot.canLess, isTrue, reason: unit.name);
        expect(robot.canDone, isTrue, reason: unit.name);
      }
    });

    testWidgets('999 weeks holds Done with "At most 99 weeks", as typed; '
        'days keep the number and take it', (tester) async {
      final robot = CheckLengthRobot(tester);
      final outcome = await robot.show(today: today);
      await robot.type('999');
      expect(robot.count, '999', reason: 'nothing rewrites it (D)');
      expect(robot.canDone, isFalse);
      expect(robot.readBack, 'At most 99 weeks');
      expect(robot.readBackIsError, isTrue);
      expect(robot.canMore, isFalse);

      await robot.pickUnit(TargetPeriod.day);
      expect(robot.count, '999', reason: 'a unit keeps the number');
      expect(robot.canDone, isTrue);
      expect(robot.readBackIsError, isFalse);

      await robot.pickUnit(TargetPeriod.year);
      expect(robot.readBack, 'At most 10 years');
      expect(robot.canDone, isFalse);

      await robot.pickUnit(TargetPeriod.day);
      await robot.done();
      expect(outcome.result, (999, TargetPeriod.day));
    });

    testWidgets('an empty field and 0 hold Done with "Enter a number"', (
      tester,
    ) async {
      final robot = CheckLengthRobot(tester);
      await robot.show(today: today);
      for (final text in ['', '0']) {
        await robot.type(text);
        expect(robot.canDone, isFalse, reason: '"$text"');
        expect(robot.readBack, en.calendarCheckTargetEmpty, reason: '"$text"');
        expect(robot.readBackIsError, isTrue);
        expect(robot.canLess, isFalse);
      }
    });

    testWidgets('Done hands back the count and unit; ✕, back and the barrier '
        'hand back null', (tester) async {
      final robot = CheckLengthRobot(tester);
      var outcome = await robot.show(today: today);
      await robot.type('3');
      await robot.pickUnit(TargetPeriod.month);
      await robot.done();
      expect(
        (outcome.returned, outcome.result),
        (true, (3, TargetPeriod.month)),
      );

      for (final leave in [robot.close, robot.systemBack, robot.tapBarrier]) {
        outcome = await robot.show(today: today);
        await robot.type('5');
        await leave();
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      }
    });
  });

  group('the Lasts form', () {
    testWidgets('titled Duration: "today for 3 months" from Dec 11 is until '
        'Mar 10', (tester) async {
      final robot = CheckLengthRobot(tester);
      final outcome = await robot.show(
        form: CheckLengthForm.lasts,
        count: 3,
        unit: TargetPeriod.month,
        today: today,
      );
      expect(find.text('Duration'), findsOneWidget);
      expect(robot.stepper.label, 'Lasts');
      expect(robot.readBack, plain(labels.untilDayReadBack(day(2027, 3, 10))));
      // Three weeks from Dec 11 is Jan 1: the last day is Dec 31.
      await robot.pickUnit(TargetPeriod.week);
      expect(robot.readBack, plain(labels.untilDayReadBack(day(2026, 12, 31))));
      await robot.done();
      expect(outcome.result, (3, TargetPeriod.week));
    });

    testWidgets('a repeat\'s last day past today and 10 years holds Done; a '
        'one-time timeframe of 10 years is taken', (tester) async {
      final robot = CheckLengthRobot(tester);
      await robot.show(
        form: CheckLengthForm.lasts,
        count: 10,
        unit: TargetPeriod.year,
        from: day(2027, 6, 1),
        today: today,
      );
      expect(robot.canDone, isFalse);
      expect(robot.readBack, en.calendarCheckOnceTooLong(10));
      expect(robot.readBackIsError, isTrue);
      await robot.type('9');
      expect(robot.canDone, isTrue);

      await robot.show(
        form: CheckLengthForm.lasts,
        count: 10,
        unit: TargetPeriod.year,
        today: today,
        once: true,
      );
      expect(robot.canDone, isTrue);
      expect(robot.readBack, plain(labels.untilDayReadBack(day(2036, 12, 10))));
    });
  });

  group('lastDayOf', () {
    test('a day less than the units added, months clamped to their length', () {
      DateTime last(DateTime base, int count, TargetPeriod unit) =>
          CalendarCheckLengthSheet.lastDayOf(base, count, unit);
      expect(last(day(2026, 12, 11), 3, TargetPeriod.month), day(2027, 3, 10));
      expect(last(day(2026, 11, 30), 3, TargetPeriod.month), day(2027, 2, 27));
      expect(last(day(2027, 12, 1), 3, TargetPeriod.month), day(2028, 2, 29));
      expect(last(day(2028, 2, 29), 1, TargetPeriod.year), day(2029, 2, 27));
      expect(last(day(2026, 12, 11), 2, TargetPeriod.week), day(2026, 12, 24));
      expect(last(day(2026, 12, 11), 1, TargetPeriod.day), day(2026, 12, 11));
      expect(
        CalendarCheckLengthSheet.untilBound(day(2028, 2, 29)),
        day(2038, 2, 28),
      );
    });
  });

  group('one height', () {
    for (final locale in ['en', 'de', 'ro']) {
      for (final scale in [1.0, 2.0]) {
        for (final form in CheckLengthForm.values) {
          testWidgets('$locale at $scale, ${form.name}: every number, unit '
              'and reason keeps the sheet\'s height, nothing overflows', (
            tester,
          ) async {
            final robot = CheckLengthRobot(tester);
            await robot.show(
              form: form,
              today: today,
              locale: Locale(locale),
              textScale: scale,
              surface: const Size(360, 780),
            );
            final height = robot.sheetRect.height;
            final readBack = robot.readBackSlotRect.height;
            Future<void> same(String state) async {
              expect(robot.sheetRect.height, height, reason: state);
              expect(robot.readBackSlotRect.height, readBack, reason: state);
            }

            for (final text in ['', '1', '999', '0', '12']) {
              await robot.type(text);
              await same('"$text"');
            }
            for (final unit in TargetPeriod.values) {
              await robot.pickUnit(unit);
              await same(unit.name);
            }
            await robot.type('999');
            await same('999 years');
          });
        }
      }
    }
  });

  group('the keyboard', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('at $scale on 360 × 780 the field and the read-back stay '
          'above a 300 dp keyboard; the sheet takes its height back when it '
          'goes', (tester) async {
        final robot = CheckLengthRobot(tester);
        await robot.show(
          today: today,
          textScale: scale,
          surface: const Size(360, 780),
        );
        final closed = robot.sheetRect.height;
        await robot.focusField();
        expect(robot.fieldFocused, isTrue);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        const top = 780.0 - 300;
        expect(
          tester.getRect(robot.byId(SemanticsIds.checkLengthField)).bottom,
          lessThanOrEqualTo(top),
        );
        expect(robot.readBackSlotRect.bottom, lessThanOrEqualTo(top));
        expect(robot.sheetRect.height, greaterThan(closed));

        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(robot.sheetRect.height, closed);
      });
    }
  });
}
