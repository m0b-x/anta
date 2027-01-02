import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/optimized_folder/optimized_folder_bloc.dart';
import '../bloc/optimized_note/optimized_note_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/shell_search.dart';
import '../l10n/app_localizations.dart';
import '../models/nav_destination.dart';
import '../pages/search_results_page.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/mac_window.dart';
import '../services/shell_controller.dart';
import '../utils/second_click.dart';
import 'app_sidebar.dart';
import 'automation_id.dart';
import 'column_empty_state.dart';
import 'import_export_feedback.dart';
import 'put_away.dart';
import 'route_subscription.dart';
import 'shell_search_field.dart';
import 'toolbar_ends.dart';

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

/// The Mac's home: a sidebar and beside it one content column, or a list and
/// its detail, drawn from [controller]. A page that covers the list has the
/// place of both, with the list's pages kept beneath it
/// ([ShellController.isListCovered]).
///
/// The sidebar stands beside the content in a window wide enough for it
/// ([ShellMetrics.foldWidth]) until the user hides it. Else it is away, the
/// content has the whole window, and Show Sidebar brings it back: beside the
/// content where there is room, and over it where there is not.
///
/// The sidebar itself is one for the window's life, away or not: its scroll
/// and what its sync row has read are there when it comes back.
///
/// What is beside the sidebar is the body of one `Scaffold`, which draws
/// nothing. The `ScaffoldMessenger` shows a message in the outermost scaffold
/// of a route, so one raised through it, as two of the app's still are, stands
/// at the bottom of the content and not a copy in each column's page (D20 of
/// `docs/macos-seam.md`). `CustomSnackbar` finds its own place.
///
/// It is the home route, so that a page pushed on the root covers the sidebar
/// as it covers the browser on the phone.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, this.leadingInset});

  final ShellController controller;

  /// Where the window's own three buttons end, which a test gives; null reads
  /// [MacWindow.leadingInset].
  final ValueListenable<double>? leadingInset;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with RouteAware, SingleTickerProviderStateMixin {
  static const ValueKey<String> _contentKey = ValueKey('content');
  static const ValueKey<String> _sidebarKey = ValueKey('sidebar');
  static const ValueKey<String> _fieldKey = ValueKey('search');

  final _PageFocus _focus = _PageFocus();
  ModalRoute<dynamic>? _home;

  /// Around the sidebar, around Show Sidebar and around the search field:
  /// whether the keys are in one that is about to go. They take none
  /// themselves.
  final FocusNode _sidebarKeys = FocusNode(debugLabel: 'Sidebar');
  final FocusNode _showKeys = FocusNode(debugLabel: 'Show Sidebar');
  final FocusNode _searchKeys = FocusNode(debugLabel: 'Search field');

  late ShellSearch _search;

  /// The sidebar, from away (0) to in place (1). It slides over the content
  /// alone; beside it, it is there or not at once.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: ShellMetrics.sidebarSlide,
  );
  late final Animation<Offset> _slideOffset =
      Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _slide,
          curve: Curves.easeOut,
          // Run backwards, so flipped: it leaves slowly and then faster.
          reverseCurve: Curves.easeIn.flipped,
        ),
      );

  late bool _isWide;
  late double _width;

  /// Whether the user asked for the sidebar in a window too narrow for it.
  bool _isOver = false;

  late final List<VoidCallback> _withdrawCommands;

  bool get _isInline => _isWide && !widget.controller.isSidebarHidden.value;

  /// Where the columns begin.
  double get _contentStart => _isInline
      ? ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline
      : 0;

  @override
  void initState() {
    super.initState();
    _follow(widget.controller);
    _withdrawCommands = [
      AppCommands.instance.publish({
        AppCommandId.hideSidebar: AppCommandBinding(
          invoke: _toggleSidebar,
          isEnabled: () => widget.controller.isInFront,
          // The menu's item then reads Show Sidebar.
          isChecked: () => !_isInline && !_isOver,
        ),
        AppCommandId.searchAllNotes: AppCommandBinding(
          invoke: _searchAllNotes,
          isEnabled: () => widget.controller.isInFront,
        ),
      }),
      AppCommands.instance.publish(_noneOfTheSidebar, place: _keyedSidebar),
    ];
  }

  /// What the menu bar does to a row, for the sidebar, whose folders have none
  /// of it: with the ring on one of them the open note is not what is meant.
  static final Map<AppCommandId, AppCommandBinding> _noneOfTheSidebar = {
    for (final id in const [
      AppCommandId.rename,
      AppCommandId.moveToFolder,
      AppCommandId.setLabel,
      AppCommandId.sendCopy,
    ])
      id: AppCommandBinding(invoke: () {}, isEnabled: () => false),
  };

  /// Before every page while the keys are in the sidebar. What is picked in the
  /// list is meant from anywhere, for its number is there to be read.
  AppCommandPlace? _keyedSidebar() =>
      widget.controller.picked == null && AppCommands.hasKeys(_sidebarKeys)
      ? AppCommandPlace.keyedPage
      : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _width = MediaQuery.sizeOf(context).width;
    _isWide = _width >= ShellMetrics.foldWidth;
    _place();
    _sidebarMoved();
  }

  /// Puts the sidebar where the window's width and the user's choice have it.
  /// One that lies over the content, or is on its way out from there, is left
  /// to its slide while the window stays narrow.
  void _place() {
    if (_isWide) {
      _shut();
      _slide.value = _isInline ? 1 : 0;
    } else if (!_isOver && !_slide.isAnimating) {
      _slide.value = 0;
    }
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    _leave(oldWidget.controller);
    _follow(widget.controller);
    if (_home case final home?) widget.controller.attach(this, home);
    _place();
    _sidebarMoved();
  }

  @override
  void dispose() {
    for (final withdraw in _withdrawCommands) {
      withdraw();
    }
    _shut();
    _leave(widget.controller);
    _slide.dispose();
    _sidebarKeys.dispose();
    _showKeys.dispose();
    _searchKeys.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChoice() => setState(() {
    _place();
    _sidebarMoved();
  });

  void _showSidebar() {
    if (_isWide) {
      widget.controller.isSidebarHidden.value = false;
      return;
    }
    if (_isOver) return;
    setState(() {
      _isOver = true;
      _slide.forward();
      FocusManager.instance.addLateKeyEventHandler(_onKeyNobodyTook);
      _sidebarMoved();
    });
  }

  void _hideSidebar() => _isWide
      ? widget.controller.isSidebarHidden.value = true
      : _closeSidebar();

  void _toggleSidebar() =>
      _isInline || _isOver ? _hideSidebar() : _showSidebar();

  /// What lies over the field goes first, or its Escape would be the first.
  void _searchAllNotes() {
    _closeSidebar();
    _search.open();
  }

  /// Slides the sidebar out from over the content; the user's own choice is
  /// for a window with room and stays as it is.
  void _closeSidebar() {
    if (!_isOver) return;
    setState(() {
      _shut();
      _slide.reverse();
      _sidebarMoved();
    });
  }

  void _shut() {
    _isOver = false;
    FocusManager.instance.removeLateKeyEventHandler(_onKeyNobodyTook);
  }

  /// Ends what is picked in the list from wherever the keys are in the shell:
  /// the list's page answers this Escape itself, and the sidebar and the
  /// button in the detail are not in it. One from a sidebar over the content
  /// is the sidebar's, under which the list lies ([_onKeyNobodyTook]).
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final picked = widget.controller.picked;
    if (picked == null ||
        _isOver && _sidebarKeys.hasFocus ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    picked.onCancel();
    return KeyEventResult.handled;
  }

  /// Esc, after the page that has the keys has declined it: its search or its
  /// selection ends first. A dialog's Esc is the dialog's, and one pressed
  /// while an input method composes is the input method's, which only hears of
  /// it when nobody here has taken it.
  KeyEventResult _onKeyNobodyTook(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !widget.controller.isInFront ||
        _isComposing) {
      return KeyEventResult.ignored;
    }
    _closeSidebar();
    return KeyEventResult.handled;
  }

  bool get _isComposing {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    final composing = field?.textEditingValue.composing ?? TextRange.empty;
    return composing.isValid && !composing.isCollapsed;
  }

  /// Tells the menu, and whoever draws over the content, that the sidebar
  /// came or went. The place after the frame, for its listeners may be
  /// building in this one.
  void _sidebarMoved() {
    AppCommands.instance.refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.contentStartsAt(_contentStart);
    });
  }

  void _attach(ModalRoute<dynamic> home) {
    _home = home;
    widget.controller.attach(this, home);
  }

  @override
  void didPushNext() => widget.controller.homeCovered();

  @override
  void didPopNext() => widget.controller.homeShownAgain();

  void _onListAskedAgain() => _focus.toList(
    widget.controller,
    FocusScope.of(context, createDependency: false),
  );

  void _follow(ShellController controller) {
    AppNavigator.shell = controller;
    controller.isSidebarHidden.addListener(_onChoice);
    controller.listAskedAgain.addListener(_onListAskedAgain);
    _search = ShellSearch(
      controller,
      resultsPage: (search) => SearchResultsPage(search: search),
      openAllNotes: () => AppNavigator.toAllNotes(context),
      keysToList: _keysToList,
    );
  }

  /// With the next frame, which may be the one that uncovers the list.
  void _keysToList() {
    if (mounted) setState(() => _focus.isListOwed = true);
  }

  /// Lets go of [controller], and of its place on [AppNavigator] unless a
  /// shell mounted since has taken it.
  void _leave(ShellController controller) {
    controller.isSidebarHidden.removeListener(_onChoice);
    controller.listAskedAgain.removeListener(_onListAskedAgain);
    _search.dispose();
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
    final page = PopScope(
      canPop: false,
      child: RouteSubscription(
        observer: this,
        onRoute: _attach,
        child: _FrontWatch(
          onChanged: AppCommands.instance.refresh,
          child: Material(
            color: colors.surface,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final home = FocusScope.of(context, createDependency: false);
                _focus.follow(controller, home, _searchKeys);
                if (!_isInline && !_isOver) {
                  _focus.takeFrom(_sidebarKeys, controller, home);
                } else if (_isInline) {
                  _focus.takeFrom(_showKeys, controller, home);
                }
                final keepsList = controller
                    .stackOf(ShellColumn.list)
                    .isNotEmpty;
                final hasList = keepsList && !controller.isListCovered;
                final hasField = controller.hasSearchField;
                if (!hasField) _focus.takeFrom(_searchKeys, controller, home);
                // A traversal group each, or Tab would go from side to side
                // wherever two controls stand on one line.
                final columns = Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isInline) ...[
                          // The sidebar's place; it is drawn over it.
                          const SizedBox(width: ShellMetrics.sidebarZoneWidth),
                          hairline,
                        ],
                        Expanded(
                          // Its pages are the same ones beside the sidebar
                          // and without it.
                          key: _contentKey,
                          child: Scaffold(
                            backgroundColor: Colors.transparent,
                            // Each page answers for its own insets, as on a
                            // route.
                            resizeToAvoidBottomInset: false,
                            body: _withEnds(
                              (leading, others) => Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (keepsList)
                                    // Each page of it is put away by itself.
                                    Offstage(
                                      offstage: !hasList,
                                      child: SizedBox(
                                        width: ShellMetrics.listWidth,
                                        child: _column(
                                          ShellColumn.list,
                                          SemanticsIds.shellList,
                                          leading,
                                        ),
                                      ),
                                    ),
                                  if (hasList) hairline,
                                  Expanded(
                                    child: _column(
                                      ShellColumn.detail,
                                      hasList
                                          ? SemanticsIds.shellDetail
                                          : SemanticsIds.shellContent,
                                      hasList ? others : leading,
                                      trailing: hasField
                                          ? ShellMetrics.searchFieldGap +
                                                _searchWidth +
                                                ShellMetrics.searchFieldEnd
                                          : 0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (hasField) _searchField(),
                    if (!_isInline) ...[_showButton(context), _barrier()],
                    _sidebar(context),
                  ],
                );
                return Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  includeSemantics: false,
                  onKeyEvent: _onKey,
                  child: columns,
                );
              },
            ),
          ),
        ),
      ),
    );
    return ImportExportFeedback.ofShell(child: page);
  }

  Widget _column(
    ShellColumn column,
    String identifier,
    double leading, {
    double trailing = 0,
  }) => FocusTraversalGroup(
    child: ToolbarEnds(
      leading: leading,
      trailing: trailing,
      child: _Column(
        controller: widget.controller,
        focus: _focus,
        column: column,
        identifier: identifier,
      ),
    ),
  );

  /// As wide as the detail can spare, a point for a point: with a step in it
  /// the buttons beside it would jump while the window is dragged.
  double get _searchWidth =>
      (_width -
              _contentStart -
              ShellMetrics.listWidth -
              ShellMetrics.columnHairline -
              ShellMetrics.searchFieldRoomBeside)
          .clamp(
            ShellMetrics.searchFieldNarrowWidth,
            ShellMetrics.searchFieldWidth,
          );

  /// Of the window and of no page, wherever there is a notes list: it stays
  /// where it is, with the keys and what is written in it, whatever page comes
  /// beneath it, but for one that leaves it no room
  /// ([ShellController.hasSearchField]). What the bar there keeps for it is the
  /// detail's [ToolbarEnds.trailing].
  Widget _searchField() => PositionedDirectional(
    key: _fieldKey,
    end: ShellMetrics.searchFieldEnd,
    top: (AppBarMetrics.toolbarHeight - ShellMetrics.searchFieldHeight) / 2,
    width: _searchWidth,
    height: ShellMetrics.searchFieldHeight,
    child: Focus(
      focusNode: _searchKeys,
      canRequestFocus: false,
      skipTraversal: true,
      child: FocusTraversalGroup(
        child: ShellSearchField(
          key: ObjectKey(_search),
          search: _search,
          width: _searchWidth,
          // Of the sidebar over the content, under which the field lies.
          leavesEscape: () => _isOver,
          // To what it found. With no search on it is the window's last stop,
          // after which comes the sidebar.
          onTab: () => _search.isOn && _focus.toFirstStop(widget.controller),
        ),
      ),
    ),
  );

  /// Hands [builder] what the leading column's bar keeps clear of, and what
  /// the others' do.
  Widget _withEnds(Widget Function(double leading, double others) builder) =>
      ValueListenableBuilder<double>(
        valueListenable: _leadingInset,
        builder: (context, inset, _) =>
            builder(_isInline ? 0 : inset + ShellMetrics.sidebarShowExtent, 0),
      );

  ValueListenable<double> get _leadingInset =>
      widget.leadingInset ?? MacWindow.instance.leadingInset;

  /// Stays where it is while the sidebar lies over it, for nothing beneath is
  /// to move.
  Widget _showButton(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: _leadingInset,
    builder: (context, inset, child) => PositionedDirectional(
      start: inset + ShellMetrics.sidebarShowStart,
      top: (AppBarMetrics.toolbarHeight - ShellMetrics.toolbarButtonSize) / 2,
      child: child!,
    ),
    child: Focus(
      focusNode: _showKeys,
      canRequestFocus: false,
      skipTraversal: true,
      child: SidebarToggleButton(
        identifier: SemanticsIds.shellSidebarShow,
        tooltip: AppLocalizations.of(context)!.menuShowSidebar,
        onPressed: _showSidebar,
      ),
    ),
  );

  /// Under a sidebar over the content, and closes it. It stays until the
  /// sidebar is out: the second click of a double one would else fall on the
  /// page.
  Widget _barrier() => AnimatedBuilder(
    animation: _slide,
    builder: (context, child) =>
        _slide.isDismissed ? const SizedBox.shrink() : child!,
    child: ModalBarrier(
      onDismiss: _closeSidebar,
      barrierSemanticsDismissible: false,
    ),
  );

  /// One place in the tree for all three of the sidebar's states, or it would
  /// be built anew on the way from one to the next. Away it is not drawn, and
  /// nothing of it is clicked, focused, read out or run.
  Widget _sidebar(BuildContext context) => PositionedDirectional(
    key: _sidebarKey,
    start: 0,
    top: 0,
    bottom: 0,
    width: ShellMetrics.sidebarZoneWidth,
    child: AnimatedBuilder(
      animation: _slide,
      builder: (context, child) =>
          PutAway(isAway: _slide.isDismissed, child: child!),
      child: SlideTransition(
        position: _slideOffset,
        textDirection: Directionality.of(context),
        child: Focus(
          focusNode: _sidebarKeys,
          canRequestFocus: false,
          skipTraversal: true,
          descendantsAreFocusable: _isInline || _isOver,
          child: FocusTraversalGroup(
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppSidebar(
                  section: widget.controller.section,
                  onRoot: widget.controller.showRoot,
                  onHide: _hideSidebar,
                  onPick: _isInline ? null : _closeSidebar,
                  elevation: _isInline ? 0 : ShellMetrics.sidebarOverElevation,
                ),
                if (!_isInline) const _SidebarEdge(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The line around the sidebar's card while it lies over the content: in the
/// dark theme the two are one colour and its shadow is not seen on it.
class _SidebarEdge extends StatelessWidget {
  const _SidebarEdge();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.all(ShellMetrics.sidebarInset),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShellMetrics.sidebarRadius),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: ShellMetrics.sidebarOverEdge,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Calls [onChanged] when its route comes to the front or stops being there,
/// for a sheet, a dialog or a menu too, of which no `RouteAware` hears. A leaf
/// of its own, so that nothing else is built again for it.
class _FrontWatch extends StatefulWidget {
  const _FrontWatch({required this.onChanged, required this.child});

  final VoidCallback onChanged;
  final Widget child;

  @override
  State<_FrontWatch> createState() => _FrontWatchState();
}

class _FrontWatchState extends State<_FrontWatch> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ModalRoute.isCurrentOf(context);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One column showing the top page of [column], the others alive beneath it;
/// with none, which only the detail beside a list can be, that nothing of that
/// list is open, on the shell's own ground.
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
    final picked = column == ShellColumn.detail ? controller.picked : null;
    final isAway = column == ShellColumn.list && controller.isListCovered;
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
                // Under the toolbar's line, as an empty list beside it is
                // under its toolbar.
                if (picked != null)
                  Padding(
                    padding: EdgeInsets.only(top: AppBarMetrics.toolbarHeight),
                    child: _PickedRows(
                      count: picked.count,
                      onCancel: picked.onCancel,
                    ),
                  )
                else if (entries.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: AppBarMetrics.toolbarHeight),
                    child: _NothingOpen(section: controller.section?.kind),
                  ),
                for (final entry in entries)
                  _Seated(
                    // By entry: All notes and Recent are one widget, and a row
                    // must not hand its page's state to the next.
                    key: ObjectKey(entry),
                    seat: ColumnSeat(controller, column, entry),
                    isTop:
                        picked == null &&
                        !isAway &&
                        identical(entry, entries.last),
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

/// The detail beside a list of [section] from which nothing is open: in the
/// words of what is listed there.
class _NothingOpen extends StatelessWidget {
  const _NothingOpen({required this.section});

  /// Null for Root.
  final NavDestinationKind? section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return switch (section) {
      NavDestinationKind.charts => AutomationId(
        identifier: SemanticsIds.chartsNoneOpen,
        child: ColumnEmptyState(
          icon: Icons.show_chart_rounded,
          text: l10n.noChartOpen,
        ),
      ),
      NavDestinationKind.calendarChecks => AutomationId(
        identifier: SemanticsIds.checksNoneOpen,
        child: ColumnEmptyState(
          icon: Icons.fact_check_outlined,
          text: l10n.noCheckOpen,
        ),
      ),
      _ => ColumnEmptyState(
        icon: Icons.description_outlined,
        text: l10n.noNoteOpen,
      ),
    };
  }
}

/// How many rows of the list are picked, in place of the page beside it, which
/// is none of them, or while there are none how to pick one; and the one way
/// out of the selection that can be seen.
///
/// The glyph and the words stand where those of an empty column do
/// ([ColumnEmptyState]), for the one to turn into the other as a row is picked
/// with no note open. So the button hangs under them and is not centred with
/// them, and the words, which are larger, have a line of the other's height.
class _PickedRows extends StatelessWidget {
  const _PickedRows({required this.count, required this.onCancel});

  final int count;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(ShellMetrics.emptyPadding),
      child: Column(
        children: [
          const Spacer(),
          Icon(
            Icons.library_books_outlined,
            size: ShellMetrics.emptyGlyphSize,
            color: colors.outline,
          ),
          const SizedBox(height: ShellMetrics.emptyGap),
          Semantics(
            liveRegion: true,
            child: Text(
              count == 0 ? l10n.clickRowsToSelect : l10n.selectedCount(count),
              textAlign: TextAlign.center,
              strutStyle: StrutStyle.fromTextStyle(
                DefaultTextStyle.of(context).style,
                fontSize: RowMetrics.titleFontSize,
                forceStrutHeight: true,
              ),
              style: TextStyle(
                fontSize: AppBarMetrics.titleFontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                color: colors.onSurface,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: ShellMetrics.emptyGap),
              child: Align(
                alignment: Alignment.topCenter,
                child: AutomationId(
                  identifier: SemanticsIds.selectionCancel,
                  child: TextButton(
                    onPressed: onCancel,
                    child: Text(count == 0 ? l10n.cancel : l10n.clearSelection),
                  ),
                ),
              ),
            ),
          ),
        ],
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
class _Seated extends StatefulWidget {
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
  State<_Seated> createState() => _SeatedState();
}

class _SeatedState extends State<_Seated> {
  /// A page that has come into the column its click was made in lies under the
  /// pointer, and the rest of that run is not for it.
  ///
  /// Not so in the other column, where what was clicked is still there; nor
  /// for a page that goes, whose way back leaves the pointer on that of the
  /// page beneath: two quick clicks there are two steps; nor for one laid
  /// beneath another, the new road of a folder that was moved.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isTop) return;
      final page = context.findRenderObject()! as RenderBox;
      SecondClick.instance.spendIn(page.localToGlobal(Offset.zero) & page.size);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PutAway(
      isAway: !widget.isTop,
      child: HeroMode(
        enabled: widget.isTop,
        child: FocusScope.withExternalFocusNode(
          focusScopeNode: widget.focus,
          child: ShellSeat(
            seat: widget.seat,
            child: MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => GetIt.I<OptimizedFolderBloc>()),
                BlocProvider(create: (_) => GetIt.I<OptimizedNoteBloc>()),
              ],
              child: widget.seat.entry.page,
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
  _PageFocus() {
    FocusManager.instance.addListener(_onKeysMoved);
  }

  final Map<ColumnEntry, _PageScope> _scopes = {};

  /// The page the list column shows; null where there is no list, or it is
  /// covered.
  static ColumnEntry? _listTop(ShellController controller) =>
      controller.isListCovered
      ? null
      : controller.stackOf(ShellColumn.list).lastOrNull;

  FocusScopeNode of(ColumnEntry entry) => _scopes[entry]!;

  /// Whether the list's top page is to have the keys once it is known which
  /// one that is: a page still covered cannot take them.
  bool isListOwed = false;

  /// Asked of the manager: a scope hears that the keys came to its page or
  /// left it, and not that they went from one field there to the next.
  void _onKeysMoved() {
    final holder = FocusManager.instance.primaryFocus;
    if (holder == null) return;
    for (final scope in _scopes.values) {
      scope.keysWentTo(holder);
    }
  }

  /// Follows the columns of [controller] in the frame that draws them, before
  /// their pages are built. The page that had the keys in [home] keeps them
  /// while it is its column's top one; else the page now on top there takes
  /// them, or the list's where the column is empty or that page was opened
  /// beside the list by no column. One opened there by the list gives them to
  /// the list whoever had them (D40), unless [search] has: who types there
  /// goes on typing, whatever comes.
  void follow(
    ShellController controller,
    FocusScopeNode home,
    FocusNode search,
  ) {
    final list = controller.stackOf(ShellColumn.list);
    final detail = controller.stackOf(ShellColumn.detail);
    // Under the count of what is picked the detail's page has them as little
    // as one under another page.
    final isDetailShown = controller.picked == null;
    final listTop = _listTop(controller);
    final tops = {?listTop, if (isDetailShown) ?detail.lastOrNull};
    final placed = <_PageScope>[];
    for (final (column, entries) in [
      (ShellColumn.list, list),
      (ShellColumn.detail, detail),
    ]) {
      for (final entry in entries) {
        if (_scopes.containsKey(entry)) continue;
        placed.add(
          _scopes[entry] = _PageScope(
            controller,
            column,
            isBesideList:
                column == ShellColumn.detail &&
                list.isNotEmpty &&
                entry.openedFrom != ShellColumn.detail,
          ),
        );
      }
    }
    if (placed.isNotEmpty) {
      // Behind the frame's other callbacks: a text field asks for its
      // autofocus from one.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => scheduleMicrotask(() {
          for (final scope in placed) {
            scope.isBeingPlaced = false;
          }
        }),
      );
    }
    for (final top in tops) {
      _scopes[top]!.canRequestFocus = true;
    }
    final holder = home.focusedChild;
    if (placed.contains(_scopes[detail.lastOrNull]) &&
        detail.last.openedFrom == ShellColumn.list &&
        listTop != null &&
        !search.hasFocus) {
      toList(controller, home);
    } else if (holder is _PageScope &&
        !tops.any((top) => identical(_scopes[top], holder))) {
      final next =
          _scopes[switch (holder.column) {
            ShellColumn.list => listTop,
            ShellColumn.detail => isDetailShown ? detail.lastOrNull : null,
          }];
      // One a way back uncovers has been there before, and does take them.
      final heir = next == null || (next.isBesideList && next.isBeingPlaced)
          ? _scopes[listTop ?? detail.last]!
          : next;
      home.setFirstFocus(heir);
    }
    if (isListOwed) {
      isListOwed = false;
      toList(controller, home);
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

  /// Gives the keys to the list's top page, whose row was clicked, and there
  /// to what had them last.
  void toList(ShellController controller, FocusScopeNode home) {
    if (_scopes[_listTop(controller)] case final scope?) {
      home.setFirstFocus(scope);
    }
  }

  /// Gives the keys to the first stop of Tab in the list's top page; false
  /// where it has none.
  bool toFirstStop(ShellController controller) {
    final scope = _scopes[_listTop(controller)];
    if (scope == null) return false;
    final first = ReadingOrderTraversalPolicy().findFirstFocus(
      scope,
      ignoreCurrentFocus: true,
    );
    if (first == null || identical(first, scope)) return false;
    first.requestFocus();
    return true;
  }

  /// Hands what has the keys under [going], which this frame takes away, to
  /// the leading column's top page; left to go with it they would be nobody's.
  /// After [follow], which knows that page.
  void takeFrom(
    FocusNode going,
    ShellController controller,
    FocusScopeNode home,
  ) {
    if (!(home.focusedChild?.ancestors.contains(going) ?? false)) return;
    final leading =
        _listTop(controller) ?? controller.stackOf(ShellColumn.detail).last;
    home.setFirstFocus(_scopes[leading]!);
  }

  void dispose() {
    FocusManager.instance.removeListener(_onKeysMoved);
    for (final scope in _scopes.values) {
      scope.dispose();
    }
  }
}

/// The focus of one page, which remembers what had it while the page is
/// covered or another has the keys.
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

  /// Whether the page was opened beside the list by one of its rows, or by no
  /// column. The keys stay with the list then, or go to it from the page this
  /// one replaces.
  final bool isBesideList;

  /// Whether this is still the frame that placed the page.
  bool isBeingPlaced = true;

  bool _hadKeys = false;

  /// What asked to be focused first while the page had no claim to the keys.
  FocusNode? _first;

  /// What had the keys last. Tab over the page's edge has the framework forget
  /// it ([TraversalEdgeBehavior.parentScope]).
  FocusNode? _last;

  /// Granted in the frame that places the page to one that has the keys, or
  /// when no page has: a page opened in the other column would take them away
  /// from where the user is typing. After it as on a route, for the user has
  /// opened the field in a page already there (D41 of `docs/macos-seam.md`).
  /// Never to a covered page or under a dialog. Else kept for when the keys
  /// come.
  @override
  void autofocus(FocusNode node) {
    if (_mayTakeKeys && canRequestFocus && _controller.isInFront) {
      super.autofocus(node);
    } else {
      _first ??= node;
    }
  }

  bool get _mayTakeKeys {
    if (!isBeingPlaced) return true;
    final holder = enclosingScope?.focusedChild;
    return holder == null ? !isBesideList : identical(holder, this);
  }

  /// The keys are [node]'s now. This scope's own after a field of the page
  /// gave them up, where nothing is to be focused again.
  void keysWentTo(FocusNode node) {
    if (identical(node, this)) {
      _last = null;
    } else if (node.ancestors.contains(this)) {
      _last = node;
    }
  }

  void _onFocus() {
    final came = hasFocus && !_hadKeys;
    _hadKeys = hasFocus;
    if (!came) return;
    final first = _first;
    _first = null;
    if (!hasPrimaryFocus) return;
    if (_canTake(first)) {
      first!.requestFocus();
    } else if (_canTake(_last)) {
      _last!.requestFocus();
    } else if (_last != null) {
      // The field that had them is gone.
      FocusTraversalGroup.of(context!).findFirstFocus(this)?.requestFocus();
    }
  }

  bool _canTake(FocusNode? node) =>
      node != null &&
      node.canRequestFocus &&
      (node.context?.mounted ?? false) &&
      node.ancestors.contains(this);
}
