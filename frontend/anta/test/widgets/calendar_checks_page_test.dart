import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsData;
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
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/agenda_period_nav.dart';
import 'package:anta/widgets/calendar_check_list_row.dart';
import 'package:anta/widgets/calendar_header_menus.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_refold_dim.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';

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
    for (final frame in _waiting) {
      frame.complete();
    }
    _waiting.clear();
  }
}

/// The Checks page (`docs/calendar-checks-roadmap.md` S2a, S2d; the spec
/// `docs/calendar-checks-specs/pages.md` §2): its bar, the title menu's
/// switch to the other views, the band, the groups of check rows in every
/// state of the page's bloc, and the empty state, both "add" controls
/// disabled until the editor exists.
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
  /// the bloc loading.
  Future<void> open(
    WidgetTester tester, {
    List<NavDestinationKind> beneath = const [],
    Locale locale = const Locale('en'),
    double? textScale,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
    FutureOr<SettingsService>? settings,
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
                        clock: () => now,
                        nextFrame: frames.next,
                        // Unbounded: every streak is read in the first
                        // slice, so a case never waits on one.
                        sliceClock: () => Duration.zero,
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

    testWidgets('+ is drawn disabled in place, announced disabled with its '
        'tooltip', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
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
  });

  group('empty', () {
    testWidgets('one line of what a check is over a disabled Add check row, '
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
      expect(row.onTap, isNull);
      expect(row.glyph, Icons.add_rounded);
      expect(row.label, en.calendarCheckAdd);
      final data = dataOf(tester, SemanticsIds.checksEmptyAdd);
      expect(data.label, en.calendarCheckAdd);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(
        tester
            .widget<Opacity>(
              find.descendant(
                of: find.byType(FormActionRow),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        FormMetrics.disabledOpacity,
      );
      expect(
        tester.getTopLeft(byId(SemanticsIds.checksEmptyAdd)).dy,
        greaterThan(tester.getBottomLeft(byId(SemanticsIds.checksEmpty)).dy),
      );
      handle.dispose();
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
      // Rows open nothing yet: no chevron, no button.
      expect(find.byType(FormChevron), findsNothing);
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

    testWidgets('Loading: the bar and the band titled, every band control '
        'disabled, a blank count line, an empty body, no spinner', (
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
      expect(nav.onTitleTap, isNull);
      expect(nav.onPrevious, isNull);
      expect(nav.onNext, isNull);
      expect(nav.onToday, isNull);
      expect(find.byType(CalendarCheckListRow), findsNothing);
      expect(byId(SemanticsIds.checksEmpty), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(byId(SemanticsIds.checksAdd), findsOneWidget);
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
      expect(nav.onTitleTap, isNull);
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
      expect(navOf(tester).subtitleTemplate, labels.countLineTemplate);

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
}
