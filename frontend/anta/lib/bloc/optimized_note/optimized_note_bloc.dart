import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../models/note_change.dart';
import '../../models/note_metadata.dart';
import '../../services/note_storage_service.dart';
import 'optimized_note_event.dart';
import 'optimized_note_state.dart';

/// The answer to an [UpdateOptimizedNote] the storage layer refused: the note
/// is gone, or it is a tombstone — a delete merged from another device under
/// an open editor, which the DAO must not write over (record §3.9, M2).
///
/// It is the editor's signal that its text is still only on screen: auto-save
/// keeps it unsaved and the page stays dirty, so the remote delete's handler
/// files the text as a new note instead of closing over it.
class NoteWriteRefusedException implements Exception {
  const NoteWriteRefusedException(this.noteId);

  final String noteId;

  @override
  String toString() => 'NoteWriteRefusedException(noteId: $noteId)';
}

class OptimizedNoteBloc extends Bloc<OptimizedNoteEvent, OptimizedNoteState> {
  final NoteStorageService _storageService;

  String? _currentFolderId;
  int _currentPage = 1;
  int _currentPageSize = NoteStorageService.defaultPageSize;
  NotesSortOrder _currentSortOrder = NotesSortOrder.updatedDesc;
  bool _currentOwnOnly = false;
  PaginatedNotes? _lastPaginatedNotes;
  StreamSubscription<NoteChange>? _changesSubscription;

  /// Answers to [LoadNoteContent] so far — see
  /// [OptimizedNoteContentLoaded.loadSequence].
  int _contentLoads = 0;

  /// The folders a refresh has been asked for but not yet dispatched for.
  ///
  /// A bulk label or delete raises one [NoteChange] per note, and a refresh
  /// re-reads every page the list has — so labelling twenty rows used to cost
  /// twenty full reads of the visible list. Collecting the folders and
  /// flushing them at the end of the tick makes that one read per folder.
  final Set<String?> _pendingRefreshFolders = {};
  Timer? _refreshTimer;

  OptimizedNoteBloc({required NoteStorageService storageService})
    : _storageService = storageService,
      super(OptimizedNoteInitial()) {
    on<LoadNotesPaginated>(_onLoadNotesPaginated);
    on<LoadMoreNotes>(_onLoadMoreNotes);
    on<LoadNoteContent>(_onLoadNoteContent);
    on<CreateOptimizedNote>(_onCreateNote);
    on<UpdateOptimizedNote>(_onUpdateNote);
    on<SetOptimizedNoteLabel>(_onSetNoteLabel);
    on<SetOptimizedNotesLabel>(_onSetNotesLabel);
    on<DeleteOptimizedNote>(_onDeleteNote);
    on<DeleteOptimizedNotes>(_onDeleteNotes);
    on<PreloadNoteContent>(_onPreloadContent);
    on<RefreshNotes>(_onRefreshNotes);
    on<ReturnToNotes>(_onReturnToNotes);
    on<PeekNotes>(_onPeekNotes);

    _changesSubscription = _storageService.changes.listen(_onExternalChange);
  }

  /// Whether the bloc is aimed at [folderId] in [sortOrder], as a folder page
  /// loads it: a page come back in front with nothing marked stale is then
  /// already what the bloc serves, and a pop costs no read.
  bool isAimedAt(String folderId, NotesSortOrder sortOrder) =>
      _currentFolderId == folderId &&
      _currentSortOrder == sortOrder &&
      !_currentOwnOnly;

  /// Whether the list of [folderId] was asked for in another order since a
  /// read in [sortOrder] set out. Events run concurrently, so that read can be
  /// answered before the one in the new order, or after it, and then it would
  /// be the old order that stays, or its failure in place of the new rows: it
  /// is no answer any more.
  bool _isReordered(String? folderId, NotesSortOrder sortOrder) =>
      _currentFolderId == folderId && _currentSortOrder != sortOrder;

