import 'package:flutter/widgets.dart';

import '../services/app_commands.dart';
import '../services/page_seat.dart';
import '../services/shell_controller.dart';

/// Answers [commands] for the page or the popup it wraps, from its mount to
/// its dispose and while that one is shown: a page on a route or in a column
/// of the Mac's shell, a popup while it is on top. Which of several shown
/// answers is the registry's to say ([AppCommandPlace]).
///
/// It wraps the whole page, for the page's keys are those of the focus scope
/// around it. A page builds it with its handlers and rebuilds it freely; for a
/// state that changes without a rebuild there is [AppCommands.refresh]. Off
/// the Mac's layout it is its [child].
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

class _AppCommandScopeState extends State<AppCommandScope> {
  /// What is published, one map for the life of this state: a rebuild changes
  /// what is in it.
  final Map<AppCommandId, AppCommandBinding> _commands = {};
  late final AppCommands _registry = widget.registry ?? AppCommands.instance;
  late final VoidCallback _withdraw;

  /// Kept once found, for a page never changes its seat and finding it is a
  /// walk up the tree.
  PageSeat? _seat;

  @override
  void initState() {
    super.initState();
    _commands.addAll(widget.commands);
    _withdraw = _registry.publish(_commands, place: _place);
  }

  @override
  void didUpdateWidget(AppCommandScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _commands
      ..clear()
      ..addAll(widget.commands);
    _registry.refresh();
  }

  @override
  void dispose() {
    _withdraw();
    super.dispose();
  }

  /// Null while a page or another popup covers this one.
  AppCommandPlace? _place() {
    final seat = _seat ??= PageSeat.of(context);
    if (seat case RouteSeat(:final route) when route is PopupRoute) {
      return route.isCurrent ? AppCommandPlace.popup : null;
    }
    if (!(seat?.isShown ?? true)) return null;
    // By what the scope around it remembers and not by `hasFocus`: a popup has
    // taken the keys, and of a hidden window the root scope has them.
    final keys = FocusScope.of(context, createDependency: false);
    if (identical(keys.enclosingScope?.focusedChild, keys)) {
      return AppCommandPlace.keyedPage;
    }
    return seat is ColumnSeat && seat.column == ShellColumn.list
        ? AppCommandPlace.listPage
        : AppCommandPlace.detailPage;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
