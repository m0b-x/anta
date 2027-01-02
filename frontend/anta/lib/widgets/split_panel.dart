import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/nav_destination.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/page_seat.dart';
import '../services/shell_controller.dart';
import '../utils/second_click.dart';
import '../utils/settings_search.dart';
import 'app_bar_heading.dart';
import 'column_empty_state.dart';
import 'form_rows.dart';
import 'put_away.dart';
import 'route_subscription.dart';
import 'settings_search_field.dart';
import 'shell_back_button.dart';
import 'toolbar_ends.dart';

/// One row of a [SplitPanel]'s column: a page of the pane, or something else
/// that the panel offers beside its pages.
class SplitPanelRow {
  const SplitPanelRow.page({
    required this.identifier,
    required this.icon,
    required this.label,
    required NavDestination this.place,
    required ValueGetter<Widget> this.page,
    this.caption,
    this.keywords = const [],
  }) : onOpen = null;

  /// A row that opens [onOpen] over the panel, and is never the selected one.
  const SplitPanelRow.opens({
    required this.identifier,
    required this.icon,
    required this.label,
    required ValueChanged<BuildContext> this.onOpen,
    this.caption,
    this.keywords = const [],
  }) : place = null,
       page = null;

  final String identifier;
  final IconData icon;
  final String label;
  final NavDestination? place;
  final ValueGetter<Widget>? page;
  final ValueChanged<BuildContext>? onOpen;

  /// What a search finds the row by beside its [label]. The column draws
  /// neither.
  final String? caption;
  final List<String> keywords;
}

/// Rows of the column under one label; null for a column that is one group.
typedef SplitPanelGroup = ({String? label, List<SplitPanelRow> rows});

/// The search field over the column.
typedef SplitPanelSearch = ({String hint, String identifier});

/// What a search shows in place of the pane's pages ([SplitPanelRoute.found]).
typedef SplitPanelFound = Widget Function(SettingsQuery query);

/// The Mac's panel of pages over the window: a column of rows at the left, and
/// beside it a pane that shows the chosen page, with a page opened from there
/// one level deeper over it.
///
/// A page route that is not opaque and carries no stamp (G21 of
/// `docs/macos-settings.md`): the pages beneath stay in sight and hear through
/// the route observer that they are covered and shown again, which a popup
/// would not have told them, and no launch finds the panel again.
///
/// The pane has no navigator of its own (G20). Its pages sit in a second
/// [ShellController], so `Navigator.of` from one of them is the window's, where
/// its dialogs, its sheets and its loading rings are.
abstract class SplitPanelRoute extends PageRoute<void> {
  SplitPanelRoute({
    required List<({Widget page, NavDestination destination})> road,
    required Map<Enum, PlaceRule> places,
  }) : pages = ShellController.panel(road: road, places: places);

  /// What the pane shows.
  final ShellController pages;

  /// The `SemanticsIds` entry of the panel.
  String get identifier;

  String title(AppLocalizations l10n);

  /// The column, built again whenever [rowsChange] tells.
  List<SplitPanelGroup> groups(AppLocalizations l10n);

  Listenable get rowsChange;

  /// A line under the rows, for what is so of all of them; null for none.
  String? note(AppLocalizations l10n) => null;

  /// The panel's height where the window has the room for it.
  double get height => ShellMetrics.settingsPanelHeight;

  /// The field whose words say which rows the column lists, and narrow the
  /// pages of the pane that read them ([PaneSearch]); null for a panel without
  /// one.
  SplitPanelSearch? search(AppLocalizations l10n) => null;

  /// Draws what the words find where that is more than rows of the column: it
  /// takes the pane, over pages that are kept as they are, and the column keeps
  /// its rows with none of them selected. Whatever is picked then, there or
  /// here, ends the search. Null where the column lists the rows found.
  SplitPanelFound? get found => null;

  /// Whether the pages have all said that they may go.
  bool _mayGo = false;

  /// Whether a pop was refused in this turn ([didPop]).
  bool _hasRefused = false;

  /// Whether another panel lay beneath as this one came, which stays there as
  /// long as this does and has dimmed the window already.
  bool _isOverPanel = false;

  /// Pushes the panel; completes once it has left.
  Future<void> open(NavigatorState navigator) {
    _isOverPanel = AppNavigator.routeObserver.pageRoutes.any(
      (route) =>
          route is SplitPanelRoute &&
          route.isActive &&
          identical(route.navigator, navigator),
    );
    final closed = navigator.push<void>(this);
    pages.attach(this, this);
    return closed;
  }

  /// Every road out that the user takes ends here: ✕, Esc and a click outside.
  void close() => unawaited(
    pages.leaveAll(() {
      _mayGo = true;
      navigator?.pop();
    }),
  );

