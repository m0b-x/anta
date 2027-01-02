import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'dart:async';
import 'dart:collection';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../bloc/calendar_report/calendar_report_bloc.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../models/alert_payload.dart';
import '../models/calendar_guide_content.dart';
import '../models/counter.dart';
import '../models/custom_markdown_shortcut.dart';
import '../models/date_range.dart';
import '../models/dev_options.dart';
import '../models/folder.dart';
import '../models/guide_book.dart';
import '../models/guide_content.dart';
import '../models/nav_destination.dart';
import '../models/note_metadata.dart';
import '../models/overview_period.dart';
import '../models/report_detail.dart';
import '../models/report_look.dart';
import '../models/restore_location_mode.dart';
import '../models/saved_chart.dart';
import '../repositories/note_repository.dart';
import '../services/chart_service.dart';
import '../services/counter_service.dart';
import '../services/dev_options_service.dart';
import '../services/folder_storage_service.dart';
import '../services/navigation_history_service.dart';
import '../services/page_seat.dart';
import '../services/quick_alarm_request.dart';
import '../services/settings_service.dart';
import '../services/shell_controller.dart';
import '../services/unsaved_work_registry.dart';
import '../pages/settings_hub_page.dart';
import '../pages/settings_page.dart';
import '../pages/alert_settings_page.dart';
import '../pages/alerts_page.dart';
import '../pages/all_notes_page.dart';
import '../pages/autocomplete_settings_page.dart';
import '../pages/calendar_page.dart';
import '../pages/calendar_settings_page.dart';
import '../pages/chart_page.dart';
import '../pages/charts_page.dart';
import '../pages/calendar_categories_page.dart';
import '../pages/calendar_appearance_page.dart';
import '../pages/calendar_check_detail_page.dart';
import '../pages/calendar_checks_page.dart';
import '../pages/calendar_guide_page.dart';
import '../pages/calendar_guide_topic_page.dart';
import '../pages/calendar_linked_views_page.dart';
import '../pages/calendar_overview_page.dart';
import '../pages/calendar_report_detail_page.dart';
import '../pages/calendar_report_page.dart';
import '../pages/calendar_report_settings_page.dart';
import '../pages/event_templates_page.dart';
import '../pages/vocabularies_page.dart';
import '../pages/counter_management_page.dart';
import '../pages/counter_per_note_page.dart';
import '../pages/database_settings_page.dart';
import '../pages/developer_options_page.dart';
import '../pages/fasting_settings_page.dart';
import '../pages/guide_book_page.dart';
import '../pages/guide_hub_page.dart';
import '../pages/guide_topic_page.dart';
import '../pages/markdown_colors_page.dart';
import '../pages/markdown_settings_page.dart';
import '../pages/note_bar_assignment_page.dart';
import '../pages/note_money_currency_page.dart';
import '../pages/optimized_folder_content_page.dart';
import '../pages/optimized_note_editor_page.dart';
import '../pages/permissions_page.dart';
import '../pages/search_page.dart';
import '../pages/shortcut_editor_page.dart';
import '../pages/sync_settings_page.dart';
import '../widgets/form_sheet_presenter.dart';
import '../widgets/guide_panel.dart';
import '../widgets/settings_panel.dart';
import '../widgets/split_panel.dart';

/// What a digest's tap asks the overview to show: the list on [start]..[end]
/// (date-only UTC, inclusive) over the [categoryIds] allowlist — empty for
/// every category.
typedef OverviewLook = ({
  DateTime start,
  DateTime end,
  Set<String> categoryIds,
});

abstract final class AppNavigator {
  static final navigatorKey = GlobalKey<NavigatorState>();

  /// Observes route push/pop so pages can react to becoming visible again
  /// (e.g. the calendar reloads events after its settings page closes).
  /// Registered on the root `MaterialApp` alongside
  /// `NavigationHistoryObserver`, which is what tracks the restorable stack.
  ///
  /// It also keeps the live page-route stack, which is what lets
  /// [popToFolder] address a route several levels down.
  static final AppRouteObserver routeObserver = AppRouteObserver();

  static ShellController? _shell;

  /// The Mac's shell while it is mounted, and always null off [MacLayout]:
  /// the phone's every push and pop goes to the navigator alone.
  ///
  /// The five push helpers ask it first, and an answer of null means "push on
  /// the root". The gate is read here and not only by the shell that sets it,
  /// so one left set cannot reach a phone.
  static ShellController? get shell => MacLayout.active ? _shell : null;
  static set shell(ShellController? value) => _shell = value;

  /// The Mac's panels of pages that are open, bottom first. None on the phone,
  /// which pushes none.
  static Iterable<SplitPanelRoute> get _panels => routeObserver.pageRoutes
      .whereType<SplitPanelRoute>()
      .where((panel) => panel.isActive);

  /// Whose pages are asked where no context says which: those of the panel on
  /// top, and the shell's with none open. Null off the Mac's layout.
  static ShellController? get _front =>
      shell == null ? null : _panels.lastOrNull?.pages ?? shell;

  /// Whose pages are asked from [context]: its own seat's, or [_front]'s.
  static ShellController? _pagesAround(BuildContext context) => shell == null
      ? null
      : ShellSeat.of(context)?.seat.controller ?? _front;

  /// Whether a panel lies over `routes[index]`, which no road to a page
  /// beneath may take away unasked ([_throughPanels]).
  static bool _isPanelOver(List<Route<dynamic>> routes, int index) =>
      routes.skip(index + 1).any((route) => route is SplitPanelRoute);

  /// Whether a sheet or a dialog that was opened over such a panel lies there
  /// still, beneath the page on top. It belongs to a page of the panel, and is
  /// not to be left without it. Over a panel that is on top itself it is the
  /// question of a page, or what the road began on.
  static bool _isPopupOnPanel(List<Route<dynamic>> routes, int index) {
    final panels = routes.skip(index + 1).whereType<SplitPanelRoute>();
    return panels.isNotEmpty &&
        !identical(panels.first, routes.last) &&
        _mountedOver(panels.first)
            .takeWhile((route) => !identical(route, routes.last))
            .any((route) => route is! PageRoute);
  }

  /// What came over [route] and is there still, bottom first.
  static Iterable<Route<dynamic>> _mountedOver(Route<dynamic> route) =>
      routeObserver.mountedRoutes
          .skipWhile((mounted) => !identical(mounted, route))
          .skip(1)
          .where(
            (mounted) =>
                mounted.isActive &&
                identical(mounted.navigator, route.navigator),
          );

  /// Whether a page of the Mac's lies over the sheet on [route]. One that goes
  /// by itself is then removed from beneath it: to pop down to it would take
  /// that page, and a panel is popped by nobody ([SplitPanelRoute.didPop]).
  /// The phone pops such a page, as it always did.
  static bool isUnderPage(Route<dynamic> route) =>
      shell != null && _mountedOver(route).any((over) => over is PageRoute);

  /// Takes the panels over [target] away with everything over it, then goes on
  /// with [road], all in the turn in which their pages have said that they may
  /// go (G23 of `docs/macos-settings.md`): at once where none has anything to
  /// lose. One that refuses keeps the panel, its page and whatever the road
  /// began on, and the road is dropped; so it is where a form of a panel's page
  /// lies under the one on top ([_isPopupOnPanel]), which the alert sound says
  /// (G34).
  ///
  /// The sheets on top go with it, which are the road's own: a road that
  /// begins on none asks [_mayUncover] before. A guide holds nothing and is
  /// asked nothing ([_letGoOfGuides]), so the question of a page beneath it
  /// stays the one that a newer road takes the place of.
  ///
  /// Completes as [road] does, or once the road is dropped.
  static Future<void> _throughPanels(
    Route<dynamic> target,
    FutureOr<void> Function() road,
  ) {
    final navigator = target.navigator!;
    final routes = _livePageRoutes(navigator);
    final index = routes.indexOf(target);
    if (_isPopupOnPanel(routes, index)) {
      ShellController.soundRefusal();
      return Future<void>.value();
    }
    final from = _isAskingOver(routes.last)
        ? routes.last
        : routeObserver.mountedRoutes
              .where(
                (route) =>
                    route.isCurrent && identical(route.navigator, navigator),
              )
              .firstOrNull;
    final panels = routes
        .skip(index + 1)
        .whereType<SplitPanelRoute>()
        .toList()
        .reversed
        .toList();
    final done = Completer<void>();

    void go() {
      if (!target.isActive) {
        done.complete();
        return;
      }
      for (final panel in panels) {
        panel.letGo();
      }
      navigator.popUntil((route) => route is PageRoute);
      final live = _livePageRoutes(navigator);
      _collapseOnto(navigator, live, live.indexOf(target));
      done.complete(Future<void>.sync(road));
    }

    final asked = panels.where((panel) => panel is! GuidePanelRoute).toList();
    void ask(int at) {
      if (at == asked.length) return go();
      unawaited(
        asked[at].pages.leaveAll(() => ask(at + 1), from: from).then((left) {
          if (!left) done.complete();
        }),
      );
    }

    ask(0);
    return done.future;
  }

  /// [_throughPanels] for what comes from elsewhere, the platform's tap: [road]
  /// runs again once the way to `routes[index]` is free, or to the Mac's shell
  /// where [index] finds nothing. Null where no panel is in the way, and where
  /// something over one may not go ([_mayUncover]): the road goes on over that.
  static Future<void>? _fromElsewhere(
    List<Route<dynamic>> routes,
    int index,
    Future<void> Function() road,
  ) {
    final shell = AppNavigator.shell;
    if (shell == null) return null;
    final beneath = index < 0 ? routes.indexWhere(shell.isHome) : index;
    if (beneath < 0 ||
        !_isPanelOver(routes, beneath) ||
        !_mayUncover(routes, beneath)) {
      return null;
    }
    return _throughPanels(routes[beneath], road);
  }

  /// What [_onceClear] waits for over which home while something is asked, and
  /// the road that goes then.
  static ({Route<dynamic> home, Future<bool> isClear})? _clearing;
  static Future<void> Function()? _roadOnceClear;

  /// Runs [road], which a page in a column of the Mac's shell asked for, once
  /// nothing lies over the shell, or never where something stays there. It says
  /// so itself by its question, or else the alert sound does (G34 of
  /// `docs/macos-settings.md`). Null where the shell is not among [routes].
  ///
  /// Panels of pages are asked as by any road ([_throughPanels]). A second road
  /// that comes while one waits takes its place (G45), and one that the user
  /// has gone elsewhere from is dropped.
  static Future<void>? _onceClear(
    List<Route<dynamic>> routes,
    Future<void> Function() road,
  ) {
    final shell = AppNavigator.shell;
    final at = shell == null ? -1 : routes.indexWhere(shell.isHome);
    if (at < 0) return null;
    if (_isPanelOver(routes, at)) {
      if (_mayUncover(routes, at)) return _throughPanels(routes[at], road);
      ShellController.soundRefusal();
      return Future<void>.value();
    }
    _roadOnceClear = road;
    final asked = shell!.revision;
    if (!identical(_clearing?.home, routes[at])) {
      _clearing = (
        home: routes[at],
        isClear: _leaveOver(routes[at]).whenComplete(() => _clearing = null),
      );
    }
    return _clearing!.isClear.then((isClear) async {
      if (!identical(_roadOnceClear, road)) return;
      _roadOnceClear = null;
      if (isClear && shell.revision == asked) await road();
    });
  }

  /// Has everything over [home] leave by its own way out, the top first, and
  /// answers whether it did: a form asks whether what was typed may go, and a
  /// popover keeps what its Done would ([FormPopoverRoute.leaveAll]).
  static Future<bool> _leaveOver(Route<dynamic> home) async {
    final navigator = home.navigator!;
    final over = _mountedOver(home).toSet();
    Route<dynamic>? asked;
    while (home.isActive && !home.isCurrent) {
      final top = topRouteOf(navigator)!;
      if (!over.contains(top)) {
        // A question of one that was asked: the answer is the user's.
        await top.popped;
      } else if (identical(top, asked)) {
        return false;
      } else {
        asked = top;
        top is FormPopoverRoute
            ? await FormPopoverRoute.leaveAll()
            : await navigator.maybePop();
        if (top.isCurrent) {
          ShellController.soundRefusal();
          return false;
        }
      }
      // Whoever opened it takes its answer first.
      await Future<void>.delayed(Duration.zero);
    }
    return home.isActive;
  }

  /// [ShellController.routesChanged] for the shell and for every panel.
  static void _routesChanged({Route<dynamic>? pushed}) {
    final shell = AppNavigator.shell;
    if (shell == null) return;
    shell.routesChanged(pushed: pushed);
    for (final panel in _panels.toList()) {
      panel.pages.routesChanged(pushed: pushed);
    }
  }

  /// Seats [page] where the Mac has a place for it, or answers null: push it
  /// on the root. A page that a page of a panel opens lies over it there, one
  /// of Settings or of a guide is in its panel whoever asks, and the shell has
  /// the others.
  static Future<T?>? _place<T>(
    BuildContext? context,
    Widget page,
    NavDestination? destination,
    UnstampedPage? kind, {
    ShellColumn? from,
  }) {
    final shell = AppNavigator.shell;
    if (shell == null) return null;
    final asking = context == null
        ? null
        : ShellSeat.of(context)?.seat.controller;
    if (asking != null && !identical(asking, shell)) {
      final placed = asking.place<T>(context, page, destination, kind);
      if (placed != null) return placed;
    }
    if (destination != null && settingsPlaces.containsKey(destination.kind)) {
      return _toPanel(page, destination)?.then((_) => null);
    }
    if (guidePlaces.containsKey(destination?.kind ?? kind)) {
      return _toGuides(page, destination).then((_) => null);
    }
    return shell.place<T>(context, page, destination, kind, fromColumn: from);
  }

  /// Opens the guides at [page], or goes there in their panel where that is in
  /// front. Under anything else it stays as it is, and another opens over that:
  /// a guide opened from Settings leads back to Settings when it is closed
  /// (G17), also where Settings were opened from a guide.
  static Future<void> _toGuides(Widget page, NavDestination? destination) {
    final open = _panels.whereType<GuidePanelRoute>().lastOrNull;
    return open != null && open.goTo(page, destination)
        ? open.popped
        : GuidePanelRoute.at(page, destination).open(_navigator);
  }

