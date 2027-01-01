import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/bloc/pairing/pairing_bloc.dart';
import 'package:anta/config/default_markdown_shortcuts.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/agenda_day_list.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/models/markdown_bar_profile.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/widgets/agenda_day_list_sheet.dart';
import 'package:anta/widgets/agenda_filters_sheet.dart';
import 'package:anta/widgets/alert_editor_sheet.dart';
import 'package:anta/widgets/alert_offset_sheet.dart';
import 'package:anta/widgets/alert_sound_sheet.dart';
import 'package:anta/widgets/bar_switcher_sheet.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/calendar_check_number_sheet.dart';
import 'package:anta/widgets/calendar_check_length_sheet.dart';
import 'package:anta/widgets/calendar_check_notice_sheet.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/chart_dates_sheet.dart';
import 'package:anta/widgets/chart_line_sheet.dart';
import 'package:anta/models/chart_series_data.dart' show chartDayOfDate;
import 'package:anta/widgets/chart_setup_sheet.dart';
import 'package:anta/widgets/chart_timeframe_sheet.dart';
import 'package:anta/widgets/chart_value_sheet.dart';
import 'package:anta/bloc/calendar_checks/calendar_check_detail_state.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_event.dart'
    show CheckLeaveOutOutcome;
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/widgets/calendar_link_sheet.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/widgets/category_delete_sheet.dart';
import 'package:anta/widgets/category_editor_sheet.dart';
import 'package:anta/widgets/category_goal_sheet.dart';
import 'package:anta/widgets/category_kind_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/content_rows.dart'
    show RowAction, showRowActionSheet;
import 'package:anta/widgets/form_rows.dart'
    show FormCaptionSlot, FormRowGroup, FormStepperRow;
import 'package:anta/widgets/digest_editor_sheet.dart';
import 'package:anta/widgets/filter_check_list_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/widgets/color_palette_sheet.dart';
import 'package:anta/widgets/color_picker_sheet.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_description_sheet.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/event_look_sheet.dart';
import 'package:anta/widgets/event_repeat_sheet.dart';
import 'package:anta/widgets/event_template_editor_sheet.dart';
import 'package:anta/widgets/event_template_picker_sheet.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/fasting_schedule.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/widgets/fasting_schedule_sheet.dart';
import 'package:anta/widgets/fasting_style_sheet.dart';
import 'package:anta/widgets/removed_holidays_sheet.dart';
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/overview_view.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/widgets/overview_options_sheet.dart';
import 'package:anta/widgets/overview_view_sheet.dart';
import 'package:anta/widgets/pairing_sheet.dart';
import 'package:anta/widgets/quick_alarm_sheet.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/report_more_categories_sheet.dart';
import 'package:anta/bloc/sync/sync_bloc.dart' show SyncBindPicking;
import 'package:anta/services/sync/sync_gateway.dart';
import 'package:anta/widgets/sync_space_picker_sheet.dart';
import 'package:anta/widgets/time_pad_sheet.dart';
import 'package:anta/controllers/vocabulary_draft_controller.dart';
import 'package:anta/widgets/vocabulary_term_sheet.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/widgets/shared_event_sheet.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/widgets/share_events_sheets.dart';
import 'package:anta/widgets/share_folders_sheets.dart';
import 'package:anta/widgets/shared_categories_sheet.dart';
import 'package:anta/widgets/shared_category_sheet.dart';

import '../database/support/db_test_support.dart';
import '../services/pairing_support.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/calendar_check_period_robot.dart' show CheckPeriodStates;

