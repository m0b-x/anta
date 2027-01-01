import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/pages/search_results_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/shell_search_field.dart';
import 'package:anta/widgets/toolbar_ends.dart';

import 'support/chart_page_robot.dart';
import 'support/seated_list_harness.dart';
import 'support/series_plot_robot.dart';
import 'support/shell_harness.dart';

const NavDestination _chartsPlace = NavDestination(NavDestinationKind.charts);

NavDestination _chartPlace(String id) => NavDestination.chart(chartId: id);

/// Charts in the Mac's window: its list in the list column and a chart beside
/// it, a chart over the note it was asked for from, and what the shell, which
/// was built for lists of notes, does where the list is none
/// (`docs/macos-counters-charts.md`, K2, K8 and K20 to K22).
void main() {
  final l10n = AppLocalizationsEn();
  final weight = weightChart();
  final measurements = measurementsChart();

  late FakeChartService service;
  late ChartsBloc charts;
  late Map<String, _CountingReader> readers;
  late Map<String, ChartBloc> blocs;
  late List<ChartValueSource> opened;

  setUpAll(() => initializeDateFormatting('en'));

  // On the real zone, where a bloc's close ends (chart_page_test).
  setUp(() async {
    service = FakeChartService([weight, measurements]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    readers = {};
    blocs = {};
    for (final chart in [weight, measurements]) {
      final reader = readers[chart.id] = _CountingReader();
      blocs[chart.id] = ChartBloc(chart: chart, data: () => reader);
    }
    opened = [];
    await pumpEventQueue();
  });

  tearDown(() async {
    for (final bloc in blocs.values) {
      await bloc.close();
    }
    for (final reader in readers.values) {
      await reader.dispose();
    }
    await charts.close();
    await service.dispose();
  });

  /// The blocs answer on the real zone, the lists on the fake clock. Not
  /// settled: a chart that reads spins until it lands.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  ChartPage pageOf(SavedChart chart) => ChartPage.forTesting(
    chart: chart,
    chartBloc: blocs[chart.id],
    chartsBloc: charts,
    flow: FakeChartSetupFlow(),
    openNote: (context, source) async {
      opened.add(source);
      return true;
    },
  );

  /// By the call `AppNavigator.toChart` ends in, as from the page [from] is in.
  void askForChart(BuildContext from, SavedChart chart) => unawaited(
    AppNavigator.push<void>(
      from,
      pageOf(chart),
      destination: _chartPlace(chart.id),
    ),
  );

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
  }) async {
    final seated = SeatedListHarness();
    await seated.pump(tester, surface: surface);
    return seated;
  }

  Future<void> openCharts(WidgetTester tester, SeatedListHarness seated) async {
    unawaited(
      seated.shell.open(
        _chartsPlace,
        page: ChartsPage.forTesting(
          bloc: charts,
          flow: FakeChartSetupFlow(),
          openChart: (context, chart) async => askForChart(context, chart),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> pick(WidgetTester tester, SavedChart chart) async {
    await tester.tap(ChartsPageRobot(tester).row(chart.id));
    await settle(tester);
  }

  /// Opens a note of the list in a stub, for what the detail shows over it.
  Future<Element> openNote(
    WidgetTester tester,
    SeatedListHarness seated, {
    String id = 's45',
    ShellColumn from = ShellColumn.list,
  }) async {
    unawaited(
      AppNavigator.rootPush<void>(
        StubPage('note $id'),
        destination: SeatedListHarness.notePlace(id, folderId: 'training'),
        from: from,
      ),
    );
    await settle(tester);
    return tester.element(find.text('page note $id'));
  }

  List<NavDestination?> shown(SeatedListHarness seated, ShellColumn column) => [
    for (final entry in seated.controller.stackOf(column)) entry.destination,
  ];
  List<NavDestination?> listOf(SeatedListHarness seated) =>
      shown(seated, ShellColumn.list);
  List<NavDestination?> detailOf(SeatedListHarness seated) =>
      shown(seated, ShellColumn.detail);

  void findAll() => AppCommands.instance.invoke(AppCommandId.searchAllNotes);

  group('a chart picked in Charts', () {
    testWidgets('stands beside the list, the next in its place', (
      tester,
    ) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      expect(listOf(seated), [_chartsPlace]);
      expect(detailOf(seated), [_chartPlace('c1')]);
      expect(readers['c1']!.reads, 1);
      await pick(tester, measurements);
      expect(detailOf(seated), [_chartPlace('c2')]);
      expect(find.byType(ChartPage, skipOffstage: false), findsOneWidget);
      expect(_pagesOverWindow(), 0);
    });

    testWidgets('deleted on another device goes from the detail, which says '
        'that none is open, with nothing else gone', (tester) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(ChartPage)),
          builder: (_) => const Text('a question'),
        ),
      );
      await settle(tester);
      service.relist([measurements]);
      await settle(tester);
      expect(listOf(seated), [_chartsPlace]);
      expect(detailOf(seated), isEmpty);
      expect(find.byType(ChartPage, skipOffstage: false), findsNothing);
      expect(find.text('a question'), findsOneWidget);
      Navigator.of(tester.element(find.text('a question'))).pop();
      await settle(tester);
      expect(find.text(l10n.noChartOpen), findsOneWidget);
      expect(ChartsPageRobot(tester).row('c2'), findsOneWidget);
      expect(ChartsPageRobot(tester).row('c1'), findsNothing);
    });

    testWidgets('deleted in its own page goes from there as well', (
      tester,
    ) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartMore));
      await settle(tester);
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.chartDelete));
      await settle(tester);
      await tester.tap(find.text('Delete').last);
      await settle(tester);
      expect(service.deleted, ['c1']);
      expect(listOf(seated), [_chartsPlace]);
      expect(detailOf(seated), isEmpty);
      expect(find.text(l10n.noChartOpen), findsOneWidget);
    });
  });

  group('the empty detail', () {
    testWidgets('speaks for the section', (tester) async {
      final seated = await pump(tester);
      final none = find.bySemanticsIdentifier(SemanticsIds.chartsNoneOpen);
      ColumnEmptyState empty() =>
          tester.widget<ColumnEmptyState>(find.byType(ColumnEmptyState).last);
      for (var i = 0; i < 2; i++) {
        await seated.openFolder(tester, 'training');
        expect(empty().text, l10n.noNoteOpen);
        expect(empty().icon, Icons.description_outlined);
        expect(none, findsNothing);
        await openCharts(tester, seated);
        expect(empty().text, l10n.noChartOpen);
        expect(empty().icon, Icons.show_chart_rounded);
        expect(none, findsOneWidget);
      }
    });
  });

  group('the search field', () {
    double kept(WidgetTester tester) =>
        tester.widgetList<ToolbarEnds>(find.byType(ToolbarEnds)).last.trailing;

    for (final (window, field) in [
      (700.0, 140.0),
      (1000.0, 140.0),
      (1280.0, 200.0),
    ]) {
      testWidgets('is away in Charts and over a chart at ${window.toInt()}, '
          'where the bar has the whole line', (tester) async {
        final seated = await pump(tester, surface: Size(window, 800));
        final training = await seated.openFolder(tester, 'training');
        final note = await openNote(tester, seated);
        expect(tester.getSize(find.byType(ShellSearchField)).width, field);
        expect(
          kept(tester),
          ShellMetrics.searchFieldGap + field + ShellMetrics.searchFieldEnd,
        );

        askForChart(note, weight);
        await tester.pump();
        expect(find.byType(ShellSearchField), findsNothing);
        expect(kept(tester), 0);
        await AppNavigator.goBack();
        await settle(tester);
        expect(detailOf(seated), hasLength(1));
        expect(kept(tester), field + 20);

        askForChart(training, weight);
        await tester.pump();
        expect(detailOf(seated), [_chartPlace('c1')]);
        expect(find.byType(ShellSearchField), findsNothing);
        expect(kept(tester), 0);

        unawaited(seated.shell.open(_chartsPlace));
        await tester.pump();
        expect(find.byType(ShellSearchField), findsNothing);
        expect(kept(tester), 0);

        await seated.openFolder(tester, 'training');
        expect(kept(tester), field + 20);
      });
    }

    for (final isOverNote in [false, true]) {
      testWidgets('hands the keys to the list as it goes '
          '${isOverNote ? 'under a chart' : 'with Charts'}', (tester) async {
        final seated = await pump(tester);
        await seated.openFolder(tester, 'training');
        final note = await openNote(tester, seated);
        await tester.tap(SeatedListHarness.searchField);
        await settle(tester);
        expect(SeatedListHarness.searchHasKeys(tester), isTrue);
        if (isOverNote) {
          askForChart(note, weight);
          await settle(tester);
        } else {
          await openCharts(tester, seated);
        }
        expect(find.byType(ShellSearchField), findsNothing);
        final keys = FocusManager.instance.primaryFocus!;
        expect(
          [keys, ...keys.ancestors].map((node) => node.debugLabel),
          contains('Page in the list column'),
        );
      });
    }

    testWidgets('leaves what was found where it is while a chart lies beside '
        'it', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final note = await openNote(tester, seated);
      await SeatedListHarness.search(tester, 'warm');
      expect(find.byType(SearchResultsPage), findsOneWidget);
      askForChart(note, weight);
      await settle(tester);
      expect(find.byType(ShellSearchField), findsNothing);
      expect(find.byType(SearchResultsPage), findsOneWidget);
      await AppNavigator.goBack();
      await settle(tester);
      expect(
        tester
            .widget<EditableText>(SeatedListHarness.searchField)
            .controller
            .text,
        'warm',
      );
    });
  });

  group('Find in All Notes', () {
    testWidgets('goes to All notes from Charts, with the keys in the field', (
      tester,
    ) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      findAll();
      await settle(tester);
      expect(seated.controller.section, allNotesPlace);
      expect(detailOf(seated), isEmpty);
      expect(SeatedListHarness.searchHasKeys(tester), isTrue);
    });

    testWidgets('over a chart beside notes has it make room', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final note = await openNote(tester, seated);
      askForChart(note, weight);
      await settle(tester);
      findAll();
      await settle(tester);
      expect(
        seated.controller.section,
        SeatedListHarness.folderPlace('training'),
      );
      expect(find.text('page note s45'), findsOneWidget);
      expect(find.byType(ChartPage, skipOffstage: false), findsNothing);
      expect(SeatedListHarness.searchHasKeys(tester), isTrue);
    });
  });

  group('a chart', () {
    testWidgets("asked for from a note's row takes the note's place", (
      tester,
    ) async {
      final seated = await pump(tester);
      final training = await seated.openFolder(tester, 'training');
      await openNote(tester, seated);
      askForChart(training, weight);
      await settle(tester);
      expect(listOf(seated), [SeatedListHarness.folderPlace('training')]);
      expect(detailOf(seated), [_chartPlace('c1')]);
    });

    testWidgets('under the note it opened reads nothing, and once what has '
        'changed when it is back', (tester) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      final reader = readers['c1']!;
      expect(reader.reads, 1);

      await openNote(tester, seated, from: ShellColumn.detail);
      expect(detailOf(seated), hasLength(2));
      for (var i = 0; i < 3; i++) {
        reader.announce({'n1'});
        await settle(tester);
      }
      expect(reader.reads, 1);

      await AppNavigator.goBack();
      await settle(tester);
      expect(detailOf(seated), [_chartPlace('c1')]);
      expect(reader.reads, 2);
    });

    testWidgets('built under a note, as a launch builds it, reads first when '
        'it is shown', (tester) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      askForChart(tester.element(find.byType(ChartsPage)), weight);
      await openNote(tester, seated, from: ShellColumn.detail);
      final reader = readers['c1']!;
      expect(detailOf(seated), hasLength(2));
      expect(reader.reads, 0);
      reader.announce({'n1'});
      await settle(tester);
      expect(reader.reads, 0);
      await AppNavigator.goBack();
      await settle(tester);
      expect(reader.reads, 1);
    });

    testWidgets('deleted elsewhere goes from under the note it opened, which '
        'stays', (tester) async {
      final seated = await pump(tester);
      await openCharts(tester, seated);
      await pick(tester, weight);
      final note = await openNote(tester, seated, from: ShellColumn.detail);
      service.relist([measurements]);
      await settle(tester);
      expect(note.mounted, isTrue);
      expect(find.text('page note s45'), findsOneWidget);
      expect(detailOf(seated).single?.kind, NavDestinationKind.note);
      expect(find.byType(ChartPage, skipOffstage: false), findsNothing);
    });

    testWidgets('deleted elsewhere goes from over its note, which is back', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final note = await openNote(tester, seated);
      askForChart(note, weight);
      await settle(tester);
      service.relist(const []);
      await settle(tester);
      expect(note.mounted, isTrue);
      expect(detailOf(seated).single?.noteId, 's45');
      expect(find.text('page note s45'), findsOneWidget);
    });
  });
}

/// The page routes over the window, which is one itself.
int _pagesOverWindow() => AppNavigator.routeObserver.pageRoutes.length - 1;

/// A reader that counts what it was asked for and answers nothing read.
class _CountingReader extends Fake implements ChartDataService {
  int reads = 0;
  final StreamController<Set<String>> _notes =
      StreamController<Set<String>>.broadcast();

  void announce(Set<String> noteIds) => _notes.add(noteIds);

  Future<void> dispose() => _notes.close();

  @override
  Duration get debounce => Duration.zero;

  @override
  Stream<Set<String>> get notesChanged => _notes.stream;

  @override
  Future<ChartData> read(SavedChart chart) async {
    reads++;
    return ChartData.unread(chart: chart, today: chartToday);
  }

  @override
  Future<int?> currentWeekStart() async => DateTime.monday;

  @override
  int currentDay() => chartToday;
}
