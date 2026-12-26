import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/folder.dart';
import '../../models/folder_change.dart';
import '../../models/note_change.dart';
import '../../services/folder_storage_service.dart';
import '../../services/note_storage_service.dart';
import 'sidebar_folders_event.dart';
import 'sidebar_folders_state.dart';

export 'sidebar_folders_event.dart';
export 'sidebar_folders_state.dart';

/// The folders of the Mac's sidebar, two levels of them with their note
/// counts, and which are unfolded (N11 of `docs/macos-notes.md`).
///
/// It lives as long as the window and follows both change streams by itself,
/// whichever page or device made the change. Nothing is patched in: a change
/// has everything read again, once a burst, so that whatever a merge announces
/// ends as a fresh read does. A database switch comes with the share facts,
/// which it changes at once.
class SidebarFoldersBloc
    extends Bloc<SidebarFoldersEvent, SidebarFoldersState> {
  SidebarFoldersBloc({
    required FolderStorageService folders,
    required NoteStorageService notes,
  }) : _folders = folders,
       _notes = notes,
       super(const SidebarFoldersInitial()) {
    on<LoadSidebarFolders>(_onLoad);
    on<SelectSidebarFolder>(_onSelect);
    on<FoldSidebarFolder>(_onFold);
    _subscriptions = [
      folders.changes.listen((change) {
        if (change.type != FolderChangeType.labelled) _readSoon();
      }),
      notes.changes.listen((change) {
        if (_mayMoveACount(change)) _readSoon();
      }),
      folders.shareFactsChanged.listen((_) => _readSoon()),
    ];
  }

  /// How long after a change the folders are read, so that a burst has them
  /// read once.
  @visibleForTesting
  static const Duration debounce = Duration(milliseconds: 120);

  final FolderStorageService _folders;
  final NoteStorageService _notes;
  late final List<StreamSubscription<void>> _subscriptions;
  Timer? _debounce;

  /// How many reads have set out, and the number of the newest one that was
  /// answered: what an older one brings after it comes too late. One that
  /// failed has overtaken none.
  int _reads = 0;
  int _answered = 0;

  /// Whether the read that set out last has failed: what is shown may be old
  /// then, or nothing at all.
  bool _isBehind = false;

  /// The folder of the selected section, and the one it was last shown under:
  /// that one is unfolded once for it, and stays as the user folds it then.
  String? _selected;
  String? _shownUnder;

  /// An `updated` of this device is an auto-save, or a rename; one of a merge
  /// is also how a note comes back that was deleted.
  static bool _mayMoveACount(NoteChange change) => switch (change.type) {
    NoteChangeType.labelled => false,
    NoteChangeType.updated => change.remote,
    _ => true,
  };

  void _readSoon() {
    _debounce?.cancel();
    _debounce = Timer(debounce, () => add(const LoadSidebarFolders()));
  }

  @override
  Future<void> close() async {
    _debounce?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }

  Future<void> _onLoad(
    LoadSidebarFolders event,
    Emitter<SidebarFoldersState> emit,
  ) async {
    _debounce?.cancel();
    final read = ++_reads;
    try {
      final folders = await _folders.loadAllFolders();
      final byParent = <String?, List<Folder>>{};
      for (final folder in folders) {
        (byParent[folder.parentId] ??= []).add(folder);
      }
      final tops = byParent[null] ?? const <Folder>[];
      final counts = await _folders.getNoteCountsWithDescendants([
        for (final top in tops) ...[
          top.id,
          for (final folder in byParent[top.id] ?? const <Folder>[]) folder.id,
        ],
      ]);
      final allNotesCount = await _notes.getNoteCount(null);
      if (read < _answered || emit.isDone) return;
      _answered = read;
      if (read == _reads) _isBehind = false;

      SidebarFolder listed(Folder folder, {List<Folder> inIt = const []}) =>
          SidebarFolder(
            id: folder.id,
            name: folder.name,
            noteCount: counts[folder.id] ?? 0,
            fromPartner: folder.fromPartner,
            subfolders: [
              for (final subfolder in inIt.toList()..sort(_byName))
                listed(subfolder),
            ],
          );
      List<SidebarFolder> group(
        bool Function(Folder top) isIn,
        Comparator<Folder> order,
      ) => [
        for (final top in tops.where(isIn).toList()..sort(order))
          listed(top, inIt: byParent[top.id] ?? const []),
      ];

      final before = state;
      final there = {for (final folder in folders) folder.id};
      emit(
        _withSelectedShown(
          SidebarFoldersLoaded(
            own: group((top) => !top.fromPartner, _byName),
            partners: group((top) => top.fromPartner, _byNameInAnyCase),
            allNotesCount: allNotesCount,
            unfolded: before is SidebarFoldersLoaded
                ? before.unfolded.intersection(there)
                : const {},
          ),
        ),
      );
    } catch (e, st) {
      // What is shown stays; the next change reads again, and so does the
      // next folder that is picked.
      if (read == _reads) _isBehind = true;
      debugPrint('[SidebarFoldersBloc] folders not read: $e\n$st');
    }
  }

  void _onSelect(SelectSidebarFolder event, Emitter<SidebarFoldersState> emit) {
    if (event.folderId == _selected) return;
    _selected = event.folderId;
    _shownUnder = null;
    if (_isBehind) add(const LoadSidebarFolders());
    if (state case final SidebarFoldersLoaded loaded) {
      emit(_withSelectedShown(loaded));
    }
  }

  void _onFold(FoldSidebarFolder event, Emitter<SidebarFoldersState> emit) {
    if (state case final SidebarFoldersLoaded loaded) {
      emit(
        loaded.withUnfolded(
          event.isUnfolded
              ? {...loaded.unfolded, event.folderId}
              : loaded.unfolded.difference({event.folderId}),
        ),
      );
    }
  }

  /// [loaded] with the folder unfolded that the selected one is in, as that
  /// one is selected and as it comes to lie there: at a launch the section is
  /// known before the folders are, and a move gives it another place.
  SidebarFoldersLoaded _withSelectedShown(SidebarFoldersLoaded loaded) {
    final under = loaded.topOver(_selected);
    if (under == _shownUnder) return loaded;
    _shownUnder = under;
    return under == null
        ? loaded
        : loaded.withUnfolded({...loaded.unfolded, under});
  }

  /// The Name sort of a list of folders (`FolderDao`): by code point, as
  /// SQLite compares text, where Dart's own comparison goes by UTF-16 and has
  /// an emoji before some letters.
  static int _byName(Folder a, Folder b) => _inOrder(a, b, a.name, b.name);

  /// The order of the partner's group on Root's list, `NOCASE` in SQLite:
  /// the case of A to Z alone is let go.
  static int _byNameInAnyCase(Folder a, Folder b) =>
      _inOrder(a, b, _withoutCase(a.name), _withoutCase(b.name));

  static int _inOrder(Folder a, Folder b, String aName, String bName) {
    final aRunes = aName.runes.iterator;
    final bRunes = bName.runes.iterator;
    while (true) {
      final aGoesOn = aRunes.moveNext();
      final bGoesOn = bRunes.moveNext();
      if (!aGoesOn || !bGoesOn) {
        if (aGoesOn != bGoesOn) return aGoesOn ? 1 : -1;
        return a.id.compareTo(b.id);
      }
      final order = aRunes.current.compareTo(bRunes.current);
      if (order != 0) return order;
    }
  }

  static final RegExp _capital = RegExp('[A-Z]');

  static String _withoutCase(String name) =>
      name.replaceAllMapped(_capital, (match) => match[0]!.toLowerCase());
}
