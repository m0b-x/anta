import 'package:flutter/widgets.dart';

import 'app_navigator.dart';
import 'shell_controller.dart';

/// Why a page is asked whether it may be disposed.
enum LeaveReason {
  /// Another page takes its place in its column, under the same section.
  replaced,

  /// A section, or Root, was picked: another, or the selected one, whose page
  /// comes back from under this one.
  section,

  /// The way back to the page below it, or to its column's first.
  back,

  /// The panel it is in closes, and every page of it goes.
  closed,
}

/// Answers true once what the page holds is written or given up, so that it
/// may be disposed; false keeps it, and what is selected with it. The whole
/// contract is on [PageSeat.guard].
typedef LeaveAsk = Future<bool> Function(LeaveReason reason);

/// Where a page sits — on a route of its own, or in a column of the Mac's
/// shell, where all of them share the home route and a route's own answers
/// are about the window and not about the page.
///
/// What a page is told of the same thing comes through its `RouteAware`
/// callbacks, by `AppNavigator.listen`.
abstract interface class PageSeat {
  /// The seat of the page [context] is in, or null where no page is known: a
  /// context above every route, one already unmounted (a `State`'s inside
  /// its `dispose`), a navigator without the app's observer.
  ///
  /// Walked for and never inherited: a page that depended on its route would
  /// be rebuilt whole by every sheet over it (`RouteSubscription`). So it can
  /// be asked anywhere the tree can be walked, `initState` included.
  static PageSeat? of(BuildContext context) {
    if (!context.mounted) return null;
    return ShellSeat.of(context)?.seat ?? RouteSeat._around(context);
  }

  /// Whether the page is the one on screen (D8 of `docs/macos-seam.md`): no
  /// page over it, whatever sheet, dialog or menu is. Those hide no page, on
  /// the phone either.
  bool get isShown;

  /// [isShown], and nothing at all over the page.
  bool get isFrontmost;

  /// Takes the page away, wherever it sits, handing [result] to whoever
  /// opened it.
  ///
  /// The page's own decision, so at once and unasked: what it holds it has
  /// written or given up, and its [guard] is not consulted. A pick of the
  /// user's that waits for an answer goes on waiting, and one that waited for
  /// this page's has it. A question the page's own ask has put up, still open,
  /// holds that pick until it is closed; under anything else over the window
  /// the pick is dropped, as it is under any answer.
  ///
  /// The page alone: whatever lies over it stays, and is its opener's to
  /// close. It may be a form with something typed in it, or another page's
  /// notice, and neither would be asked.
  void leave([Object? result]);

  /// Has the page asked before a column disposes it, until the returned
  /// function is called — from the page's `dispose`, and safe to call twice.
  /// For a page that holds what `dispose` does not write: a click in the
  /// sidebar passes no `PopScope`.
  ///
  /// [isClean] says whether disposing the page now loses nothing. It is read
  /// synchronously and often; a throw counts as not clean, and is reported.
  ///
  /// [ask] is asked only while the page is not clean. True means that what it
  /// held is written or given up, and from then on [isClean] answers true
  /// until the page takes new input: a yes while it still answers false is a
  /// refusal, and reported. The answer may take as long as it needs, for a
  /// limit would make a slow write a lost one; one that throws is a refusal.
  ///
  /// A page may stay after its yes: a page below it refused, a newer pick
  /// overtook this one, the shell went away. It is clean then, and its guard
  /// stands as before.
  ///
  /// A page that has a `PopScope` too, the phone's guard, asks once: its own
  /// discard makes it clean before it leaves.
  ///
  /// An ask must not wait for a move of its own shell, which waits for the
  /// ask: the user's way back from the very page being asked is refused at
  /// once. The page's own [leave] is no such move.
  VoidCallback guard({
    required ValueGetter<bool> isClean,
    required LeaveAsk ask,
  });
}

/// The seat of a page on [route]: every page on the phone, and on the Mac
/// one pushed over the window.
class RouteSeat implements PageSeat {
  const RouteSeat(this.route);

  final Route<dynamic> route;

  /// By the content each route shows and not by `ModalRoute.of`, which is a
  /// dependency on the route.
  static RouteSeat? _around(BuildContext context) {
    final contents = {
      for (final route in AppNavigator.routeObserver.mountedRoutes)
        ?route.subtreeContext: route,
    };
    RouteSeat? found;
    bool visit(Element element) {
      if (contents[element] case final route?) found = RouteSeat(route);
      return found == null;
    }

    if (visit(context as Element)) context.visitAncestorElements(visit);
    return found;
  }

  /// Read from the pages the observer kept, so it holds for one built with a
  /// page already above it. A popup's own route is no page and never shown;
  /// with no page known the answer is yes. A route that is gone is not shown:
  /// a seat may be held across an await.
  @override
  bool get isShown {
    final navigator = route.navigator;
    if (navigator == null) return false;
    final pages = AppNavigator.routeObserver.livePages(navigator);
    return pages.isEmpty || identical(pages.last, route);
  }

  @override
  bool get isFrontmost => isShown && route.isCurrent;

  /// Popped when it is on top, else removed from under whatever is over it,
  /// which stays. Removed too with a drawer open on it: a pop would close the
  /// drawer, keep the page and lose [result]. The navigator's first route is
  /// not left: an empty navigator is a blank window.
  @override
  void leave([Object? result]) {
    final navigator = route.navigator;
    if (navigator == null || !route.isActive || route.isFirst) return;
    if (route.isCurrent && !route.willHandlePopInternally) {
      navigator.pop(result);
    } else {
      navigator.removeRoute(route, result);
    }
  }

  /// Registers nothing: a route's guard is the page's own `PopScope`, on both
  /// platforms.
  @override
  VoidCallback guard({
    required ValueGetter<bool> isClean,
    required LeaveAsk ask,
  }) => () {};
}
