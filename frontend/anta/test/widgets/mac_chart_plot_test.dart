import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/charts/chart_words.dart';
import 'package:anta/widgets/charts/series_plot.dart';
import 'package:anta/widgets/charts/series_plot_painters.dart';
import 'package:anta/widgets/charts/series_readout.dart';

import '../support/mac_layout_variant.dart';
import 'support/chart_page_robot.dart';
import 'support/layout_errors.dart';
import 'support/series_plot_robot.dart';

/// The chart's plot and readout on the Mac: a day read by the pointer, held by
/// a click, a drag or a key, with the goal beside it and nothing that moves
/// (`docs/macos-counters-charts-spec.md` §3; K1, K11, K23, K24 and K26 of
/// `docs/macos-counters-charts.md`).
void main() {
  final weight = SeriesPlotSeries(data: weightYear(), name: 'Weight', goal: 90);
  final noGoal = SeriesPlotSeries(data: weightYear(), name: 'Weight');
  final chest = SeriesPlotSeries(
    data: weightYear(from: 104.5, to: 101.2, last: 101, seed: 11, skip: 0.4),
    name: 'Chest',
    slot: 1,
  );
  final yearStart = chartRangeFirstDay(ChartRange.y1, chartToday)!;

  /// Five days, for what a key goes to.
  final days = [
    for (final ago in [20, 15, 10, 5, 0]) chartToday - ago,
  ];
  final few = SeriesPlotSeries(
    data: chartSeriesOf(days, [95, 94.5, 94, 93, 92.5]),
    name: 'Weight',
    goal: 90,
  );

  /// A year of [bucket]s whole at both ends, each with a value of its own
  /// length.
  ({SeriesPlotSeries series, int startDay, int endDay}) bucketed(
    ChartBucket bucket,
  ) {
    final window = chartWindowOf(
      ChartRange.y1,
      today: chartToday,
      bucket: bucket,
      weekStart: DateTime.monday,
    );
    final starts = <int>[
      if (bucket == ChartBucket.week)
        for (var day = window.firstDay; day <= window.lastDay; day += 7) day
      else
        for (
          var date = chartDateOfDay(window.firstDay);
          chartDayOfDate(date) <= window.lastDay;
          date = DateTime.utc(date.year, date.month + 1)
        )
          chartDayOfDate(date),
    ];
    const values = [95.0, 102.25, 8.5];
    return (
      series: SeriesPlotSeries(
        data: chartSeriesOf(starts, [
          for (var at = 0; at < starts.length; at++) values[at % values.length],
        ]),
        name: 'Weight',
        goal: 90,
      ),
      startDay: window.firstDay,
      endDay: window.lastDay,
    );
  }

  late ValueNotifier<int?> cursor;
  late SeriesPlotReading reading;

  setUpAll(() async {
    for (final language in ['en', 'de', 'ro']) {
      await initializeDateFormatting(language);
    }
  });

  setUp(() {
    cursor = ValueNotifier<int?>(null);
    reading = SeriesPlotReading(cursor);
    addTearDown(() {
      reading.dispose();
      cursor.dispose();
    });
  });

  Future<SeriesPlotRobot> pump(
    WidgetTester tester, {
    List<SeriesPlotSeries>? series,
    int? startDay,
    int? endDay,
    ChartKind kind = ChartKind.line,
    ChartBucket bucket = ChartBucket.day,
    SeriesPlotWords? words,
    double width = 740,
    double textScale = 1,
    Locale locale = const Locale('en'),
    bool dark = false,
    bool average = true,
    bool isSamePeriod = true,
    Widget? message,
    ValueChanged<int>? onStep,
  }) async {
    useMacLayout(tester, surface: Size(width, 800));
    await tester.pumpWidget(
      chartHarness(
        series: series ?? [weight],
        cursor: cursor,
        reading: reading,
        startDay: startDay ?? yearStart,
        endDay: endDay,
        kind: kind,
        bucket: bucket,
        words: words,
        average: average,
        textScale: textScale,
        locale: locale,
        dark: dark,
        message: message,
        isSamePeriod: isSamePeriod,
        onStep: onStep,
      ),
    );
    await tester.pump();
    return SeriesPlotRobot(tester);
  }

  /// [few] over the twenty days it has.
  Future<SeriesPlotRobot> pumpFew(
    WidgetTester tester, {
    ValueChanged<int>? onStep,
  }) => pump(tester, series: [few], startDay: days.first, onStep: onStep);

  /// The mouse, not over the plot yet.
  Future<TestGesture> mouseOf(WidgetTester tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 790));
    addTearDown(mouse.removePointer);
    return mouse;
  }

  Offset at(SeriesPlotRobot robot, double fraction) {
    final rect = robot.plotRect;
    return Offset(rect.left + rect.width * fraction, rect.center.dy);
  }

  Future<void> passOver(
    WidgetTester tester,
    TestGesture mouse,
    Offset to,
  ) async {
    await mouse.moveTo(to);
    await tester.pump();
  }

  Future<void> click(WidgetTester tester, TestGesture mouse, Offset to) async {
    await mouse.moveTo(to);
    await mouse.down(to);
    await mouse.up();
    await tester.pump();
  }

  /// A press at [from] that travels [by] in small steps before it ends.
  Future<void> travel(
    WidgetTester tester,
    TestGesture mouse,
    Offset from,
    double by,
  ) async {
    await mouse.moveTo(from);
    await mouse.down(from);
    for (var gone = 1.5; gone < by; gone += 1.5) {
      await mouse.moveTo(from + Offset(gone, 0));
    }
    await mouse.moveTo(from + Offset(by, 0));
    await mouse.up();
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  Future<void> tabTo(WidgetTester tester) =>
      press(tester, LogicalKeyboardKey.tab);

  String dateOf(int day) => DateFormat.yMMMd('en').format(chartDateOfDay(day));

  Finder inReadout(String text) => find.descendant(
    of: find.byKey(SeriesPlotRobot.readoutKey),
    matching: find.text(text),
  );

  Finder ring() => find.descendant(
    of: find.byKey(SeriesPlotRobot.plotKey),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.position == DecorationPosition.foreground &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).border != null,
    ),
  );

  group('the pointer', () {
    testWidgets('reads the day under it without a hold, and the latest as it '
        'leaves', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      expect(inReadout('Latest · ${dateOf(chartToday)}'), findsOneWidget);
      expect(inReadout('−2.5'), findsOneWidget);

      await passOver(tester, mouse, at(robot, 0.5));
      expect(reading.value, days[2]);
      expect(cursor.value, isNull);
      expect(inReadout('94'), findsOneWidget);
      expect(inReadout('−4'), findsOneWidget);
      expect(robot.closeButton, findsNothing);

      await passOver(tester, mouse, const Offset(1, 790));
      expect(reading.value, isNull);
      expect(inReadout('Latest · ${dateOf(chartToday)}'), findsOneWidget);
    });

    testWidgets('reads nothing where a scroll puts the plot under it, until it '
        'moves', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
      final onPlot = at(robot, 0.5);
      page.position.jumpTo(400);
      await tester.pump();
      await passOver(tester, mouse, onPlot);
      expect(reading.value, isNull);

      page.position.jumpTo(0);
      await tester.pump();
      await tester.pump();
      expect(robot.plotRect.contains(onPlot), isTrue);
      expect(reading.value, isNull);

      await passOver(tester, mouse, onPlot + const Offset(1, 0));
      expect(reading.value, days[2]);
    });

    testWidgets('holds the day it clicks, whatever it does after, and lets go '
        'of it with a second click there', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.5));
      expect(cursor.value, days[2]);
      expect(robot.closeButton, findsOneWidget);
      await passOver(tester, mouse, at(robot, 0.1));
      expect(reading.value, days[2]);
      expect(inReadout('94'), findsOneWidget);
      await passOver(tester, mouse, const Offset(1, 790));
      expect(reading.value, days[2]);

      await click(tester, mouse, at(robot, 0.25));
      expect(cursor.value, days[1]);
      await click(tester, mouse, at(robot, 0.25));
      expect(cursor.value, isNull);
      expect(robot.closeButton, findsNothing);
      expect(reading.value, days[1], reason: 'it is still over that day');
      await passOver(tester, mouse, const Offset(1, 790));
      expect(reading.value, isNull);
    });

    testWidgets('lets go with the close button', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.5));
      await click(tester, mouse, tester.getCenter(robot.closeButton));
      expect(reading.value, isNull);
      expect(inReadout('Latest · ${dateOf(chartToday)}'), findsOneWidget);
    });

    testWidgets('takes the day along as it drags and holds the last one', (
      tester,
    ) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await passOver(tester, mouse, at(robot, 0));
      await mouse.down(at(robot, 0));
      final seen = <int?>{};
      for (final part in [0.1, 0.3, 0.5, 0.75]) {
        await passOver(tester, mouse, at(robot, part));
        seen.add(reading.value);
      }
      await mouse.up();
      await tester.pump();
      expect(seen, hasLength(4));
      expect(cursor.value, days[3]);
      await passOver(tester, mouse, at(robot, 0.1));
      expect(reading.value, days[3]);
    });

    testWidgets('that travels less than 4 in a press clicks: the held day '
        'goes, and another is held', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.5));
      await travel(tester, mouse, at(robot, 0.5), 3);
      expect(cursor.value, isNull);
      expect(reading.value, days[2], reason: 'it is still over that day');
      await travel(tester, mouse, at(robot, 0.5), 3);
      expect(cursor.value, days[2]);
    });

    testWidgets('that travels further drags, and holds where it ends within '
        'one day\'s band and back where it began', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      final to = at(robot, 0.5);
      await click(tester, mouse, to);
      await travel(tester, mouse, to - const Offset(30, 0), 60);
      expect(cursor.value, days[2]);

      await mouse.down(to);
      await mouse.moveBy(const Offset(60, 0));
      await mouse.moveBy(const Offset(-60, 0));
      await mouse.up();
      await tester.pump();
      expect(cursor.value, days[2]);
    });

    testWidgets('reads the day it rests on once a drag is let go of, and none '
        'where the drag ended off the plot', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      Future<void> drag(Offset to) async {
        await passOver(tester, mouse, at(robot, 0.1));
        await mouse.down(at(robot, 0.1));
        await passOver(tester, mouse, at(robot, 0.3));
        await passOver(tester, mouse, to);
        await mouse.up();
        await tester.pump();
      }

      await drag(at(robot, 0.75));
      await press(tester, LogicalKeyboardKey.escape);
      expect(cursor.value, isNull);
      expect(reading.value, days[3]);
      expect(inReadout('93'), findsOneWidget);
      expect(robot.closeButton, findsNothing);

      await drag(at(robot, 0.5) + const Offset(0, 300));
      expect(cursor.value, days[2]);
      await press(tester, LogicalKeyboardKey.escape);
      expect(reading.value, isNull);
    });

    testWidgets('lets go with Esc after a click, without a ring', (
      tester,
    ) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.5));
      expect(ring(), findsNothing);
      await passOver(tester, mouse, const Offset(1, 790));
      await press(tester, LogicalKeyboardKey.escape);
      expect(reading.value, isNull);
      await click(tester, mouse, at(robot, 0.5));
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursor.value, days[3]);
      expect(ring(), findsOneWidget, reason: 'the keys drive it now');
    });

    testWidgets('by two fingers on a trackpad reads nothing: up and down the '
        'page scrolls, sideways nothing does', (tester) async {
      final robot = await pumpFew(tester);
      final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
      for (final way in const [Offset(-20, 0), Offset(0, -20)]) {
        final fingers = await tester.createGesture(
          kind: PointerDeviceKind.trackpad,
        );
        await fingers.panZoomStart(at(robot, 0.5));
        for (var i = 1; i <= 5; i++) {
          await fingers.panZoomUpdate(at(robot, 0.5), pan: way * i.toDouble());
          await tester.pump();
        }
        await fingers.panZoomEnd();
        await tester.pumpAndSettle();
        expect(reading.value, isNull);
        expect(page.position.pixels, way.dy == 0 ? 0 : greaterThan(50));
      }
    });
  });

  group('the keys', () {
    testWidgets('stop at the plot once, with a ring, and hold the day they go '
        'to', (tester) async {
      await pumpFew(tester);
      await tabTo(tester);
      expect(ring(), findsOneWidget);
      expect(cursor.value, isNull);
      for (final (key, day) in [
        (LogicalKeyboardKey.arrowLeft, days[3]),
        (LogicalKeyboardKey.arrowLeft, days[2]),
        (LogicalKeyboardKey.arrowRight, days[3]),
        (LogicalKeyboardKey.home, days[0]),
        (LogicalKeyboardKey.arrowLeft, days[0]),
        (LogicalKeyboardKey.end, days[4]),
        (LogicalKeyboardKey.arrowRight, days[4]),
      ]) {
        await press(tester, key);
        expect(cursor.value, day, reason: key.keyLabel);
      }
      await press(tester, LogicalKeyboardKey.escape);
      expect(reading.value, isNull);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursor.value, days[4], reason: 'from the latest, which is last');
    });

    testWidgets('go on from the day under the pointer', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await tabTo(tester);
      await passOver(tester, mouse, at(robot, 0.5));
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(cursor.value, days[1]);
    });

    testWidgets('leave Esc to others while nothing is held, and every key with '
        'a modifier', (tester) async {
      final others = <LogicalKeyboardKey>[];
      bool hear(KeyEvent event) {
        if (event is KeyDownEvent) others.add(event.logicalKey);
        return false;
      }

      KeyEventResult late(KeyEvent event) {
        hear(event);
        return KeyEventResult.ignored;
      }

      FocusManager.instance.addLateKeyEventHandler(late);
      addTearDown(() => FocusManager.instance.removeLateKeyEventHandler(late));
      final steps = <int>[];
      await pumpFew(tester, onStep: steps.add);
      await tabTo(tester);
      others.clear();
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.escape);
      expect(others, isEmpty);
      await press(tester, LogicalKeyboardKey.escape);
      expect(others, [LogicalKeyboardKey.escape]);

      for (final held in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.shiftLeft,
      ]) {
        await tester.sendKeyDownEvent(held);
        await press(tester, LogicalKeyboardKey.home);
        await press(tester, LogicalKeyboardKey.pageUp);
        await tester.sendKeyUpEvent(held);
      }
      expect(cursor.value, isNull);
      expect(steps, isEmpty);
    });

    testWidgets('Page Up and Page Down step the period, once a press, and the '
        'page stays where it is', (tester) async {
      final steps = <int>[];
      await pumpFew(tester, onStep: steps.add);
      final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
      await tabTo(tester);
      await press(tester, LogicalKeyboardKey.pageUp);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.pageDown);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.pageDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(steps, [-1, 1]);
      expect(page.position.pixels, 0);
    });

    testWidgets(
      'stay on the plot while it has a message in place of its lines, and '
      'read nothing behind it',
      (tester) async {
        final steps = <int>[];
        await pumpFew(tester, onStep: steps.add);
        await tabTo(tester);
        await pump(
          tester,
          series: [few],
          startDay: days.first,
          message: const SeriesPlotMessage(title: 'No values'),
          onStep: steps.add,
        );
        expect(ring(), findsOneWidget);
        await press(tester, LogicalKeyboardKey.home);
        expect(cursor.value, isNull);
        await press(tester, LogicalKeyboardKey.pageUp);
        expect(steps, [-1]);
      },
    );

    testWidgets(
      'of the days stay on a plot without a value, which Page Up then '
      'steps out of',
      (tester) async {
        final steps = <int>[];
        for (final (startDay, endDay, message) in [
          (days.first - 30, days.first - 1, null),
          (days.first, chartToday, const SeriesPlotMessage(title: 'No values')),
        ]) {
          await pump(
            tester,
            series: [few],
            startDay: startDay,
            endDay: endDay,
            message: message,
            onStep: steps.add,
          );
          await tabTo(tester);
          expect(ring(), findsOneWidget);
          for (final key in [
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.home,
            LogicalKeyboardKey.end,
          ]) {
            expect(
              await tester.sendKeyEvent(key),
              isTrue,
              reason: '${key.keyLabel} is the plot\'s',
            );
            await tester.pump();
            expect(ring(), findsOneWidget, reason: key.keyLabel);
          }
          expect(cursor.value, isNull);
          steps.clear();
          await press(tester, LogicalKeyboardKey.pageUp);
          expect(steps, [-1]);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );

    testWidgets('go from bucket to bucket, each by its name', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final mouse = await mouseOf(tester);
      for (final (bucket, kind) in [
        (ChartBucket.week, ChartKind.line),
        (ChartBucket.month, ChartKind.bar),
      ]) {
        final (:series, :startDay, :endDay) = bucketed(bucket);
        final robot = await pump(
          tester,
          series: [series],
          startDay: startDay,
          endDay: endDay,
          kind: kind,
          bucket: bucket,
          average: false,
          words: chartWordsOf(l10n, bucket: bucket, today: chartToday),
        );
        final starts = series.data.days;
        await passOver(tester, mouse, at(robot, 0.5));
        final passed = starts.indexOf(reading.value!);
        expect(passed, inExclusiveRange(1, starts.length - 2));
        await click(tester, mouse, at(robot, 0.5));
        for (final (key, day) in [
          (LogicalKeyboardKey.arrowLeft, starts[passed - 1]),
          (LogicalKeyboardKey.home, starts.first),
          (LogicalKeyboardKey.arrowRight, starts[1]),
          (LogicalKeyboardKey.end, starts.last),
        ]) {
          await press(tester, key);
          expect(cursor.value, day, reason: key.keyLabel);
          expect(
            inReadout(
              chartBucketName(
                l10n,
                day,
                bucket,
                today: chartToday,
                weekStart: DateTime.monday,
              ),
            ),
            findsOneWidget,
          );
        }
        cursor.value = null;
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('go over a gap, in which the pointer reads the day nearest to '
        'it', (tester) async {
      final robot = await pump(tester);
      final mouse = await mouseOf(tester);
      final all = weight.data.days;
      final at = [
        for (var i = 1; i < all.length; i++)
          if (all[i] - all[i - 1] > 10) i,
      ].first;
      final (before, after) = (all[at - 1], all[at]);
      final plot = robot.plotRect;
      final painter =
          tester.widget<CustomPaint>(robot.plotLayer).painter!
              as SeriesPlotPainter;
      Offset over(int day) =>
          Offset(plot.left + painter.geometry.xOf(day), plot.center.dy);

      await passOver(tester, mouse, over(after - 2));
      expect(reading.value, after);
      await passOver(tester, mouse, over(before + 2));
      expect(reading.value, before);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursor.value, isNull, reason: 'the plot has no keys yet');
      await click(tester, mouse, over(before + 2));
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursor.value, after);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(cursor.value, before);
    });

    testWidgets('have one day to hold in a period of one', (tester) async {
      final robot = await pump(tester, series: [few], startDay: chartToday);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.2));
      expect(cursor.value, chartToday);
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.end,
      ]) {
        await press(tester, key);
        expect(cursor.value, chartToday, reason: key.keyLabel);
      }
      await click(tester, mouse, at(robot, 0.9));
      expect(cursor.value, isNull);
    });

    testWidgets('go on from the latest measured day to those after it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        series: [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [...days, chartToday + 5],
              [95, 94.5, 94, 93, 92.5, 91],
              laterFrom: days.length,
            ),
            name: 'Weight',
          ),
        ],
        startDay: days.first,
        endDay: chartToday + 5,
      );
      await tabTo(tester);
      await press(tester, LogicalKeyboardKey.end);
      expect(cursor.value, chartToday);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(cursor.value, chartToday + 5);
      await press(tester, LogicalKeyboardKey.escape);
      tester.semantics.increase(find.semantics.byLabel('chart'));
      await tester.pump();
      expect(cursor.value, chartToday + 5);
      handle.dispose();
    });
  });

  group('a held day', () {
    testWidgets('stays as the window takes another size', (tester) async {
      final robot = await pump(tester);
      final mouse = await mouseOf(tester);
      await click(tester, mouse, at(robot, 0.5));
      final day = cursor.value;
      tester.view.physicalSize = const Size(400, 800);
      await tester.pump();
      await tester.pump();
      expect(day, isNotNull);
      expect(cursor.value, day);
    });

    testWidgets('stays when the chart has read its notes again, while it has a '
        'value', (tester) async {
      SeriesPlotSeries readAgain(List<int> days) => SeriesPlotSeries(
        data: chartSeriesOf(days, [for (final _ in days) 93]),
        name: 'Weight',
      );
      await pumpFew(tester);
      await tabTo(tester);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(cursor.value, days[3]);

      await pump(
        tester,
        series: [readAgain(days.sublist(2))],
        startDay: days.first,
      );
      await tester.pump();
      expect(cursor.value, days[3]);

      await pump(
        tester,
        series: [
          readAgain([days[2], days[4]]),
        ],
        startDay: days.first,
      );
      await tester.pump();
      expect(cursor.value, isNull);
    });

    testWidgets('is not what another period leaves under the pointer', (
      tester,
    ) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await passOver(tester, mouse, at(robot, 0.75));
      expect(reading.value, days[3]);
      await pump(tester, series: [few], startDay: days[1], isSamePeriod: false);
      expect(reading.value, isNull);
    });
  });

  group('the readout', () {
    /// Where everything of the card stands that a reading could move: its boxes,
    /// and where each text of the readout begins, or ends where it is set to
    /// its end — the value, the goal's number, the caption and the goal's words,
    /// or every series' own.
    List<Object> places(WidgetTester tester, SeriesPlotRobot robot) => [
      robot.plotRect,
      tester.getRect(robot.plot),
      tester.getRect(robot.readout),
      for (final text
          in find
              .descendant(of: robot.readout, matching: find.byType(Text))
              .evaluate())
        if (text.renderObject! as RenderBox case final box)
          box.localToGlobal(
            (text.widget as Text).textAlign == TextAlign.end
                ? box.size.topRight(Offset.zero)
                : Offset.zero,
          ),
    ];

    /// Passes over three days, and holds and lets go of each, by the mouse
    /// alone.
    Future<void> expectStill(
      WidgetTester tester,
      TestGesture mouse,
      SeriesPlotRobot robot,
      String reason,
    ) async {
      final rest = places(tester, robot);
      final closes = <Offset>{};
      final seen = <int?>{};
      for (final part in [0.8, 0.4, 1.0]) {
        final to = at(robot, part) - const Offset(1, 0);
        await passOver(tester, mouse, to);
        seen.add(reading.value);
        expect(reading.isHeld, isFalse);
        expect(places(tester, robot), rest, reason: reason);
        expect(robot.closeButton, findsNothing);
        await click(tester, mouse, to);
        expect(reading.isHeld, isTrue);
        expect(places(tester, robot), rest, reason: reason);
        closes.add(tester.getCenter(robot.closeButton));
        await click(tester, mouse, to);
      }
      expect(seen, hasLength(3), reason: reason);
      expect(closes, hasLength(1), reason: reason);
    }

    for (final width in [400.0, 740.0]) {
      for (final textScale in [0.85, 1.0, 1.3, 2.0]) {
        testWidgets('moves nothing at $textScale in ${width.toInt()}, at rest, '
            'read and held', (tester) async {
          final mouse = await mouseOf(tester);
          for (final (locale, series, average) in [
            ('en', [weight], true),
            ('de', [weight], true),
            ('ro', [weight], false),
            ('de', [noGoal], true),
            ('ro', [weight, chest], true),
          ]) {
            final errors = await layoutErrorsDuring(() async {
              final robot = await pump(
                tester,
                series: series,
                width: width,
                textScale: textScale,
                locale: Locale(locale),
                average: average,
                dark: locale == 'de',
              );
              await expectStill(
                tester,
                mouse,
                robot,
                '$locale, ${series.length}',
              );
            });
            expect(errors, isEmpty);
            await tester.pumpWidget(const SizedBox.shrink());
          }
        });

        testWidgets(
          'moves nothing at $textScale in ${width.toInt()} over weeks, '
          'months and bars',
          (tester) async {
            final mouse = await mouseOf(tester);
            for (final (locale, bucket, kind) in [
              ('de', ChartBucket.week, ChartKind.line),
              ('ro', ChartBucket.month, ChartKind.bar),
              ('en', ChartBucket.week, ChartKind.bar),
            ]) {
              final (:series, :startDay, :endDay) = bucketed(bucket);
              final errors = await layoutErrorsDuring(() async {
                final robot = await pump(
                  tester,
                  series: [series],
                  startDay: startDay,
                  endDay: endDay,
                  kind: kind,
                  bucket: bucket,
                  average: false,
                  words: chartWordsOf(
                    lookupAppLocalizations(Locale(locale)),
                    bucket: bucket,
                    today: chartToday,
                  ),
                  width: width,
                  textScale: textScale,
                  locale: Locale(locale),
                );
                await expectStill(
                  tester,
                  mouse,
                  robot,
                  '$locale, ${bucket.name}',
                );
              });
              expect(errors, isEmpty);
              await tester.pumpWidget(const SizedBox.shrink());
            }
          },
        );
      }
    }

    testWidgets('cuts no week\'s name, a New Year one included', (
      tester,
    ) async {
      final (:series, :startDay, :endDay) = bucketed(ChartBucket.week);
      for (var width = 320.0; width <= 740; width += 30) {
        await pump(
          tester,
          series: [series],
          startDay: startDay,
          endDay: endDay,
          bucket: ChartBucket.week,
          average: false,
          words: chartWordsOf(
            lookupAppLocalizations(const Locale('en')),
            bucket: ChartBucket.week,
            today: chartToday,
          ),
          width: width,
        );
        for (final week in series.data.days) {
          reading.passing = week;
          await tester.pump();
          for (final text in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byKey(SeriesPlotRobot.readoutKey),
              matching: find.byType(RichText),
            ),
          )) {
            expect(text.didExceedMaxLines, isFalse, reason: '$width, $week');
          }
        }
        reading.passing = null;
      }
    });

    testWidgets('is as high before its chart was read', (tester) async {
      for (final textScale in [1.0, 2.0]) {
        final unread = SeriesPlotSeries(
          data: chartSeriesOf(const [], const []),
          name: 'Weight',
          goal: 90,
        );
        final heights = <double>[];
        for (final one in [unread, weight]) {
          final robot = await pump(
            tester,
            series: [one],
            width: 400,
            textScale: textScale,
          );
          heights.add(tester.getSize(robot.readout).height);
        }
        expect(heights.first, heights.last, reason: '$textScale');
      }
    });

    testWidgets('keeps the goal for the day, with the close button 8 before '
        'its block', (tester) async {
      final robot = await pumpFew(tester);
      cursor.value = days[0];
      await tester.pump();
      expect(inReadout('−5'), findsOneWidget);
      final goal = tester.getRect(inReadout('to goal 90'));
      final close = tester.getRect(robot.closeButton);
      expect(close.size, const Size.square(28));
      expect(
        goal.left - close.right,
        inInclusiveRange(
          ChartMetrics.readoutCloseGap,
          ChartMetrics.readoutCloseGap + 1,
        ),
      );
      expect(
        tester.getRect(inReadout('−5')).right,
        moreOrLessEquals(goal.right, epsilon: 1),
      );
    });

    testWidgets('leaves the value its room where the goal has long words', (
      tester,
    ) async {
      final far = SeriesPlotSeries(
        data: chartSeriesOf(days, [102.5, 103, 104, 103, 102.5]),
        name: 'Weight',
        goal: 1000,
      );
      await pump(tester, series: [far], startDay: days.first, width: 400);
      final value = tester.renderObject<RenderBox>(inReadout('102.5'));
      expect(
        value.size.width,
        greaterThanOrEqualTo(value.getMaxIntrinsicWidth(double.infinity)),
      );
    });

    testWidgets('has the close button at the end without a goal', (
      tester,
    ) async {
      final robot = await pump(tester, series: [noGoal]);
      cursor.value = chartToday;
      await tester.pump();
      expect(
        tester.getRect(robot.closeButton).right,
        tester.getRect(robot.readout).right -
            ChartMetrics.cardPaddingHorizontal,
      );
    });

    testWidgets('says the trend after the date where both fit beside the goal, '
        'on every day alike, and drops it first', (tester) async {
      Future<Set<bool>> trends(double width, double textScale) async {
        await pump(tester, width: width, textScale: textScale);
        final said = <bool>{};
        final days = weight.data.days;
        for (final part in [1, 2, 3, 4]) {
          final day = days[days.length * part ~/ 4 - 1];
          reading.passing = day;
          await tester.pump();
          final date = dateOf(day);
          expect(
            find.descendant(
              of: find.byKey(SeriesPlotRobot.readoutKey),
              matching: find.textContaining(date),
            ),
            findsOneWidget,
          );
          said.add(inReadout(date).evaluate().isEmpty);
        }
        reading.passing = null;
        return said;
      }

      // The test's font is a box as wide as it is high.
      expect(await trends(740, 1), {true});
      expect(await trends(480, 1), {false});
      // On a line of its own the trend would fit, and the goal has the next.
      expect(await trends(400, 1), {false});
      expect(await trends(400, 2), {false});
    });

    testWidgets('gives the goal\'s words a line of their own in every state '
        'where they do not fit beside the date', (tester) async {
      await pump(tester, width: 400, textScale: 2);
      final tops = <double>{};
      for (final day in [null, chartToday - 75]) {
        for (final isHeld in [false, true]) {
          reading.passing = day;
          cursor.value = isHeld ? day : null;
          await tester.pump();
          final date = day == null
              ? 'Latest · ${dateOf(chartToday)}'
              : dateOf(day);
          final goal = tester.getRect(inReadout('to goal 90'));
          expect(
            goal.top,
            greaterThanOrEqualTo(tester.getRect(inReadout(date)).bottom),
          );
          tops.add(goal.top);
        }
      }
      expect(tops, hasLength(1));
    });

    testWidgets('lays out no text again from one day to the next', (
      tester,
    ) async {
      final robot = await pump(tester);
      final mouse = await mouseOf(tester);
      await passOver(tester, mouse, at(robot, 0.1));
      final measured = SeriesReadout.layouts;
      final seen = <int?>{};
      for (var part = 0.2; part < 0.9; part += 0.1) {
        await passOver(tester, mouse, at(robot, part));
        seen.add(reading.value);
      }
      expect(seen.length, greaterThan(5));
      expect(SeriesReadout.layouts, measured);
    });
  });

  group('a screen reader', () {
    SemanticsNode plotNode(WidgetTester tester) =>
        tester.getSemantics(find.bySemanticsIdentifier(SemanticsIds.chartPlot));

    testWidgets('has the plot as a slider over the days', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpFew(tester);
      var node = plotNode(tester).getSemanticsData();
      expect(node.label, 'chart');
      expect(node.flagsCollection.isSlider, isTrue);
      final latest = dateOf(chartToday);
      expect(node.value, '92.5, Latest · $latest, −2.5 to goal 90');
      expect(
        node.decreasedValue,
        '93, ${dateOf(days[3])} · trend 93.5, −3 to goal 90',
      );

      tester.semantics.decrease(find.semantics.byLabel('chart'));
      await tester.pump();
      expect(cursor.value, days[3]);
      node = plotNode(tester).getSemanticsData();
      expect(node.value, '93, ${dateOf(days[3])} · trend 93.5, −3 to goal 90');
      expect(node.hasAction(SemanticsAction.increase), isTrue);
      expect(tester.takeAnnouncements(), isEmpty, reason: 'it says the value');
      handle.dispose();
    });

    testWidgets('hears once of a day that is held, never of one that is '
        'passed', (tester) async {
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      List<String> told() => [
        for (final one in tester.takeAnnouncements()) one.message,
      ];
      await passOver(tester, mouse, at(robot, 0.5));
      await passOver(tester, mouse, at(robot, 0.75));
      expect(told(), isEmpty);
      await click(tester, mouse, at(robot, 0.5));
      expect(told(), ['94, ${dateOf(days[2])} · trend 94.3, −4 to goal 90']);

      await mouse.down(at(robot, 0.5));
      for (final part in [0.6, 0.75, 0.25]) {
        await passOver(tester, mouse, at(robot, part));
      }
      expect(told(), isEmpty);
      await mouse.up();
      expect(told(), [
        '94.5, ${dateOf(days[1])} · trend 94.8, −4.5 to goal 90',
      ]);

      // A key that repeats tells of the day it ends on.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      expect(told(), hasLength(1));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      expect(told(), isEmpty);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      expect(told(), [
        '92.5, ${dateOf(days[4])} · trend 92.8, −2.5 to goal 90',
      ]);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(told(), hasLength(1));
    });

    testWidgets('steps on from the day under the pointer, as the keys do', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final robot = await pumpFew(tester);
      final mouse = await mouseOf(tester);
      await passOver(tester, mouse, at(robot, 0.5));
      final node = plotNode(tester).getSemanticsData();
      expect(
        node.value,
        contains('Latest'),
        reason: 'a passed day is not said',
      );
      expect(node.decreasedValue, contains(dateOf(days[1])));
      expect(node.increasedValue, contains(dateOf(days[3])));
      tester.semantics.decrease(find.semantics.byLabel('chart'));
      await tester.pump();
      expect(cursor.value, days[1]);
      handle.dispose();
    });

    testWidgets('can step onto the one value that is still to come', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        series: [
          SeriesPlotSeries(
            data: chartSeriesOf([chartToday + 3], [92.5], laterFrom: 0),
            name: 'Weight',
          ),
        ],
        startDay: chartToday - 10,
        endDay: chartToday + 10,
      );
      final node = plotNode(tester).getSemanticsData();
      expect(node.flagsCollection.isSlider, isTrue);
      expect(node.value, isEmpty);
      tester.semantics.increase(find.semantics.byLabel('chart'));
      await tester.pump();
      expect(cursor.value, chartToday + 3);
      expect(
        plotNode(tester).getSemanticsData().value,
        '92.5, ${dateOf(chartToday + 3)}',
      );
      handle.dispose();
    });

    testWidgets(
      'is told the caption of a day, with the trend where the caption '
      'has one',
      (tester) async {
        await pumpFew(tester);
        final alone = SeriesPlotSeries(
          data: chartSeriesOf(
            [
              days.first,
              for (final ago in [3, 2, 1, 0]) chartToday - ago,
            ],
            [95, 93, 93, 92.5, 92.5],
          ),
          name: 'Weight',
        );
        for (final (series, average, trend) in [
          (few, true, true),
          (few, false, false),
          (alone, true, false),
        ]) {
          await pump(
            tester,
            series: [series],
            startDay: days.first,
            average: average,
          );
          cursor.value = days.first;
          await tester.pump();
          final caption = tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(SeriesPlotRobot.readoutKey),
                  matching: find.textContaining(dateOf(days.first)),
                ),
              )
              .data!;
          expect(caption.contains('trend'), trend);
          final said = SeriesReadout.sentenceOf(
            [series],
            days.first,
            startDay: days.first,
            endDay: chartToday,
            words: chartWords(),
            average: average,
          );
          expect(said, startsWith('95, $caption'));
          expect(said!.contains('trend'), trend);
          cursor.value = null;
        }
      },
    );

    testWidgets('has several values by their names', (tester) async {
      expect(
        SeriesReadout.sentenceOf(
          [few, SeriesPlotSeries(data: few.data, name: 'Waist')],
          null,
          startDay: days.first,
          endDay: chartToday,
          words: chartWords(),
          average: true,
        ),
        'Latest, Weight 92.5, Waist 92.5',
      );
      expect(
        SeriesReadout.sentenceOf(
          [few],
          days[0] + 1,
          startDay: days.first,
          endDay: chartToday,
          words: chartWords(),
          average: true,
        ),
        isNull,
      );
    });
  });

  group('the chart\'s page', () {
    late FakeChartService service;
    late ChartsBloc charts;
    late FakeChartBloc bloc;
    late FakeChartBloc severalBloc;
    final weighed = weightChart();
    final measured = measurementsChart();

    // Longer than the window, so that Previous has somewhere to go.
    ChartReady weightReady({
      double last = 92.5,
      ChartRange? range,
      ChartSpan? span,
      int? without,
    }) {
      var data = weightYear(last: last, daysBack: 500);
      if (without != null) {
        final kept = [
          for (final (at, day) in data.days.indexed)
            if (day != without) at,
        ];
        data = chartSeriesOf(
          [for (final at in kept) data.days[at]],
          [for (final at in kept) data.values[at]],
        );
      }
      return readyOf(weighed, chartDataOf([data]), range: range, span: span);
    }

    // On the real zone, where a bloc hears and ends (chart_page_test).
    setUp(() async {
      bloc = FakeChartBloc(weightReady());
      severalBloc = FakeChartBloc(readyOf(measured, measurementsYear()));
      service = FakeChartService([weighed, measured]);
      charts = ChartsBloc(service: service, resolve: () => service)
        ..add(const ChartsOpened());
      await pumpEventQueue();
    });

    tearDown(() async {
      await bloc.close();
      await severalBloc.close();
      await charts.close();
      await service.dispose();
    });

    Future<ChartPageRobot> pumpPage(
      WidgetTester tester, {
      double width = 740,
      bool isMac = true,
      bool isSeveral = false,
    }) async {
      if (isMac) useMacLayout(tester, surface: Size(width, 1000));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver],
          home: ChartPage.forTesting(
            chart: isSeveral ? measured : weighed,
            chartBloc: isSeveral ? severalBloc : bloc,
            chartsBloc: charts,
            flow: FakeChartSetupFlow(),
          ),
        ),
      );
      await tester.pump();
      return ChartPageRobot(tester);
    }

    testWidgets('steps by Page Up and Page Down as its arrows do', (
      tester,
    ) async {
      final robot = await pumpPage(tester);
      await robot.readAt(0.5);
      await press(tester, LogicalKeyboardKey.pageDown);
      await tester.runAsync(pumpEventQueue);
      expect(
        bloc.events.whereType<ChartRangeChanged>(),
        isEmpty,
        reason: 'it ends today',
      );
      expect(robot.closeReading, findsOneWidget);
      await press(tester, LogicalKeyboardKey.pageUp);
      await tester.runAsync(pumpEventQueue);
      expect(
        bloc.events.whereType<ChartRangeChanged>().single.range,
        ChartRange.custom,
      );
      expect(robot.closeReading, findsNothing, reason: 'a period lets go');
    });

    testWidgets('keeps a held day as it reads its notes again, and not for '
        'another range', (tester) async {
      final robot = await pumpPage(tester);
      await robot.readAt(0.9);
      expect(robot.closeReading, findsOneWidget);
      for (final (ready, stays) in [
        (weightReady(last: 91), true),
        (weightReady(last: 91, range: ChartRange.m3), false),
      ]) {
        bloc.show(ready);
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
        await tester.pump();
        expect(
          tester.widget<SeriesPlot>(find.byType(SeriesPlot)).series.single.data,
          same(ready.data.series.single.reading.data),
        );
        expect(robot.closeReading, stays ? findsOneWidget : findsNothing);
      }
    });

    testWidgets(
      'names no day of the period that has gone in the first frame of '
      'the next, nor one a re-read took away',
      (tester) async {
        final robot = await pumpPage(tester);
        final mouse = await mouseOf(tester);
        final plot = tester.getRect(robot.plotLayer);
        Finder said(String text) => find.descendant(
          of: find.byType(SeriesReadout),
          matching: find.textContaining(text),
        );
        await click(tester, mouse, plot.center);
        final reading = tester
            .widget<SeriesPlot>(find.byType(SeriesPlot))
            .reading!;
        final day = reading.held.value!;
        expect(said(dateOf(day)), findsOneWidget);

        // One frame, the first that has the new state.
        Future<void> showInOneFrame(ChartReady ready) async {
          bloc.show(ready);
          await tester.runAsync(pumpEventQueue);
          await tester.pump();
        }

        await showInOneFrame(weightReady(without: day));
        expect(said(dateOf(day)), findsNothing);
        expect(said('—'), findsNothing);
        expect(robot.closeReading, findsNothing);

        await click(tester, mouse, plot.center);
        final held = reading.held.value!;
        await press(tester, LogicalKeyboardKey.pageUp);
        expect(reading.value, held, reason: 'the pointer rests on it');
        await showInOneFrame(
          weightReady(
            span: chartWindowOf(ChartRange.y1, today: chartToday).stepped(-1),
          ),
        );
        expect(said(dateOf(held)), findsNothing);
        expect(said('Latest'), findsOneWidget);

        // A day both periods have: another one is under the pointer now.
        await showInOneFrame(weightReady());
        await passOver(tester, mouse, plot.centerRight - const Offset(90, 0));
        final passed = reading.value!;
        expect(chartToday - passed, lessThan(150));
        expect(said(dateOf(passed)), findsOneWidget);
        await showInOneFrame(weightReady(range: ChartRange.m6));
        expect(said(dateOf(passed)), findsNothing);
      },
    );

    testWidgets('keeps its numbers near their names in a wide window, and its '
        'plot as wide as the card', (tester) async {
      for (final (isSeveral, most) in [
        (false, ChartMetrics.readMaxWidth),
        (true, ChartMetrics.factTableMaxWidth),
      ]) {
        final robot = await pumpPage(tester, width: 1500, isSeveral: isSeveral);
        final card = robot.cardRect;
        final start = card.left + ChartMetrics.cardPaddingHorizontal;
        final end = tester
            .getRect(
              find
                  .descendant(
                    of: find.byType(ChartPage),
                    matching: find.text('Average'),
                  )
                  .last,
            )
            .right;
        expect(end, lessThanOrEqualTo(start + most));
        expect(end, greaterThan(start + most * 0.7));
        final readout = tester.getRect(find.byType(SeriesReadout));
        expect(readout.left, card.left);
        expect(
          readout.width,
          ChartMetrics.readMaxWidth + 2 * ChartMetrics.cardPaddingHorizontal,
        );
        expect(
          tester.getRect(find.byType(SeriesPlot)).right,
          card.right - ChartMetrics.cardPaddingHorizontal,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('off the Mac reads nothing as a pointer passes, and a second '
        'press leaves the day', (tester) async {
      final robot = await pumpPage(tester, isMac: false);
      final mouse = await mouseOf(tester);
      final plot = tester.getRect(robot.plotLayer);
      expect(plot.height, closeTo(200, 1e-6));
      await passOver(tester, mouse, plot.center);
      expect(find.textContaining('Latest'), findsOneWidget);
      await robot.readAt(0.5);
      await robot.readAt(0.5);
      expect(robot.closeReading, findsOneWidget);
    });
  });
}
