import 'package:flutter/widgets.dart';

import 'app_navigator.dart';
import 'shell_controller.dart';

/// Why a page is asked whether it may be disposed.
enum LeaveReason {
  /// Another page takes its place in its column, under the same section.
  replaced,

  /// Another section, or Root, was picked.
  section,

  /// The way back to the page below it.
  back,
}

/// Answers true once what the page holds is written or given up, so that it
/// may be disposed; false keeps it, and what is selected with it.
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
  void leave([Object? result]);

  /// Has [ask] answered before a column disposes the page, until the returned
  /// function is called — from the page's `dispose`, and safe to call twice.
  ///
  /// For a page that holds what `dispose` does not write: a click in the
  /// sidebar passes no `PopScope`. The answer may take as long as it needs,
  /// for a limit would make a slow write a lost one; one that throws counts
  /// as a refusal.
  VoidCallback guard(LeaveAsk ask);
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

  /// Popped, with the page's own sheets and dialogs first: they would stay up
  /// over the page beneath, which hears that it is shown from a pop alone.
  /// Under another page the route is removed, and what is over it stays. The
  /// navigator's first route is not left: an empty navigator is a blank
  /// window.
  @override
  void leave([Object? result]) {
    final navigator = route.navigator;
    if (navigator == null || !route.isActive || route.isFirst) return;
    if (route.isCurrent || isShown) {
      navigator
        ..popUntil((top) => identical(top, route))
        ..pop(result);
    } else {
      navigator.removeRoute(route, result);
    }
  }

  /// Registers nothing: a route's guard is the page's own `PopScope`, on both
  /// platforms.
  @override
  VoidCallback guard(LeaveAsk ask) => () {};
}
