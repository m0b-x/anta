import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/widgets/charts/device_pixel_aligned.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/series_plot_robot.dart';

/// How many listeners a list's position holds, its own and those of whether it
/// is scrolling.
class _CountingPosition extends ScrollPositionWithSingleContext {
  _CountingPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  int own = 0;
  final _CountingFlag _scrolling = _CountingFlag();

  (int, int) get held => (own, _scrolling.held);

  @override
  ValueNotifier<bool> get isScrollingNotifier => _scrolling;

  @override
  void addListener(VoidCallback listener) {
    own++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    own--;
    super.removeListener(listener);
  }
}

class _CountingFlag extends ValueNotifier<bool> {
  _CountingFlag() : super(false);

  int held = 0;

  @override
  void addListener(VoidCallback listener) {
    held++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    held--;
    super.removeListener(listener);
  }
}

class _CountingController extends ScrollController {
  (int, int) get held => (position as _CountingPosition).held;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _CountingPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

/// A route's animation that counts who asks for its status.
class _CountingAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _CountingAnimation(this.parent);

  @override
  final Animation<double> parent;

  int held = 0;

  @override
  double get value => parent.value;

  @override
  void addStatusListener(AnimationStatusListener listener) {
    held++;
    super.addStatusListener(listener);
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    held--;
    super.removeStatusListener(listener);
  }
}

class _CountingRoute extends PageRouteBuilder<void> {
  _CountingRoute(WidgetBuilder builder)
    : super(pageBuilder: (context, _, _) => builder(context));

  late final _own = _CountingAnimation(super.animation!);
  late final _over = _CountingAnimation(super.secondaryAnimation!);

  (int, int) get held => (_own.held, _over.held);

  @override
  Animation<double>? get animation => _own;

  @override
  Animation<double>? get secondaryAnimation => _over;
}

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

  testWidgets('a page that slides back as the one over it leaves settles with '
      'its child on whole pixels', (tester) async {
    const ratio = 2.625;
    screen(tester, ratio);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const SizedBox.expand()),
    );
    // Moved by the route over it alone, as a page slides aside for the next.
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        transitionsBuilder: (_, _, over, child) => SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-0.1234, 0.0567),
          ).animate(over),
          child: child,
        ),
        pageBuilder: (_, _, _) => Padding(
          padding: const EdgeInsets.all(10.13),
          child: Align(alignment: Alignment.topLeft, child: aligned()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();
    expectWhole(tester, child, ratio);
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    tester.renderObject(box).markNeedsPaint();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(box).dx, closeTo(10.13, 1e-6));
    expectFractional(tester, box, ratio);
    expectWhole(tester, child, ratio);
  });

  testWidgets(
    'it listens to one list and one route, the ones it stands in, and '
    'to none once it is gone',
    (tester) async {
      screen(tester, 3);
      final lists = [_CountingController(), _CountingController()];
      addTearDown(() {
        for (final list in lists) {
          list.dispose();
        }
      });
      final navigator = GlobalKey<NavigatorState>();
      final on = ValueNotifier<int?>(0);
      addTearDown(on.dispose);
      final kept = GlobalKey();
      late _CountingRoute route;
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const SizedBox.expand()),
      );
      navigator.currentState!.push(
        route = _CountingRoute(
          (_) => ValueListenableBuilder(
            valueListenable: on,
            builder: (_, at, _) => Column(
              children: [
                for (final (index, list) in lists.indexed)
                  Expanded(
                    child: SingleChildScrollView(
                      controller: list,
                      child: SizedBox(
                        height: 2000,
                        child: at == index
                            ? KeyedSubtree(key: kept, child: aligned())
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final [first, second] = [for (final list in lists) list.held];
      final (own, over) = route.held;

      on.value = null;
      await tester.pump();
      final bare = [for (final list in lists) list.held];
      expect(bare, [(first.$1 - 1, first.$2 - 1), second]);
      expect(route.held, (own - 1, over - 1));

      on.value = 0;
      await tester.pump();
      final state = tester.state(box);
      for (final at in [1, 0, 1]) {
        on.value = at;
        await tester.pump();
        expect(tester.state(box), same(state), reason: 'moved, not built anew');
        expect(lists[at].held, (bare[at].$1 + 1, bare[at].$2 + 1));
        expect(lists[1 - at].held, bare[1 - at]);
        expect(route.held, (own, over));
      }
      on.value = null;
      await tester.pump();
      expect([for (final list in lists) list.held], bare);
      expect(route.held, (own - 1, over - 1));
    },
  );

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