  /// For a road to a page beneath, which takes the panel's route away itself:
  /// to be called in the turn [pages] have said that they may go
  /// ([ShellController.leaveAll]), before it does.
  void letGo() {
    _mayGo = true;
    pages.end();
  }

  @override
  bool get opaque => false;

  @override
  bool get maintainState => true;

  @override
  bool get barrierDismissible => true;

  /// One dim behind however many panels: a second would darken the window, and
  /// the panel it lies over, once more.
  @override
  Color? get barrierColor => _isOverPanel
      ? null
      : Colors.black.withValues(alpha: ShellMetrics.panelScrimOpacity);

  @override
  String get barrierLabel =>
      MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel;

  @override
  Duration get transitionDuration => ShellMetrics.panelFade;

  /// Never let go of by itself, so that Esc and the click outside, which ask
  /// for a way back of the navigator, come to [onPopInvokedWithResult].
  @override
  RoutePopDisposition get popDisposition =>
      _mayGo ? super.popDisposition : RoutePopDisposition.doNotPop;

  /// Not told to the `PopScope`s of the pages, which hang on this route all
  /// together and cannot say whose they are: a page is asked by its guard.
  @override
  void onPopInvokedWithResult(bool didPop, void result) {
    if (didPop) {
      super.onPopInvokedWithResult(didPop, result);
    } else {
      close();
    }
  }

