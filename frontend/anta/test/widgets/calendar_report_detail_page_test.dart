import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_bloc/flutter_bloc.dart' show Bloc, BlocObserver;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/pages/calendar_report_detail_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_detail_time_body.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/report_detail_robot.dart';
import 'support/report_robot.dart';

/// A calendar bloc that can land a presence change as the real write does —
/// the same events, both revisions moved — without the presence store's
/// database, which a widget test under FakeAsync must not open.
class _LandingCalendarBloc extends CalendarBloc {
  _LandingCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  void landMark() {
    final current = state as CalendarPageLoaded;
    // ignore: invalid_use_of_visible_for_testing_member
    emit(
      current.copyWith(
        occurrenceRevision: current.occurrenceRevision + 1,
        presenceRevision: current.presenceRevision + 1,
      ),
    );
  }
}

/// Counts the report bloc's asks ([CalendarReportBloc.askAgain]'s two
/// events) from the bloc's own event stream.
class _AskCounter extends BlocObserver {
  var count = 0;

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (bloc is CalendarReportBloc &&
        (event is ReportResumed || event is ReportDayChanged)) {
      count++;
    }
  }
}

/// The Report detail page (the details record's §5.2, §6): opened from a
/// card over the report, its rows are the card's numbers on the first
/// frame; its picks, its band and its taps; a refold that keeps every row's
/// height; a rebuild that asks nothing; German at 2.0; its semantics.
void main() {
  late _LandingCalendarBloc bloc;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late CalendarReportService service;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await loadGoldenFonts();
  });

  DateTime clock() => DateTime(2026, 10, 30, 10);
  final today = EventAgenda.dateOnly(clock());

  /// A tracked, timed daily routine since the start of 2026.
  final gym = CalendarEvent(
    id: 'e-gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
    tracksPresence: true,
  );

  /// One untimed to-do in March: a category with one month of data.
  final todo = CalendarEvent(
    id: 'e-todo',
    title: 'Tax form',
    categoryId: 'other',
    startDate: DateTime.utc(2026, 3, 10),
    description: '- [x] one\n- [ ] two',
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    db = await openTestDatabase();
    // Bound here, so the page's reads never reach for the file database.
    SettingsService.forTesting(db);
    OverviewViewService.reset();
    await OverviewViewService.forTesting(db);
    final notes = NoteRepository(database: db);
    importExport = ImportExportBloc(
      service: ImportExportService(
        noteStorage: NoteStorageService(repository: notes),
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: db),
        ),
        noteRepository: notes,
      ),
    );
    CalendarCategories.updateCache([
      for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.kind.name,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: index,
          isBuiltIn: true,
        ),
    ]);
    EventPresence.updateCache(
      byEvent: {
        gym.id: {DateTime.utc(2026, 3, 5): PresenceStatus.missed},
      },
    );
    bloc = _LandingCalendarBloc();
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: [gym, todo],
        focusedDay: today,
        selectedDay: today,
      ),
    );
    service = CalendarReportService();
  });

  tearDown(() async {
    AppNavigator.pendingOverviewLook.value = null;
    await bloc.close();
    await importExport.close();
    EventPresence.resetCache();
    CategoryProfiles.resetCache();
    CalendarCategories.updateCache(const []);
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  Future<ReportDetailRobot> open(
    WidgetTester tester, {
    OverviewPeriod period = const OverviewYearPeriod(2026),
    Locale locale = const Locale('en'),
    double? textScale,
    Set<String> categoryIds = const {},
    ShellController? shell,
  }) async {
    final report = ReportRobot(tester);
    await report.open(
      bloc: bloc,
      importExport: importExport,
      service: service,
      clock: clock,
      nextFrame: () => SchedulerBinding.instance.endOfFrame,
      look: (period: period, categoryIds: categoryIds),
      locale: locale,
      textScale: textScale,
      surface: shell == null ? const Size(360, 780) : null,
      shell: shell,
    );
    expect(report.isReady, isTrue);
    return ReportDetailRobot(tester, report);
  }

  /// Pumps short frames until the report bloc has landed a fold: a fold
  /// yields a frame before it runs, so a step needs frames, not a settle.
  Future<void> untilReady(WidgetTester tester, ReportDetailRobot robot) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (robot.reportBloc.state is ReportReady) break;
    }
    await tester.pump();
  }

  DateTime month(int m) => DateTime.utc(2026, m, 1);

  testWidgets('opened from Over time on This year: twelve month rows on the '
      'first frame, kept and missed the chart\'s columns, summing to the '
      'tiles', (tester) async {
    final robot = await open(tester);
    await robot.openFromTrend();
    expect(robot.pages, findsOneWidget);
    final breakdown = robot.breakdown;
    expect(breakdown.buckets, hasLength(12));
    expect(breakdown.unit, ReportTrendUnit.month);
    expect(
      robot.periodRow(month(1)).label,
      'January',
      reason: 'the rows are on the route\'s first frame',
    );
    expect(robot.state.effectiveMeasure, ReportBreakdownMeasure.events);

    final shown = (robot.reportBloc.state as ReportReady).report;
    final trend = shown.trend!;
    for (final (i, bucket) in breakdown.buckets.indexed) {
      expect(bucket.start, trend.buckets[i].start);
      expect(bucket.cell.totals.kept, trend.buckets[i].happened);
      expect(bucket.cell.totals.missed, trend.buckets[i].missed);
    }
    int tile(ReportTile tile) =>
        shown.tiles.firstWhere((value) => value.tile == tile).value;
    expect(
      breakdown.buckets.fold(0, (sum, b) => sum + b.cell.totals.kept),
      tile(ReportTile.events),
    );
    expect(
      breakdown.buckets.fold(0, (sum, b) => sum + b.cell.totals.missed),
      tile(ReportTile.missed),
    );
    await tester.pumpAndSettle();
    expect(robot.periodRow(month(3)).caption, '31 · 1 missed');
    expect(find.text('Over time'), findsWidgets);
  });

  testWidgets('the Hours tile opens Show: Hours', (tester) async {
    final robot = await open(tester);
    await robot.openFromTile(ReportTile.hours.name);
    expect(robot.state.effectiveMeasure, ReportBreakdownMeasure.hours);
    expect(robot.periodRow(month(1)).caption, '31 h');
  });

  testWidgets('Show holds five measures, the empty ones disabled in place', (
    tester,
  ) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    await robot.openShow();
    expect(robot.menuItems, {
      SemanticsIds.reportDetailShowItem('events'): true,
      SemanticsIds.reportDetailShowItem('attendance'): true,
      SemanticsIds.reportDetailShowItem('hours'): true,
      SemanticsIds.reportDetailShowItem('tasks'): true,
      SemanticsIds.reportDetailShowItem('money'): false,
    });
    await robot.closeMenu();
  });

  testWidgets('By is absent for a week and present for a month; a pick '
      'changes the rows', (tester) async {
    // A week inside one month: a week across two offers Month too (D5).
    var robot = await open(
      tester,
      period: OverviewWeekPeriod(DateTime.utc(2026, 10, 19)),
    );
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    expect(robot.byId(SemanticsIds.reportDetailBy), findsNothing);
    expect(robot.breakdown.buckets, hasLength(7));
    await tester.pumpWidget(const SizedBox.shrink());

    robot = await open(tester, period: const OverviewMonthPeriod(2026, 3));
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    expect(robot.byId(SemanticsIds.reportDetailBy), findsOneWidget);
    expect(robot.breakdown.unit, ReportTrendUnit.day);
    expect(robot.breakdown.buckets, hasLength(31));
    await robot.pickBy(ReportTrendUnit.week);
    expect(robot.breakdown.unit, ReportTrendUnit.week);
    expect(robot.period(DateTime.utc(2026, 3, 1)), findsOneWidget);
    expect(robot.period(DateTime.utc(2026, 3, 2)), findsOneWidget);
    expect(robot.period(DateTime.utc(2026, 3, 3)), findsNothing);
  });

  testWidgets('a row\'s tap hands the overview that period\'s days and '
      'categories; an empty period is no button', (tester) async {
    final robot = await open(tester);
    await robot.openSubject(
      const ReportTimeDetail(ReportScopeCategory('other')),
    );
    final february = robot.periodRow(month(2));
    expect(february.onTap, isNull);
    expect(february.labelTrailing, isNull);
    expect(february.caption, 'Nothing');
    final march = robot.periodRow(month(3));
    expect(march.onTap, isNotNull);
    expect(march.labelTrailing, isA<FormChevron>());

    await tester.tap(robot.period(month(3)));
    final look = AppNavigator.pendingOverviewLook.value;
    expect(look?.start, DateTime.utc(2026, 3, 1));
    expect(look?.end, DateTime.utc(2026, 3, 31));
    expect(look?.categoryIds, {'other'});
    AppNavigator.pendingOverviewLook.value = null;
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('◄ steps the report and the rows follow', (tester) async {
    final robot = await open(
      tester,
      period: const OverviewMonthPeriod(2026, 3),
    );
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    await tester.tap(robot.byId(SemanticsIds.reportDetailNav('previous')));
    await untilReady(tester, robot);
    final ready = robot.reportBloc.state as ReportReady;
    expect(ready.period, const OverviewMonthPeriod(2026, 2));
    expect(robot.breakdown.buckets.first.start, DateTime.utc(2026, 2, 1));
    expect(robot.breakdown.buckets, hasLength(28));
    expect(robot.periodRow(DateTime.utc(2026, 2, 1)).caption, '1');
  });

  testWidgets('a presence change under the page refolds; the row\'s figures '
      'move and its height does not', (tester) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    final before = tester.getSize(robot.period(month(3))).height;
    expect(robot.periodRow(month(3)).caption, '31 · 1 missed');

    EventPresence.updateCache(
      byEvent: {
        gym.id: {
          DateTime.utc(2026, 3, 5): PresenceStatus.missed,
          DateTime.utc(2026, 3, 6): PresenceStatus.missed,
        },
      },
    );
    bloc.landMark();
    await untilReady(tester, robot);
    expect(robot.periodRow(month(3)).caption, '30 · 2 missed');
    expect(tester.getSize(robot.period(month(3))).height, before);
  });

  testWidgets('a part\'s tap pushes its own page on the same measure', (
    tester,
  ) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    await robot.pickShow(ReportBreakdownMeasure.hours);
    final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
    await robot.reveal(part);
    await tester.tap(part);
    await tester.pumpAndSettle();
    expect(robot.pages, findsNWidgets(2));
    final top = tester.widget<CalendarReportDetailPage>(robot.page);
    expect(
      top.subject,
      const ReportTimeDetail(
        ReportScopeCategory('gym'),
        measure: ReportBreakdownMeasure.hours,
        unit: ReportTrendUnit.month,
      ),
    );
    expect(robot.state.effectiveMeasure, ReportBreakdownMeasure.hours);
  });

  testWidgets("on the Mac the report's own bar draws no arrow in its column, "
      'though something on the page is there to be undone', (tester) async {
    useMacLayout(tester);
    final shell = ShellController(root: const SizedBox());
    addTearDown(shell.dispose);
    final robot = await open(tester, shell: shell);
    final page = find.bySemanticsIdentifier(SemanticsIds.reportBody);
    ModalRoute.of(
      tester.element(page),
    )!.addLocalHistoryEntry(LocalHistoryEntry());
    await tester.pumpAndSettle();
    expect(robot.report.isReady, isTrue);
    expect(find.byType(BackButtonIcon), findsNothing);
  });

  testWidgets('on the Mac a detail lies over the report in its column, a part '
      'over that, and each way back shows what was there as it was left', (
    tester,
  ) async {
    useMacLayout(tester, surface: const Size(1280, 520));
    final shell = ShellController(root: const SizedBox());
    addTearDown(shell.dispose);
    final robot = await open(tester, shell: shell);
    final l10n = robot.report.l10n;
    final reportBloc = robot.reportBloc;
    final shown = robot.shownReport;
    ScrollPosition reportScroll() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.bySemanticsIdentifier(
                  SemanticsIds.reportBody,
                  skipOffstage: false,
                ),
                matching: find.byType(Scrollable, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        )
        .position;
    reportScroll().jumpTo(120);
    await tester.pump();

    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    final back = robot.byId(SemanticsIds.shellDetailBack);
    expect(shell.stackOf(ShellColumn.detail), hasLength(2));
    expect(robot.byId(SemanticsIds.sidebarList), findsOneWidget);
    expect(
      find.descendant(of: back, matching: find.text(l10n.reportTitle)),
      findsOneWidget,
    );
    final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
    await robot.reveal(part);
    await tester.tap(part);
    await tester.pumpAndSettle();
    expect(shell.stackOf(ShellColumn.detail), hasLength(3));

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(robot.pages, findsOneWidget);
    expect(part, findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();

    expect(robot.pages, findsNothing);
    expect(back, findsNothing);
    expect(robot.reportBloc, same(reportBloc));
    expect(robot.shownReport, same(shown));
    expect(reportScroll().pixels, 120);
  });

  // The report page's rule (`RouteSubscription`): a route pushed over a
  // scrolled-down list in the frame after the jump, semantics on, drops no
  // semantics frame.
  for (final push in ['part', 'menu']) {
    testWidgets('a month by Day scrolled to its end drops no semantics frame '
        'when a $push is pushed over it', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 3),
      );
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
      await robot.reveal(part);
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: robot.byId(SemanticsIds.reportDetailBody),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      if (push == 'menu') {
        unawaited(
          showMenu<void>(
            context: tester.element(part),
            position: const RelativeRect.fromLTRB(16, 400, 16, 0),
            items: const [PopupMenuItem<void>(child: Text('one'))],
          ),
        );
      } else {
        await tester.tap(part);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (push == 'part') expect(robot.pages, findsNWidgets(2));
      handle.dispose();
    });
  }

  // The mechanism under the cases above, which pass with and without it at
  // the suite's surface: a route pushed over the page rebuilds only
  // `RouteSubscription`'s leaf, never the page's Scaffold or its body.
  for (final push in ['part', 'menu']) {
    testWidgets('a $push pushed over the page rebuilds neither its Scaffold '
        'nor its body', (tester) async {
      final robot = await open(tester);
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
      await robot.reveal(part);
      final body = tester.element(find.byType(ReportDetailTimeBody));
      final scaffold = tester.element(
        find
            .ancestor(
              of: find.byType(ReportDetailTimeBody),
              matching: find.byType(Scaffold),
            )
            .first,
      );
      var (scaffoldBuilds, bodyBuilds) = (0, 0);
      final previous = debugOnRebuildDirtyWidget;
      try {
        debugOnRebuildDirtyWidget = (element, _) {
          if (identical(element, scaffold)) scaffoldBuilds++;
          if (identical(element, body)) bodyBuilds++;
        };
        if (push == 'menu') {
          unawaited(
            showMenu<void>(
              context: body,
              position: const RelativeRect.fromLTRB(16, 400, 16, 0),
              items: const [PopupMenuItem<void>(child: Text('one'))],
            ),
          );
        } else {
          await tester.tap(part);
        }
        await tester.pumpAndSettle();
      } finally {
        debugOnRebuildDirtyWidget = previous;
      }
      if (push == 'part') expect(robot.pages, findsNWidgets(2));
      expect((scaffoldBuilds, bodyBuilds), (0, 0));
    });
  }

  group('asking again', () {
    late _AskCounter asks;
    late BlocObserver previous;

    setUp(() {
      previous = Bloc.observer;
      asks = _AskCounter();
      Bloc.observer = asks;
    });

    tearDown(() => Bloc.observer = previous);

    testWidgets('a resume asks once, from the detail on top; the covered '
        'report asks nothing', (tester) async {
      final robot = await open(tester);
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      await tester.pumpAndSettle();
      asks.count = 0;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asks.count, 1);
    });

    testWidgets('a detail covered by a second asks nothing on a resume; each '
        'page popped back to asks once', (tester) async {
      final robot = await open(tester);
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
      await robot.reveal(part);
      await tester.tap(part);
      await tester.pumpAndSettle();
      expect(robot.pages, findsNWidgets(2));
      asks.count = 0;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asks.count, 1, reason: 'the top detail alone');

      asks.count = 0;
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(asks.count, 1, reason: 'the first detail, back in front');

      asks.count = 0;
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(robot.pages, findsNothing);
      expect(asks.count, 1, reason: 'the report, back in front');
    });
  });

  /// A linked period (`docs/calendar-linked-views-roadmap.md` §4.3): the
  /// report adopts a date moved on the Calendar only when it is itself back
  /// in front, never when a detail page over it asks for it.
  group('a linked period', () {
    Future<void> linkCalendarAndReport(WidgetTester tester) => tester.runAsync(
      () => db.userSettingsDao.setValue(
        SettingsKeys.calendarViewLinks,
        CalendarViewLinks.of([
          CalendarViewLink(
            CalendarViewPage.calendar,
            CalendarViewPage.report,
            period: true,
          ),
        ]).encode(),
      ),
    );

    /// The Calendar, open under the same links, steps to March 2027.
    void moveOnTheCalendar() {
      LinkedDateFollower(CalendarViewPage.calendar, clock: clock)
        ..arrive()
        ..shows(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2026, 10, 31),
          arrival: true,
        )
        ..shows(DateTime.utc(2027, 3, 1), DateTime.utc(2027, 3, 31));
    }

    /// Short frames until the report shows [period], or the bound runs out:
    /// its return reads the settings and folds behind a frame.
    Future<OverviewPeriod?> reportPeriod(
      WidgetTester tester,
      ReportDetailRobot robot, {
      required OverviewPeriod until,
    }) async {
      for (var i = 0; i < 30; i++) {
        final state = robot.reportBloc.state;
        if (state is ReportReady && state.period == until) break;
        await tester.pump(const Duration(milliseconds: 20));
      }
      final state = robot.reportBloc.state;
      return state is ReportReady ? state.period : null;
    }

    testWidgets('the report\'s own return adopts a date moved elsewhere, in '
        'its own kind', (tester) async {
      await linkCalendarAndReport(tester);
      final robot = await open(tester);
      expect(CalendarLinks.sharesPeriod(CalendarViewPage.report), isTrue);
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      await tester.pumpAndSettle();

      moveOnTheCalendar();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        await reportPeriod(
          tester,
          robot,
          until: const OverviewYearPeriod(2027),
        ),
        const OverviewYearPeriod(2027),
      );
    });

    testWidgets('a detail page covering the report asking again does not '
        'adopt: it reads the report it was opened over', (tester) async {
      await linkCalendarAndReport(tester);
      final robot = await open(tester);
      await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
      final part = robot.byId(SemanticsIds.reportDetailPart('gym'));
      await robot.reveal(part);
      await tester.tap(part);
      await tester.pumpAndSettle();
      expect(robot.pages, findsNWidgets(2));

      moveOnTheCalendar();
      await tester.pageBack();
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(
        await reportPeriod(
          tester,
          robot,
          until: const OverviewYearPeriod(2027),
        ),
        const OverviewYearPeriod(2026),
      );

      // The date was waiting: the report takes it once back in front.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        await reportPeriod(
          tester,
          robot,
          until: const OverviewYearPeriod(2027),
        ),
        const OverviewYearPeriod(2027),
      );
    });
  });

  testWidgets('a subject with nothing in the period keeps its page and says '
      'so; a goal page with no target draws the empty page', (tester) async {
    final robot = await open(tester);
    await robot.openSubject(
      const ReportTimeDetail(ReportScopeCategory('work')),
    );
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
    expect(robot.byId(SemanticsIds.reportDetailTotal), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is FormMeterRow &&
            w.identifier == SemanticsIds.reportDetailPeriod(month(1)),
        skipOffstage: false,
      ),
      findsNothing,
      reason: 'the empty page draws no period rows',
    );
    await robot.reveal(robot.byId(SemanticsIds.reportDetailShowList));
    expect(
      tester
          .widget<FormActionRow>(
            find.byWidgetPredicate(
              (w) =>
                  w is FormActionRow &&
                  w.identifier == SemanticsIds.reportDetailShowList,
            ),
          )
          .onTap,
      isNull,
    );

    // Gym has no profile here, so the report holds no goal for it.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await robot.openSubject(const ReportGoalDetail('gym'));
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
  });

  testWidgets('a rebuild asks the service nothing, a text scale change '
      'included', (tester) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    final asked = service.breakdownCount;
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(service.breakdownCount, asked);
  });

  testWidgets('German at 2.0 on 360 × 780: nothing overflows', (tester) async {
    final robot = await open(tester, locale: const Locale('de'), textScale: 2);
    await robot.openFromTrend();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Anzeigen'), findsOneWidget);
    await robot.reveal(robot.byId(SemanticsIds.reportDetailShowList));
    expect(tester.takeException(), isNull);
  });

  testWidgets('semantics: one node per row, a button only where it opens, '
      'the ids, the bar\'s title the heading', (tester) async {
    final handle = tester.ensureSemantics();
    final robot = await open(tester);
    await robot.openSubject(
      const ReportTimeDetail(ReportScopeCategory('other')),
    );
    final title = tester
        .getSemantics(robot.byId(SemanticsIds.reportDetailTitle))
        .getSemanticsData();
    expect(title.flagsCollection.isHeader, isTrue);
    expect(robot.byId(SemanticsIds.reportDetailShow), findsOneWidget);
    expect(robot.byId(SemanticsIds.reportDetailTotal), findsOneWidget);
    expect(robot.byId(SemanticsIds.reportDetailBody), findsOneWidget);

    final march = tester.getSemantics(robot.period(month(3)));
    expect(march.childrenCount, 0);
    expect(march.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(march.getSemanticsData().label, startsWith('March: '));
    final february = tester.getSemantics(robot.period(month(2)));
    expect(february.childrenCount, 0);
    expect(february.getSemanticsData().flagsCollection.isButton, isFalse);
    handle.dispose();
  });

  testWidgets('the period holding today wears primary, and no other', (
    tester,
  ) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    final primary = Theme.of(tester.element(robot.page)).colorScheme.primary;
    for (var m = 1; m <= DateTime.monthsPerYear; m++) {
      await robot.reveal(robot.period(month(m)));
      expect(
        robot.periodRow(month(m)).labelColor,
        m == today.month ? primary : isNull,
        reason: 'month $m',
      );
    }
  });

  testWidgets('the whole report lists under its allowlist when one is '
      'set', (tester) async {
    final robot = await open(tester, categoryIds: const {'gym'});
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    await tester.tap(robot.period(month(3)));
    expect(AppNavigator.pendingOverviewLook.value?.categoryIds, {'gym'});
    AppNavigator.pendingOverviewLook.value = null;
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the empty page: Show disabled where it stands, and the '
      'nameless sentence for the whole report', (tester) async {
    final robot = await open(tester, period: const OverviewYearPeriod(2025));
    await robot.openSubject(const ReportTimeDetail(ReportScopeAll()));
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
    expect(find.text('Nothing in this period.'), findsOneWidget);
    expect(find.textContaining('Over time has'), findsNothing);
    expect(
      tester
          .widget<FormMenuRow<ReportBreakdownMeasure>>(
            find.byType(FormMenuRow<ReportBreakdownMeasure>),
          )
          .onSelected,
      isNull,
    );
  });

  testWidgets('a step from a period with data to an empty one on a '
      'category\'s page: the page stays and says so', (tester) async {
    final robot = await open(
      tester,
      period: const OverviewMonthPeriod(2026, 3),
    );
    await robot.openSubject(
      const ReportTimeDetail(ReportScopeCategory('other')),
    );
    expect(robot.byId(SemanticsIds.reportDetailTotal), findsOneWidget);
    await tester.tap(robot.byId(SemanticsIds.reportDetailNav('previous')));
    await untilReady(tester, robot);
    await tester.pumpAndSettle();
    expect(robot.pages, findsOneWidget);
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
    expect(find.textContaining(' has nothing in this period.'), findsOneWidget);
  });

  testWidgets('a tag the report does not hold: the empty page, named', (
    tester,
  ) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeTag('gone')));
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
    expect(find.text('#gone has nothing in this period.'), findsOneWidget);
  });

  testWidgets('a category deleted under its page: the nameless empty page '
      'titled with the section', (tester) async {
    final robot = await open(tester);
    await robot.openSubject(const ReportTimeDetail(ReportScopeCategory('gym')));
    expect(robot.byId(SemanticsIds.reportDetailTotal), findsOneWidget);
    CalendarCategories.updateCache([
      for (final category in CalendarCategories.all)
        if (category.id != 'gym') category,
    ]);
    bloc.landMark();
    await untilReady(tester, robot);
    await tester.pumpAndSettle();
    expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
    expect(find.text('Nothing in this period.'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: robot.byId(SemanticsIds.reportDetailTitle),
              matching: find.byType(Text),
            ),
          )
          .data,
      'Over time',
    );
  });

  group('the Goal page', () {
    /// Gym at least three times a week: kept every day, so every week is
    /// met.
    void giveGymAWeeklyGoal({bool withTarget = true}) =>
        CategoryProfiles.updateCache({
          'gym': CategoryProfile(
            id: 'p-gym',
            categoryId: 'gym',
            kind: CategoryKind.workout,
            target: withTarget
                ? const ReportTarget(
                    kind: TargetKind.atLeast,
                    value: 3,
                    period: TargetPeriod.week,
                  )
                : null,
          ),
        });

    ReportGoal gymGoal(ReportDetailRobot robot) =>
        robot.shownReport.goals.firstWhere((goal) => goal.categoryId == 'gym');

    /// The Goals card's row for gym on the report page underneath.
    Finder cardRow() => find.byWidgetPredicate(
      (w) =>
          w is FormMeterRow && w.identifier == SemanticsIds.reportGoal('gym'),
      skipOffstage: false,
    );

    testWidgets('over a month: the Now row is the card\'s, one row per goal '
        'period, the first whole, today\'s in primary; a row lists its days '
        'for the category', (tester) async {
      giveGymAWeeklyGoal();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
      );
      await robot.report.reveal(cardRow());
      final card = tester.widget<FormMeterRow>(cardRow().first);
      IconData glyphOf(Finder row) => tester
          .widget<FormTrailingGlyph>(
            find.descendant(
              of: row,
              matching: find.byType(FormTrailingGlyph),
              skipOffstage: false,
            ),
          )
          .icon;
      final cardGlyph = glyphOf(cardRow().first);

      await robot.openSubject(const ReportGoalDetail('gym'));
      expect(robot.pages, findsOneWidget);
      final nowFinder = find.descendant(
        of: robot.byId(SemanticsIds.reportDetailGoalNow),
        matching: find.byType(FormMeterRow),
      );
      final now = tester.widget<FormMeterRow>(nowFinder);
      expect(now.caption, card.caption);
      expect(now.label, card.label);
      expect(glyphOf(nowFinder), cardGlyph);
      expect(now.onTap, isNull);

      final goal = gymGoal(robot);
      expect(goal.periods, hasLength(5));
      expect(goal.periods.first.start, DateTime.utc(2026, 9, 28));
      final primary = Theme.of(tester.element(nowFinder)).colorScheme.primary;
      for (final period in goal.periods) {
        final id = SemanticsIds.reportDetailPeriod(period.start);
        await robot.reveal(robot.byId(id));
        final row = robot.meterRow(id);
        expect(row.caption!.replaceAll(' ', ' '), '${period.value} of 3 · met');
        final holdsToday =
            !today.isBefore(period.start) && !today.isAfter(period.end);
        expect(row.labelColor, holdsToday ? primary : isNull);
      }
      expect(
        robot
            .meterRow(SemanticsIds.reportDetailPeriod(goal.periods.first.start))
            .label
            .replaceAll(' ', ' '),
        'Sep 28 – Oct 4',
      );
      expect(
        robot.readValue(SemanticsIds.reportDetailGoalTarget),
        'At least 3 a week',
      );

      final first = robot.byId(
        SemanticsIds.reportDetailPeriod(goal.periods.first.start),
      );
      await robot.reveal(first);
      await tester.tap(first);
      final look = AppNavigator.pendingOverviewLook.value;
      expect(look?.start, DateTime.utc(2026, 9, 28));
      expect(look?.end, DateTime.utc(2026, 10, 4));
      expect(look?.categoryIds, {'gym'});
      AppNavigator.pendingOverviewLook.value = null;
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the footer: Over time pushes the category\'s page on the '
        'goal\'s measure; Show as list lists the span', (tester) async {
      giveGymAWeeklyGoal();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
      );
      await robot.openSubject(const ReportGoalDetail('gym'));
      final goal = gymGoal(robot);
      await robot.reveal(robot.byId(SemanticsIds.reportDetailShowList));
      await tester.tap(robot.byId(SemanticsIds.reportDetailOverTime));
      await tester.pumpAndSettle();
      expect(robot.pages, findsNWidgets(2));
      expect(
        tester.widget<CalendarReportDetailPage>(robot.page).subject,
        ReportTimeDetail(
          const ReportScopeCategory('gym'),
          measure: ReportTimeDetail.measureOfPrimary(goal.measure),
        ),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(robot.byId(SemanticsIds.reportDetailShowList));
      final look = AppNavigator.pendingOverviewLook.value;
      expect(look?.start, DateTime.utc(2026, 10, 1));
      expect(look?.end, DateTime.utc(2026, 10, 31));
      expect(look?.categoryIds, {'gym'});
      AppNavigator.pendingOverviewLook.value = null;
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the target removed under the page: the empty page', (
      tester,
    ) async {
      giveGymAWeeklyGoal();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
      );
      await robot.openSubject(const ReportGoalDetail('gym'));
      expect(robot.byId(SemanticsIds.reportDetailGoalNow), findsOneWidget);
      giveGymAWeeklyGoal(withTarget: false);
      bloc.landMark();
      await untilReady(tester, robot);
      await tester.pumpAndSettle();
      expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
      expect(robot.byId(SemanticsIds.reportDetailGoalNow), findsNothing);
    });

    testWidgets('◄ steps the report and the period rows follow; a rebuild '
        'asks the service nothing', (tester) async {
      giveGymAWeeklyGoal();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
      );
      await robot.openSubject(const ReportGoalDetail('gym'));
      final asked = service.breakdownCount;
      final folds = service.foldCount;
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect((service.foldCount, service.breakdownCount), (folds, asked));

      await tester.tap(robot.byId(SemanticsIds.reportDetailNav('previous')));
      await untilReady(tester, robot);
      await tester.pumpAndSettle();
      expect(
        (robot.reportBloc.state as ReportReady).period,
        const OverviewMonthPeriod(2026, 9),
      );
      final first = gymGoal(robot).periods.first.start;
      expect(first, DateTime.utc(2026, 8, 31));
      expect(robot.hasMeterRow(SemanticsIds.reportDetailPeriod(first)), isTrue);
      expect(service.breakdownCount, asked, reason: 'a goal asks none');
    });

    testWidgets('a year of weeks scrolled to its end: Over time pushes over '
        'it and drops no semantics frame', (tester) async {
      final handle = tester.ensureSemantics();
      giveGymAWeeklyGoal();
      final robot = await open(tester);
      await robot.openSubject(const ReportGoalDetail('gym'));
      // The weeks of the counted range, to today's.
      expect(gymGoal(robot).periods, hasLength(44));
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: robot.byId(SemanticsIds.reportDetailBody),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      await tester.tap(robot.byId(SemanticsIds.reportDetailOverTime));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(robot.pages, findsNWidgets(2));
      handle.dispose();
    });

    testWidgets('German at 2.0 on 360 × 780: nothing overflows', (
      tester,
    ) async {
      giveGymAWeeklyGoal();
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        locale: const Locale('de'),
        textScale: 2,
      );
      await robot.openSubject(const ReportGoalDetail('gym'));
      expect(tester.takeException(), isNull);
      await robot.reveal(robot.byId(SemanticsIds.reportDetailShowList));
      expect(tester.takeException(), isNull);
    });
  });

  group('the When page', () {
    testWidgets('seven weekday rows whose hours sum to the heatmap\'s '
        'minutes, only the hours that hold time, no row a button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = await open(tester);
      await robot.openSubject(const ReportWhenDetail());
      final when = robot.shownReport.when!;
      final total = when.cells.fold(0, (sum, minutes) => sum + minutes);
      expect(total, greaterThan(0));
      final labels = ReportLabels(lookupAppLocalizations(const Locale('en')));
      String plain(String text) => text.replaceAll(' ', ' ');
      var summed = 0;
      for (var n = 1; n <= DateTime.daysPerWeek; n++) {
        final row = robot.meterRow(SemanticsIds.reportDetailWeekday(n));
        final minutes = [
          for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
            when.cells[(n - 1) * ReportWhen.hoursPerDay + hour],
        ].fold(0, (sum, value) => sum + value);
        summed += minutes;
        expect(row.onTap, isNull);
        expect(plain(row.caption!), startsWith(plain(labels.hours(minutes))));
      }
      expect(summed, total);
      expect(
        robot.meterRow(SemanticsIds.reportDetailWeekday(1)).label,
        'Monday',
      );
      final hours = [
        for (var hour = 0; hour < ReportWhen.hoursPerDay; hour++)
          if (robot.hasMeterRow(SemanticsIds.reportDetailHour(hour))) hour,
      ];
      expect(hours, [18], reason: 'gym runs 18:00 to 19:00');
      await robot.reveal(robot.byId(SemanticsIds.reportDetailHour(18)));
      final evening = robot.meterRow(SemanticsIds.reportDetailHour(18));
      expect(plain(evening.caption!), '${plain(labels.hours(total))} · 100 %');
      final node = tester.getSemantics(
        robot.byId(SemanticsIds.reportDetailHour(18)),
      );
      expect(node.getSemanticsData().flagsCollection.isButton, isFalse);
      expect(robot.byId(SemanticsIds.reportDetailTitle), findsOneWidget);
      expect(find.text('When'), findsWidgets);
      handle.dispose();
    });

    testWidgets('a rebuild folds nothing and asks no breakdown, a text scale '
        'change included', (tester) async {
      final robot = await open(tester);
      await robot.openSubject(const ReportWhenDetail());
      final folds = service.foldCount;
      final asked = service.breakdownCount;
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(robot.hasMeterRow(SemanticsIds.reportDetailWeekday(1)), isTrue);
      expect((service.foldCount, service.breakdownCount), (folds, asked));
    });

    testWidgets('no heatmap data: the empty page, the nameless sentence', (
      tester,
    ) async {
      final robot = await open(tester, period: const OverviewYearPeriod(2025));
      await robot.openSubject(const ReportWhenDetail());
      expect(robot.byId(SemanticsIds.reportDetailEmpty), findsOneWidget);
      expect(find.text('Nothing in this period.'), findsOneWidget);
      expect(find.textContaining('When has'), findsNothing);
    });

    testWidgets('a week of four timed days draws its tables, under the '
        'card\'s threshold (D25)', (tester) async {
      // Gym starts on Thursday 1 January: four timed days in this week.
      final robot = await open(
        tester,
        period: OverviewWeekPeriod(DateTime.utc(2025, 12, 29)),
      );
      await robot.openSubject(const ReportWhenDetail());
      expect(robot.shownReport.when?.timedDays, 4);
      expect(robot.byId(SemanticsIds.reportDetailEmpty), findsNothing);
      expect(robot.hasMeterRow(SemanticsIds.reportDetailWeekday(4)), isTrue);
      expect(robot.hasMeterRow(SemanticsIds.reportDetailHour(18)), isTrue);
    });

    testWidgets('◄ steps the report and the rows follow; German at 2.0 does '
        'not overflow', (tester) async {
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 3),
        locale: const Locale('de'),
        textScale: 2,
      );
      await robot.openSubject(const ReportWhenDetail());
      expect(tester.takeException(), isNull);
      final march = robot.meterRow(SemanticsIds.reportDetailHour(18)).caption;
      await tester.tap(robot.byId(SemanticsIds.reportDetailNav('previous')));
      await untilReady(tester, robot);
      await tester.pumpAndSettle();
      expect(
        (robot.reportBloc.state as ReportReady).period,
        const OverviewMonthPeriod(2026, 2),
      );
      expect(
        robot.meterRow(SemanticsIds.reportDetailHour(18)).caption,
        isNot(march),
        reason: 'February holds fewer evenings than March',
      );
      await robot.reveal(robot.byId(SemanticsIds.reportDetailHour(18)));
      expect(tester.takeException(), isNull);
    });
  });
}