/// `showModalBottomSheet(useSafeArea: true)` guards the **status bar** only —
/// its route wraps the sheet in `SafeArea(bottom: false)`. A sheet sitting on
/// the bottom edge of the screen therefore runs underneath the system
/// navigation bar (gesture pill or three-button bar) unless it pads itself,
/// and the last row of a scrollable is what disappears under it.
///
/// Every calendar sheet answers this the same way: the larger of the keyboard
/// inset and the system's bottom inset, added to the scrollable's bottom
/// padding (or to the whole sheet where a fixed footer sits below the scroll
/// view). These tests pin that the padding actually responds to the inset,
/// which a `const EdgeInsets` cannot do.
///
/// **Add every new sheet here.** This is the app's most-repeated defect — five
/// separate rounds of it have shipped — and it is invisible in review because
/// a sheet padded by `viewInsets` alone looks correct with the keyboard up.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const navBar = 48.0;
  const surface = Size(800, 1200);

  // The colour sheets resolve settings before presenting (the picker reads
  // its remembered geometry, the palette warms its service), so they need a
  // backend bound or they never open inside a widget test.
  late AppDatabase db;

  // The two editor sheets read the app-wide markdown bar bloc from their
  // `initState`, so it has to exist above the `MaterialApp` — see [openFrom].
  late Directory tempDir;
  late MarkdownBarBloc barBloc;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_sheet_clearance');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    CalendarPaletteService.reset();
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    barBloc = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
  });

  tearDown(() async {
    await barBloc.close();
    CalendarPaletteService.reset();
    SettingsService.reset();
    await db.close();
  });

  /// A device with a three-button navigation bar and no keyboard.
  void sizeSurfaceWithNavBar(WidgetTester tester) {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
    tester.view.padding = const FakeViewPadding(bottom: navBar);
  }

  /// The same device with an IME taller than the sheet's own box.
  ///
  /// Split screen, a handwriting pane, or the stale inset frame Android hands
  /// back after a mid-animation pause all land here. The bug this guards is
  /// the whole body being wrapped in `Padding(bottom: clearance)`: content
  /// height becomes `factor * H - clearance`, which at this inset is zero or
  /// negative, so the sheet paints nothing and hit-tests nothing — a blank,
  /// dead ~92% sheet.
  void sizeSurfaceWithTallKeyboard(WidgetTester tester, {double inset = 1180}) {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
    // The keyboard covers the navigation bar, which is exactly why the
    // clearance is a `max` rather than a sum.
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewInsets = FakeViewPadding(bottom: inset);
  }

  /// Bottom padding of the sheet's scrollable, resolved to pixels.
  double listBottomPadding(WidgetTester tester) {
    final list = tester.widget<ListView>(find.byType(ListView));
    return list.padding!.resolve(TextDirection.ltr).bottom;
  }

  /// Bottom padding of a reorderable list's own `padding` — the saved
  /// filters sheet, whose list owns the scrolling since it became
  /// reorderable (2026-09-29). The widget's padding is read before the list
  /// splits it between its header, its items and its footer, so the number
  /// is the one the sheet computed.
  double reorderableBottomPadding(WidgetTester tester) {
    final list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    return list.padding!.resolve(TextDirection.ltr).bottom;
  }

  /// Bottom padding of the outermost `SingleChildScrollView` on screen — the
  /// shape every form sheet uses, where `find.byType` returns tree order and
  /// the sheet's own scroll view is therefore first.
  double scrollBottomPadding(WidgetTester tester) {
    final view = tester
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .first;
    return view.padding!.resolve(TextDirection.ltr).bottom;
  }

  /// [settle] false stops after the first frame, for a sheet whose body is
  /// still loading — a spinner never settles.
  Future<void> openFrom(
    WidgetTester tester,
    Future<void> Function(BuildContext context) open, {
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      // Above the `MaterialApp`, as `main.dart` provides it: a sheet is a
      // route, so a provider inside `home` sits below it in the tree and the
      // sheet's `context.read` would not find it.
      BlocProvider<MarkdownBarBloc>.value(
        value: barBloc,
        child: MaterialApp(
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
      ),
    );
    await tester.tap(find.text('open'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets('the event detail sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final day = DateTime.utc(2026, 8, 25);
    await openFrom(
      tester,
      (context) => EventDetailSheet.show(
        context,
        event: CalendarEvent(
          id: 'e1',
          title: 'Leg day',
          categoryId: 'gym',
          startDate: day,
          rule: const DailyRecurrence(),
        ),
        day: day,
      ),
    );

    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason:
          'the DETAILS group and the description are the last things in the '
          'body, and they rendered under the nav bar',
    );
  });

  testWidgets('a row\'s action sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => showRowActionSheet(
        context,
        title: 'Leg day',
        actions: [
          for (final label in ['Select', 'Rename', 'Move', 'Share', 'Chart'])
            RowAction(
              icon: Icons.edit_rounded,
              label: label,
              onSelected: () {},
            ),
          RowAction(
            icon: Icons.delete_rounded,
            label: 'Delete',
            isDestructive: true,
            onSelected: () {},
          ),
        ],
      ),
    );

    expect(scrollBottomPadding(tester), navBar);
    expect(
      tester.getBottomLeft(find.text('Delete')).dy,
      lessThanOrEqualTo(surface.height - navBar),
    );
  });

  testWidgets(
    'the read sheet of a partner\'s event clears the navigation bar',
    (tester) async {
      sizeSurfaceWithNavBar(tester);
      final day = DateTime.utc(2026, 8, 25);
      await openFrom(
        tester,
        (context) => SharedEventSheet.show(
          context,
          event: CalendarEvent(
            id: 'p1',
            title: 'Night shift',
            categoryId: 'work',
            startDate: day,
            rule: const DailyRecurrence(),
            fromPartner: true,
          ),
          day: day,
          partner: const PartnerLook(name: 'Maria'),
        ),
      );

      expect(
        scrollBottomPadding(tester),
        greaterThanOrEqualTo(navBar),
        reason: 'the copy row and its caption end the body',
      );
    },
  );

  /// The Sharing page's bloc over a fake, listing one event of each side.
  Future<ShareBloc> shareBlocWithEvents(WidgetTester tester) async {
    final day = DateTime.utc(2026, 8, 25);
    final service =
        FakeShareService(
            availability: const ShareReady(
              ShareAudience(id: 'pair-1', displayName: 'Maria', members: []),
            ),
          )
          ..shareOverview = ShareOverview(
            events: [
              MySharedEvent(
                event: CalendarEvent(
                  id: 'e1',
                  title: 'Dinner',
                  categoryId: 'gym',
                  startDate: day,
                  markedShared: true,
                ),
                categoryShared: false,
              ),
            ],
            partnerEvents: [
              CalendarEvent(
                id: 'p1',
                title: 'Night shift',
                categoryId: 'work',
                startDate: day,
                fromPartner: true,
              ),
            ],
          );
    final bloc = ShareBloc(
      service: () async => service,
      calendarChanges: const Stream.empty(),
    );
    addTearDown(bloc.close);
    bloc.add(const ShareOpened());
    await tester.runAsync(
      () => bloc.stream.firstWhere((state) => state is ShareLoaded),
    );
    return bloc;
  }

  testWidgets('my Single events sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithEvents(tester);
    await openFrom(
      tester,
      (context) => MySharedEventsSheet.show(
        context,
        bloc: bloc,
        onOpen: (_, _, _) async {},
      ),
    );

    expect(find.text('Dinner'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: 'the last shared event and its ✕ end the list',
    );
  });

  testWidgets('the partner\'s Single events sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithEvents(tester);
    await openFrom(
      tester,
      (context) => PartnerSharedEventsSheet.show(
        context,
        bloc: bloc,
        partner: const PartnerLook(name: 'Maria'),
        onOpen: (_, _, _) async {},
      ),
    );

    expect(find.text('Night shift'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: 'the last of the partner\'s events ends the list',
    );
  });

  /// The Sharing page's bloc over a fake, listing one folder of each side.
  Future<ShareBloc> shareBlocWithFolders(WidgetTester tester) async {
    final service =
        FakeShareService(
            availability: const ShareReady(
              ShareAudience(id: 'pair-1', displayName: 'Maria', members: []),
            ),
          )
          ..shareOverview = const ShareOverview(
            folders: [
              MySharedFolder(
                id: 'f1',
                name: 'Trips',
                parentName: null,
                noteCount: 3,
              ),
            ],
            partnerFolders: [
              PartnerSharedFolder(id: 'p1', name: 'Recipes', noteCount: 40),
            ],
          );
    final bloc = ShareBloc(
      service: () async => service,
      calendarChanges: const Stream.empty(),
    );
    addTearDown(bloc.close);
    bloc.add(const ShareOpened());
    await tester.runAsync(
      () => bloc.stream.firstWhere((state) => state is ShareLoaded),
    );
    return bloc;
  }

  testWidgets('my Folders sheet clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithFolders(tester);
    await openFrom(
      tester,
      (context) => MySharedFoldersSheet.show(context, bloc: bloc),
    );

    expect(find.text('Trips'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: '"Share a folder" ends the list',
    );
  });

  testWidgets('the partner\'s Folders sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithFolders(tester);
    await openFrom(
      tester,
      (context) => PartnerSharedFoldersSheet.show(
        context,
        bloc: bloc,
        partnerName: 'Maria',
      ),
    );

    expect(find.text('Recipes'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: 'the last of the partner\'s folders ends the list',
    );
  });

  /// The Sharing page's bloc over a fake, the partner sharing one category
  /// of their own.
  Future<ShareBloc> shareBlocWithCategory(WidgetTester tester) async {
    final service =
        FakeShareService(
            availability: const ShareReady(
              ShareAudience(id: 'pair-1', displayName: 'Maria', members: []),
            ),
          )
          ..shareOverview = const ShareOverview(
            partnerCategories: [
              PartnerSharedCategory(
                category: CalendarCategory(
                  id: 'p-night',
                  name: 'Night shift',
                  colorValue: 0xFF3949AB,
                  iconKey: 'work',
                  sortOrder: 0,
                  isBuiltIn: false,
                  fromPartner: true,
                ),
                joinsMine: false,
                shown: true,
                eventCount: 18,
              ),
            ],
          );
    final bloc = ShareBloc(
      service: () async => service,
      calendarChanges: const Stream.empty(),
    );
    addTearDown(bloc.close);
    bloc.add(const ShareOpened());
    await tester.runAsync(
      () => bloc.stream.firstWhere((state) => state is ShareLoaded),
    );
    return bloc;
  }

  testWidgets('the partner\'s categories sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithCategory(tester);
    await openFrom(
      tester,
      (context) => SharedCategoriesSheet.show(
        context,
        bloc: bloc,
        partner: const PartnerLook(name: 'Maria'),
      ),
    );

    expect(find.text('Night shift'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: 'the last shared category and its switch end the list',
    );
  });

  testWidgets('one shared category\'s sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final bloc = await shareBlocWithCategory(tester);
    await openFrom(
      tester,
      (context) => SharedCategorySheet.show(
        context,
        bloc: bloc,
        categoryId: 'p-night',
        partner: const PartnerLook(name: 'Maria'),
      ),
    );

    expect(find.text('Night shift'), findsOneWidget);
    expect(
      scrollBottomPadding(tester),
      greaterThanOrEqualTo(navBar),
      reason: 'Add alert and the caption under it end the body',
    );
  });

  /// Opens the drill-down on a one-entry August list, the fixture all three
  /// mode variants below share.
  Future<void> openDayListSheet(WidgetTester tester) {
    return openFrom(
      tester,
      (context) => AgendaDayListSheet.show(
        context,
        AgendaDayList(
          title: 'Holidays',
          subtitle: '2 holidays',
          source: const AgendaDayListHolidaySource(),
          color: const Color(0xFFFFB300),
          entries: [
            AgendaDayListEntry(
              day: DateTime.utc(2026, 8, 15),
              icon: Icons.celebration_rounded,
              color: const Color(0xFFFFB300),
              title: 'Assumption of Mary',
              subtitle: 'Saturday, August 15',
            ),
          ],
        ),
        resolve: (_, _) => const [],
        appearance: const CalendarAppearance(),
        today: DateTime.utc(2026, 8, 1),
        windowStart: DateTime.utc(2026, 8, 1),
        windowEnd: DateTime.utc(2026, 8, 31),
      ),
    );
  }

  testWidgets('the agenda day list sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openDayListSheet(tester);

    expect(listBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the day list sheet clears the navigation bar in month mode', (
    tester,
  ) async {
    // Month mode is a `CustomScrollView`, so its clearance is a trailing
    // sliver rather than a list padding — a different code path, and the one
    // the rows under the mini calendar end on.
    sizeSurfaceWithNavBar(tester);
    await openDayListSheet(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.dayListModeMonth));
    await tester.pumpAndSettle();

    final spacer =
        tester
                .widgetList<SliverToBoxAdapter>(find.byType(SliverToBoxAdapter))
                .last
                .child
            as SizedBox;
    expect(spacer.height, greaterThanOrEqualTo(navBar));
  });

  testWidgets('the day list sheet clears the navigation bar in year mode', (
    tester,
  ) async {
    // Year mode is a `GridView` with its own padding; the last row of tiles is
    // what runs under the bar without it.
    sizeSurfaceWithNavBar(tester);
    await openDayListSheet(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.dayListModeYear));
    await tester.pumpAndSettle();

    final padding = tester
        .widget<GridView>(find.byType(GridView))
        .padding!
        .resolve(TextDirection.ltr)
        .bottom;
    expect(padding, greaterThanOrEqualTo(navBar));
  });

  testWidgets('the report\'s more-categories sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final day = DateTime.utc(2026, 3, 12);
    final event = CalendarEvent(
      id: 'e1',
      title: 'Party',
      categoryId: 'birthday',
      startDate: day,
      rule: const OneTimeRecurrence(),
    );
    await openFrom(
      tester,
      (context) => ReportMoreCategoriesSheet.show(
        context,
        groups: [
          ReportCategoryGroup(
            categoryId: 'birthday',
            count: 1,
            minutes: 0,
            missed: 0,
            rows: [ReportDatedRow(eventId: event.id, day: day)],
          ),
        ],
        events: {event.id: event},
        labels: ReportLabels(AppLocalizations.of(context)!),
        today: DateTime.utc(2026, 10, 30),
        spansMonths: false,
        use24Hour: true,
      ),
    );

    // A `CustomScrollView`, so its clearance is the sliver padding's.
    final padding = tester
        .widget<SliverPadding>(
          find.descendant(
            of: find.bySemanticsIdentifier(SemanticsIds.reportMoreList),
            matching: find.byType(SliverPadding),
          ),
        )
        .padding
        .resolve(TextDirection.ltr)
        .bottom;
    expect(padding, greaterThanOrEqualTo(navBar));
  });

  testWidgets('a sheet on a device without a navigation bar is unpadded', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1200);
    final day = DateTime.utc(2026, 8, 25);
    await openFrom(
      tester,
      (context) => EventDetailSheet.show(
        context,
        event: CalendarEvent(
          id: 'e1',
          title: 'Leg day',
          categoryId: 'gym',
          startDate: day,
          rule: const OneTimeRecurrence(),
        ),
        day: day,
      ),
    );

    expect(
      scrollBottomPadding(tester),
      24,
      reason:
          'the clearance is additive — with nothing to clear the sheet keeps '
          'exactly its designed padding',
    );
  });

  testWidgets('the colour picker sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => ColorPickerSheet.show(context));
    await tester.pumpAndSettle();

    // Since Tier 3 the actions are the header's and the body is a scroll
    // view: the clearance is on its padding, and the hex row — the last
    // thing in it — sits clear of the bar.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester.getRect(find.bySemanticsIdentifier(SemanticsIds.colorHex)).bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the hex row ran under the gesture bar',
    );
  });

  testWidgets('the colour picker sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, (context) => ColorPickerSheet.show(context));
    await tester.pumpAndSettle();

    final box = tester.getSize(find.byType(ColorPickerSheet));
    expect(box.height.isFinite, isTrue);
    expect(box.height, greaterThan(0));
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    final select = find.bySemanticsIdentifier(SemanticsIds.colorPickerSelect);
    expect(select, findsOneWidget);
    await tester.tap(select);
    await tester.pumpAndSettle();
    expect(find.byType(ColorPickerSheet), findsNothing);
  });

  testWidgets('the colour palette sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => ColorPaletteSheet.show(context));

    final padding = tester
        .widgetList<SliverPadding>(find.byType(SliverPadding))
        .last
        .padding
        .resolve(TextDirection.ltr)
        .bottom;
    expect(padding, greaterThanOrEqualTo(navBar));
    // Reset colors is the last row, and a sheet as tall as its rows ends
    // right under it: exactly what a nav bar eats.
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.paletteReset))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the Reset colors row ran under the gesture bar',
    );
  });

  testWidgets('the category editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => CategoryEditorSheet.show(context));

    // The Goal row is the last row since the profile sections (analytics
    // S3) and the sheet is clamp-tall: scrolled to its end, the row must
    // stop above what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.categoryEditorGoal))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the Goal row ran under the gesture bar',
    );
  });

  testWidgets('the category kind picker clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) =>
          CategoryKindSheet.show(context, selected: CategoryKind.workout),
    );

    // Custom is the last row, under the Other label.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(
            find.bySemanticsIdentifier(
              SemanticsIds.categoryKind(CategoryKind.custom.name),
            ),
          )
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the Custom row ran under the gesture bar',
    );
  });

  testWidgets('the category goal sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CategoryGoalSheet.show(
        context,
        initial: const ReportTarget(
          kind: TargetKind.atLeast,
          value: 3,
          period: TargetPeriod.week,
        ),
        primary: ReportMeasure.attendance,
        presets: const [TargetPreset(TargetKind.atLeast, TargetPeriod.week)],
      ),
    );

    // Content-tall, Remove goal last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.categoryGoalRemove))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'Remove goal ran under the gesture bar',
    );
  });

  testWidgets('the checks\' number sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarCheckNumberSheet.show(
        context,
        initial: const CheckNumber(
          key: 'minutes',
          use: CheckNumberUse.timesAtLeast,
          threshold: 30,
        ),
        categoryIds: const {},
        contains: '',
        input: CheckReportInput(
          events: const [],
          today: DateTime.utc(2026, 12, 4),
          weekStart: CalendarWeekStart.monday,
        ),
      ),
    );

    // Content-tall, the threshold last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.checkNumberMore))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the threshold ran under the gesture bar',
    );
  });

  testWidgets('the checks\' rule sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarCheckRuleSheet.show(
        context,
        initial: const CheckRule(target: 5),
        period: TargetPeriod.week,
        canRemove: true,
        input: CheckReportInput(
          events: const [],
          today: DateTime.utc(2026, 12, 4),
          weekStart: CalendarWeekStart.monday,
        ),
      ),
    );

    // Content-tall, Remove rule last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.checkRuleRemove))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'Remove rule ran under the gesture bar',
    );
  });

  testWidgets('the checks\' notice sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarCheckNoticeSheet.show(
        context,
        result: const CheckNotice(),
        reminder: const CheckNotice(),
        resultSet: false,
        reminderSet: false,
        period: TargetPeriod.week,
        weekStart: CalendarWeekStart.monday,
        canRemind: true,
        held: false,
        waits: false,
      ),
    );

    // Content-tall, the read-back last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.checkNoticeReadBack))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the read-back ran under the gesture bar',
    );
  });

  testWidgets('the checks\' length sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarCheckLengthSheet.show(
        context,
        form: CheckLengthForm.every,
        count: 2,
        unit: TargetPeriod.week,
        today: DateTime.utc(2026, 12, 11),
        weekStart: DateTime.monday,
      ),
    );

    // Content-tall, the read-back last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.checkLengthReadBack))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the read-back ran under the gesture bar',
    );
  });

  testWidgets('a check\'s period sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    const rule = CheckRule(target: 3);
    const result = CheckRuleResult(
      rule: rule,
      value: 1,
      target: 3,
      state: CheckRuleState.unsatisfied,
    );
    final period = CheckPeriodResult(
      start: DateTime.utc(2026, 11, 30),
      end: DateTime.utc(2026, 12, 6),
      state: CheckPeriodState.missed,
      running: false,
      rules: const [result],
      fraction: result.fraction,
    );
    final states = CheckPeriodStates();
    addTearDown(states.close);
    states.set(
      CheckDetailShown(
        check: CalendarCheck(
          id: 'c',
          rules: const [rule],
          createdAt: DateTime.utc(2026),
        ),
        kind: TargetPeriod.week,
        today: DateTime.utc(2026, 12, 9),
        appearance: const CalendarAppearance(),
        hapticFeedback: false,
        categoriesRevision: 0,
        evidence: CheckEvidence(
          period: period,
          rules: [
            CheckRuleEvidence(
              result: result,
              rows: [
                CheckEvidenceRow(
                  day: DateTime.utc(2026, 12, 2),
                  eventId: 'e1',
                  title: 'Gym',
                  added: 1,
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await openFrom(
      tester,
      (context) => CalendarCheckPeriodSheet.show(
        context,
        states: states,
        period: period,
        kind: TargetPeriod.week,
        eventOf: (_) => null,
        onLeaveOut: (_) async => CheckLeaveOutOutcome.written,
        onOpenEvent: (_, _) {},
      ),
    );

    // A `CustomScrollView`, so its clearance is the sliver padding's; the
    // body drew, so the padding is the one under its rows.
    expect(
      find.bySemanticsIdentifier(SemanticsIds.checkPeriodExclude),
      findsOneWidget,
    );
    final padding = tester
        .widget<SliverPadding>(
          find.descendant(
            of: find.byType(CalendarCheckPeriodSheet),
            matching: find.byType(SliverPadding),
          ),
        )
        .padding
        .resolve(TextDirection.ltr)
        .bottom;
    expect(padding, greaterThanOrEqualTo(navBar));
  });

  testWidgets('the category delete sheet clears the navigation bar', (
    tester,
  ) async {
    CategoryService.reset();
    addTearDown(CategoryService.reset);
    final service = await CategoryService.forTesting(db);
    final dentist = await service.create(
      name: 'Dentist',
      colorValue: 0xFF00AAFF,
      iconKey: 'event',
    );
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CategoryDeleteSheet.show(context, category: dentist),
    );

    // The consequences caption is the last thing, and a sheet as tall as its
    // rows ends right under it: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(
            find.descendant(
              of: find.byType(CategoryDeleteSheet),
              matching: find.byType(FormCaptionSlot),
            ),
          )
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the caption ran under the gesture bar',
    );
  });

  testWidgets('the category editor sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    // The regression: with the clearance on the whole body, the Column's
    // height went to zero here and the sheet rendered as a blank rectangle
    // that swallowed every tap. The clearance belongs on the scroll view,
    // which can simply become scrollable instead.
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, (context) => CategoryEditorSheet.show(context));

    final box = tester.getSize(find.byType(CategoryEditorSheet));
    expect(box.height.isFinite, isTrue);
    expect(box.height, greaterThan(0));

    final body = tester.getSize(
      find
          .descendant(
            of: find.byType(CategoryEditorSheet),
            matching: find.byType(Column),
          )
          .first,
    );
    expect(
      body.height,
      box.height,
      reason: 'the body was shortened by the inset instead of the scrollable',
    );

    // Present *and* reachable: a `RenderErrorBox` is also "present".
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryEditorSheet), findsNothing);
  });

  testWidgets('the event template editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => EventTemplateEditorSheet.show(context));

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the event template editor sheet keeps its header when the '
      'keyboard is taller than the sheet', (tester) async {
    // A blank form opens with its name focused, so this is the state it opens
    // in on a short screen. The form sheet's box is a fixed share of the
    // screen: the inset has to go on the scroll view or the body is nothing.
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, (context) => EventTemplateEditorSheet.show(context));

    final box = tester.getSize(find.byType(EventTemplateEditorSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));

    // Present *and* reachable: a `RenderErrorBox` is also "present".
    expect(
      find.bySemanticsIdentifier(SemanticsIds.templateSave),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.templateClose));
    await tester.pumpAndSettle();
    expect(find.byType(EventTemplateEditorSheet), findsNothing);
  });

  testWidgets('the digest editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => DigestEditorSheet.show(context));

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the digest editor sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    // Typing its name on a short screen: the form sheet's box is a fixed
    // share of the screen, so the inset goes on the scroll view.
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, (context) => DigestEditorSheet.show(context));

    final box = tester.getSize(find.byType(DigestEditorSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.digestSheetSave),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.digestSheetClose));
    await tester.pumpAndSettle();
    expect(find.byType(DigestEditorSheet), findsNothing);
  });

  Future<void> openGenerator(
    BuildContext context, {
    List<CustomMarkdownShortcut> barShortcuts = const [],
  }) => GeneratorSheet.show(
    context,
    initial: GeneratorConfig.fresh,
    maxLines: 100,
    appDateFormat: 'yyyy-MM-dd',
    counters: const [],
    readCounter: (_) async => null,
    onDraft: (_) {},
    barShortcuts: barShortcuts,
  );

  testWidgets('the Generator\'s markdown bar carries the clearance under the '
      'strip', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => openGenerator(
        context,
        barShortcuts: DefaultMarkdownShortcuts.shortcuts,
      ),
    );
    final atRest = scrollBottomPadding(tester);
    final bar = find.bySemanticsIdentifier(SemanticsIds.generatorBar);
    expect(bar, findsNothing);
    await tester.showKeyboard(find.byType(TextField).first);
    for (final keyboard in [0.0, 300.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(scrollBottomPadding(tester), atRest - navBar);
      expect(
        tester.getRect(find.byType(MarkdownBar)).bottom,
        surface.height - (keyboard == 0 ? navBar : keyboard),
      );
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    expect(scrollBottomPadding(tester), atRest);
  });

  testWidgets('the Generator clears the navigation bar with its scroll view, '
      'and with the strip while that stands under it', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openGenerator);
    final atRest = scrollBottomPadding(tester);
    expect(atRest, greaterThanOrEqualTo(navBar));

    // Focus without an inset: a hardware keyboard, or a phone's between its
    // two states.
    final chip = find.bySemanticsIdentifier(
      SemanticsIds.generatorMarker('task'),
    );
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(scrollBottomPadding(tester), atRest - navBar);
    expect(tester.getRect(chip).bottom, surface.height - navBar);

    // The keyboard covers the bar, so the taller of the two is cleared.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(chip).bottom, surface.height - 300);

    tester.view.resetViewInsets();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(chip, findsNothing);
    expect(scrollBottomPadding(tester), atRest);
  });

  testWidgets('the Generator keeps its header when the keyboard is taller '
      'than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openGenerator);

    final box = tester.getSize(find.byType(GeneratorSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));

    // No room for the strip: it stays away, and the scroll view keeps the
    // clearance.
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsIdentifier(SemanticsIds.generatorMarker('task')),
      findsNothing,
    );
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.generatorClose));
    await tester.pumpAndSettle();
    expect(find.byType(GeneratorSheet), findsNothing);
  });

  Future<CalendarLinkSheetResult?> openLinkSheet(BuildContext context) =>
      CalendarLinkSheet.show(
        context,
        links: CalendarViewLinks.none,
        filters: (
          grid: const CalendarGridFilters(),
          overview: const CalendarGridFilters(),
          overviewLegacy: const <String>{},
          report: const <String>{},
        ),
        categoriesReady: () async {},
      );

  testWidgets('the link sheet clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openLinkSheet);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the link sheet keeps its header when the keyboard is taller '
      'than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openLinkSheet);

    final box = tester.getSize(find.byType(CalendarLinkSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.linkSheetSave),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.linkSheetClose));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarLinkSheet), findsNothing);
  });

  Future<CalendarCheckEditorResult?> openCheckEditor(BuildContext context) =>
      CalendarCheckEditorSheet.show(
        context,
        initial: null,
        input: CheckReportInput(
          events: const [],
          today: DateTime.utc(2026, 12, 4),
          weekStart: CalendarWeekStart.monday,
        ),
        appearance: const CalendarAppearance(),
      );

  testWidgets('the check editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openCheckEditor);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the check editor sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openCheckEditor);

    final box = tester.getSize(find.byType(CalendarCheckEditorSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.checkEditorSave),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.checkEditorClose));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarCheckEditorSheet), findsNothing);
  });

  Future<SavedChart?> openChartSetup(
    BuildContext context, {
    bool average = false,
  }) => ChartSetupSheet.show(
    context,
    initial: SavedChart(
      id: 'c',
      name: 'Weight',
      source: const NotesChartSource(noteIds: ['a']),
      average: average,
      series: const [ChartSeries(name: 'Weight', key: 'kg')],
      createdAt: DateTime(2026, 12, 1),
    ),
    resolveNotes: (ids) async => [
      for (final id in ids) ChartNoteEntry(id: id, title: 'Log'),
    ],
    pickNote: (_) async => null,
    readPreview: (_, _) async => const ChartPreviewFound(),
    countDates: (_) async => const {},
    calendarAppearance: () async => const CalendarAppearance(),
  );

  Future<({String? dates})?> openChartDates(BuildContext context) =>
      ChartDatesSheet.show(
        context,
        dates: 'dd-MM-yyyy',
        counts: Future.value(const {}),
        today: DateTime(2026, 12, 14),
      );

  testWidgets('a chart\'s Dates sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openChartDates);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('a chart\'s Dates sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openChartDates);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.chartDatesDone),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartDatesClose));
    await tester.pumpAndSettle();
    expect(find.byType(ChartDatesSheet), findsNothing);
  });

  Future<ChartSpan?> openChartTimeframe(BuildContext context) =>
      ChartTimeframeSheet.show(
        context,
        initial: ChartSpan(
          firstDay: chartDayOfDate(DateTime(2026, 12)),
          lastDay: chartDayOfDate(DateTime(2026, 12, 31)),
        ),
        appearance: const CalendarAppearance(),
        today: DateTime(2026, 12, 14),
      );

  testWidgets('a chart\'s Timeframe sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openChartTimeframe);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('a chart\'s Timeframe sheet keeps its header when the keyboard '
      'is taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openChartTimeframe);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.chartTimeframeDone),
      findsOneWidget,
    );
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.chartTimeframeClose),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChartTimeframeSheet), findsNothing);
  });

  testWidgets('the chart setup sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openChartSetup);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the chart setup sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openChartSetup);

    final box = tester.getSize(find.byType(ChartSetupSheet));
    expect(box.height, surface.height * 0.92);
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    expect(
      find.bySemanticsIdentifier(SemanticsIds.chartSetupSave),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartSetupClose));
    await tester.pumpAndSettle();
    expect(find.byType(ChartSetupSheet), findsNothing);
  });

  /// The row of the open chart setup the trend's days are typed in.
  Finder chartDaysRow() => find.ancestor(
    of: find.bySemanticsIdentifier(SemanticsIds.chartSetupAverageDays),
    matching: find.byType(FormStepperRow),
  );

  testWidgets('the chart setup\'s trend days stand above the keyboard they '
      'raise, and the form back over the bar when it goes', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => openChartSetup(context, average: true));
    // Taller than what is left under the row, so it has to move.
    const keyboard = 800.0;
    expect(
      tester.getRect(chartDaysRow()).bottom,
      greaterThan(surface.height - keyboard),
    );
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.chartSetupAverageDays),
    );
    // The focus lands a frame before the first inset, which then grows and
    // shrinks over several, as a phone's keyboard does.
    await tester.pump();
    for (final inset in [200.0, 400.0, 600.0, keyboard]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(keyboard));
    expect(
      tester.getRect(chartDaysRow()).bottom,
      lessThanOrEqualTo(surface.height - keyboard),
    );

    for (final inset in [600.0, 400.0, 200.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(scrollBottomPadding(tester), lessThan(keyboard));
    expect(
      tester.getRect(chartDaysRow()).bottom,
      lessThanOrEqualTo(surface.height - navBar),
    );
  });

  testWidgets('the chart setup\'s trend days focused under a keyboard that is '
      'already up come out above it', (tester) async {
    sizeSurfaceWithNavBar(tester);
    const keyboard = 800.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await openFrom(tester, (context) => openChartSetup(context, average: true));
    expect(
      tester.getRect(chartDaysRow()).bottom,
      greaterThan(surface.height - keyboard),
    );
    // Focused with no tap, as a screen reader does: no inset changes after
    // it, so the focus alone has to bring the row up.
    tester
        .widget<EditableText>(
          find.descendant(
            of: chartDaysRow(),
            matching: find.byType(EditableText),
          ),
        )
        .focusNode
        .requestFocus();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(chartDaysRow()).bottom,
      lessThanOrEqualTo(surface.height - keyboard),
    );
  });

  testWidgets('a chart value\'s sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => ChartValueSheet.show(
        context,
        initial: const ChartSeries(name: 'Weight', key: 'kg'),
        source: const NotesChartSource(noteIds: ['a']),
        readPreview: (_, _) async => const ChartPreviewFound(),
      ),
    );

    // Content-tall, the colours last: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.chartValueColour(0)))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
    );
  });

  Future<ChartReferenceLine?> openChartLine(BuildContext context) =>
      ChartLineSheet.show(
        context,
        initial: const ChartReferenceLine(name: 'Start', at: 95),
      );

  testWidgets('a reference line\'s sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openChartLine);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.chartLineNumber))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
    );
  });

  testWidgets('a reference line\'s sheet stands above the keyboard, and back '
      'down when it goes', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, openChartLine);
    final number = find.bySemanticsIdentifier(SemanticsIds.chartLineNumber);
    final rest = tester.getRect(number);

    const keyboard = 300.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(number).bottom,
      lessThanOrEqualTo(surface.height - keyboard),
    );
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.getRect(number), rest);
  });

  testWidgets('a reference line\'s sheet keeps its header when the keyboard '
      'is taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(tester, openChartLine);

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartLineClose));
    await tester.pumpAndSettle();
    expect(find.byType(ChartLineSheet), findsNothing);
  });

  testWidgets('the event editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => EventEditorSheet.show(
        context,
        defaultDate: DateTime.utc(2026, 8, 20),
      ),
    );

    // The markdown bar only docks while the description has focus, so with the
    // form idle the clearance is the scroll view's job.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the repeat sheet clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => EventRepeatSheet.show(
        context,
        draft: const EventRepeatDraft(
          recurring: true,
          kind: RepeatKind.weekly,
          weekdays: {1},
        ),
        startDate: DateTime.utc(2026, 8, 20),
        appearance: const CalendarAppearance(),
      ),
    );

    // The retroactive switch is the last row in the sheet, and exactly what a
    // nav bar eats on a phone where the weekly state fills the screen.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the icon and colour sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => EventLookSheet.show(
        context,
        draft: const EventLookDraft(),
        category: CalendarCategories.resolve('gym'),
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the vocabulary term sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    final draft = VocabularyDraftController(lines: const [';; Legs', 'Squat']);
    addTearDown(draft.dispose);
    await openFrom(
      tester,
      (context) => VocabularyTermSheet.show(
        context,
        draft: draft,
        termKey: draft.entries.last.key,
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the vocabulary term sheet clears the keyboard and keeps its '
      'header', (tester) async {
    // Its two fields raise the keyboard, which covers the navigation bar.
    sizeSurfaceWithTallKeyboard(tester, inset: 300);
    final draft = VocabularyDraftController(lines: const [';; Legs', 'Squat']);
    addTearDown(draft.dispose);
    await openFrom(
      tester,
      (context) => VocabularyTermSheet.show(
        context,
        draft: draft,
        termKey: draft.entries.last.key,
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(300));
    final cancel = find.bySemanticsIdentifier(
      SemanticsIds.vocabularyTermCancel,
    );
    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.byType(VocabularyTermSheet), findsNothing);
  });

  testWidgets('the alert editor sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => AlertEditorSheet.show(
        context,
        alert: const EventAlert(id: 'a1', eventId: 'e1', offsetMinutes: 10),
        event: CalendarEvent(
          id: 'e1',
          title: 'Leg day',
          categoryId: 'gym',
          startDate: DateTime.utc(2026, 9, 20),
          rule: const OneTimeRecurrence(),
          time: const EventTime(startMinute: 18 * 60),
        ),
      ),
    );

    // The Remove alert row is the last thing in the scroll view, and it is
    // exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the custom alert offset sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => AlertOffsetSheet.show(
        context,
        initial: 45,
        allDay: false,
        readBack: (stored) => '$stored min before',
      ),
    );

    // Two rows and a line of text: it never scrolls, which is exactly the
    // shape that forgets the clearance, and the read-back is the last thing
    // in it. The sheet also lays the line out unseen to hold its height; the
    // one on screen is the last in the tree.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester.getRect(find.text('45 min before').last).bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the read-back ran under the gesture bar',
    );
  });

  testWidgets('the quick-alarm sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) =>
          QuickAlarmSheet.show(context, day: DateTime.utc(2026, 9, 23)),
    );

    // The remove-after switch is the last row, and a sheet as tall as its
    // rows ends right under it: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(
            find.bySemanticsIdentifier(SemanticsIds.quickAlarmRemoveAfter),
          )
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the remove-after switch ran under the gesture bar',
    );
  });

  testWidgets('the time pad clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => TimePadSheet.pick(
        context,
        initialMinute: 9 * 60,
        title: 'Start time',
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.timePadHalfPast))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the bottom row of keys ran under the gesture bar',
    );
  });

  testWidgets('the alarm sound sheet clears the navigation bar', (
    tester,
  ) async {
    // Short enough that it never scrolls, which is exactly the shape that
    // forgets the clearance: the last radio row sits on the bottom edge.
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => AlertSoundSheet.show(context, value: '', allowInherit: true),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the event description sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => EventDescriptionSheet.show(
        context,
        initialText: '',
        heading: 'Leg day',
        limit: 2000,
        grandfatheredLength: 0,
      ),
    );

    // This sheet's bar is permanently docked, so the clearance rides the bar
    // rather than a scrollable — and the body must keep the sheet's full box.
    final box = tester.getSize(find.byType(EventDescriptionSheet));
    final body = tester.getSize(
      find
          .descendant(
            of: find.byType(EventDescriptionSheet),
            matching: find.byType(Column),
          )
          .first,
    );
    expect(
      body.height,
      box.height,
      reason: 'the body was shortened by the inset instead of the footer',
    );
    expect(
      tester.getRect(find.byType(ModernEditorWrapper)).bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the editor and the bar below it ran under the gesture bar',
    );
  });

  testWidgets('the date picker sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarDatePickerSheet.pickSingle(
        context,
        initialDate: DateTime.utc(2026, 8, 20),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        appearance: const CalendarAppearance(),
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the filter sheet clears the navigation bar', (tester) async {
    // The sheet resolves the saved filters before its route opens; bound to
    // this test's in-memory database so that read lands.
    FilterPresetService.reset();
    addTearDown(FilterPresetService.reset);
    await FilterPresetService.forTesting(db);
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) =>
          CalendarFilterSheet.show(context, filters: CalendarGridFilters.none),
    );

    // Reset filters is the last row in the scroll view, and exactly what a
    // nav bar eats on a phone where the twelve rows fill the sheet.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the agenda filters sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => AgendaFiltersSheet.show(
        context,
        filters: const UpcomingAgendaFilters(),
      ),
    );

    // Reset filters is the last of eleven rows, and on a 390-tall phone the
    // navigation bar is exactly what the sheet's top level scrolls by.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the saved filters sheet clears the navigation bar', (
    tester,
  ) async {
    // The sheet resolves the preset service in its initState; bound to this
    // test's in-memory database so the rows can fill in.
    FilterPresetService.reset();
    addTearDown(FilterPresetService.reset);
    final presets = await FilterPresetService.forTesting(db);
    await presets.create(
      name: 'Training',
      filters: const CalendarGridFilters(trackedOnly: true),
    );
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) =>
          FilterPresetSheet.show(context, current: CalendarGridFilters.none),
    );

    // The save row is the last thing in the list, and short lists never
    // scroll — exactly the shape that forgets the clearance.
    expect(reorderableBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the filter check-list sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => FilterCheckListSheet.show(
        context,
        title: 'Priority',
        items: const [
          FilterCheckItem(
            id: '1',
            icon: Icons.keyboard_double_arrow_up_rounded,
            label: 'Highest',
          ),
          FilterCheckItem(
            id: '5',
            icon: Icons.keyboard_double_arrow_down_rounded,
            label: 'Lowest',
          ),
        ],
        selected: const {},
      ),
    );

    // Short enough that it never scrolls, which is exactly the shape that
    // forgets the clearance: the last check row sits on the bottom edge.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  /// Three categories, so the picker has rows to run under the bar.
  void seedCategories() {
    CalendarCategories.updateCache([
      for (var i = 0; i < 3; i++)
        CalendarCategory(
          id: 'c$i',
          name: 'Cat$i',
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: i,
          isBuiltIn: false,
        ),
    ]);
    addTearDown(() => CalendarCategories.updateCache(const []));
  }

  testWidgets('the category picker clears the navigation bar in multi mode', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    seedCategories();
    await openFrom(
      tester,
      (context) => CategoryPickerSheet.pickMulti(context, selected: const {}),
    );

    // The Create category row is the last thing in the scroll view.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the category picker clears the navigation bar in single mode', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    seedCategories();
    await openFrom(
      tester,
      (context) => CategoryPickerSheet.pickSingle(context, selectedId: 'c0'),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the date picker sheet clears the navigation bar in multi mode', (
    tester,
  ) async {
    // Multi mode ends in a fixed footer (the repeat action) below the views,
    // so the clearance moves onto that row — same split the colour picker
    // uses.
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarDatePickerSheet.pickMulti(
        context,
        initialSelection: {DateTime.utc(2026, 8, 20)},
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        appearance: const CalendarAppearance(),
      ),
    );

    expect(
      tester.getRect(find.text('Repeat the picked dates…')).bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the picker footer ran under the gesture bar',
    );
  });

  testWidgets('the one-or-several date picker clears the navigation bar in '
      'both states', (tester) async {
    // One date has no footer, so the grid's scroll view owns the bottom
    // edge; Several dates ends in the repeat footer, which takes it over.
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarDatePickerSheet.pickOneOrSeveral(
        context,
        initialDate: DateTime.utc(2026, 8, 20),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        appearance: const CalendarAppearance(),
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));

    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.datePickerCount('several')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Repeat the picked dates…')).bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the picker footer ran under the gesture bar',
    );
  });

  testWidgets('the date picker sheet clears the navigation bar in range mode', (
    tester,
  ) async {
    // Range mode has no footer, so whichever view is up owns the bottom
    // edge: the month grid's scroll view, then the year view's tile grid.
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => CalendarDatePickerSheet.pickRange(
        context,
        initialRange: (
          start: DateTime.utc(2026, 8, 20),
          end: DateTime.utc(2026, 9, 5),
        ),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        appearance: const CalendarAppearance(),
      ),
    );

    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect(
      grid.padding!.resolve(TextDirection.ltr).bottom,
      greaterThanOrEqualTo(navBar),
      reason: 'the year tiles ran under the gesture bar',
    );
  });

  testWidgets('the month/year picker clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => MonthYearPickerSheet.show(
        context,
        initialDate: DateTime.utc(2026, 8, 20),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        accent: Colors.blue,
      ),
    );

    // The "Type the date" row is the last thing in the scroll view, and the
    // sheet is short enough never to scroll — the shape that forgets the
    // clearance. The route no longer pads itself by the keyboard inset.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the month/year picker keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(
      tester,
      (context) => MonthYearPickerSheet.show(
        context,
        initialDate: DateTime.utc(2026, 8, 20),
        firstDate: CalendarBounds.earliest,
        lastDate: CalendarBounds.latest,
        accent: Colors.blue,
      ),
    );

    // Typed mode raises the keyboard; the clearance on the scroll view
    // must leave the header where it was, not shrink the sheet to nothing.
    expect(
      find.bySemanticsIdentifier(SemanticsIds.monthYearApply),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.monthYearClose));
    await tester.pumpAndSettle();
    expect(find.byType(MonthYearPickerSheet), findsNothing);
  });

  testWidgets('the template picker clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(tester, (context) => EventTemplatePickerSheet.show(context));

    // The blank-event row is the last thing in the scroll view, and with no
    // templates the sheet is three rows tall and never scrolls.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('the icon picker clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => IconPickerSheet.show(context, tint: Colors.blue),
    );

    // The grid is the scrollable; the search group is pinned above it and
    // must not be part of what scrolls.
    expect(listBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester.getRect(find.byType(ListView)).top,
      greaterThanOrEqualTo(
        tester
            .getRect(find.bySemanticsIdentifier(SemanticsIds.iconPickSearch))
            .bottom,
      ),
    );
  });

  testWidgets('the icon picker keeps its header when the keyboard is taller '
      'than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFrom(
      tester,
      (context) => IconPickerSheet.show(context, tint: Colors.blue),
    );

    // The search field raises the keyboard; the clearance on the grid must
    // leave the header and the pinned search group where they were.
    expect(
      find.bySemanticsIdentifier(SemanticsIds.iconPickSearch),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.iconPickClose));
    await tester.pumpAndSettle();
    expect(find.byType(IconPickerSheet), findsNothing);
  });

  Future<void> openFastingSchedule(WidgetTester tester) => openFrom(
    tester,
    (context) => FastingScheduleSheet.show(
      context,
      initialSchedule: const FastingSchedule(),
      appearance: const CalendarAppearance(),
      onChanged: (_) {},
    ),
  );

  testWidgets('the fasting schedule sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFastingSchedule(tester);

    // The Extra fast days row is the last row of a sheet as tall as its
    // rows, which ends right under it: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.fastingExtraDays))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the last row ran under the gesture bar',
    );
  });

  testWidgets('the fasting schedule sheet keeps its header when the keyboard '
      'is taller than the sheet', (tester) async {
    // The sheet is clamped at a fraction of the screen, so the inset has to
    // ride the scroll view's padding or the body is nothing.
    sizeSurfaceWithTallKeyboard(tester);
    await openFastingSchedule(tester);

    final box = tester.getSize(find.byType(FastingScheduleSheet));
    expect(box.height.isFinite, isTrue);
    expect(box.height, greaterThan(0));
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    final body = tester.getSize(
      find
          .descendant(
            of: find.byType(FastingScheduleSheet),
            matching: find.byType(Column),
          )
          .first,
    );
    expect(
      body.height,
      box.height,
      reason: 'the body was shortened by the inset instead of the scrollable',
    );

    // Present *and* reachable: a `RenderErrorBox` is also "present".
    final close = find.bySemanticsIdentifier(SemanticsIds.fastingScheduleClose);
    expect(close, findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byType(FastingScheduleSheet), findsNothing);
  });

  Future<void> openFastingStyle(WidgetTester tester) => openFrom(
    tester,
    (context) => FastingStyleSheet.show(
      context,
      tradition: FastingTradition.orthodox,
      initialStyle: const FastingTraditionStyle(),
      onChanged: (_) {},
    ),
  );

  testWidgets('the fasting style sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFastingStyle(tester);

    // The Description row is the last row of a sheet as tall as its rows,
    // which ends right under it: exactly what a nav bar eats.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(
            find.bySemanticsIdentifier(SemanticsIds.fastingStyleDescription),
          )
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the last row ran under the gesture bar',
    );
  });

  testWidgets('the fasting style sheet keeps its header when the keyboard is '
      'taller than the sheet', (tester) async {
    sizeSurfaceWithTallKeyboard(tester);
    await openFastingStyle(tester);

    final box = tester.getSize(find.byType(FastingStyleSheet));
    expect(box.height.isFinite, isTrue);
    expect(box.height, greaterThan(0));
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    final body = tester.getSize(
      find
          .descendant(
            of: find.byType(FastingStyleSheet),
            matching: find.byType(Column),
          )
          .first,
    );
    expect(
      body.height,
      box.height,
      reason: 'the body was shortened by the inset instead of the scrollable',
    );

    // Present *and* reachable: a `RenderErrorBox` is also "present".
    final close = find.bySemanticsIdentifier(SemanticsIds.fastingStyleClose);
    expect(close, findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byType(FastingStyleSheet), findsNothing);
  });

  testWidgets('the overview options sheet clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => OverviewOptionsSheet.show(
        context,
        initial: OverviewListOptions.defaults,
        mode: AgendaDayListMode.list,
        onChanged: (_) {},
      ),
    );

    // Fasting is the last row of a sheet as tall as its rows.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
    expect(
      tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.overviewShowFasting))
          .bottom,
      lessThanOrEqualTo(surface.height - navBar),
      reason: 'the last row ran under the gesture bar',
    );
  });

  testWidgets('the overview saved views sheet clears the navigation bar', (
    tester,
  ) async {
    // The sheet resolves the view service in its initState; bound to this
    // test's in-memory database so the rows can fill in.
    OverviewViewService.reset();
    addTearDown(OverviewViewService.reset);
    final views = await OverviewViewService.forTesting(db);
    await views.create(
      name: 'Last year',
      period: const OverviewYearPeriod(2025),
      options: OverviewListOptions.defaults,
      categoryIds: const {},
    );
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => OverviewViewSheet.show(
        context,
        current: const OverviewView(
          id: '',
          name: '',
          period: OverviewRollingPeriod(OverviewRollingPreset.last90Days),
        ),
        today: DateTime(2026, 10, 14),
        weekStart: CalendarWeekStart.monday,
        onApply: (_) {},
      ),
    );

    // The save row is the last thing in a short list that never scrolls.
    expect(reorderableBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  group('the removed holidays sheet', () {
    late PublicHolidayService holidays;

    setUp(() async {
      // Warmed here, in the real async zone, and given one row: the service
      // has no in-memory binding, it opens the file-backed database, and
      // that open never completes under a test body's `FakeAsync`.
      holidays = await PublicHolidayService.getInstance();
      await holidays.importData([
        {
          'dateMs': DateTime.utc(2026, 12, 25).millisecondsSinceEpoch,
          'nameKey': PublicHoliday.christmasDay.name,
          'profile': 'germany',
          'customLabel': null,
          'suppressed': true,
        },
      ]);
    });

    tearDown(PublicHolidayService.reset);

    /// The sheet reads its rows from the database's background isolate, a
    /// round trip the fake-async zone never completes: the open stops before
    /// the spinner and the read is drained in short slices of the real
    /// event loop, on a fake-clock tap, never a tap inside `runAsync`.
    Future<void> openRemovedHolidays(WidgetTester tester) async {
      await openFrom(
        tester,
        (context) => RemovedHolidaysSheet.show(context, holidays),
        settle: false,
      );
      for (var i = 0; i < 50; i++) {
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
    }

    testWidgets('clears the navigation bar', (tester) async {
      sizeSurfaceWithNavBar(tester);
      await openRemovedHolidays(tester);

      // The one row is the last thing in the sheet, and a sheet as tall as
      // its rows ends right under it: exactly what a nav bar eats.
      final restore = find.bySemanticsIdentifier(
        SemanticsIds.holidayRestoreButton(
          PublicHoliday.christmasDay.name,
          DateTime.utc(2026, 12, 25),
        ),
      );
      expect(restore, findsOneWidget);
      expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
      expect(
        tester.getRect(restore).bottom,
        lessThanOrEqualTo(surface.height - navBar),
        reason: 'the holiday row ran under the gesture bar',
      );
    });

    testWidgets('keeps its box finite when the keyboard is taller than the '
        'sheet', (tester) async {
      sizeSurfaceWithTallKeyboard(tester);
      await openRemovedHolidays(tester);

      final box = tester.getSize(find.byType(RemovedHolidaysSheet));
      expect(box.height.isFinite, isTrue);
      expect(box.height, greaterThan(0));
      expect(scrollBottomPadding(tester), greaterThanOrEqualTo(1180));
    });

    // Of every body that ends on `FormMetrics.bodyBottom`, which the Mac has
    // a value of its own for.
    testWidgets('ends 24 under its last row', (tester) async {
      await openRemovedHolidays(tester);
      expect(scrollBottomPadding(tester), 24);
    });

    testWidgets('ends 16 under it on the Mac', (tester) async {
      await openRemovedHolidays(tester);
      expect(scrollBottomPadding(tester), 16);
      expect(
        tester.getRect(find.bySemanticsIdentifier(SemanticsIds.panel)).bottom -
            tester.getRect(find.byType(FormRowGroup)).bottom,
        16,
      );
    }, variant: const MacLayoutVariant());
  });

  testWidgets('the bar switcher clears the navigation bar', (tester) async {
    sizeSurfaceWithNavBar(tester);
    GetIt.I.registerSingleton<MarkdownBarService>(
      await MarkdownBarService.getInstance(),
    );
    addTearDown(GetIt.I.unregister<MarkdownBarService>);
    await openFrom(
      tester,
      (context) => BarSwitcherSheet.show(
        context,
        currentProfileId: MarkdownBarProfile.defaultProfileId,
      ),
    );

    // The body gives way to the keyboard so the search field stays above
    // it; the system inset is the list's, and the last profile is what sat
    // under the bar without it (found 2026-10-01, the fifth round).
    expect(listBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });

  testWidgets('on the Mac the bar switcher has no handle bar', (tester) async {
    GetIt.I.registerSingleton<MarkdownBarService>(
      await MarkdownBarService.getInstance(),
    );
    addTearDown(GetIt.I.unregister<MarkdownBarService>);
    await openFrom(
      tester,
      (context) => BarSwitcherSheet.show(
        context,
        currentProfileId: MarkdownBarProfile.defaultProfileId,
      ),
    );

    // The handle's strip is 20 tall; without it the title stands on its own
    // 8 of padding.
    expect(
      tester.getTopLeft(find.text('Select Markdown Bar')).dy -
          tester
              .getTopLeft(find.bySemanticsIdentifier(SemanticsIds.panel))
              .dy,
      inInclusiveRange(8, 16),
    );
  }, variant: const MacLayoutVariant());

  testWidgets('the bar switcher does not count the navigation bar twice once '
      'the keyboard covers it', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    GetIt.I.registerSingleton<MarkdownBarService>(
      await MarkdownBarService.getInstance(),
    );
    addTearDown(GetIt.I.unregister<MarkdownBarService>);
    await openFrom(
      tester,
      (context) => BarSwitcherSheet.show(
        context,
        currentProfileId: MarkdownBarProfile.defaultProfileId,
      ),
    );

    expect(listBottomPadding(tester), 0);
    expect(
      tester.getRect(find.byType(ListView)).bottom,
      lessThanOrEqualTo(surface.height - 300),
      reason: 'the list ends where the keyboard begins',
    );
  });

  group('the pairing sheet', () {
    late PairingBloc pairing;

    setUp(() {
      pairing = PairingBloc(
        authService: FakeAuthService(user: userA),
        gateway: FakePairingGateway(),
      );
    });

    tearDown(() => pairing.close());

    /// Bottom padding of the sheet's own body, which is what holds the
    /// Connect button off the screen edge: the nearest padding around
    /// Connect, since the header above the body draws paddings of its own.
    double bodyBottomPadding(WidgetTester tester) {
      final body = tester.widget<Padding>(
        find
            .ancestor(
              of: find.bySemanticsIdentifier(SemanticsIds.pairingConnect),
              matching: find.byType(Padding),
            )
            .first,
      );
      return body.padding.resolve(TextDirection.ltr).bottom;
    }

    testWidgets('clears the navigation bar', (tester) async {
      sizeSurfaceWithNavBar(tester);
      await openFrom(tester, (context) => showPairingSheet(context, pairing));

      expect(bodyBottomPadding(tester), 24 + navBar);
    });

    testWidgets('clears the keyboard by the keyboard alone — the inset '
        'already reaches the screen edge, so adding the navigation bar to '
        'it floated the sheet a bar above the keys', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
      tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
      tester.view.padding = FakeViewPadding.zero;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await openFrom(tester, (context) => showPairingSheet(context, pairing));

      expect(bodyBottomPadding(tester), 24 + 300);
    });
  });

  testWidgets('the sync space picker clears the navigation bar', (
    tester,
  ) async {
    sizeSurfaceWithNavBar(tester);
    await openFrom(
      tester,
      (context) => SyncSpacePickerSheet.show(
        context,
        picking: const SyncBindPicking(
          spaces: [
            SyncSpaceInfo(
              ref: SyncSpaceRef(ownerUid: 'uid-a', spaceId: 's1'),
              name: 'Phone',
              createdAt: null,
              createdBy: 'device-1',
              schema: 1,
            ),
          ],
          holdsData: true,
        ),
      ),
    );

    // Upload as a new space is the last row of a short body.
    expect(scrollBottomPadding(tester), greaterThanOrEqualTo(navBar));
  });
}
