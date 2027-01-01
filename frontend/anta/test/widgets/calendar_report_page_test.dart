import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/constants/alert_constants.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_digests.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/event_digest.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/overview_view.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/pages/calendar_linked_views_page.dart';
import 'package:anta/pages/calendar_report_detail_page.dart';
import 'package:anta/pages/calendar_report_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/alert_keep_notice.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_allowlist.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/utils/report_markdown.dart';
import 'package:anta/widgets/agenda_period_nav.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_body.dart';
import 'package:anta/widgets/report_more_categories_sheet.dart';
import 'package:anta/widgets/report_totals_card.dart';
import 'package:anta/widgets/report_trend_chart.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/permission_ask_probe.dart';
import 'support/digest_sheet_robot.dart';
import 'support/report_robot.dart';

/// A calendar bloc that records the presence marks it is handed and keeps
/// them: the real write reaches the presence store's database, which a
/// widget test under FakeAsync must not open. It counts the reloads asked
/// of it too.
class _RecordingCalendarBloc extends CalendarBloc {
  _RecordingCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  final List<SetOccurrencePresence> marks = [];
  int loads = 0;
  int fullLoads = 0;

  /// The digests the footer's Send hands over, kept off the digest store's
  /// database for the marks' reason.
  final List<EventDigest> savedDigests = [];

  @override
  void add(CalendarPageEvent event) {
    if (event is SetOccurrencePresence) {
      marks.add(event);
      return;
    }
    if (event is SaveEventDigest) {
      savedDigests.add(event.digest);
      return;
    }
    // A Keep is answered with a re-emit of the service's cache (S14); a
    // whole load is counted apart, so a stray one is still caught.
    if (event is RefreshCalendarView) loads++;
    if (event is LoadCalendarEvents) fullLoads++;
    super.add(event);
  }

  /// What the real write emits once the store holds the mark: the same
  /// events list, both revisions moved (`_onSetOccurrencePresence`).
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

/// An import/export bloc that records the text and calendar exports it is
/// handed and never answers them, so each stays pending: the real one would
/// reach the share sheet.
class _RecordingImportExportBloc extends ImportExportBloc {
  _RecordingImportExportBloc({required super.service});

  final List<ExportTextRequested> texts = [];
  final List<ExportCalendarRequested> calendars = [];

  @override
  void add(ImportExportEvent event) {
    if (event is ExportTextRequested) {
      texts.add(event);
      return;
    }
    if (event is ExportCalendarRequested) {
      calendars.add(event);
      return;
    }
    super.add(event);
  }
}

/// A report service whose folds throw while [fail] is up, as a fold that
/// hits a bad event would.
class _FailingReportService extends CalendarReportService {
  bool fail = false;
  int failures = 0;

  @override
  CalendarReport report(ReportRequest request) {
    if (fail) {
      failures++;
      throw StateError('fold failed');
    }
    return super.report(request);
  }
}

/// A report service that hands every fold through [shape]: the analytics a
/// profiled calendar folds — goals, insights, due rows, working days, the
/// counts-as hours — laid onto the fixture's real fold, so a case reads
/// the page's wiring without seeding profiles.
class _ShapingReportService extends CalendarReportService {
  _ShapingReportService(this.shape);

  final CalendarReport Function(CalendarReport folded) shape;

