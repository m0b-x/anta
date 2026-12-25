import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Paints [child] less than a device pixel away from where it is laid out, so
/// that its top left corner stands on the device's pixel grid.
///
/// A plot snaps its lines within its own box, and its layer cannot know where
/// that box stands: under a line of text scaled to 62.4 dp, or a page scrolled
/// by a third of a pixel, each crisp line would smear over two pixel rows. The
/// layout is not touched, and the child's transform says where it is painted,
/// so a touch reaches what is seen.
///
/// The shift belongs to where the child stands, and a layer between them may
/// move the child without painting this. So it is worked out again whenever this
/// paints, when the nearest route settles — entering, or as one that covered it
/// leaves — when the nearest list stops or jumps, and when the screen changes.
///
/// Nothing else is watched. The child may rest up to half a device pixel off
/// where it is moved by what paints none of this: a sibling that resizes above
/// a list item with a repaint boundary of its own, an outer route that slides a
/// nested `Navigator`, an `AnimatedSlide` above a repaint boundary, a list
/// whose overscroll stretch falls back to a `Transform`. No plot stands in one.
class DevicePixelAligned extends StatefulWidget {
  const DevicePixelAligned({super.key, required this.child});

  /// Keeps its picture while it is moved where it is a [RepaintBoundary].
  final Widget child;

  @override
  State<DevicePixelAligned> createState() => _DevicePixelAlignedState();
}

class _DevicePixelAlignedState extends State<DevicePixelAligned> {
  /// The route's own animation, and the one that moves it as another covers it.
  List<Animation<double>> _routeMotions = const [];
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final position = Scrollable.maybeOf(context)?.position;
    _unsubscribe();
    _routeMotions = [?route?.animation, ?route?.secondaryAnimation];
    _position = position;
    for (final motion in _routeMotions) {
      motion.addStatusListener(_onRouteStatus);
    }
    position?.addListener(_onScroll);
    position?.isScrollingNotifier.addListener(_onScroll);
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  void _unsubscribe() {
    for (final motion in _routeMotions) {
      motion.removeStatusListener(_onRouteStatus);
    }
    _position?.removeListener(_onScroll);
    _position?.isScrollingNotifier.removeListener(_onScroll);
  }

  void _onRouteStatus(AnimationStatus status) {
    if (!status.isAnimating) _align();
  }

  /// At rest alone: a stop, or a jump, which never scrolls. Between them a
  /// shift worked out for another offset is under a pixel off and moving.
  void _onScroll() {
    if (!_position!.isScrollingNotifier.value) _align();
  }

  void _align() => context.findRenderObject()?.markNeedsPaint();

  @override
  Widget build(BuildContext context) => _PixelAlignment(
    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    screen: MediaQuery.sizeOf(context),
    child: widget.child,
  );
}

class _PixelAlignment extends SingleChildRenderObjectWidget {
  const _PixelAlignment({
    required this.devicePixelRatio,
    required this.screen,
    required super.child,
  });

  final double devicePixelRatio;
  final Size screen;

  @override
  _RenderPixelAlignment createRenderObject(BuildContext context) =>
      _RenderPixelAlignment(devicePixelRatio, screen);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPixelAlignment renderObject,
  ) => renderObject
    ..devicePixelRatio = devicePixelRatio
    ..screen = screen;
}

class _RenderPixelAlignment extends RenderProxyBox {
  _RenderPixelAlignment(this._devicePixelRatio, this._screen);

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Read by nothing: a new one may have moved the box.
  Size _screen;
  set screen(Size value) {
    if (value == _screen) return;
    _screen = value;
    markNeedsPaint();
  }

  /// What the child was last painted away from its layout.
  Offset _shift = Offset.zero;

  /// From the box's own corner on the screen to the nearest whole device
  /// pixel. None under a transform that is more than a move: a scaled line has
  /// no pixel row to stand on, and the shift would be scaled with it.
  Offset _shiftToGrid() {
    final origin = MatrixUtils.getAsTranslation(getTransformTo(null));
    if (origin == null) return Offset.zero;
    return Offset(_toGrid(origin.dx), _toGrid(origin.dy));
  }

  double _toGrid(double logical) {
    final physical = logical * _devicePixelRatio;
    return (physical.roundToDouble() - physical) / _devicePixelRatio;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _shift = _shiftToGrid();
    super.paint(context, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _shift,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );
}
