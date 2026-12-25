import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/optimized_folder/optimized_folder_bloc.dart';
import '../bloc/optimized_note/optimized_note_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import 'app_sidebar.dart';
import 'route_subscription.dart';

/// The route the Mac's shell is mounted in, which refuses to be popped while
/// it is.
///
/// The home is the top route most of the time there, so one `Navigator.pop`
/// too many, by a sheet already on its way out, would take the sidebar and
/// every column with it and leave a blank window. No `PopScope` can refuse a
/// raw pop; a route's own [didPop] can. A drawer open over the shell still
/// closes, and [NavigatorState.pushReplacement] still replaces the route.
///
/// It refuses a pop alone. [NavigatorState.removeRoute] asks no route, so
/// nothing may remove the home (`AppRouteObserver.didRemove` asserts it). And
/// a [NavigatorState.popUntil] whose predicate matches no route loops for
/// ever here, where on the phone it empties the navigator: the refused home
/// is always there to be popped again.
class ShellHomeRoute extends MaterialPageRoute<void> {
  ShellHomeRoute({required super.builder, super.settings});

  @override
  bool didPop(void result) {
    if (!willHandlePopInternally &&
        (AppNavigator.shell?.isHome(this) ?? false)) {
      debugPrint('[ShellHomeRoute] refused a pop\n${StackTrace.current}');
      return false;
    }
    return super.didPop(result);
  }
}

