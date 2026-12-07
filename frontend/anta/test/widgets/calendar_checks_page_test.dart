import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/l10n/app_localizations_ro.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/calendar_header_menus.dart';
import 'package:anta/widgets/form_rows.dart';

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

/// The Checks page's shell (`docs/calendar-checks-roadmap.md` S2a, the spec
/// `docs/calendar-checks-specs/pages.md` §2.1, §2.7): its bar, the title
/// menu's switch to the other views, and the empty state, both "add"
/// controls disabled until the editor exists.
void main() {
  late _RecordingCalendarBloc bloc;
  late _RecordingImportExportBloc importExport;
  late AppDatabase db;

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
    db = await openTestDatabase();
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
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  /// The page on a route stamped as the real push stamps it, over [beneath]
  /// — stub views stamped as theirs, bottom to top — so a pick in the title
  /// menu has somewhere to return to.
  Future<void> open(
    WidgetTester tester, {
    List<NavDestinationKind> beneath = const [],
    Locale locale = const Locale('en'),
    double? textScale,
    Size surface = const Size(360, 780),
    Brightness brightness = Brightness.light,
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
                    ? const CalendarChecksPage()
                    : Scaffold(body: Text('stub ${kind.name}')),
              ),
          ],
          // Never asked: the initial routes are the whole stack.
          onGenerateRoute: (_) => null,
        ),
      ),
    );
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
}
