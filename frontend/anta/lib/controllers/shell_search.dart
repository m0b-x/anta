import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import '../bloc/search/search_bloc.dart';
import '../models/folder_change.dart';
import '../models/item_label.dart';
import '../models/nav_destination.dart';
import '../models/note_change.dart';
import '../models/search_scope.dart';
import '../services/folder_search_service.dart';
import '../services/folder_storage_service.dart';
import '../services/note_storage_service.dart';
import '../services/shell_controller.dart';
import 'open_note.dart';

/// The search of the Mac's window: the field at the end of its toolbar, and
/// what it found, which takes the place of the notes list it began in (N7 of
/// `docs/macos-notes.md`).
///
/// A search is on from the first letter in the field until the field is empty
/// again. It covers the list only once it has an answer, so that the list goes
/// and what was found comes in one frame, and it keeps an answer until the
/// next is there. The list beneath stays as it was the whole time.
///
/// Which notes were found, and in what order, is said by an answer alone. What
/// each has to show is the note's own: a hit follows its note as it is written
/// here or on another device, and goes when the note does.
///
/// Each search has a [SearchBloc] of its own, which goes with it: nothing that
/// is answered later finds its way into the next one.
class ShellSearch extends ChangeNotifier {
  ShellSearch(
    this._shell, {
    required this.resultsPage,
    required this.openAllNotes,
    required this.keysToList,
  }) {
    _shell
      ..addListener(_onShell)
      ..listPicked.addListener(_onListPicked)
      ..onSearchAsked = find;
    _openNote.addListener(refresh);
  }

  final ShellController _shell;
  late final OpenNote _openNote = OpenNote(_shell);

  /// The page of what was found, for the list column.
  final Widget Function(ShellSearch search) resultsPage;

  /// Picks All notes, for a section that has no list. Completes when the page
  /// is gone again, or once it is clear that it will not come.
  final Future<void> Function() openAllNotes;

  /// Has the page now on top of the list column take the keys.
  final VoidCallback keysToList;

  final TextEditingController text = TextEditingController();
  final FocusNode focus = FocusNode(debugLabel: 'Search');

  /// Has the first of what was found take the keys; false where nothing was.
  /// The page's to set, null while there is none.
  bool Function()? toHits;

  SearchBloc? _bloc;
  List<StreamSubscription<Object>> _heard = const [];
  FolderScope? _folder;
  SearchState? _found;

  /// Whether the full search was asked last, and not what follows the typing.
  bool _isInFull = false;

  /// The notes that went since the search began, which an answer that is on its
  /// way may still have among its own.
  final Set<String> _gone = {};

  /// The notes written since what is shown of them was read, and whether the
  /// folders were.
  final Set<String> _written = {};
  bool _areFoldersWritten = false;

  /// Those of them that an answer on its way may have read before: they are
  /// read again once it is there.
  final Set<String> _writtenMeanwhile = {};
  bool _areFoldersWrittenMeanwhile = false;
  bool _isReading = false;

  /// The page over the list, and the list it covers or is to cover.
  ColumnEntry? _entry;
  ColumnEntry? _list;

  /// Whether a page was picked for the column that [_entry] leaves by.
  bool _isPicked = false;

  /// What is to be done once a notes list is there.
  VoidCallback? _owed;
  bool _isDisposed = false;

  bool get isOn => _bloc != null;

  /// What was asked last, whose scope and colours are the strip's to show
  /// before their answer is there; null while no search is on.
  SearchState? get asked => _bloc?.state;

  /// The last answer; null before the first.
  SearchState? get found => _found;

  /// The folder the search began in, which it can be narrowed to; null where
  /// it began in no folder.
  FolderScope? get folder => _folder;

  bool get _hasList => _shell.stackOf(ShellColumn.list).isNotEmpty;

  /// The person changed what is in the field.
  void onChanged(String query) {
    if (query.trim().isEmpty) {
      // Spaces alone stay in the field: they may be how a query begins.
      _end(empties: false);
      return;
    }
    if (!isOn) _begin();
    _ask(query, inFull: false);
  }

  void onSubmitted(String query) {
    if (query.trim().isEmpty) return;
    if (!isOn) _begin();
    _ask(query, inFull: true);
  }

  void _ask(String query, {required bool inFull}) {
    _isInFull = inFull;
    _bloc?.add(inFull ? SearchSubmitted(query) : SearchQueryChanged(query));
  }

  /// Asks for what is in the field once more, for the notes written since the
  /// last answer to be found by what is in them now, and to stand where that
  /// puts them.
  void refresh() {
    if (_found != null) _ask(text.text, inFull: _isInFull);
  }

