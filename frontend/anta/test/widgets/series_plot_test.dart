import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show GestureSettings;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/charts/computed_line_sample.dart';
import 'package:anta/widgets/charts/series_plot.dart';
import 'package:anta/widgets/charts/series_plot_geometry.dart';
import 'package:anta/widgets/charts/series_plot_painters.dart';
import 'package:anta/widgets/charts/series_readout.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/series_plot_robot.dart';

/// A canvas that only remembers what was asked of it, and with which paints:
/// the painters must draw plain shapes alone (§4.7 rules 4 and 6).
class _RecordingCanvas implements Canvas {
  final calls = <Symbol>[];
  final paints = <Paint>[];

  /// Each call's positional arguments, in [calls]' order.
  final arguments = <List<Object?>>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName);
    arguments.add(invocation.positionalArguments);
    paints.addAll(invocation.positionalArguments.whereType<Paint>());
    return null;
  }
}

/// A sample whose trend rises by itself, which its own constructors only do
/// together with its box and its stroke.
class _ReshapedSample extends ComputedLineSample {
  const _ReshapedSample({required this.rise})
    : super(kind: ComputedLineKind.trend, ink: Colors.black);

  final double rise;

  @override
  double get trendRise => rise;
}

/// Grows the caption's line and not its letters, so a pitch changes alone.
class _LineScaler extends TextScaler {
  const _LineScaler(this.factor);

  final double factor;

  @override
  double scale(double fontSize) =>
      fontSize >= FormMetrics.captionLineHeight ? fontSize * factor : fontSize;

  @override
  double get textScaleFactor => 1;
}

/// What [text] says, in one style or in two.
String _wordsOf(Text text) => text.data ?? text.textSpan!.toPlainText();

