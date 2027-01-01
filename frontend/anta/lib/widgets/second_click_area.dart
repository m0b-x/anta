import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../utils/second_click.dart';
import 'click_areas.dart';
import 'form_sheet_presenter.dart';
import 'split_panel.dart';

/// The Mac's one rule for a click that comes right after another: where the
/// first has opened or closed something, the second presses nothing.
///
/// A panel, a popover or a dialog is under the pointer from its first frame,
/// with its ground, its rows and its Delete; and where one has just gone, the
/// page it covered, or the panel under it, is there as soon. A hand that clicks
/// twice meant neither.
///
/// One for the whole window, above the navigator, so that it holds for what a
/// route uncovers as well as for the route. With it the app hears its clicks
/// ([SecondClick]). Off the Mac layout it is [child] alone.
class SecondClickArea extends StatelessWidget {
  const SecondClickArea({super.key, required this.child});

  /// Tells of the panels, the popovers and the dialogs that come and go, in
  /// `main.dart`'s `navigatorObservers`.
  static final NavigatorObserver routes = _SpendingRoutes();

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MacLayout.active ? _SecondClickArea(child: child) : child;
}

class _SecondClickArea extends StatefulWidget {
  const _SecondClickArea({required this.child});

  final Widget child;

  @override
  State<_SecondClickArea> createState() => _SecondClickAreaState();
}

class _SecondClickAreaState extends State<_SecondClickArea> {
  @override
  void initState() {
    super.initState();
    SecondClick.instance.listen();
  }

  @override
  void dispose() {
    SecondClick.instance.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FollowingClickArea(
    isCaught: () => SecondClick.instance.isSpent,
    child: widget.child,
  );
}

class _SpendingRoutes extends NavigatorObserver {
  /// Not on a menu: a second click on its button closes it again, as the
  /// system's does.
  static void _spendOn(Route<dynamic> route) {
    if (route is FormPanelRoute ||
        route is FormPopoverRoute ||
        route is SplitPanelRoute ||
        route is RawDialogRoute) {
      SecondClick.instance.spend();
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _spendOn(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _spendOn(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _spendOn(route);
}
