import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/utils/category_allowlist.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/widgets/form_rows.dart';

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
        missedOnly: true,
      ),
      onChanged: writes.add,
    );

    expect(robot.order, OverviewOrder.newestFirst);
    expect(robot.orderLabel, robot.l10n.overviewOrderNewestFirst);
    expect(robot.rows, OverviewRows.perEvent);
    expect(robot.rowsLabel, robot.l10n.overviewRowsPerEvent);
    expect(robot.missedOnly, isTrue);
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

    await robot.toggleMissedOnly();
    expect(
      writes.last,
      const OverviewListOptions(
        order: OverviewOrder.newestFirst,
        rows: OverviewRows.perEvent,
        missedOnly: true,
      ),
    );
    expect(robot.missedOnly, isTrue);
    expect(writes, hasLength(3));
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
      await robot.toggleMissedOnly();

      await leave(robot);

      expect(robot.isOpen, isFalse);
      expect(writes, [const OverviewListOptions(missedOnly: true)]);
    });
  }

  testWidgets('outside list mode Order and Rows are disabled, never hidden; '
      'Missed only stays live', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(mode: AgendaDayListMode.month, onChanged: writes.add);

    expect(robot.enabled(SemanticsIds.overviewOrder), isFalse);
    expect(robot.enabled(SemanticsIds.overviewRows), isFalse);
    expect(robot.enabled(SemanticsIds.overviewMissedOnly), isTrue);

    await robot.tapRow(SemanticsIds.overviewOrder);
    expect(robot.menuOpen, isFalse);
    await robot.tapRow(SemanticsIds.overviewRows);
    expect(robot.menuOpen, isFalse);

    await robot.toggleMissedOnly();
    expect(writes, [const OverviewListOptions(missedOnly: true)]);
  });

  testWidgets('in Year mode Missed only is disabled too, never hidden: the '
      'tiles do not change with it (D33)', (tester) async {
    final robot = OverviewOptionsRobot(tester);
    await robot.show(mode: AgendaDayListMode.year, onChanged: writes.add);

    expect(robot.enabled(SemanticsIds.overviewOrder), isFalse);
    expect(robot.enabled(SemanticsIds.overviewRows), isFalse);
    expect(robot.enabled(SemanticsIds.overviewMissedOnly), isFalse);
    expect(robot.enabled(SemanticsIds.overviewCategories), isTrue);

    await robot.tapRow(SemanticsIds.overviewMissedOnly);
    expect(robot.missedOnly, isFalse);
    expect(writes, isEmpty);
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
      SemanticsIds.overviewMissedOnly,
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

  group('Categories (D22)', () {
    late List<Set<String>> picks;

    setUp(() {
      picks = [];
      CalendarCategories.updateCache([
        for (var i = 0; i < 4; i++)
          CalendarCategory(
            id: 'c$i',
            name: 'Cat$i',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: i,
            isBuiltIn: false,
          ),
      ]);
    });

    tearDown(() => CalendarCategories.updateCache(const []));

    testWidgets('the first row reads the allowlist back: All, two names, '
        'then "+N more"', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add);
      expect(robot.categoriesValue, robot.l10n.calendarFilterCategoriesAll);
      expect(
        tester
            .getTopLeft(
              find.bySemanticsIdentifier(SemanticsIds.overviewCategories),
            )
            .dy,
        lessThan(
          tester
              .getTopLeft(
                find.bySemanticsIdentifier(SemanticsIds.overviewOrder),
              )
              .dy,
        ),
        reason: 'above Order',
      );
      await robot.close();

      await robot.show(onChanged: writes.add, categoryIds: {'c2', 'c0'});
      expect(robot.categoriesValue, 'Cat0, Cat2');
      await robot.close();

      await robot.show(onChanged: writes.add, categoryIds: {'c0', 'c1', 'c3'});
      expect(
        robot.categoriesValue,
        'Cat0, Cat1 ${robot.l10n.categoriesMore(1)}',
      );
    });

    testWidgets('a pick opens the picker over the sheet, applies at once and '
        'reports once; the same set again reports nothing', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add, onCategoriesChanged: picks.add);

      await robot.openCategories();
      expect(robot.pickerOpen, isTrue);
      expect(robot.isOpen, isTrue, reason: 'the sheet stays under it');
      await robot.pickerSelectNone();
      await robot.togglePickerRow('c1');
      await robot.pickerDone();

      expect(robot.pickerOpen, isFalse);
      expect(picks, [
        {'c1'},
      ]);
      expect(robot.categoriesValue, 'Cat1');

      await robot.pickCategories({'c1'});
      expect(picks, hasLength(1));

      await robot.openCategories();
      await robot.pickerClose();
      expect(picks, hasLength(1), reason: 'a dismissed picker changes nothing');
      expect(writes, isEmpty);
    });

    testWidgets('a pick covering every offered category collapses to the '
        'empty allowlist', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(
        onChanged: writes.add,
        categoryIds: {'c0'},
        onCategoriesChanged: picks.add,
      );

      await robot.openCategories();
      await robot.pickerSelectAll();
      await robot.pickerDone();

      expect(picks, [<String>{}]);
      expect(robot.categoriesValue, robot.l10n.calendarFilterCategoriesAll);
    });

    /// "Every offered category" is read after the picker returns: a category
    /// created inside it is offered by then, and leaving it un-ticked is a
    /// narrowing, never "all" (RD3 F6).
    testWidgets('a category created inside the picker and left un-ticked '
        'keeps the allowlist explicit', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add, onCategoriesChanged: picks.add);

      await robot.openCategories();
      // What Create category does through the facade; a toggle back and
      // forth rebuilds the list.
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'c4',
          name: 'Cat4',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 4,
          isBuiltIn: false,
        ),
      ]);
      await robot.togglePickerRow('c0');
      await robot.togglePickerRow('c0');
      expect(robot.pickerRowTicked('c4'), isFalse);
      await robot.pickerDone();

      expect(picks, [
        {'c0', 'c1', 'c2', 'c3'},
      ]);
    });

    testWidgets('a pick that turns All into two names and "+N more" takes '
        'the value\'s second line, never an ellipsis, under the semantics '
        'refresh (D33)', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add, surface: const Size(360, 780));
      expect(robot.categoriesValue, robot.l10n.calendarFilterCategoriesAll);
      expect(find.byType(FormSheetSemanticsRefresh), findsOneWidget);
      final before = robot.sheetRect.height;

      await robot.pickCategories({'c0', 'c1', 'c3'});

      expect(
        robot.categoriesValue,
        'Cat0, Cat1 ${robot.l10n.categoriesMore(1)}',
      );
      final value = robot.categoriesValueParagraph;
      expect(value.maxLines, FormMetrics.valueMaxLines);
      expect(value.didExceedMaxLines, isFalse);
      expect(
        robot.sheetRect.height,
        greaterThan(before),
        reason: 'the read-back wraps to its second line at 360 dp',
      );
    });

    testWidgets('an archived category in the allowlist is still read back', (
      tester,
    ) async {
      CalendarCategories.updateCache([
        for (var i = 0; i < 4; i++)
          CalendarCategory(
            id: 'c$i',
            name: 'Cat$i',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: i,
            isBuiltIn: false,
            isHidden: i == 2,
          ),
      ]);
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add, categoryIds: {'c2', 'c0'});

      expect(robot.categoriesValue, 'Cat0, Cat2');
    });

    /// A partner's own categories are offered in a group of their own
    /// (share surfaces §6.10), as the agenda's filter offers them: the
    /// overview lists a partner's events, so an allowlist must be able to
    /// keep them. A hidden one (Choir) has no events here and no row.
    group('a partner\'s categories', () {
      const maria = PartnerLook(name: 'Maria');

      setUp(() {
        CalendarCategories.updateCache([
          for (var i = 0; i < 2; i++)
            CalendarCategory(
              id: 'c$i',
              name: 'Cat$i',
              colorValue: 0xFF1E88E5,
              iconKey: 'event',
              sortOrder: i,
              isBuiltIn: false,
            ),
          for (final (id, name) in const [
            ('p-night', 'Night shift'),
            ('p-choir', 'Choir'),
          ])
            CalendarCategory(
              id: id,
              name: name,
              colorValue: 0xFF8E24AA,
              iconKey: 'work',
              sortOrder: 0,
              isBuiltIn: false,
              fromPartner: true,
            ),
        ]);
        CalendarCategories.updatePartnerHidden({'p-choir'});
      });

      tearDown(() => CalendarCategories.updatePartnerHidden(const {}));

      /// H1 fix pass, finding 2: the store reads the catalogue after the
      /// picker returns, the partner's group listed beside mine.
      Future<void> createInside(OverviewOptionsRobot robot) async {
        CalendarCategories.updateCache([
          ...CalendarCategories.all,
          const CalendarCategory(
            id: 'c-new',
            name: 'Made here',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 9,
            isBuiltIn: false,
          ),
        ]);
        // What Create category does through the facade; a toggle back and
        // forth rebuilds the list.
        await robot.togglePickerRow('c0');
        await robot.togglePickerRow('c0');
        expect(robot.pickerRowTicked('c-new'), isFalse);
      }

      testWidgets('a category created inside the picker and left un-ticked '
          'keeps my part a list beside their group', (tester) async {
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          onCategoriesChanged: picks.add,
          partnerLook: maria,
        );

        await robot.openCategories();
        await createInside(robot);
        await robot.pickerDone();

        expect(picks.last, {'c0', 'c1', CategoryAllowlist.partnerEntry});
      });

      testWidgets('a category created inside the picker, ticked, with an old '
          'one un-ticked, is kept', (tester) async {
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          onCategoriesChanged: picks.add,
          partnerLook: maria,
        );

        await robot.openCategories();
        await createInside(robot);
        await robot.togglePickerRow('c-new');
        await robot.togglePickerRow('c1');
        await robot.pickerDone();

        expect(picks.last, {'c0', 'c-new', CategoryAllowlist.partnerEntry});
      });

      testWidgets('an empty allowlist opens both groups ticked; choosing '
          'every one of theirs stores their group (D29)', (tester) async {
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          onCategoriesChanged: picks.add,
          partnerLook: maria,
        );

        await robot.openCategories();
        expect(robot.pickerHasSection('From Maria'), isTrue);
        expect(robot.pickerLists('p-choir'), isFalse);
        for (final id in ['c0', 'c1', 'p-night']) {
          expect(robot.pickerRowTicked(id), isTrue, reason: id);
        }
        await robot.pickerSelectNone();
        await robot.togglePickerRow('p-night');
        await robot.pickerDone();

        expect(picks, [
          {CategoryAllowlist.partnerEntry},
        ]);
        expect(robot.categoriesValue, 'Night shift');
      });

      testWidgets('ticking only mine is a narrowing stored as my group; '
          'ticking both groups whole collapses to the empty allowlist', (
        tester,
      ) async {
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          onCategoriesChanged: picks.add,
          partnerLook: maria,
        );

        await robot.pickCategories({'c0', 'c1'});
        expect(picks.last, {CategoryAllowlist.mineEntry});
        expect(robot.categoriesValue, 'Cat0, Cat1');

        await robot.pickCategories({'c0'});
        expect(picks.last, {'c0'}, reason: 'a part of mine stays a list');
        expect(robot.categoriesValue, 'Cat0');

        await robot.openCategories();
        await robot.pickerSelectAll();
        await robot.pickerDone();
        expect(picks.last, isEmpty);
        expect(robot.categoriesValue, robot.l10n.calendarFilterCategoriesAll);
      });

      testWidgets('R18: a saved view holding all of mine reads as off once '
          'the pair ends, and as only mine again when it is back', (
        tester,
      ) async {
        const ids = {CategoryAllowlist.mineEntry};
        final partners = [
          for (final c in CalendarCategories.all)
            if (c.fromPartner) c,
        ];
        final myEvent = CalendarEvent(
          id: 'm',
          title: 'Mine',
          categoryId: 'c1',
          startDate: DateTime.utc(2027, 3, 4),
        );
        final theirEvent = CalendarEvent(
          id: 'p',
          title: 'Theirs',
          categoryId: 'p-night',
          startDate: DateTime.utc(2027, 3, 4),
          fromPartner: true,
        );

        CalendarCategories.updateCache([
          for (final c in CalendarCategories.all)
            if (!c.fromPartner) c,
        ]);
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          categoryIds: ids,
          partnerLook: maria,
        );
        expect(CategoryAllowlist.filtersNothing(ids), isTrue);
        expect(robot.categoriesValue, robot.l10n.calendarFilterCategoriesAll);
        expect(
          EventAgenda.passesEventFilters(myEvent, categoryIds: ids),
          isTrue,
        );
        await robot.close();

        CalendarCategories.updateCache([
          ...CalendarCategories.all,
          ...partners,
        ]);
        await robot.show(
          onChanged: writes.add,
          categoryIds: ids,
          partnerLook: maria,
        );
        expect(CategoryAllowlist.filtersNothing(ids), isFalse);
        expect(robot.categoriesValue, 'Cat0, Cat1');
        expect(
          EventAgenda.passesEventFilters(myEvent, categoryIds: ids),
          isTrue,
        );
        expect(
          EventAgenda.passesEventFilters(theirEvent, categoryIds: ids),
          isFalse,
        );
      });

      testWidgets('the row counts over both groups and never names a stale '
          'id', (tester) async {
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          onChanged: writes.add,
          categoryIds: {'c0', 'c1', 'p-night', 'p-choir', 'deleted'},
          partnerLook: maria,
        );
        expect(
          robot.categoriesValue,
          'Cat0, Cat1 ${robot.l10n.categoriesMore(1)}',
        );
        await robot.close();

        await robot.show(
          onChanged: writes.add,
          categoryIds: {'p-choir', 'deleted'},
          partnerLook: maria,
        );
        expect(robot.categoriesValue, robot.l10n.calendarFilterNoCategories);
      });
    });
  });

  // `docs/calendar-overview-layers-roadmap.md` §4.8, D9, D15.
  group('Also show: holidays and fasting', () {
    tearDown(FastingCalendar.resetConfiguration);

    testWidgets('a second group under the first, which keeps its rows and '
        'their order; Holidays on and Fasting off by default', (tester) async {
      final robot = OverviewOptionsRobot(tester);
      await robot.show(onChanged: writes.add);

      expect(robot.switchIds, [
        SemanticsIds.overviewMissedOnly,
        SemanticsIds.overviewShowHolidays,
        SemanticsIds.overviewShowFasting,
      ]);
      expect(robot.alsoShowLabelAboveLayers, isTrue);
      expect(robot.showHolidays, isTrue);
      expect(robot.showFasting, isFalse);
      for (final id in [
        SemanticsIds.overviewCategories,
        SemanticsIds.overviewOrder,
        SemanticsIds.overviewRows,
        SemanticsIds.overviewMissedOnly,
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
      testWidgets('under Missed only in ${mode.name} both are disabled in '
          'place with their values, and live again once it is off', (
        tester,
      ) async {
        FastingCalendar.configure(
          traditions: const {FastingTradition.orthodox},
        );
        final robot = OverviewOptionsRobot(tester);
        await robot.show(
          mode: mode,
          initial: const OverviewListOptions(
            missedOnly: true,
            showFasting: true,
          ),
          onChanged: writes.add,
        );

        expect(robot.enabled(SemanticsIds.overviewShowHolidays), isFalse);
        expect(robot.enabled(SemanticsIds.overviewShowFasting), isFalse);
        expect(robot.showHolidays, isTrue);
        expect(robot.showFasting, isTrue);
        await robot.tapRow(SemanticsIds.overviewShowHolidays);
        await robot.tapRow(SemanticsIds.overviewShowFasting);
        expect(writes, isEmpty);

        await robot.toggleMissedOnly();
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
        initial: const OverviewListOptions(missedOnly: true),
        onChanged: writes.add,
      );

      expect(robot.enabled(SemanticsIds.overviewShowHolidays), isTrue);
      expect(robot.enabled(SemanticsIds.overviewShowFasting), isTrue);
      await robot.toggleHolidays();
      expect(writes, [
        const OverviewListOptions(missedOnly: true, showHolidays: false),
      ]);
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
