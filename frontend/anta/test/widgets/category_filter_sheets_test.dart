import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_filter_scope.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/utils/calendar_filter_summary.dart';
import 'package:anta/utils/category_allowlist.dart';
import 'package:anta/utils/custom_snackbar.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/widgets/agenda_filters_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/filter_check_list_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';
import 'support/semantics_geometry.dart';

/// `CategoryPickerSheet.pickMulti` is semantics-free — a set in, a set out —
/// so the two filter sheets are what decide what the set *means*. The agenda
/// holds an **allowlist** (empty = all) and the calendar filter a **denylist**
/// (empty = show all), and the caller is what inverts. These pin both
/// directions — and, for the calendar's sheet, the two-level summary: every
/// row reads its value back, every sub-sheet's Done lands in the draft, and
/// only Apply pops it.
void main() {
  void seed(int count) {
    CalendarCategories.updateCache([
      for (var i = 0; i < count; i++)
        CalendarCategory(
          id: 'c$i',
          name: 'Cat$i',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: i,
          isBuiltIn: false,
        ),
    ]);
  }

  /// [mine] categories of this person's, then three of the partner's own —
  /// Choir, Night shift, Pilates, by name as the facade orders them — and
  /// [partnerHidden] hidden on this phone (share surfaces §6.4), so out of
  /// `partnerShown`. [builtIn] adds this person's Gym, the built-in a
  /// partner's event can share.
  void seedWithPartner(
    int mine, {
    Set<String> partnerHidden = const {},
    bool builtIn = false,
  }) {
    CalendarCategories.updateCache([
      if (builtIn)
        const CalendarCategory(
          id: 'gym',
          name: 'Gym',
          colorValue: 0xFF43A047,
          iconKey: 'fitness_center',
          sortOrder: -1,
          isBuiltIn: true,
        ),
      for (var i = 0; i < mine; i++)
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
        ('p-pilates', 'Pilates'),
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
    CalendarCategories.updatePartnerHidden(partnerHidden);
  }

  /// A partner's event, by the category id it was stored with.
  CalendarEvent partnerEvent(String categoryId) => CalendarEvent(
    id: 'pe-$categoryId',
    title: 'Theirs',
    categoryId: categoryId,
    startDate: DateTime.utc(2027, 3, 4),
    fromPartner: true,
  );

  CalendarEvent myEvent(String categoryId) => CalendarEvent(
    id: 'me-$categoryId',
    title: 'Mine',
    categoryId: categoryId,
    startDate: DateTime.utc(2027, 3, 4),
  );

  const maria = PartnerLook(name: 'Maria');

  tearDown(() {
    CalendarCategories.updatePartnerHidden(const {});
    CalendarCategories.updateCache(const []);
  });

  Future<void> pumpHost(
    WidgetTester tester,
    Future<void> Function(BuildContext context) open,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The picker's own Done — by id, since the host sheet under it may carry
  /// the same word.
  Finder pickerApply() =>
      find.bySemanticsIdentifier(SemanticsIds.categoryPickDone);

  /// One row inside the sub-sheet. The row behind it names the selection too,
  /// so a bare text finder is ambiguous while the picker is open.
  Finder pickerRow(String label) => find.descendant(
    of: find.byType(CategoryPickerSheet),
    matching: find.text(label),
  );

  group('calendar filter sheet', () {
    const tracked = CalendarGridFilters(trackedOnly: true);
    const missedOnly = CalendarGridFilters(missedOnly: true);
    const everyTrait = CalendarGridFilters(
      trackedOnly: true,
      missedOnly: true,
      linkedNotesOnly: true,
      moneyOnly: true,
      withDescriptionOnly: true,
      countedOnly: true,
      hideEnded: true,
    );

    // The sheet resolves the preset service for its Saved filter row; bound
    // to an in-memory database so the row can read a name back.
    late AppDatabase db;
    late FilterPresetService service;

    setUp(() async {
      DatabaseLifecycle.notifyDatabaseSwitching();
      FilterPresetService.reset();
      db = await openTestDatabase();
      service = await FilterPresetService.forTesting(db);
    });

    tearDown(() async {
      FilterPresetService.reset();
      FastingCalendar.resetConfiguration();
      await db.close();
    });

    Finder id(String value) => find.bySemanticsIdentifier(value);

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    /// The row an id sits on, with the value it reads back.
    FormPickerRow row(WidgetTester tester, String rowId) =>
        tester.widget<FormPickerRow>(
          find.ancestor(of: id(rowId), matching: find.byType(FormPickerRow)),
        );

    FormSwitchRow switchRow(WidgetTester tester, String rowId) =>
        tester.widget<FormSwitchRow>(
          find.ancestor(of: id(rowId), matching: find.byType(FormSwitchRow)),
        );

    FormActionRow resetRow(WidgetTester tester) => tester.widget<FormActionRow>(
      find.ancestor(
        of: id(SemanticsIds.filterReset),
        matching: find.byType(FormActionRow),
      ),
    );

    FormActionRow actionRow(WidgetTester tester, String rowId) =>
        tester.widget<FormActionRow>(
          find.ancestor(of: id(rowId), matching: find.byType(FormActionRow)),
        );

    /// The two rows under the Saved filter row.
    FormActionRow updateRow(WidgetTester tester) =>
        actionRow(tester, SemanticsIds.filterUpdateSaved);
    FormActionRow saveRow(WidgetTester tester) =>
        actionRow(tester, SemanticsIds.filterSave);

    /// Opens the sheet on a phone tall enough that no row sits below the
    /// fold, so every id can be tapped without scrolling.
    Future<_Applied> open(
      WidgetTester tester,
      CalendarGridFilters filters, {
      bool sandbox = false,
      CalendarFilterScope scope = CalendarFilterScope.calendar,
      PartnerLook partnerLook = const PartnerLook(),
      int chipRows = SettingsKeys.defaultCalendarSavedFilterChipRows,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1400);
      final applied = _Applied();
      await pumpHost(tester, (context) async {
        applied.value = await CalendarFilterSheet.show(
          context,
          filters: filters,
          sandbox: sandbox,
          scope: scope,
          partnerLook: partnerLook,
          chipRows: chipRows,
        );
        applied.returned = true;
      });
      return applied;
    }

    testWidgets('the Categories row reads All, opens the picker, and the '
        'denylist is the inverse of its answer', (tester) async {
      seed(15);
      final applied = await open(tester, CalendarGridFilters.none);

      expect(row(tester, SemanticsIds.filterCategories).value, 'All');

      await tap(tester, id(SemanticsIds.filterCategories));
      expect(find.byType(CategoryPickerSheet), findsOneWidget);
      // Everything starts shown, so un-ticking one row is what hides it.
      await tap(tester, pickerRow('Cat2'));
      await tap(tester, pickerApply());

      expect(
        row(tester, SemanticsIds.filterCategories).value,
        'Cat0, Cat1 +12 more',
      );

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.hiddenCategoryIds, {'c2'});
    });

    /// The picker never lists a denied archived category (a hidden one
    /// reaches it only inside a selection), so an answer that ticks every
    /// listed row is read as "show everything" and empties the denylist
    /// outright. Subtracting the answer from the offered set instead would
    /// strand the archived denial: the row would keep reading a count with
    /// nothing left in the picker to un-tick.
    testWidgets('Select all in the picker empties the denylist, archived '
        'denials included', (tester) async {
      // 15 visible plus one archived category the user has *also* denied.
      seed(15);
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'arch',
          name: 'Archived',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 99,
          isBuiltIn: false,
          isHidden: true,
        ),
      ]);
      final applied = await open(
        tester,
        const CalendarGridFilters(hiddenCategoryIds: {'arch', 'c2'}),
      );

      // Sixteen offered (the archived one rides in on its denial), two hidden.
      expect(
        row(tester, SemanticsIds.filterCategories).value,
        'Cat0, Cat1 +12 more',
      );

      await tap(tester, id(SemanticsIds.filterCategories));
      expect(pickerRow('Archived'), findsNothing);
      await tap(tester, find.text('Select all'));
      await tap(tester, pickerApply());

      expect(row(tester, SemanticsIds.filterCategories).value, 'All');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.hiddenCategoryIds, isEmpty);
    });

    /// The denylist is rebuilt from the catalog **after** the picker returns:
    /// a category created inside it is visible by then, and an answer that
    /// omits it must deny it — the list captured when the sheet was built
    /// would never have listed it.
    testWidgets('a picker answer that omits a freshly visible category '
        'denies it', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterCategories));
      // A category appears while the picker is open (what Create category
      // does through the facade); a toggle back and forth rebuilds the list.
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'c3',
          name: 'Cat3',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 3,
          isBuiltIn: false,
        ),
      ]);
      await tap(tester, pickerRow('Cat0'));
      await tap(tester, pickerRow('Cat0'));
      expect(pickerRow('Cat3'), findsOneWidget);
      await tap(tester, pickerApply());

      expect(
        row(tester, SemanticsIds.filterCategories).value,
        'Cat0, Cat1 +1 more',
      );

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.hiddenCategoryIds, {'c3'});
    });

    /// With every category archived the picker lists nothing, so its Done is
    /// not "every listed row ticked" and the archived denial stays.
    testWidgets('an empty picker keeps an archived denial', (tester) async {
      CalendarCategories.updateCache([
        const CalendarCategory(
          id: 'arch',
          name: 'Archived',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 0,
          isBuiltIn: false,
          isHidden: true,
        ),
      ]);
      final applied = await open(
        tester,
        const CalendarGridFilters(hiddenCategoryIds: {'arch'}),
      );

      expect(row(tester, SemanticsIds.filterCategories).value, 'No categories');

      await tap(tester, id(SemanticsIds.filterCategories));
      expect(find.byType(FormCheckRow), findsNothing);
      await tap(tester, pickerApply());

      expect(row(tester, SemanticsIds.filterCategories).value, 'No categories');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.hiddenCategoryIds, {'arch'});
    });

    testWidgets('un-ticking one row keeps an archived denial denied', (
      tester,
    ) async {
      seed(15);
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'arch',
          name: 'Archived',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 99,
          isBuiltIn: false,
          isHidden: true,
        ),
      ]);
      final applied = await open(
        tester,
        const CalendarGridFilters(hiddenCategoryIds: {'arch'}),
      );

      await tap(tester, id(SemanticsIds.filterCategories));
      await tap(tester, pickerRow('Cat2'));
      await tap(tester, pickerApply());
      await tap(tester, id(SemanticsIds.filterApply));

      // Not every listed row was ticked, so the answer is a real narrowing
      // and the archived denial rides along untouched.
      expect(applied.value?.hiddenCategoryIds, {'arch', 'c2'});
    });

    testWidgets('Select none in the picker hides everything and the row reads '
        'No categories', (tester) async {
      seed(15);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterCategories));
      await tap(tester, find.text('Select none'));
      // Empty is a real answer here — "hide every category" — never a
      // dismissal.
      await tap(tester, pickerApply());

      expect(row(tester, SemanticsIds.filterCategories).value, 'No categories');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.hiddenCategoryIds, hasLength(15));
    });

    testWidgets('Priority Done returns the set and the row reads Highest, '
        'High', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      expect(row(tester, SemanticsIds.filterPriority).value, 'Any');

      await tap(tester, id(SemanticsIds.filterPriority));
      expect(find.byType(FilterCheckListSheet), findsOneWidget);
      await tap(tester, id(SemanticsIds.filterListRow('priority-2')));
      await tap(tester, id(SemanticsIds.filterListRow('priority-1')));
      await tap(tester, id(SemanticsIds.filterListDone));

      expect(find.byType(FilterCheckListSheet), findsNothing);
      expect(row(tester, SemanticsIds.filterPriority).value, 'Highest, High');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.priorities, {1, 2});
    });

    testWidgets('a dismissed Priority sub-sheet changes nothing', (
      tester,
    ) async {
      seed(3);
      final applied = await open(
        tester,
        const CalendarGridFilters(priorities: {1}),
      );

      await tap(tester, id(SemanticsIds.filterPriority));
      await tap(tester, id(SemanticsIds.filterListRow('priority-5')));
      await tap(tester, id(SemanticsIds.filterListClose));

      expect(row(tester, SemanticsIds.filterPriority).value, 'Highest');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.priorities, {1});
    });

    testWidgets('Only show Done writes the seven flags and the row reads the '
        'names then +N more', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');

      await tap(tester, id(SemanticsIds.filterOnlyShow));
      for (final trait in const [
        'tracked',
        'missed',
        'linked-note',
        'money',
        'description',
        'counted',
        'not-ended',
      ]) {
        await tap(tester, id(SemanticsIds.filterListRow(trait)));
      }
      await tap(tester, id(SemanticsIds.filterListDone));

      expect(
        row(tester, SemanticsIds.filterOnlyShow).value,
        'Tracked, Missed +5 more',
      );

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value, everyTrait);
    });

    testWidgets('the menus change the recurrence and the time of day', (
      tester,
    ) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      expect(row(tester, SemanticsIds.filterRepeat).value, 'All');
      await tap(tester, id(SemanticsIds.filterRepeat));
      await tap(tester, id(SemanticsIds.filterRepeatRecurring));
      expect(row(tester, SemanticsIds.filterRepeat).value, 'Recurring');

      expect(row(tester, SemanticsIds.filterTime).value, 'All');
      await tap(tester, id(SemanticsIds.filterTime));
      await tap(tester, id(SemanticsIds.filterTimeAllDay));
      expect(row(tester, SemanticsIds.filterTime).value, 'All day');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.eventType, AgendaEventType.recurring);
      expect(applied.value?.timing, CalendarEventTiming.allDay);
    });

    /// Disabled with its stored value rather than omitted: a row that appears
    /// between two openings moves everything under it.
    testWidgets('Fasting is present and inert while no tradition is '
        'configured', (tester) async {
      seed(3);
      await open(tester, const CalendarGridFilters(showFasting: false));

      final fasting = switchRow(tester, SemanticsIds.filterFasting);
      expect(fasting.onChanged, isNull);
      expect(fasting.value, isFalse);
    });

    testWidgets('Fasting toggles once a tradition is configured', (
      tester,
    ) async {
      FastingCalendar.configure(traditions: const {FastingTradition.orthodox});
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      expect(
        switchRow(tester, SemanticsIds.filterFasting).onChanged,
        isNotNull,
      );
      await tap(tester, id(SemanticsIds.filterFasting));
      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value?.showFasting, isFalse);
    });

    testWidgets('the switches write the layers and the panel flag', (
      tester,
    ) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterHolidays));
      await tap(tester, id(SemanticsIds.filterMoney));
      await tap(tester, id(SemanticsIds.filterPanelAll));
      await tap(tester, id(SemanticsIds.filterApply));

      expect(
        applied.value,
        const CalendarGridFilters(
          showHolidays: false,
          showMoney: false,
          panelShowsAll: true,
        ),
      );
    });

    testWidgets('Reset is inert on an empty draft', (tester) async {
      seed(3);
      await open(tester, CalendarGridFilters.none);

      expect(resetRow(tester).onTap, isNull);
    });

    testWidgets('Reset clears everything but the panel flag and keeps the '
        'sheet open', (tester) async {
      seed(3);
      final applied = await open(
        tester,
        const CalendarGridFilters(
          trackedOnly: true,
          priorities: {1},
          showMoney: false,
          panelShowsAll: true,
        ),
      );

      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Tracked');
      expect(resetRow(tester).onTap, isNotNull);

      await tap(tester, id(SemanticsIds.filterReset));

      expect(find.byType(CalendarFilterSheet), findsOneWidget);
      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');
      expect(row(tester, SemanticsIds.filterPriority).value, 'Any');
      expect(switchRow(tester, SemanticsIds.filterMoney).value, isTrue);
      expect(switchRow(tester, SemanticsIds.filterPanelAll).value, isTrue);
      expect(resetRow(tester).onTap, isNull);

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value, const CalendarGridFilters(panelShowsAll: true));
    });

    testWidgets('the close button pops null', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterHolidays));
      await tap(tester, id(SemanticsIds.filterClose));

      expect(find.byType(CalendarFilterSheet), findsNothing);
      expect(applied.returned, isTrue);
      expect(applied.value, isNull);
    });

    testWidgets('the barrier pops null', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterHolidays));
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.byType(CalendarFilterSheet), findsNothing);
      expect(applied.returned, isTrue);
      expect(applied.value, isNull);
    });

    testWidgets('the system back pops null', (tester) async {
      seed(3);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterHolidays));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(CalendarFilterSheet), findsNothing);
      expect(applied.returned, isTrue);
      expect(applied.value, isNull);
    });

    // The calendar guide's demos: the saved filters are the owner's list, so
    // a sandbox has neither the Saved filter row nor Update and Save as new,
    // and its category picker has no Create row; every other control drafts
    // as ever and Apply returns the draft.
    testWidgets('sandbox: no saved-filter row, no Update, no Save as new, and '
        'Apply returns the draft', (tester) async {
      seed(4);
      await service.create(name: 'Training', filters: tracked);
      final applied = await open(tester, tracked, sandbox: true);

      expect(id(SemanticsIds.filterSavedFilter), findsNothing);
      expect(id(SemanticsIds.filterSave), findsNothing);
      expect(id(SemanticsIds.filterUpdateSaved), findsNothing);

      await tap(tester, id(SemanticsIds.filterCategories));
      expect(id(SemanticsIds.categoryPickCreate), findsNothing);
      await tap(tester, pickerRow('Cat2'));
      await tap(tester, pickerApply());
      await tap(tester, id(SemanticsIds.filterPriority));
      await tap(tester, id(SemanticsIds.filterListRow('priority-1')));
      await tap(tester, id(SemanticsIds.filterListDone));
      await tap(tester, id(SemanticsIds.filterOnlyShow));
      await tap(tester, id(SemanticsIds.filterListRow('counted')));
      await tap(tester, id(SemanticsIds.filterListDone));
      await tap(tester, id(SemanticsIds.filterRepeat));
      await tap(tester, id(SemanticsIds.filterRepeatRecurring));
      await tap(tester, id(SemanticsIds.filterTime));
      await tap(tester, id(SemanticsIds.filterTimeAllDay));
      await tap(tester, id(SemanticsIds.filterHolidays));
      await tap(tester, id(SemanticsIds.filterMoney));
      await tap(tester, id(SemanticsIds.filterPanelAll));
      await tap(tester, id(SemanticsIds.filterReset));
      await tap(tester, id(SemanticsIds.filterCategories));
      await tap(tester, pickerRow('Cat1'));
      await tap(tester, pickerApply());
      await tap(tester, id(SemanticsIds.filterApply));

      expect(
        applied.value,
        const CalendarGridFilters(
          hiddenCategoryIds: {'c1'},
          panelShowsAll: true,
        ),
      );
      expect(service.presets.map((p) => p.name), ['Training']);
    });

    testWidgets('the saved-filter row reads the matching preset and Save as '
        'new is inert once saved', (tester) async {
      seed(3);
      await service.create(name: 'Training', filters: tracked);
      await open(tester, tracked);

      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
      expect(saveRow(tester).label, 'Save as new filter');
      expect(saveRow(tester).onTap, isNull);
      // The labelled row replaced the row's trailing bookmark.
      expect(find.byType(FormTrailingButton), findsNothing);

      // Off the preset: re-resolved on every edit, and Save as new re-arms.
      await tap(tester, id(SemanticsIds.filterHolidays));
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
      expect(saveRow(tester).onTap, isNotNull);

      // Back onto it: saved again.
      await tap(tester, id(SemanticsIds.filterHolidays));
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
      expect(saveRow(tester).onTap, isNull);
    });

    testWidgets('Save as new is inert on an empty draft', (tester) async {
      seed(3);
      await open(tester, CalendarGridFilters.none);

      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
      expect(saveRow(tester).onTap, isNull);
    });

    testWidgets('Save as new saves the draft under a name and the row reads '
        'it back', (tester) async {
      seed(3);
      await open(tester, const CalendarGridFilters(missedOnly: true));

      await tap(tester, id(SemanticsIds.filterSave));
      await tester.enterText(find.byType(TextField), 'Skipped');
      await tap(tester, find.text('Save'));

      expect(service.presets.single.name, 'Skipped');
      expect(find.byType(CalendarFilterSheet), findsOneWidget);
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Skipped');
      expect(saveRow(tester).onTap, isNull);
      // Said above the sheet, where a finger can reach it — a bar on the
      // page's `Scaffold` would be drawn under this route.
      expect(find.text('Saved as "Skipped"').hitTestable(), findsOneWidget);
    });

    testWidgets('Save as new stores the lens, not the day panel preference', (
      tester,
    ) async {
      seed(3);
      await open(
        tester,
        const CalendarGridFilters(missedOnly: true, panelShowsAll: true),
      );

      await tap(tester, id(SemanticsIds.filterSave));
      await tester.enterText(find.byType(TextField), 'Skipped');
      await tap(tester, find.text('Save'));

      // `calendar_filter_presets` is a synced table, and a device on an older
      // build pops `preset.filters` whole: the day panel's preference must
      // not be in the stored row at all, not merely normalised on the way
      // out of this build.
      expect(
        service.presets.single.filters,
        const CalendarGridFilters(missedOnly: true),
      );
      // And the row still reads as the one in use.
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Skipped');
      expect(saveRow(tester).onTap, isNull);
    });

    testWidgets('the saved-filter row opens the presets and a pick replaces '
        'the draft', (tester) async {
      seed(3);
      await service.create(name: 'Training', filters: tracked);
      final applied = await open(tester, CalendarGridFilters.none);

      await tap(tester, id(SemanticsIds.filterSavedFilter));
      expect(find.byType(FilterPresetSheet), findsOneWidget);
      // In the list, not the chip of the same name under it.
      await tap(
        tester,
        find.descendant(
          of: find.byType(FilterPresetSheet),
          matching: find.text('Training'),
        ),
      );

      expect(find.byType(FilterPresetSheet), findsNothing);
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Tracked');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value, tracked);
    });

    testWidgets('No filter in the presets resets the draft and keeps the '
        'panel flag', (tester) async {
      seed(3);
      // The panel flag is part of a preset's identity, so the saved filter
      // carries it too or the row would read None.
      const trackedWithPanel = CalendarGridFilters(
        trackedOnly: true,
        panelShowsAll: true,
      );
      await service.create(name: 'Training', filters: trackedWithPanel);
      final applied = await open(tester, trackedWithPanel);

      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');

      await tap(tester, id(SemanticsIds.filterSavedFilter));
      await tap(tester, id(SemanticsIds.filterPresetNone));

      expect(find.byType(FilterPresetSheet), findsNothing);
      expect(find.byType(CalendarFilterSheet), findsOneWidget);
      expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');
      expect(switchRow(tester, SemanticsIds.filterPanelAll).value, isTrue);
      expect(resetRow(tester).onTap, isNull);

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value, const CalendarGridFilters(panelShowsAll: true));
    });

    testWidgets('a dismissed presets sheet leaves the draft alone', (
      tester,
    ) async {
      seed(3);
      await service.create(name: 'Training', filters: tracked);
      final applied = await open(tester, missedOnly);

      await tap(tester, id(SemanticsIds.filterSavedFilter));
      await tap(tester, id(SemanticsIds.filterPresetClose));

      expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Missed');

      await tap(tester, id(SemanticsIds.filterApply));

      expect(applied.value, missedOnly);
    });

    /// The picker opened while the sheet is still sliding in: the sheet
    /// reaches its place under the picker's barrier, which blocks its
    /// semantics, and a node that only moved kept its old transform — the
    /// ✕ reported below where it was painted, so a tap by id (and TalkBack)
    /// missed it. Two of six device runs of the share suite, 2026-11-13.
    testWidgets('the ✕ is reported where it is painted after a picker that '
        'opened while the sheet was still sliding in', (tester) async {
      seed(3);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1400);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => CalendarFilterSheet.show(
                  context,
                  filters: CalendarGridFilters.none,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      // Most of the way up, the Categories row already under a finger.
      await tester.pump(const Duration(milliseconds: 150));
      final close = id(SemanticsIds.filterClose);
      final sliding = tester.getRect(close);
      await tester.tapAt(tester.getCenter(id(SemanticsIds.filterCategories)));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsOneWidget);

      await tester.tap(id(SemanticsIds.categoryPickClose));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(find.byType(CategoryPickerSheet), findsNothing);
      final painted = tester.getRect(close);
      expect(
        painted.top,
        lessThan(sliding.top),
        reason: 'the sheet was still on its way up when the picker opened',
      );
      expect(
        semanticsGlobalRect(tester.getSemantics(close), tester.view),
        painted,
      );
    });

    group('a partner\'s categories (share surfaces §6.10)', () {
      final today = DateTime.utc(2027, 1, 1);

      bool shows(CalendarGridFilters? filters, CalendarEvent event) =>
          filters!.allows(event, todayUtc: today);

      testWidgets('the picker lists their shown ones under "From Maria"; '
          'denying one stores its id and hides exactly its events', (
        tester,
      ) async {
        seedWithPartner(3, partnerHidden: {'p-choir'});
        final applied = await open(
          tester,
          CalendarGridFilters.none,
          partnerLook: maria,
        );

        expect(row(tester, SemanticsIds.filterCategories).value, 'All');

        await tap(tester, id(SemanticsIds.filterCategories));
        expect(find.text('FROM MARIA'), findsOneWidget);
        expect(pickerRow('Night shift'), findsOneWidget);
        // Hidden on the Sharing page: no events here to filter.
        expect(pickerRow('Choir'), findsNothing);
        await tap(tester, pickerRow('Pilates'));
        await tap(tester, pickerApply());

        // Counted over mine and theirs: four of five shown.
        expect(
          row(tester, SemanticsIds.filterCategories).value,
          'Cat0, Cat1 +2 more',
        );

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, {'p-pilates'});
        expect(shows(applied.value, partnerEvent('p-pilates')), isFalse);
        expect(shows(applied.value, partnerEvent('p-night')), isTrue);
        expect(shows(applied.value, myEvent('c0')), isTrue);
      });

      testWidgets('ticking every listed row of both groups empties the '
          'denylist, a partner\'s denial included', (tester) async {
        seedWithPartner(3);
        final applied = await open(
          tester,
          const CalendarGridFilters(hiddenCategoryIds: {'p-night', 'c1'}),
          partnerLook: maria,
        );

        // Shown: Cat0, Cat2, Choir, Pilates.
        expect(
          row(tester, SemanticsIds.filterCategories).value,
          'Cat0, Cat2 +2 more',
        );

        await tap(tester, id(SemanticsIds.filterCategories));
        await tap(tester, find.text('Select all'));
        await tap(tester, pickerApply());

        expect(row(tester, SemanticsIds.filterCategories).value, 'All');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, isEmpty);
        expect(shows(applied.value, partnerEvent('p-night')), isTrue);
      });

      testWidgets('ticking only mine is a narrowing: theirs are denied', (
        tester,
      ) async {
        seedWithPartner(3);
        final applied = await open(
          tester,
          CalendarGridFilters.none,
          partnerLook: maria,
        );

        await tap(tester, id(SemanticsIds.filterCategories));
        await tap(tester, find.text('Select none'));
        for (final label in ['Cat0', 'Cat1', 'Cat2']) {
          await tap(tester, pickerRow(label));
        }
        await tap(tester, pickerApply());

        expect(
          row(tester, SemanticsIds.filterCategories).value,
          'Cat0, Cat1 +1 more',
        );

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, {
          'p-choir',
          'p-night',
          'p-pilates',
        });
      });

      /// A shared built-in has no row of its own: the partner's events in it
      /// follow this person's category of that id (§6.10, R8).
      testWidgets('a partner\'s event in a shared built-in follows my '
          'category of that id', (tester) async {
        seedWithPartner(1, builtIn: true);
        final gym = CalendarCategories.labelOf(
          CalendarCategories.resolve('gym'),
          lookupAppLocalizations(const Locale('en')),
        );
        final applied = await open(
          tester,
          CalendarGridFilters.none,
          partnerLook: maria,
        );

        await tap(tester, id(SemanticsIds.filterCategories));
        expect(
          find.descendant(
            of: find.byType(FormRowGroup).last,
            matching: find.text(gym),
          ),
          findsNothing,
          reason: 'never listed in the partner\'s group',
        );
        await tap(tester, pickerRow(gym));
        await tap(tester, pickerApply());
        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, {'gym'});
        expect(shows(applied.value, partnerEvent('gym')), isFalse);
        expect(shows(applied.value, myEvent('gym')), isFalse);
        expect(shows(applied.value, partnerEvent('p-night')), isTrue);
      });

      /// A denylist can hold a partner's id that has since left the list —
      /// unshared, or hidden on the Sharing page — or the id of a category of
      /// mine that was deleted. Neither is listed or counted, and the next
      /// picker answer rebuilds the denylist without them.
      testWidgets('a stale id, theirs or mine, is never counted or named and '
          'drops out when the picker answers', (tester) async {
        seedWithPartner(2, partnerHidden: {'p-choir'});
        final applied = await open(
          tester,
          const CalendarGridFilters(
            hiddenCategoryIds: {'p-choir', 'p-gone', 'deleted', 'c1'},
          ),
          partnerLook: maria,
        );

        // Shown: Cat0, Night shift, Pilates — never Choir.
        final value = row(tester, SemanticsIds.filterCategories).value;
        expect(value, 'Cat0, Night shift +1 more');

        await tap(tester, id(SemanticsIds.filterCategories));
        expect(pickerRow('Choir'), findsNothing);
        await tap(tester, pickerApply());
        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, {'c1'});
      });

      testWidgets('ticking everything listed reads All over a stale id', (
        tester,
      ) async {
        seedWithPartner(2, partnerHidden: {'p-choir'});
        final applied = await open(
          tester,
          const CalendarGridFilters(
            hiddenCategoryIds: {'p-choir', 'deleted', 'c1'},
          ),
          partnerLook: maria,
        );

        await tap(tester, id(SemanticsIds.filterCategories));
        await tap(tester, pickerRow('Cat1'));
        await tap(tester, pickerApply());

        expect(row(tester, SemanticsIds.filterCategories).value, 'All');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value?.hiddenCategoryIds, isEmpty);
      });

      /// The chip above the grid and a saved filter's subtitle
      /// (`CalendarFilterSummary`) name the set the sheet's row names, over
      /// mine and theirs: the subtitle reads it back word for word, the chip
      /// names up to two and counts past them.
      for (final (name, hidden, value, chip) in const [
        (
          'one of theirs denied',
          {'p-pilates'},
          'Cat0, Cat1 +2 more',
          'Categories (4)',
        ),
        (
          'all of mine denied, theirs shown',
          {'c0', 'c1', 'c2'},
          'Night shift, Pilates',
          'Night shift, Pilates',
        ),
        (
          'stale ids, theirs and mine',
          {'p-choir', 'p-gone', 'deleted', 'c1'},
          'Cat0, Cat2 +2 more',
          'Categories (4)',
        ),
        (
          'everything listed denied',
          {'c0', 'c1', 'c2', 'p-night', 'p-pilates'},
          'No categories',
          'No categories',
        ),
      ]) {
        testWidgets('$name: the chip and a preset\'s subtitle say what the '
            'row says', (tester) async {
          seedWithPartner(3, partnerHidden: {'p-choir'});
          final filters = CalendarGridFilters(hiddenCategoryIds: hidden);
          await open(tester, filters, partnerLook: maria);
          final l10n = lookupAppLocalizations(const Locale('en'));

          expect(row(tester, SemanticsIds.filterCategories).value, value);
          expect(CalendarFilterSummary.describe(filters, l10n), value);
          expect(
            CalendarFilterSummary.facetsOf(filters, l10n).single.label,
            chip,
          );
        });
      }

      testWidgets('a sandbox lists no partner group', (tester) async {
        seedWithPartner(2);
        await open(
          tester,
          CalendarGridFilters.none,
          sandbox: true,
          partnerLook: maria,
        );

        await tap(tester, id(SemanticsIds.filterCategories));
        expect(find.text('FROM MARIA'), findsNothing);
        expect(pickerRow('Pilates'), findsNothing);
      });
    });

    // The owner tapped Categories meaning Saved filters (2026-12-12): the
    // saved filters get a section label and, above the unchanged row, chips
    // that fill the draft in one tap while Apply still confirms.
    group('saved-filter chips', () {
      Finder chipId(int i) => id(SemanticsIds.filterSavedChip(i));

      String longName(int i) =>
          'Preset ${i + 1}: every training session that I missed in the '
          'last long season';

      FormChip chip(WidgetTester tester, int i) => tester.widget<FormChip>(
        find.ancestor(of: chipId(i), matching: find.byType(FormChip)),
      );

      Finder noneId() => id(SemanticsIds.filterSavedChipNone);

      FormChip noneChip(WidgetTester tester) => tester.widget<FormChip>(
        find.ancestor(of: noneId(), matching: find.byType(FormChip)),
      );

      /// How many preset chips the row shows, "No filter" not counted.
      int shownPresets() {
        var shown = 0;
        while (chipId(shown).evaluate().isNotEmpty) {
          shown++;
        }
        return shown;
      }

      /// [count] presets whose names are wider than half the row, so each
      /// chip is clamped to half a run: "No filter" and one share a run, and
      /// two presets fill one.
      Future<List<CalendarGridFilters>> seedLong(int count) async {
        final filters = [
          for (var i = 1; i <= count; i++)
            CalendarGridFilters(
              priorities: {(i - 1) % 5 + 1},
              missedOnly: i > 5,
            ),
        ];
        for (var i = 0; i < count; i++) {
          await service.create(name: longName(i), filters: filters[i]);
        }
        return filters;
      }

      /// [count] presets P1, P2… in saved order, each by one priority (the
      /// sixth by Highest and Missed, so it differs from the first).
      Future<List<CalendarGridFilters>> seedPresets(int count) async {
        final filters = [
          for (var i = 1; i <= count; i++)
            CalendarGridFilters(
              priorities: {(i - 1) % 5 + 1},
              missedOnly: i > 5,
            ),
        ];
        for (var i = 0; i < count; i++) {
          await service.create(name: 'P${i + 1}', filters: filters[i]);
        }
        return filters;
      }

      testWidgets('no presets: the label and the row, no chip row', (
        tester,
      ) async {
        seed(3);
        await open(tester, CalendarGridFilters.none);

        expect(find.text('SAVED FILTERS'), findsOneWidget);
        expect(id(SemanticsIds.filterSavedFilter), findsOneWidget);
        expect(chipId(0), findsNothing);
        // A lone "No filter" chip would be the Reset row twice.
        expect(noneId(), findsNothing);
        expect(find.byType(FormChipRow), findsNothing);
        // The label heads the body, above the Events section.
        expect(
          tester.getRect(find.text('SAVED FILTERS')).bottom,
          lessThan(tester.getRect(id(SemanticsIds.filterSavedFilter)).top),
        );
      });

      testWidgets('six short presets: "No filter" first, then all six, in '
          'saved order, above the row', (tester) async {
        seed(3);
        await seedPresets(6);
        await open(tester, CalendarGridFilters.none);

        // They fit the two runs, so every one shows, numbered from 0 past
        // "No filter".
        expect(shownPresets(), 6);
        for (var i = 0; i < 6; i++) {
          expect(chip(tester, i).label, 'P${i + 1}');
          expect(chip(tester, i).selected, isFalse);
          expect(chip(tester, i).singleLine, isTrue);
        }
        expect(noneChip(tester).label, 'No filter');
        expect(noneChip(tester).singleLine, isTrue);
        expect(
          tester.getRect(noneId()).left,
          lessThan(tester.getRect(chipId(0)).left),
        );
        expect(tester.getRect(noneId()).top, tester.getRect(chipId(0)).top);
        expect(
          tester.getRect(chipId(5)).bottom,
          lessThanOrEqualTo(
            tester.getRect(id(SemanticsIds.filterSavedFilter)).top,
          ),
        );
        // The row is today's: None, Save as new inert on an empty draft.
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(saveRow(tester).onTap, isNull);
      });

      testWidgets('"No filter" is selected exactly while nothing narrows', (
        tester,
      ) async {
        seed(3);
        await seedPresets(2);
        await open(tester, const CalendarGridFilters(panelShowsAll: true));

        // The panel switch filters nothing; on the Calendar a layer that is
        // off does, as the list's own "No filter" row reads it.
        expect(noneChip(tester).selected, isTrue);

        await tap(tester, id(SemanticsIds.filterOnlyShow));
        await tap(tester, id(SemanticsIds.filterListRow('missed')));
        await tap(tester, id(SemanticsIds.filterListDone));

        expect(noneChip(tester).selected, isFalse);
      });

      testWidgets('"No filter" clears the draft and leaves no base, as the '
          'list\'s pick does', (tester) async {
        seed(3);
        final filters = await seedPresets(3);
        final applied = await open(
          tester,
          filters[1].copyWith(panelShowsAll: true),
        );
        expect(noneChip(tester).selected, isFalse);
        expect(updateRow(tester).label, 'Update "P2"');

        await tap(tester, noneId());

        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(noneChip(tester).selected, isTrue);
        expect(chip(tester, 1).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
        expect(resetRow(tester).onTap, isNull);

        // A tap while selected is harmless.
        await tap(tester, noneId());
        expect(noneChip(tester).selected, isTrue);

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, const CalendarGridFilters(panelShowsAll: true));
      });

      testWidgets('rows 0: no chip row, the Saved filter row still there', (
        tester,
      ) async {
        seed(3);
        await seedPresets(3);
        await open(tester, CalendarGridFilters.none, chipRows: 0);

        expect(find.byType(FormChipRow), findsNothing);
        expect(noneId(), findsNothing);
        expect(chipId(0), findsNothing);
        expect(find.text('SAVED FILTERS'), findsOneWidget);
        expect(id(SemanticsIds.filterSavedFilter), findsOneWidget);
      });

      testWidgets('rows 1 with long names: "No filter" and one preset, and a '
          'later match takes that slot', (tester) async {
        seed(3);
        final filters = await seedLong(5);
        await open(tester, CalendarGridFilters.none, chipRows: 1);

        expect(shownPresets(), 1);
        expect(chip(tester, 0).label, longName(0));
        expect(tester.getRect(noneId()).top, tester.getRect(chipId(0)).top);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(
          tester,
          find.descendant(
            of: find.byType(FilterPresetSheet),
            matching: find.text(longName(4)),
          ),
        );

        expect(filters, hasLength(5));
        expect(shownPresets(), 1);
        expect(chip(tester, 0).label, longName(4));
        expect(chip(tester, 0).selected, isTrue);
        expect(noneChip(tester).selected, isFalse);
      });

      testWidgets('rows 4 show more presets than rows 2 for the same list', (
        tester,
      ) async {
        seed(3);
        await seedLong(10);
        await open(tester, CalendarGridFilters.none);
        final atTwo = shownPresets();
        final twoTops = {
          tester.getRect(noneId()).top,
          for (var i = 0; i < atTwo; i++) tester.getRect(chipId(i)).top,
        };
        await tap(tester, id(SemanticsIds.filterClose));

        await open(tester, CalendarGridFilters.none, chipRows: 4);
        final atFour = shownPresets();
        final fourTops = {
          tester.getRect(noneId()).top,
          for (var i = 0; i < atFour; i++) tester.getRect(chipId(i)).top,
        };

        expect(atFour, greaterThan(atTwo));
        expect(twoTops, hasLength(2));
        expect(fourTops, hasLength(4));
        expect(tester.takeException(), isNull);
      });

      testWidgets('a draft matching the second preset selects its chip', (
        tester,
      ) async {
        seed(3);
        final filters = await seedPresets(6);
        await open(tester, filters[1]);

        expect(
          [for (var i = 0; i < 4; i++) chip(tester, i).selected],
          [false, true, false, false],
        );
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'P2');
        // What the calendar flow reads to tell the row from the chip: the
        // Update row's words, which no chip carries.
        expect(find.text('Update "P2"'), findsOneWidget);
      });

      testWidgets('a draft matching the sixth preset takes the last slot, '
          'selected', (tester) async {
        seed(3);
        // Long names, so not all six fit the two runs: "No filter" and the
        // first beside it, two to the second run.
        final filters = await seedLong(6);
        await open(tester, filters[5]);

        expect(shownPresets(), 3);
        expect(
          [for (var i = 0; i < 3; i++) chip(tester, i).label],
          [longName(0), longName(1), longName(5)],
        );
        expect(chip(tester, 2).selected, isTrue);
        expect(noneChip(tester).selected, isFalse);
      });

      testWidgets('a chip fills the draft over the panel preference and '
          'Apply pops it', (tester) async {
        seed(3);
        final filters = await seedPresets(6);
        final applied = await open(
          tester,
          const CalendarGridFilters(missedOnly: true, panelShowsAll: true),
        );

        await tap(tester, chipId(1));

        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(applied.returned, isFalse);
        expect(chip(tester, 1).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'P2');
        expect(row(tester, SemanticsIds.filterPriority).value, 'High');
        expect(switchRow(tester, SemanticsIds.filterPanelAll).value, isTrue);

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, filters[1].copyWith(panelShowsAll: true));
      });

      testWidgets('tapping the selected chip changes nothing', (tester) async {
        seed(3);
        final filters = await seedPresets(3);
        final applied = await open(tester, filters[2]);

        await tap(tester, chipId(2));

        expect(chip(tester, 2).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'P3');
        expect(find.byType(CalendarFilterSheet), findsOneWidget);

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, filters[2]);
      });

      testWidgets('a preset saved from Save as new appears as a chip at '
          'once, selected', (tester) async {
        seed(3);
        await seedPresets(4);
        await open(tester, const CalendarGridFilters(moneyOnly: true));

        await tap(tester, id(SemanticsIds.filterSave));
        await tester.enterText(find.byType(TextField), 'Money');
        await tap(tester, find.text('Save'));

        // Five short ones fit the two runs, so it lands at the end.
        expect(shownPresets(), 5);
        expect(chip(tester, 4).label, 'Money');
        expect(chip(tester, 4).selected, isTrue);
      });

      testWidgets('a long name stays on one line, its chip at most half the '
          'row', (tester) async {
        seed(3);
        const long = 'Every training session that I missed in the last season';
        await service.create(name: long, filters: missedOnly);
        await service.create(name: 'Short', filters: tracked);
        await open(tester, CalendarGridFilters.none);

        // The row's own `Wrap`, which spans the run; the chips' sits in it.
        final run = tester.getSize(
          find
              .descendant(
                of: find.byType(FormChipRow),
                matching: find.byType(Wrap),
              )
              .first,
        );
        final half =
            (run.width - FormMetrics.chipSpacing) /
            FormMetrics.savedFilterChipsPerRunMin;
        expect(
          tester
              .getSize(
                find.ancestor(of: chipId(0), matching: find.byType(FormChip)),
              )
              .width,
          lessThanOrEqualTo(half + 0.01),
        );
        final text = find.text(long);
        expect(tester.widget<Text>(text).maxLines, 1);
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isTrue,
        );
        // "No filter" and both chips share the one run.
        expect(tester.getRect(chipId(0)).top, tester.getRect(chipId(1)).top);
        expect(tester.getRect(noneId()).top, tester.getRect(chipId(0)).top);
      });

      testWidgets('a rename in the saved filters, then a dismissal, renames '
          'the chip', (tester) async {
        seed(3);
        await seedPresets(2);
        await open(tester, CalendarGridFilters.none);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(
          tester,
          id(SemanticsIds.filterPresetOptions(service.presets.first.id)),
        );
        await tap(tester, id(SemanticsIds.filterPresetRename));
        await tester.enterText(find.byType(TextField).last, 'Gym days');
        await tap(tester, find.text('Save'));
        await tap(tester, id(SemanticsIds.filterPresetClose));

        expect(find.byType(FilterPresetSheet), findsNothing);
        expect(chip(tester, 0).label, 'Gym days');
        expect(chip(tester, 1).label, 'P2');
      });

      testWidgets('two presets over the same filter are both selected, and '
          'tapping either changes nothing', (tester) async {
        seed(3);
        await service.create(name: 'Gym', filters: tracked);
        await service.create(name: 'Training', filters: tracked);
        final applied = await open(tester, tracked);

        expect(chip(tester, 0).selected, isTrue);
        expect(chip(tester, 1).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Gym');

        await tap(tester, chipId(1));

        expect(chip(tester, 0).selected, isTrue);
        expect(chip(tester, 1).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Gym');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, tracked);
      });

      testWidgets('the row and the chips read one source: a preset that '
          'lands under the open sheet shows in both', (tester) async {
        seed(3);
        await open(tester, tracked);

        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(chipId(0), findsNothing);

        // As a sync would: into the service, not through the sheet's edit.
        await service.create(name: 'Training', filters: tracked);
        // A rebuild that is no edit of the draft.
        tester.view.physicalSize = const Size(800, 1399);
        await tester.pumpAndSettle();

        expect(chip(tester, 0).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
        expect(saveRow(tester).onTap, isNull);
      });

      testWidgets('a later match taking the last slot never adds a run: the '
          'rows below hold still at text scale 1.3', (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 780);
        seed(3);
        const long = 'Missed workouts and appointments';
        // More short names than two runs hold, so the last slot is a short
        // one's until the long one matches.
        const names = [
          'Ab',
          'Bc',
          'Cd',
          'De',
          'Ef',
          'Fg',
          'Gh',
          'Hi',
          'Ij',
          'Jk',
          long,
        ];
        for (var i = 0; i < names.length; i++) {
          await service.create(
            name: names[i],
            filters: CalendarGridFilters(hiddenCategoryIds: {names[i]}),
          );
        }
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CalendarFilterSheet.show(
                    context,
                    filters: CalendarGridFilters.none,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tap(tester, find.text('open'));

        final shown = shownPresets();
        expect(shown, inInclusiveRange(1, names.length - 2));
        Set<double> tops() => {
          tester.getRect(noneId()).top,
          for (var i = 0; i < shown; i++) tester.getRect(chipId(i)).top,
        };
        expect(chip(tester, shown - 1).label, names[shown - 1]);
        expect(chip(tester, shown - 1).selected, isFalse);
        expect(tops(), hasLength(2));
        // The row under the chips, not Categories: the row's own value is
        // the preset's name, and a long one wraps there by the row's rule.
        final saved = tester.getRect(id(SemanticsIds.filterSavedFilter)).top;

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        final inList = find.descendant(
          of: find.byType(FilterPresetSheet),
          matching: find.text(long),
        );
        // The list builds its rows lazily; the last one is past the fold.
        await tester.scrollUntilVisible(
          inList,
          100,
          scrollable: find
              .descendant(
                of: find.byType(FilterPresetSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tap(tester, inList);

        expect(shownPresets(), shown);
        expect(chip(tester, shown - 1).label, long);
        expect(chip(tester, shown - 1).selected, isTrue);
        expect(tops(), hasLength(2));
        expect(tester.getRect(id(SemanticsIds.filterSavedFilter)).top, saved);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a preset load that fails opens the sheet without chips', (
        tester,
      ) async {
        addTearDown(
          () => CalendarFilterSheet.presetService =
              FilterPresetService.getInstance,
        );
        CalendarFilterSheet.presetService = () async =>
            throw StateError('the table would not open');
        seed(3);
        await seedPresets(2);
        final applied = await open(tester, tracked);

        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(find.text('SAVED FILTERS'), findsOneWidget);
        expect(chipId(0), findsNothing);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, tracked);
      });

      testWidgets('a preset load past the wait opens the sheet at once, and '
          'the chips come when it lands', (tester) async {
        addTearDown(
          () => CalendarFilterSheet.presetService =
              FilterPresetService.getInstance,
        );
        final pending = Completer<FilterPresetService>();
        CalendarFilterSheet.presetService = () => pending.future;
        seed(3);
        final filters = await seedPresets(3);
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(800, 1400);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      CalendarFilterSheet.show(context, filters: filters[1]),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();

        // Held for the wait, never longer.
        expect(find.byType(CalendarFilterSheet), findsNothing);
        await tester.pump(AppConstants.filterPresetOpenWait);
        await tester.pumpAndSettle();

        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(chipId(0), findsNothing);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');

        pending.complete(service);
        await tester.pumpAndSettle();

        expect(chip(tester, 1).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'P2');
      });

      testWidgets('a sandbox has no label, no chips and no row', (
        tester,
      ) async {
        seed(3);
        await seedPresets(3);
        await open(tester, CalendarGridFilters.none, sandbox: true);

        expect(find.text('SAVED FILTERS'), findsNothing);
        expect(chipId(0), findsNothing);
        expect(noneId(), findsNothing);
        expect(find.byType(FormChipRow), findsNothing);
        expect(id(SemanticsIds.filterSavedFilter), findsNothing);
      });

      testWidgets('at text scale 2.0 in German on a 360 × 780 phone the chips '
          'take two runs and nothing overflows', (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 780);
        seed(3);
        for (final name in const [
          'Krafttraining',
          'Arzttermine und Behandlungen',
          'Wichtig',
          'Geburtstage der Familie',
          'Fünfter',
        ]) {
          await service.create(
            name: name,
            filters: CalendarGridFilters(
              priorities: {name.length % 5 + 1},
              hiddenCategoryIds: {name},
            ),
          );
        }
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('de'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CalendarFilterSheet.show(
                    context,
                    filters: CalendarGridFilters.none,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final shown = shownPresets();
        expect(shown, greaterThanOrEqualTo(1));
        expect(find.byType(FormChip), findsNWidgets(shown + 1));
        final tops = {
          tester.getRect(noneId()).top,
          for (var i = 0; i < shown; i++) tester.getRect(chipId(i)).top,
        };
        expect(tops, hasLength(2));
        expect(id(SemanticsIds.filterCategories), findsOneWidget);
      });
    });

    // Update writes the draft into the base — the saved filter the sheet
    // opened on, or the one picked or saved in it — and Save as new names
    // the draft; both always in place, dimmed when they would do nothing.
    group('Update and Save as new', () {
      const priorityOne = CalendarGridFilters(priorities: {1});

      // Update's bar has an action, which stands on the wall clock past the
      // test's tree.
      tearDown(CustomSnackbar.forgetActionBar);

      Future<void> uncheckCategory(WidgetTester tester, String name) async {
        await tap(tester, id(SemanticsIds.filterCategories));
        await tap(tester, pickerRow(name));
        await tap(tester, pickerApply());
      }

      Future<void> deleteInList(WidgetTester tester, String presetId) async {
        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetOptions(presetId)));
        await tap(tester, id(SemanticsIds.filterPresetDelete));
        await tap(tester, find.text('Delete'));
        await tap(tester, id(SemanticsIds.filterPresetClose));
      }

      /// Opens the sheet with the preset load held past the open wait; the
      /// returned completer lands it.
      Future<Completer<FilterPresetService>> openLate(
        WidgetTester tester,
        CalendarGridFilters filters,
      ) async {
        addTearDown(
          () => CalendarFilterSheet.presetService =
              FilterPresetService.getInstance,
        );
        final pending = Completer<FilterPresetService>();
        CalendarFilterSheet.presetService = () => pending.future;
        await open(tester, filters);
        await tester.pump(AppConstants.filterPresetOpenWait);
        await tester.pumpAndSettle();
        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        return pending;
      }

      Future<void> land(
        WidgetTester tester,
        Completer<FilterPresetService> pending,
      ) async {
        pending.complete(service);
        await tester.pumpAndSettle();
      }

      /// Toggles [item] on the check-list sheet behind [rowId].
      Future<void> toggleInList(
        WidgetTester tester,
        String rowId,
        String item,
      ) async {
        await tap(tester, id(rowId));
        await tap(tester, id(SemanticsIds.filterListRow(item)));
        await tap(tester, id(SemanticsIds.filterListDone));
      }

      /// Changes the draft, updates the base and leaves the bar up.
      Future<void> updateAfterAChange(WidgetTester tester) async {
        await uncheckCategory(tester, 'Cat0');
        await tap(tester, id(SemanticsIds.filterUpdateSaved));
        expect(id(SemanticsIds.snackbarUndo), findsOneWidget);
      }

      const changedTracked = CalendarGridFilters(
        trackedOnly: true,
        hiddenCategoryIds: {'c0'},
      );

      testWidgets('opened on a saved filter, both rows are disabled and '
          'Update names it', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);

        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNull);
        // Under the Saved filter row, Update first.
        final saved = tester.getRect(id(SemanticsIds.filterSavedFilter));
        final update = tester.getRect(id(SemanticsIds.filterUpdateSaved));
        final save = tester.getRect(id(SemanticsIds.filterSave));
        expect(update.top, greaterThanOrEqualTo(saved.bottom - 1));
        expect(save.top, greaterThanOrEqualTo(update.bottom - 1));
      });

      testWidgets('a change arms Update; a tap stores the lens, keeps the '
          'sheet, and Undo puts the old filter back', (tester) async {
        seed(3);
        final created = await service.create(
          name: 'Training',
          filters: tracked,
        );
        final applied = await open(
          tester,
          tracked.copyWith(panelShowsAll: true),
        );

        await uncheckCategory(tester, 'Cat1');

        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNotNull);

        await tap(tester, id(SemanticsIds.filterUpdateSaved));

        const changed = CalendarGridFilters(
          trackedOnly: true,
          hiddenCategoryIds: {'c1'},
        );
        // The lens, never the day panel's preference.
        expect(service.presets.single.id, created!.id);
        expect(service.presets.single.filters, changed);
        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(applied.returned, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
        expect(
          tester
              .widget<FormChip>(
                find.ancestor(
                  of: id(SemanticsIds.filterSavedChip(0)),
                  matching: find.byType(FormChip),
                ),
              )
              .selected,
          isTrue,
        );
        expect(updateRow(tester).onTap, isNull);
        expect(find.text('Updated "Training"').hitTestable(), findsOneWidget);

        await tap(tester, id(SemanticsIds.snackbarUndo));

        expect(service.presets.single.filters, tracked);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(updateRow(tester).onTap, isNotNull);

        // Update wrote the saved filter only; Apply still pops the draft.
        await tap(tester, id(SemanticsIds.filterApply));
        expect(applied.value, changed.copyWith(panelShowsAll: true));
      });

      testWidgets('opened on no saved filter, Update has no base and Save as '
          'new is armed', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, missedOnly);

        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNotNull);
      });

      testWidgets('a chip picks the base: a change after it updates the '
          'chip\'s filter', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await service.create(name: 'Top', filters: priorityOne);
        await open(tester, tracked);

        await tap(tester, id(SemanticsIds.filterSavedChip(1)));
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update "Top"');

        await tap(tester, id(SemanticsIds.filterUpdateSaved));

        expect(service.presets.map((p) => p.filters), [
          tracked,
          const CalendarGridFilters(priorities: {1}, hiddenCategoryIds: {'c0'}),
        ]);
      });

      testWidgets('Reset leaves no base', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);

        await tap(tester, id(SemanticsIds.filterReset));
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
      });

      testWidgets('"No filter" in the list leaves no base', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetNone));
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
      });

      testWidgets('the base deleted in the list leaves no base', (
        tester,
      ) async {
        seed(3);
        final created = await service.create(
          name: 'Training',
          filters: tracked,
        );
        await open(tester, tracked);

        await uncheckCategory(tester, 'Cat0');
        expect(updateRow(tester).onTap, isNotNull);

        await deleteInList(tester, created!.id);

        expect(service.presets, isEmpty);
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
      });

      testWidgets('a pick in the list becomes the base', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await service.create(name: 'Top', filters: priorityOne);
        await open(tester, CalendarGridFilters.none);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(
          tester,
          find.descendant(
            of: find.byType(FilterPresetSheet),
            matching: find.text('Top'),
          ),
        );
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update "Top"');
        expect(updateRow(tester).onTap, isNotNull);
      });

      testWidgets('Save as new makes the new filter the base', (tester) async {
        seed(3);
        await open(tester, missedOnly);

        await tap(tester, id(SemanticsIds.filterSave));
        await tester.enterText(find.byType(TextField), 'Skipped');
        await tap(tester, find.text('Save'));

        expect(updateRow(tester).label, 'Update "Skipped"');
        expect(updateRow(tester).onTap, isNull);

        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).onTap, isNotNull);
      });

      testWidgets('a preset load that lands late takes the base from the '
          'filters the sheet opened with, not the draft', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        final pending = await openLate(tester, tracked);

        expect(updateRow(tester).label, 'Update saved filter');
        await uncheckCategory(tester, 'Cat0');
        await land(tester, pending);

        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNotNull);
      });

      testWidgets('a Reset before a late load leaves no base after it', (
        tester,
      ) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        final pending = await openLate(tester, tracked);

        await tap(tester, id(SemanticsIds.filterReset));
        await land(tester, pending);
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
      });

      testWidgets('a pick in the list before a late load is the base once it '
          'lands; "No filter" stays none', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await service.create(name: 'Top', filters: priorityOne);
        final pending = await openLate(tester, CalendarGridFilters.none);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(
          tester,
          find.descendant(
            of: find.byType(FilterPresetSheet),
            matching: find.text('Top'),
          ),
        );
        await land(tester, pending);
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update "Top"');
        expect(updateRow(tester).onTap, isNotNull);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetNone));
        await uncheckCategory(tester, 'Cat1');

        expect(updateRow(tester).label, 'Update saved filter');
      });

      testWidgets('"No filter" before a late load leaves no base', (
        tester,
      ) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        final pending = await openLate(tester, tracked);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetNone));
        await land(tester, pending);
        await uncheckCategory(tester, 'Cat0');

        expect(updateRow(tester).label, 'Update saved filter');
      });

      // A stored blob this build decodes as empty matches no filter, and is
      // nothing to update: a sheet opened on no filter has no base.
      for (final late in [false, true]) {
        testWidgets('opened on no filter, a preset that reads as empty is no '
            'base${late ? ' (late load)' : ''}', (tester) async {
          seed(3);
          await service.create(
            name: 'Blank',
            filters: CalendarGridFilters.none,
          );
          if (late) {
            await land(
              tester,
              await openLate(tester, CalendarGridFilters.none),
            );
          } else {
            await open(tester, CalendarGridFilters.none);
          }
          await uncheckCategory(tester, 'Cat0');

          expect(updateRow(tester).label, 'Update saved filter');
          expect(updateRow(tester).onTap, isNull);
        });
      }

      testWidgets('Save as new is disabled until a late load lands', (
        tester,
      ) async {
        seed(3);
        final pending = await openLate(tester, missedOnly);

        expect(saveRow(tester).onTap, isNull);

        await land(tester, pending);

        expect(saveRow(tester).onTap, isNotNull);
      });

      testWidgets('a tap on a selected chip makes it the base and leaves the '
          'draft alone', (tester) async {
        seed(3);
        await service.create(name: 'Gym', filters: tracked);
        await service.create(name: 'Training', filters: tracked);
        final applied = await open(tester, tracked);

        expect(updateRow(tester).label, 'Update "Gym"');

        await tap(tester, id(SemanticsIds.filterSavedChip(1)));

        expect(updateRow(tester).label, 'Update "Training"');
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Gym');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, tracked);
      });

      testWidgets('a renamed base reads its new name', (tester) async {
        seed(3);
        final created = await service.create(
          name: 'Training',
          filters: tracked,
        );
        await open(tester, tracked);
        await uncheckCategory(tester, 'Cat0');

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetOptions(created!.id)));
        await tap(tester, id(SemanticsIds.filterPresetRename));
        await tester.enterText(find.byType(TextField).last, 'Gym days');
        await tap(tester, find.text('Save'));
        await tap(tester, id(SemanticsIds.filterPresetClose));

        expect(updateRow(tester).label, 'Update "Gym days"');
        expect(updateRow(tester).onTap, isNotNull);
      });

      testWidgets('a draft emptied by unticking leaves Update disabled, the '
          'base still named', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);

        await toggleInList(tester, SemanticsIds.filterOnlyShow, 'tracked');

        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNull);
      });

      // Decided: the base is what Update writes into, whatever else the
      // draft happens to match.
      testWidgets('a draft equal to another saved filter keeps Update '
          'armed', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await service.create(name: 'Top', filters: priorityOne);
        await open(tester, tracked);

        await toggleInList(tester, SemanticsIds.filterPriority, 'priority-1');
        await toggleInList(tester, SemanticsIds.filterOnlyShow, 'tracked');

        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Top');
        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNotNull);
        expect(saveRow(tester).onTap, isNull);
      });

      testWidgets('a double tap on Update writes once', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);
        await uncheckCategory(tester, 'Cat0');

        await tester.tap(id(SemanticsIds.filterUpdateSaved));
        await tester.tap(id(SemanticsIds.filterUpdateSaved));
        await tester.pumpAndSettle();

        final stored = await db.select(db.calendarFilterPresets).getSingle();
        // 1 at create, 2 after the one update.
        expect(stored.version, 2);
        expect(service.presets.single.filters, changedTracked);
      });

      testWidgets('Undo after the sheet closed still puts the old filter '
          'back', (tester) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);
        await updateAfterAChange(tester);

        await tap(tester, id(SemanticsIds.filterClose));
        expect(find.byType(CalendarFilterSheet), findsNothing);
        await tap(tester, id(SemanticsIds.snackbarUndo));

        expect(service.presets.single.filters, tracked);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Undo after the base was deleted writes nothing', (
        tester,
      ) async {
        seed(3);
        final created = await service.create(
          name: 'Training',
          filters: tracked,
        );
        await open(tester, tracked);
        await updateAfterAChange(tester);

        // As a sync, or the list, would while the bar stands.
        await service.delete(created!.id);
        await tap(tester, id(SemanticsIds.snackbarUndo));

        expect(service.presets, isEmpty);
        await service.reload();
        expect(service.presets, isEmpty);
      });

      testWidgets('Undo writes the filters only: a rename and a move since '
          'stay', (tester) async {
        seed(3);
        final training = await service.create(
          name: 'Training',
          filters: tracked,
        );
        final top = await service.create(name: 'Top', filters: priorityOne);
        await open(tester, tracked);
        await updateAfterAChange(tester);

        await service.update(service.presets.first.copyWith(name: 'Gym days'));
        await service.reorder([top!.id, training!.id]);
        await tap(tester, id(SemanticsIds.snackbarUndo));

        await service.reload();
        expect(service.presets.map((p) => p.name), ['Top', 'Gym days']);
        expect(service.presets.last.filters, tracked);
      });

      testWidgets('Undo after the database was switched writes nothing', (
        tester,
      ) async {
        seed(3);
        await service.create(name: 'Training', filters: tracked);
        await open(tester, tracked);
        await updateAfterAChange(tester);

        FilterPresetService.reset();
        late final AppDatabase otherDb;
        late final FilterPresetService other;
        await tester.runAsync(() async {
          otherDb = await openTestDatabase();
          other = await FilterPresetService.forTesting(otherDb);
        });
        addTearDown(() => otherDb.close());
        await tap(tester, id(SemanticsIds.snackbarUndo));

        expect(service.presets.single.filters, changedTracked);
        expect(other.presets, isEmpty);
      });

      testWidgets('at text scale 2.0 in German on a 360 × 780 phone Update '
          'keeps its verb on one line, Save as new is whole, and each keeps '
          'its height armed or not', (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 780);
        seed(3);
        const long = 'Krafttraining und Arzttermine der ganzen Familie';
        await service.create(name: long, filters: tracked);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('de'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      CalendarFilterSheet.show(context, filters: tracked),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tap(tester, find.text('open'));

        ({double update, double save}) heights() => (
          update: tester.getSize(id(SemanticsIds.filterUpdateSaved)).height,
          save: tester.getSize(id(SemanticsIds.filterSave)).height,
        );
        void expectOneLine(String text) {
          final finder = find.text(text);
          expect(tester.widget<Text>(finder).maxLines, 1, reason: text);
        }

        // Both disabled, Update naming a long filter: cut, its verb first
        // and drawn whole before the cut.
        expect(tester.takeException(), isNull);
        final updateText = find.text('Aktualisieren: "$long"');
        expectOneLine('Aktualisieren: "$long"');
        final update = tester.renderObject<RenderParagraph>(updateText);
        expect(update.didExceedMaxLines, isTrue);
        const verb = 'Aktualisieren:';
        final verbBoxes = update.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: verb.length),
        );
        expect(verbBoxes, isNotEmpty);
        expect(verbBoxes.last.right, lessThanOrEqualTo(update.size.width));
        // Save as new's words never change: it wraps, laid out whole.
        final saveText = find.text('Als neuen Filter speichern');
        expect(tester.widget<Text>(saveText).maxLines, isNull);
        expect(
          tester.renderObject<RenderParagraph>(saveText).didExceedMaxLines,
          isFalse,
        );
        final disabled = heights();

        // Both armed.
        await tester.ensureVisible(id(SemanticsIds.filterHolidays));
        await tap(tester, id(SemanticsIds.filterHolidays));
        expect(updateRow(tester).onTap, isNotNull);
        expect(saveRow(tester).onTap, isNotNull);
        expect(tester.takeException(), isNull);
        expect(heights(), disabled);

        // No base, nothing filtered.
        await tester.ensureVisible(id(SemanticsIds.filterReset));
        await tap(tester, id(SemanticsIds.filterReset));
        await tester.ensureVisible(id(SemanticsIds.filterUpdateSaved));
        await tester.pumpAndSettle();
        expectOneLine('Gespeicherten Filter aktualisieren');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNull);
        expect(tester.takeException(), isNull);
        expect(heights(), disabled);
      });

      for (final textScale in const [1.0, 1.3]) {
        testWidgets('at text scale $textScale a long saved name keeps its '
            'row one line, so Update and Save as new do not move as the first '
            'change arms them', (tester) async {
          addTearDown(tester.view.reset);
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(360, 780);
          seed(3);
          const long = 'Weekday mornings at the gym before work with Maria';
          await service.create(name: long, filters: tracked);
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('en'),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () =>
                        CalendarFilterSheet.show(context, filters: tracked),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          await tap(tester, find.text('open'));

          ({Offset update, Offset save}) positions() => (
            update: tester.getTopLeft(id(SemanticsIds.filterUpdateSaved)),
            save: tester.getTopLeft(id(SemanticsIds.filterSave)),
          );
          expect(row(tester, SemanticsIds.filterSavedFilter).value, long);
          final value = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.ancestor(
                of: id(SemanticsIds.filterSavedFilter),
                matching: find.byType(FormPickerRow),
              ),
              matching: find.text(long),
            ),
          );
          expect(value.maxLines, 1);
          expect(value.didExceedMaxLines, isTrue, reason: 'cut, not wrapped');
          expect(updateRow(tester).onTap, isNull);
          final before = positions();

          await uncheckCategory(tester, 'Cat0');
          expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
          expect(updateRow(tester).onTap, isNotNull);
          expect(saveRow(tester).onTap, isNotNull);
          expect(tester.takeException(), isNull);
          expect(positions(), before);
        });
      }
    });

    testWidgets('at text scale 2.0 in German on a 360 × 780 phone nothing '
        'overflows, the value drops under its label and every label is '
        'whole', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      seed(3);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    CalendarFilterSheet.show(context, filters: everyTrait),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The header keeps its title beside Übernehmen.
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Übernehmen'), findsOneWidget);
      // The Only show value drops under its label rather than clipping.
      final label = tester.getRect(find.text('Nur anzeigen'));
      final value = tester.getRect(
        find.text('Mit Anwesenheit, Verpasst +5 weitere'),
      );
      expect(value.top, greaterThanOrEqualTo(label.bottom - 1));
      expect(value.left, label.left);

      await tester.scrollUntilVisible(
        find.text('Filter zurücksetzen'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Alle Ereignisse im Tagesbereich'), findsOneWidget);
    });

    /// The Overview's scope (D6, §10.7 of
    /// `docs/calendar-linked-views-roadmap.md`): no Also show, and nothing in
    /// it — a control, Reset, a saved filter — changes an axis it does not
    /// draw.
    group('the Overview scope', () {
      const overview = CalendarFilterScope.overview;
      const priorityOne = CalendarGridFilters(priorities: {1});

      /// Every axis the scope does not draw, off its default.
      const layers = CalendarGridFilters(
        showHolidays: false,
        showFasting: false,
        showMoney: false,
        panelShowsAll: true,
      );

      tearDown(CustomSnackbar.forgetActionBar);

      FormChip chip(WidgetTester tester, int i) => tester.widget<FormChip>(
        find.ancestor(
          of: id(SemanticsIds.filterSavedChip(i)),
          matching: find.byType(FormChip),
        ),
      );

      /// Opens the scoped sheet on a [size] phone in [locale] at [scale].
      Future<void> openOn(
        WidgetTester tester, {
        required Size size,
        String locale = 'en',
        double scale = 1.0,
        CalendarGridFilters filters = CalendarGridFilters.none,
      }) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(locale),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => CalendarFilterSheet.show(
                    context,
                    filters: filters,
                    scope: overview,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }

      testWidgets('no Also show label, group or rows, and 632 dp unscrolled '
          'at en 1.0 on a 360 × 780 phone', (tester) async {
        seed(3);
        await openOn(tester, size: const Size(360, 780));

        expect(find.text('ALSO SHOW'), findsNothing);
        for (final rowId in const [
          SemanticsIds.filterHolidays,
          SemanticsIds.filterFasting,
          SemanticsIds.filterMoney,
          SemanticsIds.filterPanelAll,
        ]) {
          expect(id(rowId), findsNothing, reason: rowId);
        }
        expect(find.byType(FormSwitchRow), findsNothing);
        // Everything else is drawn as on the Calendar.
        expect(find.text('SAVED FILTERS'), findsOneWidget);
        expect(find.text('EVENTS'), findsOneWidget);
        expect(id(SemanticsIds.filterReset), findsOneWidget);

        // The Calendar's content is 889 dp here; Also show's label, four
        // rows and the gap under them are 257 of it.
        expect(
          tester.getSize(find.byType(CalendarFilterSheet)).height,
          moreOrLessEquals(632, epsilon: 1),
        );
        final body = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(CalendarFilterSheet),
            matching: find.byType(Scrollable),
          ),
        );
        expect(body.position.maxScrollExtent, 0);
      });

      for (final (locale, scale, reset) in const [
        ('de', 2.0, 'Filter zurücksetzen'),
        ('ro', 1.3, 'Resetează filtrele'),
      ]) {
        testWidgets('$locale at text scale $scale on a 360 × 780 phone '
            'nothing overflows down to Reset', (tester) async {
          seed(3);
          await openOn(
            tester,
            size: const Size(360, 780),
            locale: locale,
            scale: scale,
            filters: everyTrait,
          );
          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            id(SemanticsIds.filterReset),
            300,
            scrollable: find
                .descendant(
                  of: find.byType(CalendarFilterSheet),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text(reset), findsOneWidget);
          expect(id(SemanticsIds.filterHolidays), findsNothing);
        });
      }

      testWidgets('every control leaves the layers and the panel switch as '
          'they came in', (tester) async {
        seed(3);
        final applied = await open(tester, layers, scope: overview);

        // A layer that is off narrows nothing here: Reset waits.
        expect(resetRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterCategories));
        await tap(tester, pickerRow('Cat0'));
        await tap(tester, pickerApply());
        await tap(tester, id(SemanticsIds.filterPriority));
        await tap(tester, id(SemanticsIds.filterListRow('priority-1')));
        await tap(tester, id(SemanticsIds.filterListDone));
        await tap(tester, id(SemanticsIds.filterRepeat));
        await tap(tester, id(SemanticsIds.filterRepeatRecurring));
        await tap(tester, id(SemanticsIds.filterTime));
        await tap(tester, id(SemanticsIds.filterTimeAllDay));
        await tap(tester, id(SemanticsIds.filterOnlyShow));
        await tap(tester, id(SemanticsIds.filterListRow('missed')));
        await tap(tester, id(SemanticsIds.filterListDone));

        await tap(tester, id(SemanticsIds.filterApply));

        // Missed only stays enabled and is written as on the Calendar (R).
        expect(
          applied.value,
          layers.copyWith(
            hiddenCategoryIds: {'c0'},
            priorities: {1},
            eventType: AgendaEventType.recurring,
            timing: CalendarEventTiming.allDay,
            missedOnly: true,
          ),
        );
      });

      testWidgets('Reset clears the narrowing axes and keeps the layers and '
          'the panel switch', (tester) async {
        seed(3);
        final applied = await open(
          tester,
          layers.copyWith(trackedOnly: true, priorities: {2}),
          scope: overview,
        );

        expect(resetRow(tester).onTap, isNotNull);
        await tap(tester, id(SemanticsIds.filterReset));
        expect(resetRow(tester).onTap, isNull);
        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, layers);
      });

      testWidgets('a saved filter that differs only in Also show matches: '
          'its chip is selected, the row names it, Update and Save as new '
          'wait', (tester) async {
        seed(3);
        await service.create(
          name: 'Training',
          filters: tracked.copyWith(showHolidays: false, showMoney: false),
        );
        await open(tester, tracked, scope: overview);

        expect(chip(tester, 0).selected, isTrue);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');
        expect(updateRow(tester).label, 'Update "Training"');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNull);
        // Its subtitle stays whole, the Also show facets included (U).
        final l10n = AppLocalizations.of(
          tester.element(find.byType(CalendarFilterSheet)),
        )!;
        final whole = CalendarFilterSummary.describe(
          tracked.copyWith(showHolidays: false, showMoney: false),
          l10n,
        );
        expect(whole, isNot(CalendarFilterSummary.describe(tracked, l10n)));
        await tap(tester, id(SemanticsIds.filterSavedFilter));
        expect(
          find.descendant(
            of: find.byType(FilterPresetSheet),
            matching: find.text(whole),
          ),
          findsOneWidget,
        );
      });

      testWidgets('on the Calendar the same saved filter does not match', (
        tester,
      ) async {
        seed(3);
        await service.create(
          name: 'Training',
          filters: tracked.copyWith(showHolidays: false),
        );
        await open(tester, tracked);

        expect(chip(tester, 0).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(saveRow(tester).onTap, isNotNull);
      });

      testWidgets('a saved filter that narrows nothing is enabled, never '
          'selected, and narrows nothing when picked', (tester) async {
        seed(3);
        await service.create(
          name: 'No money',
          filters: const CalendarGridFilters(showMoney: false),
        );
        final start = layers.copyWith(showMoney: true);
        final applied = await open(tester, start, scope: overview);

        expect(chip(tester, 0).selected, isFalse);
        expect(chip(tester, 0).onTap, isNotNull);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');

        await tap(tester, id(SemanticsIds.filterSavedChip(0)));

        expect(chip(tester, 0).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        // It is no base, and a draft that narrows nothing updates nothing and
        // saves nothing.
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNull);
        expect(resetRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, start);
      });

      testWidgets('"No filter" reads the narrowing axes alone, and its tap '
          'keeps the layers', (tester) async {
        seed(3);
        await service.create(name: 'P1', filters: priorityOne);
        final applied = await open(
          tester,
          layers.copyWith(priorities: {1}),
          scope: overview,
        );
        FormChip none() => tester.widget<FormChip>(
          find.ancestor(
            of: id(SemanticsIds.filterSavedChipNone),
            matching: find.byType(FormChip),
          ),
        );

        expect(none().selected, isFalse);
        expect(chip(tester, 0).selected, isTrue);
        expect(updateRow(tester).label, 'Update "P1"');

        await tap(tester, id(SemanticsIds.filterSavedChipNone));

        expect(none().selected, isTrue);
        expect(chip(tester, 0).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterApply));

        // The layers the scope never drew go back as they came.
        expect(applied.value, layers);
      });

      testWidgets('over a draft that narrows, the chip of a saved filter that '
          'narrows nothing clears the narrowing and leaves no base', (
        tester,
      ) async {
        seed(3);
        await service.create(
          name: 'No money',
          filters: const CalendarGridFilters(showMoney: false),
        );
        final applied = await open(
          tester,
          layers.copyWith(trackedOnly: true),
          scope: overview,
        );

        await tap(tester, id(SemanticsIds.filterSavedChip(0)));

        expect(chip(tester, 0).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');
        expect(updateRow(tester).label, 'Update saved filter');

        // A narrowing edit after it still has no base to write into: the
        // saved filter that only sets layers is never given narrowing.
        await tap(tester, id(SemanticsIds.filterPriority));
        await tap(tester, id(SemanticsIds.filterListRow('priority-1')));
        await tap(tester, id(SemanticsIds.filterListDone));
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterApply));
        expect(applied.value, layers.copyWith(priorities: {1}));
        expect(
          service.presets.single.filters,
          const CalendarGridFilters(showMoney: false),
        );
      });

      testWidgets('over a draft that narrows, the list row of a saved filter '
          'that narrows nothing clears the narrowing and leaves no base', (
        tester,
      ) async {
        seed(3);
        final noMoney = await service.create(
          name: 'No money',
          filters: const CalendarGridFilters(showMoney: false),
        );
        final applied = await open(
          tester,
          layers.copyWith(trackedOnly: true),
          scope: overview,
        );

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetRow(noMoney!.id)));

        expect(chip(tester, 0).selected, isFalse);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterApply));
        expect(applied.value, layers);
      });

      testWidgets('in the list, beside a draft that narrows nothing, a saved '
          'filter that narrows nothing is not in use and "No filter" is', (
        tester,
      ) async {
        seed(3);
        final noMoney = await service.create(
          name: 'No money',
          filters: const CalendarGridFilters(showMoney: false),
        );
        // The draft's own layers equal the preset's: only the narrowing is
        // compared, and neither narrows.
        await open(
          tester,
          const CalendarGridFilters(showMoney: false),
          scope: overview,
        );

        await tap(tester, id(SemanticsIds.filterSavedFilter));

        FormCheckRow checkRow(String rowId) => tester.widget<FormCheckRow>(
          find.ancestor(of: id(rowId), matching: find.byType(FormCheckRow)),
        );
        expect(
          checkRow(SemanticsIds.filterPresetRow(noMoney!.id)).checked,
          isFalse,
        );
        expect(checkRow(SemanticsIds.filterPresetNone).checked, isTrue);
      });

      testWidgets('Update waits with a narrowing draft and no base', (
        tester,
      ) async {
        seed(3);
        await service.create(name: 'Top', filters: priorityOne);
        await open(tester, layers.copyWith(trackedOnly: true), scope: overview);

        // The draft narrows and differs from every saved filter, but none
        // stands as the base: there is nothing to update.
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'None');
        expect(updateRow(tester).label, 'Update saved filter');
        expect(updateRow(tester).onTap, isNull);
        expect(saveRow(tester).onTap, isNotNull);
      });

      testWidgets('a chip gives the draft its narrowing axes and leaves the '
          'layers as they were', (tester) async {
        seed(3);
        await service.create(
          name: 'Training',
          filters: tracked.copyWith(showHolidays: false, panelShowsAll: true),
        );
        const start = CalendarGridFilters(priorities: {3}, showFasting: false);
        final applied = await open(tester, start, scope: overview);

        await tap(tester, id(SemanticsIds.filterSavedChip(0)));

        expect(chip(tester, 0).selected, isTrue);
        await tap(tester, id(SemanticsIds.filterApply));

        expect(
          applied.value,
          const CalendarGridFilters(trackedOnly: true, showFasting: false),
        );
      });

      testWidgets('a pick in the list gives the narrowing axes; "No filter" '
          'clears them; both leave the layers alone', (tester) async {
        seed(3);
        await service.create(
          name: 'Top',
          filters: priorityOne.copyWith(showHolidays: false),
        );
        final applied = await open(
          tester,
          layers.copyWith(trackedOnly: true),
          scope: overview,
        );

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(
          tester,
          find.descendant(
            of: find.byType(FilterPresetSheet),
            matching: find.text('Top'),
          ),
        );
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Top');
        expect(row(tester, SemanticsIds.filterPriority).value, 'Highest');
        expect(row(tester, SemanticsIds.filterOnlyShow).value, 'Everything');

        // In the list the row in use is matched the same way.
        await tap(tester, id(SemanticsIds.filterSavedFilter));
        expect(
          tester
              .widget<FormCheckRow>(
                find.ancestor(
                  of: id(SemanticsIds.filterPresetNone),
                  matching: find.byType(FormCheckRow),
                ),
              )
              .checked,
          isFalse,
        );
        await tap(tester, id(SemanticsIds.filterPresetNone));
        expect(row(tester, SemanticsIds.filterPriority).value, 'Any');

        await tap(tester, id(SemanticsIds.filterApply));

        expect(applied.value, layers);
      });

      testWidgets('Update writes the narrowing axes and keeps the base\'s '
          'Also show', (tester) async {
        seed(3);
        await service.create(
          name: 'Training',
          filters: tracked.copyWith(showHolidays: false, showMoney: false),
        );
        // The draft's own layers differ from the base's: neither reaches it.
        final applied = await open(
          tester,
          tracked.copyWith(showFasting: false, panelShowsAll: true),
          scope: overview,
        );
        expect(updateRow(tester).onTap, isNull);

        await tap(tester, id(SemanticsIds.filterPriority));
        await tap(tester, id(SemanticsIds.filterListRow('priority-1')));
        await tap(tester, id(SemanticsIds.filterListDone));

        expect(updateRow(tester).onTap, isNotNull);
        await tap(tester, id(SemanticsIds.filterUpdateSaved));

        // Read back from the service, after its reload.
        final stored = (await FilterPresetService.getInstance()).presets;
        expect(
          stored.single.filters,
          const CalendarGridFilters(
            trackedOnly: true,
            priorities: {1},
            showHolidays: false,
            showMoney: false,
          ),
        );
        expect(updateRow(tester).onTap, isNull);
        expect(row(tester, SemanticsIds.filterSavedFilter).value, 'Training');

        await tap(tester, id(SemanticsIds.filterApply));
        expect(
          applied.value,
          const CalendarGridFilters(
            trackedOnly: true,
            priorities: {1},
            showFasting: false,
            panelShowsAll: true,
          ),
        );
      });

      testWidgets('Save as new stores the narrowing axes with Also show at '
          'its defaults', (tester) async {
        seed(3);
        await open(tester, layers.copyWith(trackedOnly: true), scope: overview);

        expect(saveRow(tester).onTap, isNotNull);
        await tap(tester, id(SemanticsIds.filterSave));
        // Named for what it narrows, never for a layer the scope hides.
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          'Tracked',
        );
        await tester.enterText(find.byType(TextField), 'Tracked only');
        await tap(tester, find.text('Save'));

        final stored = (await FilterPresetService.getInstance()).presets;
        expect(stored.single.filters, tracked);
        expect(
          row(tester, SemanticsIds.filterSavedFilter).value,
          'Tracked only',
        );
        expect(saveRow(tester).onTap, isNull);
      });

      testWidgets('Save as new in the list stores Also show at its defaults; '
          'its Update keeps the preset\'s', (tester) async {
        seed(3);
        await service.create(
          name: 'Top',
          filters: priorityOne.copyWith(showHolidays: false),
        );
        await open(tester, layers.copyWith(trackedOnly: true), scope: overview);

        await tap(tester, id(SemanticsIds.filterSavedFilter));
        await tap(tester, id(SemanticsIds.filterPresetSave));
        await tester.enterText(find.byType(TextField), 'Tracked only');
        await tap(tester, find.text('Save'));

        final created = service.presets.firstWhere(
          (preset) => preset.name == 'Tracked only',
        );
        expect(created.filters, tracked);

        final top = service.presets.firstWhere(
          (preset) => preset.name == 'Top',
        );
        await tap(tester, id(SemanticsIds.filterPresetOptions(top.id)));
        await tap(tester, id(SemanticsIds.filterPresetUpdate));

        expect(
          service.presets.firstWhere((preset) => preset.id == top.id).filters,
          tracked.copyWith(showHolidays: false),
        );
      });

      testWidgets('a draft that narrows nothing saves nothing', (tester) async {
        seed(3);
        await open(tester, layers, scope: overview);

        expect(saveRow(tester).onTap, isNull);
        expect(updateRow(tester).onTap, isNull);
      });
    });
  });

  group('agenda filters sheet', () {
    Finder categoriesRow() =>
        find.bySemanticsIdentifier(SemanticsIds.agendaFilterCategories);

    /// What the Categories row reads back.
    String categoriesValue(WidgetTester tester) => tester
        .widget<FormPickerRow>(
          find.ancestor(
            of: categoriesRow(),
            matching: find.byType(FormPickerRow),
          ),
        )
        .value!;

    /// The Categories row sits in the sheet's second group, which a short
    /// surface can put under the fold of the scroll view.
    Future<void> scrollToCategories(WidgetTester tester) {
      return tester.dragUntilVisible(
        categoriesRow(),
        find.byType(SingleChildScrollView).first,
        const Offset(0, -80),
      );
    }

    /// Opens the picker from the row.
    Future<void> openPicker(WidgetTester tester) async {
      await scrollToCategories(tester);
      await tester.tap(categoriesRow());
      await tester.pumpAndSettle();
    }

    /// One picker row whatever the catalog size (Tier 1, D5): the wall of
    /// chips below twelve and the tile above it are gone, and an empty
    /// allowlist reads "All".
    testWidgets('the Categories row reads All whatever the catalog size', (
      tester,
    ) async {
      for (final count in const [6, 15]) {
        seed(count);
        await pumpHost(
          tester,
          (context) => AgendaFiltersSheet.show(
            context,
            filters: const UpcomingAgendaFilters(),
          ),
        );

        await scrollToCategories(tester);
        expect(categoriesValue(tester), 'All', reason: '$count categories');
        expect(find.byType(FilterChip), findsNothing);
        // Popped before the next open: a re-pumped host keeps its Navigator,
        // and with it the sheet still up.
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
      }
    });

    /// The Filters sheet's twin opens the same picker the same way, so it
    /// had the same stale geometry (see the calendar filter sheet's test).
    testWidgets('the ✕ is reported where it is painted after a picker that '
        'opened while the sheet was still sliding in', (tester) async {
      seed(3);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1400);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => AgendaFiltersSheet.show(
                  context,
                  filters: const UpcomingAgendaFilters(),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final close = find.bySemanticsIdentifier(SemanticsIds.agendaFilterClose);
      final sliding = tester.getRect(close);
      await tester.tapAt(tester.getCenter(categoriesRow()));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsOneWidget);

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.categoryPickClose),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(find.byType(CategoryPickerSheet), findsNothing);
      final painted = tester.getRect(close);
      expect(
        painted.top,
        lessThan(sliding.top),
        reason: 'the sheet was still on its way up when the picker opened',
      );
      expect(
        semanticsGlobalRect(tester.getSemantics(close), tester.view),
        painted,
      );
    });

    /// An explicit allowlist reads its names; the picker's Select all is the
    /// way back to "All" — covering the offered set collapses to the empty
    /// allowlist rather than freezing today's catalog into a list.
    testWidgets('the row reads the names and Select all empties the '
        'allowlist', (tester) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(categoryIds: {'c1', 'c4'}),
        );
      });

      await scrollToCategories(tester);
      expect(categoriesValue(tester), 'Cat1, Cat4');

      await openPicker(tester);
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();

      expect(categoriesValue(tester), 'All');

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, isEmpty);
    });

    /// Fifty rows open already checked, because an empty allowlist means
    /// "all" — so narrowing to two costs forty-eight taps without these.
    testWidgets('Select none clears every listed row in one tap', (
      tester,
    ) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(),
        );
      });

      await openPicker(tester);

      await tester.tap(find.text('Select none'));
      await tester.pumpAndSettle();
      await tester.tap(pickerRow('Cat3'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, {'c3'});
    });

    /// Enabled tint on a no-op promises a change that costs a tap to discover
    /// is not there — and an empty allowlist opens every row checked, so the
    /// picker's very first state is the one where Select all does nothing.
    testWidgets('each bulk button is disabled where it would do nothing', (
      tester,
    ) async {
      seed(15);
      await pumpHost(
        tester,
        (context) => AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(),
        ),
      );

      await openPicker(tester);

      FormActionRow rowWith(String label) => tester.widget<FormActionRow>(
        find.widgetWithText(FormActionRow, label),
      );

      expect(rowWith('Select all').onTap, isNull);
      expect(rowWith('Select none').onTap, isNotNull);

      await tester.tap(find.text('Select none'));
      await tester.pumpAndSettle();

      expect(rowWith('Select all').onTap, isNotNull);
      expect(rowWith('Select none').onTap, isNull);
      expect(
        tester
            .widgetList<Checkbox>(
              find.descendant(
                of: find.byType(CategoryPickerSheet),
                matching: find.byType(Checkbox),
              ),
            )
            .every((box) => box.value == false),
        isTrue,
      );
    });

    testWidgets('Select all re-checks every listed row', (tester) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(categoryIds: {'c1'}),
        );
      });

      await openPicker(tester);

      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      // Covering everything on offer collapses back to the empty set rather
      // than freezing today's catalog into a list.
      expect(applied?.categoryIds, isEmpty);
    });

    testWidgets('an empty allowlist opens the picker with every row checked', (
      tester,
    ) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(),
        );
      });

      await scrollToCategories(tester);
      // An empty allowlist means "all", which is what the row must say.
      expect(categoriesValue(tester), 'All');

      await openPicker(tester);

      // "All categories" over an unchecked sub-sheet would be one state shown
      // two contradictory ways — and the calendar filter's picker, inverting a
      // denylist, opens checked for the equivalent state. The caller seeds.
      final checkboxes = tester.widgetList<Checkbox>(
        find.descendant(
          of: find.byType(CategoryPickerSheet),
          matching: find.byType(Checkbox),
        ),
      );
      expect(checkboxes, isNotEmpty);
      expect(checkboxes.every((box) => box.value == true), isTrue);

      // Applying it unchanged collapses back to the empty set rather than
      // freezing today's catalog into a list that would silently exclude
      // every category created later.
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();
      expect(categoriesValue(tester), 'All');

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, isEmpty);
    });

    /// "Everything on offer" is read after the picker returns, as the grid's
    /// sheet reads its catalog: a category created inside the picker is on
    /// offer by then, and leaving it un-ticked is a narrowing (RD3 F6).
    testWidgets('a category created inside the picker and left un-ticked '
        'keeps the allowlist explicit', (tester) async {
      seed(3);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(),
        );
      });

      await openPicker(tester);
      // What Create category does through the facade; a toggle back and
      // forth rebuilds the list.
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'c3',
          name: 'Cat3',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 3,
          isBuiltIn: false,
        ),
      ]);
      await tester.tap(pickerRow('Cat0'));
      await tester.pumpAndSettle();
      await tester.tap(pickerRow('Cat0'));
      await tester.pumpAndSettle();
      expect(pickerRow('Cat3'), findsOneWidget);
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();

      expect(categoriesValue(tester), 'Cat0, Cat1 +1 more');

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, {'c0', 'c1', 'c2'});
    });

    testWidgets('unchecking rows narrows to the explicit remainder', (
      tester,
    ) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(),
        );
      });

      await openPicker(tester);
      await tester.tap(pickerRow('Cat0'));
      await tester.tap(pickerRow('Cat1'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, hasLength(13));
      expect(applied?.categoryIds, isNot(contains('c0')));
      expect(applied?.categoryIds, isNot(contains('c1')));
    });

    testWidgets('an explicit allowlist is exactly what the picker returns', (
      tester,
    ) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(categoryIds: {'c1'}),
        );
      });

      // A non-empty allowlist seeds itself, so this adds rather than removes.
      await openPicker(tester);
      // The Select all / none row costs the list a row of height, so the
      // fifth entry can sit under the pinned footer on a small surface.
      await tester.ensureVisible(pickerRow('Cat4'));
      await tester.pumpAndSettle();
      await tester.tap(pickerRow('Cat4'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();

      expect(categoriesValue(tester), 'Cat1, Cat4');

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, {'c1', 'c4'});
    });

    testWidgets('clearing the picker restores the empty "all" allowlist', (
      tester,
    ) async {
      seed(15);
      UpcomingAgendaFilters? applied;
      await pumpHost(tester, (context) async {
        applied = await AgendaFiltersSheet.show(
          context,
          filters: const UpcomingAgendaFilters(categoryIds: {'c1'}),
        );
      });

      await openPicker(tester);
      await tester.tap(pickerRow('Cat1'));
      await tester.pumpAndSettle();
      await tester.tap(pickerApply());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(applied?.categoryIds, isEmpty);
    });

    group('a partner\'s categories (share surfaces §6.10)', () {
      bool lists(UpcomingAgendaFilters? filters, CalendarEvent event) =>
          EventAgenda.passesEventFilters(
            event,
            categoryIds: filters!.categoryIds,
          );

      /// Opens the sheet on a phone tall enough that both groups of the
      /// picker sit above the fold.
      Future<_AgendaApplied> openAgenda(
        WidgetTester tester,
        UpcomingAgendaFilters filters,
      ) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(800, 1400);
        final applied = _AgendaApplied();
        await pumpHost(tester, (context) async {
          applied.value = await AgendaFiltersSheet.show(
            context,
            filters: filters,
            partnerLook: maria,
          );
        });
        return applied;
      }

      Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      testWidgets('allowing only one of theirs is an allowlist of one, and '
          'only its events are listed', (tester) async {
        seedWithPartner(3, partnerHidden: {'p-choir'});
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        expect(categoriesValue(tester), 'All');

        await openPicker(tester);
        expect(find.text('FROM MARIA'), findsOneWidget);
        expect(pickerRow('Choir'), findsNothing);
        await tapAndSettle(tester, find.text('Select none'));
        await tapAndSettle(tester, pickerRow('Pilates'));
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'Pilates');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {'p-pilates'});
        expect(lists(applied.value, partnerEvent('p-pilates')), isTrue);
        expect(lists(applied.value, partnerEvent('p-night')), isFalse);
        expect(lists(applied.value, myEvent('c0')), isFalse);
      });

      testWidgets('an empty allowlist opens both groups ticked and lists '
          'every partner\'s event; un-ticking theirs stores my group', (
        tester,
      ) async {
        seedWithPartner(3);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        expect(
          lists(const UpcomingAgendaFilters(), partnerEvent('p-night')),
          isTrue,
        );

        await openPicker(tester);
        for (final label in ['Cat0', 'Choir', 'Night shift', 'Pilates']) {
          expect(
            tester
                .widget<FormCheckRow>(
                  find.ancestor(
                    of: pickerRow(label),
                    matching: find.byType(FormCheckRow),
                  ),
                )
                .checked,
            isTrue,
            reason: label,
          );
        }
        for (final label in ['Choir', 'Night shift', 'Pilates']) {
          await tapAndSettle(tester, pickerRow(label));
        }
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'Cat0, Cat1 +1 more');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {CategoryAllowlist.mineEntry});
        expect(lists(applied.value, partnerEvent('p-night')), isFalse);
        expect(lists(applied.value, myEvent('c2')), isTrue);
      });

      testWidgets('ticking both groups whole collapses to the empty '
          'allowlist', (tester) async {
        seedWithPartner(3);
        final applied = await openAgenda(
          tester,
          const UpcomingAgendaFilters(categoryIds: {'p-night'}),
        );

        expect(categoriesValue(tester), 'Night shift');

        await openPicker(tester);
        await tapAndSettle(tester, find.text('Select all'));
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'All');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, isEmpty);
      });

      /// Adds [extra] to the published catalogue, as a category made on this
      /// phone or one the partner shares later arrives.
      void publish(CalendarCategory extra) =>
          CalendarCategories.updateCache([...CalendarCategories.all, extra]);

      testWidgets('R15: filtered to all of mine, a category made afterwards '
          'is in without reopening the filter', (tester) async {
        seedWithPartner(3);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        await openPicker(tester);
        for (final label in ['Choir', 'Night shift', 'Pilates']) {
          await tapAndSettle(tester, pickerRow(label));
        }
        await tapAndSettle(tester, pickerApply());
        await tapAndSettle(tester, find.text('Apply'));

        publish(
          const CalendarCategory(
            id: 'c-new',
            name: 'Made later',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 9,
            isBuiltIn: false,
          ),
        );
        expect(lists(applied.value, myEvent('c-new')), isTrue);
        expect(lists(applied.value, partnerEvent('p-night')), isFalse);
      });

      /// H1 fix pass, finding 2: the store reads the catalogue after the
      /// picker returns, the partner's group listed beside mine.
      Future<void> createInside(WidgetTester tester) async {
        publish(
          const CalendarCategory(
            id: 'c-new',
            name: 'Made here',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 9,
            isBuiltIn: false,
          ),
        );
        // What Create category does through the facade; a toggle back and
        // forth rebuilds the list.
        await tapAndSettle(tester, pickerRow('Cat0'));
        await tapAndSettle(tester, pickerRow('Cat0'));
        expect(pickerRow('Made here'), findsOneWidget);
      }

      testWidgets('a category created inside the picker and left un-ticked '
          'keeps my part a list beside their group', (tester) async {
        seedWithPartner(3);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        await openPicker(tester);
        await createInside(tester);
        await tapAndSettle(tester, pickerApply());
        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {
          'c0',
          'c1',
          'c2',
          CategoryAllowlist.partnerEntry,
        });
      });

      testWidgets('a category created inside the picker, ticked, with an old '
          'one un-ticked, is kept', (tester) async {
        seedWithPartner(3);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        await openPicker(tester);
        await createInside(tester);
        await tapAndSettle(tester, pickerRow('Made here'));
        await tapAndSettle(tester, pickerRow('Cat2'));
        await tapAndSettle(tester, pickerApply());
        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {
          'c0',
          'c1',
          'c-new',
          CategoryAllowlist.partnerEntry,
        });
      });

      testWidgets('R16: filtered to all of theirs, a category they share '
          'later is in', (tester) async {
        seedWithPartner(3);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        await openPicker(tester);
        for (final label in ['Cat0', 'Cat1', 'Cat2']) {
          await tapAndSettle(tester, pickerRow(label));
        }
        await tapAndSettle(tester, pickerApply());
        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {CategoryAllowlist.partnerEntry});
        publish(
          const CalendarCategory(
            id: 'p-new',
            name: 'Shared later',
            colorValue: 0xFF8E24AA,
            iconKey: 'work',
            sortOrder: 0,
            isBuiltIn: false,
            fromPartner: true,
          ),
        );
        expect(lists(applied.value, partnerEvent('p-new')), isTrue);
        expect(lists(applied.value, myEvent('c0')), isFalse);
      });

      testWidgets('R17: two of my five stay a list; a sixth made later stays '
          'out', (tester) async {
        seedWithPartner(5);
        final applied = await openAgenda(tester, const UpcomingAgendaFilters());

        await openPicker(tester);
        await tapAndSettle(tester, find.text('Select none'));
        await tapAndSettle(tester, pickerRow('Cat0'));
        await tapAndSettle(tester, pickerRow('Cat1'));
        await tapAndSettle(tester, pickerApply());
        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {'c0', 'c1'});
        publish(
          const CalendarCategory(
            id: 'c5',
            name: 'Cat5',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 5,
            isBuiltIn: false,
          ),
        );
        expect(lists(applied.value, myEvent('c1')), isTrue);
        expect(lists(applied.value, myEvent('c5')), isFalse);
      });

      /// A pick that ticks none of the listed rows is every category,
      /// whatever the list carried for a row the picker could not show
      /// (share surfaces §16.3) — here a category of theirs hidden on this
      /// phone. "Select none" used to store that hidden id alone: an agenda
      /// that showed nothing, with no row left to un-tick.
      testWidgets('R19: two of mine and a hidden one of theirs, Select none: '
          'every category again', (tester) async {
        seedWithPartner(3, partnerHidden: {'p-choir'});
        final applied = await openAgenda(
          tester,
          const UpcomingAgendaFilters(categoryIds: {'c0', 'c1', 'p-choir'}),
        );

        expect(categoriesValue(tester), 'Cat0, Cat1');

        await openPicker(tester);
        expect(pickerRow('Choir'), findsNothing);
        await tapAndSettle(tester, find.text('Select none'));
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'All');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, isEmpty);
        expect(lists(applied.value, myEvent('c2')), isTrue);
        expect(lists(applied.value, partnerEvent('p-night')), isTrue);
      });

      testWidgets('a hidden one of theirs still rides with a pick that ticks '
          'a row', (tester) async {
        seedWithPartner(3, partnerHidden: {'p-choir'});
        final applied = await openAgenda(
          tester,
          const UpcomingAgendaFilters(categoryIds: {'c0', 'c1', 'p-choir'}),
        );

        await openPicker(tester);
        await tapAndSettle(tester, pickerRow('Cat1'));
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'Cat0');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, {'c0', 'p-choir'});
      });

      testWidgets('my group reopens with every row of mine ticked and none '
          'of theirs', (tester) async {
        seedWithPartner(2);
        await openAgenda(
          tester,
          const UpcomingAgendaFilters(
            categoryIds: {CategoryAllowlist.mineEntry},
          ),
        );
        expect(categoriesValue(tester), 'Cat0, Cat1');

        await openPicker(tester);
        bool ticked(String label) => tester
            .widget<FormCheckRow>(
              find.ancestor(
                of: pickerRow(label),
                matching: find.byType(FormCheckRow),
              ),
            )
            .checked;
        for (final label in ['Cat0', 'Cat1']) {
          expect(ticked(label), isTrue, reason: label);
        }
        for (final label in ['Choir', 'Night shift', 'Pilates']) {
          expect(ticked(label), isFalse, reason: label);
        }
      });

      testWidgets('a partner\'s event in a shared built-in follows my '
          'category of that id', (tester) async {
        seedWithPartner(1, builtIn: true);
        final applied = await openAgenda(
          tester,
          const UpcomingAgendaFilters(categoryIds: {'gym'}),
        );
        await tapAndSettle(tester, find.text('Apply'));

        expect(lists(applied.value, partnerEvent('gym')), isTrue);
        expect(lists(applied.value, myEvent('gym')), isTrue);
        expect(lists(applied.value, partnerEvent('p-night')), isFalse);
      });

      /// An allowlist can hold a partner's id that has since left the list,
      /// or a deleted category's: the row never names or counts it, and
      /// ticking everything listed is still "All".
      testWidgets('a stale id, theirs or mine, is never counted or named, '
          'and ticking everything listed reads All', (tester) async {
        seedWithPartner(2, partnerHidden: {'p-choir'});
        final applied = await openAgenda(
          tester,
          const UpcomingAgendaFilters(
            categoryIds: {'p-choir', 'deleted', 'p-night'},
          ),
        );

        expect(categoriesValue(tester), 'Night shift');

        await openPicker(tester);
        expect(pickerRow('Choir'), findsNothing);
        await tapAndSettle(tester, find.text('Select all'));
        await tapAndSettle(tester, pickerApply());

        expect(categoriesValue(tester), 'All');

        await tapAndSettle(tester, find.text('Apply'));

        expect(applied.value?.categoryIds, isEmpty);
      });

      testWidgets('an allowlist of stale ids alone reads No categories', (
        tester,
      ) async {
        seedWithPartner(2, partnerHidden: {'p-choir'});
        await openAgenda(
          tester,
          const UpcomingAgendaFilters(categoryIds: {'p-choir', 'deleted'}),
        );

        expect(categoriesValue(tester), 'No categories');
      });

      /// The agenda's chip (`CalendarFilterSummary.allowlistLabel`) keeps
      /// its own wording — a count — and counts the set the sheet's row
      /// names, over mine and theirs, never a stale id.
      for (final (name, ids, value, chip) in const [
        ('one of theirs', {'p-pilates'}, 'Pilates', 'Categories (1)'),
        (
          'one of mine and one of theirs',
          {'c0', 'p-night'},
          'Cat0, Night shift',
          'Categories (2)',
        ),
        (
          'four over both groups',
          {'c0', 'c1', 'c2', 'p-night'},
          'Cat0, Cat1 +2 more',
          'Categories (4)',
        ),
        (
          'a stale id beside one of theirs',
          {'p-choir', 'deleted', 'p-night'},
          'Night shift',
          'Categories (1)',
        ),
        (
          'stale ids alone',
          {'p-choir', 'deleted'},
          'No categories',
          'No categories',
        ),
        (
          'my group',
          {CategoryAllowlist.mineEntry},
          'Cat0, Cat1 +1 more',
          'Categories (3)',
        ),
        (
          'their group',
          {CategoryAllowlist.partnerEntry},
          'Night shift, Pilates',
          'Categories (2)',
        ),
        (
          'my group and one of theirs',
          {CategoryAllowlist.mineEntry, 'p-night'},
          'Cat0, Cat1 +2 more',
          'Categories (4)',
        ),
      ]) {
        testWidgets('$name: the chip counts what the row names', (
          tester,
        ) async {
          seedWithPartner(3, partnerHidden: {'p-choir'});
          await openAgenda(tester, UpcomingAgendaFilters(categoryIds: ids));

          expect(categoriesValue(tester), value);
          expect(
            CalendarFilterSummary.allowlistLabel(
              ids,
              lookupAppLocalizations(const Locale('en')),
            ),
            chip,
          );
        });
      }
    });
  });
}

class _AgendaApplied {
  UpcomingAgendaFilters? value;
}

/// Mutable holder for the filter sheet's result — the sheet is awaited inside
/// a button callback, so the value arrives after the tap that dismissed it.
class _Applied {
  bool returned = false;
  CalendarGridFilters? value;
}
