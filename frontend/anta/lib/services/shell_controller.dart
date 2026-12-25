import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/nav_destination.dart';
import 'page_seat.dart';

/// Where a page opened on the Mac lands.
///
/// [section] selects a sidebar row and gives its page the whole content area;
/// [sectionList] selects it and seats its page in the list column; [detail]
/// replaces what the detail column shows; [deeper] goes one level down in the
/// asking column. [root] pushes a route over the whole window, as on the
/// phone.
enum PagePlace { root, section, sectionList, detail, deeper }

/// The columns beside the sidebar. A page that has the content area to itself
/// sits in [detail], the column that is always there.
enum ShellColumn { list, detail }

/// The pages opened without a `NavDestination` — launch restore cannot
/// rebuild them — which a [PlaceRule] still has to be able to name.
enum UnstampedPage {
  newNote,
  search,
  reportDetail,
  check,
  guideTopic,
  shortcutEditor,
  vocabularyEditor,
}

/// Places one kind of page by the column that asked for it, null when none
/// did: a sidebar row, the launch replay, a platform's tap.
typedef PlaceRule = PagePlace Function(ShellColumn? from);

PagePlace _section(ShellColumn? from) => PagePlace.section;

/// Which pages the shell seats, by `NavDestinationKind` or [UnstampedPage].
/// An absent one is a route over the window, as on the phone, so a surface
/// moves into the columns with one entry here and no change to its `toX`.
const Map<Enum, PlaceRule> shellPlaces = {
  NavDestinationKind.calendar: _section,
  NavDestinationKind.calendarOverview: _section,
  NavDestinationKind.calendarReport: _section,
  NavDestinationKind.calendarChecks: _section,
  NavDestinationKind.calendarCategories: _section,
  NavDestinationKind.alerts: _section,
  NavDestinationKind.allNotes: _section,
  NavDestinationKind.recentNotes: _section,
  NavDestinationKind.counterManagement: _section,
  NavDestinationKind.charts: _section,
};

/// One page in a column.
class ColumnEntry {
  ColumnEntry(this.page, {this.destination});

  final Widget page;

  /// What can rebuild [page] at the next launch; null for the root browser
  /// and for a page nothing can rebuild.
  final NavDestination? destination;

  final Completer<Object?> _left = Completer<Object?>();

  /// Completes when the entry leaves its column, as a push completes when its
  /// route is popped: callers await one to refresh what they show.
  Future<Object?> get left => _left.future;
}

/// What the Mac's shell shows: the sidebar's selection and each column's
/// pages.
///
/// A notifier and not a bloc, because `AppNavigator`'s helpers and the launch
/// replay need an answer in the same call, with no context to find one by.
/// Everything it decides, it decides while its shell is mounted and in front
/// ([isInFront]); otherwise [place] leaves the page to the root navigator.
class ShellController extends ChangeNotifier {
  /// [root] is the root browser, which the content area shows while no
  /// section is selected. [places] is replaced by a test alone.
  ShellController({
    required Widget root,
    @visibleForTesting Map<Enum, PlaceRule> places = shellPlaces,
  }) : _root = root,
       _places = places,
       _content = [ColumnEntry(root)];

  final Widget _root;
  final Map<Enum, PlaceRule> _places;
  List<ColumnEntry> _content;
  final Map<RouteAware, _Heard> _listeners = {};
  Object? _shell;
  ModalRoute<dynamic>? _home;
  int _revision = 0;

  /// The selected sidebar row; null is Root, the phone's "at home".
  NavDestination? get section => _content.first.destination;

  /// The pages of [column], bottom first; the list column holds none until a
  /// rule seats a page there.
  List<ColumnEntry> stackOf(ShellColumn column) => switch (column) {
    ShellColumn.list => const [],
    ShellColumn.detail => List.unmodifiable(_content),
  };

  /// What the navigation history records beneath the root's routes. Empty at
  /// Root, which is where a launch with nothing to restore lands; a null is a
  /// page that cannot be rebuilt, where recording stops.
  List<NavDestination?> get path => section == null
      ? const []
      : [for (final entry in _content) entry.destination];

  /// Moves on every pick, one that changes nothing included: the launch replay
  /// reads it to tell that the user chose a place while it was reading, and
  /// Root, where every launch starts, is a choice too.
  int get revision => _revision;

  /// Whether the shell is the page the user is on: mounted, with no page,
  /// sheet, dialog or menu over it.
  bool get isInFront => _home?.isCurrent ?? false;

  /// Whether the home route has something of its own to close before anything
  /// in a column is left — an open drawer.
  bool get hasLocalHistory => _home?.willHandlePopInternally ?? false;

  /// Whether a shell is mounted.
  bool get isAttached => _home != null;

  /// Whether [route] is the one the shell is mounted in.
  bool isHome(Route<dynamic> route) => identical(route, _home);

  /// [shell], the mounted widget's own state, is in [home] now.
  void attach(Object shell, ModalRoute<dynamic> home) {
    _shell = shell;
    _home = home;
  }

  /// [shell] is gone; until the next [attach] nothing is placed.
  ///
  /// By the mount and not by its route: a shell remounted in the same route
  /// attaches before the old one is disposed, and must keep what it has.
  void detach(Object shell) {
    if (!identical(shell, _shell)) return;
    _shell = null;
    _home = null;
    // Its pages go with it, and one may let go only after another controller
    // has taken this one's place.
    _listeners.clear();
  }

