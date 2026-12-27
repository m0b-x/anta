import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../bloc/optimized_note/optimized_note_bloc.dart';
import '../bloc/optimized_note/optimized_note_event.dart';
import '../bloc/optimized_note/optimized_note_state.dart';
import '../bloc/search/search_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/app_theme.dart';
import '../constants/semantics_ids.dart';
import '../constants/settings_keys.dart';
import '../constants/shell_metrics.dart';
import '../controllers/in_place_search_controller.dart';
import '../controllers/list_commands.dart';
import '../controllers/list_keys.dart';
import '../controllers/open_note.dart';
import '../controllers/partner_look_reader.dart';
import '../l10n/app_localizations.dart';
import '../models/note_change.dart';
import '../models/note_metadata.dart';
import '../models/search_scope.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/folder_search_service.dart';
import '../services/folder_storage_service.dart';
import '../services/note_storage_service.dart';
import '../services/label_appearance_service.dart';
import '../services/settings_service.dart';
import '../services/shell_controller.dart';
import '../utils/bloc_helpers.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/app_drawer.dart';
import '../widgets/automation_id.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/content_rows.dart';
import '../widgets/flat_row.dart';
import '../widgets/folder_sliver_app_bar.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/import_export_feedback.dart';
import '../widgets/infinite_scroll_list.dart';
import '../widgets/list_column_body.dart';
import '../widgets/note_row.dart';
import '../widgets/search_field_app_bar.dart';
import '../widgets/search_surface.dart';
import '../widgets/toolbar_title.dart';
import '../widgets/unified_app_bars.dart';

/// Which of the two note lists the page is being: every note there is, or
/// only the ones touched most recently.
///
/// One page rather than two, because the difference is a cap and a title —
/// the rows, the paths, the card menus and the in-place search are the same
/// list either way, and a copy of it would drift within a slice.
enum AllNotesMode {
  /// Every note in every folder, paginated, searchable in place.
  all,

  /// The [AllNotesPage.recentLimit] most recently edited notes, no more.
  recent,
}

/// A flat list of notes drawn from every folder at once.
///
/// It is the root browser's two smart rows made into a page. There are no
/// folders here, no reordering and no create bar: a note has to already exist
/// somewhere to be listed, and every row carries the folder path it lives
/// under so the flattening does not lose where things are.
class AllNotesPage extends StatefulWidget {
  const AllNotesPage({super.key, this.mode = AllNotesMode.all});

  /// How many notes [AllNotesMode.recent] shows. A jump list, not an archive:
  /// past this the answer to "what was I just in" is no longer useful, and
  /// All notes is one row away.
  ///
  /// The same number the search surface's idle recents use — one "recent",
  /// one cap.
  static const int recentLimit = AppConstants.recentNotesLimit;

  final AllNotesMode mode;

  @override
  State<AllNotesPage> createState() => _AllNotesPageState();
}

class _AllNotesPageState extends State<AllNotesPage> with RouteAware {
  /// The bar's ⋮ Settings item opens the drawer through this key: its tap
  /// runs once the menu route is gone, from a context under no Scaffold of
  /// this page, so `Scaffold.of` cannot reach it.
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();

  /// Never made in a column of the Mac's shell, whose window has one search
  /// field for all its lists.
  late final InPlaceSearchController _search = InPlaceSearchController(
    bloc: SearchBloc(
      searchService: GetIt.I<FolderSearchService>(),
      noteService: GetIt.I<NoteStorageService>(),
      folderService: GetIt.I<FolderStorageService>(),
    ),
  );

  bool get _searching => !_isSeated && _search.isSearching;

  bool _swipeEnabled = true;
  bool _showNotePreview = SettingsKeys.defaultShowNotePreview;

  /// The search bar is a plain toolbar and the normal one is a large title,
  /// so swapping them moves the list by the difference. Remembered here and
  /// paid for in the same tick as the `setState`, exactly as the browser
  /// pays for its own three-way swap.
  double _offsetBeforeSwap = 0;

