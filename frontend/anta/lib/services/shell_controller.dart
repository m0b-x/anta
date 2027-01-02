import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:flutter/widgets.dart';

import '../models/nav_destination.dart';
import 'app_navigator.dart';
import 'page_seat.dart';

/// Where a page opened on the Mac lands.
///
/// [section] selects a sidebar row and gives its page the whole content area;
/// [sectionList] selects it and seats its page in the list column, the detail
/// beside it empty; [detail] replaces what the detail column shows, and in a
/// section without a list what lies over its page; [deeper] goes one level
/// down in the asking column; [covering] does in the detail and takes the
/// whole content area, the list with it. [root] pushes a route over the whole
/// window, as on the phone.
enum PagePlace { root, section, sectionList, detail, deeper, covering }

/// The columns beside the sidebar. A page that has the content area to itself
/// sits in [detail], the column that is always there; [list] is drawn only
/// for a section that has one.
enum ShellColumn { list, detail }

/// The pages opened without a `NavDestination` — launch restore cannot
/// rebuild them — which a [PlaceRule] still has to be able to name.
enum UnstampedPage {
  newNote,
  search,
  reportDetail,
  check,

  /// The Calendar on the day of an event that was clicked in another section,
  /// over the page it was clicked in (V1 of `docs/macos-overview.md`).
  occurrence,
  guideTopic,
  shortcutEditor,
  vocabularyEditor,
}

/// Places one kind of page by the column that asked for it, null when none
/// did: a sidebar row, the launch replay, a platform's tap.
typedef PlaceRule = PagePlace Function(ShellColumn? from);

PagePlace _section(ShellColumn? from) => PagePlace.section;
PagePlace _sectionList(ShellColumn? from) => PagePlace.sectionList;
PagePlace _detail(ShellColumn? from) => PagePlace.detail;
PagePlace _deeper(ShellColumn? from) => PagePlace.deeper;
PagePlace _covering(ShellColumn? from) => PagePlace.covering;

/// A folder of the sidebar's two levels is a section and one below them lies
/// over the list that opened it (N1 of `docs/macos-notes.md`). A rule sees no
/// folder, so whoever opens one says which it is by the column it asks from:
/// none for a section, the list for a deeper one (`AppNavigator.toFolder`).
/// With no list to lie over, the deeper one comes with its section instead
/// (N15, [ShellController.placeRoad]): a folder is never in the detail.
PagePlace _folder(ShellColumn? from) =>
    from == null ? PagePlace.sectionList : PagePlace.deeper;

/// A note takes the place of what the detail shows, and lies one level deeper
/// over the page of the detail that asked: another note, or a page that has no
/// list beside it (E1 of `docs/macos-editor.md`). By no column it is asked for
/// as by the list, so the launch replay finds it beside its list again.
PagePlace _note(ShellColumn? from) =>
    from == ShellColumn.detail ? PagePlace.deeper : PagePlace.detail;

/// A chart beside the Charts list, or beside the notes list one of whose rows
/// asked for it, takes the place of what the detail shows; one that a page of
/// the detail asks for, a note's chart, lies over that page (K8 and K22 of
/// `docs/macos-counters-charts.md`).
PagePlace _chart(ShellColumn? from) => _note(from);

/// Counters are a section, and lie over the note that asked for them, which
/// they then count in (K8 and K20 of `docs/macos-counters-charts.md`).
PagePlace _counters(ShellColumn? from) =>
    from == ShellColumn.detail ? PagePlace.deeper : PagePlace.section;

/// Which pages the shell seats, by `NavDestinationKind` or [UnstampedPage].
/// An absent one is a route over the window, as on the phone, so a surface
/// moves into the columns with one entry here and no change to its `toX`.
const Map<Enum, PlaceRule> shellPlaces = {
  NavDestinationKind.calendar: _section,
  NavDestinationKind.calendarOverview: _section,
  NavDestinationKind.calendarReport: _section,
  NavDestinationKind.calendarChecks: _sectionList,
  NavDestinationKind.calendarCategories: _section,
  NavDestinationKind.alerts: _section,
  NavDestinationKind.allNotes: _sectionList,
  NavDestinationKind.recentNotes: _sectionList,
  NavDestinationKind.folder: _folder,
  NavDestinationKind.note: _note,
  NavDestinationKind.counterManagement: _counters,
  NavDestinationKind.counterPerNote: _deeper,
  NavDestinationKind.charts: _sectionList,
  NavDestinationKind.chart: _chart,
  UnstampedPage.newNote: _note,
  UnstampedPage.reportDetail: _deeper,
  UnstampedPage.check: _detail,
  UnstampedPage.occurrence: _covering,
};

/// The sections whose list column lists something else than notes, where the
/// window's search, which looks through notes, has no field and no list to put
/// what it finds over. The one place to say so
/// ([ShellController.listsNotes]).
const Set<NavDestinationKind> _listsWithoutNotes = {
  NavDestinationKind.charts,
  NavDestinationKind.calendarChecks,
};

/// The pages whose bar takes the whole of its line, so that the search field
/// is away while one is on top of the detail (K21 of
/// `docs/macos-counters-charts.md`).
const Set<NavDestinationKind> _wholeBars = {NavDestinationKind.chart};

/// One page in a column.
class ColumnEntry {
  ColumnEntry(
    this.page, {
    NavDestination? destination,
    this.kind,
    this.openedFrom,
    this.isSearch = false,
    this.coversList = false,
  }) : _destination = destination;

  final Widget page;

  /// Whether [page] is what the window's search found, over the list it began
  /// in: no place of its own, and gone with whatever is picked for the column
  /// ([ShellController.showFound]).
  final bool isSearch;

  /// Whether the page has the list's column too while it is in the detail, on
  /// top or under others ([ShellController.isListCovered]).
  final bool coversList;

  /// What [page] was asked for as where it has no [destination]; null for a
  /// page that has one.
  final UnstampedPage? kind;

  /// The column that asked for the page, null when none did: a page the list
  /// opened beside itself takes no keys, and one the detail opened does.
  final ShellColumn? openedFrom;

