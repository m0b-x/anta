import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/controllers/check_editor_flow.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/pages/calendar_linked_views_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/agenda_period_nav.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/calendar_check_list_row.dart';
import 'package:anta/widgets/calendar_check_strip.dart';
import 'package:anta/widgets/calendar_header_menus.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/report_refold_dim.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/permission_ask_probe.dart';
import 'support/calendar_check_editor_robot.dart';
import 'support/calendar_check_notice_robot.dart';
import 'support/calendar_check_rule_robot.dart';

/// A calendar bloc that counts the whole loads and records the view
/// refreshes it is asked for, and keeps both from the event store, which a
/// widget test under FakeAsync must not open.
class _RecordingCalendarBloc extends CalendarBloc {
  _RecordingCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  int fullLoads = 0;
  final List<RefreshCalendarView> refreshes = [];

  @override
  void add(CalendarPageEvent event) {
    if (event is LoadCalendarEvents) {
      fullLoads++;
      return;
    }
    if (event is RefreshCalendarView) {
      refreshes.add(event);
      return;
    }
    super.add(event);
  }
}

/// An import/export bloc that records the calendar exports it is handed and
/// never answers them: the real one would reach the share sheet.
class _RecordingImportExportBloc extends ImportExportBloc {
  _RecordingImportExportBloc({required super.service});

  final List<ExportCalendarRequested> calendars = [];

  @override
  void add(ImportExportEvent event) {
    if (event is ExportCalendarRequested) {
      calendars.add(event);
      return;
    }
    super.add(event);
  }
}

/// Frames a case releases by hand while [hold] is on; otherwise each wait
/// ends at once — what the page's bloc waits on before a fold.
class _Frames {
  bool hold = false;
  final List<Completer<void>> _waiting = [];

  Future<void> next() {
    if (!hold) return Future.value();
    final frame = Completer<void>();
    _waiting.add(frame);
    return frame.future;
  }

  void release() {
    hold = false;
    pass();
  }

  /// Ends the frames waited on so far and keeps holding the next ones: a
  /// read of several slices moves one slice.
  void pass() {
    final now = List.of(_waiting);
    _waiting.clear();
    for (final frame in now) {
      frame.complete();
    }
  }
}

/// A store that takes every write and publishes it through the facade as the
/// real one does, with no database under the widget tests' fake clock.
class _PublishingStore implements CalendarCheckService {
  int _made = 0;

  static void _publish(Iterable<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async {
    final check = draft.copyWith(
      id: 'made-${_made++}',
      sortOrder: CalendarChecks.all.length,
    );
    _publish([...CalendarChecks.all, check]);
    return check;
  }

  /// Lands an edit on the facade — its table here — as the real store does
  /// on its row.
  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final stored = CalendarChecks.byId(check.id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    final landed = (base == null ? check : check.landOn(stored, from: base))
        .copyWith(
          enabled: stored.enabled,
          sortOrder: stored.sortOrder,
          createdAt: stored.createdAt,
        );
    if (landed == stored) return CheckWriteOutcome.unchanged;
    _publish([
      for (final live in CalendarChecks.all)
        live.id == check.id ? landed : live,
    ]);
    return CheckWriteOutcome.written;
  }

  @override
  Future<void> delete(String id) async =>
      _publish(CalendarChecks.all.where((check) => check.id != id));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [_PublishingStore] whose written edit is gone from the facade by the
/// time the write answers: a pull's delete reloaded right behind it.
class _GoneAfterWriteStore extends _PublishingStore {
  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final outcome = await super.save(check, base: base);
    _PublishingStore._publish(
      CalendarChecks.all.where((live) => live.id != check.id),
    );
    return outcome;
  }
}

/// Every event a page's bloc is handed, through the global observer, which
/// a bloc reads as it is built: what the page sends, refused or not.
class _ChecksEvents extends BlocObserver {
  final List<ChecksEvent> events = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is ChecksEvent) events.add(event);
  }
}