  /// The rows the last state carrying data produced, so a transient Loading
  /// on the bloc — the app's, shared with every page, or in a column of the
  /// Mac's shell the page's own — does not blank the list on its way back.
  List<NoteMetadata> _lastNotes = const [];

  /// The note open beside this list in a column of the Mac's shell, whose row
  /// is marked and while which the rows keep their order; null on a route.
  OpenNote? _openNote;

  /// The rows with a ring, where they are drawn flat; null where they are
  /// cards.
  RingedRows? _rings;

  /// What the keys do in this list as a column of the Mac's shell; null on a
  /// route.
  ListKeys? _keys;

  /// What the list answers the Mac's menu bar with for its rows; null on a
  /// route.
  ListCommands? _commands;

  /// In a column of the Mac's shell, where each of [_lastNotes] stands by its
  /// id: the menu bar asks for a row whenever the keys go anywhere.
  Map<String, int> _places = const {};

  /// The notes that were deleted and are drawn until the list is read again,
  /// which nothing may act on.
  final Set<String> _gone = {};

  /// The line under the title of the Mac's toolbar as it last was, which stays
  /// while the list is read again; empty until it was read once.
  String _shownCount = '';

  /// Folder id → path segments, root-first, for every row on screen.
  Map<String, List<String>> _folderPaths = const {};

  /// The id set [_folderPaths] was read for, so a rebuild showing the same
  /// folders does not re-walk their ancestors.
  Set<String> _pathedFolderIds = const {};

  /// The id set a walk is in flight for, so a rebuild during it does not
  /// start a second one.
  Set<String> _walkingFolderIds = const {};

  /// Guards against a slow ancestor walk landing on top of a newer one.
  int _pathGeneration = 0;

  /// Whose each row is, as this page draws it: read once the database is
  /// known to hold something shared, and null — today's rows — for an
  /// account that shares nothing.
  late final PartnerLookReader _partnerLook = PartnerLookReader()
    ..addListener(_onPartnerLook);

  StreamSubscription<NoteChange>? _noteChangesSub;
  StreamSubscription<void>? _shareFactsSub;

  /// Set when [_isCovered] turned a reload away, which [didPopNext] then makes
  /// up for.
  bool _staleWhileCovered = false;

  /// Whether the list was asked for once, from when on [_isCovered] may turn
  /// a reload away.
  bool _hasRead = false;
  Timer? _reloadDebounce;
  static const _reloadDebounceDuration = Duration(milliseconds: 120);

  NotesSortOrder get _sortOrder => NotesSortOrder.updatedDesc;

  int get _pageSize => widget.mode == AllNotesMode.recent
      ? AllNotesPage.recentLimit
      : NoteStorageService.defaultPageSize;

  @override
  void initState() {
    super.initState();
    if (_isSeated) {
      final keys = _keys = ListKeys(
        rings: _rings = RingedRows(),
        scroll: _scrollController,
        openId: () => _openNote?.id,
        onLoadMore: _loadMore,
        onOpen: (id) => _rowOf(id)?.open(context),
        onMenu: (id, at) => _rowOf(id)?.openMenu(at),
        onDelete: _deleteRow,
      );
      _commands = ListCommands(
        keys: keys,
        openId: () => _openNote?.id,
        rowOf: _rowOf,
        isListed: _isListed,
      );
    }
    if (_column != null) {
      _openNote = OpenNote(AppNavigator.shell!)..addListener(_onOpenNote);
    }
    _noteChangesSub = GetIt.I<NoteStorageService>().changes.listen((change) {
      _openNote?.heard(change.noteId);
      if (_keys != null) {
        change.type == NoteChangeType.deleted
            ? _gone.add(change.noteId)
            : _gone.remove(change.noteId);
        AppCommands.instance.refresh();
      }
      _scheduleReload();
    });
    // A share marks notes that no change announces. On a route every way back
    // reads the list again and shows the marks with it.
    if (_column != null) {
      _shareFactsSub = GetIt.I<NoteStorageService>().shareFactsChanged.listen(
        (_) => _scheduleReload(),
      );
    }
    _loadSettings();
    _loadData();
  }

