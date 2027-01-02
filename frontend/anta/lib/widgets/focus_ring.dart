import 'package:material_ui/material_ui.dart';

import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';

/// The Mac's mark of the control that has the keyboard's focus: a line in
/// `primary` just inside the control's own shape, over its fill, taking no
/// room. Material's own mark there is a tint of 10 %, which no ground of the
/// app shows at the 3:1 a state needs.
///
/// Around one `InkWell`, or around a row that holds one; a `ButtonStyleButton`
/// has the same line from `AppTheme`, and one that stands beside the row's
/// `InkWell` keeps it for itself. Off the Mac layout this is [child] alone.
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    this.borderRadius,
    this.within = false,
    this.fillsOnly = false,
    required this.child,
  }) : assert(!within || !fillsOnly, 'a line is for one of the two');

  /// The control's corners; null takes the enclosing [FocusRingCorners]', and
  /// square ones without.
  final BorderRadius? borderRadius;

  /// Drawn while anything in [child] has the focus, a button included: for a
  /// control of several parts that takes no line for each of them, as a
  /// `SegmentedButton`, whose own layer says which part it is.
  final bool within;

  /// Drawn only for a control as large as [child]: for a list that puts the
  /// line round rows it did not build, one of which may hold a few small
  /// controls or an editor in place of being one itself.
  final bool fillsOnly;

  final Widget child;

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? _Ring(
          within: within,
          fillsOnly: fillsOnly,
          borderRadius:
              borderRadius ??
              FocusRingCorners._of(context) ??
              BorderRadius.zero,
          child: child,
        )
      : child;
}

/// The corners a row of a rounded group has, said by the group: the row does
/// not know its place in it, and a square line in an end row is cut off where
/// the group clips.
class FocusRingCorners extends InheritedWidget {
  const FocusRingCorners._({
    super.key,
    required this.borderRadius,
    required super.child,
  });

  /// [child] told its corners, on the Mac layout; [child] itself off it. Every
  /// row of a group goes through here, not the ends alone, so that a row that
  /// stops being one keeps its state, as its key has it.
  static Widget wrap({
    required BorderRadius borderRadius,
    required Widget child,
  }) => MacLayout.active
      ? FocusRingCorners._(
          key: child.key == null ? null : ValueKey<Key>(child.key!),
          borderRadius: borderRadius,
          child: child,
        )
      : child;

  final BorderRadius borderRadius;

  static BorderRadius? _of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FocusRingCorners>()
      ?.borderRadius;

  @override
  bool updateShouldNotify(FocusRingCorners oldWidget) =>
      borderRadius != oldWidget.borderRadius;
}

class _Ring extends StatefulWidget {
  const _Ring({
    required this.borderRadius,
    required this.within,
    required this.fillsOnly,
    required this.child,
  });

  final BorderRadius borderRadius;
  final bool within;
  final bool fillsOnly;
  final Widget child;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> {
  /// Above the control's own node, which it is told from others by. It takes
  /// no focus itself.
  final FocusNode _around = FocusNode(
    debugLabel: 'FocusRing',
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _isShown = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance
      ..addListener(_look)
      ..addHighlightModeListener(_onMode);
  }

  @override
  void dispose() {
    FocusManager.instance
      ..removeListener(_look)
      ..removeHighlightModeListener(_onMode);
    _around.dispose();
    super.dispose();
  }

  void _onMode(FocusHighlightMode _) => _look();

  void _look() {
    final isShown =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional &&
        _isOnControl(FocusManager.instance.primaryFocus);
    if (isShown != _isShown) setState(() => _isShown = isShown);
  }

  /// Whether [focused] is the control's: directly under this one, so not a
  /// switch within the control, and not a button beside it.
  bool _isOnControl(FocusNode? focused) {
    if (focused == null) return false;
    if (widget.within) return focused.ancestors.contains(_around);
    var above = focused.parent;
    while (above != null && _isExcluder(above)) {
      above = above.parent;
    }
    if (above != _around) return false;
    if (widget.fillsOnly && _sizeOf(focused) != _sizeOf(_around)) return false;
    var isOnControl = true;
    focused.context?.visitAncestorElements((element) {
      if (element == context) return false;
      isOnControl = element.widget is! ButtonStyleButton;
      return isOnControl;
    });
    return isOnControl;
  }

  /// Whether [node] is an `ExcludeFocus`'s, which a row that holds the keys
  /// off for a while keeps round its control afterwards.
  static bool _isExcluder(FocusNode node) {
    var isExcluder = false;
    node.context?.visitAncestorElements((element) {
      isExcluder = element.widget is ExcludeFocus;
      return false;
    });
    return isExcluder;
  }

  static Size? _sizeOf(FocusNode node) =>
      switch (node.context?.findRenderObject()) {
        final RenderBox box when box.hasSize => box.size,
        _ => null,
      };

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: _isShown
        ? BoxDecoration(
            borderRadius: widget.borderRadius,
            border: Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: ShellMetrics.focusRingWidth,
            ),
          )
        : const BoxDecoration(),
    child: Focus(
      focusNode: _around,
      includeSemantics: false,
      child: widget.child,
    ),
  );
}
