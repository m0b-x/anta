import 'package:material_ui/material_ui.dart';

class InfiniteScrollSliver<T> extends StatefulWidget {
  final List<T> items;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback onLoadMore;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final ScrollController controller;
  final double loadMoreThreshold;

  /// Asks for more by itself while the list is too short to be scrolled, which
  /// is what asks otherwise: a page of twenty rows does not fill a tall window
  /// of the Mac. Off, a list waits for a scroll, as the phone's does.
  final bool fillsViewport;

  const InfiniteScrollSliver({
    super.key,
    required this.items,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onLoadMore,
    required this.itemBuilder,
    required this.controller,
    this.loadMoreThreshold = 200.0,
    this.fillsViewport = false,
  });

  @override
  State<InfiniteScrollSliver<T>> createState() =>
      _InfiniteScrollSliverState<T>();
}

class _InfiniteScrollSliverState<T> extends State<InfiniteScrollSliver<T>> {
  bool _isMeasuring = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  /// Also runs as the window or the text zoom changes, either of which can
  /// leave a list that was long enough too short.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.fillsViewport) return;
    MediaQuery.sizeOf(context);
    MediaQuery.textScalerOf(context);
    _fillViewport();
  }

  @override
  void didUpdateWidget(covariant InfiniteScrollSliver<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    // An answer that brought nothing: a read that failed. Asking again for it
    // here would never end.
    final cameBackEmpty =
        oldWidget.isLoadingMore &&
        !widget.isLoadingMore &&
        oldWidget.items.length == widget.items.length;
    if (!cameBackEmpty) _fillViewport();
  }

  /// Once the rows are laid out, for only then is it known how far they reach.
  void _fillViewport() {
    if (!widget.fillsViewport || !widget.hasMore || _isMeasuring) return;
    _isMeasuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isMeasuring = false;
      if (!mounted || !widget.hasMore || widget.isLoadingMore) return;
      if (!widget.controller.hasClients) return;
      final position = widget.controller.position;
      if (position.hasContentDimensions && position.maxScrollExtent <= 0) {
        widget.onLoadMore();
      }
    });
  }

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
    if (!mounted) return;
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
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        if (index >= widget.items.length) {
          if (widget.isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return const SizedBox.shrink();
        }

        return widget.itemBuilder(context, widget.items[index], index);
      }, childCount: widget.items.length + (widget.hasMore ? 1 : 0)),
    );
  }
}