/// The Checks page (`docs/calendar-checks-roadmap.md` S2a, S2d; the spec
/// `docs/calendar-checks-specs/pages.md` §2): its bar, the title menu's
/// switch to the other views, the band, the groups of check rows in every
/// state of the page's bloc, the empty state, and the editor the "add"
/// controls and a row that must be edited first open (S3b-2).
void main() {
  late _RecordingCalendarBloc bloc;
  late _RecordingImportExportBloc importExport;
  late AppDatabase db;
  late _Frames frames;

  /// What the page reads today from; a case moves it to cross a day.
  var now = DateTime(2026, 12, 7, 10); // a Monday

  final en = AppLocalizationsEn();
  final de = AppLocalizationsDe();
  final ro = AppLocalizationsRo();

  final gym = CalendarEvent(
    id: 'e-gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
  );

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarChecks.resetCache();
    now = DateTime(2026, 12, 7, 10);
    frames = _Frames();
    db = await openTestDatabase();
    // The page's bloc reads its scale through the real settings.
    SettingsService.forTesting(db);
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
    bloc = _RecordingCalendarBloc();
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: [gym],
        focusedDay: DateTime.utc(2026, 12, 7),
        selectedDay: DateTime.utc(2026, 12, 7),
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await importExport.close();
    CalendarChecks.resetCache();
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  /// Drift answers on futures `FakeAsync` alone never completes, so real
  /// time and pumped frames are interleaved, as the settings suites do.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// The page's bloc, read through the body, which every state draws.
  CalendarChecksBloc checksOf(WidgetTester tester) =>
      tester.element(byId(SemanticsIds.checksBody)).read<CalendarChecksBloc>();

  AgendaPeriodNav navOf(WidgetTester tester) =>
      tester.widget<AgendaPeriodNav>(find.byType(AgendaPeriodNav));

  var created = 0;
  CalendarCheck check(
    String id, {
    TargetPeriod period = TargetPeriod.week,
    CheckRule rule = const CheckRule(target: 3),
    bool enabled = true,
  }) => CalendarCheck(
    id: id,
    period: period,
    rules: [rule],
    enabled: enabled,
    sortOrder: created,
    createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
  );

  void seed(List<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  /// The page on a route stamped as the real push stamps it, over [beneath]
  /// — stub views stamped as theirs, bottom to top — so a pick in the title
  /// menu has somewhere to return to. [settings] that never resolve keep
  /// the bloc loading. A [sliceClock] that moves ends a read's slices; the
  /// default reads every streak in the first one. [checks] is the store the
  /// page writes through — a [_PublishingStore] under the fake clock, the
  /// real one only from `runAsync`; null lists the facade as seeded and
  /// answers every write false.
  Future<void> open(
    WidgetTester tester, {
    List<NavDestinationKind> beneath = const [],
    Locale locale = const Locale('en'),
    double? textScale,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    FutureOr<SettingsService>? settings,
    Duration Function()? sliceClock,
    FutureOr<CalendarCheckService>? checks,
    VoidCallback? onLabelsBuilt,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    final stack = [...beneath, NavDestinationKind.calendarChecks];
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: bloc),
          BlocProvider<ImportExportBloc>.value(value: importExport),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light()
              : AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver],
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: textScale == null
                    ? media.textScaler
                    : TextScaler.linear(textScale),
              ),
              child: child!,
            );
          },
          onGenerateInitialRoutes: (_) => [
            for (final kind in stack)
              MaterialPageRoute<void>(
                settings: RouteSettings(
                  name: kind.name,
                  arguments: NavDestination(kind),
                ),
                builder: (_) => kind == NavDestinationKind.calendarChecks
                    ? CalendarChecksPage.forTesting(
                        service: CalendarCheckReportService(),
                        settings: settings,
                        checks: checks,
                        clock: () => now,
                        nextFrame: frames.next,
                        // Unbounded: every streak is read in the first
                        // slice, so a case never waits on one.
                        sliceClock: sliceClock ?? () => Duration.zero,
                        onLabelsBuilt: onLabelsBuilt,
                      )
                    : Scaffold(body: Text('stub ${kind.name}')),
              ),
          ],
          // Never asked: the initial routes are the whole stack.
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  group('bar', () {
    testWidgets('the title menu names Checks, then + and the ⋮ by id, on a '
        '48 dp bar', (tester) async {
      await open(tester);
      final title = tester.widget<CalendarViewMenu>(
        find.byType(CalendarViewMenu),
      );
      expect(title.page, CalendarViewPage.checks);
      expect(title.pages, CalendarViewPage.values);
      expect(
        find.descendant(
          of: find.byType(CalendarViewMenu),
          matching: find.text(en.calendarChecks),
        ),
        findsOneWidget,
      );
      expect(byId(SemanticsIds.checksAdd), findsOneWidget);
      expect(byId(SemanticsIds.checksMore), findsOneWidget);
      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(bar.excludeHeaderSemantics, isTrue);
      expect(
        tester.getSize(find.byType(AppBar)).height,
        AppBarMetrics.toolbarHeight,
      );
      expect(
        tester.getTopLeft(byId(SemanticsIds.checksAdd)).dx,
        lessThan(tester.getTopLeft(byId(SemanticsIds.checksMore)).dx),
        reason: '+ before the ⋮',
      );
    });

    testWidgets('while loading + is drawn disabled in place, announced '
        'disabled with its tooltip', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, settings: Completer<SettingsService>().future);
      expect(checksOf(tester).state, isA<ChecksLoading>());
      final button = tester.widget<IconButton>(
        find.descendant(
          of: byId(SemanticsIds.checksAdd),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(button.tooltip, en.calendarCheckAdd);
      final data = dataOf(tester, SemanticsIds.checksAdd);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.tooltip, en.calendarCheckAdd);
      expect(
        tester.getSize(byId(SemanticsIds.checksAdd)).width,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );
      handle.dispose();
    });

    testWidgets('the ⋮ opens the shared rows; Export hands the calendar\'s '
        'events over', (tester) async {
      await open(tester);
      await tester.tap(byId(SemanticsIds.checksMore));
      await tester.pumpAndSettle();
      var previousTop = double.negativeInfinity;
      for (final id in [
        SemanticsIds.calendarAlertsOpen,
        SemanticsIds.calendarMenuCategories,
        SemanticsIds.calendarExport,
        SemanticsIds.calendarGuideOpen,
        SemanticsIds.calendarSettingsOpen,
      ]) {
        expect(byId(id), findsOneWidget, reason: id);
        final top = tester.getTopLeft(byId(id)).dy;
        expect(top, greaterThan(previousTop), reason: id);
        previousTop = top;
      }

      await tester.tap(byId(SemanticsIds.calendarExport));
      await tester.pumpAndSettle();
      expect(importExport.calendars.single.events, [gym]);
    });

    testWidgets('with no events the ⋮\'s Export is disabled', (tester) async {
      final handle = tester.ensureSemantics();
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: const [],
          focusedDay: DateTime.utc(2026, 12, 7),
          selectedDay: DateTime.utc(2026, 12, 7),
        ),
      );
      await open(tester);
      await tester.tap(byId(SemanticsIds.checksMore));
      await tester.pumpAndSettle();
      expect(
        dataOf(tester, SemanticsIds.calendarExport).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      handle.dispose();
    });
  });

  group('the Calendar settings round trip', () {
    // The real settings page opens above, bound to this suite's database so
    // it never reaches `path_provider`.
    setUp(() async {
      SettingsService.reset();
      CalendarEventService.reset();
      PublicHolidayService.reset();
      SettingsService.forTesting(db);
      await CalendarEventService.forTesting(db);
      await PublicHolidayService.forTesting(db);
    });

    tearDown(() {
      CalendarEventService.reset();
      PublicHolidayService.reset();
      SettingsService.reset();
      // The settings page's read of the all-day default publishes its minute
      // app-wide.
      EventAlerts.configureDefaultDayMinute(null);
    });

    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(byId(SemanticsIds.checksMore));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.calendarSettingsOpen));
      await settle(tester);
      expect(byId(SemanticsIds.settingsBarCalendar), findsOneWidget);
    }

    testWidgets('back from Calendar settings re-emits the calendar with its '
        'ledger', (tester) async {
      await open(tester, beneath: const [NavDestinationKind.calendar]);
      await openSettings(tester);
      expect(bloc.refreshes, isEmpty, reason: 'only on the way back');

      AppNavigator.navigatorKey.currentState!.pop();
      await settle(tester);
      expect(find.byType(CalendarChecksPage), findsOneWidget);
      expect(bloc.refreshes, [const RefreshCalendarView(refreshLedger: true)]);
    });

    testWidgets('a page gone while Calendar settings was open sends nothing', (
      tester,
    ) async {
      await open(tester, beneath: const [NavDestinationKind.calendar]);
      final checksRoute = ModalRoute.of(
        tester.element(find.byType(CalendarChecksPage)),
      )!;
      await openSettings(tester);
      final navigator = AppNavigator.navigatorKey.currentState!;
      navigator.removeRoute(checksRoute);
      await settle(tester);
      expect(
        find.byType(CalendarChecksPage, skipOffstage: false),
        findsNothing,
      );

      navigator.pop();
      await settle(tester);
      expect(find.text('stub calendar'), findsOneWidget);
      expect(bloc.refreshes, isEmpty);
    });
  });

  group('the title menu', () {
    testWidgets('lists the four views, Checks checked, and returns to each '
        'view beneath without stacking', (tester) async {
      await open(
        tester,
        beneath: const [
          NavDestinationKind.calendar,
          NavDestinationKind.calendarOverview,
          NavDestinationKind.calendarReport,
        ],
      );
      Future<void> pick(String row) async {
        await tester.tap(byId(SemanticsIds.calendarViewMenu));
        await tester.pumpAndSettle();
        await tester.tap(byId(row));
        await tester.pumpAndSettle();
      }

      await tester.tap(byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      for (final id in [
        SemanticsIds.calendarViewCalendar,
        SemanticsIds.calendarOverviewOpen,
        SemanticsIds.calendarReportOpen,
        SemanticsIds.calendarChecksOpen,
      ]) {
        expect(byId(id), findsOneWidget, reason: id);
      }
      expect(
        find.descendant(
          of: byId(SemanticsIds.calendarChecksOpen),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      // Checks' own row only closes the menu.
      await tester.tap(byId(SemanticsIds.calendarChecksOpen));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarChecksPage), findsOneWidget);

      await pick(SemanticsIds.calendarReportOpen);
      expect(find.byType(CalendarChecksPage), findsNothing);
      expect(find.text('stub calendarReport'), findsOneWidget);
      final routes = AppNavigator.routeObserver.pageRoutes
          .where((route) => route.isActive)
          .toList();
      expect(routes, hasLength(3), reason: 'Checks left, nothing pushed');
    });

    testWidgets('Calendar returns to the calendar beneath', (tester) async {
      await open(tester, beneath: const [NavDestinationKind.calendar]);
      await tester.tap(byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.calendarViewCalendar));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarChecksPage), findsNothing);
      expect(find.text('stub calendar'), findsOneWidget);
    });

    testWidgets('Overview returns to the overview beneath', (tester) async {
      await open(
        tester,
        beneath: const [
          NavDestinationKind.calendar,
          NavDestinationKind.calendarOverview,
        ],
      );
      await tester.tap(byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.calendarOverviewOpen));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarChecksPage), findsNothing);
      expect(find.text('stub calendarOverview'), findsOneWidget);
    });

    testWidgets('linked, the menu captions the Report and opens Linked views '
        '(linked views §10.4)', (tester) async {
      CalendarLinks.resetConfiguration();
      addTearDown(CalendarLinks.resetConfiguration);
      await tester.runAsync(
        () => db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          CalendarViewLinks.of([
            CalendarViewLink(
              CalendarViewPage.report,
              CalendarViewPage.checks,
              period: true,
            ),
          ]).encode(),
        ),
      );
      await open(tester);
      await tester.tap(byId(SemanticsIds.calendarViewMenu));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: byId(SemanticsIds.calendarReportOpen),
          matching: find.text('Linked · Period'),
        ),
        findsOneWidget,
      );
      await tester.tap(byId(SemanticsIds.calendarViewLinkedViews));
      await settle(tester);
      expect(find.byType(CalendarLinkedViewsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('empty', () {
    testWidgets('one line of what a check is over a live Add check row, '
        'by their ids', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksEmpty),
          matching: find.text(en.calendarCheckEmpty),
        ),
        findsOneWidget,
      );
      final row = tester.widget<FormActionRow>(find.byType(FormActionRow));
      expect(row.onTap, isNotNull);
      expect(row.glyph, Icons.add_rounded);
      expect(row.label, en.calendarCheckAdd);
      final data = dataOf(tester, SemanticsIds.checksEmptyAdd);
      expect(data.label, en.calendarCheckAdd);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(
        tester
            .widgetList<Opacity>(
              find.descendant(
                of: find.byType(FormActionRow),
                matching: find.byType(Opacity),
              ),
            )
            .map((opacity) => opacity.opacity),
        isNot(contains(FormMetrics.disabledOpacity)),
      );
      expect(
        tester.getTopLeft(byId(SemanticsIds.checksEmptyAdd)).dy,
        greaterThan(tester.getBottomLeft(byId(SemanticsIds.checksEmpty)).dy),
      );
      handle.dispose();
    });

    testWidgets('de at 2.0 on 360: no line of the text ends at the figure '
        'of "5 Mal" (RD5)', (tester) async {
      await open(tester, locale: const Locale('de'), textScale: 2.0);
      final text = de.calendarCheckEmpty;
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: byId(SemanticsIds.checksEmpty),
          matching: find.byType(RichText),
        ),
      );
      expect(paragraph.text.toPlainText(), text);
      // A line ends where the next offset's caret sits on a lower line.
      double top(int offset) => paragraph
          .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
          .dy;
      final lines = <String>[];
      var start = 0;
      for (var i = 1; i <= text.length; i++) {
        if (i == text.length || top(i) > top(i - 1)) {
          lines.add(text.substring(start, i).trimRight());
          start = i;
        }
      }
      expect(lines.length, greaterThan(1), reason: 'the text wraps at 2.0');
      for (final line in lines) {
        expect(line, isNot(endsWith('5')), reason: '$lines');
        expect(line, isNot(endsWith('5-')), reason: '$lines');
      }
      expect(text, contains('5 Mal'), reason: 'a no-break space');
    });

    testWidgets('a stale calendar is asked to load as the page opens; a '
        'current one is not', (tester) async {
      await open(tester);
      expect(bloc.fullLoads, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      CalendarEventService.externalRevision++;
      await open(tester);
      expect(bloc.fullLoads, 1);
    });
  });

  group('look', () {
    testWidgets('the body pads its bottom by bodyBottom and the larger inset', (
      tester,
    ) async {
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetViewPadding);
      await open(tester);
      double bottom() =>
          (tester
                      .widget<SliverPadding>(
                        find.descendant(
                          of: byId(SemanticsIds.checksBody),
                          matching: find.byType(SliverPadding),
                        ),
                      )
                      .padding
                  as EdgeInsets)
              .bottom;
      expect(bottom(), FormMetrics.bodyBottom + 34);

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(bottom(), FormMetrics.bodyBottom + 320, reason: 'the keyboard');

      tester.view.resetViewInsets();
      tester.view.resetViewPadding();
      await tester.pump();
      expect(bottom(), FormMetrics.bodyBottom);
    });

    const phone = Size(360, 780);
    for (final (locale, l10n) in [
      (const Locale('de'), de),
      (const Locale('ro'), ro),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('${locale.languageCode} at 2.0 on 360 × 780, '
            '${brightness.name}: the bar holds its three controls, the body '
            'its line over a whole row', (tester) async {
          await open(
            tester,
            locale: locale,
            textScale: 2.0,
            surface: phone,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
          expect(find.text(l10n.calendarChecks), findsOneWidget);

          final toolbar = tester.getRect(find.byType(NavigationToolbar));
          for (final (what, finder) in [
            ('the title menu', find.byType(CalendarViewMenu)),
            ('+', byId(SemanticsIds.checksAdd)),
            ('⋮', byId(SemanticsIds.checksMore)),
          ]) {
            final rect = tester.getRect(finder);
            expect(rect.left, greaterThanOrEqualTo(toolbar.left), reason: what);
            expect(rect.top, greaterThanOrEqualTo(toolbar.top), reason: what);
            expect(rect.right, lessThanOrEqualTo(toolbar.right), reason: what);
            expect(
              rect.bottom,
              lessThanOrEqualTo(toolbar.bottom),
              reason: what,
            );
          }
          for (final id in [SemanticsIds.checksAdd, SemanticsIds.checksMore]) {
            final size = tester.getSize(byId(id));
            expect(
              size.width,
              greaterThanOrEqualTo(kMinInteractiveDimension),
              reason: id,
            );
            expect(
              size.height,
              greaterThanOrEqualTo(kMinInteractiveDimension),
              reason: id,
            );
          }

          final caption = tester.getRect(byId(SemanticsIds.checksEmpty));
          final add = tester.getRect(byId(SemanticsIds.checksEmptyAdd));
          expect(add.top, greaterThanOrEqualTo(caption.bottom));
          expect(
            add.height,
            greaterThanOrEqualTo(RowMetrics.singleLineMinHeight),
          );
          expect(add.left, greaterThanOrEqualTo(0));
          expect(add.right, lessThanOrEqualTo(phone.width));
        });
      }
    }

    testWidgets('412 × 915 at 1.0 lays out clean', (tester) async {
      await open(tester, surface: const Size(412, 915));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dark: the page and its bar wear the page ground', (
      tester,
    ) async {
      await open(tester, brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      final ground = AppTheme.dark().colorScheme.pageGround;
      expect(
        tester
            .widget<Scaffold>(
              find.ancestor(
                of: find.byType(CalendarViewMenu),
                matching: find.byType(Scaffold),
              ),
            )
            .backgroundColor,
        ground,
      );
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        ground,
      );
    });
  });

  /// One check of every group, a paused one and a blocked but enabled one,
  /// in creation order.
  List<CalendarCheck> everyGroup() => [
    check('daily', period: TargetPeriod.day, rule: const CheckRule()),
    check('weekly'),
    check('paused', enabled: false),
    check('blocked', rule: const CheckRule(categoryIds: {'gone'}, target: 2)),
    check(
      'monthly',
      period: TargetPeriod.month,
      rule: const CheckRule(target: 10),
    ),
    check(
      'yearly',
      period: TargetPeriod.year,
      rule: const CheckRule(target: 100),
    ),
  ];

  // Late: the date formats are read once a case has loaded the locales.
  late final reportLabels = ReportLabels(en);
  late final thisWeek = reportLabels.weekSpan(
    DateTime.utc(2026, 12, 7),
    DateTime.utc(2026, 12, 13),
  );
  late final lastWeek = reportLabels.weekSpan(
    DateTime.utc(2026, 11, 30),
    DateTime.utc(2026, 12, 6),
  );
  const blank = ' ';

  Finder sectionLabel(String text) =>
      find.text(FormSectionLabel.capitals(text));

  group('the list', () {
    testWidgets('every group in order, Paused last; a blocked but enabled '
        'check in its period\'s group; one row per check by id, no Card', (
      tester,
    ) async {
      seed(everyGroup());
      await open(tester, surface: const Size(360, 1600));
      expect(tester.takeException(), isNull);
      expect(checksOf(tester).state, isA<ChecksReady>());
      var previous = double.negativeInfinity;
      for (final text in [
        en.calendarCheckEveryDay,
        en.calendarCheckEveryWeek,
        en.calendarCheckEveryMonth,
        en.calendarCheckEveryYear,
        en.calendarCheckPausedSection,
      ]) {
        final top = tester.getTopLeft(sectionLabel(text)).dy;
        expect(top, greaterThan(previous), reason: text);
        previous = top;
      }
      previous = double.negativeInfinity;
      for (final id in [
        'daily',
        'weekly',
        'blocked',
        'monthly',
        'yearly',
        'paused',
      ]) {
        final top = tester.getTopLeft(byId(SemanticsIds.checksRow(id))).dy;
        expect(top, greaterThan(previous), reason: id);
        previous = top;
      }
      final blocked = tester.getTopLeft(
        byId(SemanticsIds.checksRow('blocked')),
      );
      expect(
        blocked.dy,
        lessThan(
          tester.getTopLeft(sectionLabel(en.calendarCheckEveryMonth)).dy,
        ),
      );
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('blocked')),
          matching: find.byIcon(Icons.link_off_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('paused')),
          matching: find.byIcon(Icons.pause_circle_outline_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byType(CalendarCheckListRow), findsNWidgets(6));
      expect(find.byType(Card), findsNothing);
      // Every row opens something — its check's page, or the editor for
      // the one that needs it — and wears the chevron.
      expect(find.byType(FormChevron), findsNWidgets(6));
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('blocked')),
          matching: find.byType(FormChevron),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a row keeps the caption lines its own check can take: two '
        'rows of one group take one and two (BC)', (tester) async {
      seed([
        check('short'),
        check(
          'long',
          rule: const CheckRule(measure: CheckMeasure.hours, target: 12.75),
        ),
      ]);
      await open(tester);
      CalendarCheckListRow rowOf(String id) => tester.widget(
        find.byWidgetPredicate(
          (w) => w is CalendarCheckListRow && w.summary.check.id == id,
        ),
      );
      expect(rowOf('short').captionLines, 1);
      expect(rowOf('long').captionLines, 2);
      expect(
        tester.getSize(byId(SemanticsIds.checksRow('short'))).height,
        lessThan(tester.getSize(byId(SemanticsIds.checksRow('long'))).height),
      );
    });

    // Pages §2.4's heights for a one-digit "times" check with a one-line
    // name, 360 wide: form 1 running, a strip (form 2), form 1 paused on
    // the running week, and form 1 on a past week. Where the build and the
    // table disagree the cell pins the build and names the table's figure
    // (the lead amends the table): a row is sized over its own check's
    // templates (BC), a paused one over the running week's.
    for (final (locale, scale, running, strip, paused, past) in const [
      ('en', 1.0, 66.0, 78.0, 66.0, 66.0),
      // The table: paused 77.4.
      ('en', 1.3, 100.8, 112.8, 100.8, 77.4),
      // The table: 144, 192, 104 and 104.
      ('en', 2.0, 176.0, 152.0, 140.0, 140.0),
      // The table: strip 192–228, past 140.
      ('de', 2.0, 176.0, 188.0, 140.0, 104.0),
    ]) {
      testWidgets('row heights, $locale at $scale', (tester) async {
        CalendarCheck named(
          String id, {
          TargetPeriod period = TargetPeriod.week,
          bool enabled = true,
        }) => CalendarCheck(
          id: id,
          name: 'Run',
          period: period,
          rules: const [CheckRule(target: 3)],
          enabled: enabled,
          sortOrder: created,
          createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
        );
        seed([
          named('weekly'),
          named('daily', period: TargetPeriod.day),
          named('paused', enabled: false),
        ]);
        await open(
          tester,
          locale: Locale(locale),
          textScale: scale,
          surface: const Size(360, 1600),
        );
        double height(String id) =>
            tester.getSize(byId(SemanticsIds.checksRow(id))).height;
        final measured = {
          'running': height('weekly'),
          'strip': height('daily'),
          'paused': height('paused'),
        };
        await tester.tap(byId(SemanticsIds.checksNavPrevious));
        await settle(tester);
        measured['past'] = height('weekly');
        for (final (what, table) in [
          ('running', running),
          ('strip', strip),
          ('paused', paused),
          ('past', past),
        ]) {
          expect(measured[what], closeTo(table, 1), reason: what);
        }
      });
    }

    testWidgets('the group labels are level-2 headings, spoken as written', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      seed(everyGroup());
      await open(tester, surface: const Size(360, 1600));
      for (final text in [
        en.calendarCheckEveryDay,
        en.calendarCheckEveryWeek,
        en.calendarCheckEveryMonth,
        en.calendarCheckEveryYear,
        en.calendarCheckPausedSection,
      ]) {
        final data = tester
            .getSemantics(find.bySemanticsLabel(text))
            .getSemanticsData();
        expect(data.flagsCollection.isHeader, isTrue, reason: text);
        expect(data.headingLevel, 2, reason: text);
      }
      handle.dispose();
    });

    testWidgets('Loading: the bar and the band titled, ◄ ► and Today '
        'disabled, the title still a control that opens nothing, Today\'s '
        'tooltip the word, a blank count line, an empty body, no spinner', (
      tester,
    ) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(const CalendarPageInitial());
      seed([check('weekly')]);
      await open(tester);
      expect(checksOf(tester).state, isA<ChecksLoading>());
      final nav = navOf(tester);
      expect(nav.title, thisWeek);
      expect(nav.subtitle, blank);
      // The band's final shape from the first frame (C3).
      expect(nav.onTitleTap, isNotNull);
      expect(nav.onPrevious, isNull);
      expect(nav.onNext, isNull);
      expect(nav.onToday, isNull);
      expect(nav.todayTooltip, en.today);
      expect(find.byType(CalendarCheckListRow), findsNothing);
      expect(byId(SemanticsIds.checksEmpty), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(byId(SemanticsIds.checksAdd), findsOneWidget);

      await tester.tap(byId(SemanticsIds.checksNavTitle));
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.checksScaleWeek), findsNothing);
      expect(checksOf(tester).state, isA<ChecksLoading>());
    });

    testWidgets('before the settings land the band is untitled and still', (
      tester,
    ) async {
      seed([check('weekly')]);
      await open(tester, settings: Completer<SettingsService>().future);
      expect(checksOf(tester).state, const ChecksLoading());
      final nav = navOf(tester);
      expect(nav.title, '');
      expect(nav.subtitle, blank);
      expect(nav.onPrevious, isNull);
      expect(nav.todayTooltip, en.today);
    });

    testWidgets('Folding: the band titles the new week at once with live '
        'controls and a blank count line; the body is the last list, '
        'dimmed', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      expect(navOf(tester).subtitle, isNot(blank));
      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      var nav = navOf(tester);
      expect(nav.title, lastWeek);
      expect(nav.subtitle, blank);
      expect(nav.onPrevious, isNotNull);
      expect(nav.onNext, isNotNull);
      expect(nav.onToday, isNotNull);
      expect(byId(SemanticsIds.checksRow('weekly')), findsOneWidget);
      expect(
        tester.widget<ReportRefoldDim>(find.byType(ReportRefoldDim)).folding,
        isTrue,
      );

      frames.release();
      await settle(tester);
      expect(checksOf(tester).state, isA<ChecksReady>());
      nav = navOf(tester);
      expect(nav.title, lastWeek);
      expect(nav.subtitle, isNot(blank));
      expect(
        tester.widget<ReportRefoldDim>(find.byType(ReportRefoldDim)).folding,
        isFalse,
      );
    });

    testWidgets('empty: a blank count line, ◄ ► and Today disabled, the '
        'scale still offered', (tester) async {
      await open(tester);
      final state = checksOf(tester).state;
      expect(state, isA<ChecksReady>());
      expect((state as ChecksReady).empty, isTrue);
      final nav = navOf(tester);
      expect(nav.title, thisWeek);
      expect(nav.subtitle, blank);
      expect(nav.onPrevious, isNull);
      expect(nav.onNext, isNull);
      expect(nav.onToday, isNull);
      expect(nav.onTitleTap, isNotNull);
      expect(byId(SemanticsIds.checksEmpty), findsOneWidget);
    });

    testWidgets('full: + stays disabled and says why', (tester) async {
      seed([for (var i = 0; i < CheckMetrics.maxChecks; i++) check('c$i')]);
      await open(tester);
      final button = tester.widget<IconButton>(
        find.descendant(
          of: byId(SemanticsIds.checksAdd),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(button.tooltip, en.calendarCheckAddFull(CheckMetrics.maxChecks));
    });
  });

  group('the way in (S4b)', () {
    testWidgets('a row opens its check\'s page over the list, under the '
        'list\'s own bloc; Back returns to the list', (tester) async {
      seed(everyGroup());
      await open(tester);
      final list = checksOf(tester);
      await tester.tap(byId(SemanticsIds.checksRow('weekly')));
      await settle(tester);
      await tester.pumpAndSettle();
      final page = find.byType(CalendarCheckDetailPage);
      expect(page, findsOneWidget);
      expect(tester.element(page).read<CalendarChecksBloc>(), same(list));
      expect(byId(SemanticsIds.checkDetailBody), findsOneWidget);

      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(byId(SemanticsIds.checksRow('weekly')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    group('a linked period (linked views §4.3)', () {
      /// Links the Calendar and Checks in the stored row the page reads, and
      /// returns the Calendar's side, arrived; the facade is reset after.
      Future<LinkedDateFollower> linkCalendar(WidgetTester tester) async {
        CalendarLinks.resetConfiguration();
        addTearDown(CalendarLinks.resetConfiguration);
        await tester.runAsync(
          () => db.userSettingsDao.setValue(
            SettingsKeys.calendarViewLinks,
            CalendarViewLinks.of([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.checks,
                period: true,
              ),
            ]).encode(),
          ),
        );
        return LinkedDateFollower(CalendarViewPage.calendar, clock: () => now);
      }

      CheckTimeframe shownBy(CalendarChecksBloc checks) =>
          (checks.state as ChecksReady).timeframe;

      final thisWeek = CheckTimeframe.holding(
        CheckScale.week,
        DateTime.utc(2026, 12, 7),
        weekStart: DateTime.monday,
      );
      // September 2026's day 7, a Monday: where a move to September puts the
      // group's date (D21).
      final septemberWeek = CheckTimeframe.holding(
        CheckScale.week,
        DateTime.utc(2026, 9, 7),
        weekStart: DateTime.monday,
      );

      void moveToSeptember(LinkedDateFollower grid) => grid
        ..arrive()
        ..shows(
          DateTime.utc(2026, 12, 1),
          DateTime.utc(2026, 12, 31),
          arrival: true,
        )
        ..shows(DateTime.utc(2026, 9, 1), DateTime.utc(2026, 9, 30));

      testWidgets('revealed after a move elsewhere: the page\'s own return '
          'adopts the date', (tester) async {
        final grid = await linkCalendar(tester);
        seed([check('weekly')]);
        await open(tester);
        final checks = checksOf(tester);
        expect(shownBy(checks), thisWeek);

        unawaited(
          AppNavigator.navigatorKey.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('over')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        moveToSeptember(grid);
        AppNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await tester.pumpAndSettle();

        expect(shownBy(checks), septemberWeek);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a check\'s page covering the list asks again without '
          'adopting; the list adopts once it is in front', (tester) async {
        final grid = await linkCalendar(tester);
        seed([check('weekly')]);
        await open(tester);
        final checks = checksOf(tester);
        await tester.tap(byId(SemanticsIds.checksRow('weekly')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byType(CalendarCheckDetailPage), findsOneWidget);

        moveToSeptember(grid);
        // A route over the check's page pops: that page asks again.
        unawaited(
          AppNavigator.navigatorKey.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('over')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        AppNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
        expect(shownBy(checks), thisWeek);

        AppNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(shownBy(checks), septemberWeek);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('a row that needs its editor is a button that opens the '
        'editor on that check, speaking the editor hint, and pushes no '
        'page', (tester) async {
      final handle = tester.ensureSemantics();
      seed([
        for (final check in everyGroup())
          check.id == 'blocked' ? check.copyWith(name: 'Swim') : check,
      ]);
      await open(tester);
      final row = byId(SemanticsIds.checksRow('blocked'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      final data = dataOf(tester, SemanticsIds.checksRow('blocked'));
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hint, en.calendarCheckOpensEditorHint);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      final sheet = tester.widget<CalendarCheckEditorSheet>(
        find.byType(CalendarCheckEditorSheet),
      );
      expect(sheet.initial, CalendarChecks.byId('blocked'));
      expect(CheckEditorRobot(tester).name, 'Swim');
      expect(
        find.descendant(
          of: find.byType(CalendarCheckEditorSheet),
          matching: find.text(en.calendarCheckEdit),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('a row whose check this build cannot read is a button that '
        'opens the check\'s page, never the editor (AC)', (tester) async {
      final handle = tester.ensureSemantics();
      seed([
        CalendarCheck(
          id: 'newer',
          rules: const [],
          isReadable: false,
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      ]);
      await open(tester);
      final row = byId(SemanticsIds.checksRow('newer'));
      final data = dataOf(tester, SemanticsIds.checksRow('newer'));
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hint, isNot(en.calendarCheckOpensEditorHint));
      await tester.tap(row);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarCheckEditorSheet), findsNothing);
      expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
      handle.dispose();
    });
  });

  /// The events every bloc built from here on is handed; set before [open].
  _ChecksEvents watchEvents() {
    final before = Bloc.observer;
    final log = _ChecksEvents();
    Bloc.observer = log;
    addTearDown(() => Bloc.observer = before);
    return log;
  }

  const running = CalendarCategory(
    id: 'run',
    name: 'Running',
    colorValue: 0xFF1E88E5,
    iconKey: 'event',
    sortOrder: 0,
    isBuiltIn: false,
  );

  /// The catalogue holds [running] for one case, and what it held after.
  void catalogueWithRunning() {
    final before = CalendarCategories.all;
    addTearDown(() => CalendarCategories.updateCache(before));
    CalendarCategories.updateCache(const [running]);
  }

  group('the editor (S3b-2, AM)', () {
    /// The page's view of a check that cannot be judged until edited: every
    /// category of its rule is gone.
    final blocked = check(
      'blocked',
      rule: const CheckRule(categoryIds: {'gone'}, target: 2),
    ).copyWith(name: 'Swim');

    Finder sheet() => find.byType(CalendarCheckEditorSheet);

    /// + opens the editor; one rule, the name, Save.
    Future<void> saveNew(WidgetTester tester, String name) async {
      await tester.tap(byId(SemanticsIds.checksAdd));
      await tester.pumpAndSettle();
      final robot = CheckEditorRobot(tester);
      await robot.tapAddRule();
      await CheckRuleRobot(tester).done();
      await robot.typeName(name);
      await robot.save();
      await settle(tester);
    }

    Future<void> hideMessage(WidgetTester tester) async {
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
    }

    /// What the list shown holds of [id]: why it is not judged, or null.
    CheckBlock? blockOf(WidgetTester tester, String id) =>
        (checksOf(tester).state as ChecksReady).summaries
            .firstWhere((summary) => summary.check.id == id)
            .block;

    testWidgets('+ is live once the list is shown and opens the editor on a '
        'new check', (tester) async {
      await open(tester);
      final button = tester.widget<IconButton>(
        find.descendant(
          of: byId(SemanticsIds.checksAdd),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNotNull);
      expect(button.tooltip, en.calendarCheckAdd);

      await tester.tap(byId(SemanticsIds.checksAdd));
      await tester.pumpAndSettle();
      expect(tester.widget<CalendarCheckEditorSheet>(sheet()).initial, isNull);
      expect(
        find.descendant(of: sheet(), matching: find.text(en.calendarCheckNew)),
        findsOneWidget,
      );
    });

    testWidgets('the empty page\'s action opens it', (tester) async {
      await open(tester);
      await tester.tap(byId(SemanticsIds.checksEmptyAdd));
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
      expect(tester.widget<CalendarCheckEditorSheet>(sheet()).initial, isNull);
    });

    testWidgets('two presses of + in one frame open one sheet', (tester) async {
      await open(tester);
      final add = tester.widget<IconButton>(
        find.descendant(
          of: byId(SemanticsIds.checksAdd),
          matching: find.byType(IconButton),
        ),
      );
      // Pressed twice before a frame: a second tap through the gestures
      // would already meet the first sheet's route.
      add.onPressed!();
      add.onPressed!();
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
    });

    testWidgets('Save lists the new check and says nothing', (tester) async {
      await open(tester, checks: _PublishingStore());
      await saveNew(tester, 'Cardio');
      expect(sheet(), findsNothing);
      expect(CalendarChecks.all.single.name, 'Cardio');
      expect(byId(SemanticsIds.checksRow('made-0')), findsOneWidget);
      expect(byId(SemanticsIds.checksEmpty), findsNothing);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('Delete in the editor, confirmed, takes the row off the '
        'list', (tester) async {
      seed([check('weekly'), blocked]);
      await open(tester, checks: _PublishingStore());
      await tester.tap(byId(SemanticsIds.checksRow('blocked')));
      await tester.pumpAndSettle();
      await CheckEditorRobot(tester).delete();
      await settle(tester);
      expect(byId(SemanticsIds.checksRow('blocked')), findsNothing);
      expect(byId(SemanticsIds.checksRow('weekly')), findsOneWidget);
      expect(find.text(en.calendarCheckDeleteFailed), findsNothing);
    });

    testWidgets('a refused save says so once with the list as it was, and a '
        'later relist says nothing again', (tester) async {
      await open(tester);
      await saveNew(tester, 'Cardio');
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(byId(SemanticsIds.checksEmpty), findsOneWidget);
      expect(CalendarChecks.all, isEmpty);

      await hideMessage(tester);
      seed([check('weekly')]);
      await settle(tester);
      expect(byId(SemanticsIds.checksRow('weekly')), findsOneWidget);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('a refused delete says so with the delete\'s words', (
      tester,
    ) async {
      seed([blocked]);
      await open(tester);
      await tester.tap(byId(SemanticsIds.checksRow('blocked')));
      await tester.pumpAndSettle();
      await CheckEditorRobot(tester).delete();
      await settle(tester);
      expect(find.text(en.calendarCheckDeleteFailed), findsOneWidget);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(byId(SemanticsIds.checksRow('blocked')), findsOneWidget);
      await hideMessage(tester);
    });

    testWidgets('a check whose categories are all gone: its row opens the '
        'editor on it, a category picked and Save ask the save of that id, '
        'and the row counts again', (tester) async {
      catalogueWithRunning();
      final log = watchEvents();
      seed([blocked]);
      await open(tester, checks: _PublishingStore());
      expect(blockOf(tester, 'blocked'), CheckBlock.needsCategory);
      await tester.tap(byId(SemanticsIds.checksRow('blocked')));
      await tester.pumpAndSettle();
      expect(tester.widget<CalendarCheckEditorSheet>(sheet()).initial, blocked);

      final robot = CheckEditorRobot(tester);
      await robot.tapRule(0);
      final rule = CheckRuleRobot(tester);
      await rule.pickCategories([running.name]);
      await rule.done();
      await robot.save();
      await settle(tester);
      expect(sheet(), findsNothing);
      final saved = log.events.whereType<ChecksSaveRequested>().single;
      expect(saved.check.id, 'blocked');
      expect(saved.check.rules.single.categoryIds, contains(running.id));
      expect(blockOf(tester, 'blocked'), isNull);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('blocked')),
          matching: find.byIcon(Icons.link_off_rounded),
        ),
        findsNothing,
      );
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('a check deleted elsewhere while its editor stands open: Save '
        'is refused and said once, and nothing comes back (EH, CJ)', (
      tester,
    ) async {
      catalogueWithRunning();
      final weekly = check('weekly');
      seed([weekly, blocked]);
      await open(tester, checks: _PublishingStore());
      await tester.tap(byId(SemanticsIds.checksRow('blocked')));
      await tester.pumpAndSettle();
      seed([weekly]);
      await settle(tester);
      expect(sheet(), findsOneWidget, reason: 'the form stays');

      final robot = CheckEditorRobot(tester);
      await robot.tapRule(0);
      final rule = CheckRuleRobot(tester);
      await rule.pickCategories([running.name]);
      await rule.done();
      await robot.save();
      await settle(tester);
      expect(sheet(), findsNothing);
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(CalendarChecks.byId('blocked'), isNull);
      expect(byId(SemanticsIds.checksRow('blocked')), findsNothing);
      expect(byId(SemanticsIds.checksRow('weekly')), findsOneWidget);
      await hideMessage(tester);
    });

    group('once it has closed the list is asked again', () {
      const slow = CheckNumber(
        mode: CheckNumberMode.pattern,
        key: r'(\d).*x|(\d)',
      );
      final logged = check(
        'logged',
        rule: const CheckRule(
          measure: CheckMeasure.number,
          number: slow,
          comparison: CheckComparison.atMost,
          target: 5,
        ),
      ).copyWith(name: 'Log');

      setUp(CheckNumberReader.resetForTesting);
      tearDown(CheckNumberReader.resetForTesting);

      /// Spends [slow] for the session (AW), as a preview that ran out on
      /// its texts does; nothing a store holds moves.
      void spend() {
        final reader = CheckNumberReader.of(slow);
        for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
          reader.read('${'1' * 1000}$i');
        }
        expect(reader.problem, CheckPatternProblem.ranOut);
      }

      /// The indexes of the asks in [log]: a resume, or a new day.
      List<int> asksIn(_ChecksEvents log) => [
        for (final (i, event) in log.events.indexed)
          if (event is ChecksResumed || event is ChecksDayChanged) i,
      ];

      testWidgets('a pattern spent while it stands open, closed by ✕: the '
          'list shows its check stopped', (tester) async {
        seed([logged]);
        await open(tester);
        expect(blockOf(tester, 'logged'), isNull);
        await tester.tap(byId(SemanticsIds.checksAdd));
        await tester.pumpAndSettle();

        spend();
        await CheckEditorRobot(tester).close();
        await settle(tester);
        expect(sheet(), findsNothing);
        expect(blockOf(tester, 'logged'), CheckBlock.slowPattern);
      });

      testWidgets('a pattern forgiven while it stands open, closed by ✕: '
          'its row counts again', (tester) async {
        spend();
        seed([logged]);
        await open(tester);
        expect(blockOf(tester, 'logged'), CheckBlock.slowPattern);
        await tester.tap(byId(SemanticsIds.checksRow('logged')));
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget);

        CheckNumberReader.of(slow).forgive();
        await CheckEditorRobot(tester).close();
        await settle(tester);
        expect(sheet(), findsNothing);
        expect(blockOf(tester, 'logged'), isNull);
      });

      testWidgets('after a taken save: once, behind the relist the store '
          'queued', (tester) async {
        final log = watchEvents();
        await open(tester, checks: _PublishingStore());
        expect(asksIn(log), isEmpty);
        await saveNew(tester, 'Cardio');
        final save = log.events.indexWhere((e) => e is ChecksSaveRequested);
        final relist = log.events.lastIndexWhere(
          (e) => e is ChecksStoreChanged,
        );
        expect(save, isNonNegative);
        expect(relist, greaterThan(save));
        expect(asksIn(log), [greaterThan(relist)]);
        expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      });

      testWidgets('after a refused save: once, behind the write, and the '
          'refusal still says so', (tester) async {
        final log = watchEvents();
        await open(tester);
        expect(asksIn(log), isEmpty);
        await saveNew(tester, 'Cardio');
        final save = log.events.indexWhere((e) => e is ChecksSaveRequested);
        expect(save, isNonNegative);
        expect(asksIn(log), [greaterThan(save)]);
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        await hideMessage(tester);
      });
    });
  });

  group('the permission check after a save (§2.1)', () {
    const evening = CheckNotice(on: true, minute: 1200);

    /// A flow with a counting check, opened as the page opens it, on the
    /// page's own context: [editing] or a new check.
    Future<({int asked})> run(
      WidgetTester tester, {
      String? editing,
      required Future<void> Function(CheckEditorRobot robot) act,
    }) async {
      var asked = 0;
      final flow = CheckEditorFlow(
        afterSave: (_) async {
          asked++;
          return false;
        },
      );
      unawaited(
        flow.open(
          tester.element(byId(SemanticsIds.checksBody)),
          editing: editing,
        ),
      );
      await tester.pumpAndSettle();
      await act(CheckEditorRobot(tester));
      await settle(tester);
      return (asked: asked);
    }

    Future<void> rename(CheckEditorRobot robot) async {
      await robot.typeName('Renamed');
      await robot.save();
    }

    testWidgets('asked once after a save of a check that is on with a notice '
        'on, a new one switched on in the editor included', (tester) async {
      seed([check('loud').copyWith(result: evening)]);
      await open(tester, checks: _PublishingStore());
      expect((await run(tester, editing: 'loud', act: rename)).asked, 1);

      final made = await run(
        tester,
        act: (robot) async {
          await robot.tapAddRule();
          await CheckRuleRobot(tester).done();
          await robot.tapResult();
          final notices = CheckNoticeRobot(tester);
          await notices.tapResult();
          await notices.done();
          await robot.save();
        },
      );
      expect(made.asked, 1);
      expect(CalendarChecks.all.last.result, evening);
    });

    for (final canDeliver in [true, false]) {
      testWidgets('what the save asks for on '
          '${PermissionAskProbe.deviceName(canDeliver: canDeliver)}', (
        tester,
      ) async {
        seed([check('loud').copyWith(result: evening)]);
        await open(tester, checks: _PublishingStore());
        final probe = PermissionAskProbe.bind(tester, canDeliver: canDeliver);
        unawaited(
          CheckEditorFlow().open(
            tester.element(byId(SemanticsIds.checksBody)),
            editing: 'loud',
          ),
        );
        await tester.pumpAndSettle();
        await rename(CheckEditorRobot(tester));

        await probe.expectAnswer();
        expect(CalendarChecks.byId('loud')!.name, 'Renamed');
      });
    }

    testWidgets('never asked after a save with both notices off, a paused '
        "check's save, a delete or a cancel", (tester) async {
      seed([
        check('silent'),
        check('paused', enabled: false).copyWith(result: evening),
        check('gone').copyWith(result: evening),
      ]);
      await open(tester, checks: _PublishingStore());
      expect((await run(tester, editing: 'silent', act: rename)).asked, 0);
      expect((await run(tester, editing: 'paused', act: rename)).asked, 0);
      expect(
        (await run(
          tester,
          editing: 'gone',
          act: (robot) => robot.delete(),
        )).asked,
        0,
      );
      expect(CalendarChecks.byId('gone'), isNull);
      expect(
        (await run(
          tester,
          editing: 'paused',
          act: (robot) async {
            await robot.close();
          },
        )).asked,
        0,
      );
    });

    testWidgets('an edit is judged as it landed: paused elsewhere while its '
        'editor stood open, its save asks nothing (EH)', (tester) async {
      final loud = check('loud').copyWith(result: evening);
      seed([loud]);
      await open(tester, checks: _PublishingStore());
      final asked = await run(
        tester,
        editing: 'loud',
        act: (robot) async {
          seed([loud.copyWith(enabled: false)]);
          await settle(tester);
          await rename(robot);
        },
      );
      expect(asked.asked, 0);
      expect(CalendarChecks.byId('loud')!.enabled, isFalse);
      expect(CalendarChecks.byId('loud')!.name, 'Renamed');
    });

    testWidgets('never asked after a save of a check that cannot send: a '
        'reminder alone, under "at most" rules alone (EC)', (tester) async {
      seed([
        check(
          'mute',
          rule: const CheckRule(target: 3, comparison: CheckComparison.atMost),
        ).copyWith(reminder: const CheckNotice(on: true, minute: 1200)),
      ]);
      await open(tester, checks: _PublishingStore());
      expect((await run(tester, editing: 'mute', act: rename)).asked, 0);
      expect(CalendarChecks.byId('mute')!.name, 'Renamed');
      expect(CalendarChecks.byId('mute')!.reminder.on, isTrue);
    });

    testWidgets('never asked after a save of a check that has ended, judged '
        "on the list's today as the planner judges it; asked for one whose "
        'last day is still to come (EW)', (tester) async {
      seed([
        check(
          'ended',
        ).copyWith(result: evening, endDay: DateTime.utc(2026, 11, 29)),
        check(
          'running',
        ).copyWith(result: evening, endDay: DateTime.utc(2026, 12, 31)),
      ]);
      await open(tester, checks: _PublishingStore());
      expect((await run(tester, editing: 'ended', act: rename)).asked, 0);
      expect(CalendarChecks.byId('ended')!.name, 'Renamed');
      expect((await run(tester, editing: 'running', act: rename)).asked, 1);
      expect(CalendarChecks.byId('running')!.name, 'Renamed');
    });

    testWidgets('an edit whose check is gone once its write has answered asks '
        'nothing: only the stored check is judged, never the draft '
        '(point 6)', (tester) async {
      final loud = check('loud').copyWith(result: evening);
      seed([loud]);
      await open(tester, checks: _GoneAfterWriteStore());
      expect((await run(tester, editing: 'loud', act: rename)).asked, 0);
      expect(CalendarChecks.byId('loud'), isNull);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('never asked after a refused write', (tester) async {
      seed([check('loud').copyWith(result: evening)]);
      await open(tester);
      expect((await run(tester, editing: 'loud', act: rename)).asked, 0);
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
    });
  });

  group('the band', () {
    Future<void> pickScale(WidgetTester tester, String id) async {
      await tester.tap(byId(SemanticsIds.checksNavTitle));
      await tester.pumpAndSettle();
      await tester.tap(byId(id));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    testWidgets('the title names the timeframe per scale; the scale menu\'s '
        'three rows, by id, each pick listing its scale', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      expect(navOf(tester).title, thisWeek);
      expect(navOf(tester).titleTooltip, en.calendarCheckScaleTooltip);

      await tester.tap(byId(SemanticsIds.checksNavTitle));
      await tester.pumpAndSettle();
      var previous = double.negativeInfinity;
      for (final (id, label) in [
        (SemanticsIds.checksScaleWeek, en.calendarFormatWeek),
        (SemanticsIds.checksScaleMonth, en.dayListModeMonth),
        (SemanticsIds.checksScaleYear, en.dayListModeYear),
      ]) {
        expect(
          find.descendant(of: byId(id), matching: find.text(label)),
          findsOneWidget,
          reason: id,
        );
        final top = tester.getTopLeft(byId(id)).dy;
        expect(top, greaterThan(previous), reason: id);
        previous = top;
      }
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksScaleWeek),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
        reason: 'the shown scale is checked',
      );
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      await pickScale(tester, SemanticsIds.checksScaleMonth);
      expect((checksOf(tester).state as ChecksShown).scale, CheckScale.month);
      expect(navOf(tester).title, 'December 2026');

      await pickScale(tester, SemanticsIds.checksScaleYear);
      expect((checksOf(tester).state as ChecksShown).scale, CheckScale.year);
      expect(navOf(tester).title, '2026');

      await pickScale(tester, SemanticsIds.checksScaleWeek);
      expect((checksOf(tester).state as ChecksShown).scale, CheckScale.week);
      expect(navOf(tester).title, thisWeek);
    });

    testWidgets('the count line is the tallies, a figure at 0 dropped', (
      tester,
    ) async {
      seed([
        check('kept', rule: const CheckRule(target: 3)),
        check('missed', rule: const CheckRule(target: 10)),
      ]);
      await open(tester);
      var state = checksOf(tester).state as ChecksReady;
      final labels = CheckLabels(en, categories: const []);
      expect(navOf(tester).subtitle, labels.countLineOf(state.summaries));
      // The nav shrinks its count line to fit; a template would do nothing
      // without a compact form.
      expect(navOf(tester).subtitleTemplate, isNull);

      // Last week: the daily gym made seven, which keeps one and misses the
      // other; nothing is open.
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      state = checksOf(tester).state as ChecksReady;
      expect(navOf(tester).subtitle, labels.countLineOf(state.summaries));
      expect(
        navOf(tester).subtitle,
        labels.countLine(kept: 1, missed: 1, open: 0),
      );
      expect(navOf(tester).subtitle, contains(ReportLabels.separator.trim()));
      expect(
        navOf(tester).subtitle!.split(ReportLabels.separator),
        hasLength(2),
        reason: 'the open figure at 0 is dropped',
      );
    });

    testWidgets('◄ steps back, ► and Today return, each disabled in place at '
        'its end', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      var nav = navOf(tester);
      expect(nav.onNext, isNull, reason: 'the running week is the last');
      expect(nav.onToday, isNull);
      expect(nav.onPrevious, isNotNull);
      expect(nav.todayTooltip, en.overviewPeriodHome(thisWeek));
      expect(byId(SemanticsIds.checksNavNext), findsOneWidget);
      expect(byId(SemanticsIds.checksNavToday), findsOneWidget);

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      nav = navOf(tester);
      expect(nav.title, lastWeek);
      expect(nav.onNext, isNotNull);
      expect(nav.onToday, isNotNull);

      await tester.tap(byId(SemanticsIds.checksNavNext));
      await settle(tester);
      expect(navOf(tester).title, thisWeek);

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      await tester.tap(byId(SemanticsIds.checksNavToday));
      await settle(tester);
      expect(navOf(tester).title, thisWeek);

      // The year steps back to the history's floor and no further.
      await pickScale(tester, SemanticsIds.checksScaleYear);
      var steps = 0;
      while (navOf(tester).onPrevious != null &&
          steps <= CheckMetrics.historyYears) {
        await tester.tap(byId(SemanticsIds.checksNavPrevious));
        await settle(tester);
        steps++;
      }
      expect(steps, CheckMetrics.historyYears);
      expect(navOf(tester).title, '${2026 - CheckMetrics.historyYears}');
      expect(navOf(tester).onPrevious, isNull);
      expect(byId(SemanticsIds.checksNavPrevious), findsOneWidget);
    });

    testWidgets('a resume asks again, never while a page covers this one; '
        'a popped route asks again', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      final checks = checksOf(tester);
      expect(navOf(tester).title, thisWeek);

      now = DateTime(2026, 12, 14, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(
        navOf(tester).title,
        reportLabels.weekSpan(
          DateTime.utc(2026, 12, 14),
          DateTime.utc(2026, 12, 20),
        ),
      );

      unawaited(
        AppNavigator.navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('above')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      now = DateTime(2026, 12, 21, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(
        (checks.state as ChecksShown).timeframe.start,
        DateTime.utc(2026, 12, 14),
        reason: 'covered: the resume asked nothing',
      );

      AppNavigator.navigatorKey.currentState!.pop();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        navOf(tester).title,
        reportLabels.weekSpan(
          DateTime.utc(2026, 12, 21),
          DateTime.utc(2026, 12, 27),
        ),
      );
    });
  });

  group('custom timeframes (FB, the timeframes spec §4)', () {
    CalendarCheck shaped(
      String id, {
      TargetPeriod period = TargetPeriod.week,
      int every = 1,
      bool once = false,
      DateTime? startDay,
      DateTime? endDay,
      bool enabled = true,
      CheckRule rule = const CheckRule(target: 3),
    }) => CalendarCheck(
      id: id,
      period: period,
      every: every,
      once: once,
      rules: [rule],
      start: startDay == null ? CheckStart.firstEvent : CheckStart.date,
      startDay: startDay,
      endDay: endDay,
      enabled: enabled,
      sortOrder: created,
      createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
    );

    testWidgets('Custom periods and One-time after Every year, then Paused, '
        'Ended last; an ended row wears the stop glyph, says when it ended '
        'and still opens', (tester) async {
      seed([
        shaped('ended', endDay: DateTime.utc(2026, 11, 20)),
        shaped(
          'once',
          once: true,
          period: TargetPeriod.day,
          startDay: DateTime.utc(2026, 12, 1),
          endDay: DateTime.utc(2027, 2, 28),
          rule: const CheckRule(target: 60),
        ),
        shaped(
          'three-days',
          period: TargetPeriod.day,
          every: 3,
          startDay: DateTime.utc(2026, 12, 1),
        ),
        shaped('paused', enabled: false),
        shaped('yearly', period: TargetPeriod.year),
        shaped('monthly', period: TargetPeriod.month),
        shaped('weekly'),
        shaped('daily', period: TargetPeriod.day, rule: const CheckRule()),
      ]);
      await open(tester, surface: const Size(360, 1800));
      expect(tester.takeException(), isNull);
      var previous = double.negativeInfinity;
      for (final text in [
        en.calendarCheckEveryDay,
        en.calendarCheckEveryWeek,
        en.calendarCheckEveryMonth,
        en.calendarCheckEveryYear,
        en.calendarCheckCustomSection,
        en.calendarCheckOnceSection,
        en.calendarCheckPausedSection,
        en.calendarCheckEndedSection,
      ]) {
        expect(sectionLabel(text), findsOneWidget, reason: text);
        final top = tester.getTopLeft(sectionLabel(text)).dy;
        expect(top, greaterThan(previous), reason: text);
        previous = top;
      }
      previous = double.negativeInfinity;
      for (final id in [
        'daily',
        'weekly',
        'monthly',
        'yearly',
        'three-days',
        'once',
        'paused',
        'ended',
      ]) {
        final top = tester.getTopLeft(byId(SemanticsIds.checksRow(id))).dy;
        expect(top, greaterThan(previous), reason: id);
        previous = top;
      }

      final strip = tester.widget<CalendarCheckStrip>(
        find.descendant(
          of: byId(SemanticsIds.checksRow('three-days')),
          matching: find.byType(CalendarCheckStrip),
        ),
      );
      expect(
        strip.slots,
        3,
        reason: 'a week lists three 3-day periods at most, one running',
      );
      expect(strip.marks, isNotEmpty);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('once')),
          matching: find.byType(CalendarCheckStrip),
        ),
        findsNothing,
        reason: 'a one-time check is always its one period\'s meter',
      );

      final ended = tester.widget<CalendarCheckListRow>(
        find.byWidgetPredicate(
          (w) => w is CalendarCheckListRow && w.summary.check.id == 'ended',
        ),
      );
      expect(ended.summary.ended, isTrue);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('ended')),
          matching: find.byIcon(Icons.stop_circle_outlined),
        ),
        findsOneWidget,
      );
      final labels = CheckLabels(en, categories: const []);
      final spoken = labels.spoken(
        ended.summary,
        ended.timeframe,
        today: ended.today,
      );
      expect(
        spoken.replaceAll(' ', ' '),
        endsWith('. Ended November 22, 2026.'),
      );
      final data = dataOf(tester, SemanticsIds.checksRow('ended'));
      expect(data.label, spoken);
      expect(data.flagsCollection.isButton, isTrue);
    });

    testWidgets('the count line skips a check that has ended, even over a '
        'timeframe that holds its last period', (tester) async {
      seed([
        shaped('kept'),
        shaped('missed', rule: const CheckRule(target: 10)),
        // Its last period is last week, which the gym kept.
        shaped('ended', endDay: DateTime.utc(2026, 12, 2)),
      ]);
      await open(tester);
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      final state = checksOf(tester).state as ChecksReady;
      final ended = state.summaries.singleWhere((s) => s.check.id == 'ended');
      expect(ended.ended, isTrue);
      expect(ended.periods, isNotEmpty, reason: 'its last week is listed');
      expect(ended.tally, isNull);
      expect(state.groups.last.kind, ChecksGroupKind.ended);
      final labels = CheckLabels(en, categories: const []);
      expect(
        navOf(tester).subtitle,
        labels.countLine(kept: 1, missed: 1, open: 0),
      );
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('ended')),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
        reason: 'over its periods its own form and state',
      );
    });
  });

  group('the list\'s look', () {
    for (final (locale, l10n) in [
      (const Locale('en'), en as AppLocalizations),
      (const Locale('de'), de),
      (const Locale('ro'), ro),
    ]) {
      testWidgets('${locale.languageCode}: the groups in the locale\'s words, '
          'laid out clean', (tester) async {
        seed(everyGroup());
        await open(tester, locale: locale, surface: const Size(360, 1600));
        expect(tester.takeException(), isNull);
        for (final text in [
          l10n.calendarCheckEveryDay,
          l10n.calendarCheckEveryWeek,
          l10n.calendarCheckPausedSection,
        ]) {
          expect(sectionLabel(text), findsOneWidget, reason: text);
        }
      });
    }

    for (final (name, surface, scale) in [
      ('de at 2.0 on 360 × 780', const Size(360, 780), 2.0),
      ('de at 1.0 on 412 × 915', const Size(412, 915), 1.0),
    ]) {
      testWidgets('$name: no overflow, no clipped label, every row inside '
          'the page', (tester) async {
        seed(everyGroup());
        await open(
          tester,
          locale: const Locale('de'),
          textScale: scale,
          surface: surface,
        );
        expect(tester.takeException(), isNull);
        final scroll = find.descendant(
          of: byId(SemanticsIds.checksBody),
          matching: find.byType(Scrollable),
        );
        final seen = <String>{};
        for (var i = 0; i < 12; i++) {
          for (final element in find.byType(CalendarCheckListRow).evaluate()) {
            final row = element.widget as CalendarCheckListRow;
            final rect = tester.getRect(find.byWidget(row));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(surface.width));
            seen.add(row.summary.check.id);
          }
          for (final element in find.byType(FormSectionLabel).evaluate()) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(RichText),
              ),
            );
            expect(paragraph.didExceedMaxLines, isFalse);
          }
          await tester.drag(scroll, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(seen, hasLength(6), reason: 'every row was reached');
        final title = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(AgendaPeriodNav),
            matching: find.text(navOf(tester).title),
          ),
        );
        expect(title.didExceedMaxLines, isFalse);
      });
    }

    testWidgets('meets the tap-target and text-contrast guidelines', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      seed(everyGroup());
      await open(tester);
      // `androidTapTargetGuideline` over the whole page stops at the band's
      // title, which `AgendaPeriodNav` draws 30 dp tall on every page that
      // uses it (the Report's and the overview's alike): every other target
      // is measured here by id.
      for (final id in [
        SemanticsIds.calendarViewMenu,
        SemanticsIds.checksAdd,
        SemanticsIds.checksMore,
        SemanticsIds.checksNavPrevious,
        SemanticsIds.checksNavNext,
        SemanticsIds.checksNavToday,
        SemanticsIds.checksRow('daily'),
        SemanticsIds.checksRow('weekly'),
      ]) {
        final size = tester.getSize(byId(id));
        expect(size.width, greaterThanOrEqualTo(48), reason: id);
        expect(size.height, greaterThanOrEqualTo(48), reason: id);
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  });

  /// A slice clock that moves a whole slice at every look: each slice of a
  /// read lists one check.
  Duration Function() ticking() {
    var elapsed = Duration.zero;
    return () => elapsed += CheckMetrics.readSlice;
  }

  /// The scale the page's pick stored, read in real time.
  Future<String?> storedScale(WidgetTester tester) => tester.runAsync<String?>(
    () => db.userSettingsDao.getValue(SettingsKeys.checksScale),
  );

  /// [ready] with the fields named moved, as the bloc would emit it.
  ChecksReady readyLike(
    ChecksReady ready, {
    List<CheckSummary>? summaries,
    bool? streaksPending,
    CheckTimeframe? timeframe,
    DateTime? today,
    CalendarAppearance? appearance,
    bool? hapticFeedback,
    bool? full,
    bool? empty,
    int? categoriesRevision,
  }) => ChecksReady(
    summaries: summaries ?? ready.summaries,
    groups: summaries == null ? ready.groups : ChecksGroup.of(summaries),
    streaksPending: streaksPending ?? ready.streaksPending,
    timeframe: timeframe ?? ready.timeframe,
    today: today ?? ready.today,
    appearance: appearance ?? ready.appearance,
    hapticFeedback: hapticFeedback ?? ready.hapticFeedback,
    full: full ?? ready.full,
    empty: empty ?? ready.empty,
    categoriesRevision: categoriesRevision ?? ready.categoriesRevision,
  );

  CalendarPageLoaded loadedCalendar() => CalendarPageLoaded(
    allEvents: [gym],
    focusedDay: DateTime.utc(2026, 12, 7),
    selectedDay: DateTime.utc(2026, 12, 7),
  );

  Future<void> pickScaleBy(WidgetTester tester, String id) async {
    await tester.tap(byId(SemanticsIds.checksNavTitle));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await settle(tester);
    await tester.pumpAndSettle();
  }

  double bodyOpacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .descendant(
              of: find.byType(ReportRefoldDim),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  CalendarCheckListRow rowOf(WidgetTester tester, String id) => tester.widget(
    find.byWidgetPredicate(
      (w) => w is CalendarCheckListRow && w.summary.check.id == id,
    ),
  );

  group('a renamed category (C1)', () {
    testWidgets('back in front, the row shows and speaks the new name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      catalogueWithRunning();
      seed([
        check('run', rule: const CheckRule(categoryIds: {'run'})),
      ]);
      await open(tester);
      final row = byId(SemanticsIds.checksRow('run'));
      expect(
        find.descendant(of: row, matching: find.textContaining('Running')),
        findsOneWidget,
      );
      expect(
        dataOf(tester, SemanticsIds.checksRow('run')).label,
        contains('Running'),
      );

      CalendarCategories.updateCache([running.copyWith(name: 'Jogging')]);
      // What `didPopNext` and a resume call.
      checksOf(tester).askAgain();
      await settle(tester);
      expect(
        find.descendant(of: row, matching: find.textContaining('Jogging')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.textContaining('Running')),
        findsNothing,
      );
      final spoken = dataOf(tester, SemanticsIds.checksRow('run')).label;
      expect(spoken, contains('Jogging'));
      expect(spoken, isNot(contains('Running')));
      handle.dispose();
    });
  });

  group('the band\'s shape (C3)', () {
    for (final (locale, scale) in const [('en', 1.0), ('de', 2.0)]) {
      testWidgets('$locale at $scale: one height and one title box on '
          'Loading, the first list, a step and a scale change', (tester) async {
        // ignore: invalid_use_of_visible_for_testing_member
        bloc.emit(const CalendarPageInitial());
        seed([check('weekly')]);
        await open(tester, locale: Locale(locale), textScale: scale);
        expect(checksOf(tester).state, isA<ChecksLoading>());
        Rect band() => tester.getRect(find.byType(AgendaPeriodNav));
        Rect title() => tester.getRect(byId(SemanticsIds.checksNavTitle));
        final loadingBand = band();
        final loadingTitle = title();

        // ignore: invalid_use_of_visible_for_testing_member
        bloc.emit(loadedCalendar());
        await settle(tester);
        await tester.pumpAndSettle();
        expect(checksOf(tester).state, isA<ChecksReady>());
        expect(tester.takeException(), isNull);
        expect(band(), loadingBand, reason: 'the first list');
        expect(title(), loadingTitle, reason: 'the same title, the same box');

        // The title's width follows its text: a step or a scale keeps its
        // line and its height.
        void sameShape(String what) {
          expect(band(), loadingBand, reason: what);
          expect(title().top, loadingTitle.top, reason: what);
          expect(title().height, loadingTitle.height, reason: what);
        }

        await tester.tap(byId(SemanticsIds.checksNavPrevious));
        await settle(tester);
        sameShape('a step');
        await pickScaleBy(tester, SemanticsIds.checksScaleMonth);
        expect((checksOf(tester).state as ChecksShown).scale, CheckScale.month);
        sameShape('a scale change');
      });
    }
  });

  group('what a state rebuilds (C5)', () {
    testWidgets('the labels: a step builds none, a renamed category one '
        'pair', (tester) async {
      catalogueWithRunning();
      seed([
        check('run', rule: const CheckRule(categoryIds: {'run'})),
      ]);
      var labelBuilds = 0;
      await open(tester, onLabelsBuilt: () => labelBuilds++);
      labelBuilds = 0;

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      await tester.tap(byId(SemanticsIds.checksNavNext));
      await settle(tester);
      expect(navOf(tester).title, thisWeek);
      expect(labelBuilds, 0);

      CalendarCategories.updateCache([running.copyWith(name: 'Jogging')]);
      checksOf(tester).askAgain();
      await settle(tester);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow('run')),
          matching: find.textContaining('Jogging'),
        ),
        findsOneWidget,
      );
      expect(labelBuilds, 1);
    });

    testWidgets('no state rebuilds the bar: a new list, its streaks '
        'landing, a step', (tester) async {
      seed([check('weekly')]);
      await open(tester, sliceClock: ticking());
      final bar = tester.widget<AppBar>(find.byType(AppBar));
      final states = <ChecksState>[];
      final subscription = checksOf(tester).stream.listen(states.add);
      addTearDown(subscription.cancel);

      seed([check('weekly'), check('daily', period: TargetPeriod.day)]);
      await settle(tester);
      final lists = states.whereType<ChecksReady>().toList();
      expect(lists.first.streaksPending, isTrue);
      expect(lists.last.streaksPending, isFalse);
      expect(
        identical(tester.widget<AppBar>(find.byType(AppBar)), bar),
        isTrue,
      );

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      expect(navOf(tester).title, lastWeek);
      expect(
        identical(tester.widget<AppBar>(find.byType(AppBar)), bar),
        isTrue,
      );
    });

    testWidgets('the body: the haptics flag, full and streaksPending build '
        'no row; a streak, a rename, a day and a week start each do (RC3)', (
      tester,
    ) async {
      seed([check('weekly'), check('daily', period: TargetPeriod.day)]);
      await open(tester);
      final checks = checksOf(tester);
      List<CalendarCheckListRow> rows() => tester
          .widgetList<CalendarCheckListRow>(find.byType(CalendarCheckListRow))
          .toList();
      bool sameRows(List<CalendarCheckListRow> before) {
        final after = rows();
        return after.length == before.length &&
            [
              for (var i = 0; i < after.length; i++)
                identical(after[i], before[i]),
            ].every((same) => same);
      }

      expect(rows(), hasLength(2));
      // Each state moves one field of the one shown, as the bloc emits it.
      for (final (what, builds, move)
          in <(String, bool, ChecksReady Function(ChecksReady))>[
            (
              'the haptics flag',
              false,
              (s) => readyLike(s, hapticFeedback: !s.hapticFeedback),
            ),
            ('full', false, (s) => readyLike(s, full: !s.full)),
            (
              'streaksPending',
              false,
              (s) => readyLike(s, streaksPending: !s.streaksPending),
            ),
            (
              'a streak landing',
              true,
              (s) => readyLike(
                s,
                summaries: [
                  for (final summary in s.summaries)
                    summary.withStreak(summary.streak + 1),
                ],
              ),
            ),
            (
              'a rename',
              true,
              (s) => readyLike(s, categoriesRevision: s.categoriesRevision + 1),
            ),
            (
              'a day change',
              true,
              (s) => readyLike(s, today: s.today.add(const Duration(days: 1))),
            ),
            (
              'a week start',
              true,
              (s) => readyLike(
                s,
                appearance: s.appearance.copyWith(
                  weekStart: CalendarWeekStart.sunday,
                ),
              ),
            ),
          ]) {
        final before = rows();
        final shown = checks.state as ChecksReady;
        final next = move(shown);
        expect(next, isNot(shown), reason: what);
        // ignore: invalid_use_of_visible_for_testing_member
        checks.emit(next);
        // The stream hands the state over in the first pump; the second
        // draws what it built.
        await tester.pump();
        await tester.pump();
        expect(checks.state, next, reason: what);
        expect(sameRows(before), !builds, reason: what);
      }
    });
  });

  group('a read that lasts says so (BF)', () {
    String? countLine(WidgetTester tester) => navOf(tester).subtitle;
    Rect band(WidgetTester tester) =>
        tester.getRect(find.byType(AgendaPeriodNav));
    const ms = Duration(milliseconds: 1);

    testWidgets('a first read: nothing on Loading; the empty scroll, '
        'undimmed; blank until readingCueDelay, then the words in the '
        'tally\'s box; both end on the frame the list lands', (tester) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(const CalendarPageInitial());
      seed([check('weekly')]);
      await open(tester);
      final loading = band(tester);
      await tester.pump(CheckMetrics.readingCueDelay * 2);
      expect(countLine(tester), blank, reason: 'nothing on Loading');

      frames.hold = true;
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(loadedCalendar());
      // The first pump runs the bloc, which schedules the frame the second
      // draws: nothing else asks for a frame here.
      await tester.pump();
      await tester.pump();
      final state = checksOf(tester).state;
      expect(state, isA<ChecksFolding>());
      expect((state as ChecksFolding).previous, isNull);
      expect(navOf(tester).title, thisWeek);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(find.byType(CalendarCheckListRow), findsNothing);
      expect(
        tester.widget<ReportRefoldDim>(find.byType(ReportRefoldDim)).folding,
        isFalse,
      );
      expect(countLine(tester), blank);

      await tester.pump(CheckMetrics.readingCueDelay - ms);
      expect(countLine(tester), blank);
      await tester.pump(ms);
      expect(countLine(tester), en.calendarCheckReading);
      expect(band(tester), loading);
      expect(bodyOpacity(tester), 1, reason: 'no list to dim');

      frames.release();
      // The list lands in the first pump; the frame it asks for is the
      // second, and the words are gone in it.
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksReady>());
      await tester.pump();
      expect(countLine(tester), isNot(en.calendarCheckReading));
      expect(countLine(tester), isNot(blank));
      expect(band(tester), loading);
    });

    testWidgets('over a list: the dim after refoldDimDelay, the words after '
        'readingCueDelay, both gone on the frame the list lands', (
      tester,
    ) async {
      seed([check('weekly')]);
      await open(tester);
      final ready = band(tester);
      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      expect(bodyOpacity(tester), 1);

      await tester.pump(ReportMetrics.refoldDimDelay - ms);
      expect(bodyOpacity(tester), 1);
      await tester.pump(ms);
      expect(bodyOpacity(tester), ReportMetrics.refoldOpacity);
      expect(countLine(tester), blank);
      await tester.pump(
        CheckMetrics.readingCueDelay - ReportMetrics.refoldDimDelay - ms,
      );
      expect(countLine(tester), blank);
      await tester.pump(ms);
      expect(countLine(tester), en.calendarCheckReading);
      expect(band(tester), ready);

      frames.release();
      await tester.pump();
      final state = checksOf(tester).state;
      expect(state, isA<ChecksReady>());
      expect(bodyOpacity(tester), 1);
      expect(
        countLine(tester),
        CheckLabels(
          en,
          categories: const [],
        ).countLineOf((state as ChecksReady).summaries),
      );
    });

    testWidgets('a fold held for many frames dims only past its delay; one '
        'that lands sooner shows neither', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      const frame = Duration(milliseconds: 16);

      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      var elapsed = Duration.zero;
      while (elapsed < CheckMetrics.readingCueDelay + frame) {
        await tester.pump(frame);
        elapsed += frame;
        expect(checksOf(tester).state, isA<ChecksFolding>());
        expect(
          bodyOpacity(tester),
          elapsed >= ReportMetrics.refoldDimDelay
              ? ReportMetrics.refoldOpacity
              : 1,
          reason: '$elapsed',
        );
        expect(
          countLine(tester),
          elapsed >= CheckMetrics.readingCueDelay
              ? en.calendarCheckReading
              : blank,
          reason: '$elapsed',
        );
      }
      frames.release();
      await settle(tester);

      // A quick fold: it lands before either delay.
      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      await tester.pump(ReportMetrics.refoldDimDelay - ms);
      expect(bodyOpacity(tester), 1);
      frames.release();
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksReady>());
      for (var i = 0; i < 4; i++) {
        await tester.pump(CheckMetrics.readingCueDelay);
        expect(bodyOpacity(tester), 1);
        expect(countLine(tester), isNot(en.calendarCheckReading));
      }
    });

    testWidgets('a step during a long read keeps the wait: the words come '
        'readingCueDelay after the read began', (tester) async {
      seed([check('a'), check('b'), check('c')]);
      await open(tester, sliceClock: ticking());
      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      // The fold's frame: its first slice lists one check of three.
      frames.pass();
      await tester.pump(const Duration(milliseconds: 300));
      expect(checksOf(tester).state, isA<ChecksFolding>());
      expect(countLine(tester), blank);

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      final state = checksOf(tester).state;
      expect(state, isA<ChecksFolding>());
      expect(
        (state as ChecksFolding).timeframe.start,
        DateTime.utc(2026, 11, 23),
      );
      await tester.pump(
        CheckMetrics.readingCueDelay - const Duration(milliseconds: 300),
      );
      expect(countLine(tester), en.calendarCheckReading);

      frames.release();
      await settle(tester);
      expect(checksOf(tester).state, isA<ChecksReady>());
      expect(countLine(tester), isNot(en.calendarCheckReading));
    });

    testWidgets('leaving the page mid-read leaves no timer pending', (
      tester,
    ) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(const CalendarPageInitial());
      seed([check('weekly')]);
      await open(tester);
      frames.hold = true;
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(loadedCalendar());
      await tester.pump();
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      await tester.pump(CheckMetrics.readingCueDelay ~/ 2);
      expect(navOf(tester).subtitle, blank, reason: 'the cue is still due');

      // The binding fails the case if a timer outlives the tree.
      await tester.pumpWidget(const SizedBox());
      frames.release();
      await tester.pump();
    });

    for (final (locale, l10n) in [
      (const Locale('en'), en as AppLocalizations),
      (const Locale('de'), de),
      (const Locale('ro'), ro),
    ]) {
      testWidgets('${locale.languageCode} at 2.0: the words are drawn '
          'unshrunk between ◄ and Today; the band is one height with the '
          'tally, the blank and the words (BM)', (tester) async {
        seed([check('weekly')]);
        await open(tester, locale: locale, textScale: 2.0);
        final tally = band(tester);
        expect(countLine(tester), isNot(blank));
        frames.hold = true;
        await tester.tap(byId(SemanticsIds.checksNavPrevious));
        await tester.pump();
        expect(countLine(tester), blank);
        expect(band(tester), tally, reason: 'the blank');
        await tester.pump(CheckMetrics.readingCueDelay);
        expect(countLine(tester), l10n.calendarCheckReading);
        expect(tester.takeException(), isNull);
        expect(band(tester), tally, reason: 'the words');
        final words = find.text(l10n.calendarCheckReading);
        // The count's FittedBox scales its child only when it is too wide:
        // drawn at its laid-out size, the line is at the user's own size.
        final laidOut = tester.renderObject<RenderParagraph>(words).size;
        final drawn = tester.getRect(words);
        const slack = 0.01;
        expect(drawn.width, moreOrLessEquals(laidOut.width, epsilon: slack));
        expect(drawn.height, moreOrLessEquals(laidOut.height, epsilon: slack));
        expect(
          drawn.left,
          greaterThanOrEqualTo(
            tester.getRect(byId(SemanticsIds.checksNavPrevious)).right - slack,
          ),
        );
        expect(
          drawn.right,
          lessThanOrEqualTo(
            tester.getRect(byId(SemanticsIds.checksNavToday)).left + slack,
          ),
        );
        frames.release();
        await settle(tester);
      });
    }

    testWidgets('the count line is a live region from the words until the '
        'next read begins; a quick step never makes it one (BM)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      seed([check('weekly')]);
      await open(tester);
      // The count's own node, whatever its line says: the FittedBox has no
      // node of its own.
      bool live() => tester
          .getSemantics(
            find.descendant(
              of: find.byType(AgendaPeriodNav),
              matching: find.byType(FittedBox),
            ),
          )
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion;
      expect(live(), isFalse, reason: 'opened');

      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      expect(live(), isFalse);
      await settle(tester);
      expect(navOf(tester).title, lastWeek);
      expect(live(), isFalse, reason: 'a quick step speaks nothing');

      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      await tester.pump(CheckMetrics.readingCueDelay - ms);
      expect(live(), isFalse, reason: 'before the words');
      await tester.pump(ms);
      expect(countLine(tester), en.calendarCheckReading);
      expect(live(), isTrue, reason: 'the words');

      frames.release();
      await tester.pump();
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksReady>());
      expect(countLine(tester), isNot(en.calendarCheckReading));
      expect(countLine(tester), isNot(blank));
      expect(live(), isTrue, reason: 'the tally that answers them');
      await settle(tester);
      expect(live(), isTrue, reason: 'until the next read');

      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavNext));
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      expect(live(), isFalse, reason: 'the next read began');
      frames.release();
      await settle(tester);
      expect(live(), isFalse, reason: 'that read was quick');
      handle.dispose();
    });

    testWidgets('a pause and a resume during a read: the words keep their '
        'wait, the read goes on, its list lands once (RC9)', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      final states = <ChecksState>[];
      final subscription = checksOf(tester).stream.listen(states.add);
      addTearDown(subscription.cancel);
      frames.hold = true;
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      const before = Duration(milliseconds: 200);
      await tester.pump(before);

      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      // The resume reads the settings again: real time for the database,
      // none on the cue's clock.
      for (var i = 0; i < 14; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(Duration.zero);
      }
      expect(checksOf(tester).state, isA<ChecksFolding>());
      await tester.pump(CheckMetrics.readingCueDelay - before - ms);
      expect(countLine(tester), blank);
      await tester.pump(ms);
      expect(countLine(tester), en.calendarCheckReading);

      frames.release();
      await settle(tester);
      expect(navOf(tester).title, lastWeek);
      expect(states.whereType<ChecksReady>(), hasLength(1));
    });

    testWidgets('a scale pick during a read replaces it; the words keep '
        'their wait (RC9)', (tester) async {
      seed([check('a'), check('b'), check('c')]);
      await open(tester, sliceClock: ticking());
      final states = <ChecksState>[];
      final subscription = checksOf(tester).stream.listen(states.add);
      addTearDown(subscription.cancel);
      await tester.tap(byId(SemanticsIds.checksNavTitle));
      await tester.pumpAndSettle();

      // The read begins under the open menu: a calendar state with
      // another event. Its first slice lists one check of three, and the
      // rest wait outside the handler, so the pick is handled at once.
      frames.hold = true;
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [
            gym,
            gym.copyWith(id: 'e-gym-2'),
          ],
          focusedDay: DateTime.utc(2026, 12, 7),
          selectedDay: DateTime.utc(2026, 12, 7),
        ),
      );
      // The calendar's stream, the bloc's and the band's: the read reaches
      // the band in the second frame, where its cue's wait begins.
      await tester.pump();
      await tester.pump();
      expect(checksOf(tester).state, isA<ChecksFolding>());
      frames.pass();
      const before = Duration(milliseconds: 300);
      await tester.pump(before);
      expect(checksOf(tester).state, isA<ChecksFolding>());

      await tester.tap(byId(SemanticsIds.checksScaleMonth));
      await tester.pump();
      final picked = checksOf(tester).state;
      expect(picked, isA<ChecksFolding>());
      expect((picked as ChecksFolding).scale, CheckScale.month);
      await tester.pump(CheckMetrics.readingCueDelay - before - ms);
      expect(countLine(tester), blank);
      await tester.pump(ms);
      expect(countLine(tester), en.calendarCheckReading);

      frames.release();
      await settle(tester);
      await tester.pumpAndSettle();
      // The month's list may land twice, its streaks after it; the week's
      // read it replaced never lands.
      final lists = states.whereType<ChecksReady>().toList();
      expect(lists, isNotEmpty);
      expect({for (final list in lists) list.scale}, {CheckScale.month});
      expect(navOf(tester).title, isNot(thisWeek));
    });
  });

  group('haptics (D11)', () {
    /// Every selection click the page asks the platform for.
    List<Object?> recordClicks(WidgetTester tester) {
      final clicks = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      const channel = SystemChannels.platform;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'HapticFeedback.vibrate') clicks.add(call.arguments);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      return clicks;
    }

    Future<void> walk(WidgetTester tester) async {
      for (final id in [
        SemanticsIds.checksNavPrevious,
        SemanticsIds.checksNavNext,
        SemanticsIds.checksNavPrevious,
        SemanticsIds.checksNavPrevious,
        SemanticsIds.checksNavToday,
      ]) {
        await tester.tap(byId(id));
        await settle(tester);
      }
      expect(navOf(tester).title, thisWeek);
      await pickScaleBy(tester, SemanticsIds.checksScaleMonth);
      expect((checksOf(tester).state as ChecksShown).scale, CheckScale.month);
    }

    testWidgets('on: ◄, ►, Today and a scale pick click once each; a '
        'disabled control never', (tester) async {
      final events = watchEvents();
      seed([check('weekly')]);
      await open(tester);
      final clicks = recordClicks(tester);
      // ► and Today are disabled on the running week: the band hands the
      // nav no callback, so a tap reaches nothing that clicks or steps.
      expect(navOf(tester).onNext, isNull);
      expect(navOf(tester).onToday, isNull);
      await tester.tap(byId(SemanticsIds.checksNavNext), warnIfMissed: false);
      await tester.tap(byId(SemanticsIds.checksNavToday), warnIfMissed: false);
      await settle(tester);
      expect(clicks, isEmpty);
      expect(
        events.events.where(
          (e) => e is ChecksStepped || e is ChecksHomePressed,
        ),
        isEmpty,
      );

      await walk(tester);
      expect(clicks, hasLength(6));
      expect(clicks.toSet(), {'HapticFeedbackType.selectionClick'});
    });

    testWidgets('off: nothing clicks', (tester) async {
      await tester.runAsync(
        () async =>
            (await SettingsService.getInstance()).setHapticFeedback(false),
      );
      seed([check('weekly')]);
      await open(tester);
      final clicks = recordClicks(tester);
      await walk(tester);
      expect(clicks, isEmpty);
    });

    testWidgets('picking the scale on screen: the pick is sent and the bloc '
        'refuses it — no click, no pick stored (RC4)', (tester) async {
      final events = watchEvents();
      seed([check('weekly')]);
      await open(tester);
      final clicks = recordClicks(tester);
      List<CheckScale> picks() => [
        for (final event in events.events)
          if (event is ChecksScalePicked) event.scale,
      ];

      await pickScaleBy(tester, SemanticsIds.checksScaleWeek);
      expect(picks(), [CheckScale.week], reason: 'the menu\'s answer');
      expect(clicks, isEmpty);
      expect(await storedScale(tester), isNull);

      await pickScaleBy(tester, SemanticsIds.checksScaleMonth);
      expect(picks(), [CheckScale.week, CheckScale.month]);
      expect(clicks, hasLength(1));
      expect(await storedScale(tester), 'month');
    });

    testWidgets('a step the state read at the press refuses: no event, no '
        'click (RC9)', (tester) async {
      final events = watchEvents();
      seed([check('weekly')]);
      await open(tester);
      final clicks = recordClicks(tester);
      await tester.tap(byId(SemanticsIds.checksNavPrevious));
      await settle(tester);
      expect(navOf(tester).title, lastWeek);
      final checks = checksOf(tester);
      final past = checks.state as ChecksReady;
      final running = past.timeframe.stepped(1);
      // The band still drawn for last week, its ◄ and ► live.
      final previous = navOf(tester).onPrevious!;
      final next = navOf(tester).onNext!;
      final home = navOf(tester).onToday!;
      clicks.clear();
      events.events.clear();

      // The bloc is on the running week before the band has drawn it: ►
      // and Today, read at the press, go nowhere.
      // ignore: invalid_use_of_visible_for_testing_member
      checks.emit(readyLike(past, timeframe: running));
      next();
      home();
      // No check at all: no step goes anywhere.
      // ignore: invalid_use_of_visible_for_testing_member
      checks.emit(readyLike(past, empty: true));
      previous();
      next();
      expect(events.events, isEmpty);
      expect(clicks, isEmpty);
      await settle(tester);
    });
  });

  group('a pick before its list lands (RC9)', () {
    /// Picks [id] from the scale menu with every frame held: the pick's
    /// fold waits on its frame, its list not landed.
    Future<void> pickHeld(WidgetTester tester, String id) async {
      await tester.tap(byId(SemanticsIds.checksNavTitle));
      await tester.pumpAndSettle();
      frames.hold = true;
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
      expect(checksOf(tester).state, isA<ChecksFolding>());
    }

    testWidgets('then Today: the page ends on the picked scale, which is '
        'stored', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(byId(SemanticsIds.checksNavPrevious));
        await settle(tester);
      }
      // From Nov 23 – 29 the month picked is November, which Today leaves.
      await pickHeld(tester, SemanticsIds.checksScaleMonth);
      final picked = checksOf(tester).state as ChecksShown;
      expect(picked.timeframe.start, DateTime.utc(2026, 11));
      await tester.tap(byId(SemanticsIds.checksNavToday));
      await tester.pump();

      frames.release();
      await settle(tester);
      final state = checksOf(tester).state as ChecksReady;
      expect(state.scale, CheckScale.month);
      expect(state.timeframe.start, DateTime.utc(2026, 12));
      expect(await storedScale(tester), 'month');
    });

    testWidgets('then a new day: the page ends on the picked scale, which '
        'is stored', (tester) async {
      seed([check('weekly')]);
      await open(tester);
      await pickHeld(tester, SemanticsIds.checksScaleMonth);
      expect(
        (checksOf(tester).state as ChecksShown).timeframe.start,
        DateTime.utc(2026, 12),
      );

      now = DateTime(2027, 1, 4, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      frames.release();
      await settle(tester);
      final state = checksOf(tester).state as ChecksReady;
      expect(state.scale, CheckScale.month);
      expect(state.timeframe.start, DateTime.utc(2027, 1));
      expect(await storedScale(tester), 'month');
    });
  });

  group('through a real store (C8, AM)', () {
    testWidgets('a check seeded through the service lists once the store '
        'has answered, never before', (tester) async {
      final service = (await tester.runAsync(
        () => CalendarCheckService.forTesting(db),
      ))!;
      addTearDown(CalendarCheckService.reset);
      final seeded = (await tester.runAsync(
        () => service.create(check('draft')),
      ))!;
      // The store as the page hands it over: still opening.
      final store = Completer<CalendarCheckService>();
      await open(tester, checks: store.future);
      expect(checksOf(tester).state, isA<ChecksLoading>());
      expect(byId(SemanticsIds.checksRow(seeded.id)), findsNothing);

      store.complete(service);
      await settle(tester);
      expect(byId(SemanticsIds.checksRow(seeded.id)), findsOneWidget);
    });

    testWidgets('a check created while the page is open arrives', (
      tester,
    ) async {
      final service = (await tester.runAsync(
        () => CalendarCheckService.forTesting(db),
      ))!;
      addTearDown(CalendarCheckService.reset);
      await open(tester, checks: service);
      expect(byId(SemanticsIds.checksEmpty), findsOneWidget);

      final created = (await tester.runAsync(
        () => service.create(check('draft', period: TargetPeriod.day)),
      ))!;
      await settle(tester);
      expect(byId(SemanticsIds.checksRow(created.id)), findsOneWidget);
      expect(byId(SemanticsIds.checksEmpty), findsNothing);
    });
  });

  group('the page at Month and Year (C8)', () {
    void expectRow(
      WidgetTester tester,
      String id, {
      required CheckRowForm form,
      int? slots,
    }) {
      final row = rowOf(tester, id);
      expect(
        CalendarCheckListRow.formFor(row.summary.check, row.timeframe.scale),
        form,
        reason: id,
      );
      final strip = find.descendant(
        of: byId(SemanticsIds.checksRow(id)),
        matching: find.byType(CalendarCheckStrip),
      );
      if (slots == null) {
        expect(strip, findsNothing, reason: id);
      } else {
        expect(tester.widget<CalendarCheckStrip>(strip).slots, slots);
      }
      final caption = CheckLabels(
        en,
        categories: const [],
      ).caption(row.summary, row.timeframe, today: row.today);
      expect(caption.trim(), isNotEmpty, reason: id);
      expect(
        find.descendant(
          of: byId(SemanticsIds.checksRow(id)),
          matching: find.text(caption),
        ),
        findsOneWidget,
        reason: id,
      );
    }

    List<CalendarCheck> fourPeriods() => [
      check('daily', period: TargetPeriod.day, rule: const CheckRule()),
      check('weekly'),
      check(
        'monthly',
        period: TargetPeriod.month,
        rule: const CheckRule(target: 10),
      ),
      check(
        'yearly',
        period: TargetPeriod.year,
        rule: const CheckRule(target: 100),
      ),
    ];

    testWidgets('Month: a daily check\'s 31 slots, a weekly check\'s 5, a '
        'monthly and a yearly check one period each', (tester) async {
      seed(fourPeriods());
      await open(tester, surface: const Size(360, 1600));
      await pickScaleBy(tester, SemanticsIds.checksScaleMonth);
      expect(navOf(tester).title, 'December 2026');
      expect(tester.takeException(), isNull);
      expectRow(tester, 'daily', form: CheckRowForm.marks, slots: 31);
      expectRow(tester, 'weekly', form: CheckRowForm.marks, slots: 5);
      expectRow(tester, 'monthly', form: CheckRowForm.onePeriod);
      expectRow(tester, 'yearly', form: CheckRowForm.onePeriod);
    });

    testWidgets('Year: the month shares of a daily and a weekly check, a '
        'monthly check\'s 12 slots, a yearly check one period', (tester) async {
      seed(fourPeriods());
      await open(tester, surface: const Size(360, 1600));
      await pickScaleBy(tester, SemanticsIds.checksScaleYear);
      expect(navOf(tester).title, '2026');
      expect(tester.takeException(), isNull);
      expectRow(tester, 'daily', form: CheckRowForm.monthShares, slots: 12);
      expectRow(tester, 'weekly', form: CheckRowForm.monthShares, slots: 12);
      expectRow(tester, 'monthly', form: CheckRowForm.marks, slots: 12);
      expectRow(tester, 'yearly', form: CheckRowForm.onePeriod);
      final daily = tester.widget<CalendarCheckStrip>(
        find.descendant(
          of: byId(SemanticsIds.checksRow('daily')),
          matching: find.byType(CalendarCheckStrip),
        ),
      );
      expect(
        daily.marks.where((m) => m.kind == CheckMarkKind.share),
        isNotEmpty,
      );
    });
  });
}
