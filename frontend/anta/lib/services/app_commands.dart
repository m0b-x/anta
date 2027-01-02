import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import 'app_navigator.dart';
import 'page_seat.dart';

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
  newCheck,
  closeWindow,
  save,
  rename,
  moveToFolder,

  /// A submenu: its binding lists the labels.
  setLabel,
  importFile,
  sendCopy,
  exportEvents,
  undo,
  redo,
  cut,
  copy,
  paste,
  delete,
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

  /// Two submenus: their bindings list the orders.
  sortNotes,
  sortFolders,
  refreshList,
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
/// a template's name or a shortcut's, or the name of an order or a colour.
typedef AppCommandChild = ({String label, VoidCallback invoke});

/// What a surface shows for a command at the moment it is drawn.
typedef AppCommandState = ({
  bool isEnabled,
  bool isChecked,
  List<AppCommandChild> children,
  int? checkedChild,
});

/// What a command is called in the menu bar.
typedef MenuTitle = String Function(AppLocalizations l10n);

/// What a page answers a command with: the same for a menu, a toolbar button
/// and a context menu's row.
@immutable
class AppCommandBinding {
  const AppCommandBinding({
    required this.invoke,
    this.isEnabled = _always,
    this.isChecked = _never,
    this.worksInPopups = false,
    this.title,
    this.checkedTitle,
  }) : assert(title != null || checkedTitle == null),
       children = null,
       checkedChild = null;

  /// The binding of a submenu. It is not invoked itself, its [children] are,
  /// and with none it shows disabled.
  const AppCommandBinding.submenu({
    required ValueGetter<List<AppCommandChild>> this.children,
    this.checkedChild,
    this.isEnabled = _always,
  }) : invoke = _nothing,
       isChecked = _never,
       worksInPopups = false,
       title = null,
       checkedTitle = null;

  /// [binding] while a popup is over what it acts on: it still says what it is
  /// called and whether it is checked, which may be its very title.
  AppCommandBinding._behindPopup(AppCommandBinding binding)
    : invoke = _nothing,
      isEnabled = _never,
      isChecked = binding.isChecked,
      worksInPopups = false,
      title = binding.title,
      checkedTitle = binding.checkedTitle,
      children = null,
      checkedChild = null;

  final VoidCallback invoke;

  /// Read whenever a surface draws the command and again when it is chosen, so
  /// it must be cheap; a change of its answer is told by [AppCommands.refresh].
  /// Whether a field has the keys is [AppCommands.hasKeys]'s to say.
  final ValueGetter<bool> isEnabled;

  /// As [isEnabled].
  final ValueGetter<bool> isChecked;

  /// Whether an answer of the app's own, no page's, stays usable under a
  /// panel, a dialog or a menu, where every other is disabled as under a modal
  /// sheet in any Mac app. What a popup publishes itself needs no such word.
  final bool worksInPopups;

  /// What the menu's item reads while this answers it, in place of its own
  /// two titles: one item and its key stand for what the page shown has there,
  /// ⌘1 for Month on the Calendar and for Year on the Overview. Without a
  /// [checkedTitle] it has the tick while it is checked. Null leaves the item
  /// as it is called (`AppMenuCommand`).
  final MenuTitle? title;
  final MenuTitle? checkedTitle;

  final ValueGetter<List<AppCommandChild>>? children;

  /// Which of [children] is the one in use, by its place among them; null, or
  /// answering null, where none is.
  final ValueGetter<int?>? checkedChild;

  /// Everything above, asked once. A getter that throws is reported and costs
  /// this command alone, which shows disabled: the menu bar reads every page's
  /// in one build.
  AppCommandState read() {
    try {
      final enabled = isEnabled();
      final lines = enabled ? children?.call() : null;
      return (
        isEnabled: enabled && (children == null || lines!.isNotEmpty),
        isChecked: isChecked(),
        children: lines ?? const [],
        checkedChild: enabled ? checkedChild?.call() : null,
      );
    } catch (e, st) {
      _report(e, st, 'while asking a command for its state');
      return (
        isEnabled: false,
        isChecked: false,
        children: const [],
        checkedChild: null,
      );
    }
  }

  static bool _always() => true;
  static bool _never() => false;
  static void _nothing() {}
}

/// Reports what a page threw while it was asked. It costs that answer alone:
/// one read serves every page, and a menu bar it broke off would stay as it
/// was.
void _report(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'anta commands',
        context: ErrorDescription(doing),
      ),
    );

/// Where what is published stands at the moment it is read. Of several that
/// answer one command the first here does (D34 of `docs/macos-seam.md`).
enum AppCommandPlace {
  /// In the popup on top, which leaves nothing to the pages beneath.
  popup,

  /// On the page shown that has the keys.
  keyedPage,