  /// Lets the guides' panels over `routes[index]` go, which a pop takes no more
  /// than another panel ([SplitPanelRoute.didPop]): a guide holds nothing, so any
  /// road goes through one unasked.
  static void _letGoOfGuides(List<Route<dynamic>> routes, int index) => routes
      .skip(index + 1)
      .whereType<GuidePanelRoute>()
      .forEach((guides) => guides.letGo());

  /// The Settings panel while it is open.
  static SettingsPanelRoute? get _settingsPanel =>
      _panels.whereType<SettingsPanelRoute>().lastOrNull;

  /// Whether the Mac's Settings are open, in front or not.
  static bool get isSettingsOpen => _settingsPanel != null;

  /// Opens Settings at [page], or goes there in the one panel that is open.
  /// Null where that one is not in front: a page over it, or a sheet, is not to
  /// have it moved from beneath, and [page] goes over the window. A guide
  /// alone closes for it, which reads nothing and holds nothing (§6 of
  /// `docs/macos-settings-spec.md`).
  ///
  /// The future is the panel's and not the page's: who opens Settings reads
  /// its settings again once, when all of them may have changed.
  static Future<void>? _toPanel(Widget page, NavDestination destination) {
    final open = _settingsPanel;
    if (open == null) {
      return SettingsPanelRoute.at(page, destination).open(_navigator);
    }
    if (open.goTo(page, destination)) return open.popped;
    final routes = _livePageRoutes(_navigator);
    final index = routes.indexOf(open);
    if (!routes.last.isCurrent ||
        !_isGuide(routes.last) ||
        !_onlyGuideAbove(routes, index) ||
        _isPopupOnPanel(routes, index - 1)) {
      return null;
    }
    _backToPanel(open, page, destination);
    return open.popped;
  }

  /// Goes to [page] in [panel] from a page over it, which goes with every other
  /// there, once the pages that leave the pane by it have been asked. One that
  /// refuses keeps what lies over the panel too.
  static void _backToPanel(
    SettingsPanelRoute panel,
    Widget page,
    NavDestination destination,
  ) {
    final navigator = panel.navigator!;
    final routes = _livePageRoutes(navigator);
    unawaited(
      panel.pages.leaveAll(to: destination, from: routes.last, () {
        final live = _livePageRoutes(navigator);
        _collapseOnto(navigator, live, live.indexOf(panel));
        panel.goTo(page, destination);
      }),
    );
  }

  /// Tells [page] when it is covered, shown again and left, through its
  /// `RouteAware` callbacks. On a page route that is [routeObserver]'s own
  /// `subscribe`, `didPush` from inside it included; in a column of the Mac's
  /// shell or in a panel's pane, where the route is every page's home, it is
  /// [ShellController.listen]. A page in a popup hears nothing.
  ///
  /// [context] comes to depend on its route, so it is asked where that is
  /// already so: in the `didChangeDependencies` of a page that reads its
  /// route, or of `RouteSubscription`'s leaf. Asked again there it does
  /// nothing.
  static void listen(RouteAware page, BuildContext context) {
    final seat = shell == null ? null : ShellSeat.of(context)?.seat;
    if (seat != null) {
      seat.controller.listen(page, seat);
      return;
    }
    if (ModalRoute.of(context) case final PageRoute<dynamic> route) {
      routeObserver.subscribe(page, route);
    }
  }

  /// Ends [listen], wherever [page] sat. The shell's gate is not asked: a
  /// page is let go of in its `dispose`, whatever has changed by then.
  static void unlisten(RouteAware page) {
    _shell?.unlisten(page);
    for (final panel in _panels) {
      panel.pages.unlisten(page);
    }
    routeObserver.unsubscribe(page);
  }

  static NavigatorState get _navigator => navigatorKey.currentState!;

  /// Stamps a route with the destination that can rebuild it.
  ///
  /// This is the whole contract between navigation and
  /// [NavigationHistoryService]: a stamped route is restorable, an unstamped
  /// one is not, and the observer never has to know page types. Pages that
  /// carry closures or live model objects simply go unstamped.
  static RouteSettings? _settingsFor(NavDestination? destination) {
    if (destination == null) return null;
    return RouteSettings(name: destination.kind.name, arguments: destination);
  }

  /// [kind] names a page that has no [destination], so the Mac's shell can
  /// place it too; the phone reads neither for that.
  static Future<T?> push<T>(
    BuildContext context,
    Widget page, {
    NavDestination? destination,
    UnstampedPage? kind,
  }) {
    return _place<T>(context, page, destination, kind) ??
        Navigator.push<T>(
          context,
          MaterialPageRoute(
            builder: (_) => page,
            settings: _settingsFor(destination),
          ),
        );
  }