  Future<void> _onReturnToNotes(
    ReturnToNotes event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    final overtakesLoad = _isReordered(event.folderId, event.sortOrder);
    _currentFolderId = event.folderId;
    _currentSortOrder = event.sortOrder;
    _currentPageSize = event.pageSize;
    _currentOwnOnly = false;
    _currentPage = event.pages < 1 ? 1 : event.pages;
    try {
      final paginatedNotes = await _loadLoadedPages(
        folderId: event.folderId,
        pages: _currentPage,
      );
      // Aimed elsewhere meanwhile — a subfolder opened the moment the page
      // came back: emitting this folder's rows would leave them as the state
      // that folder's next load-more builds on.
      if (!isAimedAt(event.folderId, event.sortOrder)) return;
      _lastPaginatedNotes = paginatedNotes;
      emit(
        OptimizedNoteLoaded(
          paginatedNotes: paginatedNotes,
          folderId: event.folderId,
        ),
      );
    } catch (e, stackTrace) {
      _logError('Failed to read notes on return', e, stackTrace);
      // The page keeps the rows it has; its next change or pull reads again.
      // It has none where it came back over its own load in another order,
      // whose answer is none any more ([_isReordered]): the failure is the
      // answer. One in this order is still to answer, and another folder's,
      // where one bloc serves every page, took nothing from the page.
      if (state case OptimizedNoteLoading(:final folderId)
          when overtakesLoad &&
              folderId == event.folderId &&
              isAimedAt(event.folderId, event.sortOrder)) {
        emit(
          OptimizedNoteError(
            'Failed to load notes: $e',
            folderId: event.folderId,
          ),
        );
      }
    }
  }

