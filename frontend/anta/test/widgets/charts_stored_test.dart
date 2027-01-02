import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:drift/drift.dart' show QueryExecutor, QueryInterceptor, Value;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/controllers/chart_actions.dart';
import 'package:anta/controllers/chart_setup_flow.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/services/chart_view_memory.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/content_rows.dart';

import '../database/support/db_test_support.dart';
import 'support/chart_page_robot.dart';
import 'support/seated_list_harness.dart';

/// What the charts list and a chart's page have written, over the real store
/// with its writes held: every step of the order, on the phone and on the Mac,
/// where two screens make them at once; a write whose page has gone; and what a
/// quit of the Mac app waits for (K48 and K50 of
/// `docs/macos-counters-charts.md`).
void main() {
  final l10n = AppLocalizationsEn();

  late AppDatabase db;
  late _HeldWrites held;
  late ChartService service;
  late ChartDataService reader;
  late ChartsBloc list;
  late String a, b, c, d;

  setUpAll(() => initializeDateFormatting('en'));

  setUp(() async {
    ChartService.reset();
    ChartViewMemory.reset();
    db = await openTestDatabase(interceptor: held = _HeldWrites());
    service = await ChartService.forTesting(db);
    final notes = NoteRepository(database: db);
    final today = DateTime.now();
    final note = await db.noteDao.createNote(
      folderId: 'f',
      title: 'Body log',
      content: [
        for (var back = 40; back >= 0; back--)
          '${_dateOf(today.subtract(Duration(days: back)))} :9$back kg',
      ].join('\n'),
    );
    reader = ChartDataService.forTesting(repository: notes);
    Future<String> add(String name) async => (await service.create(
      weightChart(name: name, noteIds: [note.id], range: ChartRange.m1),
    ))!.id;
    (a, b, c, d) = (
      await add('Weight'),
      await add('Waist'),
      await add('Hips'),
      await add('Thigh'),
    );
    list = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
  });

  tearDown(() async {
    await list.close();
    ChartDataService.resetInstance();
    ChartService.reset();
    ChartViewMemory.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  /// Drift answers in real time, and the page draws what it answered.
  Future<void> settle(WidgetTester tester, {int rounds = 10}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(WidgetTester tester, String id) async {
    await tester.tap(byId(id), warnIfMissed: false);
    await settle(tester, rounds: 6);
  }

  Future<void> release(WidgetTester tester) async {
    held.release();
    await settle(tester);
  }

  /// The live rows as the table has them, in its order.
  Future<List<ChartRow>> rows(WidgetTester tester) async =>
      (await tester.runAsync(db.chartDao.getAll))!;

  Future<List<String>> order(WidgetTester tester) async => [
    for (final row in await rows(tester)) row.id,
  ];

  /// The charts in the order the list's page shows.
  List<String> listed() => [
    for (final chart in (list.state as ChartsReady).charts) chart.id,
  ];

  /// The page goes with its writes still on their way, and what they answer is
  /// heard before the store closes.
  void testStored(String what, WidgetTesterCallback body) =>
      testWidgets(what, (tester) async {
        try {
          await body(tester);
        } finally {
          held.release();
          await tester.pumpWidget(const SizedBox.shrink());
          await settle(tester);
        }
      });

  Future<void> rename(WidgetTester tester, String? name) async {
    if (name != null) {
      await tester.enterText(find.byType(TextField).last, name);
      await tester.pump();
    }
    await tap(tester, SemanticsIds.sheetConfirm);
  }

  /// The chart under [id] renamed as by a pull, and at version 7, which a write
  /// made here would raise. Its stamp stays.
  Future<void> pullName(WidgetTester tester, String id, String name) =>
      tester.runAsync(
        () => db.customStatement(
          "UPDATE charts SET name = ?, version = 7 WHERE id = ?",
          [name, id],
        ),
      );

  test('steps on their way at a database switch never reach the new one, whose '
      'charts the list shows', () async {
    held.hold();
    final answers = [for (var i = 0; i < 3; i++) Completer<bool>()];
    for (final done in answers) {
      list.add(ChartsReorderRequested(0, 1, id: a, isStep: true, done: done));
    }
    await pumpEventQueue();
    expect(listed(), [b, c, d, a]);

    final old = db;
    final closed = old.close();
    db = await openTestDatabase();
    // The same charts under the same ids, as in a copy.
    for (final (at, id) in [a, b, c, d].indexed) {
      await db.chartDao.upsertChart(
        ChartsCompanion(
          id: Value(id),
          name: const Value('Copy'),
          payload: Value(weightChart().encodePayload()),
          sortOrder: Value(at),
        ),
      );
    }
    ChartService.reset();
    service = await ChartService.forTesting(db);
    list.add(const ChartsStoreChanged());
    await pumpEventQueue();
    held.release();
    for (final done in answers) {
      await done.future;
    }
    await closed;
    await pumpEventQueue();

    expect(
      [for (final row in await db.chartDao.getAll()) row.version],
      [for (var i = 0; i < 4; i++) 1],
    );
    expect(listed(), [a, b, c, d]);
    expect((list.state as ChartsReady).charts.first.name, 'Copy');
  });

  group('on the phone', () {
    Future<ChartsPageRobot> open(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChartsPage.forTesting(bloc: list, flow: FakeChartSetupFlow()),
        ),
      );
      await settle(tester, rounds: 2);
      return ChartsPageRobot(tester);
    }

    Future<void> step(WidgetTester tester, String chart, String item) async {
      await tap(tester, SemanticsIds.chartRowMenu(chart));
      await tap(tester, item);
    }

    List<String> shown(WidgetTester tester) {
      final robot = ChartsPageRobot(tester);
      return [a, b, c, d]
        ..sort((one, two) => robot.topOf(one).compareTo(robot.topOf(two)));
    }

    testStored('a drag stores the order it shows, and writes no row that kept '
        'its place', (tester) async {
      final robot = await open(tester);
      await robot.dragBy(a, 1.2);
      await settle(tester);
      expect(shown(tester), [b, a, c, d]);
      expect(
        [
          for (final row in await rows(tester))
            (row.id, row.sortOrder, row.version),
        ],
        [(b, 0, 2), (a, 1, 2), (c, 2, 1), (d, 3, 1)],
      );
    });

    testStored('Move down three times before the first is written stores all '
        'three, refuses none and says nothing', (tester) async {
      await open(tester);
      held.hold();
      for (final after in [
        [b, a, c, d],
        [b, c, a, d],
        [b, c, d, a],
      ]) {
        await step(tester, a, SemanticsIds.chartMenuDown);
        expect(shown(tester), after);
      }
      await release(tester);
      expect(await order(tester), [b, c, d, a]);
      expect(shown(tester), [b, c, d, a]);
      expect(find.text(l10n.chartSaveFailed), findsNothing);
    });

    testStored('a drag and a Move up made before it is written are both '
        'stored', (tester) async {
      final robot = await open(tester);
      held.hold();
      await robot.dragBy(d, -1.2);
      await settle(tester, rounds: 3);
      await step(tester, b, SemanticsIds.chartMenuUp);
      expect(shown(tester), [b, a, d, c]);
      await release(tester);
      expect(await order(tester), [b, a, d, c]);
    });

    testStored(
      'a drop over an order another device has changed goes behind the '
      'chart above it on screen, and the list shows the store\'s',
      (tester) async {
        final robot = await open(tester);
        // Weight dragged to the end.
        await tester.runAsync(() => db.chartDao.reorderCharts([b, c, d, a]));
        expect(shown(tester), [a, b, c, d]);
        await robot.dragBy(c, -1.2);
        await settle(tester);
        expect(await order(tester), [b, d, a, c]);
        expect(shown(tester), [b, d, a, c]);
        expect(find.text(l10n.chartSaveFailed), findsNothing);
      },
    );

    testStored(
      'a step the store refuses among three is said, and the one after '
      'it is made',
      (tester) async {
        await open(tester);
        held
          ..hold()
          // Each writes two rows: the second step's first.
          ..fail(only: 3);
        for (var i = 0; i < 3; i++) {
          await step(tester, a, SemanticsIds.chartMenuDown);
        }
        expect(shown(tester), [b, c, d, a]);
        await release(tester);
        expect(await order(tester), [b, c, a, d]);
        expect(shown(tester), [b, c, a, d]);
        expect(find.text(l10n.chartSaveFailed), findsOneWidget);
      },
    );

    testStored('Rename confirmed with the name unchanged writes nothing over '
        'the one a pull has brought', (tester) async {
      await open(tester);
      await step(tester, a, SemanticsIds.chartMenuRename);
      await pullName(tester, a, 'Mass');
      await rename(tester, null);
      expect(find.byType(TextField), findsNothing);
      await settle(tester);
      final row = (await rows(tester)).first;
      expect((row.name, row.version), ('Mass', 7));
    });
  });

  group('on the Mac', () {
    late SeatedListHarness seated;

    final flow = ChartSetupFlow(
      resolveNotes: (ids) async => [
        for (final id in ids) ChartNoteEntry(id: id, title: 'Body log'),
      ],
      pickNote: (_) async => null,
      readPreview: (_, _) async => const ChartPreviewFound(),
      countDates: (_) async => const {},
      calendarAppearance: () async => const CalendarAppearance(),
    );

    /// A chart's page as the app builds it: both its blocs its own.
    Future<void> openChart(BuildContext context, SavedChart chart) =>
        AppNavigator.push<void>(
          context,
          ChartPage.forTesting(
            chart: chart,
            flow: flow,
            chartData: () => reader,
            viewMemory: () => ChartViewMemory.over(db),
          ),
          destination: NavDestination.chart(chartId: chart.id),
        );

    /// Charts beside the chart [a].
    Future<void> open(WidgetTester tester) async {
      seated = SeatedListHarness();
      await seated.pump(tester);
      unawaited(
        seated.shell.open(
          const NavDestination(NavDestinationKind.charts),
          page: ChartsPage.forTesting(
            bloc: list,
            flow: flow,
            openChart: openChart,
          ),
        ),
      );
      await settle(tester, rounds: 4);
      await tap(tester, SemanticsIds.chartRow(a));
      await settle(tester);
      expect(byId(SemanticsIds.chartTitle), findsOneWidget);
    }

    Future<void> more(WidgetTester tester, String item) async {
      await tap(tester, SemanticsIds.chartMore);
      await tap(tester, item);
    }

    Future<void> delete(WidgetTester tester) async {
      await more(tester, SemanticsIds.chartDelete);
      await tester.tap(find.text(l10n.delete).last);
      await settle(tester, rounds: 6);
    }

    /// Drags the list's row at [index] by [rows] of its height.
    Future<void> drag(WidgetTester tester, int index, double rows) async {
      Offset handle(int at) =>
          tester.getCenter(find.byType(FlatRowHandle).at(at));
      final from = handle(index);
      final by = (handle(1) - handle(0)) * rows;
      final hand = await tester.startGesture(
        from,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 16));
      for (var step = 1; step <= 20; step++) {
        await hand.moveTo(from + by * (step / 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await hand.up();
      await settle(tester);
    }

    /// A whole quit, and what it has answered the system so far. One that is
    /// not waited for passes at once.
    ValueGetter<AppExitResponse?> quit() {
      AppExitResponse? answer;
      unawaited(() async {
        answer = await QuitGuard.instance.mayQuit()
            ? await flushBeforeAppExit(
                unsavedWork: GetIt.I<UnsavedWorkRegistry>(),
                afterwards: const [],
                quitAnyway: () async => false,
              )
            : AppExitResponse.cancel;
      }());
      return () => answer;
    }

    /// Has a quit begin while the write of [act] is held, and the app end only
    /// with it stored.
    Future<void> quitDuring(
      WidgetTester tester,
      Future<void> Function() act,
    ) async {
      held.hold();
      await act();
      final answer = quit();
      await settle(tester, rounds: 4);
      expect(answer(), isNull, reason: 'the write is not stored yet');
      expect(GetIt.I<UnsavedWorkRegistry>().hasUnwritten, isTrue);
      await release(tester);
      expect(answer(), AppExitResponse.exit);
      expect(GetIt.I<UnsavedWorkRegistry>().hasUnwritten, isFalse);
    }

    testStored('a drag in the list and a Move of the page, made before the '
        'list is read again, are both stored', (tester) async {
      await open(tester);
      held.hold();
      await drag(tester, 2, -2.2);
      expect(listed(), [c, a, b, d]);
      await more(tester, SemanticsIds.chartMoreDown);
      await release(tester);
      expect(await order(tester), [c, b, a, d]);
      expect(listed(), [c, b, a, d]);
      expect(find.text(l10n.chartSaveFailed), findsNothing);
    });

    testStored('a Move of the page counts one place in the order a drag has '
        'left, not behind the chart it passed on its own screen', (
      tester,
    ) async {
      await open(tester);
      held.hold();
      await drag(tester, 1, 2.2);
      expect(listed(), [a, c, d, b]);
      await more(tester, SemanticsIds.chartMoreDown);
      await release(tester);
      expect(await order(tester), [c, a, d, b]);
      expect(listed(), [c, a, d, b]);
    });

    testStored(
      'a Move of the page and a drag in the list after it, which still '
      'shows the order before, are both stored',
      (tester) async {
        await open(tester);
        held.hold();
        await more(tester, SemanticsIds.chartMoreDown);
        await drag(tester, 3, -2.2);
        expect(listed(), [a, d, b, c]);
        await release(tester);
        expect(await order(tester), [b, a, d, c]);
        expect(listed(), [b, a, d, c]);
      },
    );

    testStored('steps of both screens, each with others on their way, are all '
        'stored in the order they were made', (tester) async {
      await open(tester);
      held.hold();
      await more(tester, SemanticsIds.chartMoreDown);
      for (final chart in [d, d]) {
        unawaited(ChartActions.step(list, chart, -1));
      }
      await more(tester, SemanticsIds.chartMoreDown);
      expect(listed(), [a, d, b, c]);
      await release(tester);
      expect(await order(tester), [b, d, c, a]);
      expect(listed(), [b, d, c, a]);
      expect(find.text(l10n.chartSaveFailed), findsNothing);
    });

    testStored('a Move on a chart deleted elsewhere writes nothing and is '
        'silent', (tester) async {
      await open(tester);
      await tester.runAsync(() => db.chartDao.softDeleteById(a));
      final before = [for (final row in await rows(tester)) row.version];
      await more(tester, SemanticsIds.chartMoreDown);
      await settle(tester);
      expect(await order(tester), [b, c, d]);
      expect([for (final row in await rows(tester)) row.version], before);
      expect(find.text(l10n.chartSaveFailed), findsNothing);
    });

    testStored('Move down three times before the first is written stores all '
        'three', (tester) async {
      await open(tester);
      held.hold();
      for (var i = 0; i < 3; i++) {
        await more(tester, SemanticsIds.chartMoreDown);
      }
      await release(tester);
      expect(await order(tester), [b, c, d, a]);
      expect(find.text(l10n.chartSaveFailed), findsNothing);
    });

    testStored('what the page sent is written, also when another chart is '
        'clicked first', (tester) async {
      await open(tester);
      held.hold();
      await more(tester, SemanticsIds.chartMoreDown);
      await more(tester, SemanticsIds.chartMoreRename);
      await rename(tester, 'Mass');
      await delete(tester);
      await tap(tester, SemanticsIds.chartRow(c));
      await release(tester);
      expect(await order(tester), [b, c, d]);
      final gone = await tester.runAsync(
        () => db.chartDao.getByIdsIncludingDeleted([a]),
      );
      expect((gone!.single.name, gone.single.isDeleted), ('Mass', true));
    });

    for (final (what, act) in <(String, Future<void> Function(WidgetTester))>[
      (
        'Rename',
        (tester) async {
          await more(tester, SemanticsIds.chartMoreRename);
          await rename(tester, 'Mass');
        },
      ),
      ('Move', (tester) => more(tester, SemanticsIds.chartMoreDown)),
      ('Delete', delete),
    ]) {
      testStored('a $what refused after its page has gone is said', (
        tester,
      ) async {
        await open(tester);
        held
          ..hold()
          ..fail();
        await act(tester);
        await tap(tester, SemanticsIds.chartRow(c));
        await settle(tester);
        expect(find.text(l10n.chartSaveFailed), findsNothing);
        await release(tester);
        expect(find.text(l10n.chartSaveFailed), findsOneWidget);
        expect(await order(tester), [a, b, c, d]);
      });
    }

    testStored('Rename confirmed with the name unchanged writes nothing over '
        'the one a pull has brought', (tester) async {
      await open(tester);
      await more(tester, SemanticsIds.chartMoreRename);
      await pullName(tester, a, 'Mass');
      await rename(tester, null);
      await settle(tester);
      final row = (await rows(tester)).first;
      expect((row.name, row.version), ('Mass', 7));
    });

    group('a quit waits for', () {
      testStored('a Rename', (tester) async {
        await open(tester);
        await quitDuring(tester, () async {
          await more(tester, SemanticsIds.chartMoreRename);
          await rename(tester, 'Mass');
        });
        expect((await rows(tester)).first.name, 'Mass');
      });

      testStored('a Move', (tester) async {
        await open(tester);
        await quitDuring(
          tester,
          () => more(tester, SemanticsIds.chartMoreDown),
        );
        expect(await order(tester), [b, a, c, d]);
      });

      testStored('two Moves, the second behind the first', (tester) async {
        await open(tester);
        await quitDuring(tester, () async {
          await more(tester, SemanticsIds.chartMoreDown);
          await more(tester, SemanticsIds.chartMoreDown);
        });
        expect(await order(tester), [b, c, a, d]);
      });

      testStored('two Moves of which the first fails, and ends with the other '
          'made', (tester) async {
        await open(tester);
        await quitDuring(tester, () async {
          held.fail(only: 1);
          await more(tester, SemanticsIds.chartMoreDown);
          await more(tester, SemanticsIds.chartMoreDown);
        });
        expect(await order(tester), [b, a, c, d]);
      });

      testStored('a Delete', (tester) async {
        await open(tester);
        await quitDuring(tester, () => delete(tester));
        expect(await order(tester), [b, c, d]);
      });

      testStored('the Save of a setup', (tester) async {
        await open(tester);
        await tap(tester, SemanticsIds.chartEdit);
        await tester.enterText(
          find.descendant(
            of: byId(SemanticsIds.chartSetupName),
            matching: find.byType(EditableText),
          ),
          'Mass',
        );
        await settle(tester, rounds: 2);
        await quitDuring(
          tester,
          () => tap(tester, SemanticsIds.chartSetupSave),
        );
        expect((await rows(tester)).first.name, 'Mass');
      });

      testStored('a new chart', (tester) async {
        await open(tester);
        Future<void> type(String id, String text) async {
          await tester.enterText(
            find.descendant(of: byId(id), matching: find.byType(EditableText)),
            text,
          );
          await settle(tester, rounds: 2);
        }

        await tap(tester, SemanticsIds.chartsAdd);
        await type(SemanticsIds.chartSetupName, 'Steps');
        await tap(tester, SemanticsIds.chartSetupAddValue);
        await type(SemanticsIds.chartValueName, 'Steps');
        await type(SemanticsIds.chartValueKey, 'steps');
        await tap(tester, SemanticsIds.chartValueDone);
        await quitDuring(
          tester,
          () => tap(tester, SemanticsIds.chartSetupSave),
        );
        expect((await rows(tester)).last.name, 'Steps');
      });

      Future<String?> view(WidgetTester tester) => tester.runAsync<String?>(
        () => db.userSettingsDao.getValue('${SettingsKeys.chartViewPrefix}$a'),
      );

      for (final (what, id, stored) in [
        ('a range', SemanticsIds.chartRange3M, 'm3'),
        ('an arrow', SemanticsIds.chartWindowPrevious, 'custom'),
      ]) {
        testStored('the view that $what has picked', (tester) async {
          await open(tester);
          expect(await view(tester), isNull);
          await quitDuring(tester, () => tap(tester, id));
          expect(await view(tester), contains('"range":"$stored"'));
        });
      }

      testStored('the window picked in an open timeframe, which it keeps', (
        tester,
      ) async {
        await open(tester);
        await tap(tester, SemanticsIds.chartRangeCustom);
        await tap(
          tester,
          SemanticsIds.chartTimeframeShortcut(ChartShortcut.lastMonth),
        );
        await quitDuring(tester, () async {});
        expect(await view(tester), contains('"range":"custom"'));
      });
    });
  });
}

/// [day] as the charts' notes write one.
String _dateOf(DateTime day) =>
    '${'${day.day}'.padLeft(2, '0')}.${'${day.month}'.padLeft(2, '0')}.'
    '${day.year}';

/// Holds every write of a chart or a setting back while it [hold]s, and has
/// those of a chart fail on request.
class _HeldWrites extends QueryInterceptor {
  Completer<void>? _gate;

  bool _fails = false;
  int? _failing;
  int _written = 0;

  /// Has the rows of charts written from now on fail: each of them, or the
  /// [only]-th alone.
  void fail({int? only}) {
    _fails = true;
    _failing = only;
    _written = 0;
  }

  void hold() => _gate ??= Completer<void>();

  void release() {
    _gate?.complete();
    _gate = null;
  }

  Future<void> _wait(String statement) async {
    if (_gate case final gate?
        when statement.contains('charts') ||
            statement.contains('user_settings')) {
      await gate.future;
    }
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _wait(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _wait(statement);
    if (_fails && statement.startsWith('UPDATE "charts"')) {
      _written++;
      if (_failing == null || _failing == _written) throw StateError('refused');
    }
    return super.runUpdate(executor, statement, args);
  }
}