  static Future<T?> pushNoAnimation<T>(
    BuildContext context,
    Widget page, {
    Duration reverseTransitionDuration = const Duration(milliseconds: 150),
    NavDestination? destination,
    UnstampedPage? kind,
  }) {
    return _place<T>(context, page, destination, kind) ??
        Navigator.push<T>(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => page,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: reverseTransitionDuration,
            settings: _settingsFor(destination),
          ),
        );
  }

  /// With the Mac's shell in front the route to replace is the home itself,
  /// and the sidebar and every column with it: the page goes over it instead,
  /// or into its section. No route ends there, so there is nobody to hand
  /// [result] to, and none may be given.
  static Future<T?> pushReplacement<T, TO>(
    BuildContext context,
    Widget page, {
    TO? result,
    NavDestination? destination,
    UnstampedPage? kind,
  }) {
    assert(
      !_pagesInFront || result == null,
      'nothing over the shell is replaced, so the result would be lost',
    );
    final placed = _place<T>(context, page, destination, kind);
    if (placed != null) return placed;
    final route = MaterialPageRoute<T>(
      builder: (_) => page,
      settings: _settingsFor(destination),
    );
    if (_pagesInFront) return Navigator.push<T>(context, route);
    return Navigator.pushReplacement<T, TO>(context, route, result: result);
  }

  /// Whether the Mac's shell is the page in front, where a pop must never
  /// reach the navigator: its only route is the home, and an empty navigator
  /// is a blank window.
  static bool get _shellInFront => shell?.isInFront ?? false;

  /// [_shellInFront], or a panel in front, whose route no pop takes either.
  static bool get _pagesInFront => _front?.isInFront ?? false;

  /// Closes what [context] is in. From a column of the Mac's shell that is
  /// the drawer open over it, else its page, by [PageSeat.leave].
  ///
  /// This and [maybePop] are the only ways back from a column: a raw
  /// `maybePop` there asks the home route, so every column's `PopScope` hears
  /// that it holds a page nobody was leaving, and a raw `pop` is refused by
  /// the home (`ShellHomeRoute`) and leaves nothing.
  static void pop<T>(BuildContext context, [T? result]) {
    final shell = _pagesAround(context);
    if (shell == null || !shell.isInFront || shell.hasLocalHistory) {
      Navigator.pop(context, result);
      return;
    }
    final seat = ShellSeat.of(context)?.seat;
    assert(seat != null, 'the home route is never popped');
    seat?.leave(result);
  }

  /// [pop] that asks the page's `PopScope`s first. In a column they are asked
  /// here: they hang on the home route, which the shell holds and which
  /// cannot say whose they are.
  static Future<bool> maybePop<T>(BuildContext context, [T? result]) async {
    final shell = _pagesAround(context);
    if (shell == null || !shell.isInFront) {
      return Navigator.of(context).maybePop(result);
    }
    if (shell.hasLocalHistory) {
      // Outright: the scope that holds the home would hold the drawer too.
      Navigator.pop(context);
      return true;
    }
    final seated = ShellSeat.of(context);
    if (seated == null) return false;
    if (_heldByPage(seated.element, result)) return true;
    // Not `PageSeat.leave`: this is the user's way back, dropped like any pick
    // when a form was opened from the page while its guard was asked.
    return shell.leaveSeat(seated.seat, result);
  }

  /// Whether [goBack] has a page to leave.
  static bool get canGoBack => _front?.canGoBack ?? false;

  /// [maybePop] for a caller with no context in a column of the Mac's shell or
  /// in a panel: a menu's Back, the mouse's back button. It leaves the page of
  /// [ShellController.backSeat], and answers false where there is none
  /// ([canGoBack]): a panel is closed and not gone back from.
  static Future<bool> goBack() async {
    final seat = _front?.backSeat;
    final page = seat == null ? null : ShellSeat.elementOf(seat);
    return page != null && await maybePop<void>(page);
  }

  /// Whether a `PopScope` under [seat] holds its page, having told them all,
  /// as a route does with its own.
  static bool _heldByPage(Element seat, Object? result) {
    final scopes = <PopEntry<Object?>>[];
    void visit(Element element) {
      if (element is StatefulElement) {
        if (element.state case final PopEntry<Object?> scope) scopes.add(scope);
      }
      element.visitChildren(visit);
    }

    seat.visitChildren(visit);
    if (scopes.every((scope) => scope.canPopNotifier.value)) return false;
    for (final scope in scopes) {
      scope.onPopInvokedWithResult(false, result);
    }
    return true;
  }

  /// Back to the root browser. From a page over the Mac's shell that is Root
  /// too, whatever section the page was opened from; in a column in front it
  /// is the column's first page, and a way back to the guards it asks.
  static void popUntilFirst(BuildContext context) {
    final pages = _pagesAround(context);
    if (pages == null || !pages.isInFront) {
      final navigator = Navigator.of(context);
      final routes = _livePageRoutes(navigator);
      if (_isPanelOver(routes, 0)) {
        unawaited(_throughPanels(routes.first, _showRootInFront));
        return;
      }
      navigator.popUntil((route) => route.isFirst);
      // After the pops: a guard may open its question in this very call, and
      // the pops would close it unanswered.
      shell?.showRoot();
      return;
    }
    if (ShellSeat.of(context)?.seat case final seat?) {
      pages.leaveToFirst(seat.column);
    }
  }

  /// Root, once the panels over the shell are gone. A form that stood beneath
  /// them stays, and so does the section it belongs to.
  static void _showRootInFront() {
    final shell = AppNavigator.shell;
    if (shell != null && shell.takesSections) shell.showRoot();
  }

  static bool canPop(BuildContext context) {
    final shell = _pagesAround(context);
    if (shell != null && shell.isInFront && !shell.hasLocalHistory) {
      final seat = ShellSeat.of(context)?.seat;
      return seat != null && shell.hasPageBelow(seat);
    }
    return Navigator.canPop(context);
  }

  /// [from] is the column of the Mac's shell that asks, for a caller that
  /// knows it and has no context in it; the phone does not read it.
  static Future<T?> rootPush<T>(
    Widget page, {
    NavDestination? destination,
    UnstampedPage? kind,
    ShellColumn? from,
  }) {
    return _place<T>(null, page, destination, kind, from: from) ??
        _navigator.push<T>(
          MaterialPageRoute(
            builder: (_) => page,
            settings: _settingsFor(destination),
          ),
        );
  }

  /// Pushes onto the root navigator with no transition. Restore replays a
  /// whole chain at once, and three stacked slide-ins on cold launch read as
  /// a slideshow rather than as an app that never left. [from] is
  /// [rootPush]'s.
  static Future<T?> rootPushInstant<T>(
    Widget page, {
    NavDestination? destination,
    UnstampedPage? kind,
    ShellColumn? from,
  }) {
    return _place<T>(null, page, destination, kind, from: from) ??
        _navigator.push<T>(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => page,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: const Duration(milliseconds: 150),
            settings: _settingsFor(destination),
          ),
        );
  }

  static void rootPop<T>([T? result]) {
    assert(!_pagesInFront, 'the home route is never popped');
    if (!_pagesInFront) _navigator.pop(result);
  }

  // --- Page-specific navigation ---

  /// [fromPartner] is what the opener knows of whose the folder is — a row
  /// does — so the partner's folder page is read-only from its first frame;
  /// null when the opener cannot say.
  ///
  /// In the Mac's shell it takes the list column ([_seatFolder]).
  static Future<void> toFolder(
    BuildContext context, {
    required String folderId,
    required String title,
    bool? fromPartner,
  }) {
    if (_shellInFront) {
      return _seatFolder(
        context,
        folderId: folderId,
        title: title,
        fromPartner: fromPartner,
      );
    }
    return push(
      context,
      OptimizedFolderContentPage(
        folderId: folderId,
        title: title,
        fromPartner: fromPartner,
      ),
      destination: NavDestination.folder(folderId: folderId, title: title),
    );
  }

  /// The folders [folderId] lies in, the top one first.
  static Future<List<Folder>> _foldersAbove(String folderId) =>
      GetIt.I<FolderStorageService>().getAncestors(
        folderId,
        stopAtDeleted: true,
      );

  /// Whether the Mac's sidebar lists a folder that lies in [above].
  static bool _isInSidebar(List<Folder> above) =>
      above.length < ShellMetrics.sidebarFolderLevels;

  /// How many folders the Mac's shell was asked for. Each has its depth read
  /// before it is seated, and moves nothing until then: by this the launch
  /// replay and an older ask are told of it at its click.
  static int _folderAsks = 0;

  /// Opens the folder in the list column of the Mac's shell: as a section
  /// where the sidebar lists it, else over the list, or with its own section
  /// where there is none ([_placeRoad]), and never as a second copy of one
  /// that lies there already, which is gone back to.
  ///
  /// How deep the folder is has to be read first. The ask counts at its click:
  /// the newest wins, whichever has its answer first, and one is dropped once
  /// a section was picked, a page seated or anything opened over the window
  /// since.
  ///
  /// [leavesPage] for a way back ([popToFolder]) instead of a row: the page
  /// [context] is in goes, with every other over the window, or from the top
  /// of the list where the folder is not beneath it.
  static Future<void> _seatFolder(
    BuildContext context, {
    required String folderId,
    required String title,
    bool? fromPartner,
    bool leavesPage = false,
  }) async {
    _folderAsks++;
    final shell = AppNavigator.shell!;
    final before = _navigationFingerprint();
    // The fingerprint knows no dialog, sheet or menu.
    final open = {...routeObserver.mountedRoutes};
    final above = await _foldersAbove(folderId);
    final folder = title.isEmpty
        ? await GetIt.I<FolderStorageService>().getFolderById(folderId)
        : null;
    if (!identical(AppNavigator.shell, shell) ||
        _navigationFingerprint() != before ||
        !open.containsAll(routeObserver.mountedRoutes)) {
      return;
    }
    if (title.isEmpty && folder == null) {
      // Nothing to call it by, and a section is recorded under its name.
      if (leavesPage && context.mounted) await popToAncestor(context);
      return;
    }
    ColumnSeat? leaving;
    if (leavesPage) {
      if (!context.mounted) return;
      final navigator = Navigator.of(context);
      final routes = _livePageRoutes(navigator);
      final home = routes.indexWhere(shell.isHome);
      if (home >= 0 && _isPanelOver(routes, home)) {
        return _throughPanels(
          routes[home],
          () => _seatFolderIn(
            shell,
            folderId: folderId,
            name: folder?.name ?? title,
            fromPartner: fromPartner ?? folder?.fromPartner,
            above: above,
          ),
        );
      }
      if (home >= 0) _collapseOnto(navigator, routes, home);
      leaving = ShellSeat.of(context)?.seat;
    }
    await _seatFolderIn(
      shell,
      folderId: folderId,
      name: folder?.name ?? title,
      fromPartner: fromPartner ?? folder?.fromPartner,
      above: above,
      leaving: leaving,
    );
  }

  /// The end of [_seatFolder], with all read and the window free: [leaving] is
  /// the page of the list that goes by it.
  static Future<void> _seatFolderIn(
    ShellController shell, {
    required String folderId,
    required String name,
    required bool? fromPartner,
    required List<Folder> above,
    ColumnSeat? leaving,
  }) async {
    final isSection = _isInSidebar(above);
    final place = NavDestination.folder(folderId: folderId, title: name);
    if (!isSection) {
      final pages = shell.stackOf(ShellColumn.list);
      final at = pages.lastIndexWhere(
        (page) => place.isSamePlaceAs(page.destination),
      );
      if (at >= 0 && at < pages.length - 1) {
        // As [_collapseOnto] does: the pages between go from under the top
        // one, whose way back is the only one asked for.
        for (final page in pages.sublist(at + 1, pages.length - 1)) {
          ColumnSeat(shell, ShellColumn.list, page).leave();
        }
        await shell.leaveTop(ShellColumn.list);
        return;
      }
      if (leaving != null && leaving.column == ShellColumn.list) {
        leaving.leave();
      }
    }
    final page = OptimizedFolderContentPage(
      folderId: folderId,
      title: name,
      fromPartner: fromPartner,
    );
    await (_placeRoad(page, place, above: above) ??
        rootPush<void>(
          page,
          destination: place,
          from: isSection ? null : ShellColumn.list,
        ));
  }

  /// Seats [page], the folder [place] below the sidebar's levels, with the
  /// road to it: the section it is in and the folders between, one over the
  /// other (N15 of `docs/macos-notes.md`). Null where a notes list is there
  /// to lie over, for a folder the sidebar lists, and off the Mac's shell.
  static Future<Object?>? _placeRoad(
    Widget page,
    NavDestination place, {
    required List<Folder> above,
  }) {
    final shell = AppNavigator.shell;
    if (shell == null || _isInSidebar(above) || shell.listsNotes) {
      return null;
    }
    return shell.placeRoad([
      ..._roadIn(above),
      (page: page, destination: place),
    ]);
  }

  /// The pages a folder that lies in [above] stands on in the list column, the
  /// section it is in first; none for one the sidebar lists.
  static List<({Widget page, NavDestination destination})> _roadIn(
    List<Folder> above,
  ) => [
    for (final folder in above.skip(ShellMetrics.sidebarFolderLevels - 1))
      (
        page: OptimizedFolderContentPage(
          folderId: folder.id,
          title: folder.name,
          fromPartner: folder.fromPartner,
        ),
        destination: NavDestination.folder(
          folderId: folder.id,
          title: folder.name,
        ),
      ),
  ];

  /// Has the list column take the road to the folder in [seat], which was
  /// moved and lies in [above] now ([ShellController.takeRoad]).
  static void takeMovedRoad(ColumnSeat seat, {required List<Folder> above}) =>
      shell?.takeRoad(seat, _roadIn(above));

  /// Returns to the page showing [folderId], playing exactly one transition.
  ///
  /// `popUntil` animates every route it passes through (flutter#59990), so a
  /// jump three levels up flickers through two pages. The routes in between
  /// are removed outright instead, and the single remaining pop is the
  /// transition the user should see.
  ///
  /// Removal runs top-down and never touches the current route: that one is
  /// popped, so its page still gets the exit its own `PopScope` arranged.
  ///
  /// The folder is not always on the stack: a note reached by launch restore,
  /// or through a chain of `[[wiki links]]` that walked into another folder,
  /// sits above routes that never included it. That case replaces the current
  /// page with the folder rather than pushing a second copy of it, handed
  /// [fromPartner] as [toFolder] is: the caches the page would otherwise ask
  /// may have been let go since the caller read the folder (a merge, a share
  /// act, any write while something is shared), and a partner's folder page
  /// must not draw one writable frame.
  ///
  /// On the Mac a folder is a page of the shell's list column and no route,
  /// but for one opened over the window: what lies over the window goes, and
  /// the folder is found or opened in its column ([_seatFolder]).
  static Future<void> popToFolder(
    BuildContext context, {
    required String folderId,
    required String title,
    bool? fromPartner,
  }) {
    final navigator = Navigator.of(context);
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere((route) {
      final destination = route.settings.arguments;
      return destination is NavDestination &&
          destination.kind == NavDestinationKind.folder &&
          destination.folderId == folderId;
    });

    if (index < 0) {
      if (shell != null) {
        return _seatFolder(
          context,
          folderId: folderId,
          title: title,
          fromPartner: fromPartner,
          leavesPage: true,
        );
      }
      if (title.isEmpty) return _replaceWithFolder(context, folderId);
      return pushReplacement<void, void>(
        context,
        OptimizedFolderContentPage(
          folderId: folderId,
          title: title,
          fromPartner: fromPartner,
        ),
        destination: NavDestination.folder(folderId: folderId, title: title),
      );
    }
    if (_isPanelOver(routes, index)) {
      return _throughPanels(routes[index], () {});
    }
    _collapseOnto(navigator, routes, index);
    return Future<void>.value();
  }

  /// The fallback replacement for a caller that has no title to give — the
  /// editor's "Open folder" runs before the folder name has loaded, and a
  /// blank one would be *stamped*, persisting a stack entry that restores a
  /// folder page captioned with nothing.
  ///
  /// The name is read first and the route stamped with it. A folder that no
  /// longer resolves is opened unstamped instead: recording then truncates
  /// above it, which is the honest answer for a place restore cannot rebuild.
  static Future<void> _replaceWithFolder(
    BuildContext context,
    String folderId,
  ) async {
    final folder = await GetIt.I<FolderStorageService>().getFolderById(
      folderId,
    );
    if (!context.mounted) return;
    final name = folder?.name;
    await pushReplacement<void, void>(
      context,
      OptimizedFolderContentPage(
        folderId: folderId,
        title: name ?? '',
        fromPartner: folder?.fromPartner,
      ),
      destination: name == null
          ? null
          : NavDestination.folder(folderId: folderId, title: name),
    );
  }

  /// Returns to an entry of the folder breadcrumb, which the browser's
  /// ancestor menu lists.
  ///
  /// A null [folderId] means the root browser — it is `home`, carries no
  /// folder id and therefore no `NavDestination` stamp, so it is addressed by
  /// [Route.isFirst] instead. Everything else is a stamped folder route and
  /// goes through [popToFolder], which is also what makes an ancestor that is
  /// somehow not on the stack rebuild rather than dead-end.
  ///
  /// The root case is deliberately not `popUntilFirst`: `popUntil` pops one
  /// route at a time, each with its own transition (flutter#59990), so five
  /// levels up would play five of them.
  ///
  /// On the Mac `home` is the shell, which shows the root browser only while
  /// Root is selected, so Root is selected too.
  static Future<void> popToAncestor(
    BuildContext context, {
    String? folderId,
    String? title,
    bool? fromPartner,
  }) {
    if (folderId != null) {
      return popToFolder(
        context,
        folderId: folderId,
        title: title ?? '',
        fromPartner: fromPartner,
      );
    }

    final navigator = Navigator.of(context);
    final routes = _livePageRoutes(navigator);
    final index = routes.indexWhere((route) => route.isFirst);
    if (index < 0) {
      popUntilFirst(context);
      return Future<void>.value();
    }
    if (_isPanelOver(routes, index)) {
      return _throughPanels(routes[index], _showRootInFront);
    }
    _collapseOnto(navigator, routes, index);
    // After the pop, as in [popUntilFirst].
    shell?.showRoot();
    return Future<void>.value();
  }

  static List<Route<dynamic>> _livePageRoutes(NavigatorState navigator) =>
      routeObserver.livePages(navigator);

  static bool _isStamped(Route<dynamic> route, NavDestinationKind kind) {
    final destination = route.settings.arguments;
    return destination is NavDestination && destination.kind == kind;
  }

  /// Whether [route] shows the page of [kind]: what every lookup for a live
  /// page asks, so that the Mac's section counts as the bottom one. A section
  /// is no route of its own; its page sits in the home, below all the others,
  /// and is gone back to and served there like a stamped route.
  ///
  /// Live and not shown, which is the seat's to say ([PageSeat.isShown]).
  /// Only the section's own page is found: the kinds looked for are all
  /// sections, and a page opened beside one or over it is not.
  ///
  /// [_isOnTop] keeps to [_isStamped]: a section picked again is the shell's
  /// to answer, by its arguments and not by its kind alone.
  static bool _shows(Route<dynamic> route, NavDestinationKind kind) {
    final shell = AppNavigator.shell;
    return shell != null && shell.isHome(route)
        ? shell.section?.kind == kind
        : _isStamped(route, kind);
  }

  /// The route name of a calendar [toCalendarOccurrence] pushed over the
  /// overview. A name and never a `NavDestination`, so launch restore does
  /// not record it.
  static const String occurrenceCalendarRouteName = 'calendar-occurrence';

  static bool _isCalendar(Route<dynamic> route) =>
      _shows(route, NavDestinationKind.calendar) ||
      route.settings.name == occurrenceCalendarRouteName ||
      _hasOccurrence(route);

  /// Whether [route] is the Mac's shell with such a calendar over its section:
  /// no route there, so [occurrenceCalendarRouteName] does not find it.
  static bool _hasOccurrence(Route<dynamic> route) {
    final shell = AppNavigator.shell;
    return shell != null &&
        shell.isHome(route) &&
        shell.covering?.kind == UnstampedPage.occurrence;
  }

  /// Whether the calendar page on [route] is the one a published
  /// [pendingCalendarOccurrence] is for: the last live calendar route. A
  /// calendar pushed over the overview leaves another beneath it, and only
  /// one of the two may open the occurrence. Any route serves while no
  /// calendar route is known — a calendar mounted without the observer.
  static bool servesCalendarOccurrence(Route<dynamic> route) {
    final navigator = route.navigator;
    if (navigator == null) return true;
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(_isCalendar);
    return index < 0 || identical(routes[index], route);
  }

  /// Leaves `routes[index]` on top, playing exactly one transition: every
  /// route above it except the current one is removed outright, and the
  /// current one is popped so its page still gets the exit its own `PopScope`
  /// arranged.
  static void _collapseOnto(
    NavigatorState navigator,
    List<Route<dynamic>> routes,
    int index,
  ) {
    if (index >= routes.length - 1) return;
    _letGoOfGuides(routes, index);
    for (var i = routes.length - 2; i > index; i--) {
      navigator.removeRoute(routes[i]);
    }
    navigator.pop();
  }

  /// [_collapseOnto] for a page found by [_shows]. The Mac's section is found
  /// as the home route, and its page is then brought back from under what lies
  /// over it in its column as well: what is handed to it there would
  /// otherwise reach a page nobody sees.
  ///
  /// Not from under a sheet or a dialog the collapse left standing: it may be
  /// the form of a page that would go.
  ///
  /// [onBack] is what the page is to be asked there. It runs in this call,
  /// after the collapse, except over a page of the section that asks before it
  /// goes ([_onceShown]): asked at once, the page would open a sheet over that
  /// question, and the question's answer would then lead nowhere. So it is for
  /// a request that comes while the question stands, which has its answer in
  /// place of the one before it ([ShellController.takesSections]).
  ///
  /// [toCalendar] goes back to the calendar over the section where there is
  /// one ([_hasOccurrence]), and not from under it to the section's own page.
  static void _goBackOnto(
    NavigatorState navigator,
    List<Route<dynamic>> routes,
    int index, {
    bool toCalendar = false,
    VoidCallback? onBack,
  }) {
    assert(
      !_isPanelOver(routes, index),
      'the pages of a panel are asked first, by _fromElsewhere',
    );
    // In a release build too: the collapse would take the panel unasked.
    if (_isPanelOver(routes, index)) return;
    // The newest request is the one that is served.
    if (onBack != null) _stopWaiting?.call();
    _collapseOnto(navigator, routes, index);
    // After the pop, as in [popUntilFirst].
    final shell = AppNavigator.shell;
    if (shell != null && shell.takesSections && shell.isHome(routes[index])) {
      final isOver = toCalendar && _hasOccurrence(routes[index]);
      isOver ? shell.showCovering() : shell.showSection();
      if (onBack == null) return;
      _onceShown(
        shell,
        () => isOver ? shell.isCoveringShown : shell.isSectionShown,
        onBack,
      );
      return;
    }
    onBack?.call();
  }

  /// Ends what [_onceShown] still waits with; null while nothing waits.
  static VoidCallback? _stopWaiting;

  /// Runs [act] once [isShown] of what [shell] was just asked to show: in this
  /// call, or when the page that asks before it goes has let itself be taken.
  ///
  /// Where that page is kept, [act] is dropped for good. The shell says
  /// nothing of a refusal, but whatever leads to the page later is a pick or
  /// a way back of its own, and moves [ShellController.revision], which an
  /// answered question does not.
  static void _onceShown(
    ShellController shell,
    bool Function() isShown,
    VoidCallback act,
  ) {
    _stopWaiting?.call();
    if (isShown()) {
      act();
      return;
    }
    final asked = shell.revision;
    late final VoidCallback stop;
    void onMove() {
      stop();
      if (shell.revision == asked && isShown()) act();
    }

    stop = () {
      shell.removeListener(onMove);
      _stopWaiting = null;
    };
    _stopWaiting = stop;
    shell.addListener(onMove);
  }

  /// The root browser's "All notes" row. Stamped: it holds no query and no
  /// transient state, so a cold launch back into it lands exactly where the
  /// user left.
  static Future<void> toAllNotes(BuildContext context) {
    return push(
      context,
      const AllNotesPage(),
      destination: const NavDestination(NavDestinationKind.allNotes),
    );
  }

  /// The root browser's "Recent" row — [AllNotesPage] capped and fixed to the
  /// most recently edited notes.
  static Future<void> toRecentNotes(BuildContext context) {
    return push(
      context,
      const AllNotesPage(mode: AllNotesMode.recent),
      destination: const NavDestination(NavDestinationKind.recentNotes),
    );
  }

  /// [targetHeading] is a `[[Note#heading]]` link's heading — see
  /// [OptimizedNoteEditorPage.targetHeading]. The restore stack keeps only
  /// the note, so a relaunch reopens it where the reader last was.
  static Future<void> toNoteEditor(
    BuildContext context, {
    required String folderId,
    String? noteId,
    NoteMetadata? metadata,
    String? targetHeading,
  }) {
    return push(
      context,
      OptimizedNoteEditorPage(
        folderId: folderId,
        noteId: noteId,
        metadata: metadata,
        targetHeading: targetHeading,
      ),
      destination: noteId == null
          ? null
          : NavDestination.note(noteId: noteId, folderId: folderId),
      kind: noteId == null ? UnstampedPage.newNote : null,
    );
  }

  /// A note named by its id alone — a chart's Values row knows the note a
  /// day's value came from, not its folder. Looked up as launch restore
  /// looks a note up, so a note deleted since the chart was read opens
  /// nothing: answers false then, and the caller says so.
  static Future<bool> toNoteById(BuildContext context, String noteId) async {
    final metadata = await _resolveNote(noteId);
    if (metadata == null || !context.mounted) return false;
    unawaited(
      toNoteEditor(
        context,
        folderId: metadata.folderId,
        noteId: noteId,
        metadata: metadata,
      ),
    );
    return true;
  }

  static Future<void> toNoteEditorInstant(
    BuildContext context, {
    required String folderId,
    required String noteId,
    NoteMetadata? metadata,
  }) {
    return pushNoAnimation(
      context,
      OptimizedNoteEditorPage(
        folderId: folderId,
        noteId: noteId,
        metadata: metadata,
      ),
      destination: NavDestination.note(noteId: noteId, folderId: folderId),
    );
  }

  /// Deliberately unstamped: search is a query surface, not a place, so
  /// launch restore never puts the user back into someone else's half-typed
  /// search.
  ///
  /// On the Mac the window has one search field and no page for it: [query]
  /// goes there, and searches all notes ([_searchInWindow]).
  static Future<void> toSearch(
    BuildContext context, {
    String? folderId,
    String? folderName,
    String? query,
  }) {
    final shell = AppNavigator.shell;
    if (shell?.onSearchAsked != null) {
      return _searchInWindow(context, shell!, query ?? '');
    }
    return push(
      context,
      SearchPage(
        folderId: folderId,
        folderName: folderName,
        initialQuery: query,
      ),
      kind: UnstampedPage.search,
    );
  }

  /// Asks the window's field for [query] ([ShellController.onSearchAsked]),
  /// which takes the keys where the page that had them goes.
  ///
  /// The pages over the window do, for what is found is beneath them, and by
  /// no way back of their own: a note among them would not write what was
  /// typed last. So that is written first, and nothing goes should another
  /// page or a dialog have come over the one that asked meanwhile.
  static Future<void> _searchInWindow(
    BuildContext context,
    ShellController shell,
    String query,
  ) async {
    final navigator = Navigator.of(context);
    final asking = _livePageRoutes(navigator).lastOrNull;
    final leavesPages = asking != null && !shell.isHome(asking);
    if (leavesPages) {
      await GetIt.I<UnsavedWorkRegistry>().flushAll();
      if (!navigator.mounted || !asking.isCurrent) return;
      final routes = _livePageRoutes(navigator);
      final home = routes.indexWhere(shell.isHome);
      if (home < 0) return;
      if (_isPanelOver(routes, home)) {
        return _throughPanels(
          routes[home],
          () => shell.onSearchAsked?.call(query, takesKeys: true),
        );
      }
      _collapseOnto(navigator, routes, home);
    }
    shell.onSearchAsked?.call(query, takesKeys: leavesPages);
  }

  /// Whether the top live page route on [context]'s navigator is the [kind]
  /// a settings `toX` is about to push. Every settings `toX` then pushes
  /// nothing (D3): a double tap, or a row that names the page it sits on,
  /// never stacks a copy that back would land on.
  static bool _isOnTop(BuildContext context, NavDestinationKind kind) {
    final routes = _livePageRoutes(Navigator.of(context));
    return routes.isNotEmpty && _isStamped(routes.last, kind);
  }

  /// Whether [context]'s page is the one on screen ([PageSeat.isShown]) — a
  /// sheet or a dialog over it does not count, another page does. What a
  /// page asks before it pushes on its own, unasked, over whatever the
  /// person went on to open. With no page known it answers yes, as
  /// [servesSharingRequest] does.
  static bool isTopPage(BuildContext context) =>
      PageSeat.of(context)?.isShown ??
      _livePageRoutes(Navigator.of(context)).isEmpty;

  /// [isTopPage] for a page that holds its [route] (`RouteSubscription`'s
  /// `onRoute`) and must not read `ModalRoute.of` itself. Answers from the
  /// stack, so it holds for a page built with a page already above it — a
  /// launch restore pushes the whole chain before the first frame. Yes for a
  /// route in no navigator.
  static bool isTopPageRoute(Route<dynamic> route) =>
      route.navigator == null || RouteSeat(route).isShown;

  static Future<void> toDatabaseSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.databaseSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const DatabaseSettingsPage(),
      destination: const NavDestination(NavDestinationKind.databaseSettings),
    );
  }

  static Future<void> toSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.settings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const SettingsPage(),
      destination: const NavDestination(NavDestinationKind.settings),
    );
  }

  /// The route name of the Sharing page Sync & sharing pushes. A name and
  /// never a `NavDestination`: the page is handed its parent's pairing bloc,
  /// so launch restore could not rebuild it.
  static const String sharingRouteName = 'sharing';

  /// A share notice's View asking the live Sync & sharing page for its
  /// Sharing page — a live page cannot be handed constructor arguments.
  /// Served and cleared by the page [servesSharingRequest] names.
  static final ValueNotifier<bool> sharingRequested = ValueNotifier(false);

  /// Whether the Sync & sharing page on [route] is the one a published
  /// [sharingRequested] is for: the last live one. Any route serves while
  /// none is known, as [servesOverviewLook] answers.
  static bool servesSharingRequest(Route<dynamic> route) {
    final navigator = route.navigator;
    if (navigator == null) return true;
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(
      (candidate) => _isStamped(candidate, NavDestinationKind.syncSettings),
    );
    return index < 0 || identical(routes[index], route);
  }

  /// Whether [route] is a Sync & sharing page: what a share notice's View
  /// goes back to, closing everything above it ([_toSharing]) — so its
  /// caller can see what that would close before it asks.
  static bool isSyncSettingsRoute(Route<dynamic> route) =>
      _isStamped(route, NavDestinationKind.syncSettings);

  /// [openSharing] is a share notice's View, which always ends on the
  /// Sharing page over the one Sync & sharing page ([_toSharing]); without
  /// it, a Sync & sharing page already in front stays as it is.
  ///
  /// [goBack] is the sync guide's setup rows, whose hub may have been opened
  /// from a Sync & sharing page's help: when nothing but its Sharing page
  /// and guide pages stands above the last one, that page is gone back to,
  /// they closed, rather than a second one stacked over the guide. Any
  /// other page above — the guide opened from the drawer over the calendar
  /// or a note — is never closed for it: a new one is pushed instead.
  static Future<void> toSyncSettings(
    BuildContext context, {
    bool openSharing = false,
    bool goBack = false,
  }) {
    if (openSharing) return _toSharing(context);
    if (goBack) {
      final navigator = Navigator.of(context);
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _isStamped(route, NavDestinationKind.syncSettings),
      );
      if (index >= 0 && _onlyGuideAbove(routes, index)) {
        _clearAbove(navigator, routes, index);
        return Future<void>.value();
      }
    }
    if (_isOnTop(context, NavDestinationKind.syncSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const SyncSettingsPage(),
      destination: const NavDestination(NavDestinationKind.syncSettings),
    );
  }

  /// Whether every page above `routes[index]` is the Sharing page directly
  /// over it or a guide page ([_isGuide]).
  static bool _onlyGuideAbove(List<Route<dynamic>> routes, int index) {
    for (var i = index + 1; i < routes.length; i++) {
      final route = routes[i];
      if (i == index + 1 && route.settings.name == sharingRouteName) continue;
      if (!_isGuide(route)) return false;
    }
    return true;
  }

  /// Whether [route] is a guide, by stamp, or the Mac's panel of them. A
  /// guide's topic page on a route of its own is none: it is unstamped.
  static bool _isGuide(Route<dynamic> route) =>
      switch (route.settings.arguments) {
        NavDestination(:final kind) => _guideKinds.contains(kind),
        _ => route is GuidePanelRoute,
      };

  static const Set<NavDestinationKind> _guideKinds = {
    NavDestinationKind.guideHub,
    NavDestinationKind.calendarGuide,
    NavDestinationKind.notesGuide,
    NavDestinationKind.appGuide,
    NavDestinationKind.syncGuide,
  };

  /// The Sharing page, exactly once: already directly over the last Sync &
  /// sharing page, everything above it goes; a Sync & sharing page with no
  /// Sharing page over it is gone back to and asked for one; none in the
  /// stack, the sheets in front close and Sync & sharing is pushed to open
  /// it. The caller has made sure no sheet in front holds a draft.
  ///
  /// On the Mac the one Sync & sharing page is that of the Settings panel
  /// while that is open ([_toSharingInPanel]).
  static Future<void> _toSharing(BuildContext context) {
    final navigator = Navigator.of(context);
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(
      (route) => _isStamped(route, NavDestinationKind.syncSettings),
    );
    final panel = _settingsPanel;
    if (panel != null && index < routes.indexOf(panel)) {
      return _toSharingInPanel(context, panel);
    }
    if (index < 0) {
      navigator.popUntil((route) => route is PageRoute);
      return push(
        context,
        const SyncSettingsPage(openSharing: true),
        destination: const NavDestination(NavDestinationKind.syncSettings),
      );
    }
    final sharingAbove = _isSharingAbove(routes, index);
    final target = sharingAbove ? index + 1 : index;
    void ask() {
      if (!sharingAbove) sharingRequested.value = true;
    }

    if (_isPanelOver(routes, target)) {
      return _throughPanels(routes[target], ask);
    }
    _clearAbove(navigator, routes, target);
    ask();
    return Future<void>.value();
  }

  static bool _isSharingAbove(List<Route<dynamic>> routes, int index) =>
      index + 1 < routes.length &&
      routes[index + 1].settings.name == sharingRouteName;

  /// [_toSharing] with the Settings panel open. Its Sync & sharing page, where
  /// that is the one it shows, is gone back to and asked for the Sharing page,
  /// unless that lies over it already; any other page of the pane is asked
  /// before it goes, and keeps everything as it is where it refuses.
  ///
  /// Over a sheet, or a page that may not go, another Sync & sharing page
  /// opens, as every page of Settings does there ([_toPanel]).
  static Future<void> _toSharingInPanel(
    BuildContext context,
    SettingsPanelRoute panel,
  ) {
    final navigator = panel.navigator!;
    final routes = _livePageRoutes(navigator);
    final at = routes.indexOf(panel);
    final isSync = panel.pages.section?.kind == NavDestinationKind.syncSettings;
    final isSharing = isSync && _isSharingAbove(routes, at);
    final target = isSharing ? at + 1 : at;
    if (isSharing && target == routes.length - 1) return Future<void>.value();
    const page = SyncSettingsPage(openSharing: true);
    const destination = NavDestination(NavDestinationKind.syncSettings);
    if (!_isInFront(routes.last) ||
        !_mayUncover(routes, target) ||
        _isPopupOnPanel(routes, at - 1)) {
      return push(context, page, destination: destination);
    }
    if (!isSync) {
      _backToPanel(panel, page, destination);
      return Future<void>.value();
    }
    _collapseOnto(navigator, routes, target);
    if (!isSharing) sharingRequested.value = true;
    return Future<void>.value();
  }

  /// [_collapseOnto] for a stack that may carry sheets: the pages between
  /// `routes[index]` and the top page are removed outright, and the top
  /// page with any sheet over it is popped, so one page transition plays.
  static void _clearAbove(
    NavigatorState navigator,
    List<Route<dynamic>> routes,
    int index,
  ) {
    _letGoOfGuides(routes, index);
    for (var i = routes.length - 2; i > index; i--) {
      navigator.removeRoute(routes[i]);
    }
    final target = routes[index];
    navigator.popUntil((route) => identical(route, target));
  }

  static Future<void> toMarkdownSettings(
    BuildContext context, {
    required List<CustomMarkdownShortcut> allShortcuts,
  }) {
    if (_isOnTop(context, NavDestinationKind.markdownSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      MarkdownSettingsPage(allShortcuts: allShortcuts),
      destination: const NavDestination(NavDestinationKind.markdownSettings),
    );
  }

  static Future<void> toCounterManagement(
    BuildContext context, {
    String? noteId,
  }) {
    if (_isOnTop(context, NavDestinationKind.counterManagement)) {
      return Future<void>.value();
    }
    return push(
      context,
      CounterManagementPage(noteId: noteId),
      destination: NavDestination.counterManagement(noteId: noteId),
    );
  }

  static Future<void> toCalendar(BuildContext context) {
    return push(
      context,
      const CalendarPage(),
      destination: const NavDestination(NavDestinationKind.calendar),
    );
  }

  /// The occurrence a **warm** alert tap asked for.
  ///
  /// A live `CalendarPage` cannot be handed new constructor arguments, so
  /// [toCalendarOccurrence] publishes the request here and the page that is
  /// already on the stack serves it. Set back to null by whoever serves it, so
  /// a page mounting later does not replay a trip already made.
  static final ValueNotifier<({DateTime day, String? eventId})?>
  pendingCalendarOccurrence = ValueNotifier(null);

  /// Opens the calendar on [day] with [eventId]'s detail sheet already up —
  /// where a tapped reminder lands (**A12**). A null [eventId] lands on the
  /// day alone: the alarm page's Open event, when the Stop it implies has just
  /// removed a "remove after it rings" event, has nothing left to open
  /// (**A3**).
  ///
  /// A **root** push when the calendar is not open: the tap is delivered by the
  /// platform with no `BuildContext` of its own. Stamped with the plain
  /// calendar destination because the day and the event are where this
  /// particular trip started, not part of the location worth restoring on the
  /// next launch.
  ///
  /// A **warm** tap — one arriving while a calendar route is already on the
  /// stack — collapses onto that route instead. Pushing a second
  /// `CalendarPage` would stack two of the app's heaviest page over each
  /// other, each with its own grid, panel and scroll position, and leave the
  /// user two back gestures from where they were.
  ///
  /// Except over the overview, the report or Checks: with one above the
  /// calendar found, a collapse would pop it and lose its period, its search
  /// and its place in the list, so the calendar is pushed over it and back
  /// returns there — and so it is with no calendar beneath, an overview
  /// opened from the drawer (review 3; the report since D36.1, Checks since
  /// its record's Q). That calendar is named
  /// [occurrenceCalendarRouteName] and
  /// **unstamped**: restore records the longest stamped prefix, so the next
  /// launch reopens the overview it came from rather than replaying a
  /// calendar over it, while the name lets the next warm tap find it and
  /// serve it in place instead of stacking a third.
  ///
  /// Such a view as the Mac's section is not above anything: the calendar
  /// takes its place in the content column, as its sidebar row would — where
  /// that means a page with input to lose goes, once that page has let itself
  /// be taken, and not at all if it stays. A page over the whole window that a
  /// collapse would take unasked ([_mayUncover]) is kept as a view is.
  ///
  /// With [from], the column of the Mac's shell that the page which asks is in,
  /// that page stays: the calendar lies over the whole content area, its list
  /// included, and a way back is to the page as it was left (V1, V21 and V22 of
  /// `docs/macos-overview.md`). It is the same unstamped calendar as on the
  /// phone: the next launch opens the page, and whatever asks while it is
  /// there, from whichever column or none, is served by it. A sheet of that
  /// page, which the click may have been in, leaves first, as does whatever
  /// else lies over the shell; where something stays, so does everything under
  /// it ([_onceClear]). The phone reads [from] for nothing.
  static Future<void> toCalendarOccurrence({
    required DateTime day,
    required String? eventId,
    ShellColumn? from,
  }) {
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      if (from != null && !_shellInFront) {
        final waits = _onceClear(
          routes,
          () => toCalendarOccurrence(day: day, eventId: eventId, from: from),
        );
        if (waits != null) return waits;
      }
      final index = routes.lastIndexWhere(_isCalendar);
      final viewAbove = routes
          .skip(index + 1)
          .any(
            (route) =>
                _isStamped(route, NavDestinationKind.calendarOverview) ||
                _isStamped(route, NavDestinationKind.calendarReport) ||
                _isStamped(route, NavDestinationKind.calendarChecks),
          );
      if (viewAbove || index >= 0 && !_mayUncover(routes, index)) {
        return navigator.push<void>(
          MaterialPageRoute(
            builder: (_) =>
                CalendarPage(initialDay: day, initialEventId: eventId),
            settings: const RouteSettings(name: occurrenceCalendarRouteName),
          ),
        );
      }
      final waits = _fromElsewhere(
        routes,
        index,
        () => toCalendarOccurrence(day: day, eventId: eventId),
      );
      if (waits != null) return waits;
      if (index >= 0) {
        void ask() =>
            pendingCalendarOccurrence.value = (day: day, eventId: eventId);
        // The phone's page is asked while what goes still lies over it; the
        // Mac's once it is back, for what lies over it may stay.
        final isMac = shell != null;
        if (!isMac) ask();
        _goBackOnto(
          navigator,
          routes,
          index,
          toCalendar: true,
          onBack: isMac ? ask : null,
        );
        return Future<void>.value();
      }
      if (from != null && _shellInFront) {
        return rootPush<void>(
          CalendarPage(initialDay: day, initialEventId: eventId),
          kind: UnstampedPage.occurrence,
          from: from,
        );
      }
      _uncoverShell(navigator, routes);
    }
    return rootPush<void>(
      CalendarPage(initialDay: day, initialEventId: eventId),
      destination: const NavDestination(NavDestinationKind.calendar),
    );
  }

  /// Takes the pages off that lie over the Mac's whole window, so that what
  /// opens next is seated beside the sidebar as it is with none of them there:
  /// the shell seats nothing while it is covered. Where they may not go
  /// ([_mayUncover]) the next page opens over them, as on the phone.
  static void _uncoverShell(
    NavigatorState navigator,
    List<Route<dynamic>> routes,
  ) {
    final shell = AppNavigator.shell;
    if (shell == null) return;
    final home = routes.indexWhere(shell.isHome);
    if (home >= 0 && _mayUncover(routes, home)) {
      _collapseOnto(navigator, routes, home);
    }
  }

  /// Whether the pages over `routes[index]` may be taken off by a
  /// [_collapseOnto], which asks nobody: on the Mac not where one of them asks
  /// before it goes, and not under a sheet or a dialog, which may be a form of
  /// theirs. The phone takes them as they are.
  ///
  /// For what comes from elsewhere, the platform or another section: a page
  /// that is left by its own control has been asked by that.
  ///
  /// A panel is none of these: its pages are asked, and it goes by their
  /// answer ([_fromElsewhere]), unless a form of theirs is in the way.
  static bool _mayUncover(List<Route<dynamic>> routes, int index) =>
      shell == null ||
      index == routes.length - 1 ||
      _isInFront(routes.last) &&
          !_isPopupOnPanel(routes, index) &&
          routes
              .skip(index + 1)
              .every(
                (route) =>
                    route is SplitPanelRoute ||
                    route.popDisposition != RoutePopDisposition.doNotPop,
              );

  /// Whether nothing lies over [route] but the question of a page of a panel,
  /// over that panel or over a page or a guide that lies on it: the newest road
  /// takes the place of the one that waits for the answer.
  static bool _isInFront(Route<dynamic> route) =>
      route.isCurrent ||
      _isAskingOver(route) ||
      route is SplitPanelRoute && route.pages.takesSections;

  static bool _isAskingOver(Route<dynamic> route) =>
      _panels.any((panel) => panel.pages.isAskingOver(route));

  /// [toCalendarOccurrence] for a tap on a list inside the app — a
  /// partner's event on the Sharing page (share surfaces D33) — which
  /// closes what the tap came from first: [toCalendarOccurrence] counts
  /// pages, and a sheet left on top would be the one route it pops. With a
  /// calendar beneath — or another calendar view above one — everything over
  /// it goes, the pages the tap came from with it, and the occurrence is
  /// served there, so no second calendar is stacked; with none, only the
  /// sheets go and the calendar opens over the page, which Back returns to.
  ///
  /// Nothing that goes is asked: the page of such a list holds no text of the
  /// person's. A caller on a page that does has to ask it first. A panel of the
  /// Mac's between the two is asked ([_throughPanels]), before the sheets go;
  /// with a form of its own under the list it stays, and the calendar opens
  /// over the page.
  static Future<void> toCalendarOccurrenceFromList({
    required DateTime day,
    required String? eventId,
  }) {
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(_isCalendarView);
      final beneath = index >= 0
          ? index
          : routes.indexWhere((route) => shell?.isHome(route) ?? false);
      final isPanelOver = beneath >= 0 && _isPanelOver(routes, beneath);
      if (isPanelOver && !_isPopupOnPanel(routes, beneath)) {
        return _throughPanels(
          routes[beneath],
          () => toCalendarOccurrence(day: day, eventId: eventId),
        );
      }
      if (index >= 0 && !isPanelOver) {
        final target = routes[index];
        navigator.popUntil((route) => identical(route, target));
      } else {
        navigator.popUntil((route) => route is PageRoute);
      }
    }
    return toCalendarOccurrence(day: day, eventId: eventId);
  }

  /// The quick-alarm sheet, asked for by the platform with no `BuildContext`
  /// of its own — the Quick Settings tile and the launcher shortcut (OS-5,
  /// **B9**). The calendar page owns the sheet, its guard, the bloc and the
  /// snackbar, so the request is published for it and the page is brought
  /// up: collapsed onto when live, the way [toCalendarOccurrence] does, else
  /// root-pushed under the same `calendar` stamp. Published **after** the
  /// navigation, so a live page's listener runs once the collapse is under
  /// way and a pushed page finds the request waiting at mount.
  ///
  /// On the Mac the page may first have to wait for one that asks before it
  /// goes, and is published to when it takes the content column: a request
  /// that page's refusal left standing would open the sheet on the next visit.
  /// Under a page over the window that may not go ([_mayUncover]) it stays, and
  /// opens the sheet over that.
  static Future<void> toCalendarQuickAlarm() {
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _shows(route, NavDestinationKind.calendar),
      );
      final waits = _fromElsewhere(routes, index, toCalendarQuickAlarm);
      if (waits != null) return waits;
      if (index >= 0) {
        if (!_mayUncover(routes, index)) {
          QuickAlarmRequest.instance.publish();
          return Future<void>.value();
        }
        _goBackOnto(
          navigator,
          routes,
          index,
          onBack: QuickAlarmRequest.instance.publish,
        );
        return Future<void>.value();
      }
    }
    final shell = AppNavigator.shell;
    final isSeated = shell != null && shell.takesSections;
    final pushed = rootPush<void>(
      const CalendarPage(),
      destination: const NavDestination(NavDestinationKind.calendar),
    );
    if (isSeated) {
      _onceShown(
        shell,
        () => shell.section?.kind == NavDestinationKind.calendar,
        QuickAlarmRequest.instance.publish,
      );
    } else {
      QuickAlarmRequest.instance.publish();
    }
    return pushed;
  }

  /// The overview page: events by category over whole years, a feature like
  /// the calendar itself, so it raises no drawer on pop.
  static Future<void> toCalendarOverview(BuildContext context) {
    return push(
      context,
      const CalendarOverviewPage(),
      destination: const NavDestination(NavDestinationKind.calendarOverview),
    );
  }

  static Future<void> toCalendarSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.calendarSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarSettingsPage(),
      destination: const NavDestination(NavDestinationKind.calendarSettings),
    );
  }

  /// Alert settings (D5): stamped, so a relaunch restores it beneath
  /// whatever opened it — the hub, the Alerts hub, Calendar settings.
  static Future<void> toAlertSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.alertSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const AlertSettingsPage(),
      destination: const NavDestination(NavDestinationKind.alertSettings),
    );
  }

  /// Fasting settings (D6): stamped like Alert settings, so a relaunch
  /// restores it beneath whatever opened it — the hub or Calendar settings.
  static Future<void> toFastingSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.fastingSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const FastingSettingsPage(),
      destination: const NavDestination(NavDestinationKind.fastingSettings),
    );
  }

  /// Report cards (W): stamped like Fasting settings, so a relaunch restores
  /// it above Calendar settings.
  static Future<void> toCalendarReportSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.reportSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarReportSettingsPage(),
      destination: const NavDestination(NavDestinationKind.reportSettings),
    );
  }

  /// Linked views (§10.2 of `docs/calendar-linked-views-roadmap.md`):
  /// stamped like Report cards, so a relaunch restores it above Calendar
  /// settings.
  static Future<void> toCalendarLinkedViews(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.linkedViews)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarLinkedViewsPage(),
      destination: const NavDestination(NavDestinationKind.linkedViews),
    );
  }

  /// A Report card's detail page over the report (D1): pushed with no
  /// destination, so it is never stamped and never restored — a detail has
  /// no meaning without the report it came from — and read under the
  /// report's own [bloc], so a step or a mark under it refolds both pages.
  static Future<void> toCalendarReportDetail(
    BuildContext context, {
    required CalendarReportBloc bloc,
    required ReportDetailSubject subject,
  }) {
    return push(
      context,
      BlocProvider.value(
        value: bloc,
        child: CalendarReportDetailPage(subject: subject),
      ),
      kind: UnstampedPage.reportDetail,
    );
  }

  /// One page of the guide, opened from the guide's hub or straight from a
  /// settings page's "How it works" row (D12). Never stamped: a page is a
  /// few seconds' reading, so a relaunch lands on whatever opened it.
  static Future<void> toCalendarGuideTopic(
    BuildContext context,
    CalendarGuideTopic topic,
  ) {
    return push<void>(
      context,
      CalendarGuideTopicPage(topic: topic),
      kind: UnstampedPage.guideTopic,
    );
  }

  /// The guide reads nothing and writes nothing, so the calendar and the
  /// overview push it without awaiting a reload on return.
  static Future<void> toCalendarGuide(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.calendarGuide)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarGuidePage(),
      destination: const NavDestination(NavDestinationKind.calendarGuide),
    );
  }

  /// "How to use ANTA", the drawer's hub of every guide
  /// (`docs/guide-hub-roadmap.md` D1, D9): stamped, so a relaunch comes
  /// back to it like the calendar guide. On the Mac its guides are the rows of
  /// a panel, which opens at the one left last.
  static Future<void> toGuideHub(BuildContext context) {
    if (shell != null) {
      return isGuideHubOnTop
          ? Future<void>.value()
          : GuidePanelRoute().open(_navigator);
    }
    if (_isOnTop(context, NavDestinationKind.guideHub)) {
      return Future<void>.value();
    }
    return push(
      context,
      const GuideHubPage(),
      destination: const NavDestination(NavDestinationKind.guideHub),
    );
  }

  /// Whether that hub is the page on top, where [toGuideHub] opens nothing: on
  /// the Mac the guides' panel, whichever guide it shows.
  static bool get isGuideHubOnTop {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return false;
    final top = _livePageRoutes(navigator).lastOrNull;
    return top is GuidePanelRoute ||
        top != null && _isStamped(top, NavDestinationKind.guideHub);
  }

  /// One guide book's hub, stamped like the calendar guide's. The calendar
  /// book is the calendar guide itself.
  static Future<void> toGuideBook(BuildContext context, GuideBook book) {
    final kind = switch (book) {
      GuideBook.calendar => null,
      GuideBook.notes => NavDestinationKind.notesGuide,
      GuideBook.sync => NavDestinationKind.syncGuide,
      GuideBook.app => NavDestinationKind.appGuide,
    };
    if (kind == null) return toCalendarGuide(context);
    if (_isOnTop(context, kind)) return Future<void>.value();
    return push(
      context,
      GuideBookPage(book: book),
      destination: NavDestination(kind),
    );
  }

  /// One page of a guide book. Never stamped, as the calendar guide's pages
  /// are not: a page is a few seconds' reading, so a relaunch lands on the
  /// book's hub.
  static Future<void> toGuideTopic(
    BuildContext context,
    GuideBook book,
    GuideTopic topic,
  ) {
    return push<void>(
      context,
      GuideTopicPage(book: book, topic: topic),
      kind: UnstampedPage.guideTopic,
    );
  }

  /// The report page (D35): a feature beside the calendar and the overview,
  /// stamped so a relaunch restores it — without [look], which is for this
  /// visit only, so a restored report reads its own settings. A report that is
  /// the Mac's section in front stays, and hears [look] as a live one does.
  static Future<void> toCalendarReport(
    BuildContext context, {
    ReportLook? look,
  }) {
    if (look != null &&
        _shellInFront &&
        shell?.section?.kind == NavDestinationKind.calendarReport) {
      pendingReportLook.value = look;
    }
    return push(
      context,
      CalendarReportPage(look: look),
      destination: const NavDestination(NavDestinationKind.calendarReport),
    );
  }

  /// The Checks page (`docs/calendar-checks-roadmap.md` Q): the calendar's
  /// fourth view, stamped like the report so a relaunch restores it.
  static Future<void> toCalendarChecks(BuildContext context) {
    return push(
      context,
      const CalendarChecksPage(),
      destination: const NavDestination(NavDestinationKind.calendarChecks),
    );
  }

  /// A check's own page over the Checks page (`docs/calendar-checks-roadmap.md`
  /// §4.9): pushed as a Report card's detail page is — with no destination,
  /// so it is never stamped and a relaunch returns to the Checks page — and
  /// read under the list's own [bloc], whose day, week start, look and
  /// catalogue it takes. The bloc is required, not built here: those have
  /// one owner, and a second would be a second place a new day must be
  /// noticed. So the page always opens over the Checks page, and a check
  /// notification's tap goes through [toCalendarChecksFromPlatform], whose
  /// page calls this once its list has landed; an [id] the store does not
  /// hold pops the page at once.
  ///
  /// On the Mac it stands beside that page, in place of the check that was
  /// open there.
  static Future<void> toCalendarCheck(
    BuildContext context, {
    required CalendarChecksBloc bloc,
    required String id,
  }) {
    return push(
      context,
      BlocProvider.value(
        value: bloc,
        child: CalendarCheckDetailPage(id: id),
      ),
      kind: UnstampedPage.check,
    );
  }

  static Future<void> toAlerts(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.alerts)) {
      return Future<void>.value();
    }
    return push(
      context,
      const AlertsPage(),
      destination: const NavDestination(NavDestinationKind.alerts),
    );
  }

  /// The view menu's Calendar row, on another calendar view. The calendar,
  /// the overview, the report and Checks are four views of one feature, so
  /// switching between them never stacks: see [switchCalendarView].
  static Future<void> switchToCalendar(BuildContext context) {
    return switchCalendarView(
      context,
      NavDestinationKind.calendar,
      () => toCalendar(context),
    );
  }

  /// The view menu's Overview row. See [switchToCalendar].
  static Future<void> switchToCalendarOverview(BuildContext context) {
    return switchCalendarView(
      context,
      NavDestinationKind.calendarOverview,
      () => toCalendarOverview(context),
    );
  }

  /// The view menu's Report row. See [switchToCalendar]; a report already
  /// beneath is returned to as it stands, so [look] applies only to a push.
  static Future<void> switchToCalendarReport(
    BuildContext context, {
    ReportLook? look,
  }) {
    return switchCalendarView(
      context,
      NavDestinationKind.calendarReport,
      () => toCalendarReport(context, look: look),
    );
  }

  /// The view menu's Checks row. See [switchToCalendar].
  static Future<void> switchToCalendarChecks(BuildContext context) {
    return switchCalendarView(
      context,
      NavDestinationKind.calendarChecks,
      () => toCalendarChecks(context),
    );
  }

  static bool _isCalendarView(Route<dynamic> route) =>
      _isCalendar(route) ||
      _shows(route, NavDestinationKind.calendarOverview) ||
      _shows(route, NavDestinationKind.calendarReport) ||
      _shows(route, NavDestinationKind.calendarChecks);

  /// Returns to the [target] view when it sits beneath the page [context]
  /// belongs to with only calendar views above it (D36.1), playing one
  /// transition; runs [push] otherwise.
  ///
  /// [returnOrPush] looks only at the page directly beneath, which held for
  /// two views: with three, calendar → overview → report → Calendar would
  /// stack a second calendar. A page of another kind in between — the hub,
  /// a note — is a page the user walked through, and survives.
  @visibleForTesting
  static Future<void> switchCalendarView(
    BuildContext context,
    NavDestinationKind target,
    Future<void> Function() push,
  ) {
    final navigator = Navigator.of(context);
    final routes = _livePageRoutes(navigator);
    final current = ModalRoute.of(context);
    final index = routes.indexWhere((route) => identical(route, current));
    for (var i = index - 1; i >= 0; i--) {
      final route = routes[i];
      final isTarget = target == NavDestinationKind.calendar
          ? _isCalendar(route)
          : _shows(route, target);
      if (isTarget) {
        _goBackOnto(
          navigator,
          routes,
          i,
          toCalendar: target == NavDestinationKind.calendar,
        );
        return Future<void>.value();
      }
      if (!_isCalendarView(route)) break;
    }
    return push();
  }

  /// The Alerts row of the calendar's and the overview's ⋮ menu. Every hub
  /// row leads to the calendar, so hub → calendar → Alerts would otherwise
  /// stack a second hub over the first.
  static Future<void> toAlertsFromCalendar(BuildContext context) {
    return returnOrPush(
      context,
      NavDestinationKind.alerts,
      () => toAlerts(context),
    );
  }

  /// Returns to the page stamped [kind] when it sits **directly beneath** the
  /// page [context] belongs to, playing one pop; runs [push] otherwise. The
  /// hub's rule; the calendar views switch through [switchCalendarView].
  ///
  /// Only the page directly beneath: collapsing onto one further down would
  /// throw away every page the user walked through on the way here.
  @visibleForTesting
  static Future<void> returnOrPush(
    BuildContext context,
    NavDestinationKind kind,
    Future<void> Function() push,
  ) {
    final navigator = Navigator.of(context);
    final routes = _livePageRoutes(navigator);
    final current = ModalRoute.of(context);
    final index = routes.indexWhere((route) => identical(route, current));
    if (index > 0 && _shows(routes[index - 1], kind)) {
      _goBackOnto(navigator, routes, index - 1);
      return Future<void>.value();
    }
    return push();
  }

  /// The Alerts hub, opened by the platform with no `BuildContext` of its own:
  /// the lock screen's alarm line and Quick Settings launch the show intent
  /// every alarm-clock entry carries (`AlarmService.ACTION_SHOW`, Patch 1 of
  /// the `alarm` fork), and the answer to "you have an alarm" is the list that
  /// holds every armed one (**B2**).
  ///
  /// Collapses onto a live hub route the way [toCalendarOccurrence] collapses
  /// onto a live calendar, so a second tap on the line never stacks two hubs;
  /// otherwise a root push under the same `alerts` stamp [toAlerts] uses, so
  /// the hub reached this way restores like the hub reached from the drawer.
  /// So too over a page that may not go ([_mayUncover]).
  static Future<void> toAlertsFromPlatform() {
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _shows(route, NavDestinationKind.alerts),
      );
      final waits = _fromElsewhere(routes, index, toAlertsFromPlatform);
      if (waits != null) return waits;
      if (index >= 0 && _mayUncover(routes, index)) {
        _goBackOnto(navigator, routes, index);
        return Future<void>.value();
      }
    }
    return rootPush<void>(
      const AlertsPage(),
      destination: const NavDestination(NavDestinationKind.alerts),
    );
  }

  /// The Checks page, asked for by a check notification's tap with no
  /// `BuildContext` of its own (`docs/calendar-checks-roadmap.md` §4.11).
  /// [toAlertsFromPlatform]'s shape: collapsed onto the last live Checks
  /// route — a check's page or any other page above it goes, as with every
  /// platform tap — else root-pushed under the stamp [toCalendarChecks]
  /// uses, so the page reached this way restores like the one reached from
  /// the menu. The check itself is opened by that page, from
  /// `CheckOpenNotice`, once its list has landed.
  ///
  /// With a Checks route live and a sheet, a dialog or a menu in front of
  /// the top page, nothing is collapsed and nothing popped (decision DV):
  /// the sheet may hold a draft, and `navigator.pop()` asks no leave guard,
  /// so the collapse's one pop would take the sheet and its typed text. The
  /// check opens over what is there instead, and Back returns to the sheet.
  /// Not [_clearAbove], which closes the draft unasked, and not opening
  /// nothing, which would be a tap that does nothing. The same over a page
  /// that may not go ([_mayUncover]).
  ///
  /// [publish] hands the check to that page. First of all on the phone; on the
  /// Mac once the road has been let through, for a page beneath that hears of
  /// it earlier opens the check over the question of the one that is asked
  /// (G37 of `docs/macos-settings.md`).
  static Future<void> toCalendarChecksFromPlatform({VoidCallback? publish}) {
    final shell = AppNavigator.shell;
    if (shell == null) publish?.call();
    final onThere = shell == null ? null : publish;
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _shows(route, NavDestinationKind.calendarChecks),
      );
      final waits = _fromElsewhere(
        routes,
        index,
        () => toCalendarChecksFromPlatform(publish: publish),
      );
      if (waits != null) return waits;
      if (index >= 0) {
        if (routes.last.isCurrent && _mayUncover(routes, index)) {
          _goBackOnto(navigator, routes, index, onBack: onThere);
        } else {
          onThere?.call();
        }
        return Future<void>.value();
      }
    }
    final isSeated = shell != null && shell.takesSections;
    final pushed = rootPush<void>(
      const CalendarChecksPage(),
      destination: const NavDestination(NavDestinationKind.calendarChecks),
    );
    if (onThere != null) {
      if (isSeated) {
        _onceShown(
          shell,
          () => shell.section?.kind == NavDestinationKind.calendarChecks,
          onThere,
        );
      } else {
        onThere();
      }
    }
    return pushed;
  }

  /// Whether the Checks page on [route] is the one a pending check open is
  /// for: the last live Checks route — the one [toCalendarChecksFromPlatform]
  /// collapsed onto or pushed. Any route serves while none is known, as
  /// [servesOverviewLook] answers. A route that is no longer active never
  /// serves: a page being popped is still mounted and still hears its list
  /// land, and with itself already out of the live routes it would read as
  /// "none known" and open a check over a page on its way out, under a bloc
  /// about to close.
  static bool servesCheckOpen(Route<dynamic> route) {
    final navigator = route.navigator;
    if (navigator == null) return true;
    if (!route.isActive) return false;
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(
      (candidate) => _shows(candidate, NavDestinationKind.calendarChecks),
    );
    return index < 0 || identical(routes[index], route);
  }

  /// The look a digest's tap asked the overview for (**v42**, D13): its span
  /// and its allowlist. The [pendingCalendarOccurrence] twin — a live
  /// overview cannot be handed constructor arguments, so it serves this, and
  /// clears it so a page mounting later does not replay a trip already made.
  static final ValueNotifier<OverviewLook?> pendingOverviewLook = ValueNotifier(
    null,
  );

  /// The overview in List mode on [start]..[end] with [categoryIds] — where a
  /// digest's tap lands — asked for by the platform with no `BuildContext` of
  /// its own. Published first, then [toAlertsFromPlatform]'s shape: collapsed
  /// onto a live overview route, else root-pushed under the `calendarOverview`
  /// stamp, so a pushed page finds the look waiting at mount and a live one
  /// hears it through its listener.
  static Future<void> toCalendarOverviewLook({
    required DateTime start,
    required DateTime end,
    required Set<String> categoryIds,
  }) {
    void publish() => pendingOverviewLook.value = (
      start: start,
      end: end,
      categoryIds: categoryIds,
    );
    Future<void> pushOne() => rootPush<void>(
      const CalendarOverviewPage(),
      destination: const NavDestination(NavDestinationKind.calendarOverview),
    );
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _shows(route, NavDestinationKind.calendarOverview),
      );
      final waits = _fromElsewhere(
        routes,
        index,
        () => toCalendarOverviewLook(
          start: start,
          end: end,
          categoryIds: categoryIds,
        ),
      );
      if (waits != null) return waits;
      if (index >= 0) {
        if (!_mayUncover(routes, index)) {
          // Not published first here: the page beneath would serve it.
          final pushed = pushOne();
          publish();
          return pushed;
        }
        publish();
        _goBackOnto(navigator, routes, index);
        return Future<void>.value();
      }
    }
    publish();
    return pushOne();
  }

  /// Whether the overview on [route] is the one a published
  /// [pendingOverviewLook] is for: the last live overview route — the one
  /// [toCalendarOverviewLook] collapsed onto or pushed. Any route serves while
  /// none is known, as [servesCalendarOccurrence] answers.
  static bool servesOverviewLook(Route<dynamic> route) {
    final navigator = route.navigator;
    if (navigator == null) return true;
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(
      (candidate) => _shows(candidate, NavDestinationKind.calendarOverview),
    );
    return index < 0 || identical(routes[index], route);
  }

  /// Where a digest's tap lands: the report for a report digest
  /// ([AlertPayload.page]), else the overview's List — which is also where
  /// an entry an older build armed, carrying no page, keeps landing.
  static Future<void> toDigestTarget({
    required AlertPayload payload,
    required DateRange span,
  }) {
    if (payload.page == AlertPayload.reportPage) {
      return toCalendarReportLook(
        start: span.start,
        end: span.end,
        categoryIds: payload.categoryIdSet,
      );
    }
    return toCalendarOverviewLook(
      start: span.start,
      end: span.end,
      categoryIds: payload.categoryIdSet,
    );
  }

  /// The look a report digest's tap asked a live report page for (S4): the
  /// [pendingOverviewLook] twin, served and cleared by the page the
  /// navigator collapsed onto. A pushed page takes the look as its
  /// constructor argument instead, so nothing is left here to replay.
  static final ValueNotifier<ReportLook?> pendingReportLook = ValueNotifier(
    null,
  );

  /// The report on [start]..[end] with [categoryIds] — where a report
  /// digest's tap lands — asked for by the platform with no `BuildContext`
  /// of its own: collapsed onto a live report route, which hears the look
  /// through [pendingReportLook], else root-pushed under the
  /// `calendarReport` stamp with the look in hand.
  static Future<void> toCalendarReportLook({
    required DateTime start,
    required DateTime end,
    required Set<String> categoryIds,
  }) {
    final ReportLook look = (
      period: reportPeriodOf(start: start, end: end),
      categoryIds: categoryIds,
    );
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere(
        (route) => _shows(route, NavDestinationKind.calendarReport),
      );
      final waits = _fromElsewhere(
        routes,
        index,
        () => toCalendarReportLook(
          start: start,
          end: end,
          categoryIds: categoryIds,
        ),
      );
      if (waits != null) return waits;
      if (index >= 0 && _mayUncover(routes, index)) {
        pendingReportLook.value = look;
        _goBackOnto(navigator, routes, index);
        return Future<void>.value();
      }
    }
    return rootPush<void>(
      CalendarReportPage(look: look),
      destination: const NavDestination(NavDestinationKind.calendarReport),
    );
  }

  /// The period a report digest's span reads as on the report: the week or
  /// the calendar month when it is exactly one — so the band names it and
  /// ◄ / ► step by it — else the span as picked dates. Both days date-only
  /// UTC and inclusive.
  static OverviewPeriod reportPeriodOf({
    required DateTime start,
    required DateTime end,
  }) {
    if (end == DateTime.utc(start.year, start.month, start.day + 6)) {
      return OverviewWeekPeriod(start);
    }
    if (start.day == 1 && end == DateTime.utc(start.year, start.month + 1, 0)) {
      return OverviewMonthPeriod(start.year, start.month);
    }
    return OverviewCustomPeriod(start, end);
  }

  /// Whether the report on [route] is the one a published
  /// [pendingReportLook] is for: the last live report route, the one
  /// [toCalendarReportLook] collapsed onto. Any route serves while none is
  /// known, as [servesOverviewLook] answers.
  static bool servesReportLook(Route<dynamic> route) {
    final navigator = route.navigator;
    if (navigator == null) return true;
    final routes = _livePageRoutes(navigator);
    final index = routes.lastIndexWhere(
      (candidate) => _shows(candidate, NavDestinationKind.calendarReport),
    );
    return index < 0 || identical(routes[index], route);
  }

  /// A note opened by the platform with no `BuildContext` of its own — *Open
  /// note* on the session chip (**B8**, OS-5). Collapses onto a live editor
  /// of the same note the way [toCalendarOccurrence] collapses onto a live
  /// calendar — a cold start whose remembered location is that very note
  /// would otherwise stack two editors of it — and otherwise root-pushes
  /// under the same stamp [toNoteEditor] uses, so the restore stack records
  /// it like any other note; [metadata] seeds the editor's title bar.
  ///
  /// Under a page or a sheet that may not go ([_mayUncover]) the live editor
  /// stays as it is, for what a push would open over them is a second one.
  ///
  /// So too for one in a column of the Mac's shell, which [rootPush] finds
  /// again there. A note the shell does not have is seated in it, where what
  /// lies over the window may go, and opens over that otherwise.
  static Future<void> toNoteFromPlatform({
    required String folderId,
    required String noteId,
    NoteMetadata? metadata,
  }) {
    final place = NavDestination.note(noteId: noteId, folderId: folderId);
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      final routes = _livePageRoutes(navigator);
      final index = routes.lastIndexWhere((route) {
        final destination = route.settings.arguments;
        return destination is NavDestination &&
            destination.kind == NavDestinationKind.note &&
            destination.noteId == noteId;
      });
      final waits = _fromElsewhere(
        routes,
        index,
        () => toNoteFromPlatform(
          folderId: folderId,
          noteId: noteId,
          metadata: metadata,
        ),
      );
      if (waits != null) return waits;
      if (index >= 0) {
        if (_mayUncover(routes, index)) {
          _collapseOnto(navigator, routes, index);
        } else {
          ShellController.soundRefusal();
        }
        return Future<void>.value();
      }
      if (shell case final shell?) {
        final isSeated = ShellColumn.values
            .expand(shell.stackOf)
            .any((entry) => place.isSamePlaceAs(entry.destination));
        if (isSeated && !_mayUncover(routes, routes.indexWhere(shell.isHome))) {
          ShellController.soundRefusal();
          return Future<void>.value();
        }
        _uncoverShell(navigator, routes);
      }
    }
    return rootPush<void>(
      OptimizedNoteEditorPage(
        folderId: folderId,
        noteId: noteId,
        metadata: metadata,
      ),
      destination: place,
    );
  }

  static Future<void> toPermissions(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.permissions)) {
      return Future<void>.value();
    }
    return push(
      context,
      const PermissionsPage(),
      destination: const NavDestination(NavDestinationKind.permissions),
    );
  }

  /// The one place a settings page is chosen from (D2). On the Mac that is
  /// the column of the Settings panel, which stays as it is where it is open.
  static Future<void> toSettingsHub(BuildContext context) {
    if (shell != null) {
      return _settingsPanel?.popped ?? SettingsPanelRoute().open(_navigator);
    }
    if (_isOnTop(context, NavDestinationKind.settingsHub)) {
      return Future<void>.value();
    }
    return push(
      context,
      const SettingsHubPage(),
      destination: const NavDestination(NavDestinationKind.settingsHub),
    );
  }

  static Future<void> toCalendarCategories(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.calendarCategories)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarCategoriesPage(),
      destination: const NavDestination(NavDestinationKind.calendarCategories),
    );
  }

  static Future<void> toCalendarAppearance(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.calendarAppearance)) {
      return Future<void>.value();
    }
    return push(
      context,
      const CalendarAppearancePage(),
      destination: const NavDestination(NavDestinationKind.calendarAppearance),
    );
  }

  static Future<void> toEventTemplates(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.eventTemplates)) {
      return Future<void>.value();
    }
    return push(
      context,
      const EventTemplatesPage(),
      destination: const NavDestination(NavDestinationKind.eventTemplates),
    );
  }

  static Future<void> toAutocompleteSettings(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.autocompleteSettings)) {
      return Future<void>.value();
    }
    return push(
      context,
      const AutocompleteSettingsPage(),
      destination: const NavDestination(
        NavDestinationKind.autocompleteSettings,
      ),
    );
  }

  static Future<void> toVocabularies(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.vocabularies)) {
      return Future<void>.value();
    }
    return push(
      context,
      const VocabulariesPage(),
      destination: const NavDestination(NavDestinationKind.vocabularies),
    );
  }

  static Future<void> toCharts(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.charts)) {
      return Future<void>.value();
    }
    return push(
      context,
      const ChartsPage(),
      destination: const NavDestination(NavDestinationKind.charts),
    );
  }

  /// Stamped with the chart's id alone: replay looks the chart up again, so
  /// a chart deleted since is not reopened. Nothing is pushed when that
  /// chart's page is already on top — a double tap, or a note's door opened
  /// from the editor above it and back.
  static Future<void> toChart(
    BuildContext context, {
    required SavedChart chart,
  }) {
    final routes = _livePageRoutes(Navigator.of(context));
    if (routes.isNotEmpty) {
      final top = routes.last.settings.arguments;
      if (top is NavDestination &&
          top.kind == NavDestinationKind.chart &&
          top.chartId == chart.id) {
        return Future<void>.value();
      }
    }
    return push(
      context,
      ChartPage(chart: chart),
      destination: NavDestination.chart(chartId: chart.id),
    );
  }

  /// Stamped with the counter's id alone: replay looks the counter up again,
  /// so a counter deleted or made global since is not reopened.
  ///
  /// The counter service is opened before the push, as replay does before it
  /// builds the page: after a database switch nothing may have asked for it
  /// yet, and the page would build its bloc on GetIt's instance over the
  /// closed database. Over an open service the wait is one microtask.
  static Future<void> toCounterPerNote(
    BuildContext context, {
    required Counter counter,
  }) async {
    if (_isOnTop(context, NavDestinationKind.counterPerNote)) return;
    await CounterService.getInstance();
    if (!context.mounted ||
        _isOnTop(context, NavDestinationKind.counterPerNote)) {
      return;
    }
    return push(
      context,
      CounterPerNotePage(counter: counter),
      destination: NavDestination.counterPerNote(counterId: counter.id),
    );
  }

  static Future<void> toDeveloperOptions(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.developerOptions)) {
      return Future<void>.value();
    }
    return push(
      context,
      const DeveloperOptionsPage(),
      destination: const NavDestination(NavDestinationKind.developerOptions),
    );
  }

  static Future<void> toShortcutEditor(
    BuildContext context, {
    CustomMarkdownShortcut? shortcut,
    required Function(CustomMarkdownShortcut) onSave,
  }) {
    return push(
      context,
      ShortcutEditorPage(shortcut: shortcut, onSave: onSave),
      kind: UnstampedPage.shortcutEditor,
    );
  }

  static Future<void> toNoteBarAssignment(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.noteBarAssignment)) {
      return Future<void>.value();
    }
    return push(
      context,
      const NoteBarAssignmentPage(),
      destination: const NavDestination(NavDestinationKind.noteBarAssignment),
    );
  }

  static Future<void> toNoteMoneyCurrency(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.noteMoneyCurrency)) {
      return Future<void>.value();
    }
    return push(
      context,
      const NoteMoneyCurrencyPage(),
      destination: const NavDestination(NavDestinationKind.noteMoneyCurrency),
    );
  }

  static Future<void> toMarkdownColors(BuildContext context) {
    if (_isOnTop(context, NavDestinationKind.markdownColors)) {
      return Future<void>.value();
    }
    return push(
      context,
      const MarkdownColorsPage(),
      destination: const NavDestination(NavDestinationKind.markdownColors),
    );
  }

  // --- Last-location restore ---

  /// Reopens the chain of pages the user was looking at when the app last
  /// went away — folders, notes, the calendar and its sub-pages, and the
  /// settings pages alike.
  ///
  /// Recording is not done here: [NavigationHistoryService] owns it, driven by
  /// a navigator observer. This method only replays, and it does so in two
  /// strictly separated phases.
  ///
  /// **Phase 1 resolves the whole chain before anything is pushed.** Entries
  /// whose target no longer exists truncate the chain there, so the user lands
  /// on the deepest ancestor that still resolves rather than on an error.
  ///
  /// **Phase 2 pushes, and must never await a push.** A Navigator push future
  /// completes when the route is *popped*, not when it settles — awaiting the
  /// first push once deferred every later one until the user pressed Back,
  /// which made Back appear to open a note instead of returning to the folder.
  /// Keeping resolution entirely in phase 1 is what removes the temptation to
  /// interleave an `await` between two pushes.
  ///
  /// Nothing is written back after a truncation: the replay pushes are stamped
  /// like any other navigation, so the observer records what actually landed
  /// and the debounced write heals the stored value on its own.
  static Future<void> restoreLastLocation() async {
    try {
      await _replayLastLocation();
    } finally {
      // Recording stays sealed until the stored stack has been read and the
      // replay queued — including on every early return above, or the empty
      // stack the root page publishes at launch would overwrite it.
      GetIt.I<NavigationHistoryService>().beginRecording();
    }
  }

  static Future<void> _replayLastLocation() async {
    final before = _navigationFingerprint();

    final settings = await SettingsService.getInstance();
    final mode = await settings.getRestoreLocationMode();
    if (mode == RestoreLocationMode.off) return;

    final planned = mode.apply(await settings.getLastLocationStack());
    if (planned.isEmpty) return;

    final resolved = await _resolveChain([
      for (final destination in planned)
        if (AppNavigator.shell == null ||
            !_neverReplayedOnMac.contains(destination.kind))
          destination,
    ]);
    if (resolved.isEmpty) return;

    // Read here, for phase 2 cannot wait: what each folder lies in, which
    // tells the Mac's shell where it goes.
    final above = <String, List<Folder>>{
      if (AppNavigator.shell != null)
        for (final _RestoredEntry(:destination) in resolved)
          if (destination.kind == NavDestinationKind.folder)
            destination.folderId!: await _foldersAbove(destination.folderId!),
    };

    // Phase 1 is several database round-trips long, and the user can navigate
    // during it. A tap on a folder row lands before the replay does, or on the
    // Mac is counted before it and lands after its own reads. Pushing the
    // remembered chain on top of that would bury the page they just asked for,
    // so a stack that moved cancels the replay outright. Recording is still
    // unsealed by the caller's `finally`, so what they navigated to is what
    // gets remembered.
    if (_navigationFingerprint() != before) return;

    // A dialog or a menu over the Mac's shell is no page route, so nothing
    // above saw it; but nothing is placed under one either, and a remembered
    // section would open over it as a full-window page.
    final shell = AppNavigator.shell;
    if (shell != null && !shell.isInFront) return;

    // On the Mac a sidebar page is placed, not pushed, and one more replaces
    // it: a phone's calendar with the overview over it opens the overview.
    // Each page asks from the column the one before it landed in, or one that
    // was deeper in the detail would come back in its place. A folder asks as
    // [_seatFolder] has it ask: a phone's chain of them opens the last one the
    // sidebar lists, and those below it over that, or over Root.
    ShellColumn? from;
    for (final entry in resolved) {
      final destination = entry.destination;
      final page = _pageFor(entry);
      final folders = destination.kind == NavDestinationKind.folder
          ? above[destination.folderId]
          : null;
      if (folders != null) {
        from = _isInSidebar(folders) ? null : ShellColumn.list;
      }
      final road = folders == null
          ? null
          : _placeRoad(page, destination, above: folders);
      unawaited(
        road ??
            rootPushInstant<Object?>(
              page,
              destination: destination,
              from: from,
            ),
      );
      from = shell?.landed;
      // In front still and landed nowhere: it waits for a guard, and the next
      // one would overtake it.
      if (shell != null && shell.isInFront && from == null) return;
    }
  }

  /// What a launch of the Mac leaves out, whoever stored it (G22 of
  /// `docs/macos-settings.md`): a database that was restored from a phone has
  /// them in its stack. They are in panels here and no place to come back to,
  /// so what lay over one is replayed without it.
  static final Set<Enum> _neverReplayedOnMac = {
    ...settingsPlaces.keys,
    ..._guideKinds,
    NavDestinationKind.settingsHub,
    NavDestinationKind.permissions,
  };

  /// How far the root navigator has moved, as a value that changes whenever a
  /// route is pushed, popped or replaced above it.
  ///
  /// A `NavigatorState` exposes no history, so this reads the live page routes
  /// [routeObserver] kept: their count plus the identity of the topmost one,
  /// which together survive a push-then-pop that would leave the count alone.
  /// The shell's revision stands beside them, since a sidebar row moves no
  /// route, and the folders asked for, one of which may still be on its way
  /// ([_folderAsks]).
  static (int, Route<dynamic>?, int?, int) _navigationFingerprint() {
    final navigator = navigatorKey.currentState;
    final revision = shell?.revision;
    if (navigator == null) return (0, null, revision, _folderAsks);
    final routes = _livePageRoutes(navigator);
    return (
      routes.length,
      routes.isEmpty ? null : routes.last,
      revision,
      _folderAsks,
    );
  }

  /// Resolves as long a prefix of [planned] as still exists, stopping at the
  /// first entry whose target is gone. Note entries are re-pointed at the
  /// folder the note lives in *now* — a note that was moved since it was
  /// recorded is followed, not abandoned.
  static Future<List<_RestoredEntry>> _resolveChain(
    List<NavDestination> planned,
  ) async {
    final resolved = <_RestoredEntry>[];

    for (final destination in planned) {
      switch (destination.kind) {
        case NavDestinationKind.folder:
          final folder = await GetIt.I<FolderStorageService>().getFolderById(
            destination.folderId!,
            includeDeleted: false,
          );
          if (folder == null) return resolved;
          resolved.add(
            _RestoredEntry(
              destination: destination.withTitle(folder.name),
              fromPartner: folder.fromPartner,
            ),
          );

        case NavDestinationKind.note:
          final metadata = await _resolveNote(destination.noteId!);
          if (metadata == null) return resolved;
          resolved.add(
            _RestoredEntry(
              destination: destination.withFolderId(metadata.folderId),
              metadata: metadata,
            ),
          );

        case NavDestinationKind.counterManagement:
          final noteId = destination.noteId;
          if (noteId != null && await _resolveNote(noteId) == null) {
            return resolved;
          }
          resolved.add(_RestoredEntry(destination: destination));

        case NavDestinationKind.counterPerNote:
          final counterService = await CounterService.getInstance();
          final counter = counterService.getCounterById(destination.counterId!);
          // A counter switched to global since has no per-note page to show.
          if (counter == null || counter.scope != CounterScope.perNote) {
            return resolved;
          }
          resolved.add(
            _RestoredEntry(destination: destination, counter: counter),
          );

        // A chart deleted since — here, or by a pull — truncates the chain
        // as a deleted note does; one this build cannot read has no page.
        case NavDestinationKind.chart:
          final charts = (await ChartService.getInstance()).charts;
          final chartId = destination.chartId!;
          SavedChart? chart;
          for (final listed in charts) {
            if (listed.id == chartId && listed.isReadable) chart = listed;
          }
          if (chart == null) return resolved;
          resolved.add(_RestoredEntry(destination: destination, chart: chart));

        // Developer options is a place only while the mode is unlocked: a
        // relaunch after Lock must not reopen the page the lock hid.
        case NavDestinationKind.developerOptions:
          await DevOptionsService.getInstance();
          if (!DevOptions.instance.developerModeUnlocked) return resolved;
          resolved.add(_RestoredEntry(destination: destination));

        default:
          resolved.add(_RestoredEntry(destination: destination));
      }
    }

    return resolved;
  }

  static Future<NoteMetadata?> _resolveNote(String noteId) async {
    final repository = GetIt.I<NoteRepository>();
    final notes = await repository.getNotesByIds([noteId]);
    if (notes.isEmpty) return null;
    return repository.flaggedMetadata(notes.first);
  }

  /// Builds the page for a resolved entry.
  ///
  /// The note editor is handed the metadata phase 1 already fetched for the
  /// existence check: seeding its title bar from it is what keeps a restored
  /// note from reading "New note" until the first edit.
  static Widget _pageFor(_RestoredEntry entry) {
    final destination = entry.destination;
    return switch (destination.kind) {
      NavDestinationKind.folder => OptimizedFolderContentPage(
        folderId: destination.folderId,
        title: destination.title,
        fromPartner: entry.fromPartner,
      ),
      NavDestinationKind.note => OptimizedNoteEditorPage(
        folderId: destination.folderId!,
        noteId: destination.noteId,
        metadata: entry.metadata,
      ),
      NavDestinationKind.calendar => const CalendarPage(),
      NavDestinationKind.calendarSettings => const CalendarSettingsPage(),
      NavDestinationKind.calendarCategories => const CalendarCategoriesPage(),
      NavDestinationKind.calendarAppearance => const CalendarAppearancePage(),
      NavDestinationKind.eventTemplates => const EventTemplatesPage(),
      NavDestinationKind.vocabularies => const VocabulariesPage(),
      NavDestinationKind.databaseSettings => const DatabaseSettingsPage(),
      NavDestinationKind.settings => const SettingsPage(),
      NavDestinationKind.syncSettings => const SyncSettingsPage(),
      NavDestinationKind.counterManagement => CounterManagementPage(
        noteId: destination.noteId,
      ),
      NavDestinationKind.allNotes => const AllNotesPage(),
      NavDestinationKind.recentNotes => const AllNotesPage(
        mode: AllNotesMode.recent,
      ),
      NavDestinationKind.alerts => const AlertsPage(),
      NavDestinationKind.permissions => const PermissionsPage(),
      NavDestinationKind.calendarOverview => const CalendarOverviewPage(),
      NavDestinationKind.calendarGuide => const CalendarGuidePage(),
      NavDestinationKind.calendarReport => const CalendarReportPage(),
      NavDestinationKind.calendarChecks => const CalendarChecksPage(),
      NavDestinationKind.settingsHub => const SettingsHubPage(),
      // The page takes its shortcuts from `MarkdownBarBloc` at init and on
      // every load after, so a replay need not have them in hand.
      NavDestinationKind.markdownSettings => const MarkdownSettingsPage(
        allShortcuts: [],
      ),
      NavDestinationKind.markdownColors => const MarkdownColorsPage(),
      NavDestinationKind.noteBarAssignment => const NoteBarAssignmentPage(),
      NavDestinationKind.noteMoneyCurrency => const NoteMoneyCurrencyPage(),
      NavDestinationKind.counterPerNote => CounterPerNotePage(
        counter: entry.counter!,
      ),
      NavDestinationKind.developerOptions => const DeveloperOptionsPage(),
      NavDestinationKind.alertSettings => const AlertSettingsPage(),
      NavDestinationKind.fastingSettings => const FastingSettingsPage(),
      NavDestinationKind.reportSettings => const CalendarReportSettingsPage(),
      NavDestinationKind.guideHub => const GuideHubPage(),
      NavDestinationKind.notesGuide => const GuideBookPage(
        book: GuideBook.notes,
      ),
      NavDestinationKind.appGuide => const GuideBookPage(book: GuideBook.app),
      NavDestinationKind.syncGuide => const GuideBookPage(book: GuideBook.sync),
      NavDestinationKind.autocompleteSettings =>
        const AutocompleteSettingsPage(),
      NavDestinationKind.chart => ChartPage(chart: entry.chart!),
      NavDestinationKind.charts => const ChartsPage(),
      NavDestinationKind.linkedViews => const CalendarLinkedViewsPage(),
    };
  }
}

