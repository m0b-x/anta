import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/search/search_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/shell_metrics.dart';
import '../controllers/list_commands.dart';
import '../controllers/list_keys.dart';
import '../controllers/open_note.dart';
import '../controllers/partner_look_reader.dart';
import '../controllers/shell_search.dart';
import '../l10n/app_localizations.dart';
import '../models/note_metadata.dart';
import '../models/search_scope.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/folder_search_service.dart';
import '../services/folder_storage_service.dart';
import '../utils/search_marks.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/content_rows.dart';
import '../widgets/flat_row.dart';
import '../widgets/list_column_body.dart';
import '../widgets/note_row.dart';
import '../widgets/search_hit_row.dart';
import '../widgets/search_scope_strip.dart';
import '../widgets/search_surface.dart';
import '../widgets/toolbar_title.dart';
import '../widgets/unified_app_bars.dart';

/// What the search of the Mac's window found, in the place of the notes list
/// it began in: a list like that one, whose rows are opened, renamed, moved
/// and deleted as they are there, and are picked by nothing.
///
/// The search is [ShellSearch]'s, and so is the end of it: the page has no way
/// back of its own, for the field it is the answer to is still there.
class SearchResultsPage extends StatefulWidget {
  const SearchResultsPage({super.key, required this.search});

  final ShellSearch search;

  @override
  State<SearchResultsPage> createState() => _SearchResultsPageState();
}

class _SearchResultsPageState extends State<SearchResultsPage> {
  final ScrollController _scroll = ScrollController();
  final RingedRows _rings = RingedRows();
  final OpenNote _openNote = OpenNote(AppNavigator.shell!);

  late final ListKeys _keys = ListKeys(
    rings: _rings,
    scroll: _scroll,
    openId: () => _openNote.id,
    onLoadMore: () {},
    onOpen: (id) => _rowOf(id)?.open(context),
    onMenu: (id, at) => _rowOf(id)?.openMenu(at),
    onDelete: _deleteRow,
    onAbove: _search.focus.requestFocus,
  );

  late final ListCommands _commands = ListCommands(
    keys: _keys,
    openId: () => _openNote.id,
    rowOf: _rowOf,
    isListed: _isThere,
  );

  late final PartnerLookReader _partnerLook = PartnerLookReader()
    ..addListener(_onChanged);

  /// The answer that is drawn, whether there may be more, and where what it
  /// was asked for stands in its notes. The search may have let go of its own
  /// in the frame that takes the page away.
  late SearchState _found = widget.search.found!;

  /// The notes of [_found] by their id, for what is asked of one at each read
  /// of the menu bar.
  late Map<String, NoteMetadata> _notes = _notesOf(_found);
  late bool _isCut = widget.search.isCut;
  late SearchMarks _marks = ShellSearch.marksOf(_found);

  ShellSearch get _search => widget.search;