/// `SeriesPlot` and `SeriesReadout` (`plot.md` §10): the box at every text
/// scale, no text in paint, the cursor's touch and its layer, a readout of
/// one height, the close button, the spoken sentence, and German at 2.0.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await initializeDateFormatting('de');
    await initializeDateFormatting('en');
  });

  late ValueNotifier<int?> cursor;
  late SeriesPlotSeries weight;
  late SeriesPlotSeries weightNoGoal;
  late int yearStart;

  setUp(() {
    cursor = ValueNotifier<int?>(null);
    final year = weightYear();
    weight = SeriesPlotSeries(data: year, name: 'Weight', goal: 90);
    weightNoGoal = SeriesPlotSeries(data: year, name: 'Weight');
    yearStart = chartRangeFirstDay(ChartRange.y1, chartToday)!;
  });

  tearDown(() => cursor.dispose());

  /// A second series with a German name long enough to test the fold.
  SeriesPlotSeries chest() => SeriesPlotSeries(
    data: weightYear(seed: 3, from: 108, to: 104),
    name: 'Brustumfang',
    slot: 1,
    goal: 110,
  );

  void phone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
  }

  Future<SeriesPlotRobot> pumpChart(
    WidgetTester tester, {
    List<SeriesPlotSeries>? series,
    int? startDay,
    bool dark = false,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    bool loading = false,
    Widget? message,
    String semanticsLabel = 'chart',
    int? endDay,
    bool average = true,
    int averageDays = ChartLimits.averageDaysDefault,
    Set<ComputedLineKind> flatLines = const {},
    ChartKind kind = ChartKind.line,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
    List<SeriesPlotReference> references = const [],
  }) async {
    await tester.pumpWidget(
      chartHarness(
        series: series ?? [weight],
        cursor: cursor,
        startDay: startDay ?? yearStart,
        endDay: endDay,
        average: average,
        averageDays: averageDays,
        flatLines: flatLines,
        dark: dark,
        locale: locale,
        textScale: textScale,
        loading: loading,
        message: message,
        semanticsLabel: semanticsLabel,
        kind: kind,
        bucket: bucket,
        weekStart: weekStart,
        references: references,
      ),
    );
    // Past the theme's cross-fade, so a switch is drawn in its new inks.
    await tester.pump(const Duration(milliseconds: 300));
    return SeriesPlotRobot(tester);
  }

  SeriesPlotPainter plotPainter(SeriesPlotRobot robot) =>
      robot.tester.widget<CustomPaint>(robot.plotLayer).painter!
          as SeriesPlotPainter;

  /// The picture a layer's last paint recorded: a new one means it painted.
  Layer? pictureOf(WidgetTester tester, Finder paint) {
    final boundary =
        tester.renderObject(paint).parent! as RenderRepaintBoundary;
    return boundary.debugLayer!.firstChild;
  }

  Finder cursorLayer(SeriesPlotRobot robot) => find.descendant(
    of: robot.plot,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint && widget.painter is SeriesCursorPainter,
    ),
  );

  group('the box', () {
    for (final (scale, height) in [(1.0, 222.0), (1.3, 227.4), (2.0, 227.4)]) {
      testWidgets('is the plot height and one caption line at $scale', (
        tester,
      ) async {
        phone(tester);
        final robot = await pumpChart(tester, textScale: scale, average: false);
        expect(tester.getSize(robot.plot).height, closeTo(height, 0.01));
        expect(robot.plotRect.height, closeTo(ChartMetrics.plotHeight, 1e-6));
      });
    }

    testWidgets('loading draws the spinner and nothing to touch', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(tester, loading: true, average: false);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(robot.plotLayer, findsNothing);
      expect(tester.getSize(robot.plot).height, 222);
    });

    testWidgets('the page\'s message stands in the box, its action reachable', (
      tester,
    ) async {
      phone(tester);
      var edits = 0;
      final robot = await pumpChart(
        tester,
        average: false,
        message: SeriesPlotMessage(
          title: 'No values yet',
          line: 'Lines with a date and a value show here.',
          action: TextButton(
            onPressed: () => edits++,
            child: const Text('Edit'),
          ),
        ),
      );
      expect(robot.plotLayer, findsNothing);
      expect(find.text('No values yet'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      expect(edits, 1);
      expect(tester.getSize(robot.plot).height, 222);
    });

    testWidgets('a range without values says so (L9)', (tester) async {
      phone(tester);
      final old = SeriesPlotSeries(
        data: chartSeriesOf([chartToday - 100], [92.5]),
        name: 'Weight',
      );
      final robot = await pumpChart(
        tester,
        series: [old],
        startDay: chartRangeFirstDay(ChartRange.m1, chartToday),
      );
      expect(find.text('No values in this range'), findsOneWidget);
      expect(robot.plotLayer, findsNothing);
      // The readout still names the chart's latest value.
      expect(find.text('92.5'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('a long message keeps to the box in German at $scale', (
        tester,
      ) async {
        phone(tester);
        late SeriesPlotRobot robot;
        final errors = await layoutErrorsDuring(() async {
          robot = await pumpChart(
            tester,
            locale: const Locale('de'),
            textScale: scale,
            message: SeriesPlotMessage(
              title:
                  'Noch keine Werte in dieser Notiz, die sich als Verlauf '
                  'zeichnen lassen',
              line:
                  'Zeilen mit einem Datum und einem Wert erscheinen hier, '
                  'sobald die Notiz welche enthält; bis dahin bleibt der '
                  'Verlauf leer und die Werte stehen in der Liste darunter.',
              action: TextButton(
                onPressed: () {},
                child: const Text('Bearbeiten'),
              ),
            ),
          );
        });
        expect(errors, isEmpty);
        final box = tester.getRect(robot.plot);
        expect(
          box.contains(tester.getRect(find.text('Bearbeiten')).center),
          isTrue,
        );
      });
    }
  });

  testWidgets('no text, layer, clip, shader or blur reaches the canvas', (
    tester,
  ) async {
    phone(tester);
    final second = SeriesPlotSeries(
      data: weightYear(seed: 3, from: 108, to: 104),
      name: 'Chest',
      slot: 1,
      goal: 110,
    );
    // A value every four weeks draws dots: on a year they stand 20 dp apart.
    final weekly = SeriesPlotSeries(
      data: chartSeriesOf(
        [for (var d = 280; d >= 0; d -= 28) chartToday - d],
        [for (var d = 280; d >= 0; d -= 28) 100 + d / 70],
      ),
      name: 'Hips',
      slot: 2,
    );
    final robot = await pumpChart(tester, series: [weight, second, weekly]);
    final plot = plotPainter(robot);
    final canvas = _RecordingCanvas();
    plot.paint(canvas, plot.geometry.size);
    cursor.value = chartToday - 40;
    final cursorPainter =
        tester.widget<CustomPaint>(cursorLayer(robot)).painter!
            as SeriesCursorPainter;
    cursorPainter.paint(canvas, plot.geometry.size);
    expect(canvas.calls, contains(#drawPath));
    expect(canvas.calls, contains(#drawRawPoints));
    expect(canvas.calls, contains(#drawLine));
    for (final banned in [
      #drawParagraph,
      #saveLayer,
      #clipRect,
      #clipRRect,
      #clipPath,
      #drawShadow,
      #drawImage,
    ]) {
      expect(canvas.calls, isNot(contains(banned)));
    }
    expect(canvas.paints, isNotEmpty);
    for (final paint in canvas.paints) {
      expect(paint.shader, isNull);
      expect(paint.maskFilter, isNull);
      expect(paint.imageFilter, isNull);
    }
  });

  testWidgets('the later line is stroked at full ink with round joins; the '
      'bridges keep their alpha', (tester) async {
    phone(tester);
    final robot = SeriesPlotRobot(tester);
    await tester.pumpWidget(
      chartHarness(
        series: [
          SeriesPlotSeries(
            // A daily run, a gap of 25 days, a daily run, then a later day.
            data: chartSeriesOf(
              [
                for (var d = 30; d >= 27; d--) chartToday - d,
                for (var d = 2; d >= 0; d--) chartToday - d,
                chartToday + 5,
              ],
              [93, 93.2, 93.1, 93, 92.8, 92.6, 92.5, 88.25],
              laterFrom: 7,
            ),
            name: 'Weight',
          ),
        ],
        cursor: cursor,
        startDay: chartToday - 40,
        endDay: chartToday + 10,
      ),
    );
    await tester.pump();
    final plot = plotPainter(robot);
    final line = plot.geometry.marks.single as SeriesPlotLine;
    expect(line.bridgeEnds, isNotEmpty);
    final canvas = _RecordingCanvas();
    plot.paint(canvas, plot.geometry.size);
    Paint strokeOf(Path path) {
      final at = canvas.arguments.indexWhere(
        (arguments) => arguments.isNotEmpty && identical(arguments[0], path),
      );
      return canvas.arguments[at][1]! as Paint;
    }

    final ink = plot.inks.of(0);
    final later = strokeOf(line.later);
    expect(later.color, isSameColorAs(ink));
    expect(later.strokeWidth, ChartMetrics.bridgeWidth);
    expect(later.strokeCap, StrokeCap.butt);
    expect(later.strokeJoin, StrokeJoin.round);
    expect(
      strokeOf(line.bridges).color,
      isSameColorAs(ink.withValues(alpha: ChartMetrics.bridgeAlpha)),
    );
  });

  group('the cursor', () {
    for (final slot in const [0, 1]) {
      testWidgets('marks a later day hollow and a measured day filled, slot '
          '${slot + 1}', (tester) async {
        phone(tester);
        final robot = SeriesPlotRobot(tester);
        await tester.pumpWidget(
          chartHarness(
            series: [
              SeriesPlotSeries(
                data: chartSeriesOf(
                  [chartToday - 2, chartToday, chartToday + 5],
                  [92.8, 92.5, 88.25],
                  laterFrom: 2,
                ),
                name: 'Weight',
                slot: slot,
              ),
            ],
            cursor: cursor,
            startDay: chartToday - 10,
            endDay: chartToday + 10,
          ),
        );
        await tester.pump();
        final painter =
            tester.widget<CustomPaint>(cursorLayer(robot)).painter!
                as SeriesCursorPainter;
        final ink = painter.inks.of(slot);
        const outer =
            ChartMetrics.cursorDotRadius + ChartMetrics.cursorRingWidth;
        const ringCentre = outer - ChartMetrics.cursorRingWidth / 2;

        // The marks drawn, without the hairline: each one's extent from its
        // centre, and its paint.
        List<(double, Paint)> marksOn(int day) {
          cursor.value = day;
          final canvas = _RecordingCanvas();
          painter.paint(canvas, painter.geometry.size);
          return [
            for (final arguments in canvas.arguments)
              if (arguments case [Offset _, final double r, final Paint p])
                (r, p)
              else if (arguments case [final RRect r, final Paint p])
                (r.width / 2, p),
          ];
        }

        final later = marksOn(chartToday + 5);
        expect(later, hasLength(2));
        final (groundExtent, ground) = later[0];
        final (ringExtent, ring) = later[1];
        expect(ground.style, PaintingStyle.fill);
        expect(ground.color, isSameColorAs(painter.inks.ground));
        expect(ring.style, PaintingStyle.stroke);
        expect(ring.strokeWidth, ChartMetrics.cursorRingWidth);
        expect(ring.color, isSameColorAs(ink));
        // The ring's outer edge lies on the ground's.
        expect(
          ringExtent + ring.strokeWidth / 2,
          moreOrLessEquals(groundExtent),
        );
        if (slot == 0) {
          expect(groundExtent, outer);
          expect(ringExtent, ringCentre);
        }

        final measured = marksOn(chartToday);
        expect(measured, hasLength(2));
        final (_, dot) = measured[1];
        expect(dot.style, PaintingStyle.fill);
        expect(dot.color, isSameColorAs(ink));
      });
    }

    testWidgets('a tap and a horizontal drag read the nearest day with a '
        'value; a vertical drag does not', (tester) async {
      phone(tester);
      final robot = await pumpChart(tester);
      final geometry = plotPainter(robot).geometry;
      final days = weight.data.days.toSet();

      await robot.tapAt(0.5);
      final tapped = cursor.value;
      expect(tapped, geometry.dayNearest(robot.plotRect.width * 0.5));
      expect(days, contains(tapped));

      cursor.value = null;
      await tester.pump();
      final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
      expect(list.position.pixels, 0);
      final vertical = await tester.startGesture(robot.plotRect.center);
      for (var i = 1; i <= 6; i++) {
        await vertical.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      await vertical.up();
      await tester.pump();
      expect(cursor.value, isNull);
      // The page took the drag: the list scrolled under the finger.
      expect(list.position.pixels, greaterThan(60));

      await robot.dragAcross(0.2, 0.8);
      expect(cursor.value, geometry.dayNearest(robot.plotRect.width * 0.8));
      expect(days, contains(cursor.value));
    });

    testWidgets('it never rests inside a gap', (tester) async {
      phone(tester);
      final days = [
        for (var d = 60; d >= 40; d--) chartToday - d,
        for (var d = 20; d >= 0; d--) chartToday - d,
      ];
      final gapped = SeriesPlotSeries(
        data: chartSeriesOf(days, [for (final _ in days) 90.0]),
        name: 'Weight',
      );
      final robot = await pumpChart(
        tester,
        series: [gapped],
        startDay: chartToday - 60,
      );
      final seen = <int?>[];
      void record() => seen.add(cursor.value);
      cursor.addListener(record);
      addTearDown(() => cursor.removeListener(record));
      await robot.dragAcross(0.1, 0.9);
      expect(seen, isNotEmpty);
      expect(seen.every(days.contains), isTrue);
      expect(seen, contains(chartToday - 40));
      expect(seen, contains(chartToday - 20));
    });

    for (final several in [false, true]) {
      testWidgets(
        'a drag across many days lays out no text the readout '
        'measured on the first (§16 DU)${several ? ', several series' : ''}',
        (tester) async {
          phone(tester);
          SeriesReadout.layouts = 0;
          final robot = await pumpChart(
            tester,
            series: several ? [weight, chest()] : null,
          );
          await robot.dragAcross(0.1, 0.12);
          expect(cursor.value, isNotNull);
          final measured = SeriesReadout.layouts;
          expect(measured, greaterThan(0), reason: 'the counter is live');
          final seen = <int?>{};
          void record() => seen.add(cursor.value);
          cursor.addListener(record);
          addTearDown(() => cursor.removeListener(record));

          await robot.dragAcross(0.1, 0.9);

          // The robot's eight steps, each a day of its own.
          expect(seen.length, greaterThan(5));
          expect(SeriesReadout.layouts, measured);
        },
      );
    }

    group('the readout\'s measures under a setting that moves (§16 DU)', () {
      /// One readout built once, so only [scale], [width] and the platform's
      /// bold text change around it: a new widget would let its measures go
      /// on its own.
      late double scale;
      late double width;
      late StateSetter setOuter;

      Future<void> pumpReadout(
        WidgetTester tester, {
        SeriesPlotWords? words,
        bool average = true,
      }) async {
        scale = 1.0;
        final readout = SeriesReadout(
          series: [weight],
          cursor: cursor,
          startDay: yearStart,
          endDay: chartToday,
          words: words ?? chartWords(),
          average: average,
          padding: EdgeInsets.zero,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: StatefulBuilder(
              builder: (context, setState) {
                setOuter = setState;
                return MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: Scaffold(
                    body: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(width: width, child: readout),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      }

      testWidgets('a text scale that moves measures again', (tester) async {
        width = 328;
        SeriesReadout.layouts = 0;
        await pumpReadout(tester);
        final measured = SeriesReadout.layouts;
        expect(measured, greaterThan(0));

        setOuter(() => scale = 1.3);
        await tester.pump();

        expect(SeriesReadout.layouts, greaterThan(measured));
      });

      testWidgets('another width lets go of the line counts held for the last '
          'one', (tester) async {
        width = 328;
        SeriesReadout.layouts = 0;
        await pumpReadout(tester);
        final first = SeriesReadout.layouts;

        setOuter(() => width = 300);
        await tester.pump();
        final second = SeriesReadout.layouts;
        expect(second, greaterThan(first), reason: 'a new width');

        setOuter(() => width = 328);
        await tester.pump();
        expect(
          SeriesReadout.layouts,
          greaterThan(second),
          reason: 'the first width\'s counts were let go',
        );
      });

      testWidgets('with bold text the caption reserves the lines it paints, '
          'for a caption on one line only without bold', (tester) async {
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        const long = 'Wednesday, the thirteenth of December 2026, at the gym';
        final base = chartWords();
        final words = SeriesPlotWords(
          value: base.value,
          signed: base.signed,
          date: (_) => long,
          month: base.month,
          monthDay: base.monthDay,
          noneInRange: base.noneInRange,
          latest: base.latest,
          latestOn: base.latestOn,
          readingTrend: base.readingTrend,
          trendOver: base.trendOver,
          average: base.average,
          median: base.median,
          low: base.low,
          high: base.high,
          extremes: base.extremes,
          toGoalOf: base.toGoalOf,
          backToLatest: base.backToLatest,
        );
        // Without the average the template and a day's caption are both the
        // date: what is reserved is laid out for the very text painted.
        width = 600;
        await pumpReadout(tester, words: words, average: false);
        final plain = tester.renderObject<RenderParagraph>(find.text(long));
        final style = plain.text.style!;
        final oneLine = plain.size.height;
        double widthOf(TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: long, style: style),
            textDirection: TextDirection.ltr,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        final regular = widthOf(style);
        final bold = widthOf(
          style.merge(const TextStyle(fontWeight: FontWeight.bold)),
        );
        expect(bold - regular, greaterThan(4), reason: 'the faces differ');
        setOuter(() => width = (regular + bold) / 2);
        await tester.pump();
        expect(
          tester.renderObject<RenderParagraph>(find.text(long)).size.height,
          oneLine,
        );

        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(boldText: true);
        cursor.value = chartToday;
        await tester.pump();

        final reading = find.byWidgetPredicate(
          (widget) =>
              widget is Text && widget.data == long && widget.maxLines != null,
        );
        expect(tester.widget<Text>(reading).maxLines, 2);
        final painted = tester.renderObject<RenderParagraph>(reading);
        expect(painted.didExceedMaxLines, isFalse);
        expect(painted.size.height, greaterThan(oneLine * 1.5));
      });
    });

    testWidgets('a drag repaints the cursor layer and not the plot', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(tester);
      final plotPicture = pictureOf(tester, robot.plotLayer);
      final cursorPicture = pictureOf(tester, cursorLayer(robot));
      final painter = plotPainter(robot);

      await robot.dragAcross(0.3, 0.6);
      expect(cursor.value, isNotNull);
      expect(
        identical(pictureOf(tester, robot.plotLayer), plotPicture),
        isTrue,
      );
      expect(
        identical(pictureOf(tester, cursorLayer(robot)), cursorPicture),
        isFalse,
      );
      expect(identical(plotPainter(robot).geometry, painter.geometry), isTrue);
    });

    testWidgets('a theme switch repaints the plot and builds no geometry', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(tester);
      final light = plotPainter(robot);
      final picture = pictureOf(tester, robot.plotLayer);

      await pumpChart(tester, dark: true);
      final dark = plotPainter(robot);
      expect(identical(dark.geometry, light.geometry), isTrue);
      expect(dark.inks, isNot(light.inks));
      expect(dark.shouldRepaint(light), isTrue);
      expect(identical(pictureOf(tester, robot.plotLayer), picture), isFalse);

      // The same theme again: equal inks, nothing to repaint.
      await pumpChart(tester, dark: true);
      expect(plotPainter(robot).shouldRepaint(dark), isFalse);
    });

    testWidgets('new data builds new geometry and clears the cursor', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(tester);
      final before = plotPainter(robot).geometry;
      await robot.tapAt(0.5);
      expect(cursor.value, isNotNull);
      final refolded = SeriesPlotSeries(
        data: weightYear(seed: 9),
        name: 'Weight',
        goal: 90,
      );
      await pumpChart(tester, series: [refolded]);
      await tester.pump();
      expect(identical(plotPainter(robot).geometry, before), isFalse);
      expect(cursor.value, isNull);
    });

    testWidgets('a drag starts at the platform\'s touch slop, not the '
        'default one', (tester) async {
      phone(tester);
      // 8 dp, under the default 18: only the view's settings start a drag
      // 12 dp long before the finger lifts.
      tester.view.gestureSettings = const ui.GestureSettings(
        physicalTouchSlop: 8,
      );
      final robot = await pumpChart(tester);
      final rect = robot.plotRect;
      final gesture = await tester.startGesture(
        Offset(rect.left + rect.width * 0.5, rect.center.dy),
      );
      await gesture.moveBy(const Offset(12, 0));
      await tester.pump();
      expect(cursor.value, isNotNull);
      await gesture.up();
      await tester.pump();
    });

    group('clears', () {
      testWidgets('on a range change', (tester) async {
        phone(tester);
        await pumpChart(tester);
        await SeriesPlotRobot(tester).tapAt(0.8);
        expect(cursor.value, isNotNull);
        await pumpChart(
          tester,
          startDay: chartRangeFirstDay(ChartRange.m3, chartToday),
        );
        await tester.pump();
        expect(cursor.value, isNull);
      });

      testWidgets('on a range without values', (tester) async {
        phone(tester);
        final old = SeriesPlotSeries(
          data: chartSeriesOf([chartToday - 100, chartToday - 90], [93, 92.5]),
          name: 'Weight',
        );
        final robot = await pumpChart(tester, series: [old]);
        await robot.tapAt(0.5);
        expect(cursor.value, isNotNull);
        await pumpChart(
          tester,
          series: [old],
          startDay: chartRangeFirstDay(ChartRange.m1, chartToday),
        );
        await tester.pump();
        expect(robot.plotLayer, findsNothing);
        expect(cursor.value, isNull);
      });

      testWidgets('on a size change', (tester) async {
        phone(tester);
        final robot = await pumpChart(tester);
        await robot.tapAt(0.5);
        expect(cursor.value, isNotNull);
        tester.view.physicalSize = const Size(412, 915);
        await tester.pump();
        await tester.pump();
        expect(cursor.value, isNull);
      });
    });
  });

  group('bars (bars.md §5, §11)', () {
    int dayOf(int year, int month, [int day = 1]) =>
        chartDayOfDate(DateTime.utc(year, month, day));
    // 1Y over months: Dec 2025 – Dec 2026, thirteen slots.
    final from = dayOf(2025, 12);
    final to = dayOf(2026, 12, 31);
    final months = [for (var m = 0; m < 13; m++) dayOf(2025, 12 + m)];

    SeriesPlotSeries monthly({
      int slot = 0,
      int? laterFrom,
      double? goal,
      List<int>? days,
    }) {
      final held = days ?? months;
      return SeriesPlotSeries(
        data: chartSeriesOf(held, [
          for (var i = 0; i < held.length; i++) 900.0 + 25 * i + 60 * slot,
        ], laterFrom: laterFrom),
        name: 'Series $slot',
        slot: slot,
        goal: goal,
      );
    }

    Future<SeriesPlotRobot> pumpBars(
      WidgetTester tester,
      List<SeriesPlotSeries> series, {
      int? startDay,
      int? endDay,
      ChartBucket bucket = ChartBucket.month,
      bool average = false,
      int weekStart = DateTime.monday,
    }) => pumpChart(
      tester,
      series: series,
      startDay: startDay ?? from,
      endDay: endDay ?? to,
      kind: ChartKind.bar,
      bucket: bucket,
      average: average,
      weekStart: weekStart,
    );

    SeriesCursorPainter cursorPainterOf(SeriesPlotRobot robot) =>
        robot.tester.widget<CustomPaint>(cursorLayer(robot)).painter!
            as SeriesCursorPainter;

    testWidgets('a tap reads the bucket under it; the cursor is a soft tint, '
        'the plot\'s full height, and the bucket\'s bars again in the strong '
        'ink (L106)', (tester) async {
      phone(tester);
      final robot = await pumpBars(tester, [monthly(), monthly(slot: 1)]);
      final geometry = plotPainter(robot).geometry;
      final slot = geometry.slotWidth;
      // February's slot, a little off its centre.
      await robot.tapAt(
        (ChartMetrics.plotInsetStart + 2.3 * slot) / robot.plotRect.width,
      );
      expect(cursor.value, months[2]);

      final painter = cursorPainterOf(robot);
      final canvas = _RecordingCanvas();
      painter.paint(canvas, geometry.size);
      expect(canvas.calls, [#drawRRect, #drawRRect, #drawRRect]);
      final box = canvas.arguments.first.first! as RRect;
      final [tint, second, first] = canvas.paints;
      final inks = painter.inks;
      expect(ChartMetrics.barCursorTint, 0.10);
      expect(
        tint.color,
        isSameColorAs(
          inks.strongOf(0).withValues(alpha: ChartMetrics.barCursorTint),
        ),
      );
      expect(box.top, 0);
      expect(box.bottom, ChartMetrics.plotHeight);
      expect(box.tlRadiusX, ChartMetrics.barCursorRadius);
      final group = geometry.barGroupWidth!;
      expect(box.width, closeTo(group + 2 * ChartMetrics.barCursorPad, 1));
      expect(box.center.dx, closeTo(geometry.xOf(months[2]), 0.5));

      // Last series to first, each bar the very shape the plot fills.
      expect(second.color, isSameColorAs(inks.strongOf(1)));
      expect(first.color, isSameColorAs(inks.strongOf(0)));
      expect([
        for (final paint in canvas.paints) paint.style,
      ], everyElement(PaintingStyle.fill));
      for (final (at, index) in [(1, 1), (2, 0)]) {
        expect(
          canvas.arguments[at].first,
          same((geometry.marks[index] as SeriesPlotBars).barOn(months[2])),
        );
      }
      final again = _RecordingCanvas();
      painter.paint(again, geometry.size);
      for (final (at, paint) in canvas.paints.indexed) {
        expect(again.paints[at], same(paint));
      }
    });

    testWidgets('where no bar stands, a zero or the dense forms, the cursor is '
        'the tint, the hairline and the dot on the value; beside a bar that is '
        'read it is not (L106)', (tester) async {
      phone(tester);
      List<Symbol> callsOn(SeriesPlotRobot robot, int day) {
        cursor.value = day;
        final painter = cursorPainterOf(robot);
        final canvas = _RecordingCanvas();
        painter.paint(canvas, painter.geometry.size);
        expect(
          canvas.paints.first.color,
          isSameColorAs(
            painter.inks
                .strongOf(0)
                .withValues(alpha: ChartMetrics.barCursorTint),
          ),
        );
        for (final arguments in canvas.arguments) {
          if (arguments case [final Offset at, final double _, Paint _]) {
            final data = painter.geometry.marks.first.series.data;
            expect(at.dx, painter.geometry.markXOf(0, day));
            expect(
              at.dy,
              painter.geometry.yOf(data.values[data.days.indexOf(day)]),
            );
          }
        }
        return canvas.calls;
      }

      const fallback = [#drawRRect, #drawLine, #drawCircle, #drawCircle];
      SeriesPlotSeries weeks(List<double> values, {int slot = 0}) =>
          SeriesPlotSeries(
            data: chartSeriesOf(months.sublist(0, 4), values, laterFrom: 3),
            slot: slot,
          );
      var robot = await pumpBars(tester, [
        weeks([5, 0, 4, 6]),
      ]);
      expect(callsOn(robot, months[0]), [#drawRRect, #drawRRect]);
      expect(callsOn(robot, months[1]), fallback, reason: 'a zero');
      expect(callsOn(robot, months[3]), [
        #drawRRect,
        #drawPath,
        #drawPath,
      ], reason: 'a later bar');

      robot = await pumpBars(tester, [
        weeks([5, 0, 4, 6]),
        weeks([5, 3, 4, 6], slot: 2),
      ]);
      expect(callsOn(robot, months[1]), [#drawRRect, #drawRRect]);

      for (final count in [1, 2]) {
        robot = await pumpBars(
          tester,
          [
            for (var slot = 0; slot < count; slot++)
              SeriesPlotSeries(data: weightYear(), slot: slot * 2),
          ],
          startDay: chartToday - 365,
          endDay: chartToday,
          bucket: ChartBucket.day,
        );
        final marks = plotPainter(robot).geometry.marks.first;
        expect((marks as SeriesPlotBars).dense, isTrue);
        expect(callsOn(robot, chartToday), [
          #drawRRect,
          #drawLine,
          for (var slot = 0; slot < 2 * count; slot++) #drawCircle,
        ]);
      }
    });

    testWidgets(
      'a later bar that is read fills half-way with the strong ink in '
      'its outline drawn again, with no hairline and no dot (L116)',
      (tester) async {
        phone(tester);
        final robot = await pumpBars(tester, [
          monthly(laterFrom: 10),
          monthly(slot: 1, laterFrom: 10),
        ]);
        cursor.value = months[11];
        final painter = cursorPainterOf(robot);
        final SeriesCursorPainter(:geometry, :inks) = painter;
        final canvas = _RecordingCanvas();
        painter.paint(canvas, geometry.size);
        expect(canvas.calls, [
          #drawRRect,
          for (var call = 0; call < 4; call++) #drawPath,
        ]);
        for (final (at, slot) in [(1, 1), (3, 0)]) {
          final bars = geometry.marks[slot] as SeriesPlotBars;
          final outline = bars.laterBarOn(months[11])!.outline;
          final [fill, stroke] = canvas.paints.sublist(at, at + 2);
          for (final call in [at, at + 1]) {
            expect(canvas.arguments[call].first, same(outline));
          }
          expect(fill.style, PaintingStyle.fill);
          expect(
            fill.color,
            isSameColorAs(inks.strongOf(slot).withValues(alpha: 0.5)),
          );
          expect(stroke.style, PaintingStyle.stroke);
          expect(stroke.strokeWidth, bars.laterStroke);
          expect(stroke.color, isSameColorAs(inks.strongOf(slot)));
        }
        final again = _RecordingCanvas();
        painter.paint(again, geometry.size);
        for (final (at, paint) in canvas.paints.indexed) {
          expect(again.paints[at], same(paint));
        }
      },
    );

    testWidgets('where the dots stay each stands on its own bar\'s middle, the '
        'hairline between them: later bars under 3 wide, bars under 3 high '
        '(L116)', (tester) async {
      phone(tester);
      Future<void> expectOwn(
        SeriesPlotRobot robot,
        int day, {
        required bool later,
      }) async {
        cursor.value = day;
        final painter = cursorPainterOf(robot);
        final geometry = painter.geometry;
        final canvas = _RecordingCanvas();
        painter.paint(canvas, geometry.size);
        final hairline = canvas.arguments.singleWhere(
          (arguments) => arguments.length == 3 && arguments[1] is Offset,
        );
        expect(
          (hairline.first! as Offset).dx,
          geometry.snap(geometry.xOf(day)),
        );
        final dots = [
          for (final arguments in canvas.arguments)
            if (arguments case [final Offset at, final double _, Paint _])
              at.dx,
        ];
        final own = [
          for (final marks in geometry.marks.cast<SeriesPlotBars>())
            if (later)
              () {
                final rects = marks.laterRects;
                final from = rects.length - 4;
                return (rects[from] + rects[from + 2]) / 2;
              }()
            else
              marks.barOn(day)!.center.dx,
        ];
        // Two circles a mark, the last series first.
        expect(dots, [
          for (final x in own.reversed) ...[closeTo(x, 1e-3), closeTo(x, 1e-3)],
        ]);
        expect(own.toSet(), hasLength(own.length));
      }

      final weeks = [for (var d = 39; d >= 0; d--) dayOf(2026, 12, 7) - 7 * d];
      var robot = await pumpBars(
        tester,
        [
          for (final slot in [0, 2])
            SeriesPlotSeries(
              data: chartSeriesOf(weeks, [
                for (final _ in weeks) 5.0,
              ], laterFrom: weeks.length - 2),
              slot: slot,
            ),
        ],
        startDay: weeks.first,
        endDay: weeks.last + 6,
        bucket: ChartBucket.week,
      );
      expect(
        (plotPainter(robot).geometry.marks.first as SeriesPlotBars).dense,
        isFalse,
      );
      await expectOwn(robot, weeks.last, later: true);

      robot = await pumpBars(tester, [
        for (final slot in [0, 2])
          SeriesPlotSeries(
            data: chartSeriesOf(months.sublist(0, 2), [1, 1200]),
            slot: slot,
          ),
      ]);
      await expectOwn(robot, months[0], later: false);
    });

    testWidgets(
      'where no bar read is 3 high, the hairline and the dot mark the '
      'value too, over the bars; one high enough needs neither',
      (tester) async {
        phone(tester);
        SeriesPlotSeries held(List<double> values, {int slot = 0}) =>
            SeriesPlotSeries(
              data: chartSeriesOf(months.sublist(0, 5), values),
              slot: slot,
            );
        List<Symbol> callsOn(SeriesPlotRobot robot, int at) {
          cursor.value = months[at];
          final painter = cursorPainterOf(robot);
          final canvas = _RecordingCanvas();
          painter.paint(canvas, painter.geometry.size);
          return canvas.calls;
        }

        const small = [
          #drawRRect,
          #drawRRect,
          #drawLine,
          #drawCircle,
          #drawCircle,
        ];
        const seen = [#drawRRect, #drawRRect];
        var robot = await pumpBars(tester, [
          held([1, 1200, -1, 15, 30]),
        ]);
        final bars = plotPainter(robot).geometry.marks.single as SeriesPlotBars;
        expect(bars.barOn(months[3])!.height, inExclusiveRange(1, 3));
        expect(bars.barOn(months[4])!.height, inExclusiveRange(3, 5));
        expect(callsOn(robot, 0), small, reason: '1 beside 1200');
        expect(callsOn(robot, 1), seen);
        expect(callsOn(robot, 2), small, reason: '-1');
        expect(callsOn(robot, 3), small);
        expect(callsOn(robot, 4), seen);

        robot = await pumpBars(tester, [
          held([1, 1200, 1, 1, 1]),
          held([1200, 1, 1, 1, 1], slot: 2),
        ]);
        expect(callsOn(robot, 0), [...seen, #drawRRect]);
        expect(callsOn(robot, 2), [
          for (var shape = 0; shape < 3; shape++) #drawRRect,
          #drawLine,
          for (var mark = 0; mark < 4; mark++) #drawCircle,
        ]);
      },
    );

    testWidgets('a series\' later bars are painted over its measured ones, in '
        'the full series ink', (tester) async {
      phone(tester);
      final robot = await pumpBars(tester, [monthly(laterFrom: 9)]);
      final SeriesPlotPainter(:geometry, :inks) = plotPainter(robot);
      final bars = geometry.marks.single as SeriesPlotBars;
      final canvas = _RecordingCanvas();
      plotPainter(robot).paint(canvas, geometry.size);
      int callOf(Path path) => canvas.arguments.indexWhere(
        (arguments) => identical(arguments.first, path),
      );
      expect(callOf(bars.bars), isNonNegative);
      expect(callOf(bars.later), greaterThan(callOf(bars.bars)));
      final later = canvas.arguments[callOf(bars.later)][1]! as Paint;
      expect(later.color, isSameColorAs(inks.of(0)));
      expect(later.color, isNot(isSameColorAs(inks.barOf(0))));
    });

    testWidgets('a theme switch while a bar is read repaints the cursor in the '
        'new inks', (tester) async {
      phone(tester);
      final series = [monthly()];
      Future<SeriesPlotRobot> pump({required bool dark}) => pumpChart(
        tester,
        series: series,
        startDay: from,
        endDay: to,
        kind: ChartKind.bar,
        bucket: ChartBucket.month,
        average: false,
        dark: dark,
      );
      final robot = await pump(dark: false);
      cursor.value = months[4];
      await tester.pump();
      final light = cursorPainterOf(robot);
      final picture = pictureOf(tester, cursorLayer(robot));
      await pump(dark: true);
      expect(cursor.value, months[4]);
      final dark = cursorPainterOf(robot);
      expect(dark.shouldRepaint(light), isTrue);
      expect(pictureOf(tester, cursorLayer(robot)), isNot(same(picture)));
      final canvas = _RecordingCanvas();
      dark.paint(canvas, dark.geometry.size);
      expect(canvas.paints.last.color, isSameColorAs(dark.inks.strongOf(0)));
      expect(dark.inks.strongOf(0), isNot(light.inks.strongOf(0)));
    });

    testWidgets('a drag over bars repaints the cursor layer and not the plot', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpBars(tester, [monthly(), monthly(slot: 1)]);
      final plotPicture = pictureOf(tester, robot.plotLayer);
      final cursorPicture = pictureOf(tester, cursorLayer(robot));
      final geometry = plotPainter(robot).geometry;
      await robot.dragAcross(0.3, 0.6);
      expect(cursor.value, isNotNull);
      expect(pictureOf(tester, robot.plotLayer), same(plotPicture));
      expect(pictureOf(tester, cursorLayer(robot)), isNot(same(cursorPicture)));
      expect(plotPainter(robot).geometry, same(geometry));
    });

    testWidgets('a lone narrow bar\'s tint is barCursorMinWidth wide', (
      tester,
    ) async {
      phone(tester);
      final weekFrom = dayOf(2025, 8, 4);
      final weeks = [for (var d = weekFrom; d <= chartToday; d += 7) d];
      final robot = await pumpBars(
        tester,
        [
          SeriesPlotSeries(
            data: chartSeriesOf(weeks, [for (final _ in weeks) 5.0]),
          ),
        ],
        startDay: weekFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
      );
      final geometry = plotPainter(robot).geometry;
      expect(geometry.barGroupWidth, lessThan(4));
      cursor.value = weeks[10];
      await tester.pump();
      final canvas = _RecordingCanvas();
      cursorPainterOf(robot).paint(canvas, geometry.size);
      final box = canvas.arguments.first.first! as RRect;
      expect(box.width, closeTo(ChartMetrics.barCursorMinWidth, 1));
      expect(box.center.dx, closeTo(geometry.xOf(weeks[10]), 0.5));
    });

    testWidgets('a drag reads buckets that hold a value and skips the empty '
        'ones', (tester) async {
      phone(tester);
      final held = [
        for (var i = 1; i < months.length; i++)
          if (i < 5 || i > 8) months[i],
      ];
      final robot = await pumpBars(tester, [monthly(days: held)]);
      final read = <int?>{};
      void listener() => read.add(cursor.value);
      cursor.addListener(listener);
      addTearDown(() => cursor.removeListener(listener));
      await robot.dragAcross(0.05, 0.95);
      expect(read, isNotEmpty);
      expect(held, containsAll(read));
      expect(cursor.value, held.last);
    });

    testWidgets('a change of kind or bucket builds a new fit and clears the '
        'cursor', (tester) async {
      phone(tester);
      var robot = await pumpChart(
        tester,
        series: [monthly()],
        startDay: from,
        endDay: to,
        average: false,
      );
      final line = plotPainter(robot).geometry;
      expect(line.fit.lo, greaterThan(0));
      await robot.tapAt(0.5);
      expect(cursor.value, isNotNull);

      robot = await pumpBars(tester, [monthly()], bucket: ChartBucket.day);
      await tester.pump();
      final bars = plotPainter(robot).geometry;
      expect(identical(bars, line), isFalse);
      expect(bars.fit.lo, 0);
      expect(bars.slotted, isTrue);
      expect(cursor.value, isNull);

      robot = await pumpBars(tester, [monthly()]);
      final buckets = plotPainter(robot).geometry;
      expect(identical(buckets.fit, bars.fit), isFalse);
      expect(buckets.bucket, ChartBucket.month);
      expect(buckets.slotCount, 13);
    });

    testWidgets('a week-start change keeps a daily plot\'s geometry and read '
        'day, and rebuilds a weekly one\'s', (tester) async {
      phone(tester);
      final daily = [SeriesPlotSeries(data: weightYear())];
      var robot = await pumpBars(
        tester,
        daily,
        startDay: chartToday - 30,
        endDay: chartToday,
        bucket: ChartBucket.day,
      );
      final days = plotPainter(robot).geometry;
      await robot.tapAt(0.5);
      final read = cursor.value;
      expect(read, isNotNull);
      robot = await pumpBars(
        tester,
        daily,
        startDay: chartToday - 30,
        endDay: chartToday,
        bucket: ChartBucket.day,
        weekStart: DateTime.sunday,
      );
      await tester.pump();
      expect(identical(plotPainter(robot).geometry, days), isTrue);
      expect(cursor.value, read);

      final weekFrom = dayOf(2026, 9, 6);
      final weeks = [for (var d = weekFrom; d <= chartToday; d += 7) d];
      final weekly = [
        SeriesPlotSeries(
          data: chartSeriesOf(weeks, [for (final _ in weeks) 5.0]),
        ),
      ];
      robot = await pumpBars(
        tester,
        weekly,
        startDay: weekFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
        weekStart: DateTime.sunday,
      );
      final sundays = plotPainter(robot).geometry;
      await robot.tapAt(0.5);
      expect(cursor.value, isNotNull);
      robot = await pumpBars(
        tester,
        weekly,
        startDay: weekFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
      );
      await tester.pump();
      final mondays = plotPainter(robot).geometry;
      expect(identical(mondays, sundays), isFalse);
      expect(mondays.weekStart, DateTime.monday);
      expect(cursor.value, isNull);
    });

    testWidgets('a goal of exactly 0 takes zero\'s gridline: its flagged "0" '
        'stands on the baseline in the gutter', (tester) async {
      phone(tester);
      final robot = await pumpBars(tester, [monthly(goal: 0)]);
      final geometry = plotPainter(robot).geometry;
      expect(geometry.fit.goals.single, SeriesGoalPlace.inReach);
      expect(geometry.fit.ticks, isNot(contains(0)));
      final goalY = geometry.marks.single.goalY!;
      expect(goalY, closeTo(geometry.baseline!.getBounds().center.dy, 0.5));
      final flag = find.byIcon(Icons.flag_rounded);
      expect(flag, findsOneWidget);
      final zero = find.text('0');
      expect(zero, findsOneWidget);
      // The label's row is centred on the goal's line.
      final plotTop = robot.plotRect.top;
      expect(tester.getCenter(zero).dy - plotTop, closeTo(goalY, 1));
    });

    testWidgets(
      'the dense form\'s lines are full ink and one series\' fill the '
      'bars\' own, with the trend on and off (L91, ER)',
      (tester) async {
        phone(tester);
        final four = [
          for (var s = 0; s < 4; s++)
            SeriesPlotSeries(
              data: weightYear(seed: 3 + s),
              slot: s,
            ),
        ];
        for (final (series, average) in [
          (four, true),
          (four, false),
          ([four.first], true),
          ([four.first], false),
        ]) {
          final robot = await pumpBars(
            tester,
            series,
            startDay: chartToday - 365,
            endDay: chartToday,
            bucket: ChartBucket.day,
            average: average,
          );
          final plot = plotPainter(robot);
          final canvas = _RecordingCanvas();
          plot.paint(canvas, plot.geometry.size);
          final reason = '${series.length} series, average $average';
          for (final marks in plot.geometry.marks.cast<SeriesPlotBars>()) {
            expect(marks.dense, isTrue, reason: reason);
            final at = canvas.arguments.indexWhere(
              (arguments) => identical(arguments.first, marks.bars),
            );
            final paint = canvas.arguments[at][1]! as Paint;
            expect(
              paint.color,
              isSameColorAs(
                series.length == 1
                    ? plot.inks.barOf(marks.series.slot)
                    : plot.inks.of(marks.series.slot),
              ),
              reason: reason,
            );
          }
        }
      },
    );

    testWidgets('paint draws at most four calls a series and two more for its '
        'flat lines, with paints made before it and nothing in the ground but '
        'the edge of a trend over strokes: no line cuts a bar (L90, L111)', (
      tester,
    ) async {
      phone(tester);
      final daily = weightYear();
      // The average and the low brought down the bars: on an axis from zero
      // the figures of a weight touch, and only the first would be drawn.
      List<SeriesPlotLevel> levelsOf(SeriesPlotSeries one, int from, int to) {
        final facts = one.data.factsBetween(from, to);
        return [
          SeriesPlotLevel(
            kind: SeriesPlotLevelKind.mean,
            value: facts.average! * 0.6,
          ),
          SeriesPlotLevel(
            kind: SeriesPlotLevelKind.low,
            value: facts.low! * 0.3,
          ),
          SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: facts.high!),
        ];
      }

      for (final (name, series, start, end, bucket, average) in [
        (
          'monthly, a goal, two later',
          [monthly(goal: 1200, laterFrom: 11), monthly(slot: 1, goal: 1000)],
          from,
          to,
          ChartBucket.month,
          false,
        ),
        (
          'daily, the average and a goal',
          [SeriesPlotSeries(data: daily, goal: 92)],
          chartToday - 30,
          chartToday,
          ChartBucket.day,
          true,
        ),
        (
          'a dense year of two',
          [
            SeriesPlotSeries(data: daily, goal: 92),
            SeriesPlotSeries(data: weightYear(seed: 3), slot: 1),
          ],
          chartToday - 365,
          chartToday,
          ChartBucket.day,
          true,
        ),
      ]) {
        final robot = await pumpBars(
          tester,
          [
            for (final one in series)
              SeriesPlotSeries(
                data: one.data,
                name: one.name,
                slot: one.slot,
                goal: one.goal,
                levels: levelsOf(one, start, end),
              ),
          ],
          startDay: start,
          endDay: end,
          bucket: bucket,
          average: average,
        );
        final plot = plotPainter(robot);
        final first = _RecordingCanvas();
        plot.paint(first, plot.geometry.size);
        final again = _RecordingCanvas();
        plot.paint(again, plot.geometry.size);
        int callsOf(Path? path) => first.arguments
            .where((arguments) => identical(arguments.first, path))
            .length;
        for (final marks in plot.geometry.marks) {
          expect(callsOf(marks.levels), 1, reason: name);
        }
        // The grid and the baseline, then six a series at most, and the edge.
        final each = plot.geometry.filled ? 6 : 7;
        expect(
          first.calls.length,
          lessThanOrEqualTo(2 + each * series.length),
          reason: name,
        );
        for (final [path, paint as Paint, ...] in first.arguments.where(
          (arguments) => arguments.first is Path,
        )) {
          if (paint.color.toARGB32() != plot.inks.ground.toARGB32()) continue;
          expect(
            plot.geometry.marks.any(
              (marks) =>
                  !marks.filled &&
                  marks.averageEdged &&
                  identical(marks.average, path),
            ),
            isTrue,
            reason: name,
          );
        }
        // The low's and the high's dots are the one call that is no path.
        expect(
          first.calls.where((call) => call != #drawPath),
          List.filled(series.length, #drawRawPoints),
          reason: name,
        );
        expect(again.paints, hasLength(first.paints.length));
        for (var i = 0; i < first.paints.length; i++) {
          expect(identical(again.paints[i], first.paints[i]), isTrue);
        }
        expect(first.paints[1].color, isSameColorAs(plot.inks.baseline));

        // The goal and the trend are one stroke each everywhere (L90, L97).
        final width = plot.geometry.snapWidth(ChartMetrics.goalLineWidth);
        for (final marks in plot.geometry.marks.cast<SeriesPlotBars>()) {
          List<Paint> paintsOf(Path path) => [
            for (final arguments in first.arguments)
              if (identical(arguments.first, path)) arguments[1]! as Paint,
          ];
          if (marks.goalY != null) {
            final goal = paintsOf(marks.goal).single;
            final slot = marks.series.slot;
            expect(
              goal.color,
              isSameColorAs(
                marks.filled ? plot.inks.strongOf(slot) : plot.inks.of(slot),
              ),
              reason: name,
            );
            expect(goal.strokeWidth, width);
          }
          expect(
            paintsOf(marks.average),
            hasLength(
              (marks.hasAverage ? 1 : 0) + (marks.averageEdged ? 1 : 0),
            ),
            reason: name,
          );
        }
        if (!plot.geometry.filled) continue;
        // Every bar after the last series' lines: the lines stand over
        // every series' filled bars.
        final lastBars = first.arguments.lastIndexWhere(
          (arguments) => plot.geometry.marks.any(
            (marks) =>
                identical((marks as SeriesPlotBars).bars, arguments.first),
          ),
        );
        final firstLine = first.arguments.indexWhere(
          (arguments) => plot.geometry.marks.any(
            (marks) => identical(marks.goal, arguments.first),
          ),
        );
        expect(lastBars, lessThan(firstLine), reason: name);
      }
    });
  });

  group('the readout', () {
    for (final withGoal in [true, false]) {
      testWidgets('keeps its rect and the plot\'s while reading, in German at '
          '2.0, ${withGoal ? 'with' : 'without'} a goal', (tester) async {
        phone(tester);
        final robot = await pumpChart(
          tester,
          series: [withGoal ? weight : weightNoGoal],
          locale: const Locale('de'),
          textScale: 2.0,
        );
        final readout = tester.getRect(robot.readout);
        final plot = tester.getRect(robot.plot);

        for (final fraction in [0.05, 0.5, 0.97]) {
          await robot.tapAt(fraction);
          expect(cursor.value, isNotNull);
          expect(tester.getRect(robot.readout), readout);
          expect(tester.getRect(robot.plot), plot);
        }
        await tester.tap(robot.closeButton);
        await tester.pump();
        expect(tester.getRect(robot.readout), readout);
      });
    }

    testWidgets('at rest it shows the latest value and the goal; reading, '
        'the day; the close button clears', (tester) async {
      phone(tester);
      final robot = await pumpChart(tester);
      expect(find.text('92.5'), findsOneWidget);
      expect(find.text('−2.5'), findsOneWidget);
      expect(find.text('Latest · Dec 13, 2026'), findsOneWidget);
      expect(find.text('to goal 90'), findsOneWidget);
      expect(robot.closeButton, findsNothing);

      await robot.tapAt(0.5);
      final day = cursor.value!;
      final index = weight.data.days.indexOf(day);
      expect(
        find.descendant(
          of: robot.readout,
          matching: find.textContaining(
            '${chartWords().date(day)} \u00B7 trend ',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(chartWords().value(weight.data.values[index])),
        findsWidgets,
      );
      expect(find.text('−2.5'), findsNothing);

      await tester.tap(robot.closeButton);
      await tester.pump();
      expect(cursor.value, isNull);
      expect(robot.closeButton, findsNothing);
      expect(find.text('−2.5'), findsOneWidget);
    });

    testWidgets('a later day reads its date and value, never a trend; at '
        'rest the latest measured value stays (CL, CI)', (tester) async {
      phone(tester);
      final later = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday - 2, chartToday, chartToday + 5],
          [92.8, 92.5, 88.25],
          laterFrom: 2,
        ),
        name: 'Weight',
        goal: 90,
      );
      final robot = SeriesPlotRobot(tester);
      await tester.pumpWidget(
        chartHarness(
          series: [later],
          cursor: cursor,
          startDay: chartToday - 10,
          endDay: chartToday + 10,
        ),
      );
      await tester.pump();
      expect(find.text('92.5'), findsOneWidget);
      expect(find.text('Latest · Dec 13, 2026'), findsOneWidget);
      expect(find.text('88.25'), findsNothing);

      cursor.value = chartToday + 5;
      await tester.pump();
      final date = chartWords().date(chartToday + 5);
      expect(
        find.descendant(of: robot.readout, matching: find.text(date)),
        findsOneWidget,
      );
      // The caption block's hidden template always holds the long caption,
      // for the window's last day: the reading's own starts with its date.
      expect(
        find.descendant(
          of: robot.readout,
          matching: find.textContaining('$date \u00B7 trend'),
        ),
        findsNothing,
      );
      expect(find.text('88.25'), findsOneWidget);

      cursor.value = chartToday;
      await tester.pump();
      expect(
        find.descendant(
          of: robot.readout,
          matching: find.textContaining(
            '${chartWords().date(chartToday)} \u00B7 trend ',
          ),
        ),
        findsOneWidget,
        reason: 'a measured day keeps its trend',
      );
    });

    testWidgets('it names the trend only on a day the line reaches: one alone '
        'after a trip, or alone in the window, is its date (lines.md §8)', (
      tester,
    ) async {
      phone(tester);
      const ago = [40, 39, 38, 37, 36, 0];
      final series = SeriesPlotSeries(
        data: chartSeriesOf(
          [for (final d in ago) chartToday - d],
          [94, 93, 92, 91, 90, 85],
        ),
      );
      final words = chartWords();
      Future<void> expectCaption(int startDay, int day, String? trend) async {
        final robot = await pumpChart(
          tester,
          series: [series],
          startDay: startDay,
        );
        // Off the window's last day, whose caption the hidden template holds.
        cursor.value = day;
        await tester.pump();
        final date = words.date(day);
        Finder caption(Pattern text) => find.descendant(
          of: robot.readout,
          matching: find.textContaining(text),
        );
        expect(
          caption(trend == null ? RegExp('^$date\$') : '$date · trend $trend'),
          findsOneWidget,
        );
        cursor.value = null;
        await tester.pump();
      }

      final from = chartRangeFirstDay(ChartRange.m3, chartToday)!;
      await expectCaption(from, chartToday, null);
      await expectCaption(from, chartToday - 36, '92');
      await expectCaption(from, chartToday - 37, '92.5');
      await expectCaption(from, chartToday - 40, '94');
      // Its neighbour lies before the window: no line there.
      await expectCaption(chartToday - 36, chartToday - 36, null);
    });

    testWidgets('the trend is rounded by every day it means over, not by the '
        'last week\'s (L12, §18 EZ)', (tester) async {
      phone(tester);
      // The one value of two decimals lies ten days back: inside a trend of
      // fourteen days, outside one of seven.
      ChartSeriesData over(int days) => chartSeriesOf(
        [for (var i = 13; i >= 0; i--) chartToday - i],
        [for (var i = 13; i >= 0; i--) i == 10 ? 90.25 : 92.5],
        averageDays: days,
      );
      for (final (days, trend) in [(14, '92.34'), (7, '92.5')]) {
        final robot = await pumpChart(
          tester,
          series: [SeriesPlotSeries(data: over(days), name: 'Weight')],
          startDay: chartToday - 13,
          averageDays: days,
        );
        cursor.value = chartToday - 1;
        await tester.pump();
        cursor.value = chartToday;
        await tester.pump();
        expect(
          find.descendant(
            of: robot.readout,
            matching: find.text('Dec 13, 2026 \u00B7 trend $trend'),
          ),
          findsWidgets,
          reason: '$days days',
        );
        cursor.value = null;
        await tester.pump();
      }
    });

    testWidgets('only later values: "—" at rest with a blank caption, and the '
        'cursor reads one', (tester) async {
      phone(tester);
      final later = SeriesPlotSeries(
        data: chartSeriesOf([chartToday + 3], [91.5], laterFrom: 0),
        name: 'Weight',
      );
      final robot = SeriesPlotRobot(tester);
      await tester.pumpWidget(
        chartHarness(
          series: [later],
          cursor: cursor,
          startDay: chartToday - 10,
          endDay: chartToday + 10,
        ),
      );
      await tester.pump();
      expect(find.text('91.5'), findsNothing);
      expect(
        find.descendant(of: robot.readout, matching: find.text('—')),
        findsOneWidget,
      );
      // The resting caption keeps its room and is not shown.
      final resting = tester.widget<Visibility>(
        find.ancestor(
          of: find.descendant(
            of: robot.readout,
            matching: find.textContaining('Latest'),
          ),
          matching: find.byType(Visibility),
        ),
      );
      expect(resting.visible, isFalse);

      cursor.value = chartToday + 3;
      await tester.pump();
      expect(find.text('91.5'), findsOneWidget);
      expect(find.text('—'), findsNothing);
    });

    testWidgets('a series with no value at all keeps a blank readout', (
      tester,
    ) async {
      phone(tester);
      final none = SeriesPlotSeries(
        data: ChartSeriesData.empty,
        name: 'Weight',
      );
      final robot = SeriesPlotRobot(tester);
      await tester.pumpWidget(
        chartHarness(series: [none], cursor: cursor, startDay: chartToday - 10),
      );
      await tester.pump();
      expect(
        find.descendant(of: robot.readout, matching: find.text('—')),
        findsNothing,
      );
    });

    for (final scale in const [1.0, 2.0]) {
      testWidgets('the readout keeps its rect at rest, on a measured day and '
          'on a later one, one series and several, at $scale', (tester) async {
        phone(tester);
        final measured = SeriesPlotSeries(
          data: chartSeriesOf(
            [chartToday - 2, chartToday, chartToday + 5],
            [92.8, 92.5, 88.25],
            laterFrom: 2,
          ),
          name: 'Weight',
          goal: 90,
        );
        final onlyLater = SeriesPlotSeries(
          data: chartSeriesOf([chartToday + 3], [107.5], laterFrom: 0),
          name: 'Chest',
          slot: 1,
        );
        for (final series in [
          [measured],
          [onlyLater],
          [measured, onlyLater],
        ]) {
          cursor.value = null;
          final robot = SeriesPlotRobot(tester);
          await tester.pumpWidget(
            chartHarness(
              series: series,
              cursor: cursor,
              startDay: chartToday - 10,
              endDay: chartToday + 10,
              textScale: scale,
            ),
          );
          await tester.pump();
          final rest = tester.getRect(robot.readout);
          for (final day in [chartToday, chartToday + 3, chartToday + 5]) {
            cursor.value = day;
            await tester.pump();
            expect(
              tester.getRect(robot.readout),
              rest,
              reason: '${series.length} series, day ${day - chartToday}',
            );
          }
        }
      });
    }

    testWidgets('several series at rest: the measured latest beside later '
        'values, "—" for a series of only later ones (CI)', (tester) async {
      phone(tester);
      final measured = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday - 2, chartToday, chartToday + 5],
          [92.8, 92.5, 88.25],
          laterFrom: 2,
        ),
        name: 'Weight',
      );
      final onlyLater = SeriesPlotSeries(
        data: chartSeriesOf([chartToday + 3], [107.5], laterFrom: 0),
        name: 'Chest',
        slot: 1,
      );
      final robot = SeriesPlotRobot(tester);
      await tester.pumpWidget(
        chartHarness(
          series: [measured, onlyLater],
          cursor: cursor,
          startDay: chartToday - 10,
          endDay: chartToday + 10,
        ),
      );
      await tester.pump();
      Finder inReadout(String text) =>
          find.descendant(of: robot.readout, matching: find.text(text));
      expect(inReadout('Latest'), findsOneWidget);
      expect(inReadout('92.5'), findsOneWidget);
      expect(inReadout('88.25'), findsNothing);
      expect(inReadout('107.5'), findsNothing);
      expect(inReadout('—'), findsOneWidget);
    });

    testWidgets('several series fold for a thousand, which has four digits', (
      tester,
    ) async {
      phone(tester);
      // Beside each other the four have room for three digits at this scale.
      await pumpChart(
        tester,
        textScale: 1.5,
        series: [
          for (var slot = 0; slot < 4; slot++)
            SeriesPlotSeries(
              data: chartSeriesOf([chartToday - 1, chartToday], [950, 1000]),
              name: 'A',
              slot: slot,
            ),
        ],
      );
      final cells = find.descendant(
        of: find.byKey(SeriesPlotRobot.readoutKey),
        matching: find.text('1000'),
      );
      expect(cells, findsNWidgets(4));
      for (final cell in tester.renderObjectList<RenderBox>(cells)) {
        expect(
          cell.size.width,
          greaterThanOrEqualTo(cell.getMaxIntrinsicWidth(double.infinity)),
        );
      }
    });

    testWidgets('several series: a cell per series, "—" where a day has none', (
      tester,
    ) async {
      phone(tester);
      final chest = SeriesPlotSeries(
        data: chartSeriesOf([chartToday - 10, chartToday], [107.8, 108]),
        name: 'Chest',
        slot: 1,
      );
      final robot = await pumpChart(tester, series: [weight, chest]);
      expect(find.text('Latest'), findsOneWidget);
      expect(find.text('Chest'), findsOneWidget);
      expect(find.text('108'), findsOneWidget);
      final rest = tester.getRect(robot.readout);

      cursor.value = weight.data.days[weight.data.days.length - 3];
      await tester.pump();
      expect(find.text('—'), findsOneWidget);
      expect(robot.closeButton, findsOneWidget);
      expect(tester.getRect(robot.readout), rest);
    });

    testWidgets('several series keep the readout\'s rect while reading, in '
        'German at 2.0', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: [weight, chest()],
        locale: const Locale('de'),
        textScale: 2.0,
      );
      final readout = tester.getRect(robot.readout);
      final plot = tester.getRect(robot.plot);
      for (final fraction in [0.05, 0.5, 0.97]) {
        await robot.tapAt(fraction);
        expect(cursor.value, isNotNull);
        expect(tester.getRect(robot.readout), readout);
        expect(tester.getRect(robot.plot), plot);
      }
      await tester.tap(robot.closeButton);
      await tester.pump();
      expect(cursor.value, isNull);
      expect(tester.getRect(robot.readout), readout);
    });

    for (final (locale, scale) in [('en', 1.0), ('de', 2.0)]) {
      testWidgets('the reading caption is whole in $locale at $scale', (
        tester,
      ) async {
        phone(tester);
        final words = chartWords(locale);
        final robot = await pumpChart(
          tester,
          locale: Locale(locale),
          textScale: scale,
        );
        for (final fraction in [0.05, 0.3, 0.5, 0.75, 0.97]) {
          await robot.tapAt(fraction);
          final captions = find.descendant(
            of: robot.readout,
            matching: find.textContaining(words.date(cursor.value!)),
          );
          expect(captions, findsWidgets);
          for (final element in captions.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            expect(paragraph.didExceedMaxLines, isFalse);
          }
        }
      });
    }

    for (final several in [false, true]) {
      testWidgets('the close button takes a tap anywhere in its 48 dp box, '
          '${several ? 'several series' : 'one series'}', (tester) async {
        phone(tester);
        final robot = await pumpChart(
          tester,
          series: several ? [weight, chest()] : [weight],
        );
        await robot.tapAt(0.5);
        final box = tester.getRect(robot.closeButton);
        expect(box.size, Size.square(FormMetrics.trailingButtonSize));
        final readout = tester.getRect(robot.readout);
        expect(readout.intersect(box), box);
        // 4 dp in: the box's outermost corner lies under the card's rounded
        // one, which takes no tap.
        for (final corner in [
          box.topLeft + const Offset(4, 4),
          box.topRight + const Offset(-4, 4),
          box.bottomLeft + const Offset(4, -4),
          box.bottomRight + const Offset(-4, -4),
        ]) {
          await robot.tapAt(0.5);
          expect(cursor.value, isNotNull);
          await tester.tapAt(corner);
          await tester.pump();
          expect(cursor.value, isNull, reason: '$corner');
        }
      });
    }

    for (final dark in [false, true]) {
      testWidgets('a day being read meets the tap-target and contrast '
          'guidelines, ${dark ? 'dark' : 'light'}', (tester) async {
        phone(tester);
        final handle = tester.ensureSemantics();
        for (final series in [
          [weight],
          [weight, chest()],
        ]) {
          final robot = await pumpChart(tester, series: series, dark: dark);
          await robot.tapAt(0.5);
          expect(robot.closeButton, findsOneWidget);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          cursor.value = null;
          await tester.pump();
        }
        handle.dispose();
      });
    }
  });

  group('reference lines (§17.3)', () {
    const start = SeriesPlotReference(value: 95, name: 'Start');

    /// The plot's texts whose box [holds] keeps.
    List<({String text, Rect rect})> textsWhere(
      SeriesPlotRobot robot,
      bool Function(Rect rect) holds,
    ) => [
      for (final element
          in find
              .descendant(of: robot.plot, matching: find.byType(Text))
              .evaluate())
        if (robot.tester.getRect(find.byElementPredicate((e) => e == element))
            case final rect when holds(rect))
          (text: _wordsOf(element.widget as Text), rect: rect),
    ];

    /// The labels' column: the texts beside the painted plot.
    List<({String text, Rect rect})> column(SeriesPlotRobot robot) {
      final plot = robot.plotRect;
      return textsWhere(
        robot,
        (rect) => rect.left >= plot.right && rect.center.dy <= plot.bottom,
      );
    }

    /// The key: the texts under the plot's box and its date row.
    List<({String text, Rect rect})> key(
      SeriesPlotRobot robot, {
      double scale = 1,
    }) {
      final top =
          robot.tester.getTopLeft(robot.plot).dy +
          ChartMetrics.plotHeight +
          ChartMetrics.axisGap +
          FormMetrics.captionLineHeight *
              math.min(scale, ChartMetrics.readoutMaxTextScale);
      return textsWhere(robot, (rect) => rect.top >= top);
    }

    testWidgets('a goal\'s number and each line\'s near it are all printed, '
        'moved apart, and any goes over a gridline\'s (L95)', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        references: const [
          SeriesPlotReference(value: 90.1),
          SeriesPlotReference(value: 95.9),
          SeriesPlotReference(value: 96.1),
        ],
      );
      final geometry = plotPainter(robot).geometry;
      expect(geometry.fit.ticks, contains(96));
      expect(geometry.referenceYs, everyElement(isNotNull));
      final texts = [for (final one in column(robot)) one.text];
      expect(texts, containsAll(['90', '90.1', '95.9', '96.1']));
      expect(texts, isNot(contains('96')));
      expect(geometry.leaders!.computeMetrics(), hasLength(4));
    });

    testWidgets('of two goals side by side both are printed, the higher one '
        'above (L95)', (tester) async {
      phone(tester);
      SeriesPlotSeries of(int slot, double goal) =>
          SeriesPlotSeries(data: weight.data, slot: slot, goal: goal);
      final robot = await pumpChart(tester, series: [of(0, 91), of(1, 91.1)]);
      final [upper] = column(robot).where((one) => one.text == '91.1').toList();
      final [lower] = column(robot).where((one) => one.text == '91').toList();
      expect(
        lower.rect.top - upper.rect.top,
        greaterThanOrEqualTo(FormMetrics.captionLineHeight - 1e-6),
      );
      final marks = plotPainter(robot).geometry.marks;
      expect(marks.map((one) => one.goalY), everyElement(isNotNull));

      await pumpChart(tester, series: [of(0, 91), of(1, 97)]);
      expect([
        for (final one in column(robot)) one.text,
      ], containsAll(['91', '97']));
    });

    testWidgets('six lines in German at 2.0 on 360 dp: no two numbers nearer '
        'than a line, and nothing overflows', (tester) async {
      phone(tester);
      late SeriesPlotRobot robot;
      final errors = await layoutErrorsDuring(() async {
        robot = await pumpChart(
          tester,
          series: [weight, chest()],
          locale: const Locale('de'),
          textScale: 2,
          average: false,
          references: const [
            SeriesPlotReference(value: 95.25, name: 'Ausgangsgewicht'),
            SeriesPlotReference(value: 93, name: 'Zwischenziel im Frühjahr'),
            SeriesPlotReference(value: -999999999999999),
            SeriesPlotReference(
              value: 999999999999999,
              name: 'Obergrenze laut Arztbericht 2026',
            ),
            SeriesPlotReference(value: 100, name: 'Höchststand'),
            SeriesPlotReference(value: 100.5),
          ],
        );
      });
      expect(errors, isEmpty);
      final centres = [for (final one in column(robot)) one.rect.center.dy]
        ..sort();
      expect(centres.length, greaterThan(2));
      for (var i = 1; i < centres.length; i++) {
        expect(
          centres[i] - centres[i - 1],
          greaterThanOrEqualTo(
            FormMetrics.captionLineHeight * ChartMetrics.readoutMaxTextScale -
                1e-6,
          ),
        );
      }
      final plot = tester.getRect(robot.plot);
      final entries = key(robot, scale: 2);
      expect(entries, hasLength(10));
      for (final one in entries) {
        expect(one.rect.right, lessThanOrEqualTo(plot.right + 1e-6));
      }
    });

    testWidgets('the key lists them highest first, ties as given, an arrow '
        'where a line is out of reach', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        average: false,
        references: const [
          SeriesPlotReference(value: 20, name: 'Low'),
          start,
          SeriesPlotReference(value: 200),
          SeriesPlotReference(value: 95, name: 'Again'),
        ],
      );
      final entries = key(robot);
      expect(
        [for (final one in entries) one.text],
        ['200', 'Start', '95', 'Again', '95', 'Low', '20'],
      );
      final north = find.byIcon(Icons.north_rounded);
      expect(north, findsOneWidget);
      expect(find.byIcon(Icons.south_rounded), findsOneWidget);
      final far = entries.first.rect;
      expect(tester.getRect(north).right, lessThan(far.left));
      expect(tester.getCenter(north).dy, closeTo(far.center.dy, 1));
      final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
      expect(tester.widget<Icon>(north).color, scheme.outline);
    });

    testWidgets('the key\'s solid marks and the room between two entries grow '
        'with the text (L93)', (tester) async {
      phone(tester);
      for (final scale in [1.0, 2.0]) {
        final robot = await pumpChart(
          tester,
          textScale: scale,
          average: false,
          references: const [start, SeriesPlotReference(value: 93)],
        );
        final reason = '$scale';
        final ink = Theme.of(tester.element(robot.plot)).colorScheme.outline;
        final marks = [
          for (final element
              in find
                  .descendant(
                    of: robot.plot,
                    matching: find.byWidgetPredicate(
                      (widget) => widget is ColoredBox && widget.color == ink,
                    ),
                  )
                  .evaluate())
            tester.getRect(find.byElementPredicate((e) => e == element)),
        ];
        // One piece each: the line is solid.
        expect(marks, hasLength(2), reason: reason);
        final grown = math.min(scale, ChartMetrics.readoutMaxTextScale);
        for (final mark in marks) {
          expect(mark.width, closeTo(24 * grown, 1e-3), reason: reason);
          expect(mark.height, closeTo(1.5 * grown, 1e-3), reason: reason);
        }

        // Both entries stand on one line.
        final [_, number, second] = key(robot, scale: scale);
        expect(second.rect.top, closeTo(number.rect.top, 1e-3), reason: reason);
        expect(
          marks[1].left - number.rect.right,
          closeTo(ChartMetrics.referenceKeySpacing * scale, 1e-3),
          reason: reason,
        );
      }
    });

    testWidgets('a long name is cut and its number is whole', (tester) async {
      phone(tester);
      final name = 'W' * 32;
      final robot = await pumpChart(
        tester,
        textScale: 2,
        average: false,
        references: [SeriesPlotReference(value: 95.25, name: name)],
      );
      final [cut, number] = key(robot, scale: 2);
      double wholeWidthOf(String text) => tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find
                  .descendant(of: robot.plot, matching: find.text(text))
                  .last,
              matching: find.byType(RichText),
            ),
          )
          .getMaxIntrinsicWidth(double.infinity);
      expect(cut.text, name);
      expect(wholeWidthOf(name), greaterThan(cut.rect.width));
      expect(number.text, '95.25');
      expect(number.rect.width, closeTo(wholeWidthOf('95.25'), 1));
      expect(number.rect.right, closeTo(tester.getRect(robot.plot).right, 1));
    });

    testWidgets('the plot\'s height is the same loading, under a message, '
        'loaded and over another range', (tester) async {
      phone(tester);
      const references = [
        start,
        SeriesPlotReference(value: 93),
        SeriesPlotReference(value: 90.5, name: 'A longer name than most'),
        SeriesPlotReference(value: 80, name: 'Somewhere below'),
      ];
      for (final scale in [1.0, 2.0]) {
        final heights = <double>[];
        Future<void> measure({
          bool loading = false,
          Widget? message,
          int? startDay,
          List<SeriesPlotSeries>? series,
        }) async {
          final robot = await pumpChart(
            tester,
            textScale: scale,
            references: references,
            loading: loading,
            message: message,
            startDay: startDay,
            series: series,
          );
          heights.add(tester.getSize(robot.plot).height);
        }

        await measure(loading: true);
        expect(find.byIcon(Icons.south_rounded), findsNothing);
        await measure();
        expect(find.byIcon(Icons.south_rounded), findsOneWidget);
        await measure(startDay: chartToday - 30);
        await measure(message: const SeriesPlotMessage(title: 'Nothing'));
        // A range that holds no value.
        await measure(
          startDay: chartToday - 5,
          series: [
            SeriesPlotSeries(data: chartSeriesOf([chartToday - 90], [92])),
          ],
        );
        expect(heights.toSet(), hasLength(1), reason: '$scale: $heights');
        expect(
          heights.first,
          greaterThan(222 + ChartMetrics.referenceKeyGap),
          reason: '$scale',
        );
      }
    });

    testWidgets('a line that moves builds a new axis and lets go of the read '
        'day; a new name keeps both', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        average: false,
        references: const [start],
      );
      final geometry = plotPainter(robot).geometry;
      cursor.value = chartToday - 40;
      await pumpChart(
        tester,
        average: false,
        references: const [SeriesPlotReference(value: 95, name: 'Limit')],
      );
      expect(plotPainter(robot).geometry, same(geometry));
      expect(cursor.value, chartToday - 40);
      expect([for (final one in key(robot)) one.text], ['Limit', '95']);

      await pumpChart(
        tester,
        average: false,
        references: const [SeriesPlotReference(value: 94, name: 'Limit')],
      );
      expect(plotPainter(robot).geometry, isNot(same(geometry)));
      expect(cursor.value, isNull);
    });

    testWidgets('drawn in one call under every mark of a line chart', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        references: const [start, SeriesPlotReference(value: 93)],
      );
      final plot = plotPainter(robot);
      final canvas = _RecordingCanvas();
      plot.paint(canvas, plot.geometry.size);
      final path = plot.geometry.referencePath;
      final at = [
        for (var i = 0; i < canvas.arguments.length; i++)
          if (identical(canvas.arguments[i].first, path)) i,
      ];
      expect(at, [1], reason: 'after the grid, before the goal and the marks');
      final paint = canvas.arguments[1][1]! as Paint;
      final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
      expect(paint.color, isSameColorAs(scheme.outline));
      expect(
        paint.strokeWidth,
        plot.geometry.snapWidth(ChartMetrics.referenceLineWidth),
      );
    });

    testWidgets('over bars it is one stroke in `onSurface`, above the bars and '
        'under the goal, with paints made before the paint (L90, L92)', (
      tester,
    ) async {
      phone(tester);
      final days = [for (var d = 30; d >= 0; d -= 3) chartToday - d];
      final robot = await pumpChart(
        tester,
        series: [
          SeriesPlotSeries(
            data: chartSeriesOf(days, [
              for (var i = 0; i < days.length; i++) 10.0 + i,
            ]),
            goal: 15,
          ),
        ],
        startDay: chartToday - 30,
        average: false,
        kind: ChartKind.bar,
        references: const [SeriesPlotReference(value: 8, name: 'Least')],
      );
      final plot = plotPainter(robot);
      final canvas = _RecordingCanvas();
      plot.paint(canvas, plot.geometry.size);
      int firstOf(Path path) => canvas.arguments.indexWhere(
        (arguments) => identical(arguments.first, path),
      );
      final marks = plot.geometry.marks.single as SeriesPlotBars;
      final path = plot.geometry.referencePath!;
      final at = firstOf(path);
      expect(at, greaterThan(firstOf(marks.bars)));
      expect(at + 1, firstOf(marks.goal));
      final line = canvas.arguments[at][1]! as Paint;
      final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
      expect(line.color, isSameColorAs(scheme.onSurface));
      expect(
        line.strokeWidth,
        plot.geometry.snapWidth(ChartMetrics.referenceLineWidth),
      );
      final again = _RecordingCanvas();
      plot.paint(again, plot.geometry.size);
      for (var i = 0; i < canvas.paints.length; i++) {
        expect(again.paints[i], same(canvas.paints[i]));
      }
    });

    testWidgets('its mark in the key wears the ink the line has, on every bar '
        'chart and before there is a plot', (tester) async {
      phone(tester);
      const message = SeriesPlotMessage(title: 'No');
      for (final (kind, series, days, loading, message) in [
        (ChartKind.line, [weight], 365, false, null),
        (ChartKind.line, [weight], 365, true, null),
        (ChartKind.line, [weight], 365, false, message),
        (ChartKind.bar, [weight], 30, false, null),
        (ChartKind.bar, [weight], 365, false, null),
        (ChartKind.bar, [weight, chest()], 365, false, null),
        (ChartKind.bar, [weight], 30, true, null),
        (ChartKind.bar, [weight], 30, false, message),
      ]) {
        final robot = await pumpChart(
          tester,
          series: series,
          kind: kind,
          startDay: chartToday - days,
          loading: loading,
          message: message,
          references: const [start],
        );
        final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
        final ink = kind == ChartKind.bar ? scheme.onSurface : scheme.outline;
        expect(
          find.descendant(
            of: robot.plot,
            matching: find.byWidgetPredicate(
              (widget) => widget is ColoredBox && widget.color == ink,
            ),
          ),
          findsOneWidget,
          reason:
              '${kind.name}, ${series.length} over $days, loading $loading, '
              'message ${message != null}',
        );
      }
    });

    testWidgets('a line on every gridline is a chart, not an empty range', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(tester);
      final ticks = plotPainter(robot).geometry.fit.ticks;
      await pumpChart(
        tester,
        references: [
          for (final tick in ticks) SeriesPlotReference(value: tick),
        ],
      );
      expect(find.text('No values in this range'), findsNothing);
      expect(robot.plotLayer, findsOneWidget);
    });

    testWidgets('goals alone on every gridline are a chart too', (
      tester,
    ) async {
      phone(tester);
      final data = chartSeriesOf(
        [chartToday - 2, chartToday - 1, chartToday],
        [90, 91, 92],
      );
      Future<SeriesPlotRobot> pump(List<double?> goals) => pumpChart(
        tester,
        startDay: chartToday - 30,
        average: false,
        series: [
          for (final (slot, goal) in goals.indexed)
            SeriesPlotSeries(data: data, slot: slot, goal: goal),
        ],
      );
      final robot = await pump([null]);
      final ticks = plotPainter(robot).geometry.fit.ticks;
      await pump(ticks);
      expect(plotPainter(robot).geometry.fit.ticks, isEmpty);
      expect(find.text('No values in this range'), findsNothing);
    });

    testWidgets('a line at zero over bars takes zero\'s gridline: its "0" '
        'stands on the baseline, which stays', (tester) async {
      phone(tester);
      final days = [for (var d = 30; d >= 0; d -= 3) chartToday - d];
      final robot = await pumpChart(
        tester,
        series: [
          SeriesPlotSeries(
            data: chartSeriesOf(days, [
              for (var i = 0; i < days.length; i++) i.isEven ? 10.0 : -10.0,
            ]),
          ),
        ],
        startDay: chartToday - 30,
        average: false,
        kind: ChartKind.bar,
        references: const [SeriesPlotReference(value: 0, name: 'Even')],
      );
      final geometry = plotPainter(robot).geometry;
      expect(geometry.fit.references.single, SeriesGoalPlace.inReach);
      expect(geometry.fit.ticks, isNot(contains(0)));
      final baseline = geometry.baseline!.getBounds();
      expect(baseline.width, closeTo(robot.plotRect.width, 1e-3));
      final y = geometry.referenceYs.single!;
      expect(y, closeTo(baseline.center.dy, 0.5));
      final zero = column(robot).where((one) => one.text == '0').single;
      expect(zero.rect.center.dy - robot.plotRect.top, closeTo(y, 1));
    });

    testWidgets('a value that is not finite blanks nothing and is no new axis '
        'on the next build', (tester) async {
      phone(tester);
      for (final value in [double.nan, double.infinity]) {
        final references = [SeriesPlotReference(value: value), start];
        final robot = await pumpChart(tester, references: references);
        final geometry = plotPainter(robot).geometry;
        expect(geometry.referenceYs, [isNull, isNotNull]);
        cursor.value = chartToday - 40;
        await pumpChart(tester, references: [...references]);
        await tester.pump();
        expect(plotPainter(robot).geometry, same(geometry), reason: '$value');
        expect(cursor.value, chartToday - 40, reason: '$value');
      }
    });

    testWidgets('a value that is not finite is not in the key, and a chart '
        'with no other line has no key', (tester) async {
      phone(tester);
      final bare = await pumpChart(tester, average: false);
      final height = tester.getSize(bare.plot).height;
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        final far = SeriesPlotReference(value: value, name: 'Nowhere');
        final robot = await pumpChart(
          tester,
          average: false,
          references: [far, start],
        );
        expect(
          [for (final one in key(robot)) one.text],
          ['Start', '95'],
          reason: '$value',
        );
        await pumpChart(tester, average: false, references: [far]);
        expect(key(robot), isEmpty, reason: '$value');
        expect(tester.getSize(robot.plot).height, height, reason: '$value');
      }
    });

    testWidgets('under a small text scale an arrow\'s box is as wide as a '
        'line\'s mark', (tester) async {
      phone(tester);
      late SeriesPlotRobot robot;
      final errors = await layoutErrorsDuring(() async {
        robot = await pumpChart(
          tester,
          textScale: 0.85,
          average: false,
          references: const [start, SeriesPlotReference(value: 200)],
        );
      });
      expect(errors, isEmpty);
      final entries = key(robot, scale: 0.85);
      expect([for (final one in entries) one.text], ['200', 'Start', '95']);
      final plot = tester.getRect(robot.plot);
      expect(
        entries.first.rect.left - plot.left,
        closeTo(
          ChartMetrics.computedKeyMarkWidth * 0.85 + ChartMetrics.legendMarkGap,
          1e-3,
        ),
      );
    });

    testWidgets('the key is no node: the plot\'s sentence names the lines', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await pumpChart(tester, references: const [start]);
      expect(find.text('Start'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Start')), findsNothing);
      handle.dispose();
    });
  });

  group('the label column (polish.md §7)', () {
    const kinds = SeriesPlotLevelKind.values;

    /// A month of days with a goal and the four flat lines at its own figures,
    /// as the page hands them.
    SeriesPlotSeries lined({
      ChartSeriesData? data,
      double? goal = 92,
      int slot = 0,
    }) {
      final shown = data ?? weight.data;
      final facts = shown.factsBetween(chartToday - 30, chartToday);
      return SeriesPlotSeries(
        data: shown,
        name: 'Weight',
        goal: goal,
        slot: slot,
        levels: [
          for (final (at, value) in [
            facts.average!,
            facts.median!,
            facts.low!,
            facts.high!,
          ].indexed)
            SeriesPlotLevel(kind: kinds[at], value: value),
        ],
      );
    }

    Future<SeriesPlotRobot> pumpMonth(
      WidgetTester tester,
      List<SeriesPlotSeries> series, {
      double textScale = 1,
      Locale locale = const Locale('en'),
      ChartKind kind = ChartKind.line,
      List<SeriesPlotReference> references = const [],
    }) => pumpChart(
      tester,
      series: series,
      startDay: chartToday - 30,
      textScale: textScale,
      locale: locale,
      kind: kind,
      references: references,
    );

    /// The column's texts, each with its box.
    Map<String, Rect> column(SeriesPlotRobot robot) => {
      for (final element
          in find
              .descendant(of: robot.plot, matching: find.byType(Text))
              .evaluate())
        if (robot.tester.getRect(find.byElementPredicate((e) => e == element))
            case final rect
            when rect.left >= robot.plotRect.right &&
                rect.top < robot.plotRect.bottom + 4)
          _wordsOf(element.widget as Text): rect,
    };

    testWidgets('one value\'s flat lines each say their name and their number, '
        'rounded as the facts are, from 8 after the plot (L94, L101)', (
      tester,
    ) async {
      phone(tester);
      for (final kind in ChartKind.values) {
        final robot = await pumpMonth(tester, [lined()], kind: kind);
        final labels = column(robot);
        final facts = weight.data.factsBetween(chartToday - 30, chartToday);
        expect(facts.average, isNot(93.1), reason: 'it has more decimals');
        expect(
          labels.keys,
          containsAll([
            'Average 93.1',
            'Median 93.1',
            'Low 92.5',
            'High 93.5',
            '92',
          ]),
          reason: kind.name,
        );
        final left = robot.plotRect.right + 8;
        for (final MapEntry(key: text, value: rect) in labels.entries) {
          // The flag's pole stands where the texts begin.
          expect(
            rect.left,
            closeTo(text == '92' ? left - 2.5 + 14 + 2 : left, 1e-3),
            reason: text,
          );
        }
        expect(
          tester.getRect(find.byIcon(Icons.flag_rounded)).left,
          closeTo(left - 2.5, 1e-3),
        );
        final number =
            (tester.widget<Text>(find.text('Low 92.5')).textSpan! as TextSpan)
                .children!
                .single;
        final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
        expect(number.style!.color, isSameColorAs(scheme.onSurface));
        expect(number.style!.fontWeight, FontWeight.w500);
        // The widest ends at the card's content.
        expect(
          labels.values.map((rect) => rect.right).reduce(math.max),
          closeTo(tester.getRect(robot.plot).right, 0.01),
        );
      }
    });

    testWidgets(
      'six lines at 1.3: every one has its label, a line apart and on '
      'the plot (L95)',
      (tester) async {
        phone(tester);
        for (final locale in ['en', 'de', 'ro']) {
          late SeriesPlotRobot robot;
          final errors = await layoutErrorsDuring(() async {
            robot = await pumpMonth(
              tester,
              [lined(goal: 93)],
              textScale: 1.3,
              locale: Locale(locale),
              references: const [SeriesPlotReference(value: 93.2)],
            );
          });
          expect(errors, isEmpty);
          final words = chartWords(locale);
          final labels = column(robot);
          expect(
            labels.keys,
            containsAll([
              '${words.average} ${words.value(93.1)}',
              '${words.median} ${words.value(93.1)}',
              '${words.low} ${words.value(92.5)}',
              '${words.high} ${words.value(93.5)}',
              '93',
              words.value(93.2),
            ]),
            reason: locale,
          );
          final centres = [for (final rect in labels.values) rect.center.dy]
            ..sort();
          for (var i = 1; i < centres.length; i++) {
            expect(centres[i] - centres[i - 1], greaterThan(23.4 - 1e-3));
          }
          expect(centres.first, greaterThan(robot.plotRect.top - 1e-3));
          expect(centres.last, lessThan(robot.plotRect.bottom + 1e-3));
        }
      },
    );

    testWidgets(
      'twelve lines on bars: every label stands, a line apart and in '
      'the lines\' order, over the date row, at every text scale (L112, L113)',
      (tester) async {
        phone(tester);
        const lines = [92.7, 94.5, 60.0, 30.0, 12.0, 75.0];
        for (final locale in ['en', 'de', 'ro']) {
          for (final scale in [1.0, 1.3, 2.0]) {
            late SeriesPlotRobot robot;
            final errors = await layoutErrorsDuring(() async {
              robot = await pumpMonth(
                tester,
                [lined(goal: 92)],
                textScale: scale,
                locale: Locale(locale),
                kind: ChartKind.bar,
                references: [
                  for (final value in lines) SeriesPlotReference(value: value),
                ],
              );
            });
            final reason = '$locale at $scale';
            expect(errors, isEmpty, reason: reason);
            final words = chartWords(locale);
            final labels = column(robot);
            final order = [
              words.value(94.5),
              '${words.high} ${words.value(93.5)}',
              '${words.median} ${words.value(93.1)}',
              '${words.average} ${words.value(93.1)}',
              words.value(92.7),
              '${words.low} ${words.value(92.5)}',
              '92',
              '75',
              '60',
              '30',
              '12',
              '0',
            ];
            expect(labels.keys, containsAll(order), reason: reason);
            final centres = [for (final text in order) labels[text]!.center.dy];
            for (var at = 1; at < centres.length; at++) {
              expect(
                centres[at] - centres[at - 1],
                greaterThanOrEqualTo(204 / 11.5 - 0.01),
                reason: '$reason, ${order[at]}',
              );
            }
            expect(
              labels[order.last]!.bottom,
              lessThanOrEqualTo(tester.getRect(robot.plot).top + 204 + 0.01),
              reason: reason,
            );
          }
        }
      },
    );

    testWidgets('past nine lines the column\'s text shrinks to fit, the date '
        'row\'s and an out-of-reach goal\'s there do not (L112)', (
      tester,
    ) async {
      phone(tester);
      for (final (references, scale) in [
        (3, 1.3),
        (4, 1.3),
        (5, 204 / 18 / 9.5),
        (6, 204 / 18 / 10.5),
      ]) {
        final robot = await pumpMonth(
          tester,
          [lined(goal: 9000)],
          textScale: 2,
          kind: ChartKind.bar,
          references: [
            for (var at = 0; at < references; at++)
              SeriesPlotReference(value: 10.5 + 11 * at),
          ],
        );
        double scaleOf(Finder text) =>
            tester.widget<Text>(text).textScaler!.scale(13) / 13;
        for (final text in ['0', '10.5', 'Low 92.5']) {
          expect(
            // A reference line's number stands in the key too, after this one.
            scaleOf(find.text(text).first),
            closeTo(scale, 1e-9),
            reason: '$text, $references',
          );
        }
        expect(
          tester.getSize(find.text('0')).height,
          closeTo(18 * scale, 0.01),
        );
        final goal = find.text('9000');
        expect(scaleOf(goal), closeTo(1.3, 1e-9));
        expect(
          tester.getCenter(goal).dy,
          greaterThan(robot.plotRect.bottom + 4),
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.north_rounded)).size,
          closeTo(18.2, 1e-9),
        );
      }
    });

    testWidgets('where the numbers would take over 0.36 of the card the lines '
        'say their names alone', (tester) async {
      phone(tester);
      final steps = chartSeriesOf(
        [for (var d = 30; d >= 0; d--) chartToday - d],
        [for (var d = 30; d >= 0; d--) 9000.0 + 10 * (d % 11) + d / 10],
      );
      final names = ['Average', 'Median', 'Low', 'High'];
      for (final (scale, numbered) in [(1.0, true), (1.3, false)]) {
        final robot = await pumpMonth(tester, [
          lined(data: steps, goal: null),
        ], textScale: scale);
        final labels = column(robot).keys;
        for (final name in names) {
          expect(
            labels.where((text) => text.startsWith('$name ')),
            hasLength(numbered ? 1 : 0),
            reason: '$name at $scale',
          );
          expect(labels.contains(name), !numbered, reason: '$name at $scale');
        }
        final plot = tester.getRect(robot.plot);
        expect(
          plot.right - robot.plotRect.right - 8,
          lessThanOrEqualTo(plot.width * ChartMetrics.levelGutterShare + 1e-3),
        );
      }
    });

    testWidgets('a goal out of reach stands on the date row: it widens the '
        'column and never takes the lines\' numbers', (tester) async {
      phone(tester);
      final robot = await pumpMonth(tester, [lined(goal: 10000000000000)]);
      final plot = tester.getRect(robot.plot);
      final goal = tester.getRect(find.text('10000000000000'));
      expect(goal.top, greaterThan(robot.plotRect.bottom));
      expect(goal.right, closeTo(plot.right, 0.01));
      expect(
        plot.right - robot.plotRect.right - 8,
        greaterThan(plot.width * 0.36),
      );
      expect(
        column(robot).keys,
        containsAll(['Average 93.1', 'Median 93.1', 'Low 92.5', 'High 93.5']),
      );
    });

    testWidgets(
      'the average is rounded by the window\'s measured values, never '
      'by one after today',
      (tester) async {
        phone(tester);
        final robot = await pumpChart(
          tester,
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf(
                [for (var d = 2; d >= 0; d--) chartToday - d, chartToday + 2],
                [93, 92, 92, 92.75],
                laterFrom: 3,
              ),
              levels: const [
                SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 277 / 3),
              ],
            ),
          ],
          startDay: chartToday - 10,
          endDay: chartToday + 5,
        );
        expect(column(robot).keys, contains('Average 92.3'));
      },
    );

    testWidgets('a wide reference number, and a goal\'s in its own weight, end '
        'at the card\'s content', (tester) async {
      phone(tester);
      final data = chartSeriesOf(
        [for (var d = 10; d >= 0; d--) chartToday - d],
        [for (var d = 10; d >= 0; d--) 1234560.0 + d],
      );
      for (final (goal, references) in [
        (null, const [SeriesPlotReference(value: 1234565.25)]),
        (1234565.25, const <SeriesPlotReference>[]),
      ]) {
        final robot = await pumpMonth(tester, [
          SeriesPlotSeries(data: data, goal: goal),
        ], references: references);
        expect(
          tester
              .getRect(
                find
                    .descendant(
                      of: robot.plot,
                      matching: find.text('1234565.25'),
                    )
                    .first,
              )
              .right,
          closeTo(tester.getRect(robot.plot).right, 0.01),
          reason: 'goal $goal',
        );
      }
    });

    testWidgets('a gridline\'s number and a line\'s name alone are said in the '
        'caption\'s ink and weight', (tester) async {
      phone(tester);
      final steps = chartSeriesOf(
        [for (var d = 30; d >= 0; d--) chartToday - d],
        [for (var d = 30; d >= 0; d--) 9000.0 + 10 * (d % 11) + d / 10],
      );
      final robot = await pumpMonth(tester, [
        SeriesPlotSeries(
          data: steps,
          levels: const [
            SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 9051.5),
          ],
        ),
      ], textScale: 1.3);
      final caption = seriesCaptionStyle(
        Theme.of(tester.element(robot.plot)).colorScheme,
      );
      final geometry = plotPainter(robot).geometry;
      final ticks = [
        for (final label in geometry.labels)
          if (label.role == SeriesPlotLabelRole.tick)
            chartWords().value(geometry.fit.ticks[label.index]),
      ];
      expect(ticks, isNotEmpty);
      for (final text in ['Average', ...ticks]) {
        final found = tester
            .widgetList<Text>(
              find.descendant(of: robot.plot, matching: find.text(text)),
            )
            .first;
        expect(found.style, caption, reason: text);
      }
    });

    testWidgets('a text whose line alone grows lays the column out again in a '
        'plot of the same size', (tester) async {
      phone(tester);
      final series = [lined()];
      Future<SeriesPlotGeometry> geometryAt(double lines) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
              ).copyWith(textScaler: _LineScaler(lines)),
              child: Scaffold(
                body: SeriesPlot(
                  key: SeriesPlotRobot.plotKey,
                  series: series,
                  startDay: chartToday - 30,
                  endDay: chartToday,
                  words: chartWords(),
                  cursor: cursor,
                  semanticsLabel: 'chart',
                ),
              ),
            ),
          ),
        );
        return plotPainter(SeriesPlotRobot(tester)).geometry;
      }

      final first = await geometryAt(1);
      expect(await geometryAt(1), same(first));
      final grown = await geometryAt(1.2);
      expect(grown.size, first.size);
      expect(grown.labelPitch, closeTo(18 * 1.2, 1e-9));
      expect(grown, isNot(same(first)));
      expect([
        for (final label in grown.labels) label.placedY,
      ], isNot([for (final label in first.labels) label.placedY]));
    });

    testWidgets('several values have no label at their flat lines (L107)', (
      tester,
    ) async {
      phone(tester);
      for (final kind in ChartKind.values) {
        final robot = await pumpMonth(tester, [
          lined(),
          lined(goal: 94, slot: 1),
        ], kind: kind);
        final labels = column(robot).keys;
        expect(labels, containsAll(['92', '94']));
        expect(labels.where((text) => text.contains(RegExp('[A-Z]'))), isEmpty);
      }
    });

    testWidgets('the column and the date row stop growing at 1.3, the key does '
        'not (L104)', (tester) async {
      phone(tester);
      Future<(double, double, double)> heights(double scale) async {
        await pumpMonth(tester, [lined()], textScale: scale);
        double heightOf(String text) => tester
            .renderObject<RenderBox>(
              find.descendant(
                of: find.text(text),
                matching: find.byType(RichText),
              ),
            )
            .size
            .height;
        return (
          heightOf('Low 92.5'),
          heightOf('Dec'),
          heightOf('Trend, 7 days'),
        );
      }

      final large = await heights(1.3);
      final largest = await heights(2);
      expect(large.$1, closeTo(18 * 1.3, 0.5));
      expect(largest.$1, large.$1);
      expect(largest.$2, large.$2);
      expect(largest.$3, closeTo(36, 0.5));
    });

    testWidgets('with bold text the widest label still ends inside the card', (
      tester,
    ) async {
      phone(tester);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      Future<double> widest() async {
        final robot = await pumpMonth(tester, [lined()]);
        final right = column(
          robot,
        ).values.map((rect) => rect.right).reduce(math.max);
        expect(right, closeTo(tester.getRect(robot.plot).right, 0.01));
        return robot.plotRect.width;
      }

      final regular = await widest();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(boldText: true);
      expect(await widest(), lessThan(regular));
    });

    testWidgets('a new text scale lays the plot out again, a day read does '
        'not', (tester) async {
      phone(tester);
      SeriesPlotGeometry geometry(SeriesPlotRobot robot) =>
          plotPainter(robot).geometry;
      final series = [lined()];
      final robot = await pumpMonth(tester, series);
      final first = geometry(robot);
      expect(first.labelPitch, 18);
      await robot.dragAcross(0.2, 0.8);
      expect(cursor.value, isNotNull);
      expect(geometry(robot), same(first));
      expect(geometry(await pumpMonth(tester, series)), same(first));
      final grown = geometry(await pumpMonth(tester, series, textScale: 1.3));
      expect(grown, isNot(same(first)));
      expect(grown.labelPitch, closeTo(18 * 1.3, 1e-9));
      final largest = geometry(await pumpMonth(tester, series, textScale: 2));
      expect(largest, same(grown), reason: 'its text stopped growing');
    });

    testWidgets('the leaders are the last stroke, 1 thick with round caps in '
        'their own ink, and none where no label moved', (tester) async {
      phone(tester);
      for (final kind in ChartKind.values) {
        final robot = await pumpMonth(tester, [lined()], kind: kind);
        final SeriesPlotPainter(:geometry, :inks) = plotPainter(robot);
        final canvas = _RecordingCanvas();
        plotPainter(robot).paint(canvas, geometry.size);
        expect(canvas.arguments.last.first, same(geometry.leaders));
        final paint = canvas.arguments.last[1]! as Paint;
        expect(paint.color, isSameColorAs(inks.leader));
        expect(paint.strokeWidth, 1);
        expect(paint.strokeCap, StrokeCap.round);
      }
      final bare = await pumpMonth(tester, [weightNoGoal]);
      expect(plotPainter(bare).geometry.leaders, isNull);
    });

    testWidgets('no label is a node of its own (§13)', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await pumpMonth(tester, [lined()]);
      expect(find.text('Low 92.5'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Average|Median|Low')), findsNothing);
      handle.dispose();
    });
  });

  group('the strokes (polish.md §3, §5, §6, §9)', () {
    const levels = [
      SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 94),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: 96),
    ];

    /// Each path, row of dots and end mark the plot paints, by name, in the
    /// order it is painted: the days' dots are two rows, their rings first, an
    /// end mark is two shapes and a trend's edge is its path in the ground. With [between] the bridges, the later
    /// line and its rings are named too.
    List<(String, Paint)> strokesOf(
      SeriesPlotRobot robot, {
      bool between = false,
    }) {
      final plot = plotPainter(robot);
      final geometry = plot.geometry;
      final canvas = _RecordingCanvas();
      plot.paint(canvas, geometry.size);
      String? nameOf(List<Object?> call) {
        final path = call.first;
        for (final (at, marks) in geometry.marks.indexed) {
          final levelDots = marks.levelDots;
          if (levelDots != null &&
              call.any((one) => identical(one, levelDots))) {
            return 'level dots $at';
          }
          if (marks is! SeriesPlotLine) continue;
          if (call.any((one) => identical(one, marks.dots))) return 'dots $at';
          if (path is Offset && path == marks.latest ||
              path is RRect &&
                  (path == marks.latestSquare ||
                      path == marks.latestSquareRing)) {
            return 'end $at';
          }
        }
        if (path is! Path) return null;
        if (identical(path, geometry.referencePath)) return 'references';
        for (final (at, marks) in geometry.marks.indexed) {
          final name = identical(path, marks.levels)
              ? 'levels'
              : identical(path, marks.goal)
              ? 'goal'
              : identical(path, marks.average)
              ? (call[1]! as Paint).color.toARGB32() ==
                        plot.inks.ground.toARGB32()
                    ? 'edge'
                    : 'trend'
              : switch (marks) {
                  SeriesPlotLine() =>
                    identical(path, marks.measured)
                        ? 'values'
                        : !between
                        ? null
                        : identical(path, marks.bridges)
                        ? 'bridges'
                        : identical(path, marks.later)
                        ? 'later'
                        : identical(path, marks.laterDots)
                        ? 'later rings'
                        : null,
                  SeriesPlotBars() =>
                    identical(path, marks.bars) ? 'values' : null,
                };
          if (name != null) return '$name $at';
        }
        return null;
      }

      return [
        for (final call in canvas.arguments)
          if (nameOf(call) case final name?)
            (name, call.whereType<Paint>().single),
      ];
    }

    /// Two series, the first swinging far wider than the second.
    List<SeriesPlotSeries> two({List<SeriesPlotLevel> levels = levels}) => [
      SeriesPlotSeries(
        data: chartSeriesOf(
          [for (var d = 365; d >= 0; d--) chartToday - d],
          [for (var d = 365; d >= 0; d--) d.isEven ? 100 : 88],
        ),
        goal: 98,
        levels: levels,
      ),
      SeriesPlotSeries(
        data: chartSeriesOf(
          [for (var d = 365; d >= 0; d--) chartToday - d],
          [for (var d = 365; d >= 0; d--) 92 + d / 365],
        ),
        slot: 1,
        levels: levels,
      ),
    ];

    testWidgets('on a line chart: the reference lines, the flat lines, then '
        'each series\' goal, values, trend and end mark', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: two(),
        references: const [SeriesPlotReference(value: 95)],
      );
      final strokes = strokesOf(robot);
      expect(
        [for (final (name, _) in strokes) name],
        [
          'references',
          'level dots 1',
          'levels 1',
          'level dots 0',
          'levels 0',
          'values 1',
          'trend 1',
          'end 1',
          'end 1',
          'goal 0',
          'values 0',
          'edge 0',
          'trend 0',
          'end 0',
          'end 0',
        ],
      );
      final SeriesPlotPainter(:geometry, :inks) = plotPainter(robot);
      for (final (at, width, color) in [
        (
          0,
          geometry.snapWidth(ChartMetrics.referenceLineWidth),
          inks.reference,
        ),
        (
          3,
          geometry.snapWidth(ChartMetrics.extremesDotWidth),
          inks.computedOf(0),
        ),
        (4, geometry.snapWidth(ChartMetrics.statLineWidth), inks.computedOf(0)),
        (5, ChartMetrics.measuredLineWidth, inks.of(1)),
        (6, ChartMetrics.trendLineWidthSeveral, inks.strongOf(1)),
        (9, geometry.snapWidth(ChartMetrics.goalLineWidth), inks.of(0)),
        (10, ChartMetrics.measuredLineWidth, inks.of(0)),
        (11, 2.0, inks.ground),
        (12, ChartMetrics.trendLineWidthSeveral, inks.strongOf(0)),
      ]) {
        expect(strokes[at].$2.strokeWidth, width, reason: '$at');
        expect(strokes[at].$2.color, isSameColorAs(color), reason: '$at');
      }
      expect(strokes[3].$2.strokeCap, StrokeCap.round);
      expect(strokes[4].$2.strokeCap, StrokeCap.butt);
      for (final at in [11, 12]) {
        expect(strokes[at].$2.strokeCap, StrokeCap.butt);
        expect(strokes[at].$2.strokeJoin, StrokeJoin.round);
      }
    });

    testWidgets('the trend lies on the values and under the dots and the end '
        'mark, calm or noisy (L98)', (tester) async {
      phone(tester);
      final year = [
        for (var d = 365; d >= 0; d--)
          if (d < 100 || d > 130 || d == 115) chartToday - d,
      ];
      final sparse = [for (var d = 30; d >= 0; d -= 2) chartToday - d];
      for (final slot in [0, 1]) {
        for (final days in [year, sparse]) {
          for (final low in [88.0, 99.9]) {
            final robot = await pumpChart(
              tester,
              series: [
                SeriesPlotSeries(
                  data: chartSeriesOf(days, [
                    for (final (at, _) in days.indexed) at.isEven ? 100 : low,
                  ]),
                  slot: slot,
                ),
              ],
              startDay: days.first,
            );
            expect(
              [for (final (name, _) in strokesOf(robot)) name],
              [
                'values 0',
                // The axis fits the values, so each year here is a noisy one.
                if (days == year) 'edge 0',
                'trend 0',
                'dots 0',
                'dots 0',
                'end 0',
                'end 0',
              ],
              reason: 'slot $slot, ${days.length} days, low $low',
            );
          }
        }
      }
    });

    testWidgets('the goal, the bridges and the later line with its rings stand '
        'under the values (polish.md §9)', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [
                for (var d = 40; d >= 30; d--) chartToday - d,
                chartToday - 15,
                for (var d = 2; d >= 0; d--) chartToday - d,
                chartToday + 5,
              ],
              [for (var at = 0; at < 16; at++) 92 + at / 10],
              laterFrom: 15,
            ),
            goal: 93,
            levels: levels,
          ),
        ],
        startDay: chartToday - 40,
        endDay: chartToday + 10,
      );
      expect(
        [for (final (name, _) in strokesOf(robot, between: true)) name],
        [
          'level dots 0',
          'levels 0',
          'goal 0',
          'bridges 0',
          'later 0',
          'later rings 0',
          'later rings 0',
          'values 0',
          'trend 0',
          'dots 0',
          'dots 0',
          'end 0',
          'end 0',
        ],
      );
    });

    testWidgets('a day\'s dot stands in a ring of the ground and the latest '
        'value in its own, with no halo (L102)', (tester) async {
      phone(tester);
      for (final (slot, cap, width) in [
        (0, StrokeCap.round, 6.0),
        (1, StrokeCap.square, 5.5),
      ]) {
        final robot = await pumpChart(
          tester,
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf(
                [for (var d = 28; d >= 0; d -= 7) chartToday - d],
                [94, 93, 95, 92, 93],
              ),
              slot: slot,
            ),
          ],
          startDay: chartToday - 30,
          average: false,
        );
        final inks = plotPainter(robot).inks;
        final [ring, dot] = [
          for (final (name, paint) in strokesOf(robot))
            if (name == 'dots 0') paint,
        ];
        expect(dot.strokeWidth, width);
        expect(dot.color, isSameColorAs(inks.of(slot)));
        expect(ring.strokeWidth, width + 2 * 1.5);
        expect(ring.color, isSameColorAs(inks.ground));
        expect([dot.strokeCap, ring.strokeCap], [cap, cap]);
        expect(
          [
            for (final (name, paint) in strokesOf(robot))
              if (name == 'end 0') paint.color,
          ],
          [isSameColorAs(inks.ground), isSameColorAs(inks.of(slot))],
        );
        final canvas = _RecordingCanvas();
        plotPainter(robot).paint(canvas, plotPainter(robot).geometry.size);
        // 4.5 in a ring of 2; a square one stands half a dp inside both.
        expect([
          for (final call in canvas.arguments)
            if (call case [Offset _, final double radius, Paint _])
              radius
            else if (call case [final RRect shape, Paint _])
              shape.width / 2,
        ], slot == 0 ? [6.5, 4.5] : [6, 4]);
      }
    });

    testWidgets('one value\'s dense year is a thinner line; a month and a '
        'chart of several keep the full weight, with the trend on and off '
        '(L103, ER)', (tester) async {
      phone(tester);
      for (final (series, days, width) in [
        (two().sublist(0, 1), 365, 1.25),
        (two().sublist(0, 1), 30, 2.0),
        (two(), 365, 2.0),
      ]) {
        for (final average in [true, false]) {
          final robot = await pumpChart(
            tester,
            series: series,
            startDay: chartToday - days,
            average: average,
          );
          final reason = '${series.length} over $days, trend $average';
          for (final (name, paint) in strokesOf(robot)) {
            if (!name.startsWith('values')) continue;
            expect(paint.strokeWidth, width, reason: reason);
            expect(
              paint.color,
              isSameColorAs(
                plotPainter(robot).inks.of(int.parse(name.split(' ').last)),
              ),
              reason: reason,
            );
          }
        }
      }
    });

    testWidgets('in the dense strokes of two: as on a line chart, but for the '
        'reference lines, which stand over the values', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: two(
          levels: const [
            SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 40),
            SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: 80),
          ],
        ),
        kind: ChartKind.bar,
        startDay: chartToday - 365,
        references: const [SeriesPlotReference(value: 60)],
      );
      final strokes = strokesOf(robot);
      expect(
        [for (final (name, _) in strokes) name],
        [
          'level dots 1',
          'levels 1',
          'level dots 0',
          'levels 0',
          'values 1',
          'trend 1',
          'goal 0',
          'values 0',
          'edge 0',
          'trend 0',
          'references',
        ],
      );
      final inks = plotPainter(robot).inks;
      for (final (at, color) in [
        (3, inks.computedOf(0)),
        (6, inks.of(0)),
        (7, inks.of(0)),
        (8, inks.ground),
        (9, inks.strongOf(0)),
        (10, inks.referenceOverBars),
      ]) {
        expect(strokes[at].$2.color, isSameColorAs(color), reason: '$at');
      }
      expect(strokes[7].$2.strokeWidth, ChartMetrics.measuredLineWidth);
      expect(strokes[9].$2.strokeWidth, ChartMetrics.trendLineWidthSeveral);
    });

    testWidgets('over filled bars: every flat line, the reference lines, then '
        'each series\' goal and trend, one stroke each in the strong inks '
        '(L90, L92)', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: two(
          levels: const [
            SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 40),
            SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: 80),
          ],
        ),
        kind: ChartKind.bar,
        startDay: chartToday - 30,
        references: const [SeriesPlotReference(value: 60)],
      );
      expect(
        [for (final (name, _) in strokesOf(robot)) name],
        [
          'values 1',
          'values 0',
          'level dots 1',
          'levels 1',
          'level dots 0',
          'levels 0',
          'references',
          'trend 1',
          'goal 0',
          'trend 0',
        ],
      );
      final SeriesPlotPainter(:geometry, :inks) = plotPainter(robot);
      for (final (at, width, color) in [
        (2, ChartMetrics.extremesDotWidth, inks.strongOf(1)),
        (3, ChartMetrics.statLineWidth, inks.strongOf(1)),
        (4, ChartMetrics.extremesDotWidth, inks.strongOf(0)),
        (5, ChartMetrics.statLineWidth, inks.strongOf(0)),
        (6, ChartMetrics.referenceLineWidth, inks.referenceOverBars),
        (8, ChartMetrics.goalLineWidth, inks.strongOf(0)),
      ]) {
        final paint = strokesOf(robot)[at].$2;
        expect(paint.color, isSameColorAs(color), reason: '$at');
        expect(paint.strokeWidth, geometry.snapWidth(width), reason: '$at');
      }
      for (final (at, slot) in [(0, 1), (1, 0)]) {
        final paint = strokesOf(robot)[at].$2;
        expect(paint.style, PaintingStyle.fill);
        expect(paint.color, isSameColorAs(inks.barOf(slot)));
      }
    });

    testWidgets('a goal and a reference line close to a flat line keep their '
        'step and their one stroke (L90)', (tester) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        // Each about 5 dp from the next.
        series: two(
          levels: const [
            SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 91),
            SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: 94.5),
          ],
        ),
        kind: ChartKind.bar,
        startDay: chartToday - 30,
        average: false,
        references: const [
          SeriesPlotReference(value: 88),
          SeriesPlotReference(value: 40),
        ],
      );
      final strokes = strokesOf(robot);
      expect(
        [for (final (name, _) in strokes) name],
        [
          'values 1',
          'values 0',
          'level dots 1',
          'levels 1',
          'level dots 0',
          'levels 0',
          'references',
          'goal 0',
        ],
      );
    });

    testWidgets(
      'the trend is one solid stroke everywhere, in the strong ink of '
      'either theme, on an edge of the ground over a noisy year\'s strokes '
      'and wider over bars with air between them (L97, L110, L111)',
      (tester) async {
        phone(tester);
        var dark = true;
        for (final (kind, series, days, width, edge) in [
          (ChartKind.line, 1, 365, 1.5, 3.5),
          (ChartKind.line, 2, 365, 1.0, 2.0),
          (ChartKind.line, 2, 30, 1.0, null),
          (ChartKind.bar, 1, 365, 1.5, null),
          (ChartKind.bar, 2, 365, 1.0, 2.0),
          (ChartKind.bar, 1, 30, 2.0, null),
          (ChartKind.bar, 2, 30, 2.0, null),
        ].expand((one) => [one, one])) {
          dark = !dark;
          final robot = await pumpChart(
            tester,
            series: two().sublist(0, series),
            kind: kind,
            startDay: chartToday - days,
            dark: dark,
          );
          final reason = '${kind.name}, $series over $days, dark $dark';
          final SeriesPlotPainter(:geometry, :inks) = plotPainter(robot);
          expect(
            geometry.filled,
            kind == ChartKind.bar && !(series == 2 && days == 365),
            reason: reason,
          );
          final paint = [
            for (final (name, paint) in strokesOf(robot))
              if (name == 'trend 0') paint,
          ].single;
          expect(paint.strokeWidth, width, reason: reason);
          expect(
            paint.color,
            isSameColorAs(
              dark ? const Color(0xFFDFD5F0) : const Color(0xFF332B48),
            ),
            reason: reason,
          );
          expect(paint.color, isSameColorAs(inks.strongOf(0)), reason: reason);
          final edges = [
            for (final (name, paint) in strokesOf(robot))
              if (name == 'edge 0') paint,
          ];
          expect(
            [for (final paint in edges) paint.strokeWidth],
            [?edge],
            reason: reason,
          );
          for (final paint in edges) {
            expect(paint.color, isSameColorAs(inks.ground), reason: reason);
          }
        }
      },
    );

    testWidgets('a flat line on the baseline stands over the bars too', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: two(
          levels: const [
            SeriesPlotLevel(kind: SeriesPlotLevelKind.low, value: 0),
          ],
        ).sublist(1),
        kind: ChartKind.bar,
        startDay: chartToday - 30,
        average: false,
      );
      final names = [for (final (name, _) in strokesOf(robot)) name];
      expect(names, ['values 0', 'level dots 0']);
    });

    testWidgets('a chart with none of them paints none', (tester) async {
      phone(tester);
      for (final kind in ChartKind.values) {
        final robot = await pumpChart(
          tester,
          series: two(levels: const []),
          kind: kind,
          startDay: chartToday - 30,
          average: false,
        );
        expect(
          {for (final (name, _) in strokesOf(robot)) name.split(' ').first},
          {'values', 'goal', if (kind == ChartKind.line) 'end'},
          reason: kind.name,
        );
      }
    });

    testWidgets('under a week no trend is drawn, and the flat lines are', (
      tester,
    ) async {
      phone(tester);
      final robot = await pumpChart(
        tester,
        series: two(),
        startDay: chartToday - 90,
        bucket: ChartBucket.week,
      );
      expect(
        plotPainter(robot).geometry.marks.every((one) => !one.hasAverage),
        isTrue,
      );
      final names = [for (final (name, _) in strokesOf(robot)) name];
      expect(names, containsAll(['levels 0', 'levels 1']));
      expect(names, isNot(contains('trend 0')));
    });

    testWidgets('other flat lines are another geometry on the same axis; the '
        'same ones, handed again, keep it and the read day', (tester) async {
      phone(tester);
      SeriesPlotGeometry geometry(SeriesPlotRobot robot) =>
          plotPainter(robot).geometry;
      final data = weight.data;
      Future<SeriesPlotRobot> pump(List<SeriesPlotLevel> levels) => pumpChart(
        tester,
        series: [SeriesPlotSeries(data: data, levels: levels)],
      );
      const odd = SeriesPlotLevel(
        kind: SeriesPlotLevelKind.low,
        value: double.nan,
      );
      final first = geometry(await pump(const [...levels, odd]));
      cursor.value = chartToday - 40;
      final again = geometry(await pump([...levels, odd]));
      await tester.pump();
      expect(again, same(first));
      expect(cursor.value, chartToday - 40);

      for (final other in const [
        <SeriesPlotLevel>[],
        [SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 94.1)],
        [SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: 94.1)],
      ]) {
        final before = plotPainter(SeriesPlotRobot(tester)).geometry;
        final after = geometry(await pump(other));
        expect(after, isNot(same(before)));
        expect((after.fit.lo, after.fit.hi), (first.fit.lo, first.fit.hi));
        expect(after.fit.ticks, first.fit.ticks);
      }
    });
  });

  group('the key (polish.md §10)', () {
    const every = {
      ComputedLineKind.mean,
      ComputedLineKind.median,
      ComputedLineKind.extremes,
    };

    /// The marks the key draws, in its order.
    List<ComputedLineSample> marks(WidgetTester tester) => tester
        .widgetList<ComputedLineSample>(find.byType(ComputedLineSample))
        .toList();

    /// The key's names, in its order: the one text beside each mark.
    List<String> names(WidgetTester tester) => [
      for (final row
          in find
              .ancestor(
                of: find.byType(ComputedLineSample),
                matching: find.byType(Row),
              )
              .evaluate())
        tester
            .widget<Text>(
              find.descendant(
                of: find.byWidget(row.widget),
                matching: find.byType(Text),
              ),
            )
            .data!,
    ];

    List<SeriesPlotSeries> two() => [weight, chest()];

    testWidgets('one value: the trend with the chart\'s days, then the '
        'reference lines, and nothing for its flat lines (L96)', (
      tester,
    ) async {
      phone(tester);
      await pumpChart(tester, averageDays: 14, flatLines: every);
      expect(names(tester), ['Trend, 14 days']);

      final robot = await pumpChart(tester, average: false, flatLines: every);
      expect(find.byType(ComputedLineSample), findsNothing);
      expect(tester.getSize(robot.plot).height, 222);
    });

    testWidgets('several values: an entry per line that is on, the trend first '
        'with the chart\'s days; none on is no key', (tester) async {
      phone(tester);
      await pumpChart(tester, series: two(), averageDays: 14, flatLines: every);
      expect(names(tester), [
        'Trend, 14 days',
        'Average',
        'Median',
        'Low and high',
      ]);
      expect([
        for (final mark in marks(tester)) mark.kind,
      ], ComputedLineKind.values);

      for (final (kind, name) in [
        (ComputedLineKind.mean, 'Average'),
        (ComputedLineKind.median, 'Median'),
        (ComputedLineKind.extremes, 'Low and high'),
      ]) {
        await pumpChart(
          tester,
          series: two(),
          average: false,
          flatLines: {kind},
        );
        expect(names(tester), [name]);
      }

      final robot = await pumpChart(tester, series: two(), average: false);
      expect(find.byType(ComputedLineSample), findsNothing);
      expect(tester.getSize(robot.plot).height, 222);
    });

    testWidgets('a weekly chart draws no trend, so names none', (tester) async {
      phone(tester);
      await pumpChart(
        tester,
        series: two(),
        bucket: ChartBucket.week,
        flatLines: every,
      );
      expect(names(tester), ['Average', 'Median', 'Low and high']);
      final robot = await pumpChart(
        tester,
        series: two(),
        bucket: ChartBucket.week,
      );
      expect(find.byType(ComputedLineSample), findsNothing);
      expect(tester.getSize(robot.plot).height, 222);
    });

    for (final (locale, scale, height) in [
      ('en', 1.0, 36.0),
      ('ro', 1.3, 46.0),
      ('de', 2.0, 108.0),
    ]) {
      testWidgets('$locale at $scale on 360: all four are $height high, and '
          'the plot and its card are as tall loading, under a message, over '
          'another range and while a day is read', (tester) async {
        phone(tester);
        final heights = <(double, double)>{};
        Future<SeriesPlotRobot> measure({
          bool average = true,
          Set<ComputedLineKind> flatLines = every,
          bool loading = false,
          Widget? message,
          int? startDay,
          List<SeriesPlotSeries>? series,
        }) => pumpChart(
          tester,
          series: series ?? two(),
          locale: Locale(locale),
          textScale: scale,
          average: average,
          flatLines: flatLines,
          loading: loading,
          message: message,
          startDay: startDay,
        );
        void keep(SeriesPlotRobot robot) => heights.add((
          tester.getSize(robot.plot).height,
          tester.getRect(robot.plot).bottom,
        ));

        final bare = tester
            .getSize((await measure(average: false, flatLines: const {})).plot)
            .height;
        keep(await measure(loading: true));
        expect(names(tester), hasLength(4));
        final loaded = await measure();
        keep(loaded);
        await loaded.tapAt(0.5);
        expect(cursor.value, isNotNull);
        keep(loaded);
        keep(await measure(startDay: chartToday - 30));
        keep(await measure(message: const SeriesPlotMessage(title: 'No')));
        expect(names(tester), hasLength(4));
        // A window of one value, where no line can be drawn.
        keep(
          await measure(
            startDay: chartToday - 5,
            series: [
              SeriesPlotSeries(
                data: chartSeriesOf(
                  [chartToday - 90, chartToday - 1],
                  [92, 93],
                ),
                name: 'Weight',
                goal: 90,
              ),
              chest(),
            ],
          ),
        );
        expect(names(tester), hasLength(4));
        expect(heights, hasLength(1));
        expect(
          heights.first.$1 - bare - ChartMetrics.referenceKeyGap,
          closeTo(height, 1),
        );
      });
    }

    testWidgets('the reference lines follow in the same run, one gap above '
        'it', (tester) async {
      phone(tester);
      const lines = [SeriesPlotReference(value: 95, name: 'Start')];
      final robot = await pumpChart(tester, references: lines);
      final trend = tester.getRect(find.text('Trend, 7 days'));
      final start = tester.getRect(find.text('Start'));
      expect(
        trend.top,
        closeTo(
          tester.getRect(robot.plot).top + 222 + ChartMetrics.referenceKeyGap,
          1e-3,
        ),
      );
      expect(start.top, closeTo(trend.top, 1e-3));
      expect(
        start.left - trend.right,
        closeTo(
          ChartMetrics.referenceKeySpacing +
              ChartMetrics.computedKeyMarkWidth +
              ChartMetrics.legendMarkGap,
          1e-3,
        ),
      );

      final alone = await pumpChart(tester, average: false, references: lines);
      expect(
        tester.getRect(find.text('Start')).top,
        closeTo(
          tester.getRect(alone.plot).top + 222 + ChartMetrics.referenceKeyGap,
          1e-3,
        ),
      );
    });

    testWidgets('one series\' trend mark wears the ink its line has, several\' '
        'marks none\'s; they grow with the text to 1.3', (tester) async {
      phone(tester);
      final square = SeriesPlotSeries(data: weightYear(), slot: 1);
      for (final (kind, series, scale, factor, dark) in [
        (ChartKind.line, [square], 1.0, 1.0, false),
        (ChartKind.bar, [square], 1.0, 1.0, false),
        (ChartKind.line, [square], 1.0, 1.0, true),
        (ChartKind.bar, [square], 1.0, 1.0, true),
        (ChartKind.line, [weight, square], 2.0, 1.3, false),
        (ChartKind.bar, [weight, square], 2.0, 1.3, false),
      ]) {
        final robot = await pumpChart(
          tester,
          series: series,
          textScale: scale,
          flatLines: every,
          kind: kind,
          dark: dark,
        );
        final scheme = Theme.of(tester.element(robot.plot)).colorScheme;
        final inks = SeriesPlotInks.of(scheme);
        final single = series.length == 1;
        expect(marks(tester), hasLength(single ? 1 : 4));
        for (final mark in marks(tester)) {
          expect(
            mark.ink,
            single ? inks.strongOf(1) : scheme.onSurfaceVariant,
            reason: '${kind.name}, ${mark.kind}',
          );
        }
        for (final mark in find.byType(ComputedLineSample).evaluate()) {
          final size = tester.getSize(find.byWidget(mark.widget));
          expect(
            size.width,
            closeTo(ChartMetrics.computedKeyMarkWidth * factor, 1e-3),
          );
          expect(
            size.height,
            closeTo(ChartMetrics.computedKeyMarkHeight * factor, 1e-3),
          );
        }
      }
    });

    testWidgets('a mark is laid out before it is painted: strokes alone, in '
        'the same paints and paths each time', (tester) async {
      phone(tester);
      await pumpChart(tester, series: two(), flatLines: every);
      for (final mark in find.byType(ComputedLineSample).evaluate()) {
        final kind = (mark.widget as ComputedLineSample).kind;
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byWidget(mark.widget),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!;
        final first = _RecordingCanvas();
        final second = _RecordingCanvas();
        painter.paint(first, const Size(24, 12));
        painter.paint(second, const Size(24, 12));
        // One stroke each: the trend has no band and no ground (L97).
        expect(first.paints.single.strokeWidth, 2, reason: '$kind');
        final arguments = first.arguments.single;
        for (final (at, argument) in arguments.indexed) {
          expect(second.arguments.single[at], same(argument), reason: '$kind');
        }
        if (kind == ComputedLineKind.extremes) {
          expect(first.calls, [#drawRawPoints]);
          expect(first.paints.single.strokeCap, StrokeCap.round);
          final dots = arguments[1]! as Float32List;
          // One row of dots 2 wide, 4 apart.
          expect(dots, [
            for (final x in [1.0, 5.0, 9.0, 13.0, 17.0, 21.0]) ...[x, 6.0],
          ]);
          continue;
        }
        expect(first.calls, [#drawPath], reason: '$kind');
        final path = arguments.first! as Path;
        final bounds = path.getBounds();
        final trend = kind == ComputedLineKind.trend;
        // The trend's round caps end at the box's edges.
        expect(bounds.left, trend ? 1 : 0, reason: '$kind');
        expect(bounds.right, trend ? 23 : isIn([20, 24]), reason: '$kind');
        expect(
          first.paints.single.strokeCap,
          trend ? StrokeCap.round : StrokeCap.butt,
          reason: '$kind',
        );
        expect(bounds.height, 0, reason: '$kind');
        expect(bounds.center.dy, 6, reason: '$kind');
        final dashes = [
          for (final metric in path.computeMetrics()) metric.length,
        ];
        expect(dashes, switch (kind) {
          ComputedLineKind.trend => [22],
          ComputedLineKind.mean => [10, 10],
          _ => [4, 4, 4],
        }, reason: '$kind');
      }
    });

    testWidgets('a mark repaints in new inks, and not in the same ones', (
      tester,
    ) async {
      Future<CustomPainter> painterOf(Color ink) async {
        await tester.pumpWidget(
          Center(
            child: ComputedLineSample(kind: ComputedLineKind.trend, ink: ink),
          ),
        );
        return tester.widget<CustomPaint>(find.byType(CustomPaint)).painter!;
      }

      final first = await painterOf(Colors.black);
      for (final (ink, repaints) in [
        (Colors.black, false),
        (Colors.red, true),
      ]) {
        final next = await painterOf(ink);
        expect(next, isNot(same(first)));
        expect(next.shouldRepaint(first), repaints, reason: '$ink');
      }
    });

    testWidgets('a mark repaints when its trend rises, everything else the '
        'same', (tester) async {
      Future<CustomPainter> painterOf(double rise) async {
        await tester.pumpWidget(Center(child: _ReshapedSample(rise: rise)));
        return tester.widget<CustomPaint>(find.byType(CustomPaint)).painter!;
      }

      final first = await painterOf(0);
      for (final (rise, repaints) in [(0.0, false), (4.0, true)]) {
        final next = await painterOf(rise);
        expect(next.shouldRepaint(first), repaints, reason: '$rise');
      }
    });

    testWidgets('as a switch\'s glyph: a glyph\'s box at any text scale, the '
        'trend a rising curve and the low and high one dotted row (L86)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Row(
            children: [
              for (final kind in ComputedLineKind.values)
                Center(
                  child: ComputedLineSample.glyph(
                    kind: kind,
                    ink: Colors.black,
                  ),
                ),
            ],
          ),
        ),
      );
      for (final mark in find.byType(ComputedLineSample).evaluate()) {
        final kind = (mark.widget as ComputedLineSample).kind;
        final box = find.byWidget(mark.widget);
        expect(tester.getSize(box), Size.square(FormMetrics.glyphSize));
        final canvas = _RecordingCanvas();
        tester
            .widget<CustomPaint>(
              find.descendant(of: box, matching: find.byType(CustomPaint)),
            )
            .painter!
            .paint(canvas, Size.square(FormMetrics.glyphSize));
        expect(canvas.paints.single.strokeWidth, 1.75, reason: '$kind');
        if (kind == ComputedLineKind.extremes) {
          final dots = canvas.arguments.single[1]! as Float32List;
          expect(dots, hasLength(2 * 6));
          for (var k = 0; k < 6; k++) {
            expect(dots[2 * k], closeTo(0.875 + k * 4 * 22 / 24, 1e-3));
            expect(dots[2 * k + 1], 11);
          }
          continue;
        }
        final path = canvas.arguments.single.first! as Path;
        final bounds = path.getBounds();
        expect(bounds.center.dy, 11, reason: '$kind');
        expect(
          bounds.height,
          kind == ComputedLineKind.trend ? 8 : 0,
          reason: '$kind',
        );
        final first = path.computeMetrics().first;
        if (kind == ComputedLineKind.trend) {
          expect(
            first.getTangentForOffset(0)!.position,
            const Offset(0.875, 15),
          );
          final end = first.getTangentForOffset(first.length)!.position;
          expect(end.dx, moreOrLessEquals(22 - 0.875, epsilon: 1e-3));
          expect(end.dy, moreOrLessEquals(7, epsilon: 1e-3));
        } else {
          expect(
            first.length,
            moreOrLessEquals(
              (kind == ComputedLineKind.mean ? 10 : 4) * 22 / 24,
              epsilon: 1e-3,
            ),
            reason: '$kind',
          );
        }
      }
    });

    testWidgets('the key is no node: the plot\'s sentence names the lines', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await pumpChart(tester, series: two(), flatLines: every);
      expect(find.text('Median'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Trend|Average|Median|Low')),
        findsNothing,
      );
      handle.dispose();
    });
  });

  test('inks that differ in one ink alone are other inks', () {
    const ink = Color(0xFF101010);
    const changed = Color(0xFF202020);
    SeriesPlotInks inks({
      Color computed = ink,
      Color strong = ink,
      Color bar = ink,
      Color reference = ink,
      Color referenceOverBars = ink,
      Color leader = ink,
    }) => SeriesPlotInks(
      slots: const [ink],
      computed: [computed],
      strong: [strong],
      bars: [bar],
      grid: ink,
      ground: ink,
      cursor: ink,
      baseline: ink,
      reference: reference,
      referenceOverBars: referenceOverBars,
      leader: leader,
    );
    final same = inks();
    expect(same, inks());
    expect(same.hashCode, inks().hashCode);
    for (final other in [
      inks(computed: changed),
      inks(strong: changed),
      inks(bar: changed),
      inks(reference: changed),
      inks(referenceOverBars: changed),
      inks(leader: changed),
    ]) {
      expect(same, isNot(other));
      expect(same.hashCode, isNot(other.hashCode));
    }
  });

  group('the inks (polish.md §2)', () {
    double contrast(Color a, Color b) {
      final [low, high] = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (high + 0.05) / (low + 0.05);
    }

    /// Per slot, §2's table: the bar and the strong ink.
    const table = {
      Brightness.light: [
        (0xFF836FB5, 0xFF332B48),
        (0xFFD27318, 0xFF53351E),
        (0xFFDA5391, 0xFF552B41),
        (0xFF1F9A9E, 0xFF1E4146),
      ],
      Brightness.dark: [
        (0xFF7F739A, 0xFFDFD5F0),
        (0xFF9A6B41, 0xFFEBCEBD),
        (0xFFA25880, 0xFFE9C1DA),
        (0xFF397E82, 0xFFB8D7DF),
      ],
    };

    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final scheme = theme.colorScheme;
      final name = scheme.brightness.name;

      test('stand where the table has them, $name', () {
        final inks = SeriesPlotInks.of(scheme);
        void isNear(Color ink, int argb, String reason) {
          final want = Color(argb);
          for (final (got, expected) in [
            (ink.r, want.r),
            (ink.g, want.g),
            (ink.b, want.b),
          ]) {
            expect(got * 255, closeTo(expected * 255, 2), reason: reason);
          }
        }

        for (final (slot, (bar, strong)) in table[scheme.brightness]!.indexed) {
          isNear(inks.barOf(slot), bar, 'bar $slot');
          isNear(inks.strongOf(slot), strong, 'strong $slot');
        }
        expect(inks.reference, scheme.outline);
        expect(inks.referenceOverBars, scheme.onSurface);
        expect(inks.leader, scheme.outline);
      });

      test('a line over a bar holds 3.1:1 on it, a bar 3:1 on the card and the '
          'trend 10:1 (L110), $name', () {
        final inks = SeriesPlotInks.of(scheme);
        for (var slot = 0; slot < inks.slots.length; slot++) {
          expect(
            contrast(inks.strongOf(slot), inks.barOf(slot)),
            greaterThanOrEqualTo(ChartMetrics.barInkContrast),
            reason: 'strong on bar $slot',
          );
          for (final (ink, least) in [
            (inks.barOf(slot), 3),
            (inks.strongOf(slot), 10),
          ]) {
            expect(
              contrast(ink, scheme.rowGroup),
              greaterThanOrEqualTo(least),
              reason: '$slot on the card',
            );
          }
        }
      });
    }

    test('are resolved once a scheme, and again for another', () {
      final light = AppTheme.light().colorScheme;
      final dark = AppTheme.dark().colorScheme;
      final first = SeriesPlotInks.of(light);
      expect(SeriesPlotInks.of(light), same(first));
      expect(SeriesPlotInks.of(dark), isNot(first));
      expect(SeriesPlotInks.of(light), first);
    });
  });

  test('a computed ink stands halfway to the outline and holds 3:1 on the '
      'card in every slot (L78)', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final scheme = theme.colorScheme;
      final inks = SeriesPlotInks.of(scheme);
      final ground = scheme.rowGroup.computeLuminance();
      expect(inks.computed, hasLength(inks.slots.length));
      for (var slot = 0; slot < inks.slots.length; slot++) {
        final ink = inks.computedOf(slot);
        expect(
          ink,
          isSameColorAs(Color.lerp(inks.of(slot), scheme.outline, 0.5)!),
        );
        final light = ink.computeLuminance();
        final contrast =
            (math.max(light, ground) + 0.05) / (math.min(light, ground) + 0.05);
        expect(contrast, greaterThan(3), reason: '${scheme.brightness} $slot');
      }
    }
  });

  group('semantics (§8)', () {
    testWidgets('the plot is one node with the sentence; the close button '
        'is the readout\'s one node', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      final robot = await pumpChart(tester, semanticsLabel: 'Weight, 1 year.');
      final node = tester.getSemantics(
        find.bySemanticsIdentifier(SemanticsIds.chartPlot),
      );
      expect(node.label, 'Weight, 1 year.');
      expect(find.bySemanticsLabel(RegExp('^96')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Latest')), findsNothing);

      await robot.tapAt(0.5);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.chartReadoutLatest),
        findsOneWidget,
      );
      handle.dispose();
    });

    final words = chartWords();
    ChartSeriesData data(List<int> back, List<double> values) =>
        chartSeriesOf([for (final d in back) chartToday - d], values);

    test('a range with values: latest, facts and the goal', () {
      final s = SeriesPlotSeries(
        data: data([300, 200, 100, 0], [96.0, 96.7, 92.8, 92.5]),
        name: 'Weight',
        goal: 90,
      );
      expect(
        seriesPlotSentence(
          series: [s],
          facts: [s.data.factsOver(ChartRange.y1, today: chartToday)],
          words: words,
          speech: chartSpeech('1 year'),
        ),
        'Weight, 1 year. Latest 92.5 on Dec 13, 2026. Change −3.5. '
        'Low 92.5. High 96.7. Average 94.5. Goal 90, −2.5 to go.',
      );
    });

    test('the lines the chart works out are said after the facts, before the '
        'goal, where they are drawn (lines.md §11)', () {
      final drawn = data([300, 13, 3, 2, 1, 0], [96, 95, 93.5, 93, 92.5, 92.5]);
      String sentence(
        ChartSeriesData data, {
        int? trendDays,
        Set<SeriesPlotLevelKind> on = const {},
        ChartRange range = ChartRange.m1,
      }) {
        final facts = data.factsOver(range, today: chartToday);
        return seriesPlotSentence(
          series: [
            SeriesPlotSeries(
              data: data,
              name: 'W',
              goal: 90,
              levels: [
                if (facts.count > 1)
                  for (final kind in on) SeriesPlotLevel(kind: kind, value: 93),
              ],
            ),
          ],
          facts: [facts],
          words: words,
          speech: chartSpeech('r'),
          trendDays: trendDays,
        );
      }

      const facts =
          'W, r. Latest 92.5 on Dec 13, 2026. Change −2.5. Low 92.5. '
          'High 95. Average 93.3. ';
      const goal = 'Goal 90, −2.5 to go.';
      expect(sentence(drawn), '$facts$goal');
      expect(
        sentence(drawn, on: SeriesPlotLevelKind.values.toSet(), trendDays: 7),
        '${facts}Median 93. Trend 92.9, over 7 days. $goal',
      );
      expect(
        sentence(
          drawn,
          on: {SeriesPlotLevelKind.mean, SeriesPlotLevelKind.low},
        ),
        '$facts$goal',
        reason: 'the facts say those numbers already',
      );
      expect(
        sentence(drawn, trendDays: 7),
        '${facts}Trend 92.9, over 7 days. $goal',
      );

      // One value: neither line is drawn, and neither is said.
      expect(
        sentence(
          data([100, 2], [94, 92.5]),
          on: {SeriesPlotLevelKind.median},
          trendDays: 7,
        ),
        'W, r. Latest 92.5 on Dec 11, 2026. Goal 90, −2.5 to go.',
      );
      // Two values a gap parts: a median, and no run for a trend.
      expect(
        sentence(
          data(
            [for (var i = 30; i > 20; i--) 100 + i, 28, 0],
            [for (var i = 0; i < 10; i++) 94.0, 93, 92.5],
          ),
          on: {SeriesPlotLevelKind.median},
          trendDays: 7,
        ),
        'W, r. Latest 92.5 on Dec 13, 2026. Change −0.5. Low 92.5. High 93. '
        'Average 92.8. Median 92.8. $goal',
      );
    });

    test('one value: latest and the goal, no facts', () {
      final s = SeriesPlotSeries(
        data: data([2], [92.5]),
        name: 'Weight',
        goal: 90,
      );
      expect(
        seriesPlotSentence(
          series: [s],
          facts: [s.data.factsOver(ChartRange.m3, today: chartToday)],
          words: words,
          speech: chartSpeech('3 months'),
        ),
        'Weight, 3 months. Latest 92.5 on Dec 11, 2026. '
        'Goal 90, −2.5 to go.',
      );
    });

    test('no value in the range, and several series one after another', () {
      final old = SeriesPlotSeries(data: data([100], [92.5]), name: 'Weight');
      final chest = SeriesPlotSeries(
        data: data([20, 0], [107.25, 108]),
        name: 'Chest',
        slot: 1,
      );
      expect(
        seriesPlotSentence(
          series: [old, chest],
          facts: [
            old.data.factsOver(ChartRange.m1, today: chartToday),
            chest.data.factsOver(ChartRange.m1, today: chartToday),
          ],
          words: words,
          speech: chartSpeech('1 month'),
        ),
        'Weight, 1 month. No values. '
        'Chest, 1 month. Latest 108 on Dec 13, 2026. Change +0.75. '
        'Low 107.25. High 108. Average 107.63.',
      );
    });

    test('later values close their series\' part, after the goal, or make '
        'it of only later values; none says what it said (CM)', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday - 1, chartToday, chartToday + 4],
          [92.8, 92.5, 91],
          laterFrom: 2,
        ),
        name: 'Weight',
        goal: 90,
      );
      final only = SeriesPlotSeries(
        data: chartSeriesOf([chartToday + 2], [91], laterFrom: 0),
        name: 'Chest',
        slot: 1,
      );
      final facts = [
        s.data.factsOver(ChartRange.m1, today: chartToday),
        only.data.factsOver(ChartRange.m1, today: chartToday),
      ];
      String sentence(List<int> later) => seriesPlotSentence(
        series: [s, only],
        facts: facts,
        words: words,
        speech: chartSpeech('1 month'),
        later: later,
      );
      expect(
        sentence(const [1, 1]),
        'Weight, 1 month. Latest 92.5 on Dec 13, 2026. Change −0.3. '
        'Low 92.5. High 92.8. Average 92.7. Goal 90, −2.5 to go. '
        '1 after today. Chest, 1 month. 1 after today.',
      );
      expect(sentence(const [0, 0]), sentence(const []));
      expect(sentence(const []), contains('Chest, 1 month. No values.'));
      expect(sentence(const []), isNot(contains('after today')));
    });
  });

  test('the sentence closes with the reference lines, highest first, also '
      'where the range holds no value, and never with one that is not at a '
      'finite number (§17.3)', () {
    final held = SeriesPlotSeries(
      data: chartSeriesOf([chartToday - 2], [92.5]),
      name: 'Weight',
      goal: 90,
    );
    String sentence(SeriesPlotSeries series) => seriesPlotSentence(
      series: [series],
      facts: [series.data.factsOver(ChartRange.m1, today: chartToday)],
      words: chartWords(),
      speech: chartSpeech('1 month'),
      references: const [
        SeriesPlotReference(value: 2.5),
        SeriesPlotReference(value: double.nan, name: 'Nowhere'),
        SeriesPlotReference(value: double.infinity),
        SeriesPlotReference(value: 95, name: 'Start'),
      ],
    );
    expect(
      sentence(held),
      'Weight, 1 month. Latest 92.5 on Dec 11, 2026. Goal 90, −2.5 to go. '
      'Start: line at 95. Line at 2.5.',
    );
    final old = SeriesPlotSeries(
      data: chartSeriesOf([chartToday - 100], [92.5]),
      name: 'Weight',
    );
    expect(
      sentence(old),
      'Weight, 1 month. No values. Start: line at 95. Line at 2.5.',
    );
  });

  testWidgets('German at 2.0 on 360 × 780 overflows nowhere', (tester) async {
    phone(tester);
    final chest = SeriesPlotSeries(
      data: weightYear(seed: 3, from: 108, to: 104),
      name: 'Brustumfang',
      slot: 1,
      goal: 110,
    );
    for (final series in [
      [weight],
      [weight, chest],
    ]) {
      final errors = await layoutErrorsDuring(() async {
        final robot = await pumpChart(
          tester,
          series: series,
          locale: const Locale('de'),
          textScale: 2.0,
        );
        await robot.tapAt(0.6);
      });
      expect(errors, isEmpty);
      cursor.value = null;
      await tester.pump();
    }
  });

  test('a number\'s digits are counted as it is written', () {
    for (final (value, digits) in [
      (0.0, 1),
      (0.5, 1),
      (9.99, 1),
      (9.996, 2),
      (10.0, 2),
      (999.0, 3),
      (-999.99, 3),
      (999.996, 4),
      (1000.0, 4),
      (-1000.0, 4),
      (999999.0, 6),
      (1000000.0, 7),
      (1e15, 16),
      (double.maxFinite, 309),
    ]) {
      expect(readoutIntegerDigits(value), digits, reason: '$value');
    }
  });
}