/// A stack entry that phase 1 proved still exists, carrying anything it had
/// to load along the way so phase 2 does not have to load it again.
class _RestoredEntry {
  const _RestoredEntry({
    required this.destination,
    this.metadata,
    this.counter,
    this.chart,
    this.fromPartner,
  });

  final NavDestination destination;
  final NoteMetadata? metadata;
  final Counter? counter;
  final SavedChart? chart;

  /// Whose a folder entry's folder is, as phase 1 read it: handed to the
  /// page, which would otherwise ask caches that may have been let go before
  /// it builds.
  final bool? fromPartner;
}

/// The app's [RouteObserver], which additionally keeps the page routes it
/// sees pass by.
///
/// A `NavigatorState` exposes no history, so a caller that wants to address
/// a route several levels down — [AppNavigator.popToFolder] — has nothing to
/// hand [NavigatorState.removeRoute] without a record of its own. Modal
/// sheets and dialogs are `PopupRoute`s and never enter the list.
class AppRouteObserver extends RouteObserver<PageRoute<dynamic>> {
  final List<Route<dynamic>> _pageRoutes = [];
  final Set<ModalRoute<dynamic>> _mountedRoutes = {};

  /// Every route whose content may still be on screen, popups and one still
  /// playing its exit included, in the order they came: what [PageSeat.of]
  /// finds a context's own route among.
  late final Iterable<ModalRoute<dynamic>> mountedRoutes = UnmodifiableSetView(
    _mountedRoutes,
  );

