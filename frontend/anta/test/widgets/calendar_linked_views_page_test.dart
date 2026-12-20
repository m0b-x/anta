import 'dart:async';

import 'package:drift/drift.dart'
    show QueryExecutor, QueryInterceptor, TransactionExecutor;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/pages/calendar_linked_views_page.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/calendar_link_sheet.dart';

import '../database/support/db_test_support.dart';
import 'support/link_sheet_robot.dart';

/// A calendar bloc kept from the event store, which a widget test under
/// FakeAsync must not open; it records the filters the page sends it.
class _RecordingCalendarBloc extends CalendarBloc {
  _RecordingCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  final List<CalendarGridFilters> filters = [];

  @override
  void add(CalendarPageEvent event) {
    if (event is ChangeCalendarFilters) filters.add(event.filters);
  }
}

/// The link edit's transaction held at its commit until released, or every
/// read failed once it has committed — a link edit stored, and the page's
/// read-back after it refused.
class _LinkStoreFaults extends QueryInterceptor {
  bool _armed = false;
  bool failReads = false;
  Completer<void>? _hold;

  void failReadsAfterNextCommit() => _armed = true;

  void holdCommits() => _hold = Completer<void>();

  void release() => _hold?.complete();

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    await _hold?.future;
    await super.commitTransaction(inner);
    if (_armed) {
      _armed = false;
      failReads = true;
    }
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failReads) throw StateError('read-back refused');
    return super.runSelect(executor, statement, args);
  }
}

const _calendar = CalendarViewPage.calendar;
const _overview = CalendarViewPage.overview;
const _report = CalendarViewPage.report;
const _checks = CalendarViewPage.checks;

