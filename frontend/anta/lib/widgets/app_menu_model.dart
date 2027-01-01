import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../services/app_commands.dart';
import 'app_places.dart';

typedef MenuTitle = String Function(AppLocalizations l10n);

/// One line of a menu.
sealed class AppMenuItem {
  const AppMenuItem({this.shortcut});

  /// A system item's is the xib's own, named here so that no other item takes
  /// it.
  final SingleActivator? shortcut;
}

/// A command of the app's, answered by whoever publishes [id] and disabled
/// while nobody does.
final class AppMenuCommand extends AppMenuItem {
  const AppMenuCommand(
    this.id,
    this.title, {
    super.shortcut,
    this.checkedTitle,
  });

  final AppCommandId id;
  final MenuTitle title;

  /// What it reads instead of [title] while its binding is checked, for one
  /// that says what it will do: Hide, then Show. It never shows a check.
  final MenuTitle? checkedTitle;
}

/// A submenu whose lines are the children of [id]'s binding.
final class AppMenuSubmenu extends AppMenuItem {
  const AppMenuSubmenu(this.id, this.title);

  final AppCommandId id;
  final MenuTitle title;
}

/// An item the system answers itself, always enabled.
final class AppMenuSystemItem extends AppMenuItem {
  const AppMenuSystemItem(
    this.type, {
    required this.selector,
    required this.title,
    this.fullScreenTitle,
    super.shortcut,
  });

  final PlatformProvidedMenuItemType type;

  /// AppKit's name for what the item does, by which the window finds it.
  final String selector;

  final MenuTitle title;

  /// What the window calls it while it is in full screen, where that differs.
  final MenuTitle? fullScreenTitle;
}

/// One menu of the bar: [groups] are drawn with a separator between them.
final class AppMenu {
  const AppMenu(this.title, this.groups);

  final MenuTitle title;
  final List<List<AppMenuItem>> groups;
}

