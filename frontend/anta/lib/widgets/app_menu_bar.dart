import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/mac_window.dart';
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
  /// The app's own answers. Published before any page's, so a page's win.
  late final Map<AppCommandId, AppCommandBinding> _own = appWideCommands(
    window: widget.window,
    zoom: widget.zoom,
  );
  late final VoidCallback _withdraw;
  late AppLocalizations _l10n;

  List<_Line> _lines = const [];
  List<PlatformMenu> _menus = const [];
  List<List<String>> _checked = const [];

  @override
  void initState() {
    super.initState();
    _withdraw = widget.commands.publish(_own);
    widget.commands.addListener(_update);
    widget.zoom.addListener(widget.commands.refresh);
    FocusManager.instance.addListener(widget.commands.refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = AppLocalizations.of(context)!;
    unawaited(
      widget.window.nameSystemItems({
        for (final item in _systemItems)
          if (item.title case final title?) item.selector: title(_l10n),
      }),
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
    FocusManager.instance.removeListener(widget.commands.refresh);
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
    if (mounted && _read()) setState(() {});
  }

  /// Whether a panel, a dialog or a menu is on top, one of the app's own
  /// navigator: a page there is a [PageRoute].
  static bool get _underPopup => AppNavigator.routeObserver.mountedRoutes.any(
    (route) => route is PopupRoute && route.isCurrent,
  );

  /// The binding [id] shows and runs, or null while it is disabled. Under a
  /// popup only the app's own answer counts: a page below still publishes,
  /// and its Undo is not the one for a field in the panel.
  AppCommandBinding? _usable(AppCommandId id, {bool worksInPopups = false}) {
    final AppCommandBinding? binding;
    if (!_underPopup) {
      binding = widget.commands.bindingOf(id);
    } else {
      binding = worksInPopups ? _own[id] : null;
    }
    return binding != null && binding.isEnabled() ? binding : null;
  }

  /// Reads the menus anew and answers whether they differ. Only then are they
  /// set again: AppKit gets a whole new menu bar each time, and an open menu
  /// goes with the old one.
  bool _read() {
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
                  for (final item in group) _item(title, item, lines, checked),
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
    List<_Line> lines,
    List<List<String>> checked,
  ) {
    switch (item) {
      case AppMenuSystemItem():
        lines.add((
          title: item.title?.call(_l10n) ?? '',
          enabled: true,
          checked: false,
        ));
        return PlatformProvidedMenuItem(type: item.type);
      case AppMenuCommand():
        final title = item.title(_l10n);
        final binding = _usable(item.id, worksInPopups: item.worksInPopups);
        final isChecked = binding?.isChecked() ?? false;
        lines.add((title: title, enabled: binding != null, checked: isChecked));
        if (isChecked) checked.add([menu, title]);
        return PlatformMenuItem(
          label: title,
          shortcut: item.shortcut,
          onSelected: binding == null
              ? null
              // Asked for again: the menu can be a moment behind the page.
              : () => _usable(
                  item.id,
                  worksInPopups: item.worksInPopups,
                )?.invoke(),
        );
      case AppMenuSubmenu():
        final title = item.title(_l10n);
        final children = _childrenOf(item.id);
        lines.add((title: title, enabled: children.isNotEmpty, checked: false));
        return PlatformMenu(
          label: title,
          menus: [
            for (final (index, child) in children.indexed)
              _child(item.id, index, child.label, lines),
          ],
        );
    }
  }

  List<AppCommandChild> _childrenOf(AppCommandId id) =>
      _usable(id)?.children?.call() ?? const [];

  /// Found again by its place and its name when it is chosen, for a page may
  /// hand over new children that read the same, and then no menu is set.
  PlatformMenuItem _child(
    AppCommandId id,
    int index,
    String label,
    List<_Line> lines,
  ) {
    lines.add((title: label, enabled: true, checked: false));
    return PlatformMenuItem(
      label: label,
      onSelected: () {
        final children = _childrenOf(id);
        if (index < children.length && children[index].label == label) {
          children[index].invoke();
        }
      },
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