  /// What can rebuild [page] at the next launch; null for the root browser
  /// and for a page nothing can rebuild. A new note's page has one from its
  /// create on ([ColumnSeat.nowShows]).
  NavDestination? get destination => _destination;
  NavDestination? _destination;

  /// What the page's bar calls it, for the way back of a page over it. Null
  /// until the bar has said, and for a bar whose title is no text. Set after
  /// a frame, never in a build: another bar is listening.
  final ValueNotifier<String?> title = ValueNotifier<String?>(null);

  final Completer<Object?> _left = Completer<Object?>();

  /// Completes when the entry leaves its column, as a push completes when its
  /// route is popped: callers await one to refresh what they show.
  Future<Object?> get left => _left.future;

  /// Whether the section the page lay over took itself away: Root is under it
  /// in that one's stead, and not because the page was opened there.
  bool _hasLostSection = false;

  /// What [PageSeat.guard] registered, oldest first. Keyed by an identity of
  /// their own: two tear-offs may compare equal, and one leaving must not take
  /// the other's out.
  final Map<Object, _Guard> _guards = {};

  /// What [ColumnSeat.whenAskedAgain] was handed.
  ValueChanged<Widget>? _askedAgain;
}

typedef _Guard = ({ValueGetter<bool> isClean, LeaveAsk ask});

/// What the user asked for that disposes pages and may have to wait for their
/// guards. It ends in one of the two calls, or with the page of its [back].
class _Move {
  _Move(
    this.reason, {
    required this.going,
    required this.carryOut,
    required this.drop,
    this.back,
    this.askedOver,
  });

  final LeaveReason reason;

  /// The route it was asked from where that lies over the pages
  /// ([ShellController.leaveAll]); null for a move made in front of them.
  final Route<dynamic>? askedOver;

  /// The pages it disposes, bottom first, read anew each time: the columns may
  /// change while it waits. Null once it has nothing left to do.
  final ValueGetter<List<ColumnEntry>?> going;
  final VoidCallback carryOut;
  final VoidCallback drop;

  /// The page a way back takes, and what its callers are told; null for every
  /// other move.
  final ({ColumnEntry page, Completer<bool> left})? back;

  bool hasWaited = false;

  /// Whether the page it waited for took itself away from under a question its
  /// own ask had put up, with nothing else over the shell
  /// ([_Question.isAllOver]). That one holds the move back until it is closed;
  /// anything else there may be the user's form, and drops it.
  bool waitsForFront = false;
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

  /// The routes the ask itself has pushed: a push is heard of in the zone it
  /// was made in, and the user's tap on another page is in none of this
  /// question's. One the ask has pushed by somebody else, a bloc's listener,
  /// goes for the user's.
  final Set<Route<dynamic>> raised = {};

  /// Whether what lies over [home] is of the ask's own raising, all of it.
  /// [beneath] is what lies under it.
  bool isAllOver(
    Route<dynamic> home, {
    required Set<Route<dynamic>> beneath,
  }) {
    final over = AppNavigator.routeObserver.mountedRoutes.where(
      (route) =>
          route.isActive &&
          !identical(route, home) &&
          !beneath.contains(route) &&
          identical(route.navigator, home.navigator),
    );
    return over.isNotEmpty && over.every(raised.contains);
  }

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
  /// [root] is the root browser, which the list column shows while no section
  /// is selected. [isSidebarHidden] is the app's own, which outlives
  /// this; without one the choice lasts as long as the controller. [places] is
  /// replaced by a test alone.
  ShellController({
    required Widget root,
    ValueNotifier<bool>? isSidebarHidden,
    @visibleForTesting Map<Enum, PlaceRule> places = shellPlaces,
  }) : isSidebarHidden = isSidebarHidden ?? ValueNotifier<bool>(false),
       _ownsSidebarHidden = isSidebarHidden == null,
       _root = root,
       _places = places,
       _list = [ColumnEntry(root)];

  /// The pages of a panel over the window (`SplitPanelRoute`, G20 of
  /// `docs/macos-settings.md`): one column, the detail, and what stands for
  /// the sidebar's rows beside it. There is no Root to go back to, so a
  /// section is always selected, [road]'s first page to begin with, with the
  /// others over it.
  ShellController.panel({
    required List<({Widget page, NavDestination destination})> road,
    required Map<Enum, PlaceRule> places,
  }) : isSidebarHidden = ValueNotifier<bool>(false),
       _ownsSidebarHidden = true,
       _isPanel = true,
       _root = const SizedBox.shrink(),
       _places = places,
       _list = const [],
       _detail = _entriesOf(road, ShellColumn.detail);

  /// The system's alert sound, for a road that cannot go and has no question
  /// that says why (G34 of `docs/macos-settings.md`).
  static void soundRefusal() =>
      unawaited(SystemSound.play(SystemSoundType.alert));

  /// The pages of [road], each opened from [column] but for the first.
  static List<ColumnEntry> _entriesOf(
    List<({Widget page, NavDestination destination})> road,
    ShellColumn column,
  ) => [
    for (final (index, (:page, :destination)) in road.indexed)
      ColumnEntry(
        page,
        destination: destination,
        openedFrom: index == 0 ? null : column,
      ),
  ];

  final Widget _root;
  final Map<Enum, PlaceRule> _places;
  bool _isPanel = false;

  /// Never both empty: the section's page is at the bottom of [_list], or of
  /// [_detail] where there is no list.
  List<ColumnEntry> _list;
  List<ColumnEntry> _detail = const [];
  final Map<RouteAware, _Heard> _listeners = {};
  Object? _shell;
  ModalRoute<dynamic>? _home;

  /// What lay under a panel's route when it came: it is over the shell, and
  /// only what is over the panel itself keeps its pages waiting.
  Set<Route<dynamic>> _beneath = const {};

  /// Whether the pages have gone with their panel ([end]).
  bool _hasEnded = false;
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
  NavDestination? get section => _sectionPage.destination;

  ColumnEntry get _sectionPage => _pages.first;

  /// Every page, the list column's before the detail's, bottom first.
  List<ColumnEntry> get _pages => [..._list, ..._detail];

  List<ColumnEntry> _stack(ShellColumn column) => switch (column) {
    ShellColumn.list => _list,
    ShellColumn.detail => _detail,
  };