/// The Mac's home: a sidebar that is always there and beside it one content
/// column, or a list and its detail, drawn from [controller].
///
/// Not a `Scaffold`: it would take every column's snackbar for itself. And
/// the home route, so that a page pushed on the root covers the sidebar as it
/// covers the browser on the phone.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final ShellController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with RouteAware {
  final _PageFocus _focus = _PageFocus();
  ModalRoute<dynamic>? _home;

  @override
  void initState() {
    super.initState();
    AppNavigator.shell = widget.controller;
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    _leave(oldWidget.controller);
    AppNavigator.shell = widget.controller;
    if (_home case final home?) widget.controller.attach(this, home);
  }

  @override
  void dispose() {
    _leave(widget.controller);
    _focus.dispose();
    super.dispose();
  }

  void _attach(ModalRoute<dynamic> home) {
    _home = home;
    widget.controller.attach(this, home);
  }

  @override
  void didPushNext() => widget.controller.homeCovered();

  @override
  void didPopNext() => widget.controller.homeShownAgain();

  /// Lets go of [controller], and of its place on [AppNavigator] unless a
  /// shell mounted since has taken it.
  void _leave(ShellController controller) {
    controller.detach(this);
    if (!controller.isAttached && identical(AppNavigator.shell, controller)) {
      AppNavigator.shell = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final controller = widget.controller;
    final hairline = ColoredBox(
      color: colors.rowDivider,
      child: const SizedBox(width: ShellMetrics.columnHairline),
    );
    // Held whatever a page below calls: the home is the navigator's only
    // route, and a back that bubbles past it ends the app
    // (`SystemNavigator.pop` is `terminate:` on macOS).
    return PopScope(
      canPop: false,
      child: RouteSubscription(
        observer: this,
        onRoute: _attach,
        child: Material(
          color: colors.rowGroup,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              _focus.follow(
                controller,
                FocusScope.of(context, createDependency: false),
              );
              final hasList = controller.stackOf(ShellColumn.list).isNotEmpty;
              // A traversal group each, or Tab would go from side to side
              // wherever two controls stand on one line.
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: ShellMetrics.sidebarZoneWidth,
                    child: FocusTraversalGroup(
                      child: AppSidebar(
                        section: controller.section,
                        onRoot: controller.showRoot,
                      ),
                    ),
                  ),
                  hairline,
                  if (hasList) ...[
                    SizedBox(
                      width: ShellMetrics.listWidth,
                      child: FocusTraversalGroup(
                        child: _Column(
                          controller: controller,
                          focus: _focus,
                          column: ShellColumn.list,
                          identifier: SemanticsIds.shellList,
                        ),
                      ),
                    ),
                    hairline,
                  ],
                  Expanded(
                    child: FocusTraversalGroup(
                      child: _Column(
                        controller: controller,
                        focus: _focus,
                        column: ShellColumn.detail,
                        identifier: hasList
                            ? SemanticsIds.shellDetail
                            : SemanticsIds.shellContent,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One column showing the top page of [column], the others alive beneath it;
/// with none, the shell's own ground.
class _Column extends StatelessWidget {
  const _Column({
    required this.controller,
    required this.focus,
    required this.column,
    required this.identifier,
  });

  final ShellController controller;
  final _PageFocus focus;
  final ShellColumn column;
  final String identifier;

  @override
  Widget build(BuildContext context) {
    final entries = controller.stackOf(column);
    return Semantics(
      identifier: identifier,
      container: true,
      explicitChildNodes: true,
      // A page's drawer slides in from beyond its own edge, which here is
      // over the sidebar.
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) => MediaQuery(
            // The column's size and not the window's, or a page that lays out
            // by the width it reads overflows beside the sidebar.
            data: MediaQuery.of(context).copyWith(size: constraints.biggest),
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final entry in entries)
                  _Seated(
                    // By entry: All notes and Recent are one widget, and a row
                    // must not hand its page's state to the next.
                    key: ObjectKey(entry),
                    seat: ColumnSeat(controller, column, entry),
                    isTop: identical(entry, entries.last),
                    focus: focus.of(entry),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The page of [seat], kept as it is while another lies over it: the phone's
/// covered routes keep their state too, and pages rely on it. Then it is not
/// drawn, runs no animation, takes no focus ([_PageFocus]), and has no hero to
/// send to a page over the window, where the top page's may carry the same
/// tag.
///
/// It has a folder bloc and a note bloc of its own (D26 of
/// `docs/macos-seam.md`), built when it first reads one: each serves one page,
/// and here two are on screen. Two of a kind hear each other's writes through
/// the storage services.
class _Seated extends StatelessWidget {
  const _Seated({
    super.key,
    required this.seat,
    required this.isTop,
    required this.focus,
  });

  final ColumnSeat seat;
  final bool isTop;
  final FocusScopeNode focus;

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !isTop,
      child: TickerMode(
        enabled: isTop,
        child: HeroMode(
          enabled: isTop,
          child: FocusScope.withExternalFocusNode(
            focusScopeNode: focus,
            child: ShellSeat(
              seat: seat,
              child: MultiBlocProvider(
                providers: [
                  BlocProvider(create: (_) => GetIt.I<OptimizedFolderBloc>()),
                  BlocProvider(create: (_) => GetIt.I<OptimizedNoteBloc>()),
                ],
                child: seat.entry.page,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Which page of the columns has the keys (D29 of `docs/macos-seam.md`).
///
/// Every page is in the home route, so without a scope of its own a page that
/// is covered would hand them to whatever was focused before it, in the other
/// column or in the sidebar.
class _PageFocus {
  final Map<ColumnEntry, _PageScope> _scopes = {};

  FocusScopeNode of(ColumnEntry entry) => _scopes[entry]!;

  /// Follows the columns of [controller] in the frame that draws them, before
  /// their pages are built. The page that had the keys in [home] keeps them
  /// while it is its column's top one; else the page now on top there takes
  /// them, or the section's where the column is empty.
  void follow(ShellController controller, FocusScopeNode home) {
    final list = controller.stackOf(ShellColumn.list);
    final detail = controller.stackOf(ShellColumn.detail);
    final tops = {?list.lastOrNull, ?detail.lastOrNull};
    for (final (column, entries) in [
      (ShellColumn.list, list),
      (ShellColumn.detail, detail),
    ]) {
      for (final entry in entries) {
        _scopes[entry] ??= _PageScope(
          controller,
          column,
          isBesideList: list.isNotEmpty && identical(entry, detail.firstOrNull),
        );
      }
    }
    for (final top in tops) {
      _scopes[top]!.canRequestFocus = true;
    }
    final holder = home.focusedChild;
    if (holder is _PageScope &&
        !tops.any((top) => identical(_scopes[top], holder))) {
      final heir =
          controller.stackOf(holder.column).lastOrNull ??
          list.lastOrNull ??
          detail.last;
      home.setFirstFocus(_scopes[heir]!);
    }
    // After the heir has them, or they would go to what was focused before.
    for (final MapEntry(key: entry, value: scope) in _scopes.entries) {
      if (!tops.contains(entry)) scope.canRequestFocus = false;
    }
    final gone = [
      for (final entry in _scopes.keys)
        if (!list.contains(entry) && !detail.contains(entry)) entry,
    ];
    if (gone.isEmpty) return;
    final scopes = [for (final entry in gone) _scopes.remove(entry)!];
    // Their pages are mounted until the end of this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final scope in scopes) {
        scope.dispose();
      }
    });
  }

  void dispose() {
    for (final scope in _scopes.values) {
      scope.dispose();
    }
  }
}

/// The focus of one page, which remembers what had it while the page is
/// covered.
class _PageScope extends FocusScopeNode {
  _PageScope(this._controller, this.column, {required this.isBesideList})
    : super(
        debugLabel: 'Page in the ${column.name} column',
        // Tab goes on into the next column, the sidebar included.
        traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
      ) {
    addListener(_onFocus);
  }

  final ShellController _controller;
  final ShellColumn column;

  /// Whether the page is what a row of the list opened. The keys stay with the
  /// row then, whether or not the list had them already.
  final bool isBesideList;

  /// What asked to be focused first while the page had no claim to the keys.
  FocusNode? _first;

  /// Granted to the page that has the keys, or when no page has: a page opened
  /// in the other column, or under a dialog, would take them away from there.
  /// Else kept for when they come.
  @override
  void autofocus(FocusNode node) {
    final holder = enclosingScope?.focusedChild;
    final mayTake = holder == null ? !isBesideList : identical(holder, this);
    if (mayTake && canRequestFocus && _controller.isInFront) {
      super.autofocus(node);
    } else {
      _first ??= node;
    }
  }

  void _onFocus() {
    if (!hasFocus) return;
    final first = _first;
    _first = null;
    if (hasPrimaryFocus &&
        first != null &&
        (first.context?.mounted ?? false) &&
        first.ancestors.contains(this)) {
      first.requestFocus();
    }
  }
}