  /// On the page the list column shows.
  listPage,

  /// On the page the detail column shows, or one over the whole window.
  detailPage,

  /// On no page: the shell's own.
  noPage,
}

/// The commands the pages answer, by id: the one place the menu bar and
/// whatever else stands outside a page call them through, since the handlers
/// are private to each page's `State`. A page's own toolbar button calls the
/// page's handler: [invoke] asks who answers, and that may be the page in the
/// other column.
///
/// A page publishes from its mount to its dispose, through `AppCommandScope`,
/// and is asked where it stands each time the registry is read: no route tells
/// a page of everything that can cover it. The first that publishes an id
/// answers it, enabled or not, for a command disabled on the page with the
/// keys must not run on the one beside it.
///
/// Outside GetIt, like `MacWindow`: it holds no database reference, and a
/// toolbar has to be able to read it wherever it is built.
class AppCommands extends ChangeNotifier {
  AppCommands();

  /// The app-wide instance.
  static final AppCommands instance = AppCommands();

  /// Oldest first.
  final List<_Publication> _published = [];
  Map<AppCommandId, AppCommandBinding> _base = const {};

  /// Where the microtask runs that will tell the listeners, while one is on
  /// its way. The zone and not a flag, for a microtask is only as good as its
  /// zone: one that is given up with its queue, as a widget test's is, would
  /// leave a flag up and nobody told again.
  Zone? _tellingIn;

  /// Answers [commands] until the returned function is called, which is safe
  /// to call twice. The map is read live: its owner may change it and call
  /// [refresh].
  ///
  /// [place] is asked at each read, null while the page is not shown. Without
  /// it the caller is no page: always there, and behind every page.
  ///
  /// Nothing is published off the Mac's layout, which has no menu bar.
  VoidCallback publish(
    Map<AppCommandId, AppCommandBinding> commands, {
    ValueGetter<AppCommandPlace?> place = _noPage,
  }) {
    if (!MacLayout.active) return () {};
    final publication = _Publication(commands, place);
    _published.add(publication);
    refresh();
    return () {
      if (_published.remove(publication)) refresh();
    };
  }

  /// Answers [commands] wherever nothing published does, until the returned
  /// function is called: what the app itself does from anywhere. The newest
  /// base replaces the one before.
  VoidCallback publishBase(Map<AppCommandId, AppCommandBinding> commands) {
    if (!MacLayout.active) return () {};
    _base = commands;
    refresh();
    return () {
      if (!identical(_base, commands)) return;
      _base = const {};
      refresh();
    };
  }

  /// What answers each command now; one that is not in it is disabled. For a
  /// surface that draws many: who is shown and what is over it is found out
  /// once.
  Map<AppCommandId, AppCommandBinding> read() {
    if (!MacLayout.active) return const {};
    final underPopup = AppNavigator.routeObserver.mountedRoutes.any(
      (route) => route is PopupRoute && route.isCurrent,
    );
    final standing = {
      for (final place in AppCommandPlace.values)
        place: <Map<AppCommandId, AppCommandBinding>>[],
    };
    for (final publication in _published) {
      try {
        standing[publication.place()]?.add(publication.commands);
      } catch (e, st) {
        _report(e, st, 'while asking a page where it stands');
      }
    }
    final answers = <AppCommandId, AppCommandBinding>{};
    void answerApp(AppCommandId id, AppCommandBinding binding) =>
        answers[id] = !underPopup || binding.worksInPopups
        ? binding
        : AppCommandBinding._behindPopup(binding);
    void answerPage(AppCommandId id, AppCommandBinding binding) {
      if (!underPopup) {
        answers[id] = binding;
      } else if (!(answers[id]?.worksInPopups ?? false)) {
        answers[id] = AppCommandBinding._behindPopup(binding);
      }
    }

    // From behind to the front, each over the ones before it.
    _base.forEach(answerApp);
    for (final commands in standing[AppCommandPlace.noPage]!) {
      commands.forEach(answerApp);
    }
    for (final place in const [
      AppCommandPlace.detailPage,
      AppCommandPlace.listPage,
      AppCommandPlace.keyedPage,
    ]) {
      for (final commands in standing[place]!) {
        commands.forEach(answerPage);
      }
    }
    if (underPopup) standing[AppCommandPlace.popup]!.forEach(answers.addAll);
    try {
      answers.addAll(_focusedAnswers(underPopup: underPopup));
    } catch (e, st) {
      _report(e, st, 'while asking the widget with the keys');
    }
    return answers;
  }

  /// The binding that answers [id] now, or null: nothing does, and what stands
  /// for the command shows disabled.
  AppCommandBinding? bindingOf(AppCommandId id) => read()[id];

