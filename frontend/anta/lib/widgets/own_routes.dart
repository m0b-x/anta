import 'dart:async';

import 'package:flutter/widgets.dart';

import 'form_sheet_presenter.dart' show topRouteOf;

/// The sheets, dialogs and menus one page or sheet has opened over itself, by
/// their handles: where it is taken away unasked they go with it, and a notice
/// that came over them by itself stays.
///
/// Each keeps its own. A sheet that opens another lets go of that one as it is
/// taken away in turn ([closeAfterFrame]).
class OwnRoutes {
  final Set<Route<dynamic>> _routes = {};

  /// Does [open] and holds the route it pushes until that one has gone. Only
  /// one pushed before [open] returns is known for its own, and only over the
  /// one that was on top: where [open] takes that away, what is on top then may
  /// be a page that lay under it.
  ///
  /// Answers [open]'s own future: an answer that came a turn later would be
  /// lost to a click outside two popovers (`showFormSheet`).
  Future<T> hold<T>(BuildContext context, Future<T> Function() open) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final before = topRouteOf(navigator);
    final answer = open();
    final pushed = topRouteOf(navigator);
    if (pushed != null &&
        !identical(pushed, before) &&
        (before?.isActive ?? true)) {
      _routes.add(pushed);
      unawaited(pushed.popped.whenComplete(() => _routes.remove(pushed)));
    }
    return answer;
  }

  /// Takes away what is still open, unanswered.
  void close() {
    for (final route in _routes.toList().reversed) {
      if (route.isActive) route.navigator?.removeRoute(route);
    }
    _routes.clear();
  }

  /// [close] for a `dispose`, in which no route can be taken away.
  void closeAfterFrame() {
    if (_routes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => close());
  }
}
