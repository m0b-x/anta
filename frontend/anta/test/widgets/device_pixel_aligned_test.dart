import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/widgets/charts/device_pixel_aligned.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/series_plot_robot.dart';

/// `DevicePixelAligned`: its child's origin on a whole device pixel wherever
/// the box comes to rest, the layout and the child's picture left alone, and
/// no shift that belongs to where the box stood before.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await initializeDateFormatting('en');
  });

  const childKey = ValueKey('child');
  final box = find.byType(DevicePixelAligned);
  final child = find.byKey(childKey);

  void screen(WidgetTester tester, double ratio) {
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize = const Size(360, 780) * ratio;
    addTearDown(tester.view.reset);
  }

  /// A box of 200 × 100 with a picture of its own, aligned.
  Widget aligned({VoidCallback? onTap}) => DevicePixelAligned(
    child: RepaintBoundary(
      key: childKey,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const SizedBox(width: 200, height: 100, child: Placeholder()),
      ),
    ),
  );

  void expectWhole(WidgetTester tester, Finder of, double ratio) {
    final origin = tester.getTopLeft(of) * ratio;
    expect(origin.dx, closeTo(origin.dx.roundToDouble(), 0.01));
    expect(origin.dy, closeTo(origin.dy.roundToDouble(), 0.01));
  }

  void expectFractional(WidgetTester tester, Finder of, double ratio) {
    final y = tester.getTopLeft(of).dy * ratio;
    expect((y - y.roundToDouble()).abs(), greaterThan(0.02));
  }

  Layer? pictureOf(WidgetTester tester, Finder boundary) =>
      (tester.renderObject(boundary) as RenderRepaintBoundary)
          .debugLayer!
          .firstChild;

  for (final ratio in [2.625, 3.0]) {
    testWidgets('a plot at a fractional offset stands on whole device pixels '
        'at $ratio, its layout unmoved, and a tap reads what is under it', (
      tester,
    ) async {
      screen(tester, ratio);
      final cursor = ValueNotifier<int?>(null);
      addTearDown(cursor.dispose);
      await tester.pumpWidget(
        Padding(
          padding: const EdgeInsets.only(left: 3.3, top: 7.7),
          child: chartHarness(
            series: [SeriesPlotSeries(data: weightYear(), goal: 93)],
            cursor: cursor,
            startDay: chartToday - 30,
            textScale: 1.3,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final robot = SeriesPlotRobot(tester);
      expectFractional(tester, box, ratio);
      expectWhole(tester, robot.plotLayer, ratio);
      final moved = tester.getTopLeft(robot.plotLayer) - tester.getTopLeft(box);
      expect(moved.dx.abs(), lessThanOrEqualTo(0.5 / ratio + 1e-9));
      expect(moved.dy.abs(), lessThanOrEqualTo(0.5 / ratio + 1e-9));
      expect(tester.getSize(robot.plotLayer), tester.getSize(box));
      expect(tester.getTopLeft(robot.plot), tester.getTopLeft(box));

      final painted = tester.getRect(robot.plotLayer);
      await tester.tapAt(painted.centerRight - const Offset(1, 0));
      await tester.pump();
      expect(cursor.value, chartToday);
    });
  }

  testWidgets('a touch\'s place in the child counts the shift', (tester) async {
    screen(tester, 3);
    Offset? local;
    await tester.pumpWidget(
      MaterialApp(
        home: Padding(
          padding: const EdgeInsets.only(left: 10.1, top: 20.45),
          child: Align(
            alignment: Alignment.topLeft,
            child: DevicePixelAligned(
              child: GestureDetector(
                key: childKey,
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => local = details.localPosition,
                child: const SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        ),
      ),
    );
    expectWhole(tester, child, 3);
    final origin = tester.getTopLeft(child);
    expect(origin, isNot(tester.getTopLeft(box)));
    await tester.tapAt(const Offset(60, 70));
    expect(local!.dx, closeTo(60 - origin.dx, 1e-9));
    expect(local!.dy, closeTo(70 - origin.dy, 1e-9));
  });

  testWidgets('under a scale or a rotation it moves nothing', (tester) async {
    screen(tester, 2.625);
    for (final transform in [
      Matrix4.diagonal3Values(0.9, 0.9, 1),
      Matrix4.rotationZ(0.1),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Transform(
            transform: transform,
            child: Padding(
              padding: const EdgeInsets.all(10.1),
              child: Align(alignment: Alignment.topLeft, child: aligned()),
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(child), tester.getTopLeft(box));
    }
  });

  testWidgets('a list that stops or jumps leaves no shift of another offset, '
      'and the child keeps its picture', (tester) async {
    const ratio = 2.625;
    screen(tester, ratio);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 300.3),
              aligned(onTap: () => taps++),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    expectWhole(tester, child, ratio);
    final picture = pictureOf(tester, child);

    // The list gives each item a layer of its own, so a scroll moves the box
    // without painting it.
    for (final to in [20.9, 57.71, 111.9]) {
      scroll.jumpTo(to);
      await tester.pump();
      expectFractional(tester, box, ratio);
      expectWhole(tester, child, ratio);
    }
    await tester.fling(find.byType(ListView), const Offset(0, -40), 300);
    await tester.pumpAndSettle();
    expect(scroll.offset, isNot(111.9));
    expectFractional(tester, box, ratio);
    expectWhole(tester, child, ratio);
    scroll.animateTo(
      13.37,
      duration: const Duration(milliseconds: 200),
      curve: Curves.linear,
    );
    await tester.pumpAndSettle();
    expect(scroll.offset, 13.37);
    expectFractional(tester, box, ratio);
    expectWhole(tester, child, ratio);

    expect(pictureOf(tester, child), same(picture));
    await tester.tapAt(tester.getCenter(child));
    expect(taps, 1);
  });

  for (final (name, transition) in <(String, RouteTransitionsBuilder)>[
    (
      'scales',
      (_, animation, _, child) => ScaleTransition(
        scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
        child: child,
      ),
    ),
    (
      'slides',
      (_, animation, _, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.1234, 0.0567),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
  ]) {
    testWidgets('a page that $name in settles with its child on whole pixels, '
        'wherever it was painted on the way', (tester) async {
      const ratio = 2.625;
      screen(tester, ratio);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const SizedBox.expand()),
      );
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: transition,
          pageBuilder: (_, _, _) => Padding(
            padding: const EdgeInsets.all(10.13),
            child: Align(alignment: Alignment.topLeft, child: aligned()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130));
      tester.renderObject(box).markNeedsPaint();
      await tester.pump(const Duration(milliseconds: 10));
      final picture = pictureOf(tester, child);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(box).dx, closeTo(10.13, 1e-6));
      expectFractional(tester, box, ratio);
      expectWhole(tester, child, ratio);
      expect(pictureOf(tester, child), same(picture));
    });
  }

  testWidgets('a new density or screen lands on its own pixels', (
    tester,
  ) async {
    screen(tester, 3);
    // A layer of one size around it: neither change paints the box by itself.
    Future<void> pump(double ratio) => tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(devicePixelRatio: ratio),
          child: child!,
        ),
        home: Align(
          alignment: Alignment.topRight,
          child: SizedBox(
            width: 220.3,
            height: 120.3,
            child: RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.all(10.15),
                child: aligned(),
              ),
            ),
          ),
        ),
      ),
    );
    await pump(3);
    expectWhole(tester, child, 3);
    await pump(2.625);
    expectWhole(tester, child, 2.625);
    final before = tester.getTopLeft(box);
    tester.view.physicalSize = const Size(1003, 2340);
    await tester.pump();
    expect(tester.getTopLeft(box), isNot(before));
    expectWhole(tester, child, 2.625);
  });
}