  /// The pages of [column], bottom first. The list column holds none in a
  /// section without a list, and the detail none beside a list from which
  /// nothing is opened.
  List<ColumnEntry> stackOf(ShellColumn column) =>
      List.unmodifiable(_stack(column));

  /// Whether the list column shows notes: Root's browser, All notes, Recent, a
  /// folder, and what a search found over one of them. False in a section
  /// without a list, and in one that lists something else.
  bool get listsNotes =>
      _list.isNotEmpty && !_listsWithoutNotes.contains(section?.kind);

  /// The page that has the whole content area over the list and what was open
  /// beside it; null while none does ([PagePlace.covering]).
  ColumnEntry? get covering =>
      _detail.where((page) => page.coversList).firstOrNull;

  /// Whether the list column is away under [covering] and what lies over that.
  /// Its pages are kept as they are, as any covered page is, and are told that
  /// they are covered. False in a section without a list.
  bool get isListCovered => _list.isNotEmpty && covering != null;

  /// Whether [covering] is the page that is seen, with nothing over it in its
  /// column.
  bool get isCoveringShown =>
      _detail.isNotEmpty && identical(_detail.last, covering);

  /// The detail's pages from [covering] on, which go for the list to be seen.
  Iterable<ColumnEntry> get _overList =>
      _detail.skipWhile((page) => !page.coversList);

  /// The detail's pages beneath those.
  List<ColumnEntry> get _underCover =>
      _detail.takeWhile((page) => !page.coversList).toList();

  /// Whether the section's own page is its column's top one, with nothing over
  /// the list where it is there.
  bool get isSectionShown =>
      !isListCovered && (_list.isEmpty ? _detail : _list).length == 1;

  /// Whether the window's search has its field, over the end of the detail's
  /// line: where the list [listsNotes] and is there, and the detail's top page
  /// leaves room for it.
  bool get hasSearchField => listsNotes && !isListCovered && !_isBarWhole;

  bool get _isBarWhole =>
      _wholeBars.contains(_detail.lastOrNull?.destination?.kind);

  /// Takes away what the search field has no room over, for the person asked
  /// for that field: the page that covers the list, with what lies over it, and
  /// then the pages on top of the detail, so that the note under a chart is
  /// there again. Nothing in a section that has no such field.
  ///
  /// The first go as by a way back, and are asked; one that stays keeps the
  /// list covered, and the field away. The others hold nothing that a guard
  /// would keep, so nobody is asked ([ColumnSeat.leave]). [onRoom] is called
  /// once there is room: in this call, or with the answer of one that is asked.
  void makeRoomForSearch({VoidCallback? onRoom}) {
    void clearBar() {
      while (listsNotes && _isBarWhole) {
        ColumnSeat(this, ShellColumn.detail, _detail.last).leave();
      }
      onRoom?.call();
    }

    if (!listsNotes || !isListCovered) return clearBar();
    _revision++;
    _move(
      _Move(
        LeaveReason.back,
        going: () => isListCovered ? _overList.toList() : null,
        carryOut: () {
          _show(list: _list, detail: _underCover);
          clearBar();
        },
        drop: () {},
      ),
    );
  }

  /// What the navigation history records beneath the root's routes: the list
  /// column's pages, then the detail's. A null is a page that cannot be
  /// rebuilt, where recording stops. The root browser is left out, as the
  /// phone's home is: every launch starts there. So is a search, which the
  /// phone does not record either: a note opened from it is.
  List<NavDestination?> get path => [
    for (final entry in _pages.skip(section == null ? 1 : 0))
      if (!entry.isSearch) entry.destination,
  ];

  /// Moves on every pick, placement and way back, one that changes nothing or
  /// that a guard refuses included: the launch replay reads it to tell that
  /// the user went somewhere while it was reading, and Root, where every
  /// launch starts, is a choice too.
  int get revision => _revision;

  /// Whether the user hid the sidebar, never set for them by a window too
  /// narrow for one. In the app it is `SidebarHidden`, which the next launch
  /// finds again. Not part of what this notifies of, since no page moves by
  /// it.
  final ValueNotifier<bool> isSidebarHidden;
  final bool _ownsSidebarHidden;

  final ValueNotifier<double> _contentStart = ValueNotifier<double>(0);

  /// Where the pages start, from the window's leading edge: past the sidebar
  /// and its hairline while they stand beside each other, else zero. For what
  /// is drawn over the window and belongs to the pages, a message.
  ValueListenable<double> get contentStart => _contentStart;

  /// The shell's to call, after the frame that laid it out.
  void contentStartsAt(double start) => _contentStart.value = start;

  int _holds = 0;
  final ValueNotifier<bool> _isHeld = ValueNotifier<bool>(false);

  /// Whether a page is in the middle of a step that it has to see the end of,
  /// so that nothing closes the panel its pane is in (G24 of
  /// `docs/macos-settings.md`). Set by that page through [hold]; read by the
  /// panel, whose ✕ is off for as long. Never set in the shell's columns.
  ValueListenable<bool> get isHeld => _isHeld;

  /// Sets [isHeld] until the returned call, which counts once. Not in a build,
  /// where who reads it is already built.
  VoidCallback hold() {
    var isOver = _hasEnded;
    if (!isOver) _isHeld.value = ++_holds > 0;
    return () {
      if (isOver) return;
      isOver = true;
      _holds--;
      if (!_hasEnded) _isHeld.value = _holds > 0;
    };
  }

  final _Signal _listAskedAgain = _Signal();

  /// Tells that the list asked for the page the detail shows already. No page
  /// moves by it, so this notifier is silent, but the keys do: they go to the
  /// list as when its row opens another page (D40 of `docs/macos-seam.md`).
  Listenable get listAskedAgain => _listAskedAgain;

  final _Signal _listPicked = _Signal();

  /// Tells that a page is picked for the list column, before it is there and
  /// where it was there already, of which this notifier says nothing: a
  /// section, or a folder over the list. What a search has over the list goes
  /// with it, and what one is still to find is not wanted any more.
  Listenable get listPicked => _listPicked;

