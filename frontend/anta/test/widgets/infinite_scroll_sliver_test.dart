import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/note_metadata.dart';
import 'package:anta/widgets/infinite_scroll_list.dart';

/// A list of [count] notes after its [page]th page.
PaginatedNotes _read(int count, {int page = 1, bool hasMore = true}) {
  final at = DateTime.utc(2026);
  return PaginatedNotes(
    notes: [
      for (var i = 0; i < count; i++)
        NoteMetadata(
          id: '$i',
          folderId: 'f',
          title: 'Note $i',
          preview: '',
          contentLength: 0,
          chunkCount: 1,
          isCompressed: false,
          createdAt: at,
          updatedAt: at,
        ),
    ],
    currentPage: page,
    totalPages: 9,
    totalCount: 99,
    hasMore: hasMore,
  );
}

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
    PaginatedNotes? fillsAfter,
    int refreshes = 0,
    int count = 20,
    bool hasMore = true,
    bool isLoadingMore = false,
    bool isShown = true,
  }) => tester.pumpWidget(
    MaterialApp(
      home: TickerMode(
        enabled: isShown,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            InfiniteScrollSliver<int>(
              items: List<int>.generate(count, (i) => i),
              hasMore: hasMore,
              isLoadingMore: isLoadingMore,
              controller: controller,
              onLoadMore: onLoadMore,
              fillsAfter: fillsAfter,
              refreshes: refreshes,
              itemBuilder: (context, item, index) => const SizedBox(height: 40),
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets('one that fills its viewport asks for more until it does, once '
      'after each read and only while it is shown', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    Future<void> show(
      PaginatedNotes read, {
      bool isLoadingMore = false,
      bool isShown = true,
    }) async {
      await pumpShort(
        tester,
        controller: controller,
        onLoadMore: () => calls++,
        fillsAfter: read,
        count: read.notes.length,
        hasMore: read.hasMore,
        isLoadingMore: isLoadingMore,
        isShown: isShown,
      );
      await tester.pump();
    }

    final first = _read(20);
    await show(first);
    expect(calls, 1, reason: '800 of 1300');
    await show(first, isLoadingMore: true);
    await show(first);
    expect(calls, 1, reason: 'the read failed');
    await show(first);
    expect(calls, 1, reason: 'it failed before a frame saw it on its way');

    final again = _read(20);
    await show(again);
    expect(calls, 2, reason: 'the list was read again meanwhile');
    await show(_read(20, page: 2));
    expect(calls, 2, reason: 'the page had nothing on it');

    await show(_read(30, page: 2));
    expect(calls, 3, reason: '1200 of 1300');
    final full = _read(40, page: 3);
    await show(full);
    expect(calls, 3, reason: 'it is full');

    tester.view.physicalSize = const Size(400, 1800);
    await tester.pump();
    await tester.pump();
    expect(calls, 4, reason: 'the window grew');

    await show(full, isShown: false);
    tester.view.physicalSize = const Size(400, 1900);
    await tester.pump();
    await tester.pump();
    expect(calls, 4, reason: 'it is covered');
    await show(full);
    expect(calls, 5, reason: 'it is shown again, and short still');
    await show(_read(41, page: 4, hasMore: false));
    expect(calls, 5, reason: 'nothing is left');
  });

  testWidgets('one that fills its viewport asks once more each time the person '
      'has it read again', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    final read = _read(20);
    for (final refreshes in [0, 1, 1, 2]) {
      await pumpShort(
        tester,
        controller: controller,
        onLoadMore: () => calls++,
        fillsAfter: read,
        refreshes: refreshes,
      );
      await tester.pump();
      expect(calls, refreshes + 1);
    }
  });

  testWidgets('one that fills its viewport does not ask as it is moved under '
      'another page', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    final read = _read(20);
    for (final (isShown, offset, asked) in [(false, 100.0, 0), (true, 0.0, 1)]) {
      await pumpShort(
        tester,
        controller: controller,
        onLoadMore: () => calls++,
        fillsAfter: read,
        isShown: isShown,
      );
      await tester.pump();
      expect(calls, 0, reason: 'it is long enough');
      controller.jumpTo(offset);
      expect(calls, asked);
    }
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
    await pumpShort(tester, controller: controller, onLoadMore: () => calls++);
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
