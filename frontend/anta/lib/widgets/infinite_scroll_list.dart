import 'package:material_ui/material_ui.dart';

import '../models/note_metadata.dart';

/// What a list of rows a person can put in order takes beside its rows, each
/// of which has a key then.
class RowReorder {
  const RowReorder({
    required this.onReorder,
    required this.proxyDecorator,
    this.onStart,
    this.onEnd,
  });

  /// The row [oldIndex] goes to [newIndex] of the list without it.
  final ReorderCallback onReorder;
  final ReorderItemProxyDecorator proxyDecorator;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;
}

class InfiniteScrollSliver<T> extends StatefulWidget {
  final List<T> items;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback onLoadMore;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final ScrollController controller;
  final double loadMoreThreshold;

  /// The read [items] came from, handed over by a list that asks for more by
  /// itself while it is too short to be scrolled, which is what asks
  /// otherwise: a page of twenty rows does not fill a tall window of the Mac.
  /// Null, a list waits for a scroll, as the phone's does.
  ///
  /// The read and not a switch, for [items] cannot tell an answer that never
  /// came from a list read again while it was awaited: the rows are the same.
  final PaginatedNotes? fillsAfter;

  /// How often the person had the list read again. Each time is a reason to
  /// ask for more once more after a read that failed, and the only sign of it:
  /// an answer with the rows that are there already never reaches the list.
  final int refreshes;

  /// Has rows be dragged into another order by a handle in them; null for a
  /// list that has none of the person's.
  final RowReorder? reorder;

  const InfiniteScrollSliver({
    super.key,
    required this.items,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onLoadMore,
    required this.itemBuilder,
    required this.controller,
    this.loadMoreThreshold = 200.0,
    this.fillsAfter,
    this.refreshes = 0,
    this.reorder,
  });

  @override
  State<InfiniteScrollSliver<T>> createState() =>
      _InfiniteScrollSliverState<T>();
}

class _InfiniteScrollSliverState<T> extends State<InfiniteScrollSliver<T>> {
  static const _footerKey = ValueKey('footer');

  bool _isMeasuring = false;

  /// While a row is dragged by its handle nothing more is read: another number
  /// of rows calls the drag off.
  bool _isReordering = false;

  /// Whether the list is on screen: one under another page is laid out still,
  /// and would read what nobody sees.
  bool _isShown = true;

  /// The read this last asked for more after.
  PaginatedNotes? _askedAfter;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  /// Also runs as the window or the text zoom changes, either of which can
  /// leave a list that was long enough too short, and as the list is shown
  /// again: each is a reason to ask once more after a read that failed.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.fillsAfter == null) return;
    _followRoom();
    _askedAfter = null;
    _fillViewport();
  }

  void _followRoom() {
    MediaQuery.sizeOf(context);
    MediaQuery.textScalerOf(context);
    _isShown = TickerMode.valuesOf(context).enabled;
  }

  @override
  void didUpdateWidget(covariant InfiniteScrollSliver<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    // A list drawn before its first read was handed none to begin with.
    if (oldWidget.fillsAfter == null && widget.fillsAfter != null) {
      _followRoom();
    }
    if (oldWidget.refreshes != widget.refreshes) _askedAfter = null;
    if (_isReordering && oldWidget.items.length != widget.items.length) {
      // Called off by the framework, which tells nobody.
      _isReordering = false;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => oldWidget.reorder?.onEnd?.call(),
      );
    }
    _fillViewport();
  }

  /// Once the rows are laid out, for only then is it known how far they reach.
  void _fillViewport() {
    if (widget.fillsAfter == null || !widget.hasMore || _isMeasuring) return;
    _isMeasuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isMeasuring = false;
      if (!mounted || !_isShown) return;
      final read = widget.fillsAfter;
      if (read == null || !widget.hasMore || widget.isLoadingMore) return;
      if (_wasAnswered(read) || !widget.controller.hasClients) return;
      final position = widget.controller.position;
      if (position.hasContentDimensions && position.maxScrollExtent <= 0) {
        _askedAfter = read;
        widget.onLoadMore();
      }
    });
  }

  /// Whether more was asked for after [read] and did not come: asking again
  /// would never end. The bloc keeps the read a failed one was to extend, and
  /// one that brought no row counts its page all the same. Any other read is
  /// the list read again, which drops an answer still on its way: that one is
  /// to be asked for again.
  bool _wasAnswered(PaginatedNotes read) => switch (_askedAfter) {
    null => false,
    final asked =>
      identical(read, asked) ||
          (read.currentPage > asked.currentPage &&
              read.notes.length == asked.notes.length),
  };

  /// The listener has to come off the controller the page owns: this sliver
  /// leaves the tree every time the bar swaps to search or selection, while
  /// the controller outlives it, so a listener left behind keeps asking a
  /// defunct element to load another page.
  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || !_isShown || _isReordering) return;
    if (!widget.controller.hasClients) return;

    final maxScroll = widget.controller.position.maxScrollExtent;
    final currentScroll = widget.controller.offset;

    if (maxScroll - currentScroll <= widget.loadMoreThreshold) {
      if (widget.hasMore && !widget.isLoadingMore) {
        widget.onLoadMore();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length + (widget.hasMore ? 1 : 0);
    if (widget.reorder case final reorder?) {
      return SliverReorderableList(
        itemCount: count,
        proxyDecorator: reorder.proxyDecorator,
        onReorderStart: (_) {
          _isReordering = true;
          reorder.onStart?.call();
        },
        onReorderEnd: (_) {
          _isReordering = false;
          reorder.onEnd?.call();
        },
        onReorderItem: reorder.onReorder,
        itemBuilder: _buildItem,
      );
    }
    return SliverList(
      delegate: SliverChildBuilderDelegate(_buildItem, childCount: count),
    );
  }

  Widget _buildItem(BuildContext context, int index) {
    if (index >= widget.items.length) {
      if (widget.isLoadingMore) {
        return const Padding(
          key: _footerKey,
          padding: EdgeInsets.all(16.0),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox.shrink(key: _footerKey);
    }

    return widget.itemBuilder(context, widget.items[index], index);
  }
}
