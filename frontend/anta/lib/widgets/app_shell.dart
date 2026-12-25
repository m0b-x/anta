import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import 'app_sidebar.dart';
import 'route_subscription.dart';

/// The Mac's home: a sidebar that is always there and one content column,
/// drawn from [controller].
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
  @override
  void initState() {
    super.initState();
    AppNavigator.shell = widget.controller;
  }

  @override
  void dispose() {
    widget.controller.detach();
    if (identical(AppNavigator.shell, widget.controller)) {
      AppNavigator.shell = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final controller = widget.controller;
    // Held whatever a page below calls: the home is the navigator's only
    // route, and a back that bubbles past it ends the app
    // (`SystemNavigator.pop` is `terminate:` on macOS).
    return PopScope(
      canPop: false,
      child: RouteSubscription(
        observer: this,
        onRoute: controller.attach,
        child: Material(
          color: colors.rowGroup,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: ShellMetrics.sidebarZoneWidth,
                  child: AppSidebar(
                    section: controller.section,
                    onRoot: controller.showRoot,
                  ),
                ),
                ColoredBox(
                  color: colors.rowDivider,
                  child: const SizedBox(width: ShellMetrics.columnHairline),
                ),
                Expanded(
                  child: _Column(
                    column: ShellColumn.detail,
                    entry: controller.stackOf(ShellColumn.detail).last,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One column showing [entry].
class _Column extends StatelessWidget {
  const _Column({required this.column, required this.entry});

  final ShellColumn column;
  final ColumnEntry entry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: SemanticsIds.shellContent,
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
            child: ShellSeat(
              // By entry: All notes and Recent are one widget, and a row must
              // not hand its page's state to the next.
              key: ObjectKey(entry),
              column: column,
              child: entry.page,
            ),
          ),
        ),
      ),
    );
  }
}
