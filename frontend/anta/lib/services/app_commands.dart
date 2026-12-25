import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/mac_layout.dart';

/// Every command of the Mac's menu bar that is the app's own, in the order of
/// its menus (`app_menu_model.dart`). What the system answers itself — Hide,
/// Quit, Minimize — has no id.
enum AppCommandId {
  about,
  settings,
  newNote,
  newFolder,
  newEvent,

  /// A submenu: its binding lists the templates.
  newEventFromTemplate,
  closeWindow,
  save,
  importFile,
  sendCopy,
  exportEvents,
  undo,
  redo,
  cut,
  copy,
  paste,
  selectAll,
  searchAllNotes,
  findInNote,
  findAndReplace,
  findNext,
  findPrevious,
  bold,
  italic,
  checkbox,
  bulletedList,
  numberedList,

  /// A submenu: its binding lists the user's own markdown shortcuts.
  yourShortcuts,
  hideSidebar,
  hideDayColumn,
  showMonth,
  showTwoWeeks,
  showWeek,
  previewNote,
  zoomIn,
  zoomOut,
  actualSize,
  goBack,
  goForward,
  goToToday,
  goToPrevious,
  goToNext,
  goToDate,
  goToCalendar,
  goToOverview,
  goToReport,
  goToChecks,
  goToCategories,
  goToAlerts,
  goToAllNotes,
  goToRecent,
  goToCounters,
  goToCharts,
  showWindow,
  howToUse,
}

/// One line of a submenu that a page fills. The label is the user's own text,
/// a template's name or a shortcut's.
typedef AppCommandChild = ({String label, VoidCallback invoke});

/// What a page answers a command with: the same for a menu, a toolbar button
/// and a context menu's row.
@immutable
class AppCommandBinding {
  const AppCommandBinding({
    required this.invoke,
    this.isEnabled = _always,
    this.isChecked = _never,
  }) : children = null;

  /// The binding of a submenu. It is not invoked itself, its [children] are,
  /// and with none it shows disabled.
  const AppCommandBinding.submenu({
    required ValueGetter<List<AppCommandChild>> this.children,
    this.isEnabled = _always,
  }) : invoke = _nothing,
       isChecked = _never;

  final VoidCallback invoke;

  /// Read whenever a surface draws the command and again when it is chosen, so
  /// it must be cheap; a change of its answer is told by [AppCommands.refresh].
  final ValueGetter<bool> isEnabled;

  /// As [isEnabled].
  final ValueGetter<bool> isChecked;

  final ValueGetter<List<AppCommandChild>>? children;

  static bool _always() => true;
  static bool _never() => false;
  static void _nothing() {}
}

/// The commands the pages on screen answer, by id: the one place the menu bar,
/// a toolbar button and a context menu's row call them through, since the
/// handlers are private to each page's `State`.
///
/// A page publishes while it is shown, through `AppCommandScope`. Several may
/// answer one id — a column over another, a page over the app's own answer —
/// and the newest does.
///
/// Outside GetIt, like `MacWindow`: it holds no database reference, and a
/// toolbar has to be able to read it wherever it is built.
class AppCommands extends ChangeNotifier {
  AppCommands();

  /// The app-wide instance.
  static final AppCommands instance = AppCommands();

  /// Oldest first, each under an identity of its own.
  final Map<Object, Map<AppCommandId, AppCommandBinding>> _published = {};

  /// Answers [commands] until the returned function is called, which is safe
  /// to call twice. The map is read live: its owner may change it and call
  /// [refresh], and keeps its place among the others.
  ///
  /// Nothing is published off the Mac's layout, which has no menu bar.
  VoidCallback publish(Map<AppCommandId, AppCommandBinding> commands) {
    if (!MacLayout.active) return () {};
    final key = Object();
    _published[key] = commands;
    refresh();
    return () {
      if (_published.remove(key) != null) refresh();
    };
  }

  /// The binding that answers [id] now, or null: nothing on screen does, and
  /// what stands for the command shows disabled.
  AppCommandBinding? bindingOf(AppCommandId id) {
    for (final commands in _published.values.toList().reversed) {
      if (commands[id] case final binding?) return binding;
    }
    return null;
  }

  /// Runs what answers [id], if anything does and it is enabled. Asked again
  /// here, for a menu can be a moment behind the page.
  void invoke(AppCommandId id) {
    final binding = bindingOf(id);
    if (binding != null && binding.isEnabled()) binding.invoke();
  }

  /// Tells the listeners that a command may be answered, enabled or checked
  /// otherwise than before.
  ///
  /// In a microtask: pages publish and withdraw while the tree is being built
  /// and taken down, where a listener could not rebuild, and one page taking
  /// another's place is then read once, settled.
  void refresh() {
    if (MacLayout.active) scheduleMicrotask(notifyListeners);
  }
}
