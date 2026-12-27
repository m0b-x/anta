part of '../optimized_note_editor_page.dart';

/// What this device does to the open note from outside its page: the list
/// beside it renames, moves or deletes it, and its folder is renamed. Only a
/// page in a column of the Mac's shell listens (E4 of `docs/macos-editor.md`);
/// a list on the phone is never on screen with the note, and a page on a route
/// shows the note as it opened it.
mixin _NoteEditorBeside on _NoteEditorRemote {
  /// The folders' changes, for the menu's first row; null on a route.
  StreamSubscription<FolderChange>? _folderChanges;

  /// Whether a change of the note's row has been heard of: the first load may
  /// have been read before it, and says nothing new then.
  bool _hasHeardOfRow = false;

  /// Every change of a note, the page's own writes among them.
  void _onNoteChange(NoteChange change) {
    if (_isSeated && _isInItsDatabase() && _shows(change.noteId)) {
      if (!change.remote) return _follow(change);
      if (change.note case final merged?) {
        _hasHeardOfRow = true;
        _saves.rowMergedAs(merged.title);
      }
    }
    _onStorageChange(change);
  }

  void _follow(NoteChange change) {
    switch (change.type) {
      case NoteChangeType.deleted:
        _leaveDeletedHere();
      case NoteChangeType.updated:
      case NoteChangeType.moved:
        if (change.note case final row?) _followRow(row.title, row.folderId);
      case NoteChangeType.created:
      case NoteChangeType.labelled:
        break;
    }
  }

  /// The row holds [title] and lies in [folderId], by a write of the page's
  /// own as often as not: nothing is done for what the page has already.
  void _followRow(String title, String folderId) {
    _hasHeardOfRow = true;
    if (_saves.adoptRename(title) && title != _titleController.text) {
      // Not the listener's to hear, which would save it as an edit.
      _titleController.removeListener(_onTextChanged);
      setState(() => _titleController.text = title);
      _titleController.addListener(_onTextChanged);
    }
    _takeFolder(folderId);
  }

  /// The row as the first load read it: a list opens a note by the row it
  /// shows, which a rename or a move of a moment before may not have reached.
  /// A title typed since is the later word; the folder is the row's all the
  /// same.
  void _followLoadedRow(NoteMetadata loaded) {
    if (!_isSeated || _hasHeardOfRow) return;
    if (_saves.isSavedTitle(_titleController.text)) {
      return _followRow(loaded.title, loaded.folderId);
    }
    _saves.rowReadAs(loaded.title);
    _takeFolder(loaded.folderId);
  }

  /// Goes as after the page's own Delete ([_NoteEditorNoteActions._deleteNote]),
  /// at once and in silence, whatever lies over it: the delete was the user's.
  /// The saves go off first, or the text would be kept as a new note.
  void _leaveDeletedHere() {
    _isExiting = true;
    _saves.disableSaves();
    PageSeat.of(context)?.leave();
  }

  /// The note's folder has another name, by a sync as well.
  void _onFolderChange(FolderChange change) {
    if (change.type != FolderChangeType.updated) return;
    if (change.folderId != _folderId) return;
    final name = change.folder?.name;
    if (name == null || name == _folderName) return;
    setState(() => _folderName = name);
  }
}
