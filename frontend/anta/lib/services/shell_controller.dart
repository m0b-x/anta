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

  /// What [PageSeat.guard] registered, oldest first. Keyed by an identity of
  /// their own: two tear-offs may compare equal, and one leaving must not take
  /// the other's out.
  final Map<Object, _Guard> _guards = {};
}

typedef _Guard = ({ValueGetter<bool> isClean, LeaveAsk ask});

/// A change to the columns that disposes pages and may have to wait for their
/// guards. It ends in one of the two calls.
class _Move {
  _Move(
    this.reason, {
    required this.going,
    required this.carryOut,
    required this.drop,
    this.isPick = true,
    this.back,
  });

  final LeaveReason reason;

  /// The pages it disposes, bottom first, read anew each time: the columns may
  /// change while it waits. Null once it has nothing left to do.
  final ValueGetter<List<ColumnEntry>?> going;
  final VoidCallback carryOut;
  final VoidCallback drop;

  /// Whether the user asked for it, and not the page that leaves: one that
  /// had to wait is then dropped when the shell is no longer in front.
  bool isPick;

  /// The page a way back takes, and what its callers are told; null for a
  /// pick of a section.
  final ({ColumnEntry page, Future<bool> left})? back;

  bool hasWaited = false;
}

/// One guard being asked. Settled by its answer, or before that by the guard
/// taken back, which has nothing left to keep.
class _Question {
  _Question(this.page, this.guard, this.ask);

  /// Names the question to whatever its ask calls, across the ask's awaits.
  static const Object zoneKey = #antaShellQuestion;

  final ColumnEntry page;

  /// Its key among the page's guards.
  final Object guard;
  final LeaveAsk ask;

  final Completer<bool> _answer = Completer<bool>();

  Future<bool> get answer => _answer.future;

  void settle(bool mayGo) {
    if (!_answer.isCompleted) _answer.complete(mayGo);
  }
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

  /// Whether a page route covers the pages, as the shell was told of it.
  /// Not [PageSeat.isShown], which also knows of a page over a sheet.
  bool _covered = false;

  /// What happens once the guards have let the pages go: the newest target
  /// asked for while one is [_asked].
  _Move? _pending;

  /// The one guard being asked, null while none is.
  _Question? _asked;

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