  @override
  void initState() {
    super.initState();
    _search
      ..addListener(_onSearch)
      ..toHits = _keys.enter;
    _openNote.addListener(_onOpenNote);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sayCount());
  }

  @override
  void dispose() {
    _search.removeListener(_onSearch);
    if (_search.toHits == _keys.enter) _search.toHits = null;
    _openNote.dispose();
    _keys.dispose();
    _rings.dispose();
    _partnerLook.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearch() {
    final found = _search.found;
    if (found == null) return;
    final isOfAnother = _isOfAnother(found);
    if (isOfAnother && _scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _found = found;
      _notes = _notesOf(found);
      _isCut = _search.isCut;
      _marks = ShellSearch.marksOf(found);
    });
    if (isOfAnother) _sayCount();
  }

  /// How many there are. Beside a folder that the search is not narrowed to
  /// with where they are from, for the chip would be taken for that.
  String _countLabel(AppLocalizations l10n) {
    final count = _hits.length;
    final notes = _isCut
        ? l10n.noteCountOrMore(count)
        : l10n.noteCountLabel(count);
    return count > 0 && _search.folder != null && _found.scope is! FolderScope
        ? l10n.notesInAllFolders(notes)
        : notes;
  }

  /// Says how many there are, for whoever types and does not see it: nothing
  /// that has the keys has changed. Once an answer, and not again as its rows
  /// follow their notes.
  void _sayCount() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        _found.hasResults ? _countLabel(l10n) : l10n.noSearchResults,
        Directionality.of(context),
      ),
    );
  }

  /// Whether [found] answers something else than what is drawn, and not the
  /// same once more.
  bool _isOfAnother(SearchState found) =>
      found.query != _found.query ||
      found.phase != _found.phase ||
      found.scope != _found.scope ||
      !setEquals(found.labels, _found.labels);

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onOpenNote() {
    _keys.followOpen();
    _onChanged();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    _search.escape();
    return KeyEventResult.handled;
  }

  static Iterable<SearchResult> _hitsOf(SearchState found) =>
      found.titleHits.followedBy(found.contentHits);

  static Map<String, NoteMetadata> _notesOf(SearchState found) => {
    for (final hit in _hitsOf(found)) hit.metadata.id: hit.metadata,
  };

  Iterable<SearchResult> get _hits => _hitsOf(_found);

  bool _isThere(String id) => _notes.containsKey(id);

  /// The note [id] as the row of a list, for what is done to it; null once it
  /// is gone. The menu and the questions it asks are that row's.
  NoteRow? _rowOf(String? id) {
    final note = _notes[id];
    if (note == null) return null;
    return NoteRow(
      metadata: note,
      folderId: note.folderId,
      groupPosition: RowGroupPosition.single,
      partnerLook: _partnerLook.value,
      onReturn: () {},
      flat: FlatRow(id: note.id, rings: _rings),
      onMenu: (at, actions) => openRowMenu(
        context,
        id: note.id,
        rings: _rings,
        at: at,
        actions: actions,
        isThere: () => _isThere(note.id),
      ),
    );
  }

  void _deleteRow(String? id) {
    final row = _rowOf(id);
    if (row == null || row.isTheirs) return;
    row.confirmDelete(context, () => _isThere(row.metadata.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ground = Theme.of(context).colorScheme.rowGroup;
    _keys.update([for (final hit in _hits) hit.metadata.id], hasMore: false);
    if (PartnerLookReader.mayShare(
      holdsShared: GetIt.I<FolderStorageService>().holdsShared,
    )) {
      _partnerLook.start(asker: _found);
    }
    // The home route tells the scopes of all its pages of a back, and this one
    // is the top one for as long as it is there.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _search.escape();
      },
      // What acts on a row, and no more: the list beneath has the rest, and it
      // is not the one that is seen.
      child: AppCommandScope(
        commands: {
          ..._commands.answers(context),
          AppCommandId.refreshList: AppCommandBinding(invoke: _search.refresh),
        },
        child: _buildPage(l10n, ground),
      ),
    );
  }

  Widget _buildPage(AppLocalizations l10n, Color ground) {
    return Scaffold(
      backgroundColor: ground,
      appBar: UnifiedAppBar.main(
        automaticallyImplyLeading: false,
        backgroundColor: ground,
        excludeHeaderSemantics: true,
        labelsBack: false,
        pageTitle: l10n.search,
        title: ToolbarTitle(title: l10n.search, subtitle: _countLabel(l10n)),
      ),
      body: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: ListColumnBody(
          controller: _scroll,
          pinned: [
            if (SearchScopeStrip.shows(
              folder: _search.folder,
              labelsInUse: _found.labelsInUse,
            ))
              _buildStrip(),
          ],
          child: Focus.withExternalFocusNode(
            focusNode: _keys.node,
            autofocus: true,
            includeSemantics: false,
            child: CustomScrollView(
              controller: _scroll,
              slivers: _buildSlivers(l10n),
            ),
          ),
        ),
      ),
    );
  }

  /// What is picked in it shows at once, and what there is to pick with the
  /// answer.
  Widget _buildStrip() {
    final asked = _search.asked ?? _found;
    final folder = _search.folder;
    return SearchScopeStrip(
      folder: folder,
      isFolderOn: asked.scope is FolderScope,
      labelsInUse: _found.labelsInUse,
      selectedLabels: asked.labels,
      onFolder: (isOn) => _search.narrowTo(
        isOn && folder != null ? folder : const SearchScope.everywhere(),
      ),
      onLabel: _search.toggleLabel,
    );
  }

  List<Widget> _buildSlivers(AppLocalizations l10n) {
    final SearchState(:titleHits, :contentHits) = _found;
    // As on the phone: a full search answered before the index of the texts
    // caught up says so, and is run again once it has.
    final notice = _found.phase == SearchPhase.full && _found.stillIndexing
        ? SliverToBoxAdapter(
            child: SearchIndexingNotice(
              // With the air of a section round it, or it is read as a line of
              // the label beneath it.
              padding: EdgeInsets.fromLTRB(
                ShellMetrics.listTextInset,
                0,
                ShellMetrics.listTextInset,
                RowMetrics.groupGap,
              ),
            ),
          )
        : null;
    const above = SliverToBoxAdapter(
      child: SizedBox(height: ShellMetrics.listTopPadding),
    );
    if (!_found.hasResults) {
      return [
        if (notice != null) ...[above, notice],
        SliverFillRemaining(
          hasScrollBody: false,
          child: ColumnEmptyState(
            icon: Icons.search_off_rounded,
            text: l10n.noSearchResults,
          ),
        ),
      ];
    }
    final hasBoth = titleHits.isNotEmpty && contentHits.isNotEmpty;
    return [
      above,
      ?notice,
      for (final (label, hits) in [
        (l10n.titlesSection, titleHits),
        (l10n.inTextSection, contentHits),
      ])
        if (hits.isNotEmpty) ...[
          if (hasBoth)
            SliverToBoxAdapter(
              child: ContentSectionHeader(label: label, isFlat: true),
            ),
          SliverList.builder(
            itemCount: hits.length,
            itemBuilder: (context, index) => _buildRow(hits, index),
          ),
        ],
      const SliverToBoxAdapter(
        child: SizedBox(height: ShellMetrics.listBottomPadding),
      ),
    ];
  }

  Widget _buildRow(List<SearchResult> hits, int index) {
    final hit = hits[index];
    final id = hit.metadata.id;
    final nextId = index + 1 < hits.length ? hits[index + 1].metadata.id : null;
    final openId = _openNote.id;
    return SearchHitRow(
      key: ValueKey('hit:$id'),
      hit: hit,
      marks: _marks,
      folderName: _found.folderPaths[hit.metadata.folderId]?.lastOrNull,
      flat: FlatRow(
        id: id,
        rings: _rings,
        nextId: nextId,
        isNextFilled: nextId != null && nextId == openId,
        isCurrent: id == openId,
      ),
      position: hits.length == 1
          ? RowGroupPosition.single
          : index == 0
          ? RowGroupPosition.first
          : index == hits.length - 1
          ? RowGroupPosition.last
          : RowGroupPosition.middle,
      partnerLook: _partnerLook.value,
      onTap: () => _keys.click(id, () => _rowOf(id)?.open(context)),
      onSecondaryClick: (at) => _rowOf(id)?.openMenu(at),
    );
  }
}
