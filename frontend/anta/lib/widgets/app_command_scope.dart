import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../services/app_commands.dart';
import '../services/page_seat.dart';
import 'route_subscription.dart';

/// Answers [commands] while the page it wraps is shown, on a route or in a
/// column of the Mac's shell: not under another page and not once it has gone,
/// but still under a sheet, a dialog or a menu, which hide no page (D8 of
/// `docs/macos-seam.md`).
///
/// A page builds it with its handlers and rebuilds it freely; for a state that
/// changes without a rebuild there is [AppCommands.refresh]. In a popup it
/// answers nothing. Off the Mac's layout it is its [child].
class AppCommandScope extends StatefulWidget {
  const AppCommandScope({
    super.key,
    required this.commands,
    this.registry,
    required this.child,
  });

  final Map<AppCommandId, AppCommandBinding> commands;

  /// Null for the app's own, [AppCommands.instance].
  final AppCommands? registry;

  final Widget child;

  @override
  State<AppCommandScope> createState() => _AppCommandScopeState();
}

class _AppCommandScopeState extends State<AppCommandScope> with RouteAware {
  /// What is published, one map for the life of this state: a rebuild changes
  /// what is in it, and the page keeps its place among those that publish.
  final Map<AppCommandId, AppCommandBinding> _commands = {};
  VoidCallback? _withdraw;

  AppCommands get _registry => widget.registry ?? AppCommands.instance;

  @override
  void initState() {
    super.initState();
    _commands.addAll(widget.commands);
  }

  @override
  void didUpdateWidget(AppCommandScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _commands
      ..clear()
      ..addAll(widget.commands);
    if (_withdraw != null) _registry.refresh();
  }

  @override
  void dispose() {
    _hide();
    super.dispose();
  }

  void _show() => _withdraw ??= _registry.publish(_commands);

  void _hide() {
    _withdraw?.call();
    _withdraw = null;
  }

  /// Told of one that is built with a page already over it as well.
  @override
  void didPush() {
    if (PageSeat.of(context)?.isShown ?? true) _show();
  }

  @override
  void didPushNext() => _hide();

  @override
  void didPopNext() => _show();

  @override
  void didPop() => _hide();

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? RouteSubscription(observer: this, child: widget.child)
      : widget.child;
}
