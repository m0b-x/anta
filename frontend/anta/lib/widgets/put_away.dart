import 'package:material_ui/material_ui.dart';

import '../constants/shell_metrics.dart';

/// [child], kept as it is and while it [isAway] neither drawn nor animated.
///
/// A tooltip open on something in it would stay: it is drawn over the window
/// and not with the button it belongs to, it goes only at the end of its fade,
/// which needs the tickers that are stopped here, and as long as one is open
/// it takes every Escape in the app. So the tooltips are dismissed as the
/// child goes, and with one open the tickers run on until it has faded.
///
/// Not by a [TooltipVisibility] over the child: that builds whatever a tooltip
/// is around anew, and a button that had the keys would come back without
/// them.
class PutAway extends StatefulWidget {
  const PutAway({super.key, required this.isAway, required this.child});

  final bool isAway;
  final Widget child;

  @override
  State<PutAway> createState() => _PutAwayState();
}

class _PutAwayState extends State<PutAway> with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  bool _isFading = false;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this, duration: ShellMetrics.tooltipFade)
      ..addStatusListener((status) {
        if (status.isCompleted) setState(() => _isFading = false);
      });
  }

  @override
  void didUpdateWidget(PutAway oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAway && !oldWidget.isAway) {
      // Not in the build: a tooltip nothing has been seen of yet goes in the
      // same call, and marks the overlay for another.
      WidgetsBinding.instance.addPostFrameCallback((_) => _dismissTooltips());
    }
  }

  void _dismissTooltips() {
    if (!mounted || !widget.isAway || !Tooltip.dismissAllToolTips()) return;
    _fade.reset();
    setState(() => _isFading = true);
    // From the frame that starts the child's tickers again, so that it is not
    // over before the tooltip's own fade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fade.forward();
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: widget.isAway,
    child: TickerMode(
      enabled: !widget.isAway || _isFading,
      child: widget.child,
    ),
  );
}