  /// Has the field take the keys with all that is written in it selected, for
  /// the next letter to begin another query. With All notes as the section
  /// where there is no list.
  void open() => _whereAListIs(() {
    text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.text.length,
    );
    _takeKeys();
  });

  /// Searches all notes for [query] in full and at once, as a tag that is
  /// tapped asks for it, with All notes as the section where there is no list.
  /// In place of the search that is on, if one is. With nothing to look for
  /// the field has the keys and no more.
  void find(String query) => _whereAListIs(() {
    if (query.trim().isNotEmpty) {
      text.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
      _begin();
      _ask(query, inFull: true);
    }
    _takeKeys();
  });

  /// After the frame, for the field may only come with it, and behind what a
  /// page that comes with it asks for: a list its keys, a route that goes its
  /// own.
  void _takeKeys() {
    SchedulerBinding.instance
      ..addPostFrameCallback(
        (_) => scheduleMicrotask(() {
          if (!_isDisposed) focus.requestFocus();
        }),
      )
      ..scheduleFrame();
  }

  void _whereAListIs(VoidCallback then) {
    if (_hasList) {
      then();
      return;
    }
    _owed = then;
    unawaited(
      openAllNotes().then((_) {
        if (identical(_owed, then)) _owed = null;
      }),
    );
  }

  void narrowTo(SearchScope scope) => _bloc?.add(SearchScopeChanged(scope));

  void toggleLabel(ItemLabel label) {
    final labels = {...?asked?.labels};
    if (!labels.remove(label)) labels.add(label);
    _bloc?.add(SearchLabelsChanged(labels));
  }

  /// Ends the search from the field or from what was found, and gives the keys
  /// to the list, on the row they were on.
  void escape() {
    _end();
    keysToList();
  }

  /// Empties the field, which keeps the keys.
  void clear() {
    _end();
    focus.requestFocus();
  }

  void _begin() {
    final list = _entry == null
        ? _shell.stackOf(ShellColumn.list).lastOrNull
        : _list;
    if (list == null) return;
    _list = list;
    _shell.picked?.onCancel();
    _folder = _folderOf(list);
    _closeBloc();
    final notes = GetIt.I<NoteStorageService>();
    final folders = GetIt.I<FolderStorageService>();
    final bloc = _bloc = SearchBloc(
      searchService: GetIt.I<FolderSearchService>(),
      noteService: notes,
      folderService: folders,
    );
    _heard = [
      bloc.stream.listen(_onState),
      notes.changes.listen(_onNote),
      folders.changes.listen(_onFolder),
    ];
    bloc
      ..add(const SearchOpened())
      // The colours again: the first query calls off what opening reads.
      ..add(const SearchLabelsPrimed());
  }

  /// By the name on the list's bar: the place has the one it was opened with.
  static FolderScope? _folderOf(ColumnEntry list) => switch (list.destination) {
    NavDestination(
      kind: NavDestinationKind.folder,
      :final folderId?,
      :final title,
    ) =>
      FolderScope(folderId: folderId, name: list.title.value ?? title),
    _ => null,
  };

  void _onState(SearchState state) {
    if (!state.isSearching &&
        state.phase != SearchPhase.idle &&
        state.query.trim().isNotEmpty) {
      _found = _withoutGone(state);
      if (_entry == null) {
        // One that began while the answer was on its way: a read for all rows.
        _shell.picked?.onCancel();
        _entry = _shell.showFound(resultsPage(this));
      }
      _written.addAll(_writtenMeanwhile);
      _writtenMeanwhile.clear();
      _areFoldersWritten |= _areFoldersWrittenMeanwhile;
      _areFoldersWrittenMeanwhile = false;
      unawaited(_readWritten());
    }
    notifyListeners();
  }

  void _onNote(NoteChange change) {
    final id = change.noteId;
    if (change.type == NoteChangeType.deleted) {
      _gone.add(id);
      _show(_found);
      return;
    }
    _gone.remove(id);
    _written.add(id);
    if (asked?.isSearching ?? false) _writtenMeanwhile.add(id);
    unawaited(_readWritten());
  }

  void _onFolder(FolderChange change) {
    if (change.type == FolderChangeType.labelled) return;
    _areFoldersWritten = true;
    if (asked?.isSearching ?? false) _areFoldersWrittenMeanwhile = true;
    unawaited(_readWritten());
  }

  /// Shows [found] in the place of the last answer, which it is but for what
  /// some of its notes have to show.
  void _show(SearchState? found) {
    if (found == null) return;
    final shown = _withoutGone(found);
    if (shown == _found) return;
    _found = shown;
    notifyListeners();
  }

  SearchState _withoutGone(SearchState found) {
    bool isThere(SearchResult hit) => !_gone.contains(hit.metadata.id);
    if (found.titleHits.followedBy(found.contentHits).every(isThere)) {
      return found;
    }
    return found.copyWith(
      titleHits: found.titleHits.where(isThere).toList(),
      contentHits: found.contentHits.where(isThere).toList(),
    );
  }

  /// Reads what was written of what is shown, and all that is written while it
  /// does. A save is what is heard of, and no keystroke before it.
  Future<void> _readWritten() async {
    if (_isReading) return;
    _isReading = true;
    try {
      while (_written.isNotEmpty || _areFoldersWritten) {
        final areFoldersWritten = _areFoldersWritten;
        final notes = {..._written};
        _areFoldersWritten = false;
        _written.clear();
        final bloc = _bloc;
        if (bloc == null) continue;
        if (areFoldersWritten) await _readFolder(bloc);
        await _readHits(bloc, notes, withAllPaths: areFoldersWritten);
      }
    } catch (e, st) {
      debugPrint('[ShellSearch] what was found is not read again: $e\n$st');
    } finally {
      _isReading = false;
    }
  }

  Future<void> _readHits(
    SearchBloc bloc,
    Set<String> written, {
    required bool withAllPaths,
  }) async {
    final found = _found;
    if (found == null || !identical(bloc, _bloc)) return;
    final notes = GetIt.I<NoteStorageService>();
    final hits = found.titleHits.followedBy(found.contentHits).toList();
    final fresh = <String, SearchResult>{};
    for (final hit in hits) {
      final id = hit.metadata.id;
      if (!written.contains(id)) continue;
      final note = await notes.getNoteMetadata(id);
      if (note == null) {
        _gone.add(id);
        continue;
      }
      fresh[id] = SearchResult(
        metadata: note,
        matches: FolderSearchService.matchesIn(
          found.query,
          title: note.title,
          text: found.phase == SearchPhase.full
              ? await notes.loadNoteContent(id)
              : note.preview,
        ),
        relevanceScore: hit.relevanceScore,
      );
    }
    SearchResult freshest(SearchResult hit) => fresh[hit.metadata.id] ?? hit;
    final folderIds = {
      for (final hit in withAllPaths ? hits.map(freshest) : fresh.values)
        hit.metadata.folderId,
    };
    final paths = folderIds.isEmpty
        ? const <String, List<String>>{}
        : await GetIt.I<FolderStorageService>().folderPathSegments(folderIds);
    final now = _found;
    if (now == null || !identical(bloc, _bloc)) return;
    // The answer to another query came meanwhile, and was read after this.
    if (now.query != found.query || now.phase != found.phase) return;
    _show(
      now.copyWith(
        titleHits: now.titleHits.map(freshest).toList(),
        contentHits: now.contentHits.map(freshest).toList(),
        folderPaths: {...now.folderPaths, ...paths},
      ),
    );
  }

  /// The folder the search can be narrowed to by the name it has now; let go
  /// of where it is gone, for there is nothing to narrow to.
  Future<void> _readFolder(SearchBloc bloc) async {
    final folder = _folder;
    if (folder == null) return;
    final now = await GetIt.I<FolderStorageService>().getFolderById(
      folder.folderId,
      includeDeleted: false,
    );
    if (!identical(bloc, _bloc) || !identical(folder, _folder)) return;
    if (now?.name == folder.name) return;
    _folder = now == null
        ? null
        : FolderScope(folderId: folder.folderId, name: now.name);
    if (now == null) narrowTo(const SearchScope.everywhere());
    notifyListeners();
  }

  void _onListPicked() {
    if (!isOn) return;
    if (_entry == null) {
      _end(keysToList: focus.hasFocus);
    } else {
      _isPicked = true;
    }
  }

  void _onShell() {
    if (!isOn) {
      if (_owed case final owed? when _hasList) {
        _owed = null;
        owed();
      }
      return;
    }
    final pages = _shell.stackOf(ShellColumn.list);
    if (_entry case final entry?) {
      if (pages.contains(entry)) return;
      _entry = null;
      _end(keysToList: focus.hasFocus || !_isPicked);
    } else if (pages.lastOrNull case final top?
        when top.isSearch || identical(top, _list)) {
      // As it was, or its own page, which is told of before it is known here.
    } else {
      _end(keysToList: focus.hasFocus);
    }
  }

  void _end({bool empties = true, bool keysToList = false}) {
    if (empties) text.clear();
    if (!isOn) return;
    final entry = _entry;
    _entry = _list = null;
    _folder = null;
    _found = null;
    _isPicked = false;
    _closeBloc();
    if (entry != null) {
      ColumnSeat(_shell, ShellColumn.list, entry).leave();
    }
    if (keysToList) this.keysToList();
    notifyListeners();
  }

  void _closeBloc() {
    for (final subscription in _heard) {
      unawaited(subscription.cancel());
    }
    unawaited(_bloc?.close());
    _heard = const [];
    _bloc = null;
    _gone.clear();
    _written.clear();
    _writtenMeanwhile.clear();
    _areFoldersWritten = _areFoldersWrittenMeanwhile = false;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shell
      ..removeListener(_onShell)
      ..listPicked.removeListener(_onListPicked);
    if (_shell.onSearchAsked == find) _shell.onSearchAsked = null;
    _openNote.dispose();
    _closeBloc();
    text.dispose();
    focus.dispose();
    super.dispose();
  }
}
