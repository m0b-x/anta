import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';

/// A thin progress bar for a page that waits on the cloud, drawn over the
/// content's top edge.
///
/// Its box is always [AppBarMetrics.activityBarHeight] tall, shown or not,
/// so nothing under it moves; hidden, it holds no indicator, so an idle page
/// runs no animation. Once shown it stays [AppBarMetrics.activityBarMinVisible]
/// at least, since an ordinary pull would otherwise flash.
class SyncActivityBar extends StatefulWidget {
  /// Whether the page waits on the cloud now.
  final bool active;

  /// How far a run with a known total has come, 0 to 1; null runs the bar
  /// without a promise.
  final double? value;

  const SyncActivityBar({super.key, required this.active, this.value});

  @override
  State<SyncActivityBar> createState() => _SyncActivityBarState();
}

class _SyncActivityBarState extends State<SyncActivityBar> {
  bool _shown = false;

  /// The least time the bar stays, timed and never read off a clock: a
  /// clock is real time under a widget test, a timer is not.
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    if (widget.active) _show();
  }

  @override
  void didUpdateWidget(SyncActivityBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      if (!_shown) setState(_show);
    } else if (!(_hold?.isActive ?? false)) {
      setState(() => _shown = false);
    }
  }

  void _show() {
    _shown = true;
    _hold?.cancel();
    _hold = Timer(AppBarMetrics.activityBarMinVisible, () {
      if (!widget.active) setState(() => _shown = false);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Silent and untouchable: the status row already says what sync does
    // and the page announces it, and the search field lies under the bar.
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox(
          height: AppBarMetrics.activityBarHeight,
          width: double.infinity,
          child: AnimatedSwitcher(
            duration: AppBarMetrics.activityBarFade,
            child: _shown
                ? SizedBox.expand(
                    key: const ValueKey(true),
                    child: LinearProgressIndicator(
                      value: widget.value,
                      minHeight: AppBarMetrics.activityBarHeight,
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey(false)),
          ),
        ),
      ),
    );
  }
}
