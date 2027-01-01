import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../models/folder.dart';
import '../models/nav_destination.dart';
import '../models/note_metadata.dart';
import '../services/note_storage_service.dart';
import '../services/shell_controller.dart';
import '../utils/held_order.dart';

/// The note open beside a notes list of the Mac's shell, and the order the
/// list's rows are held in while one is (N3 of `docs/macos-notes.md`).
///
/// Tells only of another note, or none: most of what moves in the shell is
/// nothing to the list. A page on a route has none of these.
class OpenNote extends ChangeNotifier {
  OpenNote(this._shell) {
    _shell.addListener(_look);
    _id = _topmost;
  }

  final ShellController _shell;
  bool _isDisposed = false;
  String? _id;

  /// Null while the detail holds no note, and for a new one, whose page has no
  /// destination until it is opened again.
  String? get id => _id;

  final HeldOrder<Folder> folders = HeldOrder((folder) => folder.id);
  final HeldOrder<NoteMetadata> notes = HeldOrder((note) => note.id);

  /// The open note's row where [_beyondRead], the list's last, left it out:
  /// read for itself, and null once it is gone.
  NoteMetadata? _beyond;
  Object? _beyondRead;
  int _beyondGeneration = 0;

  /// A page over the note, a chart of it, hides it and does not take its
  /// place: the row stays the open one.
  String? get _topmost {
    for (final entry in _shell.stackOf(ShellColumn.detail).reversed) {
      if (entry.destination case NavDestination(
        kind: NavDestinationKind.note,
        :final noteId?,
      )) {
        return noteId;
      }
    }
    return null;
  }

  void _look() {
    final id = _topmost;
    if (id == _id) return;
    folders.release();
    notes.release(written: _id);
    _id = id;
    _beyond = null;
    _beyondRead = null;
    notifyListeners();
  }

  /// Has both groups take the order they are read in, as the person asked by a
  /// Refresh ([HeldOrder.release]).
  void release({bool isAnswered = false}) {
    folders.release(isAnswered: isAnswered);
    notes.release(isAnswered: isAnswered);
  }

  /// A write of the note [noteId] was announced. The list's own read brings it,
  /// but for a row that read leaves out: with the same rows in it as before it
  /// is not even heard of.
  void heard(String noteId) {
    notes.heard(noteId);
    if (_beyond?.id == noteId) unawaited(_readBeyond(noteId));
  }

  /// [isCustom] says that the person put the rows in their order. That one is
  /// never held: a save moves nothing in it, while another device's drag does,
  /// and the next drag here would write the order before it back.
  List<Folder> arrangeFolders(
    List<Folder> rows, {
    required Object? read,
    required bool isCustom,
  }) => folders.arrange(rows, read: read, isHeld: _id != null && !isCustom);

  /// [isCustom] as for [arrangeFolders].
  ///
  /// [hasMore] says that [rows] are not all there are: the order they are read
  /// in may then have put the open note among those that are not loaded, as
  /// one sorted by the oldest first is at its first save. Its row stays for as
  /// long as the note is one the list [holds].
  List<NoteMetadata> arrangeNotes(
    List<NoteMetadata> rows, {
    required Object? read,
    required bool isCustom,
    required bool hasMore,
    required bool Function(NoteMetadata note) holds,
  }) => notes.arrange(
    rows,
    read: read,
    isHeld: _id != null && !isCustom,
    beyond: !hasMore
        ? null
        : (row) {
            if (row.id != _id) return null;
            if (!identical(read, _beyondRead)) {
              _beyondRead = read;
              _beyond = row;
              unawaited(_readBeyond(row.id));
            }
            final stored = _beyond;
            return stored != null && holds(stored) ? stored : null;
          },
  );

  Future<void> _readBeyond(String noteId) async {
    final generation = ++_beyondGeneration;
    final NoteMetadata? stored;
    try {
      stored = await GetIt.I<NoteStorageService>().getNoteMetadata(noteId);
    } catch (e, st) {
      debugPrint('[OpenNote] note not read: $e\n$st');
      return;
    }
    if (_isDisposed || generation != _beyondGeneration) return;
    if (_id != noteId || stored == _beyond) return;
    _beyond = stored;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shell.removeListener(_look);
    super.dispose();
  }
}
