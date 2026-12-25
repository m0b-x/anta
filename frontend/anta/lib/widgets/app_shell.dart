import 'package:material_ui/material_ui.dart';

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
              final hasList = controller.stackOf(ShellColumn.list).isNotEmpty;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: ShellMetrics.sidebarZoneWidth,
                    child: AppSidebar(
                      section: controller.section,
                      onRoot: controller.showRoot,
                    ),
                  ),
                  hairline,
                  if (hasList) ...[
                    SizedBox(
                      width: ShellMetrics.listWidth,
                      child: _Column(
                        controller: controller,
                        column: ShellColumn.list,
                        identifier: SemanticsIds.shellList,
                      ),
                    ),
                    hairline,
                  ],
                  Expanded(
                    child: _Column(
                      controller: controller,
                      column: ShellColumn.detail,
                      identifier: hasList
                          ? SemanticsIds.shellDetail
                          : SemanticsIds.shellContent,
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
    required this.column,
    required this.identifier,
  });

  final ShellController controller;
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
/// drawn, runs no animation and holds no focus, or keys typed over it would
/// reach it.
class _Seated extends StatelessWidget {
  const _Seated({super.key, required this.seat, required this.isTop});

  final ColumnSeat seat;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !isTop,
      child: TickerMode(
        enabled: isTop,
        child: ExcludeFocus(
          excluding: !isTop,
          child: ShellSeat(seat: seat, child: seat.entry.page),
        ),
      ),
    );
  }
}