  /// Refuses a pop nobody asked the pages about, as the shell's home does
  /// (`ShellHomeRoute`): one too many, by a sheet on its way out, would take
  /// what is typed in the pane with it.
  ///
  /// The first in a turn, that is. A second is a `popUntil` to a route beneath,
  /// which would ask for ever and hang the window: it is let through, the panel
  /// going with it, and reported in debug, where whoever made it has to ask the
  /// pages first, as `AppNavigator` does (`navigator_callers_test.dart`).
  @override
  bool didPop(void result) {
    if (!_mayGo) {
      if (!_hasRefused) {
        _hasRefused = true;
        scheduleMicrotask(() => _hasRefused = false);
        debugPrint('[SplitPanelRoute] refused a pop\n${StackTrace.current}');
        return false;
      }
      assert(() {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: AssertionError(
              'A panel is popped once in a turn at most without its pages '
              'being asked: a popUntil to a route beneath it has to ask them '
              'first (ShellController.leaveAll).',
            ),
            stack: StackTrace.current,
            library: 'anta shell',
          ),
        );
        return true;
      }());
    }
    final isGone = super.didPop(result);
    if (isGone) pages.end();
    return isGone;
  }

  @override
  void dispose() {
    pages
      ..end()
      ..detach(this)
      ..dispose();
    super.dispose();
  }

  /// As a panel's (`FormPanelRoute`), by the same name.
  @override
  Widget buildModalBarrier() => BlockSemantics(
    child: Semantics(
      identifier: SemanticsIds.panelBarrier,
      child: super.buildModalBarrier(),
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => SplitPanel(route: this);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// The frame of a [SplitPanelRoute]: the header with ✕ and the panel's name,
/// the column and the pane.
class SplitPanel extends StatefulWidget {
  const SplitPanel({super.key, required this.route});

  final SplitPanelRoute route;

  /// Whether [context] is in the pane of one.
  static bool isAround(BuildContext context) =>
      MacLayout.active &&
      context.findAncestorStateOfType<_SplitPanelState>() != null;

  @override
  State<SplitPanel> createState() => _SplitPanelState();
}

class _SplitPanelState extends State<SplitPanel> with RouteAware {
  ShellController get _controller => widget.route.pages;

  /// The column's rows as one stop, and around the pane's pages.
  final FocusNode _columnKeys = FocusNode(debugLabel: 'Panel column');
  final FocusNode _paneKeys = FocusNode(debugLabel: 'Panel pane');

  final TextEditingController _searchText = TextEditingController();
  final FocusNode _searchKeys = FocusNode(debugLabel: 'Panel search');
  final ValueNotifier<SettingsQuery> _query = ValueNotifier(
    SettingsQuery.empty,
  );
  final PaneRows _paneRows = PaneRows();

  /// Around what [SplitPanelRoute.found] draws.
  final FocusScopeNode _foundKeys = FocusScopeNode(
    debugLabel: 'Found in the panel',
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
    onKeyEvent: _onFoundKey,
  );

  /// The language the words in the field are of.
  String? _language;
  final GlobalKey<_PanelColumnState> _rows = GlobalKey();
  final Map<ColumnEntry, FocusScopeNode> _scopes = {};

  late ColumnEntry _top;

  List<ColumnEntry> get _pages => _controller.stackOf(ShellColumn.detail);

  @override
  void initState() {
    super.initState();
    _top = _pages.last;
    _controller.addListener(_onMove);
    FocusManager.instance.addEarlyKeyEventHandler(_onHeldKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A sheet over the panel turns Go ▸ Back off, and nobody else tells.
    ModalRoute.isCurrentOf(context);
    AppCommands.instance.refresh();
    final language = AppLocalizations.of(context)!.localeName;
    if (_language != null && _language != language) {
      // No label of the new one has the words of the old (G50).
      _endSearch();
    }
    _language = language;
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onHeldKey);
    _controller.removeListener(_onMove);
    AppCommands.instance.refresh();
    for (final scope in _scopes.values) {
      scope.dispose();
    }
    _columnKeys.dispose();
    _paneKeys.dispose();
    _searchText.dispose();
    _searchKeys.dispose();
    _foundKeys.dispose();
    _query.dispose();
    _paneRows.dispose();
    super.dispose();
  }

  @override
  void didPushNext() => _controller.homeCovered();

  @override
  void didPopNext() => _controller.homeShownAgain();

  void _endSearch() {
    _searchText.clear();
    _query.value = SettingsQuery.empty;
  }

  /// Whether the pane shows what was found in place of its pages.
  bool get _showsFound => widget.route.found != null && _query.value.isNotEmpty;

  /// From the field to what was found, be it in the pane or in the column:
  /// each time to the first of it, and where there is none the keys stay.
  void _enterFound() {
    if (!_showsFound) return _rows.currentState!.enterFromSearch();
    final found = _foundKeys.context;
    if (found == null) return;
    final first = FocusTraversalGroup.of(
      found,
    ).findFirstFocus(_foundKeys, ignoreCurrentFocus: true);
    if (first == null || identical(first, _foundKeys)) return;
    final scroll = Scrollable.maybeOf(first.context!)?.position;
    if (scroll != null && scroll.extentBefore > 0) {
      // A list builds what is near its view: the first may not be there.
      scroll.jumpTo(scroll.minScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _enterFound();
      });
      return;
    }
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
      first,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  /// A row found is opened by a key's press, as one of the column is: the
  /// repeats of the one that brought the keys here would open a page that
  /// nobody has seen listed yet.
  static KeyEventResult _onFoundKey(FocusNode node, KeyEvent event) =>
      event is KeyRepeatEvent &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter ||
              event.logicalKey == LogicalKeyboardKey.space)
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  /// A way back with what was found over the page it would leave: it ends the
  /// search, and the page is there again, with the keys where they were on
  /// what was found.
  void _backFromFound() {
    final hadKeys = _foundKeys.hasFocus;
    _endSearch();
    if (!hadKeys) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scopes[_top]?.requestFocus();
    });
  }

  /// The keys go to the page on top where the pane had them, and to one that
  /// has come over the page that opened it; a row that is picked keeps them in
  /// the column.
  void _onMove() {
    AppCommands.instance.refresh();
    final pages = _pages;
    final before = _top;
    _top = pages.last;
    if (_showsFound) _endSearch();
    if (!identical(before, _top)) {
      if (_paneKeys.hasFocus || pages.contains(before)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scopes[_top]?.requestFocus();
        });
      }
    }
    setState(() {});
  }

  /// One press of Esc is one way out: held down, its repeats would take back
  /// the question it has put up, and ask it again.
  KeyEventResult _onHeldKey(KeyEvent event) =>
      event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.escape
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  /// Esc with the keys in the pane, once its page has declined it: a page's
  /// `Scaffold` keeps it from the route, for a drawer that it may not have. One
  /// pressed while an input method composes is that method's.
  KeyEventResult _onPaneKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    final composing = field?.textEditingValue.composing ?? TextRange.empty;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    widget.route.close();
    return KeyEventResult.handled;
  }

  FocusScopeNode _scopeOf(ColumnEntry page) => _scopes[page] ??= FocusScopeNode(
    debugLabel: 'Page in the pane',
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
  );

  /// Lets go of the scopes of pages that left, once they are unmounted.
  void _dropScopes(List<ColumnEntry> pages) {
    final gone = [
      for (final page in _scopes.keys)
        if (!pages.contains(page)) page,
    ];
    if (gone.isEmpty) return;
    final scopes = [for (final page in gone) _scopes.remove(page)!];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final scope in scopes) {
        scope.dispose();
      }
    });
  }

  void _pick(SplitPanelRow row) {
    _controller.place<void>(null, row.page!(), row.place, null);
    // The page beneath may be the one picked, and then nothing has moved.
    if (_showsFound) _endSearch();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final window = MediaQuery.sizeOf(context);
    final width = math.max(
      0.0,
      math.min(
        ShellMetrics.settingsPanelWidth,
        window.width - 2 * ShellMetrics.panelSideMargin,
      ),
    );
    final height = math.max(
      0.0,
      math.min(
        widget.route.height,
        window.height - ShellMetrics.panelWindowMargin,
      ),
    );
    final pages = _pages;
    _dropScopes(pages);
    final name = widget.route.title(l10n);

    return RouteSubscription(
      observer: this,
      // A button of a page beneath would fly to its twin in the pane.
      child: HeroMode(
        enabled: false,
        // The panel stands clear of the window's edges: what the title bar
        // takes from the top is no inset of its own, and nothing of the
        // window's lies over its bars.
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
            viewInsets: EdgeInsets.zero,
          ),
          child: ToolbarEnds(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: ShellMetrics.panelTop),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Semantics(
                    identifier: widget.route.identifier,
                    scopesRoute: true,
                    namesRoute: true,
                    label: name,
                    explicitChildNodes: true,
                    child: Material(
                      color: colors.pageGround,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          ShellMetrics.panelRadius,
                        ),
                        side: BorderSide(
                          color: colors.outlineVariant,
                          width: ShellMetrics.panelEdge,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(l10n, name),
                          Divider(
                            height: ShellMetrics.columnHairline,
                            thickness: ShellMetrics.columnHairline,
                            color: colors.rowDivider,
                          ),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: ShellMetrics.settingsColumnWidth,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: BorderDirectional(
                                        end: BorderSide(
                                          color: colors.rowDivider,
                                          width: ShellMetrics.columnHairline,
                                        ),
                                      ),
                                    ),
                                    child: _column(),
                                  ),
                                ),
                                Expanded(child: _pane(pages)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l10n, String name) =>
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: ShellMetrics.toolbarMaxTextScale,
        child: ValueListenableBuilder<bool>(
          valueListenable: _controller.isHeld,
          builder: (context, isHeld, _) => FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.close,
            onLeading: isHeld ? null : widget.route.close,
            // The panel's own node has said it.
            title: name,
            trailing: const SizedBox.shrink(),
          ),
        ),
      );

  Widget _column() => ListenableBuilder(
    listenable: widget.route.rowsChange,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context)!;
      final groups = widget.route.groups(l10n);
      return FocusTraversalGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.route.search(l10n) case (:final hint, :final identifier))
              Padding(
                padding: ShellMetrics.settingsColumnSearchInsets,
                child: PaneSearchField(
                  controller: _searchText,
                  focusNode: _searchKeys,
                  hint: hint,
                  identifier: identifier,
                  onChanged: (text) => _query.value = SettingsQuery.parse(text),
                  onEnter: _enterFound,
                  onLeave: _columnKeys.requestFocus,
                ),
              ),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_query, _paneRows]),
                builder: (context, _) => _PanelColumn(
                  key: _rows,
                  node: _columnKeys,
                  groups: _foundIn(groups, _query.value),
                  note: widget.route.note(l10n),
                  isSearch: _query.value.isNotEmpty,
                  selected: _showsFound ? null : _controller.section,
                  onPick: _pick,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  /// The rows [query] finds, by the rules of the phone's hub: a group whose
  /// own label has the words keeps all of them. With them the open page's,
  /// while the pane shows a match.
  List<SplitPanelGroup> _foundIn(
    List<SplitPanelGroup> groups,
    SettingsQuery query,
  ) {
    if (widget.route.found != null) return groups;
    final shown = _pages.any((page) => _paneRows.hasMatch(page, query))
        ? _controller.section
        : null;
    return [
      for (final (:label, :rows) in groups)
        if ([
              for (final row in rows)
                if (matchSettingsEntry(
                          query,
                          title: row.label,
                          description: row.caption,
                          keywords: row.keywords,
                          sectionMatched:
                              label != null &&
                              matchesSettingsQuery(query, [label]),
                        ) !=
                        null ||
                    (row.place?.isSamePlaceAs(shown) ?? false))
                  row,
            ]
            case final found when found.isNotEmpty)
          (label: label, rows: found),
    ];
  }

  /// What the column calls the page at [place]; null for one it has no row
  /// for.
  String? labelOf(NavDestination? place) {
    if (place == null) return null;
    for (final group in widget.route.groups(AppLocalizations.of(context)!)) {
      for (final row in group.rows) {
        if (place.isSamePlaceAs(row.place)) return row.label;
      }
    }
    return null;
  }

  Widget _searched(Widget pages) =>
      widget.route.search(AppLocalizations.of(context)!) == null
      ? pages
      : PaneSearch(query: _query, rows: _paneRows, child: pages);

  Widget _pane(List<ColumnEntry> pages) => FocusTraversalGroup(
    child: Focus(
      focusNode: _paneKeys,
      onKeyEvent: _onPaneKey,
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) => MediaQuery(
            // The pane's size and not the window's, by which a page lays out.
            data: MediaQuery.of(context).copyWith(size: constraints.biggest),
            child: _searched(
              ValueListenableBuilder(
                valueListenable: _query,
                builder: (context, query, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final entry in pages)
                      _PanePage(
                        key: ObjectKey(entry),
                        seat: ColumnSeat(
                          _controller,
                          ShellColumn.detail,
                          entry,
                        ),
                        isTop: !_showsFound && identical(entry, pages.last),
                        focus: _scopeOf(entry),
                        onBack: _showsFound ? _backFromFound : null,
                      ),
                    if (_showsFound)
                      FocusScope.withExternalFocusNode(
                        focusScopeNode: _foundKeys,
                        child: widget.route.found!(query),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One page of the pane, kept as it is while another lies over it, as a page
/// in a column of the shell is.
class _PanePage extends StatefulWidget {
  const _PanePage({
    super.key,
    required this.seat,
    required this.isTop,
    required this.focus,
    required this.onBack,
  });

  final ColumnSeat seat;
  final bool isTop;
  final FocusScopeNode focus;

  /// What a way back does in place of leaving the page; null where it leaves.
  final VoidCallback? onBack;

  @override
  State<_PanePage> createState() => _PanePageState();
}

class _PanePageState extends State<_PanePage> {
  /// A page that has come under the pointer in the pane its click was made in:
  /// the rest of that run is not for it.
  @override
  void initState() {
    super.initState();
    widget.focus.canRequestFocus = widget.isTop;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isTop) return;
      final page = context.findRenderObject()! as RenderBox;
      SecondClick.instance.spendIn(page.localToGlobal(Offset.zero) & page.size);
    });
  }

  @override
  void didUpdateWidget(_PanePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.focus.canRequestFocus = widget.isTop;
  }

  @override
  Widget build(BuildContext context) => PutAway(
    isAway: !widget.isTop,
    child: FocusScope.withExternalFocusNode(
      focusScopeNode: widget.focus,
      child: ShellSeat(
        seat: widget.seat,
        // Asked by `AppNavigator.maybePop`, as a page's own is.
        child: PopScope(
          canPop: widget.onBack == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) widget.onBack?.call();
          },
          child: widget.seat.entry.page,
        ),
      ),
    ),
  );
}

/// The rows at the left. They are one stop of Tab; ↑ and ↓ go through them,
/// and the pane follows.
class _PanelColumn extends StatefulWidget {
  const _PanelColumn({
    super.key,
    required this.node,
    required this.groups,
    required this.note,
    required this.isSearch,
    required this.selected,
    required this.onPick,
  });

  final FocusNode node;

  /// What there is to go through: with [isSearch] what was found, which may be
  /// nothing.
  final List<SplitPanelGroup> groups;
  final bool isSearch;

  /// [SplitPanelRoute.note].
  final String? note;
  final NavDestination? selected;
  final ValueChanged<SplitPanelRow> onPick;

  @override
  State<_PanelColumn> createState() => _PanelColumnState();
}

class _PanelColumnState extends State<_PanelColumn> {
  /// The row that the keys are on where that is not the selected one: one that
  /// has no page.
  String? _marked;

  /// Whether the keyboard brought the keys to the column or moved them in it.
  /// The line that says where they are waits for that: the panel opens with
  /// them here, and a click leaves them here too.
  bool _isByKey = false;
  bool _hadKeys = false;

  /// Whether rows lie under the search field.
  bool _isScrolledUnder = false;

  /// Told of the metrics too: fewer rows found bring the list back to its top
  /// without a scroll.
  bool _onScroll(Notification notification) {
    final metrics = switch (notification) {
      ScrollUpdateNotification(:final metrics) => metrics,
      ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics == null) return false;
    final isScrolledUnder = metrics.extentBefore > 0;
    if (isScrolledUnder != _isScrolledUnder) {
      setState(() => _isScrolledUnder = isScrolledUnder);
    }
    return false;
  }

  List<SplitPanelRow> get _rows => [
    for (final group in widget.groups) ...group.rows,
  ];

  bool _isSelected(SplitPanelRow row) =>
      row.place?.isSamePlaceAs(widget.selected) ?? false;

  /// Where the keys go on from: the first row found where a search has left
  /// the selected one out.
  int _at(List<SplitPanelRow> rows) {
    final marked = rows.indexWhere((row) => row.identifier == _marked);
    final at = marked < 0 ? rows.indexWhere(_isSelected) : marked;
    return at < 0 && widget.isSearch && rows.isNotEmpty ? 0 : at;
  }

  void _onKeys(bool hasKeys) => setState(() {
    _isByKey = hasKeys && _hadKeys && !SecondClick.instance.isLastInput;
    _hadKeys = true;
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final rows = _rows;
    final at = _at(rows);
    final int next;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        next = math.max(0, at - 1);
      case LogicalKeyboardKey.arrowDown:
        next = math.min(rows.length - 1, at + 1);
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.space:
        if (event is KeyDownEvent && at >= 0) _open(rows[at]);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
    setState(() {
      _isByKey = true;
      final row = rows[next];
      _marked = row.place == null ? row.identifier : null;
      if (row.place != null && (next != at || !_isSelected(row))) {
        widget.onPick(row);
      }
    });
    return KeyEventResult.handled;
  }

  /// Takes the keys from the search field: to the first row found, and with no
  /// words in the field to the selected one, where Tab would bring them.
  void enterFromSearch() {
    final first = _rows.firstOrNull;
    if (first == null) return;
    widget.node.requestFocus();
    if (!widget.isSearch) return;
    setState(() => _marked = first.place == null ? first.identifier : null);
    if (first.place != null) widget.onPick(first);
  }

  void _open(SplitPanelRow row) {
    if (row.onOpen case final open?) {
      open(context);
    } else {
      widget.onPick(row);
    }
  }

  /// The mark goes with the selection, which a row inside the pane or a call
  /// from elsewhere moves too.
  @override
  void didUpdateWidget(_PanelColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isSame =
        widget.selected?.isSamePlaceAs(oldWidget.selected) ??
        oldWidget.selected == null;
    if (!isSame) _marked = null;
  }

  void _click(SplitPanelRow row) {
    widget.node.requestFocus();
    // Now, and not in a microtask: the pane would still have the keys as its
    // page changes in this very call, and hand them to the next one.
    FocusManager.instance.applyFocusChangesIfNeeded();
    setState(() {
      _isByKey = false;
      _marked = row.place == null ? row.identifier : null;
    });
    _open(row);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final at = _at(rows);
    final marked = at < 0 ? null : rows[at].identifier;
    // Nothing else shows it where no row is the selected one.
    final isRinged =
        widget.node.hasFocus &&
        (_isByKey || widget.isSearch && !rows.any(_isSelected));
    return Focus(
      focusNode: widget.node,
      autofocus: true,
      canRequestFocus: rows.isNotEmpty,
      includeSemantics: false,
      onFocusChange: _onKeys,
      onKeyEvent: _onKey,
      child: rows.isEmpty
          ? ColumnEmptyState(
              icon: Icons.search_off,
              text: AppLocalizations.of(context)!.noMatchesFound,
            )
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: _isScrolledUnder
                        ? Theme.of(context).colorScheme.rowDivider
                        : Colors.transparent,
                    width: ShellMetrics.columnHairline,
                  ),
                ),
              ),
              child: NotificationListener<Notification>(
                onNotification: _onScroll,
                child: ScrollbarTheme(
                  data: ShellMetrics.rowsScrollbar,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      ShellMetrics.sidebarInset,
                      0,
                      ShellMetrics.sidebarInset,
                      ShellMetrics.sidebarListClearance,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final group in widget.groups) ...[
                          if (group.label case final label?)
                            _GroupLabel(label)
                          else
                            const SizedBox(height: ShellMetrics.sidebarInset),
                          for (final row in group.rows)
                            _PanelRow(
                              key: ValueKey(row.identifier),
                              row: row,
                              isSelected: _isSelected(row),
                              isMarked: row.identifier == marked,
                              isRinged: isRinged && row.identifier == marked,
                              onTap: () => _click(row),
                            ),
                        ],
                        if (widget.note case final note?) _ColumnNote(note),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: ShellMetrics.sidebarSectionLabelPadding,
      child: Semantics(
        container: true,
        header: true,
        headingLevel: 2,
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: ShellMetrics.sidebarSectionLabelSize,
            fontWeight: ShellMetrics.sidebarSectionLabelWeight,
            letterSpacing: 0,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// The line under the rows.
class _ColumnNote extends StatelessWidget {
  const _ColumnNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: ShellMetrics.panelNoteInsets,
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: ShellMetrics.sidebarSectionLabelSize,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _PanelRow extends StatefulWidget {
  const _PanelRow({
    super.key,
    required this.row,
    required this.isSelected,
    required this.isMarked,
    required this.isRinged,
    required this.onTap,
  });

  final SplitPanelRow row;
  final bool isSelected;

  /// Whether the next ↑ or ↓ goes on from this row.
  final bool isMarked;
  final bool isRinged;
  final VoidCallback onTap;

  @override
  State<_PanelRow> createState() => _PanelRowState();
}

class _PanelRowState extends State<_PanelRow> {
  @override
  void initState() {
    super.initState();
    if (widget.isMarked) _bringIntoView();
  }

  @override
  void didUpdateWidget(_PanelRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isMarked && !oldWidget.isMarked) _bringIntoView();
  }

  void _bringIntoView() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    const clear = ShellMetrics.sidebarListClearance;
    box.showOnScreen(
      rect: Rect.fromLTRB(0, -clear, box.size.width, box.size.height + clear),
    );
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final row = widget.row;
    final radius = BorderRadius.circular(ShellMetrics.sidebarRowRadius);
    final isSelected = widget.isSelected;
    final scaler = MediaQuery.textScalerOf(context);
    // Beside it a German word of the larger sizes would be broken.
    final hasGlyph = scaler.scale(1) < RowMetrics.compactLeadingTextScale;
    return MergeSemantics(
      child: Semantics(
        identifier: row.identifier,
        button: true,
        selected: isSelected,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: widget.isRinged
              ? BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: colors.primary,
                    width: ShellMetrics.focusRingWidth,
                  ),
                )
              : const BoxDecoration(),
          child: Material(
            color: isSelected ? colors.secondaryContainer : Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              canRequestFocus: false,
              borderRadius: radius,
              onTap: widget.onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: ShellMetrics.sidebarRowHeight,
                ),
                child: Padding(
                  // With the text, or a label of two lines would read as two
                  // rows at the larger sizes.
                  padding: EdgeInsets.symmetric(
                    horizontal: ShellMetrics.sidebarRowPadding,
                    vertical: scaler.scale(
                      ShellMetrics.settingsRowVerticalInset,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (hasGlyph) ...[
                        Icon(
                          row.icon,
                          size: ShellMetrics.sidebarGlyphSize,
                          color: isSelected
                              ? colors.onSecondaryContainer
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: ShellMetrics.sidebarRowGap),
                      ],
                      Expanded(
                        child: Text(
                          row.label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: ShellMetrics.sidebarLabelSize,
                            height: ShellMetrics.settingsRowLineHeight,
                            fontWeight: isSelected
                                ? ShellMetrics.sidebarSelectedLabelWeight
                                : null,
                            letterSpacing: 0,
                            color: isSelected
                                ? colors.onSecondaryContainer
                                : colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bar of a page in a [SplitPanel]'s pane, which `SettingsAppBar` draws
/// there: the column's label on a page of the column, and on a deeper one the
/// way back with the title of the page beneath, then its own title; [actions]
/// at the end as they are given.
class PaneHeader extends StatefulWidget {
  const PaneHeader({
    super.key,
    required this.title,
    this.identifier,
    this.actions,
  });

  final String title;
  final String? identifier;
  final List<Widget>? actions;

  @override
  State<PaneHeader> createState() => _PaneHeaderState();
}

class _PaneHeaderState extends State<PaneHeader> {
  ScrollNotificationObserverState? _scrolls;
  bool _isScrolledUnder = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrolls?.removeListener(_onScroll);
    _scrolls = ScrollNotificationObserver.maybeOf(context)
      ?..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrolls?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return;
    }
    final isScrolledUnder = notification.metrics.extentBefore > 0;
    if (isScrolledUnder == _isScrolledUnder) return;
    setState(() => _isScrolledUnder = isScrolledUnder);
  }

  /// What the column calls the page; null for one it has no row for.
  String? get _label {
    final seat = ShellSeat.of(context)?.seat;
    if (seat == null || seat.below != null) return null;
    final panel = context.findAncestorStateOfType<_SplitPanelState>();
    return panel?.labelOf(seat.entry.destination);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = _label ?? widget.title;
    final actions = widget.actions;
    return SeatedBar(
      title: title,
      builder: (context, seated) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: ShellMetrics.toolbarMaxTextScale,
        child: Container(
          height: ShellMetrics.paneHeaderHeight,
          padding: const EdgeInsetsDirectional.only(
            end: ShellMetrics.paneHeaderEnd,
          ),
          foregroundDecoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: _isScrolledUnder
                    ? colors.rowDivider
                    : Colors.transparent,
                width: ShellMetrics.columnHairline,
              ),
            ),
          ),
          child: IconTheme.merge(
            data: IconThemeData(
              size: AppBarMetrics.glyphSize,
              color: colors.onSurfaceVariant,
            ),
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _names(context, seated, title, constraints.maxWidth),
                  ),
                ),
                if (actions != null && actions.isNotEmpty) ...[
                  const SizedBox(width: ShellMetrics.toolbarDetailGap),
                  FormHeaderActions(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: ShellMetrics.toolbarDetailGap,
                      children: actions,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The way back and the title in [width]. The title comes first: the label
  /// has what it leaves, never less than the shell's bars would give it, and
  /// where that much cuts the title the chevron stands alone, whose tooltip
  /// and semantics keep the words.
  Widget _names(
    BuildContext context,
    SeatedToolbar? seated,
    String title,
    double width,
  ) {
    final style = TextStyle(
      fontSize: AppBarMetrics.titleFontSize,
      fontWeight: AppBarMetrics.titleFontWeight,
      color: Theme.of(context).colorScheme.onSurface,
    );
    final titleWidth = _widthOf(
      context,
      title,
      DefaultTextStyle.of(context).style.merge(style),
    );
    final back = seated?.back;
    final double start;
    var label = 0.0;
    if (back == null) {
      start = ShellMetrics.paneTitleInset;
    } else {
      final room = width - ShellMetrics.backInset;
      final least = ShellBackButton.labelWidthOf(
        context,
        back.title,
        room: room,
      );
      final left =
          room -
          ShellBackButton.widthWith(0) -
          ShellMetrics.backGap -
          ShellMetrics.backTitleGap -
          titleWidth;
      if (least > 0 && least <= left) {
        label = math.min(_backLabelWidth(context, back.title!), left);
      }
      start =
          ShellMetrics.backInset +
          ShellBackButton.widthWith(label) +
          ShellMetrics.backTitleGap;
    }
    final text = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final name = AppBarHeading(
      identifier: widget.identifier,
      // The text says itself whole to a screen reader, cut or not.
      child: titleWidth <= width - start
          ? text
          : Tooltip(message: title, excludeFromSemantics: true, child: text),
    );
    return Row(
      children: [
        if (back == null)
          const SizedBox(width: ShellMetrics.paneTitleInset)
        else ...[
          const SizedBox(width: ShellMetrics.backInset),
          ShellBackButton(
            column: ShellColumn.detail,
            identifier: SemanticsIds.settingsPaneBack,
            title: back.title,
            labelWidth: label,
          ),
          const SizedBox(width: ShellMetrics.backTitleGap),
        ],
        Flexible(child: name),
      ],
    );
  }

  /// How wide [title] is whole in the way back, which [ShellBackButton] says
  /// only up to what the shell's bars give it.
  static double _backLabelWidth(BuildContext context, String title) => _widthOf(
    context,
    title,
    Theme.of(context).textTheme.bodyMedium!.copyWith(
      inherit: false,
      fontSize: ShellMetrics.backLabelSize,
      fontWeight: FontWeight.w400,
    ),
  );

  /// How wide [text] is on one line of this bar, whose text scale is clamped
  /// already.
  static double _widthOf(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: MediaQuery.boldTextOf(context)
            ? style.copyWith(fontWeight: FontWeight.bold)
            : style,
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

/// Keeps the panel around [child] open while it [isHeld], whoever asks: a page
/// in the middle of a step that it has to see the end of (G24 of
/// `docs/macos-settings.md`). The ✕ is off for as long, and whatever else
/// would leave it is answered with the alert sound (G34): no question says why.
///
/// The guard of a page's seat and no more, so it holds in a column of the
/// shell too; on the phone it is [child], and the page's `PopScope` holds it.
class PaneHold extends StatefulWidget {
  const PaneHold({super.key, required this.isHeld, required this.child});

  final bool isHeld;
  final Widget child;

  @override
  State<PaneHold> createState() => _PaneHoldState();
}

class _PaneHoldState extends State<PaneHold> {
  VoidCallback? _releaseSeat;
  ShellController? _pages;
  VoidCallback? _releaseHold;

  @override
  void initState() {
    super.initState();
    _releaseSeat = PageSeat.of(context)?.guard(
      isClean: () => !widget.isHeld,
      ask: (_) async {
        ShellController.soundRefusal();
        return false;
      },
    );
    if (SplitPanel.isAround(context)) {
      _pages = ShellSeat.of(context)?.seat.controller;
    }
    _tell();
  }

  @override
  void didUpdateWidget(PaneHold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHeld != oldWidget.isHeld) _tell();
  }

  @override
  void dispose() {
    _releaseSeat?.call();
    if (_releaseHold case final release?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => release());
    }
    super.dispose();
  }

  /// After the frame: the ✕ is built before the page, and is not to be told in
  /// a build.
  void _tell() {
    final pages = _pages;
    if (pages == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || (_releaseHold != null) == widget.isHeld) return;
      if (widget.isHeld) {
        _releaseHold = pages.hold();
      } else {
        _releaseHold!();
        _releaseHold = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