  @override
  CalendarReport report(ReportRequest request) => shape(super.report(request));
}

/// The report page over a loaded calendar: its bar, its band and Period
/// menu, the Totals card per the selection (D15) and the tense (T), the
/// caption, the footer, and §4.8's geometry, measured with Roboto loaded.
void main() {
  late CalendarBloc bloc;
  late _RecordingImportExportBloc importExport;
  late AppDatabase db;
  late SettingsService settings;
  late CalendarReportService service;
  late OverviewViewService views;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await loadGoldenFonts();
  });

  /// The page's clock: no case reads the wall clock.
  DateTime clock() => DateTime(2026, 10, 30, 10);
  final today = EventAgenda.dateOnly(clock());

  /// What a fold waits on: the next frame, or while a case holds it, [gate].
  Completer<void>? gate;
  Future<void> nextFrame() =>
      gate?.future ?? SchedulerBinding.instance.endOfFrame;

  /// A tracked, timed daily routine since the start of 2026: Events,
  /// Attended, Missed and Hours.
  final gym = CalendarEvent(
    id: 'e-gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
    tracksPresence: true,
  );

  /// An untimed to-do with three task items, one ticked: Tasks.
  final todo = CalendarEvent(
    id: 'e-todo',
    title: 'Tax form',
    categoryId: 'other',
    startDate: DateTime.utc(2026, 3, 10),
    rule: const OneTimeRecurrence(),
    description: '- [x] one\n- [ ] two\n- [ ] three',
  );

  const march = OverviewMonthPeriod(2026, 3);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    // Every open configures the links from the settings it reads.
    CalendarLinks.resetConfiguration();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    // The bloc resolves the saved views as the page opens, for Compare
    // with; bound here so it never reaches for the file database.
    OverviewViewService.reset();
    views = await OverviewViewService.forTesting(db);
    gate = null;
    final notes = NoteRepository(database: db);
    importExport = _RecordingImportExportBloc(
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
    // One missed gym day in March.
    EventPresence.updateCache(
      byEvent: {
        gym.id: {DateTime.utc(2026, 3, 5): PresenceStatus.missed},
      },
    );
    bloc = _RecordingCalendarBloc();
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
    AlertKeepNotice.instance.clearForTesting();
    await bloc.close();
    await importExport.close();
    EventPresence.resetCache();
    CalendarCategories.updateCache(const []);
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  /// Opens the page on [period] and [categoryIds] as the overview's look,
  /// or with [plain] as the calendar and a relaunch open it — on what the
  /// report remembers.
  Future<ReportRobot> open(
    WidgetTester tester, {
    OverviewPeriod period = march,
    Set<String> categoryIds = const {},
    bool plain = false,
    DateTime Function()? at,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    EdgeInsets viewPadding = EdgeInsets.zero,
    ValueListenable<EdgeInsets>? viewInsets,
    bool? alwaysUse24HourFormat,
  }) async {
    final robot = ReportRobot(tester);
    await robot.open(
      bloc: bloc,
      importExport: importExport,
      service: service,
      clock: at ?? clock,
      nextFrame: nextFrame,
      look: plain ? null : (period: period, categoryIds: categoryIds),
      locale: locale,
      textScale: textScale,
      surface: surface,
      brightness: brightness,
      viewPadding: viewPadding,
      viewInsets: viewInsets,
      alwaysUse24HourFormat: alwaysUse24HourFormat,
    );
    expect(robot.isReady, isTrue);
    return robot;
  }

  /// Stores [links] as the Linked views page would, before the page opens:
  /// the report reads them with its settings, as a launch does.
  Future<void> storeLinks(WidgetTester tester, List<CalendarViewLink> links) =>
      tester.runAsync(
        () => db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          CalendarViewLinks.of(links).encode(),
        ),
      );

  group('bar', () {
    testWidgets('the view menu, the Categories button and the ⋮ by id, on a '
        '48 dp bar', (tester) async {
      final robot = await open(tester);
      expect(robot.byId(SemanticsIds.calendarViewMenu), findsOneWidget);
      expect(robot.byId(SemanticsIds.reportCategoriesOpen), findsOneWidget);
      expect(robot.byId(SemanticsIds.reportMore), findsOneWidget);
      expect(
        tester.getSize(find.byType(AppBar)).height,
        AppBarMetrics.toolbarHeight,
      );
      final button = tester.getSize(
        robot.byId(SemanticsIds.reportCategoriesOpen),
      );
      expect(button.width, closeTo(48, 1));
      expect(button.height, closeTo(48, 1));

      await tester.tap(robot.byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      expect(robot.byId(SemanticsIds.calendarReportOpen), findsOneWidget);
    });

    testWidgets('linked, the menu captions the Overview and opens Linked '
        'views (linked views §10.4)', (tester) async {
      // Drift answers on real time: the Linked views page reads its links
      // from the database.
      Future<void> settle() async {
        for (var i = 0; i < 14; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      await storeLinks(tester, [
        CalendarViewLink(
          CalendarViewPage.overview,
          CalendarViewPage.report,
          period: true,
        ),
      ]);
      final robot = await open(tester);
      await tester.tap(robot.byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: robot.byId(SemanticsIds.calendarOverviewOpen),
          matching: find.text('Linked · Period'),
        ),
        findsOneWidget,
      );
      await tester.tap(robot.byId(SemanticsIds.calendarViewLinkedViews));
      await settle();
      expect(find.byType(CalendarLinkedViewsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the badge counts the categories while narrowed, and shows '
        'nothing when every category is in scope', (tester) async {
      var robot = await open(tester, categoryIds: {'gym'});
      expect(robot.categoriesBadge.isLabelVisible, isTrue);
      expect((robot.categoriesBadge.label! as Text).data, '1');
      await tester.pumpWidget(const SizedBox.shrink());

      robot = await open(tester);
      expect(robot.categoriesBadge.isLabelVisible, isFalse);
    });

    /// H1 fix pass, finding 7: a list with entries handed to the report keeps
    /// only its own part — the badge, the narrowed glyph, the picker's ticks
    /// and what a Done stores all read that part.
    group('a list with entries', () {
      setUp(() {
        CalendarCategories.updateCache([
          ...CalendarCategories.all,
          const CalendarCategory(
            id: 'p-night',
            name: 'Night shift',
            colorValue: 0xFF8E24AA,
            iconKey: 'work',
            sortOrder: 0,
            isBuiltIn: false,
            fromPartner: true,
          ),
        ]);
      });

      Finder pickRow(String id) =>
          find.bySemanticsIdentifier(SemanticsIds.categoryPickRow(id));

      for (final ids in const [
        {CategoryAllowlist.mineEntry},
        {CategoryAllowlist.partnerEntry},
        {CategoryAllowlist.mineEntry, 'p-night'},
      ]) {
        testWidgets('$ids reads as every category', (tester) async {
          final robot = await open(tester, categoryIds: ids);
          expect(robot.categoriesBadge.isLabelVisible, isFalse);
          expect((robot.state as ReportReady).categoryIds, isEmpty);
        });
      }

      testWidgets('{gym, *partner} is gym alone: badged 1, ticked alone, '
          'stored as a plain list', (tester) async {
        final robot = await open(
          tester,
          categoryIds: const {'gym', CategoryAllowlist.partnerEntry},
        );
        expect(robot.categoriesBadge.isLabelVisible, isTrue);
        expect((robot.categoriesBadge.label! as Text).data, '1');

        await tester.tap(robot.byId(SemanticsIds.reportCategoriesOpen));
        await tester.pumpAndSettle();
        expect(pickRow('p-night'), findsNothing, reason: 'mine only (D15)');
        final gym = tester.widget<FormCheckRow>(
          find.ancestor(
            of: pickRow('gym'),
            matching: find.byType(FormCheckRow),
          ),
        );
        expect(gym.checked, isTrue);
        final rest = tester.widget<FormCheckRow>(
          find.ancestor(
            of: pickRow('cardio'),
            matching: find.byType(FormCheckRow),
          ),
        );
        expect(rest.checked, isFalse);

        await tester.tap(pickRow('cardio'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.categoryPickDone),
        );
        await tester.pumpAndSettle();
        expect((robot.state as ReportReady).categoryIds, {'gym', 'cardio'});
        expect((robot.categoriesBadge.label! as Text).data, '2');
      });
    });
  });

  group('Period menu', () {
    testWidgets('lists the eleven rows by id in order, Last year after This '
        'year, no All time', (tester) async {
      final robot = await open(tester);
      await robot.openPeriodMenu();
      expect(
        [
          for (final row in tester.widgetList<FormMenuItemRow>(
            find.byType(FormMenuItemRow),
          ))
            row.identifier,
        ],
        [
          SemanticsIds.reportPeriodThisWeek,
          SemanticsIds.reportPeriodLastWeek,
          SemanticsIds.reportPeriodNextWeek,
          SemanticsIds.reportPeriodThisMonth,
          SemanticsIds.reportPeriodLastMonth,
          SemanticsIds.reportPeriodNextMonth,
          SemanticsIds.reportPeriodThisYear,
          SemanticsIds.reportPeriodLastYear,
          SemanticsIds.reportPeriodLast12Months,
          SemanticsIds.reportPeriodLast90Days,
          SemanticsIds.reportPeriodCustom,
        ],
      );
      final lastYear = tester.widget<FormMenuItemRow>(
        find.byWidgetPredicate(
          (w) =>
              w is FormMenuItemRow &&
              w.identifier == SemanticsIds.reportPeriodLastYear,
        ),
      );
      expect(lastYear.icon, Icons.today_rounded);
      expect(lastYear.label, robot.l10n.reportPeriodLastYear);
      await robot.closeMenu();
    });

    testWidgets('Last year folds the year before; the menu checks it, ◄ / ► '
        'step years and Today returns to it', (tester) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [
            gym,
            todo,
            CalendarEvent(
              id: 'e-run',
              title: 'Run',
              categoryId: 'gym',
              startDate: DateTime.utc(2024, 5, 4),
              rule: const OneTimeRecurrence(),
            ),
          ],
          focusedDay: today,
          selectedDay: today,
        ),
      );
      final robot = await open(tester);
      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodLastYear);
      expect(robot.nav.title, '2025');
      expect(
        (robot.state as ReportShown).period,
        const OverviewYearPeriod(2025),
      );
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodLastYear);
      await robot.closeMenu();

      await robot.tapId(SemanticsIds.reportNavPrevious);
      expect(robot.nav.title, '2024');
      await robot.tapId(SemanticsIds.reportNavNext);
      await robot.tapId(SemanticsIds.reportNavNext);
      expect(robot.nav.title, '2026');
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodThisYear);
      await robot.closeMenu();

      await robot.tapId(SemanticsIds.reportNavToday);
      expect(robot.nav.title, '2025');
    });

    testWidgets('at the calendar\'s first year Last year is This year, and '
        'the menu checks This year', (tester) async {
      // The fixture's events all start in 2026: no year lies before it.
      final robot = await open(tester);
      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodLastYear);
      expect(robot.nav.title, '2026');
      expect(
        (robot.state as ReportShown).period,
        OverviewYearPeriod(today.year),
      );
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodThisYear);
      await robot.closeMenu();
    });

    testWidgets('checks This week, then Last week, and Custom for a span', (
      tester,
    ) async {
      final robot = await open(
        tester,
        period: OverviewPeriod.thisWeek(
          today: today,
          weekStart: CalendarWeekStart.monday,
        ),
      );
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodThisWeek);
      await robot.pickPeriod(SemanticsIds.reportPeriodLastWeek);
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodLastWeek);
      await robot.closeMenu();
      // A step back from last week is no row of the menu.
      await tester.tap(robot.byId(SemanticsIds.reportNavPrevious));
      await tester.pumpAndSettle();
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodCustom);
      await robot.closeMenu();
    });

    testWidgets('a custom span checks Custom', (tester) async {
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 3, 3),
          DateTime.utc(2026, 3, 17),
        ),
      );
      await robot.openPeriodMenu();
      expect(robot.checkedPeriodId, SemanticsIds.reportPeriodCustom);
      await robot.closeMenu();
    });
  });

  group('the year in review (S6 §2.1)', () {
    final busiestMonth = SemanticsIds.reportYearRecord('busiest-month');
    Finder anyYearId() => find.bySemanticsIdentifier(RegExp('^report-year-'));

    testWidgets('This year draws Records and Months; a strip\'s tap pushes '
        'its category\'s detail by month, the body unmoved and no group '
        'opened (D14); a month pick draws no year card', (tester) async {
      final robot = await open(tester);
      expect(anyYearId(), findsNothing);

      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodThisYear);
      expect(robot.nav.title, '2026');
      await robot.reveal(robot.byId(busiestMonth));
      expect(robot.byId(busiestMonth), findsOneWidget);
      final strip = robot.byId(SemanticsIds.reportYearMonths('gym'));
      await robot.reveal(strip);
      expect(strip, findsOneWidget);

      final report = (robot.state as ReportShown).shown!;
      final folds = tester.widget<ReportBody>(find.byType(ReportBody)).folds;
      final wasOpen = folds.isOpen(ReportCard.categories, 'gym');
      final scroll = robot.scroll;
      final offset = scroll.offset;
      await tester.tap(strip);
      await tester.pumpAndSettle();
      expect(
        robot.detailSubject,
        ReportTimeDetail(
          const ReportScopeCategory('gym'),
          measure: ReportTimeDetail.measureOfPrimary(
            report.measures['gym']!.primary,
          ),
          unit: ReportTrendUnit.month,
        ),
      );
      expect(robot.detailReadsReportBloc, isTrue);
      expect(scroll.offset, offset);
      expect(folds.isOpen(ReportCard.categories, 'gym'), wasOpen);
      expect(tester.takeException(), isNull);
      await robot.backFromDetail();
      expect(robot.scroll.offset, offset);

      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodThisMonth);
      expect(robot.nav.title, 'October 2026');
      robot.scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(anyYearId(), findsNothing);
    });

    testWidgets('a Records row hands the overview the record\'s days over the '
        'page\'s categories: the list is its page (D14)', (tester) async {
      final robot = await open(tester);
      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodThisYear);
      final record = (robot.state as ReportShown).shown!.year!.records
          .firstWhere((record) => record.kind == ReportRecordKind.busiestMonth);
      expect(record.categoryId, isNull);
      final look = await robot.showAsListAndLeave(id: busiestMonth);
      expect(look?.start, record.start);
      expect(look?.end, record.end ?? record.start);
      expect(look?.categoryIds, isEmpty);
    });

    testWidgets('Last year draws the block for the year before', (
      tester,
    ) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [
            gym,
            todo,
            for (final day in [4, 11, 18, 21, 25])
              CalendarEvent(
                id: 'e-run-$day',
                title: 'Run',
                categoryId: 'gym',
                startDate: DateTime.utc(2025, 3, day),
                rule: const OneTimeRecurrence(),
              ),
          ],
          focusedDay: today,
          selectedDay: today,
        ),
      );
      final robot = await open(tester);
      await robot.openPeriodMenu();
      await robot.pickPeriod(SemanticsIds.reportPeriodLastYear);
      expect(robot.nav.title, '2025');
      final report = (robot.state as ReportShown).shown!;
      expect(report.year, isNotNull);
      expect(report.span.start, DateTime.utc(2025, 1, 1));
      await robot.reveal(robot.byId(busiestMonth));
      expect(robot.byId(busiestMonth), findsOneWidget);
      await robot.reveal(robot.byId(SemanticsIds.reportYearMonths('gym')));
      expect(robot.byId(SemanticsIds.reportYearMonths('gym')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Totals', () {
    testWidgets('a past month over every category draws the five tiles '
        '(D15) and the caption', (tester) async {
      final robot = await open(tester);
      expect(robot.tiles, [
        ReportTile.events,
        ReportTile.attended,
        ReportTile.missed,
        ReportTile.hours,
        ReportTile.tasks,
      ]);
      expect(
        robot.caption,
        'To ${DateFormat.MMMMd('en').format(DateTime.utc(2026, 3, 31))}'
        ' · against February 2026',
      );
      expect(robot.nav.title, 'March 2026');
      expect(robot.nav.subtitle, '31 events · 1 missed');
    });

    testWidgets('the Attended tile speaks its value, share and change', (
      tester,
    ) async {
      final robot = await open(tester);
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(robot.tile(ReportTile.attended)).label,
        'Attended, 30 of 31, 97 percent, 2 more than February 2026',
      );
      handle.dispose();
    });

    testWidgets('an untimed to-do category has no Hours tile', (tester) async {
      final robot = await open(tester, categoryIds: {'other'});
      expect(robot.tiles, [ReportTile.events, ReportTile.tasks]);
    });

    testWidgets('a future month reads as a plan: Planned · Hours · Tasks, '
        'no caption', (tester) async {
      final robot = await open(
        tester,
        period: OverviewMonthPeriod(today.year + 1, 3),
      );
      expect(robot.tiles, [
        ReportTile.planned,
        ReportTile.hours,
        ReportTile.tasks,
      ]);
      expect(robot.caption, isNull);
      expect(robot.nav.subtitle, '31 planned · 31 h');
    });

    testWidgets('an empty period says so and mutes its values', (tester) async {
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2025, 6),
      );
      expect(
        robot.caption,
        'June 2025${ReportLabels.separator}Nothing happened',
      );
      expect(robot.footerRow(SemanticsIds.reportShare).onTap, isNull);
    });
  });

  group('footer', () {
    testWidgets('three rows by id, all live; Send monthly on a month', (
      tester,
    ) async {
      final robot = await open(tester);
      await robot.reveal(robot.byId(SemanticsIds.reportSend));
      expect(robot.footerRow(SemanticsIds.reportShowList).onTap, isNotNull);
      expect(robot.footerRow(SemanticsIds.reportShare).onTap, isNotNull);
      final send = robot.footerRow(SemanticsIds.reportSend);
      expect(send.onTap, isNotNull);
      expect(send.label, 'Send me this report monthly');
    });

    testWidgets('Share hands the import/export bloc the report shown as '
        'Markdown, named for its span (K)', (tester) async {
      final robot = await open(tester);
      final share = robot.byId(SemanticsIds.reportShare);
      await robot.reveal(share);
      await tester.tap(share);
      await tester.pump();
      final request = importExport.texts.single;
      expect(request.fileName, 'anta_report_20260301-20260331.md');
      expect(request.format, ExportFormat.markdown);
      expect(request.share, isTrue);
      expect(request.text, startsWith('# Report${ReportLabels.separator}'));
      expect(request.text, contains('March 2026'));
      expect(request.text, contains('## Totals\n'));
      expect(request.text, contains('### Gym'));
    });

    testWidgets('the shared text is the Markdown of the report shown, with '
        'its comparison (D46)', (tester) async {
      final robot = await open(tester, alwaysUse24HourFormat: true);
      // Read while the Totals card the robot reads it through is on screen.
      final l10n = robot.l10n;
      final share = robot.byId(SemanticsIds.reportShare);
      await robot.reveal(share);
      await tester.tap(share);
      await tester.pump();
      final report = (robot.state as ReportReady).report;
      final text = importExport.texts.single.text;
      expect(
        text,
        ReportMarkdown.render(
          report,
          ReportLabels(l10n),
          use24Hour: true,
          periodName: 'March 2026',
          against: 'February 2026',
        ),
      );
      expect(text, contains('against February 2026'));
    });

    testWidgets('two taps on Share start one export (D46)', (tester) async {
      final robot = await open(tester);
      final share = robot.byId(SemanticsIds.reportShare);
      await robot.reveal(share);
      await tester.tap(share);
      await tester.pump();
      await tester.tap(share);
      await tester.pump();
      expect(importExport.texts, hasLength(1));
    });

    testWidgets('Share while the ⋮\'s events export is pending starts '
        'nothing (D46)', (tester) async {
      final robot = await open(tester);
      await robot.tapId(SemanticsIds.reportMore);
      await tester.pumpAndSettle();
      await robot.tapId(SemanticsIds.calendarExport);
      await tester.pumpAndSettle();
      expect(importExport.calendars, hasLength(1));
      final share = robot.byId(SemanticsIds.reportShare);
      await robot.reveal(share);
      await tester.tap(share);
      await tester.pump();
      expect(importExport.texts, isEmpty);
    });

    testWidgets('Send on a week opens the digest sheet as a week report over '
        "the report's categories; Save hands the calendar a new one on the "
        "week's first day at the alerts' default time (J, D45)", (
      tester,
    ) async {
      final robot = await open(
        tester,
        period: OverviewWeekPeriod(DateTime.utc(2026, 3, 2)),
        categoryIds: {'gym'},
      );
      await robot.send();
      final sheet = DigestSheetRobot(tester);

      expect(sheet.isOpen, isTrue);
      expect(find.text('New digest'), findsOneWidget);
      expect(sheet.showsValue, 'The week just ended');
      expect(sheet.cadenceValue, 'Week');
      expect(sheet.anchorValue, 'Monday');
      expect(sheet.categoriesValue, 'Gym');
      expect(sheet.timeValue, '9:00 AM');

      await sheet.save();
      expect(sheet.isOpen, isFalse);
      expect((bloc as _RecordingCalendarBloc).savedDigests, [
        const EventDigest(
          id: '',
          cadence: DigestCadence.weeklyReport,
          anchor: DateTime.monday,
          minute: kDefaultAlertDayMinute,
          categoryIds: {'gym'},
        ),
      ]);
      expect(kDefaultAlertDayMinute, 9 * 60);
    });

    for (final canDeliver in [true, false]) {
      testWidgets('what Send asks for after its Save on '
          '${PermissionAskProbe.deviceName(canDeliver: canDeliver)}', (
        tester,
      ) async {
        final probe = PermissionAskProbe.bind(tester, canDeliver: canDeliver);
        final robot = await open(tester);
        await robot.send();
        await DigestSheetRobot(tester).save();

        expect((bloc as _RecordingCalendarBloc).savedDigests, hasLength(1));
        await probe.expectAnswer();
      });
    }

    testWidgets("a Sunday week start fires the week report on Sunday", (
      tester,
    ) async {
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      final robot = await open(
        tester,
        period: OverviewWeekPeriod(DateTime.utc(2026, 3, 1)),
      );
      await robot.send();

      expect(DigestSheetRobot(tester).anchorValue, 'Sunday');
    });

    testWidgets('Send on a month, or on any other period, opens a month '
        'report on the 1st', (tester) async {
      for (final period in [
        march,
        OverviewCustomPeriod(
          DateTime.utc(2026, 3, 3),
          DateTime.utc(2026, 3, 20),
        ),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final robot = await open(tester, period: period);
        await robot.reveal(robot.byId(SemanticsIds.reportSend));
        expect(
          robot.footerRow(SemanticsIds.reportSend).label,
          'Send me this report monthly',
        );
        await robot.send();
        final sheet = DigestSheetRobot(tester);

        expect(sheet.showsValue, 'The month just ended');
        expect(sheet.anchorValue, '1st');
        expect(sheet.categoriesValue, 'Events');
        await sheet.close();
        expect(sheet.isOpen, isFalse);
      }
      expect((bloc as _RecordingCalendarBloc).savedDigests, isEmpty);
    });

    testWidgets('at the digest cap Send is disabled where it stands: 38 %, '
        'marked so, and a tap opens nothing (D45)', (tester) async {
      EventDigests.updateCache(
        List.unmodifiable([
          for (var i = 0; i < kDigestHorizon.maxDigests; i++)
            EventDigest(id: 'd$i', sortOrder: i),
        ]),
      );
      addTearDown(EventDigests.resetCache);
      final robot = await open(tester);
      final send = robot.byId(SemanticsIds.reportSend);
      await robot.reveal(send);

      expect(robot.footerRow(SemanticsIds.reportSend).onTap, isNull);
      expect(
        tester
            .widgetList<Opacity>(
              find.descendant(of: send, matching: find.byType(Opacity)),
            )
            .first
            .opacity,
        FormMetrics.disabledOpacity,
      );
      final data = tester.getSemantics(send).getSemanticsData();
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);

      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(DigestSheetRobot(tester).isOpen, isFalse);
      expect((bloc as _RecordingCalendarBloc).savedDigests, isEmpty);
    });

    testWidgets("a report digest's tap over a live report serves its look: "
        'the band shows the week, the allowlist is the digest\'s (D43)', (
      tester,
    ) async {
      final robot = ReportRobot(tester);
      await robot.open(
        bloc: bloc,
        importExport: importExport,
        service: service,
        clock: clock,
        nextFrame: nextFrame,
        look: (period: march, categoryIds: const {}),
        surface: const Size(360, 780),
        stamped: true,
      );
      expect(robot.isReady, isTrue);
      expect(robot.nav.title, 'March 2026');
      addTearDown(() => AppNavigator.pendingReportLook.value = null);

      await AppNavigator.toCalendarReportLook(
        start: DateTime.utc(2026, 10, 19),
        end: DateTime.utc(2026, 10, 25),
        categoryIds: {'gym'},
      );
      for (var i = 0; i < 30 && !robot.isReady; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();

      expect(AppNavigator.pendingReportLook.value, isNull);
      final state = robot.state as ReportShown;
      expect(state.period, OverviewWeekPeriod(DateTime.utc(2026, 10, 19)));
      expect(state.categoryIds, {'gym'});
      expect(
        robot.nav.title,
        ReportLabels(robot.l10n).periodName(state.period),
      );
      expect(robot.nav.title, isNot('March 2026'));
    });

    testWidgets('Send reads weekly on a week', (tester) async {
      final robot = await open(
        tester,
        period: OverviewWeekPeriod(DateTime.utc(2026, 3, 2)),
      );
      await robot.reveal(robot.byId(SemanticsIds.reportSend));
      expect(
        robot.footerRow(SemanticsIds.reportSend).label,
        'Send me this report weekly',
      );
    });

    testWidgets('de and ro at 2.0 on 360: the Send row\'s label stays at two '
        'lines, weekly and monthly (D44)', (tester) async {
      final week = OverviewWeekPeriod(DateTime.utc(2026, 3, 2));
      for (final (period, locale, label) in [
        (march, 'de', 'Monatlich zusenden'),
        (week, 'de', 'Wöchentlich zusenden'),
        (march, 'ro', 'Trimite raportul lunar'),
        (week, 'ro', 'Trimite raportul săptămânal'),
      ]) {
        final robot = await open(
          tester,
          period: period,
          locale: Locale(locale),
          textScale: 2.0,
        );
        final send = robot.byId(SemanticsIds.reportSend);
        await robot.reveal(send);
        expect(robot.footerRow(SemanticsIds.reportSend).label, label);
        final paragraph = tester
            .renderObjectList<RenderParagraph>(
              find.descendant(of: send, matching: find.byType(RichText)),
            )
            .singleWhere((p) => p.text.toPlainText() == label);
        // A replica with no line cap: the lines the label needs, not the
        // lines it is allowed.
        final painter = TextPainter(
          text: paragraph.text,
          textScaler: paragraph.textScaler,
          textDirection: paragraph.textDirection,
        )..layout(maxWidth: paragraph.size.width);
        addTearDown(painter.dispose);
        expect(painter.computeLineMetrics().length, lessThanOrEqualTo(2));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  group('geometry', () {
    testWidgets('en 1.0 at 360: two columns, tiles of 98, a five-tile card '
        'of 296', (tester) async {
      final robot = await open(tester);
      final events = robot.tileRect(ReportTile.events);
      final attended = robot.tileRect(ReportTile.attended);
      expect(events.height, closeTo(98, 1));
      expect(attended.top, events.top, reason: 'two columns');
      expect(
        robot.tileRect(ReportTile.tasks).width,
        closeTo(robot.totalsRect.width, 1),
        reason: 'the odd last tile takes the full width',
      );
      expect(robot.totalsRect.height, closeTo(296, 1));
    });

    testWidgets('en 1.3: tiles of 118', (tester) async {
      final robot = await open(tester, textScale: 1.3);
      expect(robot.tileRect(ReportTile.events).height, closeTo(118, 1));
    });

    testWidgets('de 1.3 at 360: one column', (tester) async {
      final robot = await open(
        tester,
        locale: const Locale('de'),
        textScale: 1.3,
      );
      final events = robot.tileRect(ReportTile.events);
      final attended = robot.tileRect(ReportTile.attended);
      expect(attended.top, greaterThan(events.top));
      expect(events.width, closeTo(robot.totalsRect.width, 1));
    });

    testWidgets('2.0 at 360: one column, tiles of 168', (tester) async {
      final robot = await open(tester, textScale: 2.0);
      final events = robot.tileRect(ReportTile.events);
      expect(events.height, closeTo(168, 1));
      expect(events.width, closeTo(robot.totalsRect.width, 1));
    });

    testWidgets('de at 2.0 on 360 × 780 lays out with no exception', (
      tester,
    ) async {
      await open(tester, locale: const Locale('de'), textScale: 2.0);
      expect(tester.takeException(), isNull);
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      )) {
        expect(paragraph.debugHasOverflowShader, isFalse);
      }
    });

    testWidgets('dark theme draws the same card', (tester) async {
      final robot = await open(tester, brightness: Brightness.dark);
      expect(robot.totalsRect.height, closeTo(296, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the body pads its bottom by bodyBottom and the larger inset', (
      tester,
    ) async {
      final robot = await open(
        tester,
        viewPadding: const EdgeInsets.only(bottom: 24),
      );
      expect(robot.bodyPadding.bottom, FormMetrics.bodyBottom + 24);

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(robot.bodyPadding.bottom, FormMetrics.bodyBottom + 320);
    });

    testWidgets('one Scrollable on the page', (tester) async {
      await open(tester);
      expect(find.byType(Scrollable), findsOneWidget);
    });
  });

  group('Totals columns (D37)', () {
    /// The tile's value line and detail line as drawn.
    ({String value, String detail}) linesOf(
      WidgetTester tester,
      ReportRobot robot,
      ReportTile tile,
    ) {
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: robot.tile(tile), matching: find.byType(Text)),
          )
          .toList();
      return (value: texts[1].textSpan!.toPlainText(), detail: texts[2].data!);
    }

    String spoken(WidgetTester tester, ReportRobot robot) {
      final handle = tester.ensureSemantics();
      final label = tester.getSemantics(robot.tile(ReportTile.attended)).label;
      handle.dispose();
      return label;
    }

    testWidgets('en 1.0, stage 1: two columns, "of" in the value', (
      tester,
    ) async {
      final robot = await open(tester);
      expect(
        robot.tileRect(ReportTile.attended).top,
        robot.tileRect(ReportTile.events).top,
      );
      final lines = linesOf(tester, robot, ReportTile.attended);
      expect(lines.value, '30 of 31');
      expect(lines.detail, startsWith('97 %'));
      expect(robot.totalsRect.height, closeTo(296, 1));
    });

    for (final (name, locale, scale, of) in [
      ('de 1.0', const Locale('de'), 1.0, 'von 31'),
      ('en 1.3', const Locale('en'), 1.3, 'of 31'),
    ]) {
      testWidgets('$name, stage 2: two columns, the bare figure, "of" '
          'leading the detail, the same spoken label', (tester) async {
        final robot = await open(tester, locale: locale, textScale: scale);
        expect(
          robot.tileRect(ReportTile.attended).top,
          robot.tileRect(ReportTile.events).top,
          reason: 'two columns',
        );
        final attended = linesOf(tester, robot, ReportTile.attended);
        expect(attended.value, '30');
        expect(attended.detail, startsWith('$of${ReportLabels.separator}'));
        final tasks = linesOf(tester, robot, ReportTile.tasks);
        expect(tasks.value, '1');
        expect(
          tasks.detail,
          startsWith(locale.languageCode == 'de' ? 'von 3' : 'of 3'),
        );
        final label = spoken(tester, robot);
        expect(
          label,
          contains(locale.languageCode == 'de' ? '30 von 31' : '30 of 31'),
        );
      });
    }

    testWidgets('the spoken label is the same in stage 1 and stage 2', (
      tester,
    ) async {
      var robot = await open(tester);
      final stage1 = spoken(tester, robot);
      await tester.pumpWidget(const SizedBox.shrink());
      robot = await open(tester, textScale: 1.3);
      expect(spoken(tester, robot), stage1);
    });

    testWidgets('de 1.0: the five-tile card keeps 296 in stage 2', (
      tester,
    ) async {
      final robot = await open(tester, locale: const Locale('de'));
      expect(robot.tileRect(ReportTile.events).height, closeTo(98, 1));
      expect(robot.totalsRect.height, closeTo(296, 1));
    });

    testWidgets('de 1.3, stage 3: the hours template does not fit, one '
        'column with the full value', (tester) async {
      final robot = await open(
        tester,
        locale: const Locale('de'),
        textScale: 1.3,
      );
      expect(
        robot.tileRect(ReportTile.attended).top,
        greaterThan(robot.tileRect(ReportTile.events).top),
      );
      expect(linesOf(tester, robot, ReportTile.attended).value, '30 von 31');
    });

    testWidgets('2.0, stage 3: one column with the full value', (tester) async {
      final robot = await open(tester, textScale: 2.0);
      expect(
        robot.tileRect(ReportTile.events).width,
        closeTo(robot.totalsRect.width, 1),
      );
      expect(linesOf(tester, robot, ReportTile.attended).value, '30 of 31');
    });
  });

  group('Over time', () {
    final thisWeek =
        OverviewPeriod.thisWeek(
              today: today,
              weekStart: CalendarWeekStart.monday,
            )
            as OverviewWeekPeriod;
    DateTime weeksFrom(int weeks) => DateTime.utc(
      thisWeek.start.year,
      thisWeek.start.month,
      thisWeek.start.day + 7 * weeks,
    );
    Finder chart() => find.byType(ReportTrendChart);

    testWidgets('a past month draws the chart under its OVER TIME label, '
        'between the Totals caption and the footer', (tester) async {
      // Tall enough that the Categories card leaves the label on stage.
      final robot = await open(tester, surface: const Size(360, 1600));
      expect(chart(), findsOneWidget);
      expect(find.text('OVER TIME'), findsOneWidget);
      final label = tester.getRect(find.text('OVER TIME'));
      expect(label.top, greaterThan(robot.totalsRect.bottom));
      expect(tester.getRect(chart()).top, greaterThan(label.bottom));
      await tester.scrollUntilVisible(
        robot.byId(SemanticsIds.reportShowList),
        200,
      );
      expect(
        tester.getRect(robot.byId(SemanticsIds.reportShowList)).top,
        greaterThan(tester.getRect(chart()).bottom),
      );
      expect(find.byType(Scrollable), findsOneWidget);
    });

    testWidgets('last week draws the chart, one column per day', (
      tester,
    ) async {
      await open(tester, period: OverviewWeekPeriod(weeksFrom(-1)));
      expect(chart(), findsOneWidget);
      final trend = tester.widget<ReportTrendChart>(chart()).trend;
      expect(trend.unit, ReportTrendUnit.day);
      expect(trend.buckets, hasLength(DateTime.daysPerWeek));
    });

    testWidgets('next week is a plan: no chart, no label', (tester) async {
      await open(tester, period: OverviewWeekPeriod(weeksFrom(1)));
      expect(chart(), findsNothing);
      expect(find.text('OVER TIME'), findsNothing);
    });

    testWidgets('under four happened occurrences there is no chart', (
      tester,
    ) async {
      // The to-do category holds one occurrence in March.
      await open(tester, categoryIds: {'other'});
      expect(chart(), findsNothing);
      expect(find.text('OVER TIME'), findsNothing);
    });

    testWidgets('the chart folds nothing through frames', (tester) async {
      final robot = await open(tester);
      await robot.reveal(chart());
      expect(chart(), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(service.foldCount, 1);
    });

    testWidgets('German at 2.0 and the dark theme lay the chart out', (
      tester,
    ) async {
      await open(tester, locale: const Locale('de'), textScale: 2.0);
      // Below the fold at 2.0: the sliver is built once scrolled to.
      await tester.scrollUntilVisible(chart(), 200);
      expect(chart(), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(service.foldCount, 1, reason: 'a scroll folds nothing');
      await tester.pumpWidget(const SizedBox.shrink());

      final robot = await open(tester, brightness: Brightness.dark);
      await robot.reveal(chart());
      expect(chart(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('opening', () {
    testWidgets('a plain open with nothing stored is This month', (
      tester,
    ) async {
      final robot = await open(tester, plain: true);
      expect(robot.nav.title, 'October 2026');
      expect((robot.state as ReportReady).categoryIds, isEmpty);
    });

    testWidgets('a plain open reads the stored period and categories', (
      tester,
    ) async {
      await settings.setCalendarReportPeriod(
        const OverviewRollingPeriod(OverviewRollingPreset.last90Days),
        today: today,
      );
      await settings.setCalendarReportCategories({'gym'});
      final robot = await open(tester, plain: true);
      expect(robot.nav.title, robot.l10n.overviewPeriodLast90Days);
      expect((robot.state as ReportReady).categoryIds, {'gym'});
    });

    testWidgets('a look opened under a stored filter link gets ready, its '
        'list written into the owner\'s filter (linked views §4.4)', (
      tester,
    ) async {
      await storeLinks(tester, [
        CalendarViewLink(
          CalendarViewPage.overview,
          CalendarViewPage.report,
          filters: true,
        ),
      ]);
      final robot = await open(tester, categoryIds: {'gym'});
      expect((robot.state as ReportReady).categoryIds, {'gym'});
      final stored = CalendarGridFilters.decode(
        await tester.runAsync<String?>(
          () =>
              db.userSettingsDao.getValue(SettingsKeys.calendarOverviewFilters),
        ),
      );
      expect(stored.hiddenCategoryIds, contains('other'));
      expect(stored.hiddenCategoryIds, isNot(contains('gym')));
    });

    testWidgets('the Categories button is read as its tooltip alone, the '
        'badge excluded', (tester) async {
      final robot = await open(tester, categoryIds: {'gym'});
      final handle = tester.ensureSemantics();
      final data = tester
          .getSemantics(robot.byId(SemanticsIds.reportCategoriesOpen))
          .getSemanticsData();
      expect(data.tooltip, robot.l10n.calendarCategories);
      expect(data.label, isEmpty, reason: 'the badge\'s "1" is not read');
      handle.dispose();
    });
  });

  group('the comparison (D36.3)', () {
    testWidgets('a month so far is compared with the same days of the month '
        'before, named by their span', (tester) async {
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        at: () => DateTime(2026, 10, 15, 10),
      );
      expect(robot.caption, contains('against Sep 1 – Sep 15, 2026'));
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(robot.tile(ReportTile.attended)).label,
        endsWith('than Sep 1 – Sep 15, 2026'),
      );
      handle.dispose();
    });

    testWidgets('a past month is compared with the whole month before, by '
        'its name', (tester) async {
      final robot = await open(tester);
      expect(robot.caption, contains('against February 2026'));
    });
  });

  group('Compare with (S5)', () {
    /// Five sessions in March 2025: the calendar's first year reaches back
    /// to it, so Same period last year is offered, and they are enough
    /// (`trendMinOccurrences`) for last year's fold to draw the ticks.
    final lastMarch = [
      for (final day in [4, 11, 18, 21, 25])
        CalendarEvent(
          id: 'e-run-$day',
          title: 'Run',
          categoryId: 'gym',
          startDate: DateTime.utc(2025, 3, day),
          rule: const OneTimeRecurrence(),
        ),
    ];

    void seedLastYear() {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [gym, todo, ...lastMarch],
          focusedDay: today,
          selectedDay: today,
        ),
      );
    }

    /// Saves a view over Other through the real service, in real async:
    /// the database never answers under the test's fake clock.
    Future<OverviewView> saveView(WidgetTester tester, String name) async =>
        (await tester.runAsync(
          () => views.create(
            name: name,
            period: const OverviewYearPeriod(2026),
            options: OverviewListOptions.defaults,
            categoryIds: const {'other'},
          ),
        ))!;

    Finder compareFinder(ReportRobot robot) =>
        robot.byId(SemanticsIds.reportCompare);

    FormMenuRow compareRow(WidgetTester tester) => tester.widget<FormMenuRow>(
      find.byWidgetPredicate(
        (w) => w is FormMenuRow && w.identifier == SemanticsIds.reportCompare,
      ),
    );

    List<String?> itemIds(WidgetTester tester) => [
      for (final item in compareRow(tester).items) item.identifier,
    ];

    /// Opens the footer's Compare with menu and picks [id], then lets the
    /// refold land.
    Future<void> pick(WidgetTester tester, ReportRobot robot, String id) async {
      await robot.reveal(compareFinder(robot));
      await tester.tap(compareFinder(robot));
      await tester.pumpAndSettle();
      await tester.tap(robot.byId(id));
      await tester.pumpAndSettle();
    }

    /// Back to the top, where the Totals card and its caption are built.
    Future<void> toTop(WidgetTester tester, ReportRobot robot) async {
      robot.scroll.jumpTo(0);
      await tester.pump();
    }

    testWidgets('the footer\'s row reads Previous period on open; Same '
        'period last year refolds against March 2025 and ticks the trend', (
      tester,
    ) async {
      seedLastYear();
      final robot = await open(tester);
      await robot.reveal(compareFinder(robot));
      expect(compareFinder(robot), findsOneWidget);
      expect(compareRow(tester).label, 'Compare with');
      expect(compareRow(tester).value, 'Previous period');
      expect((robot.state as ReportReady).compare, ReportCompare.previous);

      await pick(tester, robot, SemanticsIds.reportCompareLastYear);
      final ready = robot.state as ReportReady;
      expect(ready.compare, ReportCompare.lastYear);
      expect(ready.compareView, isNull);
      expect(ready.report.compare, ReportCompare.lastYear);
      expect(ready.report.compared, isNotNull);
      await robot.reveal(compareFinder(robot));
      expect(compareRow(tester).value, 'Same period last year');

      await toTop(tester, robot);
      expect(robot.caption, contains('against March 2025'));
      await robot.reveal(robot.byId(SemanticsIds.reportTrend));
      expect(find.text('Last year'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a saved view is listed by id; picking it draws its Totals '
        'card beside the page\'s, no deltas, "beside" its name; deleted, it '
        'falls back to Previous period on the next fold', (tester) async {
      final view = await saveView(tester, 'Errands');
      final robot = await open(tester);
      // Read while the robot's one Totals card is the only one.
      final words = ReportLabels(robot.l10n);
      await robot.reveal(compareFinder(robot));
      expect(itemIds(tester), [
        SemanticsIds.reportComparePrevious,
        SemanticsIds.reportCompareLastYear,
        SemanticsIds.reportCompareView(view.id),
      ]);

      await pick(tester, robot, SemanticsIds.reportCompareView(view.id));
      final ready = robot.state as ReportReady;
      expect(ready.compare, ReportCompare.view);
      expect(ready.compareView?.id, view.id);
      expect(ready.report.compare, ReportCompare.view);
      await robot.reveal(compareFinder(robot));
      expect(compareRow(tester).value, 'Errands');

      await toTop(tester, robot);
      expect(
        robot.byId(SemanticsIds.reportViewTile(ReportTile.events.name)),
        findsOneWidget,
      );
      expect(robot.tile(ReportTile.events), findsOneWidget);
      final cards = tester
          .widgetList<ReportTotalsCard>(find.byType(ReportTotalsCard))
          .toList();
      expect(cards, hasLength(2));
      for (final card in cards) {
        expect(card.against, isNull);
        for (final tile in card.tiles) {
          expect(words.delta(tile), isNull, reason: '${tile.tile}');
        }
      }
      // The caption sits under the view's card, below the first screen.
      await robot.reveal(find.textContaining('beside Errands'));
      expect(robot.caption, contains('beside Errands'));
      expect(robot.caption, isNot(contains('against')));

      await tester.runAsync(() => views.delete(view.id));
      await robot.tapId(SemanticsIds.reportNavPrevious);
      await tester.pumpAndSettle();
      final after = robot.state as ReportReady;
      expect(after.compare, ReportCompare.previous);
      expect(after.compareView, isNull);
      expect(after.report.compare, ReportCompare.previous);
      await toTop(tester, robot);
      expect(find.byType(ReportTotalsCard), findsOneWidget);
      await robot.reveal(compareFinder(robot));
      expect(compareRow(tester).value, 'Previous period');
      expect(itemIds(tester).last, SemanticsIds.reportCompareNone);
    });

    testWidgets('the menu lists the views the state holds, in its order', (
      tester,
    ) async {
      final errands = await saveView(tester, 'Errands');
      final work = await saveView(tester, 'Work');
      final robot = await open(tester);
      final state = robot.state as ReportReady;
      expect({for (final view in state.views) view.id}, {errands.id, work.id});
      await robot.reveal(compareFinder(robot));
      expect(itemIds(tester), [
        SemanticsIds.reportComparePrevious,
        SemanticsIds.reportCompareLastYear,
        for (final view in state.views) SemanticsIds.reportCompareView(view.id),
      ]);
      expect(
        [for (final item in compareRow(tester).items.skip(2)) item.label],
        [for (final view in state.views) view.name],
      );
    });

    testWidgets('Share beside a saved view writes "beside" its name and no '
        'deltas (S5 I)', (tester) async {
      final view = await saveView(tester, 'Errands');
      final robot = await open(tester, alwaysUse24HourFormat: true);
      // Read while the Totals card the robot reads it through is on screen.
      final l10n = robot.l10n;
      await pick(tester, robot, SemanticsIds.reportCompareView(view.id));
      final share = robot.byId(SemanticsIds.reportShare);
      await robot.reveal(share);
      await tester.tap(share);
      await tester.pump();
      final report = (robot.state as ReportReady).report;
      expect(report.compare, ReportCompare.view);
      final text = importExport.texts.single.text;
      expect(
        text,
        ReportMarkdown.render(
          report,
          ReportLabels(l10n),
          use24Hour: true,
          periodName: 'March 2026',
          beside: 'Errands',
        ),
      );
      expect(text, contains('beside Errands'));
      expect(text, isNot(contains('against')));
    });

    testWidgets('with no saved views the menu holds a disabled "No saved '
        'views", which a tap leaves as it was', (tester) async {
      final robot = await open(tester);
      await robot.reveal(compareFinder(robot));
      final items = compareRow(tester).items;
      expect(itemIds(tester), [
        SemanticsIds.reportComparePrevious,
        SemanticsIds.reportCompareLastYear,
        SemanticsIds.reportCompareNone,
      ]);
      expect(items.last.label, 'No saved views');
      expect(items.last.enabled, isFalse);
      // The calendar starts in 2026: nothing a year back to compare with.
      expect(items[1].enabled, isFalse);

      await tester.tap(compareFinder(robot));
      await tester.pumpAndSettle();
      await tester.tap(
        robot.byId(SemanticsIds.reportCompareNone),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(robot.byId(SemanticsIds.reportCompareNone), findsOneWidget);
      expect((robot.state as ReportReady).compare, ReportCompare.previous);
      await robot.closeMenu();
    });

    testWidgets('a step keeps the choice: February is compared with '
        'February 2025', (tester) async {
      seedLastYear();
      final robot = await open(tester);
      await pick(tester, robot, SemanticsIds.reportCompareLastYear);
      await robot.tapId(SemanticsIds.reportNavPrevious);
      await tester.pumpAndSettle();
      expect(robot.nav.title, 'February 2026');
      final ready = robot.state as ReportReady;
      expect(ready.compare, ReportCompare.lastYear);
      expect(ready.report.compare, ReportCompare.lastYear);
      await robot.reveal(compareFinder(robot));
      expect(compareRow(tester).value, 'Same period last year');
      await toTop(tester, robot);
      expect(robot.caption, contains('against February 2025'));
    });

    testWidgets('a view saved while a page covered the report is listed once '
        'that page pops', (tester) async {
      final robot = await open(tester);
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      );
      await tester.pumpAndSettle();
      final view = await saveView(tester, 'Errands');
      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await robot.reveal(compareFinder(robot));
      expect(itemIds(tester).last, SemanticsIds.reportCompareView(view.id));
    });

    testWidgets('the period menu keeps its eleven rows, 496 dp of them at en '
        '1.0, with a view saved, and never scrolls at 360 × 780', (
      tester,
    ) async {
      await saveView(tester, 'Errands');
      final robot = await open(tester);
      await robot.openPeriodMenu();
      final rows = find.byType(FormMenuItemRow);
      expect(
        [
          for (final row in tester.widgetList<FormMenuItemRow>(rows))
            row.identifier,
        ],
        [
          SemanticsIds.reportPeriodThisWeek,
          SemanticsIds.reportPeriodLastWeek,
          SemanticsIds.reportPeriodNextWeek,
          SemanticsIds.reportPeriodThisMonth,
          SemanticsIds.reportPeriodLastMonth,
          SemanticsIds.reportPeriodNextMonth,
          SemanticsIds.reportPeriodThisYear,
          SemanticsIds.reportPeriodLastYear,
          SemanticsIds.reportPeriodLast12Months,
          SemanticsIds.reportPeriodLast90Days,
          SemanticsIds.reportPeriodCustom,
        ],
      );
      // A row's own box is its label line, the 44 dp pitch its padding: the
      // menu's surface holds every row and the menu's padding.
      final surface = tester.getRect(
        find.ancestor(of: rows.first, matching: find.byType(Material)).first,
      );
      expect(surface.height, closeTo(496, 1));
      for (var i = 0; i < 11; i++) {
        final row = tester.getRect(rows.at(i));
        expect(surface.top <= row.top && row.bottom <= surface.bottom, isTrue);
      }
      // The whole menu is on the screen: nothing in it waits for a scroll.
      expect(tester.getRect(rows.first).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(rows.at(10)).bottom, lessThanOrEqualTo(780));
      await robot.closeMenu();
    });
  });

  group('Show as list', () {
    testWidgets('hands the overview the clamped span and the categories', (
      tester,
    ) async {
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2025, 1, 1),
          DateTime.utc(2026, 6, 30),
        ),
        categoryIds: {'gym'},
      );
      final look = (await robot.showAsListAndLeave())!;
      expect(look.start, DateTime.utc(2025, 6, 30));
      expect(look.end, DateTime.utc(2026, 6, 30));
      expect(look.categoryIds, {'gym'});
    });
  });

  group('refold', () {
    /// Holds the next fold open until [release].
    void hold() => gate = Completer<void>();
    Future<void> release(WidgetTester tester) async {
      final held = gate!;
      gate = null;
      held.complete();
      await tester.pump();
      await tester.pump();
    }

    Future<void> stepBack(WidgetTester tester, ReportRobot robot) async {
      await robot.tapId(SemanticsIds.reportNavPrevious);
      await tester.pump();
      expect(robot.state, isA<ReportFolding>());
    }

    testWidgets('dims after 150 ms and absorbs taps; un-dims at once on '
        'Ready', (tester) async {
      final robot = await open(tester);
      hold();
      await stepBack(tester, robot);
      expect(robot.bodyOpacity, 1);
      expect(robot.bodyAbsorbsTaps, isFalse);

      await tester.pump(const Duration(milliseconds: 140));
      expect(robot.bodyOpacity, 1);
      await tester.pump(const Duration(milliseconds: 20));
      expect(robot.bodyOpacity, closeTo(0.6, 0.001));
      expect(robot.bodyAbsorbsTaps, isTrue);

      await release(tester);
      expect(robot.state, isA<ReportReady>());
      expect(robot.bodyOpacity, 1);
      expect(robot.bodyAbsorbsTaps, isFalse);
    });

    testWidgets('a fold landing under 150 ms never dims', (tester) async {
      final robot = await open(tester);
      hold();
      await stepBack(tester, robot);
      await tester.pump(const Duration(milliseconds: 100));
      await release(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(robot.bodyOpacity, 1);
      expect(robot.bodyAbsorbsTaps, isFalse);
    });

    testWidgets('the dim timer dies with the page', (tester) async {
      final robot = await open(tester);
      hold();
      await stepBack(tester, robot);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      gate!.complete();
      gate = null;
      expect(tester.takeException(), isNull);
    });

    testWidgets('while folding only the title shows the new pick: the '
        'subtitle is blank, the caption and Show as list are the old '
        'report\'s (D36.9)', (tester) async {
      final robot = await open(tester, categoryIds: {'gym'});
      final caption = robot.caption;
      hold();
      await stepBack(tester, robot);
      expect(robot.nav.title, 'February 2026');
      expect(robot.nav.subtitle, ' ', reason: 'the line kept, blank');
      expect(robot.caption, caption);
      final look = (await robot.showAsListAndLeave())!;
      expect(look.start, DateTime.utc(2026, 3, 1));
      expect(look.end, DateTime.utc(2026, 3, 31));
      expect(look.categoryIds, {'gym'});
      gate!.complete();
      gate = null;
    });
  });

  group('§4.8 geometry, the rest', () {
    testWidgets('de 1.3: the card is 594', (tester) async {
      final robot = await open(
        tester,
        locale: const Locale('de'),
        textScale: 1.3,
      );
      expect(robot.totalsRect.height, closeTo(594, 1));
    });

    testWidgets('2.0: the card is 844', (tester) async {
      final robot = await open(tester, textScale: 2.0);
      expect(robot.totalsRect.height, closeTo(844, 1));
    });

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('the band keeps its height through a step and a refold at '
          '$scale', (tester) async {
        final robot = await open(tester, textScale: scale);
        double band() => tester.getSize(find.byType(AgendaPeriodNav)).height;
        final height = band();
        gate = Completer<void>();
        await robot.tapId(SemanticsIds.reportNavPrevious);
        await tester.pump();
        expect(robot.state, isA<ReportFolding>());
        expect(band(), height, reason: 'folding');
        final held = gate!;
        gate = null;
        held.complete();
        await tester.pump();
        await tester.pump();
        expect(band(), height, reason: 'ready');
      });
    }
  });

  group('category groups', () {
    /// A surface tall enough that every card is on stage at once.
    const tall = Size(360, 2400);

    /// Replaces the calendar's events: a new state the report folds.
    void seed(List<CalendarEvent> events, {int presenceRevision = 0}) {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: events,
          focusedDay: today,
          selectedDay: today,
          presenceRevision: presenceRevision,
        ),
      );
    }

    /// [count] one-offs in [categoryId], one a day from March 1.
    List<CalendarEvent> oneOffs(String categoryId, int count) => [
      for (var i = 0; i < count; i++)
        CalendarEvent(
          id: 'e-$categoryId-$i',
          title: '$categoryId ${i + 1}',
          categoryId: categoryId,
          startDate: DateTime.utc(2026, 3, 1 + i),
          rule: const OneTimeRecurrence(),
        ),
    ];

    DateTime march(int day) => DateTime.utc(2026, 3, day);

    Finder header(ReportCard card) =>
        find.bySemanticsIdentifier(RegExp('^report-group-${card.name}-'));

    FormMeterRow meter(WidgetTester tester, ReportCard card, String id) =>
        tester.widget<FormMeterRow>(
          find.byWidgetPredicate(
            (w) =>
                w is FormMeterRow &&
                w.identifier == SemanticsIds.reportGroup(card.name, id),
          ),
        );

    double glyphTurns(WidgetTester tester, ReportRobot robot, String id) =>
        tester
            .widget<AnimatedRotation>(
              find.descendant(
                of: robot.group(ReportCard.categories, id),
                matching: find.byType(AnimatedRotation),
              ),
            )
            .turns;

    testWidgets('a past month: CATEGORIES between the Totals caption and '
        'OVER TIME, MISSED between the chart and the footer, no Ahead', (
      tester,
    ) async {
      final robot = await open(tester, surface: tall);
      double top(Finder finder) => tester.getRect(finder).top;
      final caption = top(find.text(robot.caption!));
      final categories = top(find.text('CATEGORIES'));
      final overTime = top(find.text('OVER TIME'));
      final missed = top(find.text('MISSED'));
      final footer = top(robot.byId(SemanticsIds.reportShowList));
      expect(categories, greaterThan(caption));
      expect(
        top(robot.group(ReportCard.categories, 'gym')),
        greaterThan(categories),
      );
      expect(
        top(robot.group(ReportCard.categories, 'other')),
        lessThan(overTime),
      );
      expect(overTime, greaterThan(categories));
      expect(missed, greaterThan(top(find.byType(ReportTrendChart))));
      expect(top(robot.group(ReportCard.missed, 'gym')), greaterThan(missed));
      expect(footer, greaterThan(top(robot.group(ReportCard.missed, 'gym'))));
      expect(find.text('AHEAD'), findsNothing);
      expect(header(ReportCard.ahead), findsNothing);
      expect(find.byType(Scrollable), findsOneWidget);
    });

    testWidgets('a month ending after today draws Ahead, its rows the '
        'caption\'s "n ahead"', (tester) async {
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        surface: tall,
      );
      final report = (robot.state as ReportReady).shown;
      expect(report.aheadCount, greaterThan(0));
      expect(
        robot.caption,
        // The caption keeps the count and its word on one line.
        contains(RegExp('${report.aheadCount}.ahead')),
      );
      expect(find.text('AHEAD'), findsOneWidget);
      expect(robot.group(ReportCard.ahead, 'gym'), findsOneWidget);
      expect(report.ahead.single.rows, hasLength(report.aheadCount));
      expect(
        tester.getRect(find.text('AHEAD')).top,
        lessThan(tester.getRect(robot.byId(SemanticsIds.reportShowList)).top),
      );
    });

    testWidgets('a future month is a plan: Categories only', (tester) async {
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 11),
        surface: tall,
      );
      expect(find.text('CATEGORIES'), findsOneWidget);
      expect(robot.group(ReportCard.categories, 'gym'), findsOneWidget);
      expect(find.text('MISSED'), findsNothing);
      expect(find.text('AHEAD'), findsNothing);
      expect(header(ReportCard.missed), findsNothing);
      expect(header(ReportCard.ahead), findsNothing);
    });

    testWidgets('twelve rows: four and "8 more", twelve and "Show less" '
        'with nothing above moving, back to four; a header tap closes the '
        'group, and a step there and back keeps it closed', (tester) async {
      seed([gym, todo, ...oneOffs('cardio', 12)]);
      final robot = await open(
        tester,
        categoryIds: {'cardio'},
        surface: const Size(360, 2000),
      );
      Finder row(int i) => robot.row('e-cardio-${i - 1}', march(i));
      for (var i = 1; i <= 4; i++) {
        expect(row(i), findsOneWidget);
      }
      expect(row(5), findsNothing);
      final more = robot.groupMore(ReportCard.categories, 'cardio');
      expect(more, findsOneWidget);
      expect(find.text('8 more'), findsOneWidget);
      final header = robot.group(ReportCard.categories, 'cardio');
      final headerRect = tester.getRect(header);
      final above = [for (var i = 1; i <= 4; i++) tester.getRect(row(i))];

      await robot.tapId(SemanticsIds.reportGroupMore('categories', 'cardio'));
      for (var i = 1; i <= 12; i++) {
        expect(row(i), findsOneWidget, reason: 'row $i');
      }
      expect(find.text('Show less'), findsOneWidget);
      expect(tester.getRect(header), headerRect);
      for (var i = 1; i <= 4; i++) {
        expect(tester.getRect(row(i)), above[i - 1], reason: 'row $i');
      }

      await robot.tapId(SemanticsIds.reportGroupMore('categories', 'cardio'));
      expect(row(4), findsOneWidget);
      expect(row(5), findsNothing);
      expect(find.text('8 more'), findsOneWidget);

      expect(glyphTurns(tester, robot, 'cardio'), 0.5);
      await robot.tapId(SemanticsIds.reportGroup('categories', 'cardio'));
      expect(row(1), findsNothing);
      expect(more, findsNothing);
      expect(header, findsOneWidget);
      expect(glyphTurns(tester, robot, 'cardio'), 0);

      await robot.tapId(SemanticsIds.reportNavPrevious);
      await tester.pumpAndSettle();
      await robot.tapId(SemanticsIds.reportNavNext);
      await tester.pumpAndSettle();
      expect(robot.nav.title, 'March 2026');
      expect(header, findsOneWidget);
      expect(row(1), findsNothing);
      expect(glyphTurns(tester, robot, 'cardio'), 0);
    });

    testWidgets('"8 more" with the header above the viewport: the row above '
        'the tapped one does not move, and still has not once settled', (
      tester,
    ) async {
      // Rest's group below gives the page room to scroll Cardio's header
      // away.
      seed([gym, todo, ...oneOffs('cardio', 12), ...oneOffs('rest', 6)]);
      final robot = await open(tester, categoryIds: {'cardio', 'rest'});
      Finder row(int i) => robot.row('e-cardio-${i - 1}', march(i));
      final header = robot.group(ReportCard.categories, 'cardio');
      final more = robot.groupMore(ReportCard.categories, 'cardio');
      await robot.reveal(header);
      // The header's bottom a few pixels above the body's top.
      final top = tester.getRect(robot.byId(SemanticsIds.reportBody)).top;
      robot.scroll.jumpTo(
        robot.scroll.offset + tester.getRect(header).bottom - top + 8,
      );
      await tester.pump();
      expect(header, findsNothing, reason: 'off screen');
      expect(tester.getRect(row(1)).top, lessThan(top));
      expect(tester.getRect(more).bottom, lessThan(780));
      final above = tester.getRect(row(4));

      await tester.tap(more);
      await tester.pump();
      expect(row(5), findsOneWidget, reason: 'expanded');
      expect(tester.getRect(row(4)), above);
      await tester.pumpAndSettle();
      expect(tester.getRect(row(4)), above);
    });

    testWidgets('"Show less" deep in a long group keeps "n more" under the '
        'finger in the first frame (S)', (tester) async {
      seed([...oneOffs('cardio', 30), ...oneOffs('rest', 6)]);
      final robot = await open(tester, categoryIds: {'cardio', 'rest'});
      Finder disclosure(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(FormActionRow),
      );
      await robot.reveal(disclosure('26 more'));
      await tester.tap(disclosure('26 more'));
      await tester.pump();
      await robot.reveal(disclosure('Show less'));
      const y = 500.0;
      robot.scroll.jumpTo(
        robot.scroll.offset + tester.getRect(disclosure('Show less')).top - y,
      );
      await tester.pump();
      final less = tester.getRect(disclosure('Show less'));
      expect(less.top, closeTo(y, 0.01));
      expect(
        robot.row('e-cardio-4', march(5)),
        findsNothing,
        reason: 'the fifth row is far above the viewport',
      );

      await tester.tapAt(less.center);
      await tester.pump();
      expect(find.text('Show less'), findsNothing);
      expect(tester.getRect(disclosure('26 more')).top, closeTo(y, 1));
      expect(robot.row('e-cardio-4', march(5)), findsNothing);
      expect(
        tester.getRect(robot.group(ReportCard.categories, 'rest')).top,
        greaterThan(y),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(disclosure('26 more')).top, closeTo(y, 1));
    });

    testWidgets('"Show less" above another long open group keeps "n more" '
        'under the finger too (S)', (tester) async {
      seed([...oneOffs('cardio', 30), ...oneOffs('rest', 28)]);
      final robot = await open(tester, categoryIds: {'cardio', 'rest'});
      Finder disclosure(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(FormActionRow),
      );
      await robot.reveal(disclosure('26 more'));
      await tester.tap(disclosure('26 more'));
      await tester.pump();
      await robot.reveal(disclosure('24 more'));
      await tester.tap(disclosure('24 more'));
      await tester.pump();
      // Back up past the Rest header to Cardio's "Show less".
      robot.scroll.jumpTo(robot.scroll.offset - 500);
      await tester.pump();
      const y = 300.0;
      final cardioLess = disclosure('Show less').first;
      robot.scroll.jumpTo(
        robot.scroll.offset + tester.getRect(cardioLess).top - y,
      );
      await tester.pump();
      final less = tester.getRect(cardioLess);
      expect(less.top, closeTo(y, 0.01));
      final restHeader = tester.getRect(
        robot.group(ReportCard.categories, 'rest'),
      );

      await tester.tapAt(less.center);
      await tester.pump();
      expect(find.text('26 more'), findsOneWidget);
      expect(tester.getRect(disclosure('26 more')).top, closeTo(y, 1));
      expect(
        tester.getRect(robot.group(ReportCard.categories, 'rest')).top,
        closeTo(restHeader.top, 1),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(disclosure('26 more')).top, closeTo(y, 1));
    });

    testWidgets('"Show less" near the top clamps the offset at 0, and "n '
        'more" lands the rest of the way up', (tester) async {
      seed([gym, todo, ...oneOffs('cardio', 6)]);
      final robot = await open(tester, categoryIds: {'cardio'});
      final more = robot.groupMore(ReportCard.categories, 'cardio');
      await robot.tapId(SemanticsIds.reportGroupMore('categories', 'cardio'));
      robot.scroll.jumpTo(40);
      await tester.pump();
      expect(find.text('Show less'), findsOneWidget);
      final tapY = tester.getRect(more).top;
      expect(tester.getRect(more).bottom, lessThan(780));
      // The extent the fold takes: the two rows past the preview, in their
      // shells.
      final rowHeight = tester
          .getRect(
            find
                .ancestor(
                  of: robot.row('e-cardio-4', march(5)),
                  matching: find.byType(FormRowShell),
                )
                .first,
          )
          .height;
      final extent = 2 * rowHeight;
      expect(extent, greaterThan(40));

      await robot.tapId(SemanticsIds.reportGroupMore('categories', 'cardio'));
      expect(find.text('2 more'), findsOneWidget);
      // Still longer than the viewport, so no clamp could have done it.
      expect(robot.scroll.position.maxScrollExtent, greaterThan(0));
      expect(robot.scroll.offset, 0);
      expect(tester.getRect(more).top, tapY - (extent - 40));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(robot.scroll.offset, 0);
      expect(tester.getRect(more).top, tapY - (extent - 40));
    });

    testWidgets('nine categories show seven groups and an enabled "2 more '
        'categories"; four show none', (tester) async {
      const rest = [
        'cardio',
        'rest',
        'holiday',
        'competition',
        'measurement',
        'mobility',
        'birthday',
      ];
      seed([
        gym,
        todo,
        for (final id in rest)
          CalendarEvent(
            id: 'e-$id',
            title: id,
            categoryId: id,
            startDate: march(12),
            rule: const OneTimeRecurrence(),
          ),
      ]);
      var robot = await open(tester, surface: tall);
      expect(header(ReportCard.categories), findsNWidgets(7));
      final cap = robot.byId(SemanticsIds.reportCategoriesMore);
      expect(cap, findsOneWidget);
      expect(find.text('2 more categories'), findsOneWidget);
      expect(
        tester.getSemantics(cap).getSemanticsData().flagsCollection.isEnabled,
        Tristate.isTrue,
      );
      // One gap above the cap row, after the last group, and one below it,
      // before OVER TIME.
      final capRect = tester.getRect(
        find.ancestor(of: cap, matching: find.byType(FormRowShell)).first,
      );
      final above = [
        for (final element in find.byType(FormRowShell).evaluate())
          if (element.renderObject case final RenderBox box)
            (box.localToGlobal(Offset.zero) & box.size).bottom,
      ].where((bottom) => bottom < capRect.top).reduce(math.max);
      expect(capRect.top - above, RowMetrics.groupGap);
      final overTime = tester.getRect(
        find.ancestor(
          of: find.text('OVER TIME'),
          matching: find.byType(FormSectionLabel),
        ),
      );
      expect(overTime.top - capRect.bottom, RowMetrics.groupGap);
      await tester.pumpWidget(const SizedBox.shrink());

      robot = await open(
        tester,
        categoryIds: {'gym', 'other', 'cardio', 'rest'},
        surface: tall,
      );
      expect(header(ReportCard.categories), findsNWidgets(4));
      expect(robot.byId(SemanticsIds.reportCategoriesMore), findsNothing);
    });

    /// March over nine categories: Gym's routine, the to-do in Other and a
    /// one-off on the 12th in each of the seven others — one each, so the
    /// built-in order puts Birthday and Other past the card's seven.
    void seedNine() => seed([
      gym,
      todo,
      for (final id in const [
        'cardio',
        'rest',
        'holiday',
        'competition',
        'measurement',
        'mobility',
        'birthday',
      ])
        CalendarEvent(
          id: 'e-$id',
          title: id,
          categoryId: id,
          startDate: march(12),
          rule: const OneTimeRecurrence(),
        ),
    ]);

    Finder inSheet(Finder finder) => find.descendant(
      of: find.bySemanticsIdentifier(SemanticsIds.reportMoreList),
      matching: finder,
    );

    /// Taps the cap row and runs the sheet in; the groups it should list.
    Future<List<ReportCategoryGroup>> openMore(
      WidgetTester tester,
      ReportRobot robot,
    ) async {
      final rest = (robot.state as ReportReady).report.categories
          .skip(7)
          .toList();
      final cap = robot.byId(SemanticsIds.reportCategoriesMore);
      await robot.reveal(cap);
      await tester.tap(cap);
      await tester.pumpAndSettle();
      expect(robot.byId(SemanticsIds.reportMoreClose), findsOneWidget);
      return rest;
    }

    testWidgets('de 2.0 on 412 × 915: a route pushed in the frame after a '
        'jump to the end drops no semantics frame (D44)', (tester) async {
      seedNine();
      final handle = tester.ensureSemantics();
      final robot = await open(
        tester,
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(412, 915),
      );
      robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
      await tester.pump();
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(CalendarReportPage)),
          builder: (_) => const SizedBox.shrink(),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('de 2.0 on 412 × 915: a route pushed in the same frame as the '
        'jump to the end drops no semantics frame (D44, D46)', (tester) async {
      seedNine();
      final handle = tester.ensureSemantics();
      final robot = await open(
        tester,
        locale: const Locale('de'),
        textScale: 2.0,
        surface: const Size(412, 915),
      );
      // No pump between the jump and the push: both land in one frame.
      robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(CalendarReportPage)),
          builder: (_) => const SizedBox.shrink(),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('the cap row opens the rest in the sheet; a dated row picked '
        'there opens its detail sheet on its day, in place', (tester) async {
      seedNine();
      final robot = await open(tester);
      final rest = await openMore(tester, robot);
      expect(
        [for (final group in rest) group.categoryId],
        ['birthday', 'other'],
      );
      for (final group in rest) {
        expect(
          inSheet(robot.group(ReportCard.categories, group.categoryId)),
          findsOneWidget,
        );
      }

      await tester.tap(inSheet(robot.row('e-birthday', march(12))));
      await tester.pumpAndSettle();
      expect(robot.byId(SemanticsIds.reportMoreClose), findsNothing);
      final sheet = robot.detailSheet!;
      expect(sheet.event.id, 'e-birthday');
      expect(sheet.day, march(12));
      await robot.closeSheet();
      expect(robot.detailSheet, isNull);
    });

    testWidgets('a group\'s Show as list in the sheet hands the overview the '
        'folded span and its category', (tester) async {
      // Eight daily categories over nine months: past 200 rows each, so the
      // eighth — Birthday, last in the built-in order — has its Show as list.
      seed([
        for (final id in const [
          'gym',
          'cardio',
          'rest',
          'holiday',
          'competition',
          'measurement',
          'mobility',
          'birthday',
        ])
          CalendarEvent(
            id: 'e-$id',
            title: id,
            categoryId: id,
            startDate: DateTime.utc(2026, 1, 1),
            rule: const DailyRecurrence(),
          ),
      ]);
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 1, 1),
          DateTime.utc(2026, 9, 30),
        ),
      );
      final rest = await openMore(tester, robot);
      expect(rest.single.categoryId, 'birthday');
      await tester.tap(
        inSheet(robot.groupMore(ReportCard.categories, 'birthday')),
      );
      await tester.pump();
      final list = inSheet(
        robot.byId(SemanticsIds.reportGroupList('categories', 'birthday')),
      );
      await tester.scrollUntilVisible(
        list,
        600,
        scrollable: inSheet(find.byType(Scrollable)),
      );

      await tester.tap(list);
      // The pick reaches the page a few microtasks after the pop; the
      // overview it pushes is never built here (the robot's rule).
      await tester.idle();
      final look = AppNavigator.pendingOverviewLook.value;
      AppNavigator.pendingOverviewLook.value = null;
      await tester.pumpWidget(const SizedBox.shrink());
      expect(look?.start, DateTime.utc(2026, 1, 1));
      expect(look?.end, DateTime.utc(2026, 9, 30));
      expect(look?.categoryIds, {'birthday'});
    });

    // A route pushed over the page in the frame after a jump to its end,
    // semantics on: the page must not rebuild under the barrier as it
    // starts blocking, or Flutter 3.44's flush can throw on a null geometry
    // (`RouteSubscription`).
    for (final push in ['sheet', 'menu', 'detail']) {
      testWidgets('scrolled to its end, the page drops no semantics frame '
          'when a $push is pushed over it', (tester) async {
        seed([
          for (final id in const [
            'gym',
            'cardio',
            'rest',
            'holiday',
            'competition',
            'measurement',
            'mobility',
            'birthday',
          ])
            CalendarEvent(
              id: 'e-$id',
              title: id,
              categoryId: id,
              startDate: DateTime.utc(2026, 1, 1),
              rule: const DailyRecurrence(),
            ),
        ]);
        final handle = tester.ensureSemantics();
        final robot = await open(
          tester,
          period: OverviewCustomPeriod(
            DateTime.utc(2026, 1, 1),
            DateTime.utc(2026, 9, 30),
          ),
        );
        final target = push == 'detail'
            ? robot.byId(SemanticsIds.reportTrend)
            : robot.byId(SemanticsIds.reportCategoriesMore);
        // The reveal ends on a jump to the end; the push lands in the next
        // frame, the one the crash needed.
        await robot.reveal(robot.byId(SemanticsIds.reportCategoriesMore));
        if (push == 'menu') {
          unawaited(
            showMenu<void>(
              context: tester.element(find.byType(ReportBody)),
              position: const RelativeRect.fromLTRB(16, 400, 16, 0),
              items: const [PopupMenuItem<void>(child: Text('one'))],
            ),
          );
        } else {
          await tester.tap(target);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (push == 'detail') {
          expect(find.byType(CalendarReportDetailPage), findsOneWidget);
        }
        handle.dispose();
      });
    }

    // The mechanism under the case above, which passes with and without it
    // at the suite's surface: a route pushed over the page rebuilds only
    // `RouteSubscription`'s leaf, never the page's Scaffold or its body.
    for (final push in ['sheet', 'menu', 'detail']) {
      testWidgets('a $push pushed over the page rebuilds neither its Scaffold '
          'nor its body', (tester) async {
        seedNine();
        final robot = await open(tester);
        if (push == 'sheet') {
          await robot.reveal(robot.byId(SemanticsIds.reportCategoriesMore));
        }
        final body = tester.element(find.byType(ReportBody));
        final scaffold = tester.element(
          find
              .ancestor(
                of: find.byType(ReportBody),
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
          switch (push) {
            case 'menu':
              unawaited(
                showMenu<void>(
                  context: body,
                  position: const RelativeRect.fromLTRB(16, 400, 16, 0),
                  items: const [PopupMenuItem<void>(child: Text('one'))],
                ),
              );
            case 'sheet':
              await tester.tap(robot.byId(SemanticsIds.reportCategoriesMore));
            default:
              await tester.tap(robot.tile(ReportTile.events));
          }
          await tester.pumpAndSettle();
        } finally {
          debugOnRebuildDirtyWidget = previous;
        }
        if (push == 'detail') {
          expect(find.byType(CalendarReportDetailPage), findsOneWidget);
        }
        expect((scaffoldBuilds, bodyBuilds), (0, 0));
      });
    }

    testWidgets('a second tap on the cap row while the sheet opens opens '
        'nothing', (tester) async {
      seedNine();
      final robot = await open(tester);
      await robot.reveal(robot.byId(SemanticsIds.reportCategoriesMore));
      // Twice in one frame, before the sheet's barrier is laid out to catch
      // the second: the page's one guard slot is what stops it.
      final tap = tester
          .widget<FormActionRow>(
            find.byWidgetPredicate(
              (w) =>
                  w is FormActionRow &&
                  w.identifier == SemanticsIds.reportCategoriesMore,
            ),
          )
          .onTap!;
      tap();
      tap();
      await tester.pumpAndSettle();
      expect(find.byType(ReportMoreCategoriesSheet), findsOneWidget);
      await robot.tapId(SemanticsIds.reportMoreClose);
      await tester.pumpAndSettle();
      expect(find.byType(ReportMoreCategoriesSheet), findsNothing);
    });

    testWidgets('the sheet folds with the page\'s state: Birthday closed '
        'there is still closed when it opens again (D42)', (tester) async {
      seedNine();
      final robot = await open(tester);
      await openMore(tester, robot);
      final birthday = inSheet(robot.row('e-birthday', march(12)));
      expect(birthday, findsOneWidget);
      await tester.tap(inSheet(robot.group(ReportCard.categories, 'birthday')));
      await tester.pump();
      expect(birthday, findsNothing);

      await tester.tap(inSheet(robot.row(todo.id, march(10))));
      await tester.pumpAndSettle();
      expect(robot.detailSheet?.event.id, todo.id);
      await robot.closeSheet();

      await openMore(tester, robot);
      expect(
        inSheet(robot.group(ReportCard.categories, 'birthday')),
        findsOneWidget,
      );
      expect(birthday, findsNothing);
    });

    testWidgets('a sheet row tapped twice in one frame closes the sheet once: '
        'the report page stays under the detail sheet (D42)', (tester) async {
      seedNine();
      final robot = await open(tester);
      await openMore(tester, robot);
      // Both before a frame, through the row's semantics action — a
      // screen reader's double activation: the navigator absorbs pointers
      // after a pop, not actions.
      final row = tester.getSemantics(
        inSheet(robot.row('e-birthday', march(12))),
      );
      row.owner!.performAction(row.id, SemanticsAction.tap);
      row.owner!.performAction(row.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.byType(ReportMoreCategoriesSheet), findsNothing);
      expect(find.byType(CalendarReportPage), findsOneWidget);
      expect(robot.detailSheet?.event.id, 'e-birthday');
      await robot.closeSheet();
      expect(robot.byId(SemanticsIds.reportBody), findsOneWidget);
    });

    testWidgets('an open group ends in Over time, which pushes its '
        'category\'s detail on its primary; back lands on the report at the '
        'same offset', (tester) async {
      final robot = await open(tester);
      final overTime = robot.byId(
        SemanticsIds.reportDetailGroupOpen(ReportCard.categories.name, 'gym'),
      );
      await robot.reveal(overTime);
      final report = (robot.state as ReportReady).report;
      final offset = robot.scroll.offset;
      expect(offset, greaterThan(0));
      await tester.tap(overTime);
      await tester.pumpAndSettle();
      expect(
        robot.detailSubject,
        ReportTimeDetail(
          const ReportScopeCategory('gym'),
          measure: ReportTimeDetail.measureOfPrimary(
            report.measures['gym']!.primary,
          ),
        ),
      );
      expect(robot.detailReadsReportBloc, isTrue);

      await robot.backFromDetail();
      expect(robot.detailCount, 0);
      expect(robot.scroll.offset, offset);
      expect(overTime, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a group\'s Over time in the sheet, activated twice in one '
        'frame, closes the sheet and pushes its category\'s detail once', (
      tester,
    ) async {
      seedNine();
      final robot = await open(tester);
      await openMore(tester, robot);
      final report = (robot.state as ReportReady).report;
      // Both before a frame, through the row's semantics action: the
      // sheet's own latch is what drops the second.
      final row = tester.getSemantics(
        inSheet(
          robot.byId(
            SemanticsIds.reportDetailGroupOpen(
              ReportCard.categories.name,
              'birthday',
            ),
          ),
        ),
      );
      row.owner!.performAction(row.id, SemanticsAction.tap);
      row.owner!.performAction(row.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.byType(ReportMoreCategoriesSheet), findsNothing);
      expect(robot.detailCount, 1);
      expect(
        robot.detailSubject,
        ReportTimeDetail(
          const ReportScopeCategory('birthday'),
          measure: ReportTimeDetail.measureOfPrimary(
            report.measures['birthday']!.primary,
          ),
        ),
      );
      expect(robot.detailReadsReportBloc, isTrue);

      await robot.backFromDetail();
      expect(robot.detailCount, 0);
      expect(robot.byId(SemanticsIds.reportBody), findsOneWidget);
    });

    testWidgets('meters: the largest group fills, half its count half; '
        'Missed and Ahead headers draw none', (tester) async {
      seed([gym, ...oneOffs('cardio', 4), ...oneOffs('rest', 2)]);
      await open(tester, categoryIds: {'cardio', 'rest'}, surface: tall);
      expect(meter(tester, ReportCard.categories, 'cardio').fraction, 1.0);
      expect(meter(tester, ReportCard.categories, 'rest').fraction, 0.5);
      await tester.pumpWidget(const SizedBox.shrink());

      EventPresence.updateCache(
        byEvent: {
          gym.id: {DateTime.utc(2026, 10, 5): PresenceStatus.missed},
        },
      );
      await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        surface: tall,
      );
      expect(meter(tester, ReportCard.categories, 'gym').fraction, 1.0);
      expect(meter(tester, ReportCard.missed, 'gym').fraction, isNull);
      expect(meter(tester, ReportCard.ahead, 'gym').fraction, isNull);
    });

    testWidgets('a Missed row\'s presence button writes the mark; the '
        'refold is one fold and the body keeps its offset', (tester) async {
      final recording = bloc as _RecordingCalendarBloc;
      EventPresence.updateCache(
        byEvent: {
          gym.id: {
            march(5): PresenceStatus.missed,
            march(6): PresenceStatus.missed,
          },
        },
      );
      final robot = await open(tester);
      final button = robot.byId(
        SemanticsIds.reportRowPresence(gym.id, march(5)),
      );
      // Short of the end, so the refold's shorter Missed card leaves the
      // offset inside the new extent.
      await tester.scrollUntilVisible(button, 100);
      robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent - 100);
      await tester.pump();
      final offset = robot.scroll.offset;
      expect(offset, greaterThan(0));
      expect(tester.getRect(button).bottom, lessThan(780));
      final label = tester.getRect(find.text('MISSED'));
      final folds = service.foldCount;

      await tester.tap(button);
      await tester.pump();
      // A second tap before the refold lands is dropped.
      await tester.tap(button);
      await tester.pump();
      expect(
        recording.marks.single,
        SetOccurrencePresence(
          eventId: gym.id,
          day: march(5),
          status: PresenceStatus.present,
        ),
      );

      // What the bloc's write does: the mark in the cache, the same events
      // with both revisions moved.
      EventPresence.updateCache(
        byEvent: {
          gym.id: {
            march(5): PresenceStatus.present,
            march(6): PresenceStatus.missed,
          },
        },
      );
      recording.landMark();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(robot.nav.subtitle, isNot(' '), reason: 'the refold landed');
      expect(service.foldCount, folds + 1);
      expect(robot.scroll.offset, offset);
      expect(tester.getRect(find.text('MISSED')), label);
      expect(robot.row(gym.id, march(5)), findsNothing);
    });

    /// March with Gym missed on [days], the page at the end of its scroll.
    Future<ReportRobot> atTheEnd(
      WidgetTester tester,
      List<int> days, {
      ValueListenable<EdgeInsets>? viewInsets,
    }) async {
      EventPresence.updateCache(
        byEvent: {
          gym.id: {for (final day in days) march(day): PresenceStatus.missed},
        },
      );
      final robot = await open(tester, viewInsets: viewInsets);
      // Twice: the lists above estimate their extent from the rows built,
      // and the first jump changes which are.
      for (var i = 0; i < 2; i++) {
        robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
        await tester.pump();
      }
      return robot;
    }

    /// Marks [day] present and lands the write with [left] still missed.
    Future<void> markPresent(
      WidgetTester tester,
      ReportRobot robot,
      int day, {
      List<int> left = const [],
    }) async {
      await tester.tap(
        robot.byId(SemanticsIds.reportRowPresence(gym.id, march(day))),
      );
      await tester.pump();
      EventPresence.updateCache(
        byEvent: {
          gym.id: {
            march(day): PresenceStatus.present,
            for (final missed in left) march(missed): PresenceStatus.missed,
          },
        },
      );
      (bloc as _RecordingCalendarBloc).landMark();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(robot.nav.subtitle, isNot(' '), reason: 'the refold landed');
    }

    testWidgets('at the end of the page a mark on the last Missed row moves '
        'nothing; dragging back drains the room it left, nothing jumping', (
      tester,
    ) async {
      var robot = await atTheEnd(tester, [5, 6]);
      final offset = robot.scroll.offset;
      final label = tester.getRect(find.text('MISSED'));
      final header = robot.group(ReportCard.missed, 'gym');
      final headerRect = tester.getRect(header);

      await markPresent(tester, robot, 6, left: [5]);
      expect(robot.row(gym.id, march(6)), findsNothing);
      expect(robot.scroll.offset, offset);
      expect(tester.getRect(find.text('MISSED')), label);
      expect(tester.getRect(header), headerRect);
      // The room left is exactly what keeps the offset: no more to scroll.
      expect(robot.scroll.position.maxScrollExtent, offset);

      // The page dragged back toward its top by 200: past the touch slop
      // first, then 200 more, under which the header moves by exactly 200.
      final gesture = await tester.startGesture(headerRect.center);
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      final before = tester.getRect(header).top;
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(tester.getRect(header).top, before + 100);
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(tester.getRect(header).top, before + 200);
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      final pixels = robot.scroll.offset;
      final drained = robot.scroll.position.maxScrollExtent;

      // The same state opened afresh at the same offset — the lists above
      // estimate their extent from the rows built: the content's own
      // extent, no room left over.
      await tester.pumpWidget(const SizedBox.shrink());
      robot = await open(tester);
      robot.scroll.jumpTo(pixels);
      await tester.pump();
      expect(robot.scroll.position.maxScrollExtent, drained);
    });

    testWidgets('at the end of the page a mark that empties Missed moves '
        'nothing above it', (tester) async {
      final robot = await atTheEnd(tester, [5]);
      final offset = robot.scroll.offset;
      final chart = tester.getRect(find.byType(ReportTrendChart));

      await markPresent(tester, robot, 5);
      expect(find.text('MISSED'), findsNothing);
      expect(robot.scroll.offset, offset);
      expect(tester.getRect(find.byType(ReportTrendChart)), chart);
    });

    testWidgets('at the end of the page a long Ahead group closed by its '
        'header keeps the header where it was', (tester) async {
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2026, 12, 31),
        ),
      );
      for (var i = 0; i < 2; i++) {
        robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
        await tester.pump();
      }
      final offset = robot.scroll.offset;
      final header = robot.group(ReportCard.ahead, 'gym');
      final rect = tester.getRect(header);
      expect(rect.bottom, lessThan(780));
      expect(robot.groupMore(ReportCard.ahead, 'gym'), findsOneWidget);

      await robot.tapId(SemanticsIds.reportGroup('ahead', 'gym'));
      expect(robot.groupMore(ReportCard.ahead, 'gym'), findsNothing);
      expect(robot.scroll.offset, offset);
      expect(tester.getRect(header), rect);
      await tester.pumpAndSettle();
      expect(tester.getRect(header), rect);
    });

    testWidgets('"Show less" at the very end of the page keeps "n more" where '
        'the finger was (S)', (tester) async {
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2026, 12, 31),
        ),
      );
      final more = robot.groupMore(ReportCard.ahead, 'gym');
      await robot.reveal(more);
      await tester.tap(more);
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
        await tester.pump();
      }
      final less = tester.getRect(more);
      expect(less.bottom, lessThan(780));
      expect(
        find.descendant(of: more, matching: find.text('Show less')),
        findsOneWidget,
      );

      await tester.tapAt(less.center);
      await tester.pump();
      expect(
        find.descendant(
          of: more,
          matching: find.textContaining(RegExp(r'^\d+ more$')),
        ),
        findsOneWidget,
      );
      expect(tester.getRect(more).top, less.top);
      await tester.pumpAndSettle();
      expect(tester.getRect(more).top, less.top);
    });

    /// The footer's first row, whose rect says whether the end moved.
    Rect footerRect(WidgetTester tester, ReportRobot robot) =>
        tester.getRect(robot.byId(SemanticsIds.reportShowList));

    testWidgets('at the end of the page a refold of the same look with no '
        'mark pending leaves the shrink to the clamp: the footer holds and '
        'the page ends where a fresh one does (D40)', (tester) async {
      // Cardio's group sits above the viewport at the end: re-categorised
      // or deleted on a sheet's trip, its rows leave above the finger.
      seed([gym, todo, ...oneOffs('cardio', 30)]);
      var robot = await open(tester);
      for (var i = 0; i < 2; i++) {
        robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
        await tester.pump();
      }
      expect(robot.group(ReportCard.categories, 'cardio'), findsNothing);
      final footer = footerRect(tester, robot);

      seed([gym, todo]);
      await tester.pumpAndSettle();
      expect(robot.nav.subtitle, isNot(' '), reason: 'the refold landed');
      expect(footerRect(tester, robot).top, footer.top);
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;
      expect(extent, pixels);

      await tester.pumpWidget(const SizedBox.shrink());
      robot = await open(tester);
      robot.scroll.jumpTo(pixels);
      await tester.pump();
      expect(robot.scroll.position.maxScrollExtent, extent);
    });

    testWidgets('a step after a mark at the end releases the slack the mark '
        'left: the new period ends where a fresh page does (D40)', (
      tester,
    ) async {
      var robot = await atTheEnd(tester, [5, 6]);
      final offset = robot.scroll.offset;
      await markPresent(tester, robot, 6, left: [5]);
      expect(robot.scroll.offset, offset);
      expect(robot.scroll.position.maxScrollExtent, offset, reason: 'held');

      await robot.tapId(SemanticsIds.reportNavPrevious);
      await tester.pumpAndSettle();
      expect(robot.nav.title, 'February 2026');
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;

      await tester.pumpWidget(const SizedBox.shrink());
      robot = await open(tester, period: const OverviewMonthPeriod(2026, 2));
      robot.scroll.jumpTo(pixels);
      await tester.pump();
      expect(robot.scroll.offset, pixels);
      expect(robot.scroll.position.maxScrollExtent, extent);
    });

    testWidgets('at the end of the page a keyboard raised and lowered under '
        'a sheet moves nothing, with slack held from a mark (D40)', (
      tester,
    ) async {
      final keyboard = ValueNotifier(EdgeInsets.zero);
      addTearDown(keyboard.dispose);
      final robot = await atTheEnd(tester, [5, 6], viewInsets: keyboard);
      // The mark leaves a row's room; the raised keyboard's padding drains
      // it, and the lowered one would let the clamp take that row.
      await markPresent(tester, robot, 6, left: [5]);
      final offset = robot.scroll.offset;
      expect(robot.scroll.position.maxScrollExtent, offset, reason: 'held');
      final footer = footerRect(tester, robot);

      keyboard.value = const EdgeInsets.only(bottom: 300);
      await tester.pump();
      expect(robot.bodyPadding.bottom, FormMetrics.bodyBottom + 300);
      expect(footerRect(tester, robot), footer);

      keyboard.value = EdgeInsets.zero;
      await tester.pump();
      expect(robot.bodyPadding.bottom, FormMetrics.bodyBottom);
      expect(robot.scroll.offset, offset);
      expect(footerRect(tester, robot), footer);
      await tester.pumpAndSettle();
      expect(footerRect(tester, robot), footer);
    });

    /// The extent a fresh page of the same state has at [pixels], on
    /// [period] (March when null): the content's own, no room left over.
    Future<double> freshExtent(
      WidgetTester tester,
      double pixels, {
      OverviewPeriod? period,
    }) async {
      await tester.pumpWidget(const SizedBox.shrink());
      final robot = period == null
          ? await open(tester)
          : await open(tester, period: period);
      robot.scroll.jumpTo(pixels);
      await tester.pump();
      expect(robot.scroll.offset, pixels);
      return robot.scroll.position.maxScrollExtent;
    }

    /// March over Gym, the to-do and Cardio's 30 one-offs, the page at the
    /// end of its scroll, where Cardio's group lies above the viewport.
    Future<ReportRobot> cardioAtTheEnd(
      WidgetTester tester, {
      ValueListenable<EdgeInsets>? viewInsets,
    }) async {
      seed([gym, todo, ...oneOffs('cardio', 30)]);
      final robot = await open(tester, viewInsets: viewInsets);
      for (var i = 0; i < 2; i++) {
        robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
        await tester.pump();
      }
      expect(robot.group(ReportCard.categories, 'cardio'), findsNothing);
      return robot;
    }

    testWidgets('a report offstage under a route hears a keyboard raised and '
        'lowered and a refold of the same look: back on stage the footer '
        'holds and the page ends where a fresh one does (D42)', (tester) async {
      final keyboard = ValueNotifier(EdgeInsets.zero);
      addTearDown(keyboard.dispose);
      final robot = await cardioAtTheEnd(tester, viewInsets: keyboard);
      final footer = footerRect(tester, robot);
      final navigator = AppNavigator.navigatorKey.currentState!;
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();

      keyboard.value = const EdgeInsets.only(bottom: 300);
      await tester.pump();
      keyboard.value = EdgeInsets.zero;
      await tester.pump();
      seed([gym, todo]);
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
        (robot.state as ReportReady).report.categories.map((g) => g.categoryId),
        isNot(contains('cardio')),
        reason: 'the refold landed',
      );
      expect(footerRect(tester, robot).top, footer.top);
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;
      expect(await freshExtent(tester, pixels), extent);
    });

    testWidgets('a refold of the same look heard as the keyboard closes '
        'credits the keyboard alone: the footer holds and the page ends '
        'where a fresh one does (D42)', (tester) async {
      final keyboard = ValueNotifier(EdgeInsets.zero);
      addTearDown(keyboard.dispose);
      final robot = await cardioAtTheEnd(tester, viewInsets: keyboard);
      final footer = footerRect(tester, robot);
      keyboard.value = const EdgeInsets.only(bottom: 300);
      await tester.pump();

      seed([gym, todo]);
      await tester.idle();
      keyboard.value = EdgeInsets.zero;
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        (robot.state as ReportReady).report.categories.map((g) => g.categoryId),
        isNot(contains('cardio')),
        reason: 'the refold landed',
      );
      expect(footerRect(tester, robot).top, footer.top);
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;
      expect(await freshExtent(tester, pixels), extent);
    });

    testWidgets('a step landing in the frame the keyboard closes leaves no '
        'room under the new footer: the release wins (D42)', (tester) async {
      final keyboard = ValueNotifier(EdgeInsets.zero);
      addTearDown(keyboard.dispose);
      final robot = await atTheEnd(tester, [5, 6], viewInsets: keyboard);
      await markPresent(tester, robot, 6, left: [5]);
      expect(
        robot.scroll.position.maxScrollExtent,
        robot.scroll.offset,
        reason: 'held',
      );
      keyboard.value = const EdgeInsets.only(bottom: 300);
      await tester.pump();

      // The step's fold is held, then lands with the keyboard's close: one
      // frame draws February and the smaller clearance.
      final held = gate = Completer<void>();
      await robot.tapId(SemanticsIds.reportNavPrevious);
      gate = null;
      held.complete();
      await tester.idle();
      keyboard.value = EdgeInsets.zero;
      await tester.pump();
      await tester.pumpAndSettle();
      expect(robot.nav.title, 'February 2026');
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;
      expect(
        await freshExtent(
          tester,
          pixels,
          period: const OverviewMonthPeriod(2026, 2),
        ),
        extent,
      );
    });

    testWidgets('a mark whose write never lands arms nothing: a refold of the '
        'same look removing a group above leaves the shrink to the clamp '
        '(D42)', (tester) async {
      seed([gym, todo, ...oneOffs('cardio', 30)]);
      final robot = await atTheEnd(tester, [5, 6]);
      expect(robot.group(ReportCard.categories, 'cardio'), findsNothing);
      final footer = footerRect(tester, robot);
      // The recording bloc keeps the mark and emits nothing: a failed write.
      await tester.tap(
        robot.byId(SemanticsIds.reportRowPresence(gym.id, march(6))),
      );
      await tester.pump();
      expect((bloc as _RecordingCalendarBloc).marks, hasLength(1));

      seed([gym, todo]);
      await tester.pumpAndSettle();
      expect(robot.row(gym.id, march(6)), findsOneWidget, reason: 'unmarked');
      expect(footerRect(tester, robot).top, footer.top);
      final pixels = robot.scroll.offset;
      final extent = robot.scroll.position.maxScrollExtent;
      expect(extent, pixels);
      expect(await freshExtent(tester, pixels), extent);
    });

    testWidgets('a refold of the same look between a mark and its own refold '
        'leaves the mark waiting: its refold still holds the MISSED label '
        '(D42)', (tester) async {
      final robot = await atTheEnd(tester, [5, 6]);
      final offset = robot.scroll.offset;
      final label = tester.getRect(find.text('MISSED'));
      await tester.tap(
        robot.byId(SemanticsIds.reportRowPresence(gym.id, march(6))),
      );
      await tester.pump();

      // Another write's revision: a new report that draws the same rows.
      seed([gym, todo], presenceRevision: 1);
      await tester.pumpAndSettle();
      expect(robot.row(gym.id, march(6)), findsOneWidget);
      expect(tester.getRect(find.text('MISSED')), label);

      EventPresence.updateCache(
        byEvent: {
          gym.id: {
            march(6): PresenceStatus.present,
            march(5): PresenceStatus.missed,
          },
        },
      );
      (bloc as _RecordingCalendarBloc).landMark();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(robot.row(gym.id, march(6)), findsNothing);
      expect(robot.scroll.offset, offset);
      expect(tester.getRect(find.text('MISSED')), label);
    });

    testWidgets('a mark clicks once with haptics on and never with them off', (
      tester,
    ) async {
      final clicks = <Object?>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') clicks.add(call.arguments);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      EventPresence.updateCache(
        byEvent: {
          gym.id: {march(5): PresenceStatus.missed},
        },
      );
      Future<void> mark() async {
        final robot = ReportRobot(tester);
        final button = robot.byId(
          SemanticsIds.reportRowPresence(gym.id, march(5)),
        );
        await robot.reveal(button);
        await tester.tap(button);
        await tester.pump();
      }

      await settings.setHapticFeedback(true);
      await open(tester);
      await mark();
      expect(clicks, ['HapticFeedbackType.selectionClick']);
      await tester.pumpWidget(const SizedBox.shrink());

      clicks.clear();
      await settings.setHapticFeedback(false);
      await open(tester);
      await mark();
      expect((bloc as _RecordingCalendarBloc).marks, hasLength(2));
      expect(clicks, isEmpty);
    });

    testWidgets('a row\'s detail sheet gets the stored custom palette', (
      tester,
    ) async {
      await db.userSettingsDao.setValue(
        SettingsKeys.markdownCustomColors,
        'brand=ff112233',
      );
      final stored = (await settings.getCalendarReportSettings(
        today: today,
      )).palette;
      final robot = await open(tester);
      final row = robot.row(todo.id, march(10));
      await robot.reveal(row);
      await robot.openSheet(row);
      final palette = robot.detailSheet!.colorPalette;
      expect(palette, stored);
      expect(palette.source, 'brand=ff112233');
      await robot.closeSheet();
    });

    testWidgets('a fold that throws after a mark brings the last Ready back '
        '(D36), whose Missed still lists the row: the mark waits on, and a '
        'repeat tap is dropped until a report folds the row away (D42)', (
      tester,
    ) async {
      final recording = bloc as _RecordingCalendarBloc;
      final failing = service = _FailingReportService();
      EventPresence.updateCache(
        byEvent: {
          gym.id: {march(5): PresenceStatus.missed},
        },
      );
      final robot = await open(tester);
      final button = robot.byId(
        SemanticsIds.reportRowPresence(gym.id, march(5)),
      );
      await robot.reveal(button);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(recording.marks, hasLength(1), reason: 'the repeat dropped');

      failing.fail = true;
      recording.landMark();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(failing.failures, 1);
      expect(robot.state, isA<ReportReady>());
      expect(button, findsOneWidget, reason: 'the old report is back');

      await tester.tap(button);
      await tester.pump();
      expect(recording.marks, hasLength(1), reason: 'still waiting');

      // The next fold lands with the mark in the store: the row leaves.
      failing.fail = false;
      EventPresence.updateCache(
        byEvent: {
          gym.id: {march(5): PresenceStatus.present},
        },
      );
      recording.landMark();
      await tester.pump();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(button, findsNothing);
    });

    testWidgets('a group closed by its header stays closed through a '
        'presence refold', (tester) async {
      EventPresence.updateCache(
        byEvent: {
          gym.id: {
            march(5): PresenceStatus.missed,
            march(6): PresenceStatus.missed,
          },
        },
      );
      final robot = await open(tester, surface: tall);
      await robot.tapId(SemanticsIds.reportGroup('categories', 'gym'));
      final routine = robot.byId(SemanticsIds.reportRoutine(gym.id));
      expect(routine, findsNothing);

      await markPresent(tester, robot, 5, left: [6]);
      expect(robot.row(gym.id, march(5)), findsNothing);
      expect(robot.row(gym.id, march(6)), findsOneWidget);
      expect(routine, findsNothing);
      expect(glyphTurns(tester, robot, 'gym'), 0);
    });

    testWidgets('the Categories and the Missed Gym groups fold on their own', (
      tester,
    ) async {
      final robot = await open(tester, surface: tall);
      final routine = robot.byId(SemanticsIds.reportRoutine(gym.id));
      final missed = robot.row(gym.id, march(5));
      expect(routine, findsOneWidget);
      expect(missed, findsOneWidget);

      await robot.tapId(SemanticsIds.reportGroup('categories', 'gym'));
      expect(routine, findsNothing);
      expect(missed, findsOneWidget);

      await robot.tapId(SemanticsIds.reportGroup('missed', 'gym'));
      expect(missed, findsNothing);
      expect(routine, findsNothing);

      await robot.tapId(SemanticsIds.reportGroup('categories', 'gym'));
      expect(routine, findsOneWidget);
      expect(missed, findsNothing);
    });

    testWidgets('a span across months writes the month on a row: "Thu 29 '
        'Oct"; the start follows the 24-hour switch', (tester) async {
      seed([
        CalendarEvent(
          id: 'e-run',
          title: 'Run',
          categoryId: 'cardio',
          startDate: DateTime.utc(2026, 10, 29),
          rule: const OneTimeRecurrence(),
          time: const EventTime(startMinute: 17 * 60, durationMinutes: 60),
        ),
      ]);
      final span = OverviewCustomPeriod(
        DateTime.utc(2026, 10, 15),
        DateTime.utc(2026, 11, 15),
      );
      Finder subtitle(Pattern text) => find.descendant(
        of: find.bySemanticsIdentifier(
          SemanticsIds.reportRow('e-run', DateTime.utc(2026, 10, 29)),
        ),
        matching: find.textContaining(text, findRichText: true),
      );

      await open(tester, period: span, alwaysUse24HourFormat: true);
      expect(subtitle('Thu 29 Oct'), findsOneWidget);
      expect(subtitle('17:00'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());

      await open(tester, period: span, alwaysUse24HourFormat: false);
      expect(subtitle('Thu 29 Oct'), findsOneWidget);
      expect(subtitle(RegExp(r'5:00\sPM')), findsOneWidget);
      expect(subtitle('17:00'), findsNothing);
    });

    testWidgets('Ahead\'s Show as list starts the day after the counted end', (
      tester,
    ) async {
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2027, 6, 30),
        ),
      );
      final report = (robot.state as ReportReady).report;
      expect(report.countedTo, today);
      final more = robot.groupMore(ReportCard.ahead, 'gym');
      await robot.reveal(more);
      await tester.tap(more);
      await tester.pump();
      final look = (await robot.showAsListAndLeave(
        id: SemanticsIds.reportGroupList('ahead', 'gym'),
      ))!;
      expect(look.start, DateTime.utc(2026, 10, 31));
      expect(look.end, DateTime.utc(2027, 6, 30));
      expect(look.categoryIds, {'gym'});
    });

    group('a row tap opens the detail sheet in place', () {
      testWidgets('a dated row on its event and day; ✕ returns to the page '
          'with the offset held', (tester) async {
        final robot = await open(tester);
        final row = robot.row(todo.id, march(10));
        await robot.reveal(row);
        // Off the end, where a jump past the lists' estimated extent would
        // be corrected by the next layout whatever the sheet did.
        robot.scroll.jumpTo(robot.scroll.offset - 20);
        await tester.pump();
        final offset = robot.scroll.offset;

        await robot.openSheet(row);
        final sheet = robot.detailSheet!;
        expect(sheet.event.id, todo.id);
        expect(sheet.event.title, 'Tax form');
        expect(sheet.day, march(10));

        await robot.closeSheet();
        expect(robot.detailSheet, isNull);
        expect(robot.scroll.offset, offset);
      });

      testWidgets('a routine row opens on its latest day', (tester) async {
        final robot = await open(tester);
        final report = (robot.state as ReportReady).report;
        final latest = report.categories
            .firstWhere((group) => group.categoryId == 'gym')
            .rows
            .whereType<ReportRoutineRow>()
            .single
            .latestDay;
        expect(latest, march(31));

        await robot.openSheet(robot.byId(SemanticsIds.reportRoutine(gym.id)));
        final sheet = robot.detailSheet!;
        expect(sheet.event.id, gym.id);
        expect(sheet.day, latest);
      });

      testWidgets('a second tap while the sheet opens is ignored', (
        tester,
      ) async {
        final robot = await open(tester);
        final row = robot.row(todo.id, march(10));
        await robot.reveal(row);
        // Twice in one frame, before the sheet's barrier is laid out to
        // catch the second: the guard is what stops it.
        final tap = tester
            .widget<InkWell>(
              find.descendant(of: row, matching: find.byType(InkWell)).first,
            )
            .onTap!;
        tap();
        tap();
        await tester.pumpAndSettle();
        expect(find.byType(EventDetailSheet), findsOneWidget);
        await robot.closeSheet();
        expect(robot.detailSheet, isNull);
      });

      testWidgets('a row whose event has gone opens nothing', (tester) async {
        final robot = await open(tester);
        final row = robot.row(todo.id, march(10));
        await robot.reveal(row);
        // The delete arrives; its refold is held, so the old report — the
        // row with it — is still drawn, undimmed.
        gate = Completer<void>();
        seed([gym]);
        await tester.pump();
        expect(robot.state, isA<ReportFolding>());
        expect(robot.bodyAbsorbsTaps, isFalse);

        await tester.tap(row);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(robot.detailSheet, isNull);

        // The control: in the same held refold, a row whose event is still
        // loaded opens. Its tap is called straight, past the dim that has
        // come up since.
        expect(robot.state, isA<ReportFolding>());
        // Above the viewport by now, in the list's cache.
        tester
            .widget<FormPickerRow>(
              find.byWidgetPredicate(
                (w) =>
                    w is FormPickerRow &&
                    w.identifier == SemanticsIds.reportRoutine(gym.id),
                skipOffstage: false,
              ),
            )
            .onTap!();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(robot.detailSheet?.event.id, gym.id);
        gate!.complete();
        gate = null;
        await tester.pumpAndSettle();
        await robot.closeSheet();
      });
    });

    group('a Keep on the alarm page', () {
      testWidgets('pending at open is served after the first frame: a reload '
          'asked, the notice left standing', (tester) async {
        final recording = bloc as _RecordingCalendarBloc;
        AlertKeepNotice.instance.publish();
        await open(tester);
        expect(recording.loads, 1);
        expect(AlertKeepNotice.instance.hasPending, isTrue);
      });

      testWidgets('published while open asks a reload and never takes the '
          'notice', (tester) async {
        final recording = bloc as _RecordingCalendarBloc;
        await open(tester);
        expect(recording.loads, 0);
        final fullLoads = recording.fullLoads;

        AlertKeepNotice.instance.publish();
        await tester.pump();
        expect(recording.loads, 1);
        expect(recording.fullLoads, fullLoads, reason: 'no whole load asked');
        expect(AlertKeepNotice.instance.hasPending, isTrue);
      });

      testWidgets('already taken by a calendar beneath asks nothing', (
        tester,
      ) async {
        final recording = bloc as _RecordingCalendarBloc;
        void calendarBeneath() => AlertKeepNotice.instance.take();
        AlertKeepNotice.instance.addListener(calendarBeneath);
        addTearDown(
          () => AlertKeepNotice.instance.removeListener(calendarBeneath),
        );
        await open(tester);
        final fullLoads = recording.fullLoads;

        AlertKeepNotice.instance.publish();
        await tester.pump();
        expect(recording.loads, 0);
        expect(recording.fullLoads, fullLoads);
        expect(AlertKeepNotice.instance.hasPending, isFalse);
      });
    });

    testWidgets('a group\'s Show as list, past 200 rows, hands the overview '
        'the span and its category', (tester) async {
      seed([
        gym,
        CalendarEvent(
          id: 'e-walk',
          title: 'Walk',
          categoryId: 'rest',
          startDate: DateTime.utc(2026, 1, 1),
          rule: const DailyRecurrence(),
        ),
      ]);
      final robot = await open(
        tester,
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 1, 1),
          DateTime.utc(2026, 9, 30),
        ),
        categoryIds: {'rest'},
      );
      final more = robot.groupMore(ReportCard.categories, 'rest');
      await tester.ensureVisible(more);
      await tester.pump();
      await tester.tap(more);
      await tester.pump();
      final list = robot.byId(
        SemanticsIds.reportGroupList('categories', 'rest'),
      );
      await tester.scrollUntilVisible(list, 600);
      final look = (await robot.showAsListAndLeave(
        id: SemanticsIds.reportGroupList('categories', 'rest'),
      ))!;
      expect(look.start, DateTime.utc(2026, 1, 1));
      expect(look.end, DateTime.utc(2026, 9, 30));
      expect(look.categoryIds, {'rest'});
    });

    testWidgets('de at 2.0 on 360 × 780 lays the three cards out; the dark '
        'theme draws them; one Scrollable', (tester) async {
      EventPresence.updateCache(
        byEvent: {
          gym.id: {DateTime.utc(2026, 10, 5): PresenceStatus.missed},
        },
      );
      var robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        locale: const Locale('de'),
        textScale: 2.0,
      );
      // The three category cards; By tag draws tags, not categories.
      const categoryCards = [
        ReportCard.categories,
        ReportCard.missed,
        ReportCard.ahead,
      ];
      for (final card in categoryCards) {
        await tester.scrollUntilVisible(robot.group(card, 'gym'), 200);
        expect(tester.takeException(), isNull, reason: card.name);
      }
      await tester.scrollUntilVisible(
        robot.byId(SemanticsIds.reportShowList),
        200,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());

      robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 10),
        brightness: Brightness.dark,
        surface: tall,
      );
      for (final card in categoryCards) {
        expect(robot.group(card, 'gym'), findsOneWidget, reason: card.name);
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsOneWidget);
    });
  });

  testWidgets('no fold runs in a build: frames after Ready fold nothing', (
    tester,
  ) async {
    await open(tester);
    expect(service.foldCount, 1);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(service.foldCount, 1);
  });

  group('analytics (S4)', () {
    const nb = ' ';
    const sep = ReportLabels.separator;

    /// [folded] with the analytics laid on; the rest as it was folded.
    CalendarReport shaped(
      CalendarReport folded, {
      List<ReportGoal> goals = const [],
      List<ReportInsight> insights = const [],
      List<ReportDueRow> dueSoon = const [],
      List<ReportTag> tags = const [],
      int nominalMinutes = 0,
      int workingDays = 0,
      int publicHolidays = 0,
      Map<String, ReportMeasures>? measures,
      ReportYear? year,
      Map<LifeArea, int> balance = const {},
    }) => CalendarReport(
      span: folded.span,
      today: folded.today,
      tense: folded.tense,
      countedTo: folded.countedTo,
      previousSpan: folded.previousSpan,
      previousCounted: folded.previousCounted,
      events: folded.events,
      tiles: folded.tiles,
      skippedDays: folded.skippedDays,
      aheadCount: folded.aheadCount,
      categories: folded.categories,
      trend: folded.trend,
      missed: folded.missed,
      ahead: folded.ahead,
      measures: measures ?? folded.measures,
      goals: goals,
      insights: insights,
      dueSoon: dueSoon,
      tags: tags,
      nominalMinutes: nominalMinutes,
      workingDays: workingDays,
      publicHolidays: publicHolidays,
      year: year,
      balance: balance,
    );

    /// A goal on [categoryId] whose one period, in March, is [state].
    ReportGoal goal(String categoryId, GoalState state) => ReportGoal(
      categoryId: categoryId,
      measure: ReportMeasure.count,
      target: const ReportTarget(
        kind: TargetKind.atLeast,
        value: 20,
        period: TargetPeriod.month,
      ),
      periods: [
        ReportGoalPeriod(
          start: DateTime.utc(2026, 3, 1),
          end: DateTime.utc(2026, 3, 31),
          value: 30,
          expected: 20,
          state: state,
        ),
      ],
    );
    final threeGoals = [
      goal('gym', GoalState.met),
      goal('other', GoalState.met),
      goal('work', GoalState.missed),
    ];
    final due = ReportDueRow(
      categoryId: 'gym',
      eventId: gym.id,
      day: DateTime.utc(2026, 3, 31),
      kind: ReportDueKind.unmarked,
      state: ReportDueState.unmarked,
      days: 0,
    );
    const insight = ReportInsight(
      rule: InsightRule.t1,
      severity: 1,
      categoryId: 'gym',
      target: InsightTarget.categoryGroup,
      n1: 30,
      n2: 20,
      ratio: 0.5,
    );

    Finder label(String text) => find.byWidgetPredicate(
      (widget) => widget is FormSectionLabel && widget.text == text,
    );

    Finder bandText(String text) => find.descendant(
      of: find.byType(AgendaPeriodNav),
      matching: find.text(text),
    );

    testWidgets('the three cards stand above Totals under their labels with '
        'content, and are absent without', (tester) async {
      var robot = await open(tester);
      final l10n = robot.l10n;
      for (final text in [
        l10n.reportSectionGoals,
        l10n.reportSectionInsights,
        l10n.reportSectionDueSoon,
      ]) {
        expect(label(text), findsNothing, reason: text);
      }
      expect(robot.nav.subtitleTemplate, isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      service = _ShapingReportService(
        (folded) => shaped(
          folded,
          goals: [threeGoals.first],
          insights: const [insight],
          dueSoon: [due],
        ),
      );
      robot = await open(tester);
      final totals = tester.getTopLeft(label(l10n.reportSectionTotals)).dy;
      var above = 0.0;
      for (final text in [
        l10n.reportSectionGoals,
        l10n.reportSectionInsights,
        l10n.reportSectionDueSoon,
      ]) {
        expect(label(text), findsOneWidget, reason: text);
        final top = tester.getTopLeft(label(text)).dy;
        expect(top, greaterThan(above), reason: text);
        expect(top, lessThan(totals), reason: text);
        above = top;
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Hours tile says the counts-as hours, and the caption '
        'closes with the working days and them', (tester) async {
      service = _ShapingReportService(
        (folded) => shaped(
          folded,
          nominalMinutes: 6 * 60,
          workingDays: 22,
          publicHolidays: 1,
        ),
      );
      final robot = await open(tester);
      expect(
        tester.getSemantics(robot.tile(ReportTile.hours)).label,
        endsWith(', including 6 hours counted as'),
      );
      expect(
        robot.caption,
        endsWith(
          '${sep}22${nb}working${nb}days${sep}1${nb}public${nb}holiday'
          '${sep}Hours incl. 6${nb}h counted as',
        ),
      );
    });

    testWidgets('a plan month\'s caption holds only the working days', (
      tester,
    ) async {
      service = _ShapingReportService(
        (folded) => shaped(folded, workingDays: 21, publicHolidays: 1),
      );
      final robot = await open(
        tester,
        period: const OverviewMonthPeriod(2026, 12),
      );
      expect(
        robot.caption,
        '21${nb}working${nb}days${sep}1${nb}public${nb}holiday',
      );
    });

    testWidgets('the band counts the goals in en at 360, and falls back to '
        'the missed form where the template would shrink below 1.0', (
      tester,
    ) async {
      service = _ShapingReportService(
        (folded) => shaped(folded, goals: threeGoals),
      );
      var robot = await open(tester);
      // March is past: two of the three met.
      expect(robot.nav.subtitle, '31 events${sep}2 of 3 goals met');
      expect(robot.nav.compactSubtitle, '31 events${sep}1 missed');
      expect(bandText('31 events${sep}2 of 3 goals met'), findsOneWidget);
      expect(bandText('31 events${sep}1 missed'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      robot = await open(tester, locale: const Locale('ro'));
      final ro = robot.l10n;
      final goals = ro.reportGoalsMet(2, 3);
      expect(robot.nav.subtitle, endsWith(goals));
      expect(bandText(robot.nav.subtitle!), findsNothing);
      expect(bandText(robot.nav.compactSubtitle!), findsOneWidget);
      expect(robot.nav.compactSubtitle, endsWith(ro.dayListMissedCount(1)));
    });

    group('taps and anchoring (S4c-ii)', () {
      DateTime march(int day) => DateTime.utc(2026, 3, day);

      /// Replaces the calendar's events: a new state the report folds;
      /// another [presenceRevision] refolds the same events.
      void seed(List<CalendarEvent> events, {int presenceRevision = 0}) {
        // ignore: invalid_use_of_visible_for_testing_member
        bloc.emit(
          CalendarPageLoaded(
            allEvents: events,
            focusedDay: today,
            selectedDay: today,
            presenceRevision: presenceRevision,
          ),
        );
      }

      /// Six Cardio one-offs, one a day from March 1: the second group.
      final cardio = [
        for (var i = 0; i < 6; i++)
          CalendarEvent(
            id: 'e-cardio-$i',
            title: 'Cardio ${i + 1}',
            categoryId: 'cardio',
            startDate: march(1 + i),
            rule: const OneTimeRecurrence(),
          ),
      ];

      /// Seven more categories with a one-off each: Birthday and Other
      /// fall past the card's seven.
      final pastTheCap = [
        for (final id in const [
          'cardio',
          'rest',
          'holiday',
          'competition',
          'measurement',
          'mobility',
          'birthday',
        ])
          CalendarEvent(
            id: 'e-$id',
            title: id,
            categoryId: id,
            startDate: march(12),
            rule: const OneTimeRecurrence(),
          ),
      ];

      ReportInsight insightTo(
        InsightTarget target, {
        String? categoryId = 'cardio',
        String? tagKey,
        DateTime? day,
        DateTime? dayEnd,
      }) => ReportInsight(
        rule: InsightRule.t1,
        severity: 1,
        categoryId: categoryId,
        tagKey: tagKey,
        target: target,
        day: day,
        dayEnd: dayEnd,
        n1: 30,
        n2: 20,
        ratio: 0.5,
      );

      ReportDueRow unmarkedOn(int day) => ReportDueRow(
        categoryId: 'gym',
        eventId: gym.id,
        day: march(day),
        kind: ReportDueKind.unmarked,
        state: ReportDueState.unmarked,
        days: 31 - day,
      );

      double bodyTop(WidgetTester tester) => tester
          .getRect(find.bySemanticsIdentifier(SemanticsIds.reportBody))
          .top;

      SemanticsData semanticsOf(WidgetTester tester, String id) => tester
          .getSemantics(find.bySemanticsIdentifier(id))
          .getSemanticsData();

      testWidgets('a goal tap pushes its Goal page over this bloc; its closed '
          'group stays closed and the body does not move (D14)', (
        tester,
      ) async {
        seed([gym, todo, ...cardio]);
        service = _ShapingReportService(
          (folded) => shaped(folded, goals: [goal('cardio', GoalState.met)]),
        );
        final robot = await open(tester);
        final header = robot.group(ReportCard.categories, 'cardio');
        await robot.reveal(header);
        await tester.tap(header);
        await tester.pump();
        expect(robot.row('e-cardio-0', march(1)), findsNothing);
        robot.scroll.jumpTo(0);
        await tester.pump();

        final folds = tester.widget<ReportBody>(find.byType(ReportBody)).folds;
        final scroll = robot.scroll;
        await robot.tapId(SemanticsIds.reportGoal('cardio'));
        await tester.pumpAndSettle();
        expect(robot.detailSubject, const ReportGoalDetail('cardio'));
        expect(robot.detailReadsReportBloc, isTrue);
        expect(scroll.offset, 0);
        expect(folds.isOpen(ReportCard.categories, 'cardio'), isFalse);
        expect(tester.takeException(), isNull);
        await robot.backFromDetail();
        expect(robot.row('e-cardio-0', march(1)), findsNothing);
      });

      testWidgets('a goal past the cap and a goal with no group are both '
          'buttons, and each pushes its Goal page; the More categories sheet '
          'stays shut (D14)', (tester) async {
        final handle = tester.ensureSemantics();
        seed([gym, todo, ...pastTheCap]);
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            goals: [
              goal('birthday', GoalState.met),
              goal('work', GoalState.met),
            ],
          ),
        );
        final robot = await open(tester);
        expect(
          (robot.state as ReportReady).report.categories
              .skip(7)
              .map((group) => group.categoryId),
          contains('birthday'),
        );
        for (final id in ['work', 'birthday']) {
          final row = semanticsOf(tester, SemanticsIds.reportGoal(id));
          expect(row.flagsCollection.isButton, isTrue, reason: id);
          expect(row.hasAction(SemanticsAction.tap), isTrue, reason: id);
        }

        for (final id in ['work', 'birthday']) {
          await robot.tapId(SemanticsIds.reportGoal(id));
          await tester.pumpAndSettle();
          expect(robot.detailSubject, ReportGoalDetail(id), reason: id);
          expect(robot.detailReadsReportBloc, isTrue, reason: id);
          expect(find.byType(ReportMoreCategoriesSheet), findsNothing);
          await robot.backFromDetail();
          expect(robot.detailCount, 0, reason: id);
        }
        expect(robot.byId(SemanticsIds.reportMoreClose), findsNothing);
        handle.dispose();
      });

      for (final (name, target, header, tags) in [
        (
          'a category group, Cardio',
          InsightTarget.categoryGroup,
          SemanticsIds.reportGroup(ReportCard.categories.name, 'cardio'),
          <ReportTag>[],
        ),
        (
          'a tag\'s rows, in the By tag card',
          InsightTarget.tagRows,
          SemanticsIds.reportTag('ana'),
          [
            ReportTag(
              key: 'ana',
              label: 'Ana',
              events: 1,
              count: 3,
              minutes: 0,
              categoryIds: const ['cardio', 'gym'],
              // Rows under the header, so the scroll can bring it to the
              // top rather than stop at its end.
              rows: [
                for (final day in [1, 6, 8])
                  ReportDatedRow(
                    eventId: gym.id,
                    day: DateTime.utc(2026, 10, day),
                  ),
              ],
            ),
          ],
        ),
      ]) {
        testWidgets('an insight on $name opens it and lands its header at '
            'the top, and pushes no detail (D14)', (tester) async {
          seed([gym, todo, ...cardio]);
          service = _ShapingReportService(
            (folded) => shaped(
              folded,
              tags: tags,
              insights: [
                insightTo(
                  target,
                  categoryId: target == InsightTarget.tagRows
                      ? 'gym'
                      : 'cardio',
                  tagKey: 'ana',
                ),
              ],
            ),
          );
          final robot = await open(tester);
          await robot.tapId(SemanticsIds.reportInsight(0));
          await tester.pumpAndSettle();
          expect(
            tester.getRect(robot.byId(header)).top,
            closeTo(bodyTop(tester), 0.5),
          );
          expect(robot.detailCount, 0);
        });
      }

      testWidgets('an insight on Due soon scrolls the card\'s label to the '
          'top', (tester) async {
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            goals: [goal('gym', GoalState.met)],
            insights: [insightTo(InsightTarget.dueSoon)],
            dueSoon: [unmarkedOn(20)],
          ),
        );
        final robot = await open(tester);
        final dueSoon = label(robot.l10n.reportSectionDueSoon);
        expect(tester.getRect(dueSoon).top, greaterThan(bodyTop(tester)));
        await robot.tapId(SemanticsIds.reportInsight(0));
        await tester.pumpAndSettle();
        expect(tester.getRect(dueSoon).top, closeTo(bodyTop(tester), 0.5));
      });

      testWidgets('an insight on days hands the overview its span and its '
          'category; one with no day has no tap', (tester) async {
        final handle = tester.ensureSemantics();
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            insights: [
              insightTo(
                InsightTarget.overviewDays,
                categoryId: 'gym',
                day: march(2),
                dayEnd: march(8),
              ),
              insightTo(InsightTarget.overviewDays, categoryId: 'gym'),
              insightTo(InsightTarget.categoryGroup, categoryId: 'work'),
            ],
          ),
        );
        final robot = await open(tester);
        for (final rank in [1, 2]) {
          expect(
            semanticsOf(
              tester,
              SemanticsIds.reportInsight(rank),
            ).hasAction(SemanticsAction.tap),
            isFalse,
            reason: '$rank',
          );
        }
        await tester.tap(robot.byId(SemanticsIds.reportInsight(0)));
        final look = AppNavigator.pendingOverviewLook.value;
        AppNavigator.pendingOverviewLook.value = null;
        handle.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(look?.start, march(2));
        expect(look?.end, march(8));
        expect(look?.categoryIds, {'gym'});
      });

      testWidgets('a due row opens the detail sheet on its day; a gap row on '
          'the last kept day, its day less the limit (M)', (tester) async {
        final gap = ReportDueRow(
          categoryId: 'gym',
          eventId: gym.id,
          day: march(31),
          kind: ReportDueKind.gap,
          state: ReportDueState.overdue,
          days: 3,
        );
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            goals: [
              ReportGoal(
                categoryId: 'gym',
                measure: ReportMeasure.count,
                target: const ReportTarget(kind: TargetKind.maxGap, value: 14),
                gap: const ReportGapState(
                  daysSince: 17,
                  limit: 14,
                  state: GapState.overdue,
                ),
              ),
            ],
            dueSoon: [gap, unmarkedOn(20)],
          ),
        );
        final robot = await open(tester);
        await robot.openSheet(
          robot.byId(SemanticsIds.reportDue(gym.id, march(20))),
        );
        expect(robot.detailSheet?.event.id, gym.id);
        expect(robot.detailSheet?.day, march(20));
        await robot.closeSheet();

        await robot.openSheet(
          robot.byId(SemanticsIds.reportDue(gym.id, march(31))),
        );
        expect(robot.detailSheet?.event.id, gym.id);
        expect(robot.detailSheet?.day, march(17));
        await robot.closeSheet();
      });

      testWidgets('"Show less" on an expanded Due soon card keeps the '
          'disclosure where the finger was', (tester) async {
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            dueSoon: [for (var day = 1; day <= 8; day++) unmarkedOn(day)],
          ),
        );
        final robot = await open(tester);
        final more = robot.byId(SemanticsIds.reportDueMore);
        await robot.tapId(SemanticsIds.reportDueMore);
        expect(find.text('Show less'), findsOneWidget);
        robot.scroll.jumpTo(200);
        await tester.pump();
        final tapY = tester.getRect(more).top;
        expect(tapY, greaterThan(bodyTop(tester)));

        await robot.tapId(SemanticsIds.reportDueMore);
        expect(find.text('2 more'), findsOneWidget);
        expect(robot.scroll.offset, lessThan(200));
        expect(tester.getRect(more).top, closeTo(tapY, 0.5));
        await tester.pumpAndSettle();
        expect(tester.getRect(more).top, closeTo(tapY, 0.5));
        expect(tester.takeException(), isNull);
      });

      testWidgets('a refold that grows Insights holds the Totals label and '
          'what is below it; at offset 0 the offset stays 0 (R)', (
        tester,
      ) async {
        var insights = 1;
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            insights: [
              for (var i = 0; i < insights; i++)
                insightTo(InsightTarget.categoryGroup, categoryId: 'gym'),
            ],
            dueSoon: [unmarkedOn(20)],
          ),
        );
        var robot = await open(tester);
        // Above the viewport once scrolled, so offstage to a plain finder.
        final totals = find.byWidgetPredicate(
          (widget) =>
              widget is FormSectionLabel &&
              widget.text == robot.l10n.reportSectionTotals,
          skipOffstage: false,
        );
        final gymHeader = robot.group(ReportCard.categories, 'gym');
        // Past Due soon and the Totals label: Categories under the finger.
        robot.scroll.jumpTo(tester.getRect(totals).top - bodyTop(tester) + 120);
        await tester.pump();
        expect(tester.getRect(totals).top, lessThan(bodyTop(tester)));
        final label0 = tester.getRect(totals).top;
        final header0 = tester.getRect(gymHeader).top;
        final offset0 = robot.scroll.offset;

        insights = 2;
        seed([gym, todo], presenceRevision: 1);
        await tester.pump();
        await tester.pump();
        expect(
          find.bySemanticsIdentifier(
            SemanticsIds.reportInsight(1),
            skipOffstage: false,
          ),
          findsOneWidget,
        );
        expect(robot.scroll.offset, greaterThan(offset0));
        expect(tester.getRect(totals).top, closeTo(label0, 0.01));
        expect(tester.getRect(gymHeader).top, closeTo(header0, 0.01));
        await tester.pumpAndSettle();
        expect(tester.getRect(gymHeader).top, closeTo(header0, 0.01));
        await tester.pumpWidget(const SizedBox.shrink());

        insights = 1;
        robot = await open(tester);
        expect(robot.scroll.offset, 0);
        final first = tester.getRect(label(robot.l10n.reportSectionInsights));
        insights = 2;
        seed([gym, todo], presenceRevision: 2);
        await tester.pumpAndSettle();
        expect(robot.byId(SemanticsIds.reportInsight(1)), findsOneWidget);
        expect(robot.scroll.offset, 0);
        expect(tester.getRect(label(robot.l10n.reportSectionInsights)), first);
      });

      testWidgets('at the end a refold that grows Insights while Missed '
          'leaves arms the slack: the corrected offset stays inside the new '
          'end and nothing springs back (R, D40)', (tester) async {
        var insights = 1;
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            insights: [
              for (var i = 0; i < insights; i++)
                insightTo(InsightTarget.categoryGroup, categoryId: 'gym'),
            ],
            dueSoon: [unmarkedOn(20)],
          ),
        );
        final robot = await open(tester);
        for (var i = 0; i < 2; i++) {
          robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
          await tester.pump();
        }
        expect(robot.group(ReportCard.missed, 'gym'), findsOneWidget);
        final offset0 = robot.scroll.offset;

        // The one missed day marked elsewhere: the Missed card leaves below
        // while a second insight grows the cards above.
        insights = 2;
        EventPresence.updateCache(byEvent: const {});
        seed([gym, todo], presenceRevision: 1);
        await tester.pump();
        await tester.pump();
        // Far above the viewport, so out of the semantics tree: read the
        // report drawn instead.
        final drawn = (robot.state as ReportReady).report;
        expect(drawn.insights, hasLength(2));
        expect(drawn.missed, isEmpty);
        final position = robot.scroll.position;
        expect(position.pixels, greaterThan(offset0), reason: 'corrected');
        expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
        final pixels = position.pixels;
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(position.pixels, pixels);
        }
      });

      final threeRecords = [
        ReportRecord(
          kind: ReportRecordKind.busiestMonth,
          value: 30,
          start: march(1),
          end: march(31),
        ),
        ReportRecord(
          kind: ReportRecordKind.busiestWeek,
          value: 7,
          start: march(2),
          end: march(8),
        ),
        ReportRecord(
          kind: ReportRecordKind.socialMonth,
          value: 1,
          start: march(1),
          end: march(31),
        ),
      ];

      /// A year block of [records] and a strip for each of [strips].
      ReportYear yearOf(List<ReportRecord> records, List<String> strips) =>
          ReportYear(
            records: records,
            months: {
              for (final id in strips)
                id: const [9, 8, 31, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            },
            spans: {
              for (final id in strips) id: (first: march(1), last: march(31)),
            },
          );

      for (final (name, before, after) in [
        (
          'Records 1 → 3',
          yearOf(threeRecords.take(1).toList(), const ['gym']),
          yearOf(threeRecords, const ['gym']),
        ),
        (
          'a Months strip set that grows',
          yearOf(threeRecords.take(1).toList(), const ['gym']),
          yearOf(threeRecords.take(1).toList(), const ['gym', 'other']),
        ),
      ]) {
        testWidgets('at the end a refold with $name while Missed leaves arms '
            'the slack: the corrected offset stays inside the new end and '
            'nothing springs back (R, D40)', (tester) async {
          var year = before;
          service = _ShapingReportService(
            (folded) => shaped(folded, dueSoon: [unmarkedOn(20)], year: year),
          );
          final robot = await open(tester);
          for (var i = 0; i < 2; i++) {
            robot.scroll.jumpTo(robot.scroll.position.maxScrollExtent);
            await tester.pump();
          }
          expect(robot.group(ReportCard.missed, 'gym'), findsOneWidget);
          final offset0 = robot.scroll.offset;

          // The one missed day marked elsewhere: the Missed card leaves
          // below while the year block grows above Categories.
          year = after;
          EventPresence.updateCache(byEvent: const {});
          seed([gym, todo], presenceRevision: 1);
          await tester.pump();
          await tester.pump();
          final drawn = (robot.state as ReportReady).report;
          expect(drawn.year, after);
          expect(drawn.missed, isEmpty);
          final position = robot.scroll.position;
          expect(position.pixels, greaterThan(offset0), reason: 'corrected');
          expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
          final pixels = position.pixels;
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(position.pixels, pixels);
          }
        });
      }

      testWidgets('a gap row past the lookback opens the detail sheet on the '
          'event\'s start day: its last kept day is unknown (M)', (
        tester,
      ) async {
        final gap = ReportDueRow(
          categoryId: 'gym',
          eventId: gym.id,
          day: march(31),
          kind: ReportDueKind.gap,
          state: ReportDueState.overdue,
          days: 400,
          beyondLookback: true,
        );
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            goals: [
              ReportGoal(
                categoryId: 'gym',
                measure: ReportMeasure.count,
                target: const ReportTarget(kind: TargetKind.maxGap, value: 14),
                gap: const ReportGapState(
                  daysSince: 414,
                  limit: 14,
                  state: GapState.overdue,
                  beyondLookback: true,
                ),
              ),
            ],
            dueSoon: [gap],
          ),
        );
        final robot = await open(tester);
        await robot.openSheet(
          robot.byId(SemanticsIds.reportDue(gym.id, march(31))),
        );
        expect(robot.detailSheet?.event.id, gym.id);
        expect(robot.detailSheet?.day, DateTime.utc(2026, 1, 1));
        await robot.closeSheet();
      });

      testWidgets('the settings\' currency reaches the labels: a budget '
          'goal\'s caption carries the symbol', (tester) async {
        await settings.setMoneyCurrencySymbol('€');
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            goals: [
              ReportGoal(
                categoryId: 'gym',
                measure: ReportMeasure.money,
                target: const ReportTarget(
                  kind: TargetKind.budget,
                  value: 120000,
                  period: TargetPeriod.month,
                ),
                periods: [
                  ReportGoalPeriod(
                    start: march(1),
                    end: march(31),
                    value: 134000,
                    expected: 120000,
                    state: GoalState.over,
                  ),
                ],
              ),
            ],
          ),
        );
        await open(tester);
        final row = tester.widget<FormMeterRow>(
          find
              .ancestor(
                of: find.bySemanticsIdentifier(SemanticsIds.reportGoal('gym')),
                matching: find.byType(FormMeterRow),
              )
              .first,
        );
        expect(row.caption, contains('€'));
      });

      testWidgets('the report\'s measures reach the More categories sheet: a '
          'profiled header past the cap leads with its primary (N)', (
        tester,
      ) async {
        seed([gym, todo, ...pastTheCap]);
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            measures: {
              ...folded.measures,
              'birthday': const ReportMeasures(
                categoryId: 'birthday',
                primary: ReportMeasure.hours,
                profiled: true,
                minutes: 120,
              ),
            },
          ),
        );
        final robot = await open(tester);
        expect(
          (robot.state as ReportReady).report.categories
              .skip(7)
              .map((group) => group.categoryId),
          contains('birthday'),
        );
        // Read before the sheet covers the page the robot reads it from.
        final hours = robot.l10n.reportHours('2');
        await robot.reveal(robot.byId(SemanticsIds.reportCategoriesMore));
        await robot.tapId(SemanticsIds.reportCategoriesMore);
        await tester.pumpAndSettle();
        expect(find.byType(ReportMoreCategoriesSheet), findsOneWidget);
        final header = find.descendant(
          of: find.byType(ReportMoreCategoriesSheet),
          matching: find.bySemanticsIdentifier(
            SemanticsIds.reportGroup('categories', 'birthday'),
          ),
        );
        await tester.scrollUntilVisible(
          header,
          200,
          scrollable: find.descendant(
            of: find.byType(ReportMoreCategoriesSheet),
            matching: find.byType(Scrollable),
          ),
        );
        final row = tester.widget<FormMeterRow>(
          find.ancestor(of: header, matching: find.byType(FormMeterRow)).first,
        );
        expect(row.caption, startsWith(hours));
      });
    });

    // Each entry point the record's §5.1 names, tapped on the page: the
    // pushed detail's subject, over the report's own bloc (D1).
    group('details (D14)', () {
      for (final (tile, measure) in [
        (ReportTile.events, ReportBreakdownMeasure.events),
        (ReportTile.attended, ReportBreakdownMeasure.attendance),
        (ReportTile.missed, ReportBreakdownMeasure.attendance),
        (ReportTile.hours, ReportBreakdownMeasure.hours),
        (ReportTile.tasks, ReportBreakdownMeasure.tasks),
      ]) {
        testWidgets('the ${tile.name} tile pushes the whole report\'s detail '
            'on ${measure.name}', (tester) async {
          final robot = await open(tester);
          await robot.reveal(robot.tile(tile));
          await tester.tap(robot.tile(tile));
          await tester.pumpAndSettle();
          expect(
            robot.detailSubject,
            ReportTimeDetail(const ReportScopeAll(), measure: measure),
          );
          expect(robot.detailReadsReportBloc, isTrue);
        });
      }

      testWidgets('a Balance row pushes its life area\'s detail on Hours', (
        tester,
      ) async {
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            balance: const {LifeArea.health: 600, LifeArea.work: 120},
          ),
        );
        final robot = await open(tester);
        final row = robot.byId(SemanticsIds.reportBalance(LifeArea.work.name));
        await robot.reveal(row);
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(
          robot.detailSubject,
          const ReportTimeDetail(
            ReportScopeArea(LifeArea.work),
            measure: ReportBreakdownMeasure.hours,
          ),
        );
        expect(robot.detailReadsReportBloc, isTrue);
      });

      testWidgets('an open By tag group ends in Over time, which pushes the '
          'tag\'s detail on Events; a closed one draws none', (tester) async {
        service = _ShapingReportService(
          (folded) => shaped(
            folded,
            tags: [
              ReportTag(
                key: 'ana',
                label: 'Ana',
                events: 1,
                count: 3,
                minutes: 0,
                categoryIds: const ['gym'],
                rows: [
                  for (final day in [2, 9, 16])
                    ReportDatedRow(
                      eventId: gym.id,
                      day: DateTime.utc(2026, 3, day),
                    ),
                ],
              ),
            ],
          ),
        );
        final robot = await open(tester);
        final header = robot.byId(SemanticsIds.reportTag('ana'));
        final overTime = robot.byId(SemanticsIds.reportDetailTagOpen('ana'));
        await robot.reveal(header);
        expect(overTime, findsNothing);
        await tester.tap(header);
        await tester.pumpAndSettle();
        await robot.reveal(overTime);
        await tester.tap(overTime);
        await tester.pumpAndSettle();
        expect(
          robot.detailSubject,
          const ReportTimeDetail(ReportScopeTag('ana')),
        );
        expect(robot.detailReadsReportBloc, isTrue);
      });
    });

    group('the owner\'s cards (W)', () {
      /// The three cards above Totals, each with content.
      CalendarReport three(CalendarReport folded) => shaped(
        folded,
        goals: [threeGoals.first],
        insights: const [insight],
        dueSoon: [due],
      );

      ReportBody body(WidgetTester tester) =>
          tester.widget<ReportBody>(find.byType(ReportBody));

      Finder dueIds() => find.bySemanticsIdentifier(RegExp('^report-due'));

      testWidgets('with Due soon off the page draws no due row; Goals, '
          'Insights and Totals stand', (tester) async {
        service = _ShapingReportService(three);
        await open(tester);
        expect(dueIds(), findsWidgets);
        await tester.pumpWidget(const SizedBox.shrink());

        final cards = ReportCards.defaults.toggled(
          ReportCardKind.dueSoon,
          false,
        );
        await settings.setReportCards(cards);
        final robot = await open(tester);
        final l10n = robot.l10n;
        expect(body(tester).cards, cards);
        expect(dueIds(), findsNothing);
        expect(label(l10n.reportSectionDueSoon), findsNothing);
        for (final text in [
          l10n.reportSectionGoals,
          l10n.reportSectionInsights,
          l10n.reportSectionTotals,
        ]) {
          expect(label(text), findsOneWidget, reason: text);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('a resume with new cards re-arranges the body over the '
          'same report: no refold', (tester) async {
        // The service's memo hands a resume the very fold it answered
        // before; the shaping keeps that, as the real report would.
        CalendarReport? base;
        late CalendarReport answered;
        service = _ShapingReportService(
          (folded) => identical(folded, base)
              ? answered
              : answered = three(base = folded),
        );
        final robot = await open(tester);
        final l10n = robot.l10n;
        final drawn = body(tester).report;
        expect(label(l10n.reportSectionDueSoon), findsOneWidget);
        expect(
          tester.getTopLeft(label(l10n.reportSectionGoals)).dy,
          lessThan(tester.getTopLeft(label(l10n.reportSectionTotals)).dy),
        );

        final cards = ReportCards.defaults
            .toggled(ReportCardKind.dueSoon, false)
            .moved(ReportCardKind.totals.index, 0);
        await settings.setReportCards(cards);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(robot.state, isA<ReportReady>());
        expect(body(tester).cards, cards);
        expect(identical(body(tester).report, drawn), isTrue);
        expect(label(l10n.reportSectionDueSoon), findsNothing);
        expect(dueIds(), findsNothing);
        expect(
          tester.getTopLeft(label(l10n.reportSectionTotals)).dy,
          lessThan(tester.getTopLeft(label(l10n.reportSectionGoals)).dy),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('cards written while Settings covers the page re-arrange '
          'it on the way back: the pop asks again, no refold', (tester) async {
        CalendarReport? base;
        late CalendarReport answered;
        service = _ShapingReportService(
          (folded) => identical(folded, base)
              ? answered
              : answered = three(base = folded),
        );
        final robot = await open(tester);
        final l10n = robot.l10n;
        final drawn = body(tester).report;
        final navigator = AppNavigator.navigatorKey.currentState!;
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Scaffold()),
          ),
        );
        await tester.pumpAndSettle();

        final cards = ReportCards.defaults.toggled(ReportCardKind.goals, false);
        await settings.setReportCards(cards);
        navigator.pop();
        await tester.pumpAndSettle();
        expect(robot.state, isA<ReportReady>());
        expect(body(tester).cards, cards);
        expect(identical(body(tester).report, drawn), isTrue);
        expect(label(l10n.reportSectionGoals), findsNothing);
        expect(label(l10n.reportSectionInsights), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      group('the slack follows the shape of every card drawn', () {
        DateTime march(int day) => DateTime.utc(2026, 3, day);

        /// Another presence revision: the same look refolds.
        void refold(int presenceRevision) {
          // ignore: invalid_use_of_visible_for_testing_member
          bloc.emit(
            CalendarPageLoaded(
              allEvents: [gym, todo],
              focusedDay: today,
              selectedDay: today,
              presenceRevision: presenceRevision,
            ),
          );
        }

        int arms(WidgetTester tester) => body(tester).slack!.value.arms;

        ReportTag tagOf(String key) => ReportTag(
          key: key,
          label: key,
          events: 1,
          count: 1,
          minutes: 0,
          categoryIds: const ['gym'],
          rows: [ReportDatedRow(eventId: gym.id, day: march(2))],
        );

        /// A goal on gym whose March value is [value].
        ReportGoal gymGoal(int value) => ReportGoal(
          categoryId: 'gym',
          measure: ReportMeasure.count,
          target: const ReportTarget(
            kind: TargetKind.atLeast,
            value: 20,
            period: TargetPeriod.month,
          ),
          periods: [
            ReportGoalPeriod(
              start: march(1),
              end: march(31),
              value: value,
              expected: 20,
              state: GoalState.met,
            ),
          ],
        );

        for (final (name, cards, armed) in [
          (
            'By tag first',
            ReportCards.defaults.moved(ReportCardKind.tags.index, 0),
            1,
          ),
          (
            'By tag off',
            ReportCards.defaults.toggled(ReportCardKind.tags, false),
            0,
          ),
        ]) {
          testWidgets('with $name a refold whose tags change arms $armed', (
            tester,
          ) async {
            var tags = [tagOf('morning')];
            service = _ShapingReportService(
              (folded) => shaped(folded, tags: tags),
            );
            await settings.setReportCards(cards);
            await open(tester);
            final before = arms(tester);

            tags = [tagOf('morning'), tagOf('evening')];
            refold(1);
            await tester.pumpAndSettle();
            expect((body(tester).report!.tags).map((tag) => tag.key), [
              'morning',
              'evening',
            ]);
            expect(arms(tester), before + armed);
          });
        }

        testWidgets('with Goals last a goal\'s value arms nothing, a goal '
            'more arms once', (tester) async {
          final order = ReportCards.defaults.order;
          await settings.setReportCards(
            ReportCards.defaults.moved(
              order.indexOf(ReportCardKind.goals),
              order.length - 1,
            ),
          );
          var goals = [gymGoal(30)];
          service = _ShapingReportService(
            (folded) => shaped(folded, goals: goals),
          );
          await open(tester);
          final before = arms(tester);

          goals = [gymGoal(31)];
          refold(1);
          await tester.pumpAndSettle();
          expect(body(tester).report!.goals, goals);
          expect(arms(tester), before, reason: 'a value never changes shape');

          goals = [gymGoal(31), threeGoals[1]];
          refold(2);
          await tester.pumpAndSettle();
          expect(body(tester).report!.goals, hasLength(2));
          expect(arms(tester), before + 1, reason: 'a count does');
        });
      });
    });
  });

  testWidgets('the page wires its details: a tap on Over time pushes the '
      'whole report\'s detail, unstamped, over this bloc', (tester) async {
    final robot = await open(tester);
    expect(
      tester.widget<ReportBody>(find.byType(ReportBody)).onDetail,
      isNotNull,
    );
    await robot.reveal(robot.byId(SemanticsIds.reportTrend));
    await tester.tap(robot.byId(SemanticsIds.reportTrend));
    await tester.pumpAndSettle();
    final page = find.byType(CalendarReportDetailPage);
    expect(page, findsOneWidget);
    expect(
      tester.widget<CalendarReportDetailPage>(page).subject,
      const ReportTimeDetail(ReportScopeAll()),
    );
    expect(ModalRoute.of(tester.element(page))?.settings.arguments, isNull);
    expect(
      tester.element(page).read<CalendarReportBloc>(),
      same(
        tester
            .element(
              find.bySemanticsIdentifier(
                SemanticsIds.reportBody,
                skipOffstage: false,
              ),
            )
            .read<CalendarReportBloc>(),
      ),
    );
  });
}
