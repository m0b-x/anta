import 'package:flutter/widgets.dart';

import '../services/app_navigator.dart';

/// Subscribes [observer] to [routeObserver] for the page route this widget
/// sits in, and hands every new route to [onRoute].
///
/// A page that reads `ModalRoute.of(context)` itself depends on all of its
/// route's status, so every push above it rebuilds the whole page in the
/// very frame the new route's barrier starts blocking the page's semantics.
/// Flutter 3.44's semantics flush then follows a clean-geometry ancestor
/// cached in an earlier frame for an off-screen node and throws on that
/// ancestor's cleared geometry (the Report page, 2026-11-29: the cap row's
/// sheet over the scrolled-down page, with TalkBack or the QA harness on).
/// Here only this leaf depends on the route; on that rebuild its [child] is
/// the same widget, so nothing beneath it is rebuilt or marked.
///
/// `RouteObserver.subscribe` calls `didPush` synchronously, inside this
/// leaf's `didChangeDependencies` — so neither the [observer]'s `didPush`
/// nor an [onRoute] may call `setState` on an ancestor, which is mid-build
/// then.
class RouteSubscription extends StatefulWidget {
  const RouteSubscription({
    super.key,
    required this.observer,
    this.routeObserver,
    this.onRoute,
    required this.child,
  });

  /// The aware object told of the route's pushes and pops.
  final RouteAware observer;

  /// The route observer [observer] subscribes to; null for the app's own way,
  /// `AppNavigator.listen`, which also hears for a page in a column of the
  /// Mac's shell.
  final RouteObserver<PageRoute<dynamic>>? routeObserver;

  /// The route the page sits in, whenever it changes; for a page that needs
  /// the route outside a build.
  final ValueChanged<ModalRoute<dynamic>>? onRoute;

  final Widget child;

  @override
  State<RouteSubscription> createState() => _RouteSubscriptionState();
}

class _RouteSubscriptionState extends State<RouteSubscription> {
  ModalRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || identical(route, _route)) return;
    _unsubscribe(widget);
    _route = route;
    _subscribe();
    widget.onRoute?.call(route);
  }

  @override
  void didUpdateWidget(RouteSubscription oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.observer, widget.observer) &&
        identical(oldWidget.routeObserver, widget.routeObserver)) {
      return;
    }
    _unsubscribe(oldWidget);
    _subscribe();
  }

  @override
  void dispose() {
    _unsubscribe(widget);
    super.dispose();
  }

  void _subscribe() {
    if (_route case final PageRoute<dynamic> route) {
      if (widget.routeObserver case final routeObserver?) {
        routeObserver.subscribe(widget.observer, route);
      } else {
        AppNavigator.listen(widget.observer, context);
      }
    }
  }

  /// Unsubscribes the aware object [from] held, from the observer it held.
  void _unsubscribe(RouteSubscription from) {
    if (_route is! PageRoute) return;
    if (from.routeObserver case final routeObserver?) {
      routeObserver.unsubscribe(from.observer);
    } else {
      AppNavigator.unlisten(from.observer);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
