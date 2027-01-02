import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/mac_window.dart';
import '../services/shell_controller.dart';
import '../services/text_zoom.dart';
import 'app_menu_model.dart';
import 'app_wide_commands.dart';

/// The Mac's menu bar, [appMenus] over [AppCommands]; off the Mac's layout it
/// is its [child].
///
/// In `MaterialApp.builder` and not in the shell: the menus have to be there
/// during the onboarding, and taking this down clears them all.
class AppMenuBar extends StatelessWidget {
  const AppMenuBar({
    super.key,
    this.commands,
    this.window,
    this.zoom,
    required this.child,
  });

  /// Tells the menus that another page, panel or dialog is on top, in
  /// `main.dart`'s `navigatorObservers`.
  static final NavigatorObserver routes = _TopRouteObserver();

  /// Null for the app's own, as [window] and [zoom] are.
  final AppCommands? commands;
  final MacWindow? window;
  final TextZoom? zoom;

  final Widget child;

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? _MacMenuBar(
          commands: commands ?? AppCommands.instance,
          window: window ?? MacWindow.instance,
          zoom: zoom ?? TextZoom.instance,
          child: child,
        )
      : child;
}

class _TopRouteObserver extends NavigatorObserver {
  @override
  void didChangeTop(
    Route<dynamic> topRoute,
    Route<dynamic>? previousTopRoute,
  ) => AppCommands.instance.refresh();
}

/// What one line of the menus shows, apart from what the model fixes.
typedef _Line = ({String title, bool enabled, bool checked});

class _MacMenuBar extends StatefulWidget {
  const _MacMenuBar({
    required this.commands,
    required this.window,
    required this.zoom,
    required this.child,
  });

  final AppCommands commands;
  final MacWindow window;
  final TextZoom zoom;
  final Widget child;

  @override
  State<_MacMenuBar> createState() => _MacMenuBarState();
}

class _MacMenuBarState extends State<_MacMenuBar> {
  late final VoidCallback _withdraw;
  late AppLocalizations _l10n;

  /// The shell whose columns the menus follow: a page put over another there
  /// moves no route, and often no focus.
  ShellController? _shell;

  List<_Line> _lines = const [];
  List<PlatformMenu> _menus = const [];
  List<List<String>> _checked = const [];

  @override
  void initState() {
    super.initState();
    _withdraw = widget.commands.publishBase(
      appWideCommands(window: widget.window, zoom: widget.zoom),
    );
    widget.commands.addListener(_update);
    widget.zoom.addListener(widget.commands.refresh);
    FocusManager.instance
      ..addListener(widget.commands.refresh)
      ..addLateKeyEventHandler(_zoomInByEquals);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = AppLocalizations.of(context)!;
    unawaited(
      widget.window.nameSystemItems(
        {for (final item in _systemItems) item.selector: item.title(_l10n)},
        inFullScreen: {
          for (final item in _systemItems)
            if (item.fullScreenTitle case final title?)
              item.selector: title(_l10n),
        },
      ),
    );
    _read();
  }

  /// The app was rebuilt, as it is when the onboarding gives way to the shell,
  /// which no route tells of. The shell mounts later in this very frame.
  @override
  void didUpdateWidget(_MacMenuBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.commands.refresh();
  }

  @override
  void dispose() {
    FocusManager.instance
      ..removeListener(widget.commands.refresh)
      ..removeLateKeyEventHandler(_zoomInByEquals);
    _shell?.removeListener(widget.commands.refresh);
    widget.zoom.removeListener(widget.commands.refresh);
    widget.commands.removeListener(_update);
    _withdraw();
    super.dispose();
  }

  static Iterable<AppMenuSystemItem> get _systemItems => appMenus
      .expand((menu) => menu.groups)
      .expand((group) => group)
      .whereType<AppMenuSystemItem>();

  void _update() {
    if (!mounted) return;
    final shell = AppNavigator.shell;
    if (!identical(shell, _shell)) {
      _shell?.removeListener(widget.commands.refresh);
      _shell = shell?..addListener(widget.commands.refresh);
    }
    if (_read()) setState(() {});
  }

