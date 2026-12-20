import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/overview_options_robot.dart';

/// The overview list's options sheet (`docs/calendar-overview-list-roadmap.md`
/// §3.2 item 6): a live-apply sub-sheet, so every control writes at once and
/// every way out keeps what was set.
void main() {
  late List<OverviewListOptions> writes;

  setUp(() => writes = []);

  testWidgets('opens on the options it was handed', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(
      initial: const OverviewListOptions(
        order: OverviewOrder.newestFirst,
        rows: OverviewRows.perEvent,
      ),
      onChanged: writes.add,
    );

    expect(robot.order, OverviewOrder.newestFirst);
    expect(robot.orderLabel, robot.l10n.overviewOrderNewestFirst);
    expect(robot.rows, OverviewRows.perEvent);
    expect(robot.rowsLabel, robot.l10n.overviewRowsPerEvent);
    expect(writes, isEmpty);
  });

  testWidgets('each control writes at once and the sheet redraws', (
    tester,
  ) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(onChanged: writes.add);

    await robot.pickOrder(OverviewOrder.newestFirst);
    expect(
      writes.last,
      const OverviewListOptions(order: OverviewOrder.newestFirst),
    );
    expect(robot.orderLabel, robot.l10n.overviewOrderNewestFirst);

    await robot.pickRows(OverviewRows.perEvent);
    expect(
      writes.last,
      const OverviewListOptions(
        order: OverviewOrder.newestFirst,
        rows: OverviewRows.perEvent,
      ),
    );
    expect(robot.rowsLabel, robot.l10n.overviewRowsPerEvent);
    expect(writes, hasLength(2));
    expect(robot.isOpen, isTrue, reason: 'nothing to confirm, nothing closes');
  });

  testWidgets('the current item wears the check; picking it writes nothing', (
    tester,
  ) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(onChanged: writes.add);

    await robot.tapRow(SemanticsIds.overviewOrder);
    expect(robot.menuItemChecked(SemanticsIds.overviewOrderOldest), isTrue);
    expect(robot.menuItemChecked(SemanticsIds.overviewOrderNewest), isFalse);
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.overviewOrderOldest),
    );
    await tester.pumpAndSettle();

    expect(writes, isEmpty);
  });

  for (final (name, leave)
      in <(String, Future<void> Function(OverviewOptionsRobot))>[
        ('✕', (robot) => robot.close()),
        ('the barrier', (robot) => robot.tapBarrier()),
        ('a drag', (robot) => robot.dragDown()),
      ]) {
    testWidgets('$name closes the sheet and keeps what was set', (
      tester,
    ) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add);
      await robot.toggleHolidays();

      await leave(robot);

      expect(robot.isOpen, isFalse);
      expect(writes, [const OverviewListOptions(showHolidays: false)]);
    });
  }

  for (final mode in [AgendaDayListMode.month, AgendaDayListMode.year]) {
    testWidgets('outside list mode (${mode.name}) Order and Rows are '
        'disabled, never hidden; the layers stay live', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(mode: mode, onChanged: writes.add);

      expect(robot.enabled(SemanticsIds.overviewOrder), isFalse);
      expect(robot.enabled(SemanticsIds.overviewRows), isFalse);
      expect(robot.enabled(SemanticsIds.overviewShowHolidays), isTrue);

      await robot.tapRow(SemanticsIds.overviewOrder);
      expect(robot.menuOpen, isFalse);
      await robot.tapRow(SemanticsIds.overviewRows);
      expect(robot.menuOpen, isFalse);

      await robot.toggleHolidays();
      expect(writes, [const OverviewListOptions(showHolidays: false)]);
    });
  }

  // S4b of `docs/calendar-linked-views-roadmap.md`, §10.7: Categories and
  // Missed only left for the Filters sheet.
  testWidgets('List options is Order and Rows, then Also show over Holidays '
      'and Fasting, and nothing else', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(onChanged: writes.add);

    expect(find.text(robot.l10n.overviewListOptions), findsOneWidget);
    expect(
      [
        for (final row in tester.widgetList<FormPickerRow>(
          find.byType(FormPickerRow),
        ))
          row.identifier,
      ],
      [SemanticsIds.overviewOrder, SemanticsIds.overviewRows],
    );
    expect(robot.switchIds, [
      SemanticsIds.overviewShowHolidays,
      SemanticsIds.overviewShowFasting,
    ]);
    expect(robot.alsoShowLabelAboveLayers, isTrue);
  });

  // §10.7's figure, from the designer's real-font render and measured before
  // the system's bottom inset: real glyphs (the test font's draw the rows 32
  // dp taller) and no inset, so the sheet's content alone counts.
  testWidgets('List options is 334 dp at en 1.0 with no system inset', (
    tester,
  ) async {
    await tester.runAsync(loadGoldenFonts);
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    final robot = OverviewOptionsRobot(tester);
    await robot.show(onChanged: writes.add, surface: const Size(360, 780));

    expect(robot.sheetRect.height, moreOrLessEquals(334, epsilon: 1));
  });

  testWidgets('German at 200 % on a 360 × 780 phone: no overflow, every label '
      'whole', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    final errors = await layoutErrorsDuring(() async {
      await robot.show(
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(360, 780),
        initial: const OverviewListOptions(
          order: OverviewOrder.newestFirst,
          rows: OverviewRows.perEvent,
        ),
        onChanged: writes.add,
      );
    });

    expect(errors, isEmpty);
    for (final id in [
      SemanticsIds.overviewOrder,
      SemanticsIds.overviewRows,
      SemanticsIds.overviewShowHolidays,
      SemanticsIds.overviewShowFasting,
    ]) {
      await robot.reveal(id);
      expect(robot.controlLabelWhole(id), isTrue, reason: id);
    }
  });

  testWidgets('a Rows change writes rows alone', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(onChanged: writes.add);

    await robot.pickRows(OverviewRows.perEvent);

    expect(writes, [const OverviewListOptions(rows: OverviewRows.perEvent)]);
  });

  // `docs/calendar-overview-layers-roadmap.md` §4.8, D9, D15.
  group('Also show: holidays and fasting', () {
    tearDown(FastingCalendar.resetConfiguration);

    testWidgets('a second group under the first, which keeps its rows and '
        'their order; Holidays on and Fasting off by default', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add);

      expect(robot.switchIds, [
        SemanticsIds.overviewShowHolidays,
        SemanticsIds.overviewShowFasting,
      ]);
      expect(robot.alsoShowLabelAboveLayers, isTrue);
      expect(robot.showHolidays, isTrue);
      expect(robot.showFasting, isFalse);
      for (final id in [
        SemanticsIds.overviewOrder,
        SemanticsIds.overviewRows,
        SemanticsIds.overviewShowHolidays,
      ]) {
        expect(robot.enabled(id), isTrue, reason: id);
      }
    });

    testWidgets('each switch writes at once through onChanged', (tester) async {
      FastingCalendar.configure(traditions: const {FastingTradition.orthodox});
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add);

      await robot.toggleHolidays();
      expect(writes, [const OverviewListOptions(showHolidays: false)]);
      expect(robot.showHolidays, isFalse);

      await robot.toggleFasting();
      expect(
        writes.last,
        const OverviewListOptions(showHolidays: false, showFasting: true),
      );
      expect(robot.showFasting, isTrue);
      expect(writes, hasLength(2));
      expect(robot.isOpen, isTrue);
    });

    for (final mode in [AgendaDayListMode.list, AgendaDayListMode.month]) {
      testWidgets('under the filter\'s Missed only in ${mode.name} both are '
          'disabled in place with their values, and live without it', (
        tester,
      ) async {
        FastingCalendar.configure(
          traditions: const {FastingTradition.orthodox},
        );
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          mode: mode,
          initial: const OverviewListOptions(showFasting: true),
          missedOnly: true,
          onChanged: writes.add,
        );

        expect(robot.enabled(SemanticsIds.overviewShowHolidays), isFalse);
        expect(robot.enabled(SemanticsIds.overviewShowFasting), isFalse);
        expect(robot.showHolidays, isTrue);
        expect(robot.showFasting, isTrue);
        await robot.tapRow(SemanticsIds.overviewShowHolidays);
        await robot.tapRow(SemanticsIds.overviewShowFasting);
        expect(writes, isEmpty);
        await robot.close();

        await robot.show(
          mode: mode,
          initial: const OverviewListOptions(showFasting: true),
          onChanged: writes.add,
        );
        expect(robot.enabled(SemanticsIds.overviewShowHolidays), isTrue);
        expect(robot.enabled(SemanticsIds.overviewShowFasting), isTrue);
      });
    }

    testWidgets('in Year mode Missed only is inert, so the layers stay live', (
      tester,
    ) async {
      FastingCalendar.configure(traditions: const {FastingTradition.orthodox});
      final robot = OverviewOptionsRobot(tester);
      await robot.show(
        mode: AgendaDayListMode.year,
        missedOnly: true,
        onChanged: writes.add,
      );

      expect(robot.enabled(SemanticsIds.overviewShowHolidays), isTrue);
      expect(robot.enabled(SemanticsIds.overviewShowFasting), isTrue);
      await robot.toggleHolidays();
      expect(writes, [const OverviewListOptions(showHolidays: false)]);
    });

    testWidgets('Fasting is disabled with its stored value while no tradition '
        'is on, and live once one is (D15)', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(
        initial: const OverviewListOptions(showFasting: true),
        onChanged: writes.add,
      );

      expect(FastingCalendar.isEnabled, isFalse);
      expect(robot.enabled(SemanticsIds.overviewShowFasting), isFalse);
      expect(robot.showFasting, isTrue);
      await robot.tapRow(SemanticsIds.overviewShowFasting);
      expect(writes, isEmpty);
      await robot.close();

      FastingCalendar.configure(traditions: const {FastingTradition.catholic});
      await robot.show(
        initial: const OverviewListOptions(showFasting: true),
        onChanged: writes.add,
      );
      expect(robot.enabled(SemanticsIds.overviewShowFasting), isTrue);
      await robot.toggleFasting();
      expect(writes, [const OverviewListOptions()]);
    });
  });
}