  /// Runs what answers [id], if anything does and it is enabled. For the menu
  /// and for callers outside a page.
  void invoke(AppCommandId id) {
    final binding = bindingOf(id);
    if (binding != null && binding.read().isEnabled) binding.invoke();
  }

  /// Tells the listeners that a command may be answered, enabled or checked
  /// otherwise than before.
  ///
  /// Once for all that ask in one go, in a microtask: pages publish and
  /// withdraw while the tree is being built and taken down, where a listener
  /// could not rebuild, and one page taking another's place, or the keys going
  /// from field to field, is then read once, settled.
  void refresh() {
    final zone = Zone.current;
    if (identical(_tellingIn, zone) || !MacLayout.active) return;
    _tellingIn = zone;
    scheduleMicrotask(() {
      if (identical(_tellingIn, zone)) _tellingIn = null;
      notifyListeners();
    });
  }

  static AppCommandPlace _noPage() => AppCommandPlace.noPage;

  /// Edit's six by the intent a text field or a selectable text answers each
  /// with.
  static const Map<AppCommandId, Intent> _textIntents = {
    AppCommandId.undo: UndoTextIntent(SelectionChangedCause.keyboard),
    AppCommandId.redo: RedoTextIntent(SelectionChangedCause.keyboard),
    AppCommandId.cut: CopySelectionTextIntent.cut(
      SelectionChangedCause.keyboard,
    ),
    AppCommandId.copy: CopySelectionTextIntent.copy,
    AppCommandId.paste: PasteTextIntent(SelectionChangedCause.keyboard),
    AppCommandId.selectAll: SelectAllTextIntent(SelectionChangedCause.keyboard),
  };

  /// Whether [node] or something in it has the keys, or had them last while
  /// the window is closed or in the Dock. What a page whose command needs them
  /// asks in its `isEnabled`: [FocusNode.hasFocus] is false there, and the
  /// menu that brings the window back would hold the command disabled.
  static bool hasKeys(FocusNode node) {
    final holder = _keyHolder;
    return holder != null &&
        (identical(holder, node) || holder.ancestors.contains(node));
  }

  /// What has the keys. Of a hidden app Flutter keeps them in the root scope
  /// until it is back, and each scope below still knows what it held.
  static FocusNode? get _keyHolder {
    final manager = FocusManager.instance;
    var holder = manager.primaryFocus;
    if (!identical(holder, manager.rootScope)) return holder;
    while (holder is FocusScopeNode && holder.focusedChild != null) {
      holder = holder.focusedChild;
    }
    return holder;
  }

  /// What the text widget with the keys answers itself, before any page (D35):
  /// all six, disabled where it cannot do it (D38). Flutter hands it the key
  /// before the menu sees one, so the menu's own road has to end there too,
  /// and one left out would run on the page while its key does nothing.
  static Map<AppCommandId, AppCommandBinding> _focusedAnswers({
    required bool underPopup,
  }) {
    final focused = _keyHolder?.context;
    if (focused == null || !focused.mounted) return const {};
    if (underPopup && !_isInTopPopup(focused)) return const {};
    final field = focused.findAncestorWidgetOfExactType<EditableText>();
    final isText =
        field != null ||
        _textIntents.values.any(
          (intent) =>
              Actions.maybeFind<Intent>(focused, intent: intent) != null,
        );
    if (!isText) return const {};
    // Each has an action that does nothing here, or, for a cut in a selectable
    // text, copies.
    final beyondIt = {
      if (field == null || field.readOnly) AppCommandId.cut,
      if (field != null && field.readOnly) ...const [
        AppCommandId.paste,
        AppCommandId.undo,
        AppCommandId.redo,
      ],
    };
    return {
      for (final MapEntry(key: id, value: intent) in _textIntents.entries)
        id: AppCommandBinding(
          invoke: () {
            if (focused.mounted) Actions.maybeInvoke(focused, intent);
          },
          isEnabled: () =>
              !beyondIt.contains(id) &&
              focused.mounted &&
              _answers(focused, intent),
        ),
    };
  }

  /// A menu that takes no keys leaves them with the field beneath it.
  static bool _isInTopPopup(BuildContext focused) =>
      switch (PageSeat.of(focused)) {
        RouteSeat(:final route) => route is PopupRoute && route.isCurrent,
        _ => false,
      };

  static bool _answers(BuildContext focused, Intent intent) =>
      switch (Actions.maybeFind<Intent>(focused, intent: intent)) {
        null => false,
        final ContextAction<Intent> action => action.isEnabled(intent, focused),
        final action => action.isEnabled(intent),
      };
}

class _Publication {
  _Publication(this.commands, this.place);

  final Map<AppCommandId, AppCommandBinding> commands;
  final ValueGetter<AppCommandPlace?> place;
}