  /// Moves on every pick, one that changes nothing or that a guard refuses
  /// included: the launch replay reads it to tell that the user chose a place
  /// while it was reading, and Root, where every launch starts, is a choice
  /// too.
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
    // Pages that were over it before it could hear of them. In the same route
    // it goes on hearing.
    if (!identical(home, _home)) _covered = !RouteSeat(home).isShown;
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
    _covered = false;
    _endRound();
  }

  @override
  void dispose() {
    _endRound();
    super.dispose();
  }

  /// Gives up what is pending and the question it waits for: an answer that
  /// comes later touches nothing, and the next move does not wait for it.
  void _endRound() {
    _asked = null;
    _dropPending();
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
    _listeners[page] = _Heard(seat, covered: _isCovered(seat));
    page.didPush();
  }

  /// Tells [page] nothing more, in a delivery under way included.
  void unlisten(RouteAware page) => _listeners.remove(page);

  /// A page route was pushed on the home itself, the one push a page on the
  /// phone hears of; the pages shown are told `didPushNext`.
  void homeCovered() {
    _covered = true;
    _tellShown();
  }

  /// A page route was popped to the home; the pages shown again are told
  /// `didPopNext`. That includes one that heard of no cover, the page having
  /// been pushed from a sheet that went first: so it is on the phone.
  void homeShownAgain() {
    _covered = false;
    for (final heard in _listeners.values) {
      heard.covered = true;
    }
    _tellShown();
  }

  /// Ends a cover that no page over the home explains any more, asked for by
  /// the route observer after every change. A page removed and not popped is
  /// one the home hears nothing of, and its pages would stay covered.
  void endStaleCover() {
    final home = _home;
    if (!_covered || home == null || !RouteSeat(home).isShown) return;
    _covered = false;
    _tellShown();
  }

  /// By what the pages are told and not by [PageSeat.isShown]: a page pushed
  /// from a sheet hides them, and tells them nothing.
  bool _isCovered(ColumnSeat seat) => _covered || !_isTop(seat);

  /// Tells each page that listens that it was covered or uncovered since it
  /// was last told; with nothing changed, it says nothing.
  void _tellShown() {
    for (final MapEntry(key: page, value: heard)
        in _listeners.entries.toList()) {
      if (!identical(_listeners[page], heard)) continue;
      final covered = _isCovered(heard.seat);
      if (covered == heard.covered) continue;
      heard.covered = covered;
      _tell(covered ? page.didPushNext : page.didPopNext);
    }
  }

  /// One page's failure is reported and costs neither the others their call
  /// nor the shell its change, as with a [ChangeNotifier]'s listeners.
  void _tell(VoidCallback told) {
    try {
      told();
    } catch (e, st) {
      _report(
        e,
        st,
        'while telling a page that it was covered, shown again or left',
      );
    }
  }

  void _report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'anta shell',
          context: ErrorDescription(doing),
        ),
      );

  void _tellGone(ColumnEntry entry) {
    for (final MapEntry(key: page, value: heard)
        in _listeners.entries.toList()) {
      if (!identical(heard.seat.entry, entry)) continue;
      if (!identical(_listeners[page], heard)) continue;
      _listeners.remove(page);
      _tell(page.didPop);
    }
  }

  /// Seats [page], stamped [to] or named by [kind], or answers null: push it
  /// on the root.
  ///
  /// Null while anything is over the shell (D4 of `docs/macos-seam.md`), or a
  /// page asked for from a dialog or a full-window page would open behind it.
  /// The future completes with null when the page is replaced, and when it is
  /// never shown: a guard kept what is there ([PageSeat.guard]), or while it
  /// was asked a newer pick overtook this one or something was opened over
  /// the shell.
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
        if (to == section) {
          _dropPending();
          return Future<T?>.value();
        }
        final entry = ColumnEntry(page, destination: to);
        _select(entry);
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
    if (section == null) {
      _dropPending();
    } else {
      _select(ColumnEntry(_root));
    }
  }

  /// Goes back one page in [column], handing [result] to whoever opened it,
  /// and answers whether it did.
  ///
  /// Never from a section's only page: another row leaves that one, not a way
  /// back. No rule seats a second page above it yet.
  ///
  /// The page may stay for the reasons a page is not [place]d, and it is
  /// asked once: a second way back from the same page joins the first, with
  /// the first's result, and both are told whether it went.
  Future<bool> leaveTop(ShellColumn column, [Object? result]) {
    final pages = stackOf(column);
    if (pages.length < 2) return Future<bool>.value(false);
    return _goBack(column, pages.last, result);
  }

  /// [leaveTop] for the page in [seat]: nothing unless it is the top one, so
  /// that a page which leaves after an await does not take its successor
  /// away.
  Future<bool> leaveSeat(ColumnSeat seat, [Object? result]) =>
      _isTop(seat) ? leaveTop(seat.column, result) : Future<bool>.value(false);

  /// [leaveSeat] by the page itself, which leaves whatever is over the window.
  void _leave(ColumnSeat seat, Object? result) {
    if (!_isTop(seat) || stackOf(seat.column).length < 2) return;
    unawaited(_goBack(seat.column, seat.entry, result, isPick: false));
  }

  bool _isTop(ColumnSeat seat) =>
      identical(stackOf(seat.column).lastOrNull, seat.entry);

  Future<bool> _goBack(
    ShellColumn column,
    ColumnEntry top,
    Object? result, {
    bool isPick = true,
  }) {
    // Its ask would wait for the move, and the move for its ask.
    if (_asked case final asked?
        when identical(asked.page, top) &&
            identical(Zone.current[_Question.zoneKey], asked)) {
      assert(false, "a page's ask answers, and does not leave by itself");
      return Future<bool>.value(false);
    }
    if (_pending case _Move(:final back?) && final waiting
        when identical(back.page, top)) {
      waiting.isPick = waiting.isPick && isPick;
      return back.left;
    }
    final left = Completer<bool>();
    _move(
      _Move(
        LeaveReason.back,
        going: () => identical(stackOf(column).lastOrNull, top) ? [top] : null,
        carryOut: () {
          _uncover(top, result);
          left.complete(true);
        },
        drop: () => left.complete(false),
        isPick: isPick,
        back: (page: top, left: left.future),
      ),
    );
    return left.future;
  }

  /// Seats [entry] above what the detail column shows, as no rule does yet.
  @visibleForTesting
  void debugCover(ColumnEntry entry) {
    _content = [..._content, entry];
    _tellShown();
    notifyListeners();
  }

  /// Has [guard] stand for [entry]; returns its unregister. One taken back
  /// while it is asked counts as a yes: its page is gone, or has nothing left
  /// to keep, and its answer may never come.
  VoidCallback _register(ColumnEntry entry, _Guard guard) {
    final key = Object();
    entry._guards[key] = guard;
    return () {
      entry._guards.remove(key);
      if (_asked case final asked? when identical(asked.guard, key)) {
        asked.settle(true);
      }
    };
  }

  void _select(ColumnEntry entry) => _move(
    _Move(
      LeaveReason.section,
      going: () => _content,
      carryOut: () => _show(entry),
      drop: () => entry._left.complete(),
    ),
  );

  /// Carries [move] out in this call when every page it disposes is clean,
  /// else once the guards have let go. One that arrives while one is asked
  /// takes the place of the one waiting.
  void _move(_Move move) {
    _dropPending();
    _pending = move;
    _advance();
  }

  void _dropPending() {
    final dropped = _pending;
    _pending = null;
    dropped?.drop();
  }

  /// Carries out what is pending, or asks the next guard it has to wait for.
  ///
  /// Every page is read again each time, those that said yes included:
  /// something may have been typed into one while another was asked. The move
  /// follows in the same turn as the check, so nothing can be typed between
  /// the two.
  void _advance() {
    final move = _pending;
    if (move == null) return;
    final going = move.going();
    // A form opened over the page while it was asked would hand its result to
    // a page that is gone.
    if (going == null || (move.hasWaited && move.isPick && !isInFront)) {
      _dropPending();
      return;
    }
    final dirty = _firstDirty(going);
    if (dirty == null) {
      // Before the move: its listeners may ask for another.
      _pending = null;
      move.carryOut();
      return;
    }
    move.hasWaited = true;
    if (_asked == null) unawaited(_ask(dirty, move.reason));
  }

  /// The guard to ask next, the top page's newest first, or null when all of
  /// [going] are clean.
  _Question? _firstDirty(List<ColumnEntry> going) {
    for (final page in going.reversed) {
      for (final MapEntry(:key, value: guard)
          in page._guards.entries.toList().reversed) {
        if (!_isClean(guard)) return _Question(page, key, guard.ask);
      }
    }
    return null;
  }

  bool _isClean(_Guard guard) {
    try {
      return guard.isClean();
    } catch (e, st) {
      _report(e, st, 'while asking a page whether it is clean');
      return false;
    }
  }

  Future<void> _ask(_Question question, LeaveReason reason) async {
    _asked = question;
    unawaited(_answerOf(question, reason).then(question.settle));
    final mayGo = await question.answer;
    // The shell went, or the page did.
    if (!identical(_asked, question)) return;
    _asked = null;
    if (!mayGo || !_keptItsWord(question)) _refuse(question.page);
    _advance();
  }

  Future<bool> _answerOf(_Question question, LeaveReason reason) async {
    try {
      return await runZoned(
        () => question.ask(reason),
        zoneValues: {_Question.zoneKey: question},
      );
    } catch (e, st) {
      _report(e, st, 'while asking a page whether it may go');
      return false;
    }
  }

  /// Whether the page that said yes is clean now. One that is not would be
  /// asked again for ever, or lose what it still holds.
  bool _keptItsWord(_Question question) {
    final guard = question.page._guards[question.guard];
    if (guard == null || _isClean(guard)) return true;
    _report(
      StateError('A page said it may go, and is not clean.'),
      StackTrace.current,
      'while asking a page whether it may go',
    );
    return false;
  }

  /// [page] stays, and what is pending with it, unless that is a newer move
  /// which leaves [page] where it is.
  void _refuse(ColumnEntry page) {
    if (_pending?.going()?.contains(page) ?? false) _dropPending();
  }

  /// Ends a question put to one of [gone]: nothing waits for its answer.
  /// Before any page is told that it goes, for one may pick a place then.
  void _endQuestionOf(List<ColumnEntry> gone) {
    if (gone.contains(_asked?.page)) _asked = null;
  }

  void _uncover(ColumnEntry top, Object? result) {
    _content = _content.sublist(0, _content.length - 1);
    _endQuestionOf([top]);
    _tellGone(top);
    _tellShown();
    notifyListeners();
    top._left.complete(result);
  }

  void _show(ColumnEntry entry) {
    final gone = _content;
    _content = [entry];
    _endQuestionOf(gone);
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
  _Heard(this.seat, {required this.covered});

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
    return home != null && _controller._isTop(this) && RouteSeat(home).isShown;
  }

  @override
  bool get isFrontmost => isShown && _controller.isInFront;

  /// Whatever is over the window stays, a page, a sheet or a dialog, and does
  /// not keep this page. Not from under another page of its column, and not
  /// a section's only page ([ShellController.leaveTop]).
  @override
  void leave([Object? result]) => _controller._leave(this, result);

  @override
  VoidCallback guard({
    required ValueGetter<bool> isClean,
    required LeaveAsk ask,
  }) => _controller._register(entry, (isClean: isClean, ask: ask));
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
