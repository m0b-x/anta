import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import '../bloc/search/search_bloc.dart';
import '../models/item_label.dart';
import '../models/nav_destination.dart';
import '../models/search_scope.dart';
import '../services/folder_search_service.dart';
import '../services/folder_storage_service.dart';
import '../services/note_storage_service.dart';
import '../services/shell_controller.dart';

/// The search of the Mac's window: the field at the end of its toolbar, and
/// what it found, which takes the place of the notes list it began in (N7 of
/// `docs/macos-notes.md`).
///
/// A search is on from the first letter in the field until the field is empty
/// again. It covers the list only once it has an answer, so that the list goes
/// and what was found comes in one frame, and it keeps an answer until the
/// next is there. The list beneath stays as it was the whole time.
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
  }

  final ShellController _shell;

  /// The page of what was found, for the list column.
  final Widget Function(ShellSearch search) resultsPage;

  /// Picks All notes, for a section that has no list. Completes when the page
  /// is gone again, or once it is clear that it will not come.
  final Future<void> Function() openAllNotes;

  /// Has the page now on top of the list column take the keys.
  final VoidCallback keysToList;

  final TextEditingController text = TextEditingController();
  final FocusNode focus = FocusNode(debugLabel: 'Search');

  SearchBloc? _bloc;
  StreamSubscription<SearchState>? _states;
  FolderScope? _folder;
  SearchState? _found;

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
    _bloc?.add(SearchQueryChanged(query));
  }

  void onSubmitted(String query) {
    if (query.trim().isEmpty) return;
    if (!isOn) _begin();
    _bloc?.add(SearchSubmitted(query));
  }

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
      _bloc?.add(SearchSubmitted(query));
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
    final bloc = _bloc = SearchBloc(
      searchService: GetIt.I<FolderSearchService>(),
      noteService: GetIt.I<NoteStorageService>(),
      folderService: GetIt.I<FolderStorageService>(),
    );
    _states = bloc.stream.listen(_onState);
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
      _found = state;
      if (_entry == null) {
        // One that began while the answer was on its way: a read for all rows.
        _shell.picked?.onCancel();
        _entry = _shell.showFound(resultsPage(this));
      }
    }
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
    unawaited(_states?.cancel());
    unawaited(_bloc?.close());
    _states = null;
    _bloc = null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shell
      ..removeListener(_onShell)
      ..listPicked.removeListener(_onListPicked);
    if (_shell.onSearchAsked == find) _shell.onSearchAsked = null;
    _closeBloc();
    text.dispose();
    focus.dispose();
    super.dispose();
  }
}