  /// Keeps [route] until it is disposed, which no observer is told of and its
  /// [TransitionRoute.completed] is. Not until its pop: it plays its exit
  /// after that. And no longer, for it holds its builder and all that caught.
  void _keepMounted(Route<dynamic>? route) {
    if (route is! ModalRoute<dynamic>) return;
    if (!_mountedRoutes.add(route)) return;
    unawaited(route.completed.whenComplete(() => _mountedRoutes.remove(route)));
  }

  /// The page routes still live on [navigator], bottom-first. A navigator
  /// torn down without popping leaves its routes behind, so both checks are
  /// load-bearing.
  List<Route<dynamic>> livePages(NavigatorState navigator) => pageRoutes
      .where((route) => route.isActive && identical(route.navigator, navigator))
      .toList();

  /// The page routes currently on the navigator, bottom-first.
  ///
  /// A navigator torn down without popping its routes never reports them as
  /// popped or removed, so they would accumulate here for the life of the
  /// process — one leaked list entry per disposed navigator, and every
  /// `popToFolder` walking past them. A disposed route has no navigator, so
  /// reading this sheds them. Callers must still filter by [Route.isActive]
  /// and [Route.navigator]: a route can belong to a *live* navigator that is
  /// not the one they are addressing.
  List<Route<dynamic>> get pageRoutes {
    _pageRoutes.removeWhere((route) => route.navigator == null);
    return List.unmodifiable(_pageRoutes);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _pageRoutes.add(route);
    _keepMounted(route);
    super.didPush(route, previousRoute);
    AppNavigator._routesChanged(pushed: route);
  }

  /// The assert does not prevent the pop, which has happened by now: that is
  /// the home route's own to refuse (`ShellHomeRoute`). It finds a shell
  /// mounted in a route that does not.
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    assert(
      !(AppNavigator.shell?.isHome(route) ?? false),
      'the home route is never popped',
    );
    _pageRoutes.remove(route);
    super.didPop(route, previousRoute);
    AppNavigator._routesChanged();
  }

  /// The assert finds the home removed, which no route can refuse.
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    assert(
      !(AppNavigator.shell?.isHome(route) ?? false),
      'the home route is never removed',
    );
    _pageRoutes.remove(route);
    super.didRemove(route, previousRoute);
    AppNavigator._routesChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _pageRoutes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute is PageRoute) {
        _pageRoutes[index] = newRoute;
      } else {
        _pageRoutes.removeAt(index);
      }
    } else if (newRoute is PageRoute) {
      // It took the place of a popup, which is on top when it is replaced.
      _pageRoutes.add(newRoute);
    }
    _keepMounted(newRoute);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    AppNavigator._routesChanged(pushed: newRoute);
  }
}
