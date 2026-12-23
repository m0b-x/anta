import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/chart_limits.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/saved_chart.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_line_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

const _start = ChartReferenceLine(name: 'Start', at: 95);

/// A reference line's sheet (`docs/note-charts-roadmap.md` §17.3): its
/// draft, what holds Done, and the number read as a goal is.
void main() {
  group('leaving', () {
    testWidgets('a new line opens on its name, and Done returns it, the name '
        'trimmed', (tester) async {
      final robot = ChartLineRobot(tester);
      final outcome = await robot.show();
      expect(robot.nameFocused, isTrue);
      expect(robot.nameText, isEmpty);
      expect(robot.numberText, isEmpty);
      // A rule before a number would read as its minus.
      expect(find.byIcon(Icons.tag_rounded), findsOneWidget);
      expect(find.byIcon(Icons.horizontal_rule_rounded), findsNothing);

      await robot.typeName(' Start ');
      await robot.typeNumber('95');
      await robot.done();
      expect(outcome.returned, isTrue);
      expect(outcome.result, _start);
      expect(outcome.result!.at, isA<int>());
    });

    testWidgets('a line needs no name', (tester) async {
      final robot = ChartLineRobot(tester);
      final outcome = await robot.show();
      await robot.typeName('  ');
      await robot.typeNumber('2,000');
      await robot.done();
      expect(outcome.result, const ChartReferenceLine(at: 2000));
    });

    testWidgets('a line left as it opened comes back itself, its spaces and '
        'its stored number kept, and no field takes the focus', (tester) async {
      const stored = ChartReferenceLine(name: ' Start ', at: 92.555);
      final robot = ChartLineRobot(tester);
      final outcome = await robot.show(initial: stored);
      expect(robot.nameFocused, isFalse);
      expect(robot.numberFocused, isFalse);
      expect(robot.numberText, '92.56');
      await robot.done();
      expect(identical(outcome.result, stored), isTrue);
    });

    testWidgets('an edit keeps what this build does not read, and the number '
        'it did not touch', (tester) async {
      const stored = ChartReferenceLine(
        name: 'Start',
        at: 92.555,
        unread: {'dash': 'long'},
      );
      final robot = ChartLineRobot(tester);
      final outcome = await robot.show(initial: stored);
      await robot.typeName('Began');
      await robot.done();
      expect(
        outcome.result,
        const ChartReferenceLine(
          name: 'Began',
          at: 92.555,
          unread: {'dash': 'long'},
        ),
      );
    });

    for (final (how, leave)
        in <(String, Future<void> Function(ChartLineRobot))>[
          ('✕', (robot) => robot.close()),
          ('the barrier', (robot) => robot.tester.tapAt(const Offset(10, 10))),
          ('back', (robot) => robot.tester.binding.handlePopRoute()),
        ]) {
      testWidgets('$how returns null', (tester) async {
        final robot = ChartLineRobot(tester);
        final outcome = await robot.show(initial: _start);
        await robot.typeNumber('90');
        await leave(robot);
        await tester.pumpAndSettle();
        expect(robot.isOpen, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }
  });

  group('the number', () {
    testWidgets('reads as a goal does', (tester) async {
      final robot = ChartLineRobot(tester);
      for (final (typed, at) in <(String, num)>[
        ('-5', -5),
        ('−5', -5),
        ('.5', 0.5),
        (',5', 0.5),
        ('92,5', 92.5),
        ('10,000', 10000),
        ('0', 0),
      ]) {
        final outcome = await robot.show();
        await robot.typeNumber(typed);
        await robot.done();
        expect(outcome.result!.at, at, reason: typed);
      }
    });

    testWidgets('refuses a letter and stops at its length', (tester) async {
      final robot = ChartLineRobot(tester);
      await robot.show();
      await robot.typeNumber('95');
      await robot.typeNumber('95a');
      expect(robot.numberText, '95');
      await robot.typeNumber('-${'9' * (ChartLimits.goalMaxLength + 1)}');
      expect(robot.numberText, '-${'9' * ChartLimits.goalMaxLength}');
    });

    testWidgets('its length is counted in digits: a long stored number loses '
        'one character at a time', (tester) async {
      const stored = ChartReferenceLine(at: 1234567890123.5);
      final robot = ChartLineRobot(tester);
      for (final (locale, shown) in const [
        (Locale('en'), '1,234,567,890,123.5'),
        (Locale('de'), '1.234.567.890.123,5'),
      ]) {
        final outcome = await robot.show(initial: stored, locale: locale);
        expect(robot.numberText, shown);
        final cut = shown.substring(0, shown.length - 1);
        await robot.typeNumber(cut);
        expect(robot.numberText, cut);
        await robot.typeNumber('${cut}7');
        await robot.done();
        expect(outcome.result!.at, 1234567890123.7, reason: '$locale');
      }
    });

    testWidgets('one stored past the digits a number is typed in only gets '
        'shorter', (tester) async {
      final robot = ChartLineRobot(tester);
      await robot.show(initial: const ChartReferenceLine(at: 1e17));
      expect(robot.numberText, '100,000,000,000,000,000');
      await robot.typeNumber('100,000,000,000,000,0000');
      expect(robot.numberText, '100,000,000,000,000,000');
      await robot.typeNumber('100,000,000,000,000,00');
      expect(robot.numberText, '100,000,000,000,000,00');
    });

    testWidgets('one a save would leave out holds Done: a long stored number '
        'replaced by one past what a line can stand at', (tester) async {
      final robot = ChartLineRobot(tester);
      await robot.show(
        initial: const ChartReferenceLine(name: 'Mine', at: 12345678901234.25),
      );
      expect(robot.numberText, '12,345,678,901,234.25');
      expect(robot.doneEnabled, isTrue);
      await robot.typeNumber('1234567890123456');
      expect(robot.numberText, '1234567890123456');
      expect(ChartReferenceLine.canStandAt(1234567890123456), isFalse);
      expect(robot.doneEnabled, isFalse);
      await robot.typeNumber('123456789012345');
      expect(robot.doneEnabled, isTrue);
    });

    testWidgets('one below zero reopens as text that reads back as it, in '
        'every language', (tester) async {
      final robot = ChartLineRobot(tester);
      for (final locale in AppLocalizations.supportedLocales) {
        final outcome = await robot.show(
          initial: const ChartReferenceLine(at: -1250.5),
          locale: locale,
        );
        final shown = robot.numberText;
        // Typed anew, so the field is read and not the stored number kept.
        await robot.typeNumber('');
        await robot.typeNumber('${shown}0');
        await robot.done();
        expect(outcome.result!.at, -1250.5, reason: '$locale: $shown');
      }
    });
  });

  testWidgets('Done is held until the number reads, says so to a screen '
      'reader, and nothing moves as it comes and goes', (tester) async {
    final handle = tester.ensureSemantics();
    final robot = ChartLineRobot(tester);
    await robot.show();
    await robot.typeName('Start');
    expect(robot.doneEnabled, isFalse);
    expect(robot.doneSemantics.hint, 'Enter a number first');
    final held = robot.sheetRect;

    for (final unread in ['-', '.', '1,2,3']) {
      await robot.typeNumber(unread);
      expect(robot.doneEnabled, isFalse, reason: unread);
    }
    await robot.typeNumber('95');
    expect(robot.doneEnabled, isTrue);
    expect(robot.doneSemantics.hint, isEmpty);
    expect(robot.sheetRect, held);
    await robot.typeNumber('');
    expect(robot.doneEnabled, isFalse);
    handle.dispose();
  });

  testWidgets('the name stops at its limit, and its keyboard\'s next goes to '
      'the number', (tester) async {
    final robot = ChartLineRobot(tester);
    await robot.show();
    await robot.typeName('n' * (ChartLimits.lineNameMaxLength + 1));
    expect(robot.nameText, hasLength(ChartLimits.lineNameMaxLength));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(robot.numberFocused, isTrue);
  });

  testWidgets('targets are 48 dp, labelled, and their text reads', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await ChartLineRobot(tester).show(initial: _start);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  // Last in the file: the real fonts stay loaded for every test after them.
  group('real fonts', () {
    setUpAll(loadGoldenFonts);

    for (final (what, initial) in <(String, ChartReferenceLine?)>[
      ('a new line', null),
      ('a line with a number', _start),
    ]) {
      testWidgets('de at 2.0 on 360 × 780: $what overflows nothing and cuts '
          'no text', (tester) async {
        final robot = ChartLineRobot(tester);
        final errors = await layoutErrorsDuring(
          () => robot.show(
            initial: initial,
            locale: const Locale('de'),
            textScale: 2.0,
          ),
        );
        expect(errors, isEmpty);
        expect(textCuts(tester, robot.sheet), isEmpty);
      });
    }
  });
}
