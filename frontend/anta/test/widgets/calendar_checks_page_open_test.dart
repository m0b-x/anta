import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/check_open_notice.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';

/// A calendar bloc kept from the event store, which a widget test under
/// FakeAsync must not open.
class _QuietCalendarBloc extends CalendarBloc {
  _QuietCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  @override
  void add(CalendarPageEvent event) {
    if (event is LoadCalendarEvents || event is RefreshCalendarView) return;
    super.add(event);
  }
}

/// Frames a case releases by hand while [hold] is on — what the page's bloc
/// waits on before a fold lands its list.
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
    for (final frame in List.of(_waiting)) {
      frame.complete();
    }
    _waiting.clear();
  }
}

/// A check notification's tap served by the Checks page
/// (`docs/calendar-checks-roadmap.md` §4.11): the check the notice holds is
/// opened as its row's tap would open it, once the list has landed, once.
void main() {
  late _QuietCalendarBloc calendar;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late _Frames frames;
  late DateTime noticeNow;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarChecks.resetCache();
    CheckOpenNotice.instance.clearForTesting();
    noticeNow = DateTime(2026, 12, 7, 10);
    CheckOpenNotice.instance.clock = () => noticeNow;
    frames = _Frames();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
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
    calendar = _QuietCalendarBloc();
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(
      CalendarPageLoaded(
        allEvents: [
          CalendarEvent(
            id: 'e-gym',
            title: 'Gym',
            categoryId: 'gym',
            startDate: DateTime.utc(2026, 1, 1),
            rule: const DailyRecurrence(),
          ),
        ],
        focusedDay: DateTime.utc(2026, 12, 7),
        selectedDay: DateTime.utc(2026, 12, 7),
      ),
    );
    CalendarChecks.updateCache(
      List.unmodifiable([
        CalendarCheck(
          id: 'weekly',
          rules: const [CheckRule(target: 3)],
          createdAt: DateTime.utc(2026, 1, 1),
        ),
        // Every category of its rule is gone: it opens the editor (AP).
        CalendarCheck(
          id: 'blocked',
          name: 'Swim',
          rules: const [
            CheckRule(categoryIds: {'gone'}, target: 2),
          ],
          sortOrder: 1,
          createdAt: DateTime.utc(2026, 1, 2),
        ),
      ]),
    );
  });

  tearDown(() async {
    CheckOpenNotice.instance.clearForTesting();
    await calendar.close();
    await importExport.close();
    CalendarChecks.resetCache();
    SettingsService.reset();
    await db.close();
  });

  void publish(String? checkId) => CheckOpenNotice.instance.publish(
    AlertPayload(
      database: 'gym_notes',
      eventId: '',
      alertId: 'c1',
      dayUtcMs: DateTime.utc(2026, 12, 7).millisecondsSinceEpoch,
      osId: 12,
      mode: AlertMode.notify,
      title: 'Gym',
      timeLabel: '20:00',
      categoryId: 'gym',
      isDigest: true,
      page: AlertPayload.checksPage,
      checkId: checkId,
    ),
    activeDatabase: 'gym_notes',
  );

  /// Drift answers on futures `FakeAsync` alone never completes, so real
  /// time and pumped frames are interleaved.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Finder detailPages() =>
      find.byType(CalendarCheckDetailPage, skipOffstage: false);

  ChecksState stateOf(WidgetTester tester) => tester
      .element(find.bySemanticsIdentifier(SemanticsIds.checksBody))
      .read<CalendarChecksBloc>()
      .state;

  /// The page on a route stamped as the real push stamps it.
  Future<void> open(WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: calendar),
          BlocProvider<ImportExportBloc>.value(value: importExport),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver],
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              settings: const RouteSettings(
                name: 'calendarChecks',
                arguments: NavDestination(NavDestinationKind.calendarChecks),
              ),
              builder: (_) => CalendarChecksPage.forTesting(
                service: CalendarCheckReportService(),
                clock: () => DateTime(2026, 12, 7, 10),
                nextFrame: frames.next,
                sliceClock: () => Duration.zero,
              ),
            ),
          ],
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  testWidgets('a tap published before the page opens the check only once '
      'the list has landed', (tester) async {
    publish('weekly');
    frames.hold = true;
    await open(tester);
    expect(stateOf(tester), isNot(isA<ChecksReady>()));
    expect(detailPages(), findsNothing, reason: 'never before the list');
    expect(CheckOpenNotice.instance.hasPending, isTrue);

    frames.release();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(detailPages(), findsOneWidget);
    expect(tester.widget<CalendarCheckDetailPage>(detailPages()).id, 'weekly');
    expect(CheckOpenNotice.instance.hasPending, isFalse);
  });

  testWidgets('a tap published while the page is up opens the check', (
    tester,
  ) async {
    await open(tester);
    expect(detailPages(), findsNothing);

    publish('weekly');
    await tester.pump();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(detailPages(), findsOneWidget);
    expect(CheckOpenNotice.instance.hasPending, isFalse);
  });

  testWidgets('a check that is gone leaves the tap on the Checks page, the '
      'request cleared', (tester) async {
    publish('deleted');
    await open(tester);
    expect(detailPages(), findsNothing);
    expect(find.byType(CalendarCheckEditorSheet), findsNothing);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.checksRow('weekly')),
      findsOneWidget,
    );
    expect(CheckOpenNotice.instance.hasPending, isFalse);
  });

  testWidgets('one tap pushes one page however many lists follow', (
    tester,
  ) async {
    publish('weekly');
    await open(tester);
    expect(detailPages(), findsOneWidget);

    // A check's page reads the list's own bloc.
    final bloc = tester.element(detailPages()).read<CalendarChecksBloc>();
    var lists = 0;
    final counting = bloc.stream.listen((state) {
      if (state is ChecksReady) lists++;
    });
    addTearDown(counting.cancel);
    bloc.add(const ChecksScalePicked(CheckScale.month));
    await settle(tester);
    bloc.add(const ChecksScalePicked(CheckScale.week));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(lists, greaterThanOrEqualTo(2));
    expect(detailPages(), findsOneWidget);
  });

  testWidgets('a check whose row edits on open opens the editor on it', (
    tester,
  ) async {
    publish('blocked');
    await open(tester);
    expect(detailPages(), findsNothing);
    final sheet = tester.widget<CalendarCheckEditorSheet>(
      find.byType(CalendarCheckEditorSheet),
    );
    expect(sheet.initial, CalendarChecks.byId('blocked'));
  });

  testWidgets('a tap older than its freshness opens nothing', (tester) async {
    publish('weekly');
    noticeNow = noticeNow.add(
      CheckOpenNotice.freshness + const Duration(seconds: 1),
    );
    await open(tester);
    expect(detailPages(), findsNothing);
    expect(CheckOpenNotice.instance.hasPending, isFalse);
  });
}