  /// Puts a query into the window's search field and answers it in full. The
  /// keys go to the field with `takesKeys`, and else stay where they are: in
  /// the note whose tag was tapped, which stays beside what is found. The
  /// shell's to set, which draws the field; null while none is mounted.
  void Function(String query, {required bool takesKeys})? onSearchAsked;

  ShellColumn? _landed;

  /// The column the last [place] seated its page in, or found it in already;
  /// null when it answered null, and while its page waits for a guard. The
  /// launch replay asks for each page from there.
  ///
  /// To be read in the same turn as the [place]: finding a section's page
  /// there already is the way back to it ([leaveToFirst]), and that writes
  /// here whoever asked for it, as Root does ([showRoot]).
  ShellColumn? get landed => _landed;

  /// Whether the shell is the page the user is on: mounted, with no page,
  /// sheet, dialog or menu over it.
  bool get isInFront => _home?.isCurrent ?? false;

  /// Whether a section can be picked: [isInFront], or with nothing over the
  /// shell but the question of a page that is to go. The pick then takes the
  /// place of the one that question was asked for, and has its answer.
  bool get takesSections {
    if (isInFront) return true;
    final (home, asked) = (_home, _asked);
    return home != null && asked != null && _isAllOver(asked, home);
  }

  bool _isAllOver(_Question asked, Route<dynamic> home) =>
      asked.isAllOver(home, beneath: _beneath);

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
    if (!identical(shell, _shell)) _dropFound();
    if (_isPanel && !identical(home, _home)) {
      _beneath = {
        for (final route in AppNavigator.routeObserver.mountedRoutes)
          if (!identical(route, home)) route,
      };
    }
    _shell = shell;
    _home = home;
  }

  /// Takes what a search found from over the list: it is of the shell before
  /// this one, which had the search. Nobody is told, for the one that attaches
  /// has yet to draw the columns.
  void _dropFound() {
    final found = _list.where((page) => page.isSearch).toList();
    if (found.isEmpty) return;
    _list = _list.where((page) => !page.isSearch).toList();
    for (final page in found) {
      _picked.remove(page);
      page._left.complete();
    }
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
    if (_ownsSidebarHidden) isSidebarHidden.dispose();
    _contentStart.dispose();
    _isHeld.dispose();
    _listAskedAgain.dispose();
    _listPicked.dispose();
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
    if (_hasEnded || !stackOf(seat.column).contains(seat.entry)) return;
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

  /// The route observer's to call after every change of the routes, a sheet's
  /// and a dialog's too: the home itself hears of neither, nor of a page
  /// removed and not popped. [pushed] is the route that came, null when one
  /// went; to be called in the pusher's own turn, for whose zone it reads.
  void routesChanged({Route<dynamic>? pushed}) {
    final asked = _asked;
    if (pushed != null &&
        asked != null &&
        identical(Zone.current[_Question.zoneKey], asked)) {
      asked.raised.add(pushed);
    }
    _endStaleCover();
    // Not in this call: the navigator is in the middle of its change, and a
    // guard may open its question.
    if (_pending?.waitsForFront ?? false) scheduleMicrotask(_goOnInFront);
  }

  void _goOnInFront() {
    final move = _pending;
    if (move == null || !move.waitsForFront || !_isClear(move)) return;
    move.waitsForFront = false;
    _advance();
  }

  /// Ends a cover that no page over the home explains any more: the pages
  /// under one that was removed would stay covered.
  void _endStaleCover() {
    final home = _home;
    if (!_covered || home == null || !RouteSeat(home).isShown) return;
    _covered = false;
    _tellShown();
  }

  /// By what the pages are told and not by [PageSeat.isShown]: a page pushed
  /// from a sheet hides them, and tells them nothing.
  bool _isCovered(ColumnSeat seat) => _covered || !_isSeen(seat);

  /// Whether the page in [seat] is what its column shows.
  bool _isSeen(ColumnSeat seat) =>
      _isTop(seat) &&
      switch (seat.column) {
        ShellColumn.list => !isListCovered,
        ShellColumn.detail => picked == null,
      };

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
        'while telling a page that it was covered, shown or asked for again, '
        'or left',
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
  /// page asked for from a dialog or a full-window page would open behind it;
  /// a section alone is seated from under a question too ([takesSections]).
  /// The future completes with null when the page is replaced, and when it is
  /// never shown: a guard kept what is there ([PageSeat.guard]), or while it
  /// was asked a newer pick overtook this one or something was opened over
  /// the shell. A second click on a row does not stack its page twice: where
  /// the page is on top already nothing changes, the selected section's own
  /// page is brought back ([showSection]), as is one that lies under others in
  /// the column, so that a note has one editor there and never two, and the
  /// future is completed. The page is known by [NavDestination.isSamePlaceAs].
  ///
  /// The column that asks is the one [from] is in, or [fromColumn] for a
  /// caller without a context.
  Future<T?>? place<T>(
    BuildContext? from,
    Widget page,
    NavDestination? to,
    UnstampedPage? kind, {
    ShellColumn? fromColumn,
  }) {
    _landed = null;
    final rule = _places[to?.kind ?? kind];
    if (rule == null) return null;
    final asking = from == null ? fromColumn : ShellSeat.of(from)?.seat.column;
    final place = rule(asking);
    final mayBeSeated = switch (place) {
      PagePlace.section || PagePlace.sectionList => takesSections,
      _ => isInFront,
    };
    if (!mayBeSeated) return null;
    final ShellColumn column;
    final NavDestination? there;
    switch (place) {
      case PagePlace.root:
        return null;
      case PagePlace.section || PagePlace.sectionList:
        // A section is found again by its destination: in the sidebar, and at
        // the next launch.
        if (to == null) return null;
        if (to.isSamePlaceAs(section)) {
          showSection();
          return Future<T?>.value();
        }
        column = place == PagePlace.section
            ? ShellColumn.detail
            : ShellColumn.list;
        there = null;
      case PagePlace.detail || PagePlace.covering:
        column = ShellColumn.detail;
        there = _detail.lastOrNull?.destination;
      case PagePlace.deeper:
        column = _columnBelow(asking);
        there = _stack(column).last.destination;
    }
    _revision++;
    if (to != null && to.isSamePlaceAs(there)) {
      _dropPending();
      _landed = column;
      if (place == PagePlace.detail && asking == ShellColumn.list) {
        _listAskedAgain.send();
      }
      if (column == ShellColumn.list) _listPicked.send();
      _tellAskedAgain(_stack(column).last, page, column);
      return Future<T?>.value();
    }
    if (to != null &&
        (place == PagePlace.detail || place == PagePlace.deeper)) {
      for (final covered in _stack(column)) {
        if (!to.isSamePlaceAs(covered.destination)) continue;
        _uncover(covered, column, asking, page);
        return Future<T?>.value();
      }
    }
    final entry = ColumnEntry(
      page,
      destination: to,
      kind: to == null ? kind : null,
      openedFrom: asking,
      coversList: place == PagePlace.covering,
    );
    switch (place) {
      case PagePlace.detail:
        _replaceDetail(entry);
      case PagePlace.deeper || PagePlace.covering:
        _cover(entry, column);
      case _:
        _select([entry], column);
    }
    return entry.left.then((result) => result as T?);
  }

  /// The column a page goes deeper in, one with a page to lie on: [asking],
  /// unless its page was gone when it asked. By none it is the one that is
  /// seen: not a list that is covered.
  ShellColumn _columnBelow(ShellColumn? asking) {
    if (asking != null && _stack(asking).isNotEmpty) return asking;
    return _list.isEmpty || isListCovered
        ? ShellColumn.detail
        : ShellColumn.list;
  }

  /// Selects Root, its browser in the list column like every notes list, or
  /// brings that back where Root is selected ([showSection]). Not a [place]:
  /// the root browser has no destination, since the phone never pushes it.
  void showRoot() {
    if (section == null) {
      showSection();
      return;
    }
    _revision++;
    _select([ColumnEntry(_root)], ShellColumn.list);
  }

  /// Selects the section of the list column that [road] starts with, the
  /// pages after it lying over its own, bottom first. For a page that has no
  /// place without the ones beneath it, asked for where they are not.
  ///
  /// One move, so that a guard is asked once and a no leaves none of them: a
  /// [place] each would seat the first, and drop the next while that waits.
  /// Null under the conditions [place] answers null, and the future is the
  /// top page's. In a panel the one [column] is the detail, and its road comes
  /// from under a question too, as a section does.
  Future<Object?>? placeRoad(
    List<({Widget page, NavDestination destination})> road, {
    ShellColumn column = ShellColumn.list,
  }) {
    _landed = null;
    if (!(_isPanel ? takesSections : isInFront)) return null;
    _revision++;
    final entries = _entriesOf(road, column);
    _select(entries, column);
    return entries.last.left;
  }

  /// Lays [page], what the window's search found, over the list that is shown,
  /// and answers its entry; null where no notes are listed. The list beneath is
  /// covered like one under a folder, and is as it was once the entry leaves.
  ///
  /// No pick, as [_leave] is none: it comes when the search has its answer,
  /// which may be under a dialog, and while a pick waits for a guard.
  ColumnEntry? showFound(Widget page) {
    if (!listsNotes) return null;
    final entry = ColumnEntry(
      page,
      openedFrom: ShellColumn.list,
      isSearch: true,
    );
    _showIn(ShellColumn.list, [..._list, entry]);
    return entry;
  }

  /// Brings the selected section's own page back from under what lies over it
  /// in its column, and from under what covers that ([covering]); the other
  /// column keeps what else it shows.
  void showSection() => _toFirst(
    _list.isEmpty ? ShellColumn.detail : ShellColumn.list,
    LeaveReason.section,
  );

  /// Goes back to the first page of [column] in one move, asked for as a pick
  /// is: a page that refuses keeps them all. With that page on top already it
  /// changes nothing, and calls off what is pending as any pick does.
  ///
  /// The first page is the one there when the guards have answered: should it
  /// take itself away meanwhile, the next one up is, and stays.
  void leaveToFirst(ShellColumn column) => _toFirst(column, LeaveReason.back);

  void _toFirst(ShellColumn column, LeaveReason reason) {
    _revision++;
    _move(
      _Move(
        reason,
        going: () => [
          ..._stack(column).skip(1),
          if (column == ShellColumn.list) ..._overList,
        ],
        carryOut: () {
          _landed = column;
          if (column == ShellColumn.list) _listPicked.send();
          final pages = _stack(column);
          if (column == ShellColumn.list && isListCovered) {
            _show(list: [pages.first], detail: _underCover);
            return;
          }
          if (pages.length < 2) return;
          _showIn(column, [pages.first]);
        },
        drop: () {},
      ),
    );
  }

  /// Brings [covering] back from under what lies over it, asked for as a pick
  /// is: what it is to show next is then asked of the one there, and no second
  /// is laid over it. Nothing where there is none.
  void showCovering() {
    final page = covering;
    if (page == null) return;
    _revision++;
    _uncover(page, ShellColumn.detail, null, page.page);
  }

  /// Has every page asked whether it may go, and calls [onLeft] in the turn
  /// the last of them may: a panel closes by it, and takes them all with it
  /// ([end]). A page that refuses keeps the panel, and every page in it.
  /// With [to] the panel stays and goes there, so the page of that place is
  /// not asked, nor one beneath it. Answers whether [onLeft] was called, in
  /// the end or at once.
  ///
  /// Nothing while something lies over the panel that is no question of a
  /// page's own, but for a road that starts there: that one names the route on
  /// top as [from], and is dropped like any other where something has come
  /// over that by the time of the answer.
  Future<bool> leaveAll(
    VoidCallback onLeft, {
    NavDestination? to,
    Route<dynamic>? from,
  }) {
    final askedOver = takesSections ? null : from;
    final isClear = askedOver == null
        ? takesSections
        : askedOver.isCurrent || isAskingOver(askedOver);
    if (_hasEnded || !isClear) return Future<bool>.value(false);
    _revision++;
    final left = Completer<bool>();
    _move(
      _Move(
        to == null ? LeaveReason.closed : LeaveReason.section,
        askedOver: askedOver,
        going: () {
          final pages = _pages;
          final stays = to == null
              ? -1
              : pages.lastIndexWhere(
                  (page) => to.isSamePlaceAs(page.destination),
                );
          return pages.sublist(stays + 1);
        },
        carryOut: () {
          left.complete(true);
          onLeft();
        },
        drop: () => left.complete(false),
      ),
    );
    return left.future;
  }

  /// [takesSections] for a road that starts on [route], which lies over the
  /// panel: whether nothing lies over that but the question of a page that one
  /// before it waits for ([leaveAll]).
  bool isAskingOver(Route<dynamic> route) {
    final asked = _asked;
    if (asked == null || !identical(_pending?.askedOver, route)) return false;
    return asked.isAllOver(
      route,
      beneath: AppNavigator.routeObserver.mountedRoutes
          .takeWhile((mounted) => !identical(mounted, route))
          .toSet(),
    );
  }

  /// The panel has left the window, whatever took it, and its pages with it:
  /// each is told that it goes, and whoever opened one hears that it went.
  /// They are drawn until the panel has faded, and nothing moves any more.
  void end() {
    if (_hasEnded) return;
    _hasEnded = true;
    _endRound();
    final gone = _pages.reversed.toList();
    gone.forEach(_tellGone);
    for (final entry in gone) {
      entry._left.complete();
    }
  }

  void _stamp(ColumnEntry page, NavDestination destination) {
    page._destination = destination;
    // No page moves, but the history records where this one can be found.
    if (_pages.contains(page)) notifyListeners();
  }

  /// Brings [page] back from under what lies over it in [column], as it was
  /// left, asked for as a pick is. The keys go as they would to a page opened
  /// in its place: to the list where that asked.
  void _uncover(
    ColumnEntry page,
    ShellColumn column,
    ShellColumn? asking,
    Widget askedFor,
  ) => _move(
    _Move(
      LeaveReason.back,
      going: () {
        final pages = _stack(column);
        final at = pages.indexOf(page);
        return at < 0 ? null : pages.sublist(at + 1);
      },
      carryOut: () {
        _landed = column;
        final pages = _stack(column);
        _showIn(column, pages.sublist(0, pages.indexOf(page) + 1));
        if (column == ShellColumn.detail && asking == ShellColumn.list) {
          _listAskedAgain.send();
        }
        _tellAskedAgain(page, askedFor, column);
      },
      drop: () {},
    ),
  );

  /// Hands [askedFor] to the live [page] that stands for it in [column]. Not
  /// where a page that was told of the move has moved on from it since.
  void _tellAskedAgain(ColumnEntry page, Widget askedFor, ShellColumn column) {
    if (!identical(_stack(column).lastOrNull, page)) return;
    if (page._askedAgain case final heard?) _tell(() => heard(askedFor));
  }

  /// Whether [backSeat] names a page.
  bool get canGoBack => backSeat != null;

  /// What the pages of the list column say is picked in them. One that is
  /// covered keeps its selection.
  final Map<ColumnEntry, ListSelection> _picked = {};

  /// How many rows are picked in the list that is shown, and how to let go of
  /// them, for the detail to say in place of what it holds; null while nothing
  /// is being picked. The detail's pages are covered by it and stay as they
  /// are: it is no page, and nobody has gone anywhere.
  ListSelection? get picked => _picked[_list.lastOrNull];

  void _showPicked(ColumnEntry entry, ListSelection? picked) {
    if (!_list.contains(entry)) return;
    if (picked != null) {
      _picked[entry] = picked;
    } else if (_picked.remove(entry) == null) {
      return;
    }
    _tellShown();
    notifyListeners();
  }

  /// The page a way back takes when no page asks for it, a menu's or the
  /// mouse's back button (`AppNavigator.goBack`): the detail column's top one
  /// while another lies beneath it, else the list's. Null while anything is
  /// over the shell, where the page to go back from is not one of these. While
  /// rows are [picked] it is their list's, whose selection a way back ends.
  ColumnSeat? get backSeat {
    if (!isInFront) return null;
    if (picked != null) return ColumnSeat(this, ShellColumn.list, _list.last);
    for (final column in [ShellColumn.detail, ShellColumn.list]) {
      if (_hasWayBack(column)) {
        return ColumnSeat(this, column, _stack(column).last);
      }
    }
    return null;
  }

  /// Whether the page in [seat] has another beneath it to go back to.
  bool hasPageBelow(ColumnSeat seat) {
    final at = _stack(seat.column).indexOf(seat.entry);
    return at > 0 || at == 0 && isListCovered && seat.entry.coversList;
  }

  /// Whether the top page of [column] lies on another: on one of its column,
  /// or, where it has covered the list and what was open beside that has gone
  /// since, on the list.
  bool _hasWayBack(ShellColumn column) => switch (_stack(column)) {
    [] => false,
    [..., final top] => hasPageBelow(ColumnSeat(this, column, top)),
  };

  /// Goes back one page in [column], handing [result] to whoever opened it,
  /// and answers whether it did.
  ///
  /// Never from a column's only page: another row leaves that one, not a way
  /// back. But from one that covers the list, which is there again.
  ///
  /// The page may stay for the reasons a page is not [place]d, and it is
  /// asked once: a second way back from the same page joins the first, with
  /// the first's result, and both are told whether it went. A page that takes
  /// itself away meanwhile has gone, and with its own result; one left alone
  /// in its column meanwhile stays.
  Future<bool> leaveTop(ShellColumn column, [Object? result]) {
    if (!_hasWayBack(column)) return Future<bool>.value(false);
    return _goBack(column, _stack(column).last, result);
  }

  /// [leaveTop] for the page in [seat]: nothing unless it is the top one, so
  /// that a page which leaves after an await does not take its successor
  /// away.
  Future<bool> leaveSeat(ColumnSeat seat, [Object? result]) =>
      _isTop(seat) ? leaveTop(seat.column, result) : Future<bool>.value(false);

  /// The page in [seat] takes itself away, whatever is over the window or
  /// over the page. Any but the section's own: the only page beside a list
  /// leaves the detail empty.
  ///
  /// Not a [_Move], which is what the user asked for: it asks no guard, the
  /// page's own included, and leaves a pick that waits waiting. The pick only
  /// loses a question this page was being asked, and goes on: at once, or,
  /// with what this page's ask had put up still open, once that is closed.
  /// Under anything else it is dropped, as under an answer ([_advance]).
  void _leave(ColumnSeat seat, Object? result) {
    final ColumnSeat(:column, :entry) = seat;
    final pages = _stack(column);
    if (_hasEnded) return;
    if (identical(entry, _sectionPage) || !pages.contains(entry)) return;
    _revision++;
    _takeAway(column, [
      for (final page in pages)
        if (!identical(page, entry)) page,
    ], result);
  }

  /// [_leave] for the section's own page in the list column: the root browser
  /// takes its place under what lies over it, the detail keeps what it shows,
  /// and Root is the section then. Nothing on any other page.
  ///
  /// Not [showRoot], which is a pick: it would call off the one that waits,
  /// and could be called off or refused itself.
  void _leaveSection(ColumnSeat seat) {
    if (section == null || !identical(seat.entry, _list.firstOrNull)) return;
    _revision++;
    final over = _list.skip(1).toList();
    for (final page in over) {
      page._hasLostSection = true;
    }
    _takeAway(ShellColumn.list, [ColumnEntry(_root), ...over], null);
  }

  /// Gives the list column the road to the folder in [seat], once that one or
  /// one above it was moved: [below] is what it lies on now, the section
  /// first, as [placeRoad] has it, or nothing where it is the section. The
  /// pages under it that are on the road stay as they are, one that is not
  /// goes, and one that is missing is put in between. What lies over it stays
  /// there, and the detail keeps what it shows.
  ///
  /// Nothing over All notes, Recent or Root, where a folder lies wherever it
  /// is, unless Root only stands in for the section it lay in, which was
  /// deleted; and nothing where a page of the road lies over it.
  ///
  /// No pick, as [_leave] is none, and nobody has gone anywhere by it:
  /// [revision] stays, so that a folder clicked before it goes on opening.
  void takeRoad(
    ColumnSeat seat,
    List<({Widget page, NavDestination destination})> below,
  ) {
    final ColumnSeat(:column, :entry) = seat;
    final at = _stack(column).indexOf(entry);
    if (column != ShellColumn.list || at < 0) return;
    if (section?.kind != NavDestinationKind.folder && !entry._hasLostSection) {
      return;
    }
    final road = [
      for (final (index, (:page, :destination)) in below.indexed)
        _list
                .where((entry) => destination.isSamePlaceAs(entry.destination))
                .firstOrNull ??
            ColumnEntry(
              page,
              destination: destination,
              openedFrom: index == 0 ? null : ShellColumn.list,
            ),
      ..._list.skip(at),
    ];
    if (road.toSet().length < road.length || listEquals(road, _list)) return;
    _takeAway(ShellColumn.list, road, null);
  }

  /// Leaves [pages] in [column]. One that goes by it was asked nothing: a way
  /// back from it is told that it went, and what waited for its answer goes
  /// on ([_leave]).
  void _takeAway(ShellColumn column, List<ColumnEntry> pages, Object? result) {
    bool goes(ColumnEntry page) =>
        !pages.contains(page) && _stack(column).contains(page);
    final asked = _asked;
    final isAskedGoing = asked != null && goes(asked.page);
    Completer<bool>? wayBack;
    if (_pending case _Move(:final back?) when goes(back.page)) {
      _pending = null;
      wayBack = back.left;
    }
    _showIn(column, pages, result: result);
    wayBack?.complete(true);
    if (!isAskedGoing) return;
    if (_home case final home? when _isAllOver(asked, home)) {
      _pending?.waitsForFront = true;
    } else {
      _advance();
    }
  }

  bool _isTop(ColumnSeat seat) =>
      identical(_stack(seat.column).lastOrNull, seat.entry);

  Future<bool> _goBack(ShellColumn column, ColumnEntry top, Object? result) {
    // Its ask would wait for the move, and the move for its ask.
    if (_asked case final asked?
        when identical(asked.page, top) &&
            identical(Zone.current[_Question.zoneKey], asked)) {
      assert(false, "a page's ask answers, and asks for no way back");
      return Future<bool>.value(false);
    }
    if (_pending case _Move(:final back?) when identical(back.page, top)) {
      return back.left.future;
    }
    _revision++;
    final left = Completer<bool>();
    _move(
      _Move(
        LeaveReason.back,
        going: () => switch (_stack(column)) {
          // The one beneath may have taken itself away meanwhile.
          [..., final last] when identical(last, top) && _hasWayBack(column) =>
            [top],
          _ => null,
        },
        carryOut: () {
          final pages = _stack(column);
          _showIn(column, pages.sublist(0, pages.length - 1), result: result);
          left.complete(true);
        },
        drop: () => left.complete(false),
        back: (page: top, left: left),
      ),
    );
    return left.future;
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

  /// Makes the first of [entries] the section's page, with the others over it
  /// in [column], and nothing beside them; every page goes.
  void _select(List<ColumnEntry> entries, ShellColumn column) => _move(
    _Move(
      LeaveReason.section,
      going: () => _pages,
      carryOut: () {
        _landed = column;
        final hasList = column == ShellColumn.list;
        _listPicked.send();
        _show(
          list: hasList ? entries : const [],
          detail: hasList ? const [] : entries,
        );
      },
      drop: () {
        for (final entry in entries) {
          entry._left.complete();
        }
      },
    ),
  );

  /// Seats [entry] in the detail column in place of all it holds, but for the
  /// section's own page, which it lies over.
  void _replaceDetail(ColumnEntry entry) {
    int kept() => _list.isEmpty ? 1 : 0;
    _move(
      _Move(
        LeaveReason.replaced,
        going: () => _detail.sublist(kept()),
        carryOut: () {
          _landed = ShellColumn.detail;
          _show(list: _list, detail: [..._detail.take(kept()), entry]);
        },
        drop: () => entry._left.complete(),
      ),
    );
  }

  /// Seats [entry] over the top page of [column]. Nothing goes but a search,
  /// which keeps nothing, so it waits for nobody, and only calls off what is
  /// pending.
  void _cover(ColumnEntry entry, ShellColumn column) => _move(
    _Move(
      LeaveReason.replaced,
      going: () => const [],
      carryOut: () {
        _landed = column;
        if (column == ShellColumn.list) _listPicked.send();
        _showIn(column, [
          for (final page in _stack(column))
            if (!page.isSearch) page,
          entry,
        ]);
      },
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

  /// Whether nothing has come over the place [move] was asked from.
  bool _isClear(_Move move) => move.askedOver?.isCurrent ?? isInFront;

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
    if (going == null || (move.hasWaited && !_isClear(move))) {
      _dropPending();
      return;
    }
    final dirty = _firstDirty(going);
    if (dirty == null) {
      // Picked from under a question ([takesSections]) whose page has saved
      // itself since, or stays where it is. The answer comes first: given
      // later, it would be about a page nobody sees any more.
      if (_asked != null && !_isClear(move)) {
        move.hasWaited = true;
        return;
      }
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

  /// [_show] with [pages] in [column] and the other as it is.
  void _showIn(ShellColumn column, List<ColumnEntry> pages, {Object? result}) =>
      switch (column) {
        ShellColumn.list => _show(list: pages, detail: _detail, result: result),
        ShellColumn.detail => _show(list: _list, detail: pages, result: result),
      };

  /// Puts [list] and [detail] in the columns. A page in neither is gone, and
  /// hands [result] to whoever opened it: a page that leaves by itself or by
  /// a way back goes alone, and every other change hands over null.
  void _show({
    required List<ColumnEntry> list,
    required List<ColumnEntry> detail,
    Object? result,
  }) {
    final gone = [
      for (final entry in _pages.reversed)
        if (!list.contains(entry) && !detail.contains(entry)) entry,
    ];
    final opened = detail.lastOrNull;
    final isOpened = opened != null && !_detail.contains(opened);
    _list = list;
    _detail = detail;
    gone.forEach(_picked.remove);
    // A page opened beside the list is to be seen: what is picked is let go.
    if (isOpened) _picked.remove(list.lastOrNull)?.onCancel();
    // Nothing waits for the answer of a page that is gone. Before any is told,
    // for one may pick a place then.
    if (gone.contains(_asked?.page)) _asked = null;
    // Before the listeners: they take the pages down, and one hears that it
    // goes while it is still mounted.
    gone.forEach(_tellGone);
    _tellShown();
    notifyListeners();
    for (final entry in gone) {
      entry._left.complete(result);
    }
  }
}

/// How many rows of a list are picked, and how to let go of them.
typedef ListSelection = ({int count, VoidCallback onCancel});

/// Something that happens and has no value.
class _Signal extends ChangeNotifier {
  void send() => notifyListeners();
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

  /// Whose column it is: the shell's, or that of a panel over the window.
  ShellController get controller => _controller;

  final ShellColumn column;
  final ColumnEntry entry;

  /// The columns hold the selected section's pages alone, so the top of each
  /// is shown, both at once, but for a list that is covered
  /// ([ShellController.isListCovered]); whether a page is over them is the home
  /// route's to answer.
  @override
  bool get isShown {
    final home = _controller._home;
    return home != null && _controller._isSeen(this) && RouteSeat(home).isShown;
  }

  @override
  bool get isFrontmost => isShown && _controller.isInFront;

  /// The page this one lies on in its column, which a way back shows again;
  /// null for the column's first page. For one that covers the list it is the
  /// list's page, which names the section it leads back to. Whatever is over
  /// the window has no say in it, unlike in `AppNavigator.canPop`, which a
  /// dialog turns to true.
  ColumnEntry? get below {
    final pages = _controller._stack(column);
    if (entry.coversList && pages.contains(entry)) {
      if (_controller._list.lastOrNull case final list?) return list;
    }
    final index = pages.indexOf(entry);
    return index > 0 ? pages[index - 1] : null;
  }

  /// Has the column beside this list say that [count] of its rows are picked,
  /// with [onCancel] as the way out of that; null once nothing is being
  /// picked. Said while this page is the one its column shows
  /// ([ShellController.picked]), and forgotten as it goes.
  void showPicked(int? count, {required VoidCallback onCancel}) =>
      _controller._showPicked(
        entry,
        count == null ? null : (count: count, onCancel: onCancel),
      );

  /// Tells of every move in the columns, after which [below] may be another
  /// page: one covered can take itself away.
  Listenable get moves => _controller;

  /// Whatever is over this page stays and does not keep it, in its column or
  /// over the window. Never the section's own page: another row leaves that
  /// one, or [leaveSection].
  @override
  void leave([Object? result]) => _controller._leave(this, result);

  /// [leave] for the section's own page of the list column, once what it
  /// shows is gone: Root takes its place, under whatever lies over it, and is
  /// the section then. Nothing on any other page.
  ///
  /// Apart from [leave], which a way back ends in: that must not reach Root.
  void leaveSection() => _controller._leaveSection(this);

  /// The page shows [destination] from now on: a new note that has been
  /// created, a text kept as another note. The row of that note then finds the
  /// page open instead of putting a second one in its place.
  void nowShows(NavDestination destination) =>
      _controller._stamp(entry, destination);

  /// Has [heard] called each time the page is asked for while it is in its
  /// column already ([ShellController.place]), with the widget that was asked
  /// for and never mounts: what that carries beyond its place, a heading to
  /// scroll to, is for the live page to take from it.
  ///
  /// Called once the page is on top, after its `didPopNext`; for an ask that
  /// was refused, dropped or lost with the page never, now or later. Nor for a
  /// section asked for again as one, which [ShellController.showSection] goes
  /// back to. One [heard] a page, which goes with it.
  void whenAskedAgain(ValueChanged<Widget> heard) => entry._askedAgain = heard;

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

  /// The element of the page in [seat], for a caller that has no context in
  /// it; null while it is not mounted.
  static Element? elementOf(ColumnSeat seat) {
    Element? found;
    void visit(Element element) {
      if (found != null) return;
      if (element.widget case ShellSeat(seat: final other)) {
        if (identical(other.entry, seat.entry)) found = element;
        return;
      }
      element.visitChildren(visit);
    }

    seat._controller._home?.subtreeContext?.visitChildElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) => child;
}