  /// This page's seat in a column of the Mac's shell; null on a route, where
  /// every page of the phone is.
  ColumnSeat? get _column =>
      AppNavigator.shell == null ? null : ShellSeat.of(context)?.seat;

  /// Whether the page wears the Mac's chrome: one toolbar over the list, and
  /// nothing of the phone's. Looked for once, in initState: a page keeps its
  /// place for as long as it lives, and every scroll asks.
  late final bool _isSeated = ShellSeat.of(context) != null;

  /// Whether another page hides this one in the Mac's shell, where the list
  /// is then left as it is until it is shown again. On a route the page reads
  /// at each change and on every way back, and is never covered by this word.
  bool get _isCovered => !(_column?.isShown ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      AppNavigator.listen(this, context);
    }
  }

  /// The note-preview switch lives in a settings page the drawer opens over
  /// this one, and the notes look on the Sharing page past it. Search is
  /// deliberately left standing — the page was never unmounted — and only
  /// its hits are re-run, so a note edited through a result comes back with
  /// a fresh snippet.
  @override
  void didPopNext() {
    _loadSettings();
    unawaited(_partnerLook.refresh());
    if (_column == null || _staleWhileCovered) _loadData();
    if (_searching) _search.refresh();
  }

  @override
  void didPushNext() {
    if (_searching) _search.unfocus();
  }

  @override
  void dispose() {
    AppNavigator.unlisten(this);
    _noteChangesSub?.cancel();
    _shareFactsSub?.cancel();
    _reloadDebounce?.cancel();
    _openNote?.dispose();
    if (_keys == null) _search.dispose();
    _keys?.dispose();
    _rings?.dispose();
    _partnerLook.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Reads the two page-level switches, and repaints only if one moved.
  ///
  /// Both callers are moments the values can actually have changed — first
  /// build and the pop back from the settings page that owns them. It used to
  /// run from [didChangeDependencies] as well, which fires on every
  /// MediaQuery change: two preference reads and a page `setState` per
  /// keyboard animation frame.
  Future<void> _loadSettings() async {
    final settings = await SettingsService.getInstance();
    // Re-primes the label style after a database switch, the way the folder
    // browser does: this page is just as likely to be the one on screen when
    // the switch lands, and its rows read the facade synchronously.
    await LabelAppearanceService.getInstance();
    final swipe = await settings.getFolderSwipeEnabled();
    final showPreview = await settings.getShowNotePreview();
    if (!mounted) return;
    if (swipe == _swipeEnabled && showPreview == _showNotePreview) return;
    setState(() {
      _swipeEnabled = swipe;
      _showNotePreview = showPreview;
    });
  }

  void _onPartnerLook() {
    if (mounted) setState(() {});
  }

  void _onOpenNote() {
    if (!mounted) return;
    _keys?.followOpen();
    setState(() {});
  }

  /// [_loadData] on the person's word, with which rows held in place take
  /// their order.
  void _refreshByHand() {
    _openNote?.release(isAnswered: true);
    _loadData();
  }

  /// A note written anywhere changes this list, and the bloc's own refresh —
  /// the shared one's, or in a column of the Mac's shell the page's own —
  /// reloads at its default page size rather than at this page's, so the
  /// reload is dispatched here instead of relied on.
  void _scheduleReload() {
    if (!mounted) return;
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(_reloadDebounceDuration, () {
      if (mounted) _loadData();
    });
  }

  /// What a row does once the note it opened is gone: nothing in a column of
  /// the Mac's shell, where that is each click on another note and the change
  /// stream has told of every edit.
  void _onRowReturn() {
    if (_column == null) _loadData();
  }

  void _loadData() {
    // The first read is made all the same: the page would be shown as a
    // spinner.
    if (_isCovered && _hasRead) {
      _staleWhileCovered = true;
      return;
    }
    _hasRead = true;
    _staleWhileCovered = false;
    // This read has what an armed reload is for. On a route that one is made
    // too, as it always was.
    if (_column != null) _reloadDebounce?.cancel();
    context.read<OptimizedNoteBloc>().add(
      LoadNotesPaginated(
        folderId: null,
        pageSize: _pageSize,
        sortOrder: _sortOrder,
        ownOnly: widget.mode == AllNotesMode.recent,
      ),
    );
  }

  // ─── Search ─────────────────────────────────────────────────────────────

  void _openSearch() {
    if (!_search.open(const SearchScope.everywhere())) return;
    _compensateBarSwap(searching: true);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searching) _search.requestFocus();
    });
  }

  void _exitSearch() {
    if (!_search.leave()) return;
    _compensateBarSwap(searching: false);
    setState(() {});
  }

  /// Results open at their own top and the list gets back the offset it had,
  /// untouched by anything scrolled through the hits. Clamped at zero only:
  /// the new extent is not laid out yet, so there is nothing to clamp the
  /// other end against.
  void _compensateBarSwap({required bool searching}) {
    if (!_scrollController.hasClients) {
      _offsetBeforeSwap = 0;
      return;
    }
    if (searching) {
      _offsetBeforeSwap = _scrollController.offset;
      _scrollController.jumpTo(0);
      return;
    }
    _scrollController.jumpTo(math.max(0, _offsetBeforeSwap));
  }

  // ─── Rows ───────────────────────────────────────────────────────────────

  /// The notes the state carries, or null when it carries none.
  ///
  /// [NoteStateHelper] is deliberately not used: its folder-scoped accessors
  /// answer null for a null folder id, which here means "everything" rather
  /// than "no context".
  List<NoteMetadata>? _notesFrom(OptimizedNoteState state) {
    if (state is OptimizedNoteLoaded) return state.paginatedNotes.notes;
    if (state is OptimizedNoteContentLoaded &&
        state.previousPaginatedNotes != null) {
      return state.previousPaginatedNotes!.notes;
    }
    return null;
  }

  bool _hasMore(OptimizedNoteState state) {
    if (widget.mode == AllNotesMode.recent) return false;
    if (state is OptimizedNoteLoaded) return state.paginatedNotes.hasMore;
    return false;
  }

  /// Reads the folder chain of every folder on screen in one batched pass,
  /// deduplicated by folder id. Skipped when the same folders are already
  /// answered, which is what keeps a scroll frame from re-walking the tree.
  Future<void> _loadPaths(List<NoteMetadata> notes) async {
    final ids = {for (final note in notes) note.folderId};
    // Answered already, or being answered right now. The second check is why
    // the ids are not recorded as answered up front any more: doing that
    // before the await meant a walk that threw was never retried, and the
    // rows it was for kept an empty path lane for the life of the page.
    if (_sameFolderIds(ids, _pathedFolderIds)) return;
    if (_sameFolderIds(ids, _walkingFolderIds)) return;

    final generation = ++_pathGeneration;
    _walkingFolderIds = ids;
    try {
      final paths = await GetIt.I<FolderStorageService>().folderPathSegments(
        ids,
      );
      if (!mounted || generation != _pathGeneration) return;
      _pathedFolderIds = ids;
      setState(() => _folderPaths = paths);
    } catch (e, stackTrace) {
      debugPrint('[AllNotesPage] Failed to load folder paths: $e\n$stackTrace');
      if (generation == _pathGeneration) _walkingFolderIds = const {};
    }
  }

  bool _sameFolderIds(Set<String> a, Set<String> b) =>
      a.length == b.length && a.every(b.contains);

  /// The path lane's text for a row: the folder chain once it is known, and
  /// an empty string until then. Empty is not the same as absent — it keeps
  /// the lane reserved so a late answer does not resize the row.
  String _pathLabelFor(NoteMetadata metadata) {
    final segments = _folderPaths[metadata.folderId];
    if (segments == null || segments.isEmpty) return '';
    return segments.join(' › ');
  }

  RowGroupPosition _positionIn({required int index, required int length}) {
    if (length == 1) return RowGroupPosition.single;
    if (index == 0) return RowGroupPosition.first;
    if (index == length - 1) return RowGroupPosition.last;
    return RowGroupPosition.middle;
  }

  // ─── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = widget.mode == AllNotesMode.recent
        ? l10n.recent
        : l10n.allNotes;

    final isSeated = _isSeated;
    final colorScheme = Theme.of(context).colorScheme;

    Widget scrolling(List<Widget> slivers) => CustomScrollView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
      slivers: slivers,
    );

    final list = RefreshIndicator(
      edgeOffset: _searching || isSeated
          ? 0
          : MediaQuery.paddingOf(context).top +
                FolderSliverAppBar.expandedHeightFor(
                  false,
                  MediaQuery.textScalerOf(context),
                ),
      notificationPredicate: (notification) =>
          !_searching && defaultScrollNotificationPredicate(notification),
      onRefresh: () async {
        _refreshByHand();
      },
      child: isSeated
          ? scrolling([_buildNotesSliver()])
          : BlocBuilder<SearchBloc, SearchState>(
              bloc: _search.bloc,
              buildWhen: (previous, current) => _searching,
              builder: (context, searchState) => scrolling(
                _searching
                    ? [
                        SearchFieldAppBar(
                          search: _search,
                          hintText: l10n.searchAll,
                          selectedScope: searchState.scope,
                          labelsInUse: searchState.labelsInUse,
                          selectedLabels: searchState.labels,
                          onLeave: _exitSearch,
                        ),
                        ...SearchSurface.resultSlivers(
                          context,
                          searchState,
                          partnerLook: _partnerLook.value,
                        ),
                      ]
                    : [
                        FolderSliverAppBar(
                          title: title,
                          isRootPage: false,
                          actions: [
                            IconButton(
                              icon: const Icon(Icons.search),
                              tooltip: l10n.searchAll,
                              onPressed: _openSearch,
                            ),
                            _buildOverflowMenu(context),
                          ],
                        ),
                        _buildNotesSliver(),
                      ],
              ),
            ),
    );

    final scaffold = Scaffold(
      key: _scaffoldKey,
      backgroundColor: isSeated ? colorScheme.rowGroup : colorScheme.pageGround,
      // None in a column of the Mac's shell, where the sidebar is the drawer.
      drawer: _searching || isSeated ? null : const AppDrawer(),
      drawerEnableOpenDragGesture: !_searching && _swipeEnabled,
      appBar: isSeated ? _buildListToolbar(context, title) : null,
      body: isSeated
          ? ListColumnBody(
              controller: _scrollController,
              child: Focus.withExternalFocusNode(
                focusNode: _keys!.node,
                autofocus: true,
                includeSemantics: false,
                child: list,
              ),
            )
          : list,
    );

    // On the phone the root browser beneath answers, and the way back reads
    // what came in.
    if (isSeated) {
      return ImportExportFeedback(
        onImported: _scheduleReload,
        // No New Note and no sort: nothing here says where one would go, and
        // the list has the one order.
        child: AppCommandScope(
          commands: {
            ..._commands!.answers(context),
            AppCommandId.refreshList: AppCommandBinding(invoke: _refreshByHand),
          },
          child: scaffold,
        ),
      );
    }
    return BlocProvider<SearchBloc>.value(
      value: _search.bloc,
      child: PopScope(
        canPop: !_searching,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _exitSearch();
        },
        child: scaffold,
      ),
    );
  }

  /// The Mac's one bar for the list, as the folder browser has it: the title,
  /// with the number of notes the phone's page does not show, and no button to
  /// make anything, for nothing here says where it would go.
  PreferredSizeWidget _buildListToolbar(BuildContext context, String title) {
    final l10n = AppLocalizations.of(context)!;
    return UnifiedAppBar.main(
      backgroundColor: Theme.of(context).colorScheme.rowGroup,
      excludeHeaderSemantics: true,
      labelsBack: false,
      pageTitle: title,
      title: BlocBuilder<OptimizedNoteBloc, OptimizedNoteState>(
        buildWhen: NoteBlocFilters.forFolder(null),
        builder: (context, state) {
          if (_countFrom(state) case final count?) {
            _shownCount = l10n.noteCountLabel(count);
          }
          return ToolbarTitle(title: title, subtitle: _shownCount);
        },
      ),
      actions: [
        AutomationId(
          identifier: SemanticsIds.allNotesMore,
          child: PopupMenuButton<void>(
            icon: const Icon(Icons.more_vert),
            tooltip: l10n.options,
            // Its own padding outranks the theme's, which has the Mac's
            // toolbar buttons at one size.
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: AppTheme.menuWidth),
            itemBuilder: (_) => [
              PopupMenuItem<void>(
                height: AppTheme.menuItemHeight,
                onTap: _refreshByHand,
                child: FormMenuItemRow(
                  identifier: SemanticsIds.listMenuRefresh,
                  icon: Icons.refresh,
                  label: l10n.refreshList,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// How many notes the list is of, null while [state] does not say.
  int? _countFrom(OptimizedNoteState state) {
    final page = _pageFrom(state);
    if (page == null || widget.mode == AllNotesMode.all) {
      return page?.totalCount;
    }
    return math.min(page.totalCount, AllNotesPage.recentLimit);
  }

  /// The page of notes [state] carries, null when it carries none.
  PaginatedNotes? _pageFrom(OptimizedNoteState state) => switch (state) {
    OptimizedNoteLoaded(:final paginatedNotes) => paginatedNotes,
    OptimizedNoteContentLoaded(:final previousPaginatedNotes) =>
      previousPaginatedNotes,
    _ => null,
  };

  /// One row, because there is one thing this page can do that its bar does
  /// not already show. It exists at all so the drawer keeps the third of its
  /// three routes here — the app-bar convention ends every overflow menu with
  /// Settings, and `PopupMenuButton.onSelected` runs after the menu route is
  /// gone, so the drawer opens through this page's own key.
  Widget _buildOverflowMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<void>(
      icon: const Icon(Icons.more_vert),
      itemBuilder: (_) => [
        PopupMenuItem<void>(
          onTap: () => _scaffoldKey.currentState?.openDrawer(),
          child: Row(
            children: [
              const Icon(Icons.settings_outlined, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.settings)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotesSliver() {
    return BlocBuilder<OptimizedNoteBloc, OptimizedNoteState>(
      buildWhen: NoteBlocFilters.forFolder(null),
      builder: (context, state) {
        final fresh = _notesFrom(state);
        if (fresh == null) {
          if (_lastNotes.isEmpty) {
            return const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          return _buildList(
            _lastNotes,
            from: null,
            hasMore: false,
            isLoadingMore: false,
          );
        }

        var notes = widget.mode == AllNotesMode.recent
            ? fresh.take(AllNotesPage.recentLimit).toList(growable: false)
            : fresh;
        if (_openNote case final openNote?) {
          notes = openNote.arrangeNotes(
            notes,
            read: _pageFrom(state),
            isCustom: false,
            hasMore: _hasMore(state),
            holds: (_) => true,
          );
        }
        _lastNotes = notes;
        if (_keys case final keys?) {
          _places = {for (final (index, note) in notes.indexed) note.id: index};
          _gone.removeWhere((id) => !_places.containsKey(id));
          keys.update([
            for (final note in notes) note.id,
          ], hasMore: _hasMore(state));
        }
        unawaited(_loadPaths(notes));
        if (PartnerLookReader.mayShare(
          holdsShared: GetIt.I<FolderStorageService>().holdsShared,
        )) {
          _partnerLook.start(asker: state);
        }

        if (notes.isEmpty) return _buildEmptyState(context);

        return _buildList(
          notes,
          from: state is OptimizedNoteLoaded ? state.paginatedNotes : null,
          hasMore: _hasMore(state),
          isLoadingMore: NoteStateHelper.isLoadingMore(state),
        );
      },
    );
  }

  Widget _buildList(
    List<NoteMetadata> notes, {
    required PaginatedNotes? from,
    required bool hasMore,
    required bool isLoadingMore,
  }) {
    final isSeated = _isSeated;
    final list = InfiniteScrollSliver<NoteMetadata>(
      items: notes,
      hasMore: hasMore,
      isLoadingMore: isLoadingMore,
      controller: _scrollController,
      fillsAfter: isSeated ? from : null,
      onLoadMore: _loadMore,
      itemBuilder: (context, metadata, index) => _buildRow(notes, index),
    );
    if (!isSeated) return list;
    return SliverPadding(
      padding: const EdgeInsets.only(
        top: ShellMetrics.listTopPadding,
        bottom: ShellMetrics.listBottomPadding,
      ),
      sliver: list,
    );
  }

  void _loadMore() => context.read<OptimizedNoteBloc>().add(
    const LoadMoreNotes(folderId: null),
  );

  NoteRow _buildRow(List<NoteMetadata> notes, int index) {
    final metadata = notes[index];
    return NoteRow(
      key: ValueKey('note:${metadata.id}'),
      metadata: metadata,
      folderId: metadata.folderId,
      groupPosition: _positionIn(index: index, length: notes.length),
      showPreview: _showNotePreview,
      pathLabel: _pathLabelFor(metadata),
      onReturn: _onRowReturn,
      partnerLook: _partnerLook.value,
      flat: _flatRow(notes, index),
      onMenu: _menuOf(metadata.id),
      onClick: (open) => _keys?.click(metadata.id, open),
    );
  }

  /// The row [id] for what a key does to it, which may be scrolled out of what
  /// is built; null once it is gone.
  NoteRow? _rowOf(String id) => switch (_places[id]) {
    final at? => _buildRow(_lastNotes, at),
    null => null,
  };

  /// Whether the note [id] is one of this list still.
  bool _isListed(String id) => _places.containsKey(id) && !_gone.contains(id);

  void _deleteRow(String? id) {
    if (id == null || !_isListed(id)) return;
    final row = _rowOf(id);
    if (row == null || row.isTheirs) return;
    row.confirmDelete(context, () => _isListed(id));
  }

  /// What the flat row of the [index]th of [notes] is told of its place; null
  /// where rows are cards.
  FlatRow? _flatRow(List<NoteMetadata> notes, int index) {
    final rings = _rings;
    if (rings == null) return null;
    final nextId = index + 1 < notes.length ? notes[index + 1].id : null;
    final openId = _openNote?.id;
    return FlatRow(
      id: notes[index].id,
      rings: rings,
      nextId: nextId,
      isNextFilled: nextId != null && nextId == openId,
      isCurrent: notes[index].id == openId,
    );
  }

  /// The menu of the flat row [id]; null where rows are cards.
  RowMenuOpener? _menuOf(String id) {
    final rings = _rings;
    if (rings == null) return null;
    return (at, actions) => openRowMenu(
      context,
      id: id,
      rings: rings,
      at: at,
      actions: actions,
      isThere: () => _isListed(id),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    if (_isSeated) {
      // A statement, where a folder's hint would ask for a first note: nothing
      // in this list can make one.
      return SliverFillRemaining(
        hasScrollBody: false,
        child: ColumnEmptyState(
          icon: Icons.notes,
          text: AppLocalizations.of(context)!.noteCountLabel(0),
        ),
      );
    }
    final colorScheme = Theme.of(context).colorScheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description_outlined,
                size: 80,
                color: colorScheme.onSurface.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 24),
              Text(
                AppLocalizations.of(context)!.emptyNotesHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  color: colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
