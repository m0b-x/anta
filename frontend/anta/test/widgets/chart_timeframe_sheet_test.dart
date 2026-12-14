import 'dart:ui' show CheckedState;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_series_data.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_page_robot.dart' show spanOf;
import 'support/chart_timeframe_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

/// A chart's Timeframe sheet (`docs/note-charts-specs/timeframe.md` §3, §9):
/// the draft it hands back, its six shortcuts on both week starts, From and
/// To keeping their order, rows that stand still, and German and Romanian
/// at 2.0. Today is Sunday, 13 December 2026.
void main() {
  final december = spanOf(DateTime(2026, 12), DateTime(2026, 12, 31));
  final from = SemanticsIds.chartTimeframeFrom;
  final to = SemanticsIds.chartTimeframeTo;

  group('Done hands back the draft', () {
    testWidgets('unchanged, the window it opened on', (tester) async {
      final robot = ChartTimeframeRobot(tester);
      final outcome = await robot.show(initial: december);
      await robot.done();
      expect(robot.isOpen, isFalse);
      expect(outcome.result, december);
    });

    testWidgets('a shortcut fills the draft and commits nothing', (
      tester,
    ) async {
      final robot = ChartTimeframeRobot(tester);
      final outcome = await robot.show(initial: december);
      await robot.shortcut(ChartShortcut.lastYear);
      expect(robot.isOpen, isTrue);
      expect(outcome.returned, isFalse);
      await robot.done();
      expect(outcome.result, spanOf(DateTime(2025), DateTime(2025, 12, 31)));
    });
  });

  group('a cancel is null', () {
    for (final (how, leave)
        in <(String, Future<void> Function(WidgetTester, ChartTimeframeRobot))>[
          ('✕', (tester, robot) => robot.close()),
          (
            'the barrier',
            (tester, robot) async {
              await tester.tapAt(const Offset(10, 10));
              await tester.pumpAndSettle();
            },
          ),
          (
            'back',
            (tester, robot) async {
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
            },
          ),
        ]) {
      testWidgets(how, (tester) async {
        final robot = ChartTimeframeRobot(tester);
        final outcome = await robot.show(initial: december);
        await robot.shortcut(ChartShortcut.lastWeek);
        await leave(tester, robot);
        expect(robot.isOpen, isFalse);
        expect(outcome.returned, isTrue);
        expect(outcome.result, isNull);
      });
    }
  });

  group('the shortcuts (CF)', () {
    for (final (start, weeks) in [
      (
        CalendarWeekStart.monday,
        (
          spanOf(DateTime(2026, 12, 7), DateTime(2026, 12, 13)),
          spanOf(DateTime(2026, 11, 30), DateTime(2026, 12, 6)),
        ),
      ),
      (
        CalendarWeekStart.sunday,
        (
          spanOf(DateTime(2026, 12, 13), DateTime(2026, 12, 19)),
          spanOf(DateTime(2026, 12, 6), DateTime(2026, 12, 12)),
        ),
      ),
    ]) {
      testWidgets('each fills both days on a ${start.name} week, and only '
          'its row is checked', (tester) async {
        final expected = {
          ChartShortcut.thisWeek: weeks.$1,
          ChartShortcut.lastWeek: weeks.$2,
          ChartShortcut.thisMonth: december,
          ChartShortcut.lastMonth: spanOf(
            DateTime(2026, 11),
            DateTime(2026, 11, 30),
          ),
          ChartShortcut.thisYear: spanOf(
            DateTime(2026),
            DateTime(2026, 12, 31),
          ),
          ChartShortcut.lastYear: spanOf(
            DateTime(2025),
            DateTime(2025, 12, 31),
          ),
        };
        final robot = ChartTimeframeRobot(tester);
        for (final MapEntry(key: shortcut, value: span) in expected.entries) {
          final outcome = await robot.show(
            initial: spanOf(DateTime(2026, 3, 3), DateTime(2026, 3, 4)),
            weekStart: start,
          );
          expect(robot.checkedIds, isEmpty);
          await robot.shortcut(shortcut);
          expect(robot.checkedIds, [
            SemanticsIds.chartTimeframeShortcut(shortcut),
          ], reason: shortcut.name);
          await robot.done();
          expect(outcome.result, span, reason: shortcut.name);
        }
      });
    }

    testWidgets('the window it opens on checks its shortcut', (tester) async {
      final robot = ChartTimeframeRobot(tester);
      await robot.show(initial: december);
      expect(robot.checkedIds, [
        SemanticsIds.chartTimeframeShortcut(ChartShortcut.thisMonth),
      ]);
      expect(robot.fromText, 'Tue, Dec 1, 2026');
      expect(robot.toText, 'Thu, Dec 31, 2026');
    });
  });

  group('From and To keep their order (CF)', () {
    testWidgets('a From after the To moves the To to it, and a To before '
        'the From moves the From', (tester) async {
      final robot = ChartTimeframeRobot(tester);
      final outcome = await robot.show(
        initial: spanOf(DateTime(2026, 12), DateTime(2026, 12, 5)),
      );
      await robot.tap(from);
      expect(robot.pickerOpen, isTrue);
      await robot.pickDay(DateTime.utc(2026, 12, 20));
      expect(robot.fromText, 'Sun, Dec 20, 2026');
      expect(robot.toText, 'Sun, Dec 20, 2026');

      await robot.tap(to);
      await robot.pickDay(DateTime.utc(2026, 12, 10));
      expect(robot.fromText, 'Thu, Dec 10, 2026');
      expect(robot.toText, 'Thu, Dec 10, 2026');

      await robot.done();
      expect(
        outcome.result,
        spanOf(DateTime(2026, 12, 10), DateTime(2026, 12, 10)),
      );
    });

    testWidgets('the picker opens once on a double tap, within the '
        'reader\'s years', (tester) async {
      final robot = ChartTimeframeRobot(tester);
      final handle = tester.ensureSemantics();
      await robot.show(initial: december);
      // Two activations before a frame: the second reaches the row only as
      // a screen reader's action — a pointer meets the navigator, which
      // absorbs every pointer from the push to the next frame.
      final row = find.semantics.byPredicate((node) => node.identifier == from);
      tester.semantics.tap(row);
      tester.semantics.tap(row);
      await tester.pumpAndSettle();
      expect(robot.pickerOpen, isTrue);
      expect(robot.picker.firstDate, DateTime.utc(1970));
      expect(robot.picker.lastDate, DateTime.utc(2100, 12, 31));
      // A second picker would be under the first: one cancel leaves none.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(robot.pickerOpen, isFalse);
      expect(robot.isOpen, isTrue);
      handle.dispose();
    });
  });

  for (final (locale, scale) in const [
    (Locale('en'), 1.0),
    (Locale('de'), 2.0),
  ]) {
    testWidgets('${locale.languageCode} at $scale: the day rows stand still '
        'across every shortcut', (tester) async {
      final robot = ChartTimeframeRobot(tester);
      await robot.show(initial: december, locale: locale, textScale: scale);
      final fromRect = robot.rectOf(from);
      final toRect = robot.rectOf(to);
      for (final shortcut in ChartShortcut.values) {
        await robot.shortcut(shortcut);
        // Back to the top, where the rows were first measured.
        tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: robot.sheet,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        expect(robot.rectOf(from), fromRect, reason: shortcut.name);
        expect(robot.rectOf(to), toRect, reason: shortcut.name);
      }
    });
  }

  testWidgets('the shortcuts are one mutually exclusive group', (tester) async {
    final handle = tester.ensureSemantics();
    final robot = ChartTimeframeRobot(tester);
    await robot.show(initial: december);
    for (final id in ChartTimeframeRobot.shortcutIds) {
      final data = robot.semanticsOf(id);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(
        data.flagsCollection.isChecked,
        id == SemanticsIds.chartTimeframeShortcut(ChartShortcut.thisMonth)
            ? CheckedState.isTrue
            : CheckedState.isFalse,
        reason: id,
      );
    }
    handle.dispose();
  });

  // Last in the file: the real fonts stay loaded for every test after them.
  group('real fonts', () {
    setUpAll(loadGoldenFonts);

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} at 2.0 on 360 × 780: nothing '
          'overflows, no text is cut, every target is 48 dp and named', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final robot = ChartTimeframeRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          await robot.show(
            initial: spanOf(DateTime(2026, 9, 30), DateTime(2026, 12, 31)),
            locale: locale,
            textScale: 2.0,
          );
        });
        expect(errors, isEmpty);
        // The title's 17 px line at 2.0 is a few dp taller than the 48 dp
        // header row, as on every sheet with this header; it stands whole
        // between ✕ and Done (§3), its glyphs uncut.
        final except = {'Zeitraum', 'Interval'};
        expect(textCuts(tester, robot.sheet, except: except), isEmpty);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // The body scrolls at 2.0: the end is judged where it is drawn.
        await tester.ensureVisible(
          robot.byId(
            SemanticsIds.chartTimeframeShortcut(ChartShortcut.lastYear),
          ),
        );
        await tester.pumpAndSettle();
        expect(textCuts(tester, robot.sheet, except: except), isEmpty);
        handle.dispose();
      });
    }
  });
}