/// The Mac's menu bar, item for item §4.5 of `docs/macos-seam.md`. Nothing is
/// ever added or hidden by what is on screen: a command nobody answers is
/// disabled, so that every menu reads the same everywhere.
final List<AppMenu> appMenus = [
  // Its title is the app's name whatever is said here: AppKit's rule.
  AppMenu((l10n) => l10n.appTitle, [
    [AppMenuCommand(AppCommandId.about, (l10n) => l10n.menuAboutAnta)],
    [
      AppMenuCommand(
        AppCommandId.settings,
        (l10n) => l10n.menuSettings,
        shortcut: _command(LogicalKeyboardKey.comma),
      ),
    ],
    [
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.hide,
        selector: 'hide:',
        title: (l10n) => l10n.menuHideAnta,
        shortcut: _command(LogicalKeyboardKey.keyH),
      ),
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.hideOtherApplications,
        selector: 'hideOtherApplications:',
        title: (l10n) => l10n.menuHideOthers,
        shortcut: _command(LogicalKeyboardKey.keyH, alt: true),
      ),
    ],
    [
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.quit,
        selector: 'terminate:',
        title: (l10n) => l10n.menuQuitAnta,
        shortcut: _command(LogicalKeyboardKey.keyQ),
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuFile, [
    [
      AppMenuCommand(
        AppCommandId.newNote,
        (l10n) => l10n.menuNewNote,
        shortcut: _command(LogicalKeyboardKey.keyN),
      ),
      AppMenuCommand(
        AppCommandId.newFolder,
        (l10n) => l10n.menuNewFolder,
        shortcut: _command(LogicalKeyboardKey.keyN, shift: true),
      ),
      AppMenuCommand(
        AppCommandId.newEvent,
        (l10n) => l10n.menuNewEvent,
        shortcut: _command(LogicalKeyboardKey.keyN, alt: true),
      ),
      AppMenuSubmenu(
        AppCommandId.newEventFromTemplate,
        (l10n) => l10n.menuNewEventFromTemplate,
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.closeWindow,
        (l10n) => l10n.menuCloseWindow,
        shortcut: _command(LogicalKeyboardKey.keyW),
      ),
      AppMenuCommand(
        AppCommandId.save,
        (l10n) => l10n.menuSave,
        shortcut: _command(LogicalKeyboardKey.keyS),
      ),
    ],
    [
      AppMenuCommand(AppCommandId.rename, (l10n) => l10n.menuRename),
      AppMenuCommand(
        AppCommandId.moveToFolder,
        (l10n) => l10n.menuMoveToFolder,
      ),
      AppMenuSubmenu(AppCommandId.setLabel, (l10n) => l10n.menuLabel),
    ],
    [
      AppMenuCommand(AppCommandId.importFile, (l10n) => l10n.menuImport),
      AppMenuCommand(AppCommandId.sendCopy, (l10n) => l10n.menuSendCopy),
      AppMenuCommand(
        AppCommandId.exportEvents,
        (l10n) => l10n.menuExportEvents,
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuEdit, [
    [
      AppMenuCommand(
        AppCommandId.undo,
        (l10n) => l10n.menuUndo,
        shortcut: _command(LogicalKeyboardKey.keyZ),
      ),
      AppMenuCommand(
        AppCommandId.redo,
        (l10n) => l10n.menuRedo,
        shortcut: _command(LogicalKeyboardKey.keyZ, shift: true),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.cut,
        (l10n) => l10n.menuCut,
        shortcut: _command(LogicalKeyboardKey.keyX),
      ),
      AppMenuCommand(
        AppCommandId.copy,
        (l10n) => l10n.menuCopy,
        shortcut: _command(LogicalKeyboardKey.keyC),
      ),
      AppMenuCommand(
        AppCommandId.paste,
        (l10n) => l10n.menuPaste,
        shortcut: _command(LogicalKeyboardKey.keyV),
      ),
      AppMenuCommand(
        AppCommandId.delete,
        (l10n) => l10n.menuDelete,
        shortcut: _command(LogicalKeyboardKey.backspace),
      ),
      AppMenuCommand(
        AppCommandId.selectAll,
        (l10n) => l10n.menuSelectAll,
        shortcut: _command(LogicalKeyboardKey.keyA),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.searchAllNotes,
        (l10n) => l10n.menuSearchAllNotes,
        shortcut: _command(LogicalKeyboardKey.keyF, alt: true),
      ),
      AppMenuCommand(
        AppCommandId.findInNote,
        (l10n) => l10n.menuFindInNote,
        shortcut: _command(LogicalKeyboardKey.keyF),
      ),
      AppMenuCommand(
        AppCommandId.findAndReplace,
        (l10n) => l10n.menuFindAndReplace,
      ),
      AppMenuCommand(
        AppCommandId.findNext,
        (l10n) => l10n.menuFindNext,
        shortcut: _command(LogicalKeyboardKey.keyG),
      ),
      AppMenuCommand(
        AppCommandId.findPrevious,
        (l10n) => l10n.menuFindPrevious,
        shortcut: _command(LogicalKeyboardKey.keyG, shift: true),
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuFormat, [
    [
      AppMenuCommand(
        AppCommandId.bold,
        (l10n) => l10n.menuBold,
        shortcut: _command(LogicalKeyboardKey.keyB),
      ),
      AppMenuCommand(
        AppCommandId.italic,
        (l10n) => l10n.menuItalic,
        shortcut: _command(LogicalKeyboardKey.keyI),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.checkbox,
        (l10n) => l10n.menuCheckbox,
        shortcut: _command(LogicalKeyboardKey.keyL, shift: true),
      ),
      AppMenuCommand(
        AppCommandId.bulletedList,
        (l10n) => l10n.menuBulletedList,
        shortcut: _command(LogicalKeyboardKey.digit7, shift: true),
      ),
      AppMenuCommand(
        AppCommandId.numberedList,
        (l10n) => l10n.menuNumberedList,
        shortcut: _command(LogicalKeyboardKey.digit9, shift: true),
      ),
    ],
    [
      AppMenuSubmenu(
        AppCommandId.yourShortcuts,
        (l10n) => l10n.menuYourShortcuts,
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuView, [
    [
      AppMenuCommand(
        AppCommandId.hideSidebar,
        (l10n) => l10n.menuHideSidebar,
        checkedTitle: (l10n) => l10n.menuShowSidebar,
        shortcut: _command(LogicalKeyboardKey.keyS, control: true),
      ),
      AppMenuCommand(
        AppCommandId.hideDayColumn,
        (l10n) => l10n.menuHideDayColumn,
        checkedTitle: (l10n) => l10n.menuShowDayColumn,
        shortcut: _command(LogicalKeyboardKey.keyI, alt: true),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.showMonth,
        (l10n) => l10n.calendarFormatMonth,
        shortcut: _command(LogicalKeyboardKey.digit1),
      ),
      AppMenuCommand(
        AppCommandId.showTwoWeeks,
        (l10n) => l10n.menuTwoWeeks,
        shortcut: _command(LogicalKeyboardKey.digit2),
      ),
      AppMenuCommand(
        AppCommandId.showWeek,
        (l10n) => l10n.calendarFormatWeek,
        shortcut: _command(LogicalKeyboardKey.digit3),
      ),
    ],
    [
      AppMenuSubmenu(AppCommandId.sortNotes, (l10n) => l10n.menuSortNotesBy),
      AppMenuSubmenu(
        AppCommandId.sortFolders,
        (l10n) => l10n.menuSortFoldersBy,
      ),
      AppMenuCommand(
        AppCommandId.refreshList,
        (l10n) => l10n.menuRefresh,
        shortcut: _command(LogicalKeyboardKey.keyR),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.previewNote,
        (l10n) => l10n.menuPreviewNote,
        shortcut: _command(LogicalKeyboardKey.keyP, shift: true),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.zoomIn,
        (l10n) => l10n.menuZoomIn,
        shortcut: _command(LogicalKeyboardKey.add),
      ),
      AppMenuCommand(
        AppCommandId.zoomOut,
        (l10n) => l10n.menuZoomOut,
        shortcut: _command(LogicalKeyboardKey.minus),
      ),
      AppMenuCommand(
        AppCommandId.actualSize,
        (l10n) => l10n.menuActualSize,
        shortcut: _command(LogicalKeyboardKey.digit0),
      ),
    ],
    [
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.toggleFullScreen,
        selector: 'toggleFullScreen:',
        title: (l10n) => l10n.menuEnterFullScreen,
        fullScreenTitle: (l10n) => l10n.menuExitFullScreen,
        shortcut: _command(LogicalKeyboardKey.keyF, control: true),
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuGo, [
    [
      AppMenuCommand(
        AppCommandId.goBack,
        (l10n) => l10n.back,
        shortcut: _command(LogicalKeyboardKey.bracketLeft),
      ),
      AppMenuCommand(
        AppCommandId.goForward,
        (l10n) => l10n.menuForward,
        shortcut: _command(LogicalKeyboardKey.bracketRight),
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.goToToday,
        (l10n) => l10n.today,
        shortcut: _command(LogicalKeyboardKey.keyT),
      ),
      AppMenuCommand(
        AppCommandId.goToPrevious,
        (l10n) => l10n.menuPrevious,
        shortcut: _command(LogicalKeyboardKey.arrowLeft),
      ),
      AppMenuCommand(
        AppCommandId.goToNext,
        (l10n) => l10n.menuNext,
        shortcut: _command(LogicalKeyboardKey.arrowRight),
      ),
      AppMenuCommand(
        AppCommandId.goToDate,
        (l10n) => l10n.menuGoToDate,
        shortcut: _command(LogicalKeyboardKey.keyT, shift: true),
      ),
    ],
    for (final group in AppPlaceGroup.values)
      [
        for (final place in AppPlace.values)
          if (place.group == group)
            AppMenuCommand(
              commandTo(place),
              // A menu capitalizes its English, the sidebar's row does not.
              place == AppPlace.allNotes
                  ? (l10n) => l10n.menuAllNotes
                  : place.title,
            ),
      ],
  ]),
  AppMenu((l10n) => l10n.menuWindow, [
    [
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.minimizeWindow,
        selector: 'performMiniaturize:',
        title: (l10n) => l10n.menuMinimize,
        shortcut: _command(LogicalKeyboardKey.keyM),
      ),
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.zoomWindow,
        selector: 'performZoom:',
        title: (l10n) => l10n.menuZoomWindow,
      ),
    ],
    [
      AppMenuCommand(
        AppCommandId.showWindow,
        (l10n) => l10n.appTitle,
      ),
    ],
    [
      AppMenuSystemItem(
        PlatformProvidedMenuItemType.arrangeWindowsInFront,
        selector: 'arrangeInFront:',
        title: (l10n) => l10n.menuBringAllToFront,
      ),
    ],
  ]),
  AppMenu((l10n) => l10n.menuHelp, [
    [AppMenuCommand(AppCommandId.howToUse, (l10n) => l10n.howToUseAnta)],
  ]),
];

/// The command that opens [place].
AppCommandId commandTo(AppPlace place) => switch (place) {
  AppPlace.calendar => AppCommandId.goToCalendar,
  AppPlace.overview => AppCommandId.goToOverview,
  AppPlace.report => AppCommandId.goToReport,
  AppPlace.checks => AppCommandId.goToChecks,
  AppPlace.categories => AppCommandId.goToCategories,
  AppPlace.alerts => AppCommandId.goToAlerts,
  AppPlace.allNotes => AppCommandId.goToAllNotes,
  AppPlace.recent => AppCommandId.goToRecent,
  AppPlace.counters => AppCommandId.goToCounters,
  AppPlace.charts => AppCommandId.goToCharts,
};

SingleActivator _command(
  LogicalKeyboardKey key, {
  bool shift = false,
  bool alt = false,
  bool control = false,
}) =>
    SingleActivator(key, meta: true, shift: shift, alt: alt, control: control);
