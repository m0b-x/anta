import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/widgets/infinite_scroll_list.dart';

/// The paging sliver listens on a controller it does not own.
///
/// Both note lists swap it out of the tree whenever their bar becomes a
/// search field or a selection bar, while the page keeps the controller — so
/// a listener left behind goes on calling `onLoadMore` for an element that is
/// gone, once per round trip.
void main() {
  Widget host({
    required ScrollController controller,
    required bool withSliver,
    required VoidCallback onLoadMore,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          controller: controller,
          slivers: [
            if (withSliver)
              InfiniteScrollSliver<int>(
                items: List<int>.generate(40, (i) => i),
                hasMore: true,
                isLoadingMore: false,
                controller: controller,
                onLoadMore: onLoadMore,
                itemBuilder: (context, item, index) =>
                    SizedBox(height: 40, child: Text('row $item')),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) =>
                      SizedBox(height: 40, child: Text('$index')),
                  childCount: 40,
                ),
              ),
          ],
        ),
      ),
    );
  }

  testWidgets('the sliver stops listening when it leaves the tree', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var loadMoreCalls = 0;

    await tester.pumpWidget(
      host(
        controller: controller,
        withSliver: true,
        onLoadMore: () => loadMoreCalls++,
      ),
    );
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(
      loadMoreCalls,
      greaterThan(0),
      reason: 'the listener has to work in the first place',
    );

    await tester.pumpWidget(
      host(
        controller: controller,
        withSliver: false,
        onLoadMore: () => loadMoreCalls++,
      ),
    );
    controller.jumpTo(0);
    await tester.pump();
    final afterRemoval = loadMoreCalls;

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();

    expect(
      loadMoreCalls,
      afterRemoval,
      reason:
          'the sliver is gone; scrolling the controller it borrowed must not '
          'reach its onLoadMore any more',
    );
  });

  /// Twenty rows of forty, 800 in all, to begin with.
  Future<void> pumpShort(
    WidgetTester tester, {
    required ScrollController controller,
    required VoidCallback onLoadMore,
    bool fillsViewport = true,
    int count = 20,
    bool hasMore = true,
    bool isLoadingMore = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: CustomScrollView(
        controller: controller,
        slivers: [
          InfiniteScrollSliver<int>(
            items: List<int>.generate(count, (i) => i),
            hasMore: hasMore,
            isLoadingMore: isLoadingMore,
            controller: controller,
            onLoadMore: onLoadMore,
            fillsViewport: fillsViewport,
            itemBuilder: (context, item, index) => const SizedBox(height: 40),
          ),
        ],
      ),
    ),
  );

  testWidgets('one that fills its viewport asks for more until it does, and '
      'not twice for what brought nothing', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    Future<void> show({
      int count = 20,
      bool hasMore = true,
      bool isLoadingMore = false,
    }) async {
      await pumpShort(
        tester,
        controller: controller,
        onLoadMore: () => calls++,
        count: count,
        hasMore: hasMore,
        isLoadingMore: isLoadingMore,
      );
      await tester.pump();
    }

    await show();
    expect(calls, 1, reason: '800 of 1300');
    await show(isLoadingMore: true);
    await show();
    expect(calls, 1, reason: 'the read failed');

    await show(isLoadingMore: true);
    await show(count: 30);
    expect(calls, 2, reason: '1200 of 1300');
    await show(count: 30, isLoadingMore: true);
    await show(count: 40);
    expect(calls, 2, reason: 'it is full');

    tester.view.physicalSize = const Size(400, 1800);
    await tester.pump();
    await tester.pump();
    expect(calls, 3, reason: 'the window grew');
    await show(count: 40, isLoadingMore: true);
    await show(count: 41, hasMore: false);
    expect(calls, 3, reason: 'nothing is left');
  });

  testWidgets('one that does not waits for a scroll, however short', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 1300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    await pumpShort(
      tester,
      controller: controller,
      onLoadMore: () => calls++,
      fillsViewport: false,
    );
    await tester.pump();
    expect(calls, 0);
  });

  testWidgets('it follows the controller it is handed to a new one', (
    tester,
  ) async {
    final first = ScrollController();
    final second = ScrollController();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    var loadMoreCalls = 0;

    await tester.pumpWidget(
      host(
        controller: first,
        withSliver: true,
        onLoadMore: () => loadMoreCalls++,
      ),
    );
    await tester.pumpWidget(
      host(
        controller: second,
        withSliver: true,
        onLoadMore: () => loadMoreCalls++,
      ),
    );

    second.jumpTo(second.position.maxScrollExtent);
    await tester.pump();

    expect(
      loadMoreCalls,
      greaterThan(0),
      reason:
          'a rebuilt page hands over a new controller; the sliver has to '
          'rebind rather than keep listening to the old one',
    );
  });
}
