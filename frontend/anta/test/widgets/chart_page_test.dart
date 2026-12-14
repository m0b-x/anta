import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/widgets/charts/series_plot.dart';
import 'package:anta/widgets/charts/series_readout.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_page_robot.dart';
import 'support/series_plot_robot.dart';

/// A chart's page (`docs/note-charts-specs/pages.md` §3 and §7): the card
/// keeps its rect through loading and reading, the chips are a view, the
/// facts fold where the words need it, each message and notice opens the
/// setup, Values is lazy and opens a day's note, and the page follows the
/// store, the route stack and the app's lifecycle.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
  });

  final chart = weightChart();
  late ChartData year;
  late FakeChartBloc chartBloc;
  late FakeChartService service;
  late ChartsBloc charts;
  late FakeChartSetupFlow flow;
  late List<ChartValueSource> opened;
  late bool noteFound;
  Object? noteFailure;

  // The blocs are built here and closed in `tearDown`, on the real zone: one
  // built in a test body lives on its fake clock and never finishes its
  // close. Their handlers run on the real zone too, so a press is flushed
  // with `tester.runAsync(pumpEventQueue)`.
  setUp(() async {
    year = chartDataOf([weightYear()]);
    chartBloc = FakeChartBloc(ChartLoading(chart: chart, range: chart.range));
    service = FakeChartService([chart]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
    flow = FakeChartSetupFlow();
    opened = [];
    noteFound = true;
    noteFailure = null;
  });

  tearDown(() async {
    await chartBloc.close();
    await charts.close();
    await service.dispose();
  });

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  /// The page pushed over a root, as `AppNavigator.toChart` pushes it, on a
  /// phone of [size] in [locale] at [scale].
  Future<void> open(
    WidgetTester tester, {
    ChartState? state,
    SavedChart? shown,
    Locale locale = const Locale('en'),
    double scale = 1.0,
    Size size = const Size(360, 780),
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    if (state != null) chartBloc.show(state);
    final page = ChartPage.forTesting(
      chart: shown ?? chart,
      chartBloc: chartBloc,
      chartsBloc: charts,
      flow: flow,
      openNote: (context, source) async {
        opened.add(source);
        if (noteFailure case final failure?) throw failure;
        return noteFound;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [AppNavigator.routeObserver],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SizedBox.shrink(),
        ),
        onGenerateInitialRoutes: (_) => [
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('root')),
          ),
          MaterialPageRoute<void>(builder: (_) => page),
        ],
      ),
    );
    await tester.pump();
  }

  testWidgets('loading then data leaves the card\'s rect where it was', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester);
    final loading = robot.cardRect;
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(robot.byId(SemanticsIds.chartValues), findsNothing);

    chartBloc.show(readyOf(chart, year));
    await tester.pump();

    expect(robot.cardRect, loading);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('DECEMBER 2026'), findsOneWidget);
  });

  testWidgets('each chip sends its range and clears the read day', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    for (final (id, range) in [
      (SemanticsIds.chartRange1M, ChartRange.m1),
      (SemanticsIds.chartRange3M, ChartRange.m3),
      (SemanticsIds.chartRange6M, ChartRange.m6),
      (SemanticsIds.chartRangeAll, ChartRange.all),
      (SemanticsIds.chartRange1Y, ChartRange.y1),
    ]) {
      await robot.readAt(0.5);
      expect(robot.closeReading, findsOneWidget);

      await tester.tap(robot.chip(id));
      await flush(tester);

      expect(robot.closeReading, findsNothing, reason: '$range');
      expect(chartBloc.events.last, ChartRangeChanged(range));
    }
    expect(service.listed.single.range, ChartRange.y1);
  });

  testWidgets('every range chip is as wide as its target is tall', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));

    for (final id in [
      SemanticsIds.chartRange1M,
      SemanticsIds.chartRange3M,
      SemanticsIds.chartRange6M,
      SemanticsIds.chartRange1Y,
      SemanticsIds.chartRangeAll,
    ]) {
      final size = tester.getSize(robot.chip(id));
      expect(size.width, greaterThanOrEqualTo(48), reason: id);
      expect(size.height, greaterThanOrEqualTo(48), reason: id);
    }
  });

  testWidgets('the card keeps its rect while a day is read', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final atRest = robot.cardRect;

    await robot.readAt(0.4);

    expect(robot.closeReading, findsOneWidget);
    expect(robot.cardRect, atRest);
  });

  testWidgets('the facts stay four across in en at 1.0 and fold two by two '
      'in de at 1.3', (tester) async {
    await open(tester, state: readyOf(chart, year));
    expect(
      tester.getTopLeft(find.text('High')).dy,
      tester.getTopLeft(find.text('Change')).dy,
    );

    await open(
      tester,
      state: readyOf(chart, year),
      locale: const Locale('de'),
      scale: 1.3,
    );
    final change = tester.getTopLeft(find.text('Änderung'));
    expect(tester.getTopLeft(find.text('Tief')).dy, change.dy);
    expect(tester.getTopLeft(find.text('Hoch')).dy, greaterThan(change.dy));
    expect(tester.getTopLeft(find.text('Hoch')).dx, change.dx);
  });

  testWidgets('one value: every fact reads —', (tester) async {
    final one = chartDataOf([
      chartSeriesOf([chartToday - 3], [92.5]),
    ]);
    await open(tester, state: readyOf(chart, one));

    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('92.5'), findsWidgets);
  });

  group('the plot\'s messages', () {
    final empty = chartSeriesOf(const [], const []);

    final messages = [
      (
        'no notes',
        weightChart(noteIds: const []),
        ChartData.unread(
          chart: weightChart(noteIds: const []),
          today: chartToday,
        ),
        'No notes yet',
        'Add note',
      ),
      (
        'every note missing',
        chart,
        chartDataOf(
          [empty],
          notesRead: 0,
          notesLeftOut: const [
            (noteId: 'n1', title: '', problem: ChartNoteProblem.notFound),
          ],
        ),
        'Notes missing',
        'Edit chart',
      ),
      (
        'only values after today',
        chart,
        chartDataOf([empty], afterToday: const [3]),
        'No values yet',
        'Edit chart',
      ),
      (
        'no values yet',
        chart,
        chartDataOf([empty]),
        'No values yet',
        'Edit chart',
      ),
    ];

    for (final (what, shown, data, title, action) in messages) {
      testWidgets('$what: its words and a button that opens the setup', (
        tester,
      ) async {
        final robot = ChartPageRobot(tester);
        await open(tester, state: readyOf(shown, data), shown: shown);

        expect(find.text(title), findsWidgets);
        expect(find.text('—'), findsNWidgets(4));
        if (what == 'only values after today') {
          expect(
            find.text('Every value found is dated after today.'),
            findsOneWidget,
          );
        }
        final button = robot.byId(SemanticsIds.chartPlotAction);
        expect(
          find.descendant(of: button, matching: find.text(action)),
          findsOneWidget,
        );

        await tester.tap(button);
        await tester.pump();

        expect(flow.edited, hasLength(1));
      });
    }

    /// The message's own texts, each asked whether it was cut.
    void expectNothingCut(WidgetTester tester) {
      final texts = find.descendant(
        of: find.byType(SeriesPlotMessage),
        matching: find.byType(RichText),
      );
      expect(texts, findsAtLeastNWidgets(2));
      for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: paragraph.text.toPlainText(),
        );
      }
      expect(tester.takeException(), isNull);
    }

    for (final locale in const [Locale('de'), Locale('ro')]) {
      for (final (what, shown, data, _, _) in messages) {
        testWidgets('$what in ${locale.languageCode} at 200 %: no word of the '
            'message is cut', (tester) async {
          await open(
            tester,
            state: readyOf(shown, data),
            shown: shown,
            locale: locale,
            scale: 2.0,
          );

          expectNothingCut(tester);
        });
      }

      testWidgets('a failed read in ${locale.languageCode} at 200 %: no word '
          'of the message is cut', (tester) async {
        await open(
          tester,
          state: ChartFailed(chart: chart, range: chart.range, stamp: 1),
          locale: locale,
          scale: 2.0,
        );

        expectNothingCut(tester);
      });
    }

    testWidgets('nothing in the range: the plot says so, with no button', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      final old = chartDataOf([
        chartSeriesOf([chartToday - 400, chartToday - 399], [95, 94]),
      ]);
      await open(tester, state: readyOf(chart, old, range: ChartRange.m1));

      expect(find.text('No values in this range'), findsOneWidget);
      expect(robot.byId(SemanticsIds.chartPlotAction), findsNothing);
    });

    testWidgets('a failed read offers a retry that reads again', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      await open(
        tester,
        state: ChartFailed(chart: chart, range: chart.range, stamp: 1),
      );

      expect(find.text("Couldn't read the notes"), findsOneWidget);
      await tester.tap(robot.byId(SemanticsIds.chartPlotAction));
      await flush(tester);

      expect(chartBloc.events.last, const ChartOpened());
    });
  });

  testWidgets('a notice row per kind of problem, each opening the setup', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    final shown = weightChart(noteIds: const ['n1', 'n2', 'n3', 'n4']);
    final data = chartDataOf(
      [weightYear()],
      problems: const [CheckPatternProblem.tooSlow],
      notesLeftOut: const [
        (noteId: 'n2', title: '', problem: ChartNoteProblem.notFound),
        (noteId: 'n3', title: 'Shared', problem: ChartNoteProblem.fromPartner),
        (noteId: 'n4', title: 'Squats', problem: ChartNoteProblem.notAvailable),
      ],
    );
    await open(tester, state: readyOf(shown, data), shown: shown);

    expect(find.text('2 notes not found'), findsOneWidget);
    expect(find.text('"Squats" is not available yet'), findsOneWidget);
    expect(find.text('The pattern of "Weight" takes too long'), findsOneWidget);
    for (final id in [
      SemanticsIds.chartNoticeNotFound,
      SemanticsIds.chartNoticeNotAvailable,
      SemanticsIds.chartNoticePattern,
    ]) {
      await tester.tap(robot.byId(id));
      await tester.pump();
    }
    expect(flow.edited, hasLength(3));

    // Several unavailable notes are counted; a pattern's other problems
    // take the value sheet's words.
    chartBloc.show(
      readyOf(
        shown,
        chartDataOf(
          [weightYear()],
          problems: const [CheckPatternProblem.invalid],
          notesLeftOut: const [
            (noteId: 'n3', title: 'A', problem: ChartNoteProblem.notAvailable),
            (noteId: 'n4', title: 'B', problem: ChartNoteProblem.notAvailable),
          ],
        ),
        stamp: 2,
      ),
    );
    await tester.pump();
    expect(find.text('2 notes are not available yet'), findsOneWidget);
    expect(find.text('This pattern cannot be read'), findsOneWidget);
  });

  testWidgets('Values: newest first, by month with counts, built lazily', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final days = year.series.single.reading.data.days;
    final december = days.where((day) {
      final date = chartDateOfDay(day);
      return date.year == 2026 && date.month == DateTime.december;
    }).length;

    expect(find.text('DECEMBER 2026'), findsOneWidget);
    expect(find.text('$december VALUES'), findsOneWidget);
    final newest = robot.valueRow(days.last);
    final before = robot.valueRow(days[days.length - 2]);
    expect(newest, findsOneWidget);
    expect(
      tester.getTopLeft(before).dy,
      greaterThan(tester.getTopLeft(newest).dy),
    );
    expect(
      find.byType(FormPickerRow, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
    expect(days.length, greaterThan(300));
  });

  testWidgets('a row opens the note its value came from, handing over its '
      'line; a note gone says so', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final reading = year.series.single.reading;
    final last = reading.data.days.length - 1;

    await tester.tap(robot.valueRow(reading.data.days[last]));
    await tester.pump();
    expect(opened.single, reading.sources[last]);
    expect(opened.single.noteId, 'n1');

    noteFound = false;
    await tester.tap(robot.valueRow(reading.data.days[last]));
    await tester.pump();
    await tester.pump();
    expect(find.text('Note not found'), findsOneWidget);
  });

  testWidgets('a lookup that throws says the note was not found', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final reading = year.series.single.reading;
    noteFailure = StateError('database closed');

    await tester.tap(robot.valueRow(reading.data.days.last));
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Note not found'), findsOneWidget);
  });

  testWidgets('several series: the readout\'s cells, a facts block each and '
      'the Values caption', (tester) async {
    final robot = ChartPageRobot(tester);
    final shown = weightChart(
      name: 'Measurements',
      series: const [
        ChartSeries(name: 'Chest', key: 'chest'),
        ChartSeries(name: 'Waist', key: 'waist', colour: 1, goal: 80),
      ],
    );
    final data = chartDataOf([
      chartSeriesOf([chartToday - 2, chartToday], [108, 107.5]),
      chartSeriesOf([chartToday - 1, chartToday], [92, 91]),
    ]);
    await open(tester, state: readyOf(shown, data), shown: shown);

    expect(
      find.descendant(
        of: find.byType(SeriesReadout),
        matching: find.text('Chest'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Change '), findsNWidgets(2));
    expect(find.textContaining('To goal +'), findsNothing);
    expect(find.textContaining('To goal −11'), findsOneWidget);
    expect(find.text('Chest 108 · Waist —'), findsOneWidget);
    expect(find.text('Chest 107.5 · Waist 91'), findsOneWidget);

    await tester.tap(robot.valueRow(chartToday - 1));
    await tester.pump();
    expect(opened.single.noteId, 'n2');
  });

  testWidgets('delete asks first, and leaves once the store took it', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));

    Future<void> askDelete() async {
      await tester.tap(robot.byId(SemanticsIds.chartMore));
      await tester.pumpAndSettle();
      await tester.tap(robot.byId(SemanticsIds.chartDelete));
      await tester.pumpAndSettle();
      expect(find.text('Delete chart?'), findsOneWidget);
      expect(
        find.text('"Weight" is removed. Your notes stay as they are.'),
        findsOneWidget,
      );
    }

    await askDelete();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    expect(find.byType(ChartPage), findsOneWidget);

    await askDelete();
    await tester.tap(find.text('Delete').last);
    await tester.pump();
    await flush(tester);
    await tester.pumpAndSettle();

    expect(service.deleted, ['c1']);
    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('the page leaves when the store no longer lists its chart', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('a sheet open over the page leaves with it when the store '
      'drops the chart', (tester) async {
    await open(tester, state: readyOf(chart, year));
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.byType(Scaffold).last),
        builder: (_) => const Text('setup'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('setup'), findsOneWidget);

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.text('setup'), findsNothing);
    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page above it stays when the store drops the chart', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('note')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.text('note'), findsOneWidget);
    expect(find.byType(ChartPage), findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('a chart the store holds differently is redrawn as listed', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));
    final renamed = chart.copyWith(name: 'Body weight');

    service.relist([renamed]);
    await flush(tester);
    await flush(tester);

    expect(chartBloc.events.last, ChartRedefined(renamed));
    expect(find.byType(ChartPage), findsOneWidget);
  });

  testWidgets('an edit the store took redefines the chart', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final edited = chart.copyWith(name: 'Body weight');
    flow.answer = edited;

    await tester.tap(robot.byId(SemanticsIds.chartEdit));
    await flush(tester);

    expect(flow.edited.single, chart);
    expect(chartBloc.events.last, ChartRedefined(edited));
  });

  testWidgets('Edit starts from the store\'s copy, never an older one the '
      'page still draws', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final renamed = chart.copyWith(name: 'Body weight');
    service.relist([renamed]);
    await flush(tester);
    // The scripted bloc keeps drawing the old definition, as a real one does
    // until the redefinition is handled.
    expect(chartBloc.state.chart, chart);

    await tester.tap(robot.byId(SemanticsIds.chartEdit));
    await flush(tester);

    expect(flow.edited.single, renamed);
  });

  testWidgets('the page tells its bloc when it leaves the front and returns', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(false));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(true));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Text('above')),
    );
    await tester.pumpAndSettle();
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(false));

    navigator.pop();
    await tester.pumpAndSettle();
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(true));
    expect(chartBloc.events.whereType<ChartVisibilityChanged>(), hasLength(4));
  });

  testWidgets('German at 2.0 on 360 × 780 fits with no overflow', (
    tester,
  ) async {
    await open(
      tester,
      state: readyOf(chart, year),
      locale: const Locale('de'),
      scale: 2.0,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Diagramm bearbeiten'), findsNothing);
    expect(find.byTooltip('Diagramm bearbeiten'), findsOneWidget);
  });

  group('a page covered at birth', () {
    late _CountingReader reader;
    late ChartBloc real;

    setUp(() {
      reader = _CountingReader();
      real = ChartBloc(chart: chart, data: () => reader);
    });

    tearDown(() async {
      await real.close();
      await reader.dispose();
    });

    /// The chart's page and [above] pushed in one go, as a launch restore
    /// pushes `[chart, note]`: the page's first frame has the note on top.
    Future<NavigatorState> pushCovered(
      WidgetTester tester,
      Bloc<ChartEvent, ChartState> bloc, {
      bool covered = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver],
          home: const Scaffold(body: Text('root')),
        ),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => ChartPage.forTesting(
              chart: chart,
              chartBloc: bloc,
              chartsBloc: charts,
              flow: flow,
            ),
          ),
        ),
      );
      if (covered) {
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('note')),
            ),
          ),
        );
      }
      // Not settled: a chart that reads shows a spinner until it lands.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      return navigator;
    }

    testWidgets('it tells its bloc so before it opens the chart', (
      tester,
    ) async {
      await pushCovered(tester, chartBloc);

      expect(chartBloc.events, const [
        ChartVisibilityChanged(false),
        ChartOpened(),
      ]);
    });

    testWidgets('it reads nothing until the page above it pops', (
      tester,
    ) async {
      final navigator = await pushCovered(tester, real);

      expect(reader.reads, 0);
      expect(real.state, isA<ChartLoading>());

      reader.announce({'n1'});
      await flush(tester);
      expect(reader.reads, 0, reason: 'the note above is being typed');

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);

      expect(reader.reads, 1);
      expect(real.state, isA<ChartReady>());
    });

    testWidgets('a page opened on top reads once', (tester) async {
      await pushCovered(tester, real, covered: false);

      expect(reader.reads, 1);
      expect(real.state, isA<ChartReady>());
    });
  });
}

/// The reader, counting: how many reads the page's bloc asked for, and the
/// note changes it announces.
class _CountingReader implements ChartDataService {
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
  Future<List<ChartNoteEntry>> noteEntries(List<String> noteIds) =>
      throw UnsupportedError('the setup asks this, never the page');

  @override
  Future<ChartPreview> preview(ChartSeries series, NotesChartSource source) =>
      throw UnsupportedError('the setup asks this, never the page');

  @override
  void reset() {}
}
