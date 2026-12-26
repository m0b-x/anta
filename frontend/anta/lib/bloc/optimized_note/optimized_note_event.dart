import 'dart:async';

import 'package:equatable/equatable.dart';
import '../../models/item_label.dart';
import '../../models/note_metadata.dart';
import '../../services/note_storage_service.dart';

abstract class OptimizedNoteEvent extends Equatable {
  const OptimizedNoteEvent();

  @override
  List<Object?> get props => [];
}

class LoadNotesPaginated extends OptimizedNoteEvent {
  final String? folderId;
  final int page;
  final int pageSize;
  final NotesSortOrder sortOrder;

  /// Leave out the notes the partner shares: Recent
  /// (`NoteStorageService.loadNotesPaginated`).
  final bool ownOnly;

  const LoadNotesPaginated({
    this.folderId,
    this.page = 1,
    this.pageSize = 20,
    this.sortOrder = NotesSortOrder.updatedDesc,
    this.ownOnly = false,
  });

  @override
  List<Object?> get props => [folderId, page, pageSize, sortOrder, ownOnly];
}

class LoadMoreNotes extends OptimizedNoteEvent {
  final String? folderId;

  const LoadMoreNotes({this.folderId});

  @override
  List<Object?> get props => [folderId];
}

class LoadNoteContent extends OptimizedNoteEvent {
  final String noteId;

  const LoadNoteContent(this.noteId);

  @override
  List<Object?> get props => [noteId];
}

class CreateOptimizedNote extends OptimizedNoteEvent {
  final String folderId;
  final String title;
  final String content;

  /// Completed with the stored note's metadata once it is in the database and
  /// the state announcing it is out; completed with the error when the create
  /// failed. That state carries it back ([OptimizedNoteCreated.request]), and
  /// an asker whose bloc closed meanwhile has the id from here alone.
  final Completer<NoteMetadata?>? completer;

  const CreateOptimizedNote({
    required this.folderId,
    required this.title,
    required this.content,
    this.completer,
  });

  @override
  List<Object?> get props => [folderId, title, content];
}

class UpdateOptimizedNote extends OptimizedNoteEvent {
  final String noteId;
  final String? title;
  final String? content;

  /// The metadata the editor holds for the note, handed to
  /// `NoteStorageService.updateNote` so the save keeps its share flags and
  /// never reads the share census on the typing path; null reads it when
  /// it was dropped.
  final NoteMetadata? current;
  final Completer<void>? completer;

  // ignore: prefer_const_constructors_in_immutables
  UpdateOptimizedNote({
    required this.noteId,
    this.title,
    this.content,
    this.current,
    this.completer,
  });

  @override
  List<Object?> get props => [noteId, title, content];
}

/// Writes one note's colour label. Separate from [UpdateOptimizedNote]
/// because a label is not a title or a body: it skips the duplicate-title
/// check and the search re-index, neither of which a colour can affect.
class SetOptimizedNoteLabel extends OptimizedNoteEvent {
  final String noteId;
  final ItemLabel label;

  const SetOptimizedNoteLabel({required this.noteId, required this.label});

  @override
  List<Object?> get props => [noteId, label];
}

/// Labels a whole selection as one unit: one statement, one reload — the
/// shape [DeleteOptimizedNotes] uses for the same reason.
class SetOptimizedNotesLabel extends OptimizedNoteEvent {
  final List<String> noteIds;
  final ItemLabel label;

  const SetOptimizedNotesLabel({required this.noteIds, required this.label});

  @override
  List<Object?> get props => [noteIds, label];
}

class DeleteOptimizedNote extends OptimizedNoteEvent {
  final String noteId;

  const DeleteOptimizedNote(this.noteId);

  @override
  List<Object?> get props => [noteId];
}

/// Deletes a whole selection as one unit: one transaction, one reload. The
/// per-item event issued in a loop cost a full page reload per picked row.
class DeleteOptimizedNotes extends OptimizedNoteEvent {
  final List<String> noteIds;

  const DeleteOptimizedNotes(this.noteIds);

  @override
  List<Object?> get props => [noteIds];
}

/// Warms the content cache for rows the user is about to open. Carries no
/// state of its own — it exists so a page can ask through the bloc instead of
/// reaching past it into the repository.
class PreloadNoteContent extends OptimizedNoteEvent {
  final List<String> noteIds;

  const PreloadNoteContent(this.noteIds);

  @override
  List<Object?> get props => [noteIds];
}

class RefreshNotes extends OptimizedNoteEvent {
  final String? folderId;

  const RefreshNotes({this.folderId});

  @override
  List<Object?> get props => [folderId];
}

/// A folder page back in front asking for its own notes again: the bloc is
/// aimed at [folderId] in [sortOrder] and the [pages] the page had loaded
/// are re-read as one statement, straight to Loaded. A [LoadNotesPaginated]
/// would pass through Loading, which empties the count's notes half and
/// starts the list over at page one; and a folder page under a subfolder's
/// would stay deaf to its own notes, since the bloc answers only the folder
/// it is aimed at.
class ReturnToNotes extends OptimizedNoteEvent {
  final String folderId;
  final NotesSortOrder sortOrder;
  final int pages;
  final int pageSize;

  const ReturnToNotes({
    required this.folderId,
    required this.sortOrder,
    required this.pages,
    this.pageSize = 20,
  });

  @override
  List<Object?> get props => [folderId, sortOrder, pages, pageSize];
}

/// Reads [folderId]'s first page of notes in [sortOrder] and answers through
/// [done], for a folder page that is not in front: the bloc emits nothing
/// and stays aimed where it is. See `PeekFolders`.
class PeekNotes extends OptimizedNoteEvent {
  final String folderId;
  final NotesSortOrder sortOrder;
  final Completer<PaginatedNotes> done;

  // ignore: prefer_const_constructors_in_immutables
  PeekNotes({
    required this.folderId,
    required this.sortOrder,
    required this.done,
  });

  @override
  List<Object?> get props => [folderId, sortOrder];
}
