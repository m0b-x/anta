import 'package:material_ui/material_ui.dart';

import '../constants/ready_cue_metrics.dart';

/// Pulses [child] once — a slight swell and a halo that grows and fades —
/// the first time [ready] turns true after a first build that was not
/// ready, so a person who did not see that the form can now be finished
/// does.
///
/// At most once per State. A State whose first build is already ready never
/// plays, not even after [ready] goes false and back: an edit opens
/// saveable, and clearing and retyping its title is not news. Never under
/// the platform's reduced motion. The beat waits [ReadyCueMetrics.delay]
/// for the button's own change to enabled to finish. The halo is the
/// scheme's primary — the colour of what it marks — and hugs the button's
/// visible shape, not its taller tap target, so it stands as far off the
/// button on every side. Paint only: the child's size and position never
/// change, nothing reaches semantics and no tap is taken.
class ReadyCue extends StatefulWidget {
  final bool ready;
  final Widget child;

  const ReadyCue({super.key, required this.ready, required this.child});

  @override
  State<ReadyCue> createState() => _ReadyCueState();
}

class _ReadyCueState extends State<ReadyCue>
    with SingleTickerProviderStateMixin {
  /// The wait and the beat in one run, so there is no timer to cancel: a
  /// State disposed during the wait leaves nothing pending.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReadyCueMetrics.delay + ReadyCueMetrics.duration,
  );
  late final CurvedAnimation _beat = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      ReadyCueMetrics.delay.inMicroseconds /
          (ReadyCueMetrics.delay + ReadyCueMetrics.duration).inMicroseconds,
      1,
      curve: ReadyCueMetrics.curve,
    ),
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
    // One tree in every state, so the child's element — a button's ink and
    // focus — is never rebuilt from scratch when the beat starts.
    return CustomPaint(
      painter: _HaloPainter(
        beat: _beat,
        scale: _scale,
        color: Theme.of(context).colorScheme.primary,
      ),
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

/// A stadium behind the child's visible shape — scaled with the child, so
/// the gap is the same on all four sides in every frame — that grows past
/// it, holds its strength through the first part of the spread and fades by
/// the end; nothing at rest or once the beat is over.
class _HaloPainter extends CustomPainter {
  final Animation<double> beat;
  final Animation<double> scale;
  final Color color;

  _HaloPainter({required this.beat, required this.scale, required this.color})
    : super(repaint: beat);

  @override
  void paint(Canvas canvas, Size size) {
    final t = beat.value;
    if (t <= 0 || t >= 1) return;
    final box = Offset.zero & size;
    final shape = Rect.fromCenter(
      center: box.center,
      width: box.width * scale.value,
      height: (box.height - 2 * ReadyCueMetrics.haloInsetY) * scale.value,
    );
    final rect = shape.inflate(ReadyCueMetrics.haloSpread * t);
    const hold = ReadyCueMetrics.haloHoldFraction;
    final strength = t <= hold ? 1.0 : (1 - t) / (1 - hold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      Paint()
        ..color = color.withValues(
          alpha: color.a * ReadyCueMetrics.haloAlpha * strength,
        ),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter oldDelegate) =>
      oldDelegate.beat != beat ||
      oldDelegate.scale != scale ||
      oldDelegate.color != color;
}