  /// Tells [page], seated in [seat], what the route observer tells a page on
  /// a route: `didPush` at once, `didPushNext` when it is covered,
  /// `didPopNext` when it is shown again, `didPop` when its entry leaves the
  /// column. One built while it is covered hears only the way back, as on the
  /// phone, and reads [PageSeat.isShown] until then.
  void listen(RouteAware page, ColumnSeat seat) {
    if (identical(_listeners[page]?.seat.entry, seat.entry)) return;
    // Gone already: a page may be built once more after its `didPop`, and
    // asks again then.
    if (!stackOf(seat.column).contains(seat.entry)) return;
    _listeners[page] = _Heard(seat);
    page.didPush();
  }

  /// Tells [page] nothing more, in a delivery under way included.
  void unlisten(RouteAware page) => _listeners.remove(page);

  /// Tells each page that listens that it was covered or uncovered since it
  /// was last told, by [PageSeat.isShown] alone. Asked for by the shell, when
  /// a page route comes or goes over it.
  void tellShown() {
    for (final MapEntry(key: page, value: heard)
        in _listeners.entries.toList()) {
      if (!identical(_listeners[page], heard)) continue;
      final covered = !heard.seat.isShown;
      if (covered == heard.covered) continue;
      heard.covered = covered;
      covered ? page.didPushNext() : page.didPopNext();
    }
  }

  void _tellGone(ColumnEntry entry) {
    for (final MapEntry(key: page, value: heard)
        in _listeners.entries.toList()) {
      if (!identical(heard.seat.entry, entry)) continue;
      if (!identical(_listeners[page], heard)) continue;
      _listeners.remove(page);
      page.didPop();
    }
  }

  /// Seats [page], stamped [to] or named by [kind], or answers null: push it
  /// on the root.
  ///
  /// Null while anything is over the shell (D4 of `docs/macos-seam.md`), or a
  /// page asked for from a dialog or a full-window page would open behind it.
  /// The future completes with null when the page is replaced.
  Future<T?>? place<T>(
    BuildContext? from,
    Widget page,
    NavDestination? to,
    UnstampedPage? kind,
  ) {
    final rule = _places[to?.kind ?? kind];
    if (rule == null || !isInFront) return null;
    final column = from == null ? null : ShellSeat.of(from)?.seat.column;
    switch (rule(column)) {
      case PagePlace.section:
        // A section is found again by its destination: in the sidebar, and at
        // the next launch.
        if (to == null) return null;
        _revision++;
        if (to == section) return Future<T?>.value();
        final entry = ColumnEntry(page, destination: to);
        _show(entry);
        return entry.left.then((result) => result as T?);
      // No column draws these three yet, and over the window a page still
      // works.
      case PagePlace.root ||
          PagePlace.sectionList ||
          PagePlace.detail ||
          PagePlace.deeper:
        return null;
    }
  }

  /// Selects Root. Not a [place]: the root browser has no destination, since
  /// the phone never pushes it.
  void showRoot() {
    _revision++;
    if (section != null) _show(ColumnEntry(_root));
  }

  /// Goes back one page in [column] and answers whether it did.
  ///
  /// Never from a section's only page: another row leaves that one, not a way
  /// back. No rule seats a second page above it yet, so nothing is left here.
  Future<bool> leaveTop(ShellColumn column, [Object? result]) async => false;

  void _show(ColumnEntry entry) {
    final gone = _content;
    _content = [entry];
    // Before the listeners: they take the pages down, and one hears that it
    // goes while it is still mounted.
    gone.reversed.forEach(_tellGone);
    notifyListeners();
    for (final left in gone.reversed) {
      left._left.complete();
    }
  }
}

/// What one page that listens was last told.
class _Heard {
  _Heard(this.seat) : covered = !seat.isShown;

  final ColumnSeat seat;
  bool covered;
}

/// The seat of [entry], a page in [column] of the Mac's shell.
class ColumnSeat implements PageSeat {
  const ColumnSeat(this._controller, this.column, this.entry);

  final ShellController _controller;
  final ShellColumn column;
  final ColumnEntry entry;

  /// The columns hold the selected section's pages alone, so the top of one
  /// is what is selected; whether a page is over them is the home route's to
  /// answer.
  @override
  bool get isShown {
    final home = _controller._home;
    return home != null &&
        identical(_controller.stackOf(column).lastOrNull, entry) &&
        RouteSeat(home).isShown;
  }

  @override
  bool get isFrontmost => isShown && _controller.isInFront;

  /// A section's only page is not left this way ([ShellController.leaveTop]).
  @override
  void leave([Object? result]) =>
      unawaited(_controller.leaveTop(column, result));
}

/// Marks its subtree as the page in [seat], which is how a context tells it
/// from a page on a route of its own.
class ShellSeat extends StatelessWidget {
  const ShellSeat({super.key, required this.seat, required this.child});

  final ColumnSeat seat;
  final Widget child;

  /// The seat [context] is in, itself included, or null outside the columns.
  ///
  /// Walked for and not inherited: it is asked on a tap, and a dependency
  /// would rebuild the asking page for an answer that never changes.
  static ({ColumnSeat seat, Element element})? of(BuildContext context) {
    ({ColumnSeat seat, Element element})? found;
    bool visit(Element element) {
      if (element.widget case ShellSeat(:final seat)) {
        found = (seat: seat, element: element);
      }
      return found == null;
    }

    if (visit(context as Element)) context.visitAncestorElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) => child;
}
