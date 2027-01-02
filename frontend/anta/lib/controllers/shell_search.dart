import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import '../bloc/search/search_bloc.dart';
import '../constants/search_constants.dart';
import '../models/folder_change.dart';
import '../models/item_label.dart';
import '../models/nav_destination.dart';
import '../models/note_change.dart';
import '../models/note_metadata.dart';
import '../models/search_scope.dart';
import '../services/folder_search_service.dart';
import '../services/folder_storage_service.dart';
import '../services/note_storage_service.dart';
import '../services/shell_controller.dart';
import '../utils/search_marks.dart';
import 'open_note.dart';

/// The search of the Mac's window: the field at the end of its toolbar, and
/// what it found, which takes the place of the notes list it began in (N7 of
/// `docs/macos-notes.md`).
///
/// A search is on from the first thing in the field that can be looked for,
/// two letters of a word or a tag, until the field is empty again. It covers
/// the list only once it has an answer, so that the list goes and what was
/// found comes in one frame, and it keeps an answer until the next is there: a
/// search that failed has none, and neither has a single letter as it is
/// typed. The list beneath stays as it was the whole time.
///
/// Which notes were found, and in what order, is said by an answer alone. What
/// each has to show is the note's own: a hit follows its note as it is written
/// here or on another device, and goes when the note does. Where an answer
/// does not have the words that a note was found by, its text is read for
/// them.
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

  /// Picks All notes, for a section that lists no notes. Completes when the page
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

  /// What was asked last. The bloc may still wait for more to be typed.
  String _query = '';

  SearchState? _found;
  bool _isCut = false;

  /// The rows of the last answer as the bloc has them, which tell a new one
  /// from the same with something else about it.
  List<SearchResult>? _answered;

  /// The notes that went since the search began, which an answer that is on its
  /// way may still have among its own.
  final Set<String> _gone = {};

  /// What is still to be read for what is shown: the notes written since they
  /// were read, the folders' names if one was, and the notes whose answer does
  /// not have what they were found by, in the order of their rows.
  final Set<String> _written = {};
  bool _areFoldersWritten = false;
  List<String> _untold = const [];
  bool _isReading = false;

  /// What was written since the last answer. The next one may have read it
  /// before that, so it is read again once that is there.
  final Set<String> _writtenSince = {};
  bool _areFoldersWrittenSince = false;

  /// The notes that could not be read. They are tried again with the next that
  /// are read, and not at once, for one may fail every time.
  final Set<String> _unread = {};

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

  /// Whether there may be more of [found] than are listed.
  bool get isCut => _isCut;

  /// The folder the search began in, which it can be narrowed to; null where
  /// it began in no folder.
  FolderScope? get folder => _folder;

  /// Where what [found] is the answer to stands in a text of its notes.
  static SearchMarks marksOf(SearchState found) =>
      SearchMarks(found.query, isFull: found.phase == SearchPhase.full);

  /// The person changed what is in the field.
  void onChanged(String query) {
    if (QuickQuery.parse(query).isEmpty) {
      // It stays in the field, for it may be how a query begins, and the last
      // answer stays until the field is empty.
      if (_found == null || query.trim().isEmpty) _end(empties: false);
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
    _query = query;
    _bloc?.add(inFull ? SearchSubmitted(query) : SearchQueryChanged(query));
  }

  /// Asks what was asked last once more, for the notes written since the last
  /// answer to be found by what is in them now, and to stand where that puts
  /// them.
  void refresh() {
    final asked = this.asked;
    if (_found == null || asked == null) return;
    _ask(
      _query,
      inFull: asked.phase == SearchPhase.full && asked.query == _query,
    );
  }

  /// Has the field take the keys with all that is written in it selected, for
  /// the next letter to begin another query. With All notes as the section
  /// where no notes are listed.
  void open() => _whereAListIs(() {
    text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.text.length,
    );
    _takeKeys();
  });

  /// Searches all notes for [query] in full and at once, as a tag that is
  /// tapped asks for it, with All notes as the section where no notes are
  /// listed.
  /// In place of the search that is on, if one is.
  ///
  /// The field has the keys then with [takesKeys], and where All notes took
  /// the place of what had them. Else they stay where they are: in the note
  /// that was read, beside what is found. With nothing to look for the field
  /// has the keys and no more.
  void find(String query, {required bool takesKeys}) {
    final hadNotes = _shell.listsNotes;
    _whereAListIs(() {
      final isAsked = query.trim().isNotEmpty;
      if (isAsked) {
        text.value = TextEditingValue(
          text: query,
          selection: TextSelection.collapsed(offset: query.length),
        );
        _begin();
        _ask(query, inFull: true);
      }
      if (takesKeys || !hadNotes || !isAsked) _takeKeys();
    });
  }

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

  /// Calls [then] where the field is, or comes with the next frame: what
  /// keeps it away goes first ([ShellController.makeRoomForSearch]); never where
  /// that stays.
  void _whereAListIs(VoidCallback then) {
    if (_shell.listsNotes) {
      _shell.makeRoomForSearch(onRoom: then);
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
    // What an earlier search found lies over its list, which may be another
    // than that one began in: a folder can go from under it.
    final list = _shell
        .stackOf(ShellColumn.list)
        .where((page) => !page.isSearch)
        .lastOrNull;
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
      hitLimit: SearchConstants.windowHitLimit,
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
        !state.hasFailed &&
        state.phase != SearchPhase.idle &&
        state.query.trim().isNotEmpty) {
      if (identical(state.titleHits, _answered)) {
        // The colours there are to pick, which are read beside it.
        _found = _found?.copyWith(labelsInUse: state.labelsInUse);
      } else {
        _onAnswer(state);
      }
    }
    notifyListeners();
  }

  void _onAnswer(SearchState answer) {
    _answered = answer.titleHits;
    _isCut = _hitsOf(answer).length >= SearchConstants.windowHitLimit;
    final found = _found = _withoutGone(_withTexts(answer));
    final marks = marksOf(found);
    _untold = [
      for (final hit in _hitsOf(found))
        if (!marks.isTold(hit)) hit.metadata.id,
    ];
    if (_entry == null) {
      // One that began while the answer was on its way: a read for all rows.
      _shell.picked?.onCancel();
      _entry = _shell.showFound(resultsPage(this));
    }
    _written.addAll(_writtenSince);
    _writtenSince.clear();
    _areFoldersWritten |= _areFoldersWrittenSince;
    _areFoldersWrittenSince = false;
    unawaited(_readOn());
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
    _writtenSince.add(id);
    unawaited(_readOn());
  }

  void _onFolder(FolderChange change) {
    if (change.type == FolderChangeType.labelled) return;
    _areFoldersWritten = _areFoldersWrittenSince = true;
    unawaited(_readOn());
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

  static Iterable<SearchResult> _hitsOf(SearchState found) =>
      found.titleHits.followedBy(found.contentHits);

  static SearchState _withHits(
    SearchState found,
    SearchResult Function(SearchResult hit) shown,
  ) => found.copyWith(
    titleHits: found.titleHits.map(shown).toList(),
    contentHits: found.contentHits.map(shown).toList(),
  );

  SearchState _withoutGone(SearchState found) {
    bool isThere(SearchResult hit) => !_gone.contains(hit.metadata.id);
    if (_hitsOf(found).every(isThere)) return found;
    return found.copyWith(
      titleHits: found.titleHits.where(isThere).toList(),
      contentHits: found.contentHits.where(isThere).toList(),
    );
  }

  /// [answer] with the texts that were read for the last one, where it is of
  /// the same query and the notes are as they were: their rows would go
  /// without until they are read again.
  SearchState _withTexts(SearchState answer) {
    final last = _found;
    if (last == null ||
        last.query != answer.query ||
        last.phase != answer.phase) {
      return answer;
    }
    final shown = {for (final hit in _hitsOf(last)) hit.metadata: hit};
    return _withHits(answer, (hit) => shown[hit.metadata] ?? hit);
  }

  /// Reads what is still to be read for what is shown, and all that comes to
  /// it meanwhile. A save is what is heard of, and no keystroke before it.
  Future<void> _readOn() async {
    if (_isReading) return;
    _isReading = true;
    _written.addAll(_unread);
    _unread.clear();
    try {
      while (_written.isNotEmpty || _areFoldersWritten || _untold.isNotEmpty) {
        final bloc = _bloc;
        if (bloc == null) break;
        final areFoldersWritten = _areFoldersWritten;
        final written = {..._written};
        final untold = _untold.take(SearchConstants.windowTextsAtOnce).toSet();
        _areFoldersWritten = false;
        _written.clear();
        _untold = _untold.skip(SearchConstants.windowTextsAtOnce).toList();
        if (areFoldersWritten) await _readFolder(bloc);
        await _readHits(
          bloc,
          written: written,
          untold: untold,
          withAllPaths: areFoldersWritten,
        );
      }
    } finally {
      _isReading = false;
    }
  }

  Future<void> _readHits(
    SearchBloc bloc, {
    required Set<String> written,
    required Set<String> untold,
    required bool withAllPaths,
  }) async {
    final found = _found;
    if (found == null || !identical(bloc, _bloc)) return;
    final notes = GetIt.I<NoteStorageService>();
    final hits = _hitsOf(found).toList();
    final fresh = <String, SearchResult>{};
    for (final hit in hits) {
      final id = hit.metadata.id;
      final isWritten = written.contains(id);
      if (!isWritten && !untold.contains(id)) continue;
      try {
        final note = isWritten ? await notes.getNoteMetadata(id) : hit.metadata;
        if (note == null) {
          _gone.add(id);
        } else {
          fresh[id] = await _readHit(note, hit, found);
        }
      } catch (e, st) {
        debugPrint('[ShellSearch] a note is not read again: $e\n$st');
        _unread.add(id);
      }
    }
    SearchResult freshest(SearchResult hit) => fresh[hit.metadata.id] ?? hit;
    final paths = await _pathsOf({
      for (final hit in withAllPaths ? hits.map(freshest) : fresh.values)
        hit.metadata.folderId,
    });
    final now = _found;
    if (now == null || !identical(bloc, _bloc)) return;
    // The answer to another query came meanwhile, and was read after this.
    if (now.query != found.query || now.phase != found.phase) return;
    _show(
      _withHits(
        now,
        freshest,
      ).copyWith(folderPaths: {...now.folderPaths, ...paths}),
    );
  }

  /// [hit] as [note] is now, with where it was [found] in its text unless its
  /// title and its preview say all of it.
  Future<SearchResult> _readHit(
    NoteMetadata note,
    SearchResult hit,
    SearchState found,
  ) async {
    SearchResult withPlace(SearchMatch? place) => SearchResult(
      metadata: note,
      matches: [?place],
      relevanceScore: hit.relevanceScore,
    );
    final marks = marksOf(found);
    final bare = withPlace(null);
    if (found.phase != SearchPhase.full && marks.isTold(bare)) return bare;
    final text = await GetIt.I<NoteStorageService>().loadNoteContent(note.id);
    return withPlace(marks.placeIn(text, title: note.title));
  }

  Future<Map<String, List<String>>> _pathsOf(Set<String> folderIds) async {
    if (folderIds.isEmpty) return const {};
    try {
      return await GetIt.I<FolderStorageService>().folderPathSegments(
        folderIds,
      );
    } catch (e, st) {
      debugPrint('[ShellSearch] the folders are not read again: $e\n$st');
      return const {};
    }
  }

  /// The folder the search can be narrowed to by the name it has now; let go
  /// of where it is gone, for there is nothing to narrow to.
  Future<void> _readFolder(SearchBloc bloc) async {
    final folder = _folder;
    if (folder == null) return;
    final String? name;
    try {
      final now = await GetIt.I<FolderStorageService>().getFolderById(
        folder.folderId,
        includeDeleted: false,
      );
      name = now?.name;
    } catch (e, st) {
      debugPrint('[ShellSearch] the folder is not read again: $e\n$st');
      return;
    }
    if (!identical(bloc, _bloc) || !identical(folder, _folder)) return;
    if (name == folder.name) return;
    _folder = name == null
        ? null
        : FolderScope(folderId: folder.folderId, name: name);
    if (name == null) narrowTo(const SearchScope.everywhere());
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
      if (_owed case final owed? when _shell.listsNotes) {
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
    _isCut = false;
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
    _answered = null;
    _gone.clear();
    _written.clear();
    _writtenSince.clear();
    _unread.clear();
    _untold = const [];
    _areFoldersWritten = _areFoldersWrittenSince = false;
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