/// Linked views (§10.2 of `docs/calendar-linked-views-roadmap.md`): the
/// intro, a row per stored link and Add link, held once every pair is
/// linked; the sheet's answer stored as one link edit and read back — an
/// add, an edit, a removal — a changed Calendar filter sent to the bloc, a
/// write that cannot be planned leaving the rows as stored with a message,
/// and the large-text cases.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = AppLocalizationsEn();

  late AppDatabase db;
  late SettingsService settings;
  late _RecordingCalendarBloc calendar;

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = _RecordingCalendarBloc();
  });

  tearDown(() async {
    CalendarLinks.resetConfiguration();
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  /// Drift's futures never complete under `FakeAsync` alone, so every step
  /// interleaves real time with pumped frames.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Size surface = const Size(800, 1600),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<CalendarBloc>.value(
        value: calendar,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          // The phone's density, which sets the kit's row heights.
          theme:
              (brightness == Brightness.light
                      ? AppTheme.light()
                      : AppTheme.dark())
                  .copyWith(visualDensity: VisualDensity.standard),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: CalendarLinkedViewsPage(categoriesReady: () async {}),
        ),
      ),
    );
    await settle(tester);
  }

  /// The database and the settings over it swapped for ones whose
  /// statements go through [faults].
  Future<void> useFaults(WidgetTester tester, QueryInterceptor faults) async {
    await tester.runAsync(() async {
      await db.close();
      db = await openTestDatabase(interceptor: faults);
    });
    SettingsService.reset();
    settings = SettingsService.forTesting(db);
  }

  Future<void> teardownApp(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  Future<void> store(WidgetTester tester, List<CalendarViewLink> links) =>
      tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.of(links)),
      );

  Future<CalendarViewLinks> stored(WidgetTester tester) async =>
      (await tester.runAsync(settings.getCalendarLinkSettings))!.links;

  Finder linkRow(CalendarViewPage a, CalendarViewPage b) =>
      find.bySemanticsIdentifier(
        SemanticsIds.linkedViewsLink('${a.name}-${b.name}'),
      );

  Finder addRow() => find.bySemanticsIdentifier(SemanticsIds.linkedViewsAdd);

  bool addEnabled(WidgetTester tester) => tester
      .widget<ListTile>(
        find.descendant(of: addRow(), matching: find.byType(ListTile)),
      )
      .enabled;

  Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// All six pairs, period only where Checks is one of them.
  final everyPair = [
    for (final (a, b) in const [
      (_calendar, _overview),
      (_calendar, _report),
      (_calendar, _checks),
      (_overview, _report),
      (_overview, _checks),
      (_report, _checks),
    ])
      CalendarViewLink(a, b, period: true),
  ];

  testWidgets('with no link: the bar, the intro and Add link alone', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(
      find.bySemanticsIdentifier(SemanticsIds.settingsBarLinkedViews),
      findsOneWidget,
    );
    expect(find.text(l10n.linkedViewsTitle), findsOneWidget);
    expect(find.text(l10n.linkedViewsIntro), findsOneWidget);
    expect(addRow(), findsOneWidget);
    expect(addEnabled(tester), isTrue);
    expect(find.text(l10n.linkedViewsAllLinked), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(tester.getSize(addRow()).height, 48);

    await teardownApp(tester);
  });

  testWidgets('a stored link is a row named by its pages, its parts under '
      'them, above Add link', (tester) async {
    await store(tester, [
      CalendarViewLink(_calendar, _overview, filters: true, period: true),
    ]);
    await pumpPage(tester);

    final row = linkRow(_calendar, _overview);
    expect(row, findsOneWidget);
    for (final text in ['Calendar and Overview', l10n.linkPartsBoth]) {
      expect(
        find.descendant(of: row, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.link_rounded)),
      findsOneWidget,
    );
    expect(tester.getSize(row).height, 62);
    expect(tester.getTopLeft(row).dy, lessThan(tester.getTopLeft(addRow()).dy));

    await teardownApp(tester);
  });

  testWidgets('every pair linked: six rows in pair order, Add link disabled '
      'with its reason', (tester) async {
    await store(tester, everyPair);
    await pumpPage(tester);

    final tops = [
      for (final link in everyPair)
        tester.getTopLeft(linkRow(link.first, link.second)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(
      find.descendant(
        of: linkRow(_report, _checks),
        matching: find.text('Period'),
      ),
      findsOneWidget,
    );
    expect(addEnabled(tester), isFalse);
    expect(find.text(l10n.linkedViewsAllLinked), findsOneWidget);
    expect(tester.getSize(addRow()).height, 62);

    await tester.tap(addRow());
    await tester.pumpAndSettle();
    expect(find.byType(CalendarLinkSheet), findsNothing);

    await teardownApp(tester);
  });

  testWidgets('Add link opens a new link; saved, it is stored and its row '
      'appears', (tester) async {
    await pumpPage(tester);
    await tapAndSettle(tester, addRow());
    final robot = LinkSheetRobot(tester);
    expect(robot.title, l10n.linkSheetNew);

    await robot.tick(_report);
    await robot.tick(_checks);
    await robot.save();
    await settle(tester);

    expect(
      await stored(tester),
      CalendarViewLinks.of([CalendarViewLink(_report, _checks, period: true)]),
    );
    expect(
      find.descendant(
        of: linkRow(_report, _checks),
        matching: find.text('Report and Checks'),
      ),
      findsOneWidget,
    );
    expect(calendar.filters, isEmpty);

    await teardownApp(tester);
  });

  testWidgets('a row opens its link; an edit is stored and the row reads it', (
    tester,
  ) async {
    await store(tester, [
      CalendarViewLink(_calendar, _overview, filters: true, period: true),
    ]);
    await pumpPage(tester);
    await tapAndSettle(tester, linkRow(_calendar, _overview));
    final robot = LinkSheetRobot(tester);
    expect(robot.title, l10n.linkSheetEdit);

    await robot.tap(LinkSheetRobot.filters);
    await robot.save();
    await settle(tester);

    expect(
      await stored(tester),
      CalendarViewLinks.of([
        CalendarViewLink(_calendar, _overview, period: true),
      ]),
    );
    expect(
      find.descendant(
        of: linkRow(_calendar, _overview),
        matching: find.text(l10n.linkPartPeriod),
      ),
      findsOneWidget,
    );

    await teardownApp(tester);
  });

  testWidgets('Remove link, confirmed, deletes the link and its row', (
    tester,
  ) async {
    await store(tester, [CalendarViewLink(_overview, _report, period: true)]);
    await pumpPage(tester);
    await tapAndSettle(tester, linkRow(_overview, _report));

    await LinkSheetRobot(tester).remove();
    await settle(tester);

    expect(await stored(tester), CalendarViewLinks.none);
    expect(linkRow(_overview, _report), findsNothing);
    expect(addRow(), findsOneWidget);

    await teardownApp(tester);
  });

  testWidgets('Save on an untouched edit writes nothing', (tester) async {
    await store(tester, [CalendarViewLink(_overview, _report, period: true)]);
    await pumpPage(tester);
    await tapAndSettle(tester, linkRow(_overview, _report));

    await LinkSheetRobot(tester).save();
    await settle(tester);

    expect(
      await stored(tester),
      CalendarViewLinks.of([
        CalendarViewLink(_overview, _report, period: true),
      ]),
    );
    expect(find.text(l10n.linkedViewsSaveFailed), findsNothing);

    await teardownApp(tester);
  });

  testWidgets('✕ on an untouched sheet stores nothing', (tester) async {
    await store(tester, [CalendarViewLink(_overview, _report, period: true)]);
    await pumpPage(tester);
    await tapAndSettle(tester, addRow());

    final robot = LinkSheetRobot(tester);
    await robot.close();
    await settle(tester);

    expect(robot.isOpen, isFalse);
    expect(
      await stored(tester),
      CalendarViewLinks.of([
        CalendarViewLink(_overview, _report, period: true),
      ]),
    );
    expect(find.text(l10n.linkedViewsSaveFailed), findsNothing);
    expect(calendar.filters, isEmpty);

    await teardownApp(tester);
  });

  testWidgets('a second tap is ignored while a sheet is opening and while '
      'its write is in flight', (tester) async {
    final faults = _LinkStoreFaults();
    await useFaults(tester, faults);
    await pumpPage(tester);

    await tester.tap(addRow());
    await tester.tap(addRow(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(CalendarLinkSheet), findsOneWidget);

    final robot = LinkSheetRobot(tester);
    await robot.tick(_report);
    await robot.tick(_checks);
    faults.holdCommits();
    await robot.save();
    await settle(tester, rounds: 4);
    expect(robot.isOpen, isFalse);
    await tapAndSettle(tester, addRow());
    expect(find.byType(CalendarLinkSheet), findsNothing);
    expect(linkRow(_report, _checks), findsNothing);

    faults.release();
    await settle(tester);
    expect(linkRow(_report, _checks), findsOneWidget);
    await tapAndSettle(tester, addRow());
    expect(find.byType(CalendarLinkSheet), findsOneWidget);

    await teardownApp(tester);
  });

  testWidgets('a read-back that throws after a stored write keeps the rows '
      'on screen and says so', (tester) async {
    final faults = _LinkStoreFaults();
    await useFaults(tester, faults);
    await store(tester, [CalendarViewLink(_overview, _report, period: true)]);
    await pumpPage(tester);
    await tapAndSettle(tester, addRow());
    final robot = LinkSheetRobot(tester);
    await robot.tick(_report);
    await robot.tick(_checks);

    faults.failReadsAfterNextCommit();
    await robot.save();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.linkedViewsSaveFailed), findsOneWidget);
    expect(linkRow(_overview, _report), findsOneWidget);
    expect(linkRow(_report, _checks), findsNothing);
    faults.failReads = false;
    expect(
      await stored(tester),
      CalendarViewLinks.of([
        CalendarViewLink(_overview, _report, period: true),
        CalendarViewLink(_report, _checks, period: true),
      ]),
      reason: 'the write itself was stored',
    );

    await teardownApp(tester);
  });

  testWidgets('a pick that changes the Calendar\'s filter is sent to the '
      'calendar bloc', (tester) async {
    await tester.runAsync(() async {
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(trackedOnly: true),
      );
      await settings.setCalendarOverviewFilters(
        const CalendarGridFilters(moneyOnly: true),
      );
    });
    await pumpPage(tester);
    await tapAndSettle(tester, addRow());
    final robot = LinkSheetRobot(tester);
    await robot.tick(_calendar);
    await robot.tick(_overview);
    await robot.tap(LinkSheetRobot.startWith(_overview));
    await robot.save();
    await settle(tester);

    expect(calendar.filters, hasLength(1));
    expect(calendar.filters.single.moneyOnly, isTrue);
    expect(calendar.filters.single.trackedOnly, isFalse);
    expect(
      (await tester.runAsync(settings.getCalendarLinkSettings))!.filters.grid,
      calendar.filters.single,
    );

    await teardownApp(tester);
  });

  testWidgets('a write that cannot be planned leaves the rows as stored and '
      'says so', (tester) async {
    // No category is known, and joining the Calendar's hidden set with the
    // Report's own list needs the catalogue: the write answers null.
    await tester.runAsync(() async {
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      await settings.setCalendarReportCategories(const {'work'});
    });
    await pumpPage(tester);
    await tapAndSettle(tester, addRow());
    final robot = LinkSheetRobot(tester);
    await robot.tick(_calendar);
    await robot.tick(_report);
    await robot.save();
    await settle(tester);

    expect(await stored(tester), CalendarViewLinks.none);
    expect(linkRow(_calendar, _report), findsNothing);
    expect(find.text(l10n.linkedViewsSaveFailed), findsOneWidget);
    expect(calendar.filters, isEmpty);

    await teardownApp(tester);
  });

  for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
    testWidgets('${locale.languageCode} at 200 % on a 360-wide phone: six '
        'rows and the held Add link lay out clean', (tester) async {
      await store(tester, everyPair);
      await pumpPage(
        tester,
        locale: locale,
        textScale: 2.0,
        surface: const Size(360, 780),
      );

      expect(tester.takeException(), isNull);
      await tester.dragUntilVisible(
        addRow(),
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await teardownApp(tester);
    });
  }

  testWidgets('dark: the rows and the held Add link lay out clean', (
    tester,
  ) async {
    await store(tester, everyPair);
    await pumpPage(tester, brightness: Brightness.dark);

    expect(tester.takeException(), isNull);
    expect(linkRow(_report, _checks), findsOneWidget);
    expect(addEnabled(tester), isFalse);

    await teardownApp(tester);
  });

  testWidgets('412 × 915: the rows lay out clean inside the screen', (
    tester,
  ) async {
    await store(tester, everyPair.take(5).toList());
    await pumpPage(tester, surface: const Size(412, 915));

    expect(tester.takeException(), isNull);
    for (final row in [linkRow(_calendar, _overview), addRow()]) {
      final rect = tester.getRect(row);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(412));
      expect(rect.bottom, lessThanOrEqualTo(915));
    }
    expect(addEnabled(tester), isTrue);

    await teardownApp(tester);
  });
}
