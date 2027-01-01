import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/widgets/card_columns.dart';

/// [SliverCardColumns] over bare boxes: the widths, the scroll's end, the
/// taps, and the one thing Flutter's own group of columns does not do — a
/// child's scroll offset correction reaches the viewport from either side.
void main() {
  late ScrollController scroll;

  setUp(() => scroll = ScrollController());
  tearDown(() => scroll.dispose());

  Widget box(String name, double height, {VoidCallback? onTap}) =>
      SliverToBoxAdapter(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(key: ValueKey(name), height: height),
        ),
      );

  Widget side(List<Widget> slivers) => SliverMainAxisGroup(slivers: slivers);

  Future<void> pump(
    WidgetTester tester, {
    required Widget start,
    Widget? end,
    double width = 1040,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 600);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: SliverCardColumns.sideInset,
              ),
              sliver: SliverCardColumns(start: start, end: end),
            ),
          ],
        ),
      ),
    );
  }

  Rect rectOf(WidgetTester tester, String name) =>
      tester.getRect(find.byKey(ValueKey(name), skipOffstage: false));

  test('two columns fit from 708', () {
    expect(SliverCardColumns.fitsTwo(707.9), isFalse);
    expect(SliverCardColumns.fitsTwo(708), isTrue);
  });

  for (final (width, column) in [
    (708.0, 320.0),
    (1040.0, 486.0),
    (1600.0, 520.0),
  ]) {
    testWidgets(
      'at $width each column is $column, from the start, 24 between',
      (tester) async {
        await pump(
          tester,
          start: side([box('a', 100)]),
          end: side([box('b', 200)]),
          width: width,
        );
        expect(rectOf(tester, 'a'), Rect.fromLTWH(22, 0, column, 100));
        expect(rectOf(tester, 'b'), Rect.fromLTWH(46 + column, 0, column, 200));
      },
    );
  }

  testWidgets('an odd width gives whole pixels, the one left over between '
      'them', (tester) async {
    await pump(
      tester,
      start: side([box('a', 100)]),
      end: side([box('b', 200)]),
      width: 1041,
    );
    expect(rectOf(tester, 'a'), const Rect.fromLTWH(22, 0, 486, 100));
    expect(
      rectOf(tester, 'b'),
      const Rect.fromLTWH(22 + 486 + 25, 0, 486, 200),
    );
  });

  testWidgets('Tab and a screen reader go down one column, then the other', (
    tester,
  ) async {
    Widget stop(String name, double height) => SliverToBoxAdapter(
      child: Semantics(
        container: true,
        label: name,
        child: Focus(
          debugLabel: name,
          child: SizedBox(key: ValueKey(name), height: height),
        ),
      ),
    );
    // Their gaps meet at 100, where a reader of places would cross over.
    await pump(
      tester,
      start: side([stop('a', 100), stop('a2', 100), stop('a3', 90)]),
      end: side([stop('b', 100), stop('b2', 60), stop('b3', 90)]),
    );
    const order = ['a', 'a2', 'a3', 'b', 'b2', 'b3'];
    final nodes = [
      for (final name in order)
        Focus.of(tester.element(find.byKey(ValueKey(name)))),
    ];
    nodes.first.requestFocus();
    await tester.pump();
    for (final next in nodes.skip(1)) {
      FocusManager.instance.primaryFocus!.nextFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, next);
    }
    // Nor from a start column that is scrolled out of sight.
    await pump(
      tester,
      start: side([stop('a', 100), stop('a2', 100), stop('a3', 90)]),
      end: side([stop('b', 100), stop('b2', 60), stop('b3', 2000)]),
    );
    scroll.jumpTo(400);
    await tester.pump();
    nodes[2].requestFocus();
    await tester.pump();
    nodes[2].nextFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, nodes[3]);
    scroll.jumpTo(0);
    await tester.pump();
    expect([
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ], order);
  });

  for (final (width, column) in [
    (600.0, 556.0),
    (700.0, 640.0),
    (1040.0, 640.0),
  ]) {
    testWidgets('one alone at $width is $column, from the start', (
      tester,
    ) async {
      await pump(tester, start: side([box('a', 100)]), width: width);
      expect(rectOf(tester, 'a'), Rect.fromLTWH(22, 0, column, 100));
    });
  }

  for (final (start, end) in [(900.0, 2000.0), (2000.0, 900.0)]) {
    testWidgets('the scroll ends with the longer of $start and $end, the '
        'shorter one gone by', (tester) async {
      await pump(
        tester,
        start: side([box('a', start)]),
        end: side([box('b', end)]),
      );
      expect(scroll.position.maxScrollExtent, 1400);
      scroll.jumpTo(1400);
      await tester.pump();
      expect(rectOf(tester, start > end ? 'a' : 'b').bottom, 600);
      expect(
        find.byKey(ValueKey(start > end ? 'b' : 'a')).hitTestable(),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a tap reaches its own column, and nothing between them', (
    tester,
  ) async {
    final taps = <String>[];
    await pump(
      tester,
      start: side([box('a', 500), box('a2', 500, onTap: () => taps.add('a2'))]),
      end: side([box('b', 700), box('b2', 500, onTap: () => taps.add('b2'))]),
    );
    scroll.jumpTo(400);
    await tester.pump();
    await tester.tapAt(rectOf(tester, 'a2').topLeft + const Offset(1, 1));
    await tester.tapAt(rectOf(tester, 'b2').topLeft + const Offset(1, 1));
    await tester.tapAt(const Offset(22 + 486 + 12, 350));
    expect(taps, ['a2', 'b2']);
  });

  testWidgets('a box of either column is brought to the top by its own place', (
    tester,
  ) async {
    await pump(
      tester,
      start: side([box('a', 300), box('a2', 2000)]),
      end: side([box('b', 750), box('b2', 2000)]),
    );
    for (final (name, offset) in [('a2', 300.0), ('b2', 750.0)]) {
      final object = tester.renderObject(
        find.byKey(ValueKey(name), skipOffstage: false),
      );
      final viewport = RenderAbstractViewport.of(object);
      expect(viewport.getOffsetToReveal(object, 0).offset, offset);
    }
  });

  for (final inEnd in [false, true]) {
    testWidgets('a correction from the ${inEnd ? 'end' : 'start'} column '
        'moves the offset in the same frame and lays both out whole', (
      tester,
    ) async {
      Future<void> pumpAt(double above) {
        final held = side([
          box('above', above),
          const _Held(),
          box('held', 2000),
        ]);
        final other = side([box('other', 2000)]);
        return pump(
          tester,
          start: inEnd ? other : held,
          end: inEnd ? held : other,
        );
      }

      await pumpAt(400);
      scroll.jumpTo(700);
      await tester.pump();
      expect(rectOf(tester, 'held').top, -300);
      expect(rectOf(tester, 'other').top, -700);

      await pumpAt(550);
      expect(scroll.offset, 850);
      expect(rectOf(tester, 'held').top, -300);
      expect(rectOf(tester, 'other').top, -850);
      expect(
        scroll.position.maxScrollExtent,
        550 + 2000 - 600,
        reason: 'both columns have their extent again',
      );
      expect(tester.takeException(), isNull);
    });
  }
}

/// A sliver of no extent that answers a change of what stands above it with
/// the correction that holds what stands below it, as a section label of the
/// Report does on a new report.
class _Held extends LeafRenderObjectWidget {
  const _Held();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeld();
}

class _RenderHeld extends RenderSliver {
  double? _preceding;

  @override
  void performLayout() {
    final preceding = constraints.precedingScrollExtent;
    final old = _preceding ?? preceding;
    _preceding = preceding;
    geometry = preceding == old
        ? SliverGeometry.zero
        : SliverGeometry(scrollOffsetCorrection: preceding - old);
  }
}