  Future<void> _onPeekNotes(
    PeekNotes event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      await _storageService.initialize();
      event.done.complete(
        await _storageService.loadNotesPaginated(
          folderId: event.folderId,
          sortOrder: event.sortOrder,
        ),
      );
    } catch (e, stackTrace) {
      _logError('Failed to read notes for a covered page', e, stackTrace);
      event.done.completeError(e, stackTrace);
    }
  }

  void _onExternalChange(NoteChange change) {
    final affectsCurrent =
        change.folderId == _currentFolderId ||
        (change.type == NoteChangeType.moved &&
            change.sourceFolderId == _currentFolderId);
    if (affectsCurrent) {
      _scheduleRefresh(_currentFolderId);
    }
  }

  /// Asks for a reload of [folderId], at most once per tick per folder.
  ///
  /// Every path that reloads the list goes through this, the writes' own
  /// post-write refresh included: a bulk write raises its change events *and*
  /// ends in a refresh, and the two used to arrive as N + 1 reads of the same
  /// rows.
  /// A zero-duration [Timer] rather than a microtask: the change events being
  /// coalesced arrive one microtask apart (a broadcast stream delivers them
  /// that way), so a microtask flush would run *between* two of them and
  /// coalesce nothing.
  void _scheduleRefresh(String? folderId) {
    _pendingRefreshFolders.add(folderId);
    _refreshTimer ??= Timer(Duration.zero, () {
      _refreshTimer = null;
      final folders = _pendingRefreshFolders.toList(growable: false);
      _pendingRefreshFolders.clear();
      // A page popped while its own write was in flight closes this bloc
      // before the flush runs, and `add` on a closed bloc throws.
      if (isClosed) return;
      for (final folder in folders) {
        add(RefreshNotes(folderId: folder));
      }
    });
  }

  Future<void> _onLoadNotesPaginated(
    LoadNotesPaginated event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    emit(OptimizedNoteLoading(folderId: event.folderId));

    try {
      await _storageService.initialize();

      // A page asking for its first page again is reloading the list it is
      // already showing — after a pop, a settings change or a note write —
      // not starting a new one. Serving it page 1 alone is what made a
      // paginated list shrink to twenty rows on the way back.
      final continuesCurrentList =
          event.page == 1 &&
          _currentPage > 1 &&
          _currentFolderId == event.folderId &&
          _currentPageSize == event.pageSize &&
          _currentSortOrder == event.sortOrder &&
          _currentOwnOnly == event.ownOnly;

      _currentFolderId = event.folderId;
      _currentPageSize = event.pageSize;
      _currentSortOrder = event.sortOrder;
      _currentOwnOnly = event.ownOnly;
      if (!continuesCurrentList) _currentPage = event.page;

      final paginatedNotes = continuesCurrentList
          ? await _loadLoadedPages(
              folderId: event.folderId,
              pages: _currentPage,
            )
          : await _storageService.loadNotesPaginated(
              folderId: event.folderId,
              page: event.page,
              pageSize: event.pageSize,
              sortOrder: event.sortOrder,
              ownOnly: event.ownOnly,
            );

      if (_isReordered(event.folderId, event.sortOrder)) return;
      _lastPaginatedNotes = paginatedNotes;

      emit(
        OptimizedNoteLoaded(
          paginatedNotes: paginatedNotes,
          folderId: event.folderId,
        ),
      );
    } catch (e, stackTrace) {
      _logError('Failed to load notes', e, stackTrace);
      if (_isReordered(event.folderId, event.sortOrder)) return;
      emit(
        OptimizedNoteError(
          'Failed to load notes: $e',
          folderId: event.folderId,
        ),
      );
    }
  }

  Future<void> _onLoadMoreNotes(
    LoadMoreNotes event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    final currentState = state;

    if (currentState is! OptimizedNoteLoaded) return;
    if (!currentState.paginatedNotes.hasMore) return;
    if (currentState.isLoadingMore) return;

    // The state this page is being appended to, emitted rather than merely
    // captured: this bloc processes events concurrently, so a refresh can
    // land while the read below is in flight, and building the combined
    // state from `currentState` afterwards would put the pre-refresh rows
    // back on screen.
    final loading = currentState.copyWith(
      isLoadingMore: true,
      folderId: event.folderId ?? _currentFolderId,
    );
    emit(loading);

    // Counted up only once the page is actually in hand: a failed read used
    // to leave the counter advanced, so the next load-more skipped the page
    // that had just been missed and the list lost twenty rows for good. And
    // counted from the list this extends, not from [_currentPage]: a refresh
    // that set out before a page arrived and is answered after it leaves the
    // list with fewer pages than were read.
    final nextPage = currentState.paginatedNotes.currentPage + 1;

    try {
      final morePaginatedNotes = await _storageService.loadNotesPaginated(
        folderId: event.folderId ?? _currentFolderId,
        page: nextPage,
        pageSize: _currentPageSize,
        sortOrder: _currentSortOrder,
        ownOnly: _currentOwnOnly,
      );

      // Something else owns the list now, and it re-read every page this one
      // was about to extend.
      if (!identical(state, loading)) return;

      final combinedNotes = [
        ...loading.paginatedNotes.notes,
        ...morePaginatedNotes.notes,
      ];

      final updatedPaginatedNotes = morePaginatedNotes.copyWith(
        notes: combinedNotes,
      );

      _currentPage = nextPage;
      _lastPaginatedNotes = updatedPaginatedNotes;

      emit(
        loading.copyWith(
          paginatedNotes: updatedPaginatedNotes,
          isLoadingMore: false,
          folderId: event.folderId ?? _currentFolderId,
        ),
      );
    } catch (e, stackTrace) {
      _logError('Failed to load more notes', e, stackTrace);
      if (!identical(state, loading)) return;
      emit(
        loading.copyWith(
          isLoadingMore: false,
          folderId: event.folderId ?? _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onLoadNoteContent(
    LoadNoteContent event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      final lazyNote = await _storageService.loadNoteWithContent(event.noteId);

      if (lazyNote == null) {
        emit(
          OptimizedNoteError(
            'Note not found',
            errorType: NoteErrorType.notFound,
            noteId: event.noteId,
          ),
        );
        return;
      }

      emit(
        OptimizedNoteContentLoaded(
          note: lazyNote,
          previousPaginatedNotes: _lastPaginatedNotes,
          folderId: _currentFolderId,
          loadSequence: ++_contentLoads,
        ),
      );
    } catch (e, stackTrace) {
      _logError('Failed to load note content', e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to load note content: $e',
          folderId: _currentFolderId,
          noteId: event.noteId,
        ),
      );
    }
  }

  Future<void> _onCreateNote(
    CreateOptimizedNote event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      final metadata = await _storageService.createNote(
        folderId: event.folderId,
        title: event.title,
        content: event.content,
      );

      emit(OptimizedNoteCreated(metadata: metadata, request: event.completer));
      _scheduleRefresh(event.folderId);
      // After the emit: the editor adopts the id from that state, and who
      // waits here goes on to write under it.
      event.completer?.complete(metadata);
    } catch (e, stackTrace) {
      _logError('Failed to create note', e, stackTrace);
      event.completer?.completeError(e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to create note: $e',
          folderId: event.folderId,
        ),
      );
    }
  }

  Future<void> _onUpdateNote(
    UpdateOptimizedNote event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      final metadata = await _storageService.updateNote(
        noteId: event.noteId,
        title: event.title,
        content: event.content,
        current: event.current,
      );
      // No index update here: the storage change stream marks the note stale
      // and the search index re-reads it at the next search, not on every
      // auto-save of a body that may run to megabytes.

      if (_currentFolderId != null) {
        _scheduleRefresh(_currentFolderId);
      }

      if (metadata == null) {
        // The service refused the write: the note is gone, or a delete merged
        // from another device tombstoned it under an open editor. Reported,
        // not swallowed — completing normally let auto-save stamp the text as
        // saved and the editor close with it (record §3.9, M2 / R2).
        event.completer?.completeError(
          NoteWriteRefusedException(event.noteId),
          StackTrace.current,
        );
        return;
      }
      event.completer?.complete();
    } catch (e, stackTrace) {
      _logError('Failed to update note', e, stackTrace);
      event.completer?.completeError(e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to update note: $e',
          folderId: _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onSetNoteLabel(
    SetOptimizedNoteLabel event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      await _storageService.setNoteLabel(event.noteId, event.label);
      _scheduleRefresh(_currentFolderId);
    } catch (e, stackTrace) {
      _logError('Failed to label note', e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to label note: $e',
          folderId: _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onSetNotesLabel(
    SetOptimizedNotesLabel event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    if (event.noteIds.isEmpty) return;
    try {
      await _storageService.setLabelForNotes(event.noteIds, event.label);
      _scheduleRefresh(_currentFolderId);
    } catch (e, stackTrace) {
      _logError('Failed to label notes', e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to label notes: $e',
          folderId: _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onDeleteNote(
    DeleteOptimizedNote event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    try {
      await _storageService.deleteNote(event.noteId);

      _scheduleRefresh(_currentFolderId);
    } catch (e, stackTrace) {
      _logError('Failed to delete note', e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to delete note: $e',
          folderId: _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onDeleteNotes(
    DeleteOptimizedNotes event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    if (event.noteIds.isEmpty) return;
    try {
      await _storageService.deleteNotes(event.noteIds);

      _scheduleRefresh(_currentFolderId);
    } catch (e, stackTrace) {
      _logError('Failed to delete notes', e, stackTrace);
      emit(
        OptimizedNoteError(
          'Failed to delete notes: $e',
          folderId: _currentFolderId,
        ),
      );
    }
  }

  Future<void> _onPreloadContent(
    PreloadNoteContent event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    if (event.noteIds.isEmpty) return;
    _storageService.preloadContent(event.noteIds);
  }

  Future<void> _onRefreshNotes(
    RefreshNotes event,
    Emitter<OptimizedNoteState> emit,
  ) async {
    final folderId = event.folderId ?? _currentFolderId;
    final sortOrder = _currentSortOrder;
    final paginatedNotes = await _loadLoadedPages(
      folderId: folderId,
      pages: folderId == _currentFolderId ? _currentPage : 1,
    );

    if (_isReordered(folderId, sortOrder)) return;
    _lastPaginatedNotes = paginatedNotes;

    emit(
      OptimizedNoteLoaded(paginatedNotes: paginatedNotes, folderId: folderId),
    );
  }

  /// Re-reads every page the list already has, as one query.
  ///
  /// A reload used to ask for page 1 alone, so a list scrolled to its third
  /// page came back holding twenty rows — All notes visibly shrank on the way
  /// back from a note, and the offset clamped to the top with it. Asking for
  /// `pageSize * pages` in one statement keeps the rows that were there and
  /// leaves `hasMore` answering about the same boundary the next
  /// [LoadMoreNotes] will read from.
  Future<PaginatedNotes> _loadLoadedPages({
    required String? folderId,
    required int pages,
  }) async {
    final loaded = pages < 1 ? 1 : pages;
    final result = await _storageService.loadNotesPaginated(
      folderId: folderId,
      page: 1,
      pageSize: _currentPageSize * loaded,
      sortOrder: _currentSortOrder,
      ownOnly: _currentOwnOnly && folderId == _currentFolderId,
    );
    return result.copyWith(currentPage: loaded);
  }

  void _logError(String message, Object error, StackTrace stackTrace) {
    debugPrint('\n╔══════════════════════════════════════════════════════════');
    debugPrint('║ [OptimizedNoteBloc] $message');
    debugPrint('║ Error: $error');
    debugPrint('╠══════════════════════════════════════════════════════════');
    debugPrint('║ Stack trace:');
    debugPrintStack(stackTrace: stackTrace, maxFrames: 10);
    debugPrint('╚══════════════════════════════════════════════════════════\n');
  }

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    _changesSubscription?.cancel();
    _storageService.dispose();
    return super.close();
  }
}
