import 'package:material_ui/material_ui.dart';

import '../constants/ready_cue_metrics.dart';

/// Pulses [child] once — a slight swell and a fading halo — the first time
/// [ready] turns true after a first build that was not ready, so a person
/// who did not see that the form can now be finished does.
///
/// At most once per State. A State whose first build is already ready never
/// plays, not even after [ready] goes false and back: an edit opens
/// saveable, and clearing and retyping its title is not news. Never under
/// the platform's reduced motion. Paint only: the child's size and position
/// never change, nothing reaches semantics and no tap is taken.
class ReadyCue extends StatefulWidget {
  final bool ready;
  final Widget child;

  /// The halo's colour; the scheme's primary when null.
  final Color? color;

  const ReadyCue({
    super.key,
    required this.ready,
    required this.child,
    this.color,
  });

  @override
  State<ReadyCue> createState() => _ReadyCueState();
}

class _ReadyCueState extends State<ReadyCue>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReadyCueMetrics.duration,
  );
  late final CurvedAnimation _beat = CurvedAnimation(
    parent: _controller,
    curve: ReadyCueMetrics.curve,
  );

  /// Up to the peak over the first half of the beat, back over the second.
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1, end: ReadyCueMetrics.peakScale),
      weight: 1,
    ),
    TweenSequenceItem(
      tween: Tween(begin: ReadyCueMetrics.peakScale, end: 1),
      weight: 1,
    ),
  ]).animate(_beat);

  /// Spent: played already, or ready on the first build.
  bool _played = false;

  @override
  void initState() {
    super.initState();
    _played = widget.ready;
  }

  @override
  void didUpdateWidget(ReadyCue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_played || oldWidget.ready || !widget.ready) return;
    _played = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _beat.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    // One tree in every state, so the child's element — a button's ink and
    // focus — is never rebuilt from scratch when the beat starts.
    return CustomPaint(
      painter: _HaloPainter(beat: _beat, color: color),
      child: AnimatedBuilder(
        animation: _scale,
        child: widget.child,
        builder: (context, child) => Transform.scale(
          scale: _scale.value,
          transformHitTests: false,
          child: child,
        ),
      ),
    );
  }
}

/// A stadium behind the child that grows past it and fades as the beat runs;
/// nothing at rest or once the beat is over.
class _HaloPainter extends CustomPainter {
  final Animation<double> beat;
  final Color color;

  _HaloPainter({required this.beat, required this.color})
    : super(repaint: beat);

  @override
  void paint(Canvas canvas, Size size) {
    final t = beat.value;
    if (t <= 0 || t >= 1) return;
    final rect = (Offset.zero & size).inflate(ReadyCueMetrics.haloSpread * t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      Paint()
        ..color = color.withValues(
          alpha: color.a * ReadyCueMetrics.haloAlpha * (1 - t),
        ),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter oldDelegate) =>
      oldDelegate.beat != beat || oldDelegate.color != color;
}