  /// ⌘= zooms in as ⌘+ does, which on most keyboards is the same key with
  /// Shift: an item has one shortcut, and Apple's own apps take both. Late,
  /// so that whatever has the keys comes first.
  KeyEventResult _zoomInByEquals(KeyEvent event) {
    if (!const SingleActivator(
      LogicalKeyboardKey.equal,
      meta: true,
    ).accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    _run(AppCommandId.zoomIn);
    return KeyEventResult.handled;
  }

  /// Runs [id], or the line of its submenu that [choose] finds. Asked again
  /// first, for the menu may be older than what it says.
  ///
  /// The menu bar outlives the window. Closed or in the Dock the window comes
  /// back before a command that will run, or the choice would seem to do
  /// nothing, and a new note would be made where nobody sees it. Whether it is
  /// there is the window's to say: the app's lifecycle turns to hidden a
  /// moment after it.
  void _run(
    AppCommandId id, {
    VoidCallback? Function(List<AppCommandChild> children)? choose,
  }) {
    final binding = widget.commands.bindingOf(id);
    if (binding == null) return;
    final state = binding.read();
    if (!state.isEnabled) return;
    final run = choose == null ? binding.invoke : choose(state.children);
    if (run == null) return;
    if (id != AppCommandId.closeWindow && id != AppCommandId.showWindow) {
      unawaited(widget.window.bringBack());
    }
    run();
  }

  /// Reads the menus anew and answers whether they differ. Only then are they
  /// set again: AppKit gets a whole new menu bar each time, and an open menu
  /// goes with the old one.
  bool _read() {
    final answers = widget.commands.read();
    final lines = <_Line>[];
    final checked = <List<String>>[];
    final menus = <PlatformMenu>[];
    for (final menu in appMenus) {
      final title = menu.title(_l10n);
      lines.add((title: title, enabled: true, checked: false));
      menus.add(
        PlatformMenu(
          label: title,
          menus: [
            for (final group in menu.groups)
              PlatformMenuItemGroup(
                members: [
                  for (final item in group)
                    _item(title, item, answers, lines, checked),
                ],
              ),
          ],
        ),
      );
    }
    if (listEquals(lines, _lines)) return false;
    _lines = lines;
    _menus = menus;
    _checked = checked;
    return true;
  }

  PlatformMenuItem _item(
    String menu,
    AppMenuItem item,
    Map<AppCommandId, AppCommandBinding> answers,
    List<_Line> lines,
    List<List<String>> checked,
  ) {
    switch (item) {
      case AppMenuSystemItem():
        lines.add((title: item.title(_l10n), enabled: true, checked: false));
        return PlatformProvidedMenuItem(type: item.type);
      case AppMenuCommand(:final id, :final checkedTitle):
        final answer = answers[id];
        final state = answer?.read();
        final isEnabled = state?.isEnabled ?? false;
        final isChecked = state?.isChecked ?? false;
        // A page that names the command names it in both states.
        final (named, namedChecked) = answer?.title == null
            ? (item.title, checkedTitle)
            : (answer!.title!, answer.checkedTitle);
        final title = (isChecked ? namedChecked ?? named : named)(_l10n);
        final showsCheck = isChecked && namedChecked == null;
        lines.add((title: title, enabled: isEnabled, checked: showsCheck));
        if (showsCheck) checked.add([menu, title]);
        return PlatformMenuItem(
          label: title,
          shortcut: item.shortcut,
          onSelected: isEnabled ? () => _run(id) : null,
        );
      case AppMenuSubmenu(:final id):
        final title = item.title(_l10n);
        final state = answers[id]?.read();
        final children = state?.children ?? const [];
        lines.add((title: title, enabled: children.isNotEmpty, checked: false));
        for (final (index, child) in children.indexed) {
          if (index != state?.checkedChild) continue;
          checked.add([menu, title, child.label]);
        }
        return PlatformMenu(
          label: title,
          menus: [
            for (final (index, child) in children.indexed)
              _child(
                id,
                index,
                child.label,
                lines,
                isChecked: index == state?.checkedChild,
              ),
          ],
        );
    }
  }

  /// Found again by its place and its name when it is chosen, for a page may
  /// hand over new children that read the same, and then no menu is set.
  PlatformMenuItem _child(
    AppCommandId id,
    int index,
    String label,
    List<_Line> lines, {
    required bool isChecked,
  }) {
    lines.add((title: label, enabled: true, checked: isChecked));
    return PlatformMenuItem(
      label: label,
      onSelected: () => _run(
        id,
        choose: (children) =>
            index < children.length && children[index].label == label
            ? children[index].invoke
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checked.isNotEmpty) {
      // After this build, in which the bar below sets the menu.
      final checked = _checked;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(widget.window.checkMenuItems(checked)),
      );
    }
    return PlatformMenuBar(menus: _menus, child: widget.child);
  }
}
