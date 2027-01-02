part of '../optimized_note_editor_page.dart';

/// What the bar and its ⋮ menu do to the note: saving on the way out,
/// opening its folder, moving, labelling, copying, deleting, exporting,
/// opening its chart, renaming, and jumping to an edge.
mixin _NoteEditorNoteActions on _NoteEditorRemote {
  /// The reading position, then the note, awaited until the database has it.
  /// A new note gets there in two writes: its create, then what was typed
  /// while that was out. Its position and its counters' presses go last, for
  /// they are stored under the id the create gave it.
  Future<void> _saveBeforeExit() async {
    _contentFocusNode.unfocus();
    final isNew = _saves.effectiveNoteId == null;
    try {
      await _saveCurrentPosition();
    } catch (e) {
      debugPrint('[NoteEditor] position not saved before exit: $e');
    }
    await _saves.saveBeforeExit();
    if (!isNew) return;
    await _saves.flush();
    if (!mounted) return;
    await Future.wait([_saveCurrentPosition(), ?_pressesFiled]);
  }

  /// Whether the page's own title and text are stored, in its note or, where
  /// that is gone, in a new one. What it owes of another device's text is no
  /// part of it: [_handOverUnwritten] passes that on.
  bool get _isWritten =>
      _readOnly || (_saves.isWritten && !_holdsDeletedNotesText);

  /// Whether the shell can take the page out of its column. Over another
  /// database too: nothing of it can be stored there, a page that stayed for
  /// that might never go, and what it holds waits in the [LateNoteWriter].
  bool get _mayLeave => _isWritten || !_isInItsDatabase();

  /// How often a way out writes again because someone typed meanwhile.
  static const int _leaveRounds = 3;

  /// What the Mac's shell asks before it takes the page out of its column:
  /// the way out's steps without the pop, and true once [_mayLeave]. The page
  /// stays on false, so unlike an exit it keeps the keys.
  ///
  /// [_isExiting] is not set: the page may stay after its yes too, and its
  /// note deleted elsewhere meanwhile still has to close it.
  Future<bool> _writeToLeave() async {
    if (!_askedToLeave.isCompleted) _askedToLeave.complete();
    try {
      for (var round = 0; round < _leaveRounds && !_mayLeave; round++) {
        await _flushNoteThenItsOwn();
        // Gone by itself, and what it held is [_handOverUnwritten]'s.
        if (!mounted) return true;
        if (_saves.writeFailed || !await _keepOwnText()) break;
        if (!mounted) return true;
      }
    } catch (e) {
      debugPrint('[NoteEditor] not written before leaving: $e');
    } finally {
      _askedToLeave = Completer<void>();
    }
    if (!mounted || _mayLeave) return true;
    CustomSnackbar.showError(
      _messageContext,
      AppLocalizations.of(context)!.noteKeptOpenUnsaved,
      withToolbarOffset: _barIsDocked,
    );
    return false;
  }

  /// The text of a note that is gone, kept as a new one now, ahead of what
  /// another device's changes left to file; whether none is left to keep.
  Future<bool> _keepOwnText() async {
    if (_saves.isRefused) {
      await _keepTextAsNewNote(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: _saves.effectiveNoteId!,
          folderId: _folderId,
        ),
      );
    }
    for (final filing in List.of(_unfiled)) {
      if (filing.keepsText && _unfiled.contains(filing)) await _attempt(filing);
    }
    return !_holdsDeletedNotesText;
  }

  /// What the [UnsavedWorkRegistry] runs: the page's writes, then what a synced
  /// change left to file, or the row of a deleted note refused, and whatever
  /// was typed over that.
  ///
  /// First the claim: a write now could land under the merge that is out, and
  /// no page would be there to put the text back over it. What it was made to
  /// is dealt with before the write too, for that leaves the text to be written
  /// over the merged one.
  Future<void> _flushAndFile() async {
    // A claim made before another database was open ends with the look at the
    // row, and with no announcement: there is none to wait for.
    if (_isUnsettled && _isInItsDatabase()) await _settle();
    // Over another database there is nothing to wait for either.
    while (_claim != null && !_isUnsettled && _isInItsDatabase()) {
      await _claim!.future;
      await _remoteWork;
    }
    if (!mounted) return;
    await _flushUnsavedWork();
    // After the write, which it never delays: that one may have gone over a
    // text just merged, whose page of changes is announced a moment later. The
    // app would end in between, and the text never come again.
    await _announcing;
    if (!mounted || (_remoteBusy == 0 && _unfiled.isEmpty)) return;
    await _remoteWork;
    if (mounted) await _retryUnfiled();
    if (mounted) await _flushUnsavedWork();
  }

  /// From `dispose`: whatever is unwritten even now goes to a writer that
  /// outlives the page. Of the page's own text there is nothing after an exit
  /// or a yes to the shell; a seat taken away unasked, a route removed without
  /// a pop and an exit whose write failed leave it. A merge the page has not
  /// dealt with goes there whichever way the page went, for one of the two
  /// texts would be lost under the other: a copy not filed, a change still to
  /// be handled, and the claim on one that is not announced yet.
  ///
  /// Even a page that is written, and claimed nothing, hands one on while a
  /// change of its note is committed and not announced yet: its text may have
  /// landed over it. One with a write still out listens until that has landed
  /// and what is being announced by then is over, with a claim as without one:
  /// the write may wait behind a merge not committed by now, or go over one
  /// announced before it.
  ///
  /// Over another database as well, where the writer holds it all until the
  /// page's own is back; of a database that was deleted nothing is left to keep.
  ///
  /// The app always has the writer. A suite that takes its tree down with
  /// text typed, and wants none of it written, registers none.
  void _handOverUnwritten() {
    final note = _saves.takeUnwritten();
    final undealtWith = _undealtWith();
    final announcing = _announcing;
    if (note == null &&
        undealtWith.isEmpty &&
        _claim == null &&
        announcing == null) {
      return;
    }
    if (DatabaseLifecycle.isGone(_database)) return;
    if (!GetIt.I.isRegistered<LateNoteWriter>()) {
      debugPrint('[NoteEditor] closed unwritten, and no LateNoteWriter is up');
      return;
    }
    final writer = GetIt.I<LateNoteWriter>();
    final strings = _strings!;
    final noteId = _saves.effectiveNoteId;
    final notice = _keptNotice(strings, noteId);
    // The notice a page still up shows itself, over whatever is in front.
    void tellKept() {
      final context = AppNavigator.navigatorKey.currentContext;
      if (context != null) CustomSnackbar.show(context, notice);
    }

    final keptBeside = note == null
        ? null
        : writer.write(
            (
              title: note.title,
              content: note.content,
              isWriting: note.isWriting,
              settled: () => _settledWithFilings(note),
            ),
            noteId: noteId,
            folderId: _folderId,
            onKept: tellKept,
            database: _database,
          );
    // Asked by several, and tried once.
    late final isKept = _isTextKept(noteId, keptBeside);
    LateMerge mergeInto(String id, {required bool claimed}) => (
      noteId: id,
      held: _contentController.text,
      claimed: claimed,
      copy: _conflictCopier(
        strings,
        title: _titleController.text,
        folderId: _folderId,
      ),
      keptBeside: isKept,
      onKept: tellKept,
    );
    // Whether a write of the page's went over a merge: one that landed since the
    // page had [landings] of them. The text the note holds says less: what is
    // asked late may find another over it.
    bool Function(String? body) goneOver(int landings) =>
        (_) => _saves.bodyLandings > landings;
    for (final (arrival, filing) in undealtWith) {
      final merged = arrival.change.noteId;
      writer.fileMerge(
        // The text of a page that has moved on is in its new note.
        mergeInto(merged, claimed: arrival.claimed && merged == noteId),
        arrival.change,
        arrived: _newsOf(arrival),
        filed: filing == null
            ? null
            : () async {
                await filing.attempt;
                return !_unfiled.contains(filing);
              },
        overwritten: goneOver(arrival.since.landings),
        database: _database,
      );
    }
    if (noteId == null) return;
    final claimed = _claim != null;
    final until = note == null
        ? (claimed ? null : announcing)
        : note.settled().then((_) => OpenNoteRegistry.announcing(noteId));
    if (!claimed && (until == null || !_isInItsDatabase())) return;
    // One stored by now, of which the page knows how it stood then. Any that is
    // stored later comes over all the page has.
    final untold = _untoldMerge;
    final atMerge = _lastMerge;
    final isBaseline = _baselineNow;
    writer.awaitMerge(
      mergeInto(noteId, claimed: claimed),
      database: _database,
      isPast: claimed && _hasMissedChanges,
      until: until,
      overwritten: goneOver(switch (untold) {
        _? => atMerge.landings,
        null when claimed => _claimLandings,
        null => _saves.bodyLandings,
      }),
      isKnown: (text) =>
          isBaseline(text) ||
          (untold != null &&
              identical(OpenNoteRegistry.announcing(noteId), untold) &&
              atMerge.isBasedOn(text)),
    );
  }

  /// Whether the text of a page that went from [noteId] is a note of its own
  /// already: by the filing it had under way for a deleted one, which holds it
  /// or has the rest written into it, or because [keptBeside] says so.
  Future<bool> _isTextKept(String? noteId, Future<bool>? keptBeside) async {
    for (final filing in List.of(_unfiled)) {
      if (filing.keepsText) await filing.attempt;
    }
    final kept = _keptAs;
    if (kept != null && kept.note.id != noteId) return true;
    return await keptBeside ?? false;
  }

  /// Where [note] belongs once the page's writes are over, and its filing of a
  /// deleted note's text too, after which nothing else can still store it: a
  /// page that is gone files no more.
  Future<LateNoteTarget> _settledWithFilings(UnwrittenNote note) async {
    final target = await note.settled();
    for (final filing in List.of(_unfiled)) {
      if (filing.keepsText) await filing.attempt;
    }
    final kept = _keptAs;
    if (kept == null || kept.note.id == target.noteId) return target;
    // Stored after the page went, so the coordinator never heard of it.
    return (
      noteId: kept.note.id,
      title: note.title != kept.note.title,
      // A page that never had its text has none to write over the one it kept.
      body: _contentLoaded && note.content != kept.content,
      landedLate: false,
      untold: true,
      isBaseline: (content) => content == kept.content,
    );
  }

  /// The way out's last word on the text of a note deleted elsewhere that
  /// is still not filed as a new note: one more try, and when that fails too
  /// the page stays, the notice up — leaving would take the only copy of the
  /// text with it, since the exit's write to the tombstone is refused (M3).
  ///
  /// The remote chain as it stands is waited for, not just the list: a
  /// delete handler already queued has not listed its filing yet, and an
  /// exit that read the list a tick earlier would leave with the text (M1).
  /// One turn of it and one retry, never [_awaitRemoteWork]'s "until nothing
  /// is pending at all": a pull streaming page after page keeps something
  /// pending, and the exit would never resolve — with `canPop` false and
  /// [_isExiting] true, the back presses after it are swallowed in silence
  /// (A6 review R109).
  Future<bool> _keptDeletedNotesText() async {
    if (_remoteBusy == 0 && !_holdsDeletedNotesText) return true;
    // Over another database it cannot be filed, and waits behind the page.
    if (!_isInItsDatabase()) return true;
    // This try is its own news: the filing's notice bookkeeping is re-armed
    // so `_run` raises it once, instead of the exit raising the same error a
    // second time beside it (L6).
    for (final filing in _unfiled) {
      if (filing.keepsText) filing.failed = false;
    }
    await _remoteWork;
    if (mounted) await _retryUnfiled();
    if (!mounted) return false;
    if (_holdsDeletedNotesText) {
      // The retry can join an attempt that had already failed this filing,
      // where `_run` says nothing — then the page stays with no word at all
      // (A6 review R111).
      _raiseFilingFailure(_unfiled.firstWhere((f) => f.keepsText));
      return false;
    }
    // Filed with the text as it stands; anything the retarget still reads
    // as unsaved goes into the new note before the page leaves.
    try {
      await _saves.saveBeforeExit();
    } catch (e) {
      debugPrint('[NoteEditor] save before exit failed: $e');
    }
    return mounted;
  }

  /// "Copy to my notes" from the ⋮ menu of the partner's note.
  Future<void> _copyToMine() => _openDoor((mayOpen) async {
    final metadata = await _currentNoteMetadata(mayOpen: mayOpen);
    if (!mounted || metadata == null) return;
    await copySharedNoteToMine(context, metadata, partnerName: _partnerName);
  });

  /// The note as it is stored right now.
  ///
  /// Every menu row that hands the note to another layer — move, share —
  /// needs the persisted row, not the editor's text: the move writes a new
  /// `folderId` onto it, and the export re-reads the content by id. So the
  /// editor flushes first and reads back what landed — a plain flush, not
  /// an exit's: the page stays, and its writes keep every hold (M4).
  ///
  /// So the row can be older than the editor, and nothing is handed on while
  /// it is: the flush is held until every synced change is filed, and a
  /// filing that keeps failing would otherwise let the move carry the stored
  /// body and the export ship it, silently (R18). The filing's own notice
  /// says why instead.
  ///
  /// Null is always reported before it is returned — the filing's notice, or
  /// "note not found" — so a caller only has to stop. In a door it is null too
  /// where that may open nothing any more ([_openDoor]), and nothing is said.
  Future<NoteMetadata?> _currentNoteMetadata({
    ValueGetter<bool>? mayOpen,
  }) async {
    if (!await _awaitRemoteWork(leaving: false)) {
      // The deleted note's text first, the more urgent of the two, as
      // [_showFilingNoticeOwed] prefers it (R127) — and only when the wait's
      // own retry did not already raise it, which is the ordinary case here:
      // the user taps Move while the merge handler is filing, so `_run` saw
      // that filing's first failure (R110).
      _raiseFilingFailure(
        _unfiled.firstWhere((f) => f.keepsText, orElse: () => _unfiled.first),
      );
      return null;
    }
    if (!mounted) return null;
    await _saves.flush();
    if (!mounted) return null;
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    final metadata = noteId == null || !_isInItsDatabase()
        ? null
        : await GetIt.I<NoteStorageService>().getNoteMetadata(noteId);
    if (!mounted || mayOpen != null && !mayOpen()) return null;
    if (metadata == null) {
      CustomSnackbar.showError(
        _messageContext,
        AppLocalizations.of(context)!.noteNotFound,
      );
    }
    return metadata;
  }

  /// The way out of a page that is a route of its own, by Back or to its
  /// folder: [go] once the text is stored, and what the page holds of a deleted
  /// note is kept.
  ///
  /// [_isExiting] is held for all of it: a second Back would run it again, and
  /// a remote delete arriving while [go] runs would still reach
  /// [_leaveRemotelyDeleted] and pop a second route (R19). Whoever is still
  /// there at the end stays after all, a [go] that threw included: nothing
  /// strands the person on a page that opens and leaves nothing.
  Future<void> _wayOut(FutureOr<void> Function() go) async {
    _isExiting = true;
    try {
      try {
        await _saveBeforeExit();
      } catch (e) {
        debugPrint('[NoteEditor] save before exit failed: $e');
      }
      if (!mounted || !await _keptDeletedNotesText()) return;
      await _storeTypedMeanwhile();
      if (!mounted) return;
      await go();
    } finally {
      // With or without something over it: the route is there, or its page's
      // own drawer took the pop.
      if (mounted && (ModalRoute.of(context)?.isActive ?? false)) _stay();
    }
  }

  /// Stores what was typed while the way out waited for a merge or a slow disk.
  /// The page beneath may be of the same note, which it reads again as it is
  /// uncovered: it would write over what lands after that.
  Future<void> _storeTypedMeanwhile() async {
    try {
      for (
        var round = 0;
        round < _leaveRounds && !_saves.isWritten && !_saves.writeFailed;
        round++
      ) {
        await _saves.flush();
      }
    } catch (e) {
      debugPrint('[NoteEditor] typed on the way out, not stored: $e');
    }
  }

  /// The page stays after all, and what its way out kept from it is made good.
  void _stay() {
    _isExiting = false;
    _saves.exitAborted();
    if (mounted) _leaveIfDeletedWhileCovered();
  }

  /// Returns to the folder this note lives in, playing one transition even
  /// when the note was reached through a chain of wiki links.
  ///
  /// Nothing calls that way off, as nothing does Back's: the door is shut
  /// before the save.
  ///
  /// A note can sit under a deleted folder until the sync repair re-files it:
  /// the row then opens the nearest live folder, the root when there is none,
  /// never a page for the tombstone (P review PR3).
  ///
  /// In a column of the Mac's shell the folder lands where its place rule
  /// puts it ([_openFolderFromSeat]).
  Future<void> _openFolder() => _openDoor(_goToFolder);

  Future<void> _goToFolder(ValueGetter<bool> mayOpen) async {
    if (_isSeated) return _openFolderFromSeat(mayOpen);
    if (!mayOpen()) return;
    await _wayOut(() async {
      final folders = GetIt.I<FolderStorageService>();
      final folderId = await folders.nearestLiveFolderId(_folderId);
      // A page that has come over the note would go with it.
      if (!mounted || !_isFrontmost) return;
      if (folderId.isEmpty) return AppNavigator.popToAncestor(context);
      // The Mac's shell asks for the folder after a read, and lets that go
      // where anything else opened meanwhile.
      await AppNavigator.popToFolder(
        context,
        folderId: folderId,
        title: folderId == _folderId ? _folderName ?? '' : '',
        // A partner's note lies in her folder; anything else is left to
        // the folder page.
        fromPartner: folderId == _folderId && _readOnly ? true : null,
      );
    });
  }

  /// [_openFolder] for a seated page, which only asks for the folder. Where
  /// that takes the note's place the shell asks the page's guard on the way;
  /// where it opens over the window the note stays beneath.
  ///
  /// Over once the columns have changed: what the ask answers is the folder's
  /// going, and the note may stand beside it until then, with every other door
  /// shut ([_openDoor]).
  Future<void> _openFolderFromSeat(ValueGetter<bool> mayOpen) async {
    final folderId = await GetIt.I<FolderStorageService>().nearestLiveFolderId(
      _folderId,
    );
    if (!mounted || !mayOpen()) return;
    if (folderId.isEmpty) return AppNavigator.popToAncestor(context);
    final columns = AppNavigator.shell!;
    final changed = Completer<void>();
    void change() {
      if (!changed.isCompleted) changed.complete();
    }

    columns.addListener(change);
    try {
      await Future.any([
        AppNavigator.popToFolder(
          context,
          folderId: folderId,
          title: folderId == _folderId ? _folderName ?? '' : '',
          fromPartner: folderId == _folderId && _readOnly ? true : null,
        ),
        changed.future,
      ]);
    } finally {
      columns.removeListener(change);
    }
  }

  Future<void> _moveNote() => _openDoor((mayOpen) async {
    final metadata = await _currentNoteMetadata(mayOpen: mayOpen);
    if (!mounted || metadata == null || !_isInItsDatabase()) return;
    await MoveCoordinator.moveNote(
      _messageContext,
      metadata: metadata,
      currentFolderId: _folderId,
    );
    if (!mounted || !_isInItsDatabase()) return;
    final moved = await GetIt.I<NoteStorageService>().getNoteMetadata(
      metadata.id,
    );
    if (!mounted || moved == null || moved.folderId == _folderId) return;
    final readFacts = moved.inSharedFolder && !_inSharedFolder;
    setState(() {
      _folderId = moved.folderId;
      _folderName = null;
      _inSharedFolder = moved.inSharedFolder;
    });
    unawaited(_loadFolderName());
    if (readFacts) unawaited(_loadShareFacts());
  });

  /// Assigns the note's colour label from the editor.
  ///
  /// The current value is read back from storage rather than from
  /// `widget.metadata`, which is whatever the browser held when it pushed
  /// this page. Deliberately no flush first: a label is not an edit, and the
  /// partial companion `updateNote` writes never touches the column.
  Future<void> _labelNote() => _openDoor((mayOpen) async {
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    if (noteId == null) return;
    final current = _isInItsDatabase()
        ? await GetIt.I<NoteStorageService>().getNoteMetadata(noteId)
        : null;
    if (!mounted || !mayOpen()) return;
    if (current == null) {
      CustomSnackbar.showError(
        _messageContext,
        AppLocalizations.of(context)!.noteNotFound,
      );
      return;
    }
    final picked = await showLabelPickerSheet(context, value: current.label);
    if (!mounted || picked == null || picked == current.label) return;
    // The picker stays up as long as its user takes.
    if (!_isInItsDatabase()) return;
    context.read<OptimizedNoteBloc>().add(
      SetOptimizedNoteLabel(noteId: noteId, label: picked),
    );
  });

  /// Deletes the note the editor is showing, then leaves.
  ///
  /// The order is the whole point: saving is switched off *before* the
  /// delete is dispatched, because a debounced auto-save landing afterwards
  /// would write into a row that is already a tombstone, and the early
  /// create of a never-persisted note would bring it back outright.
  /// "Confirm before delete" off skips the dialog (record D24).
  Future<void> _deleteNote() => _openDoor((mayOpen) async {
    final l10n = AppLocalizations.of(context)!;
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    final title = _titleController.text.trim();
    final settings = await SettingsService.getInstance();
    final confirm = await settings.getConfirmDelete();
    if (!mounted || !mayOpen()) return;
    if (confirm) {
      final confirmed = await AppDialogs.confirm(
        context,
        title: l10n.deleteNote,
        content: l10n.deleteNoteConfirm(
          title.isEmpty ? l10n.deleteThisNote : title,
        ),
        confirmText: l10n.delete,
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }
    _saves.disableSaves();
    if (noteId != null && _isInItsDatabase()) {
      context.read<OptimizedNoteBloc>().add(DeleteOptimizedNote(noteId));
    }
    AppNavigator.pop(context);
  });

  /// The door is over with the choice: the copy waits for the note's writes,
  /// and opens nothing of the page's.
  Future<void> _showExportFormatDialog() async {
    final format = await _openDoor(
      (mayOpen) async =>
          mayOpen() ? await NoteExportDialog.chooseFormat(context) : null,
    );
    if (format == null || !mounted) return;
    final metadata = await _currentNoteMetadata();
    if (!mounted || metadata == null) return;
    context.read<ImportExportBloc>().add(
      ExportNoteRequested(metadata: metadata, format: format, share: true),
    );
  }

  /// The note's chart from the ⋮ menu. The stored row first, as Share takes
  /// it: the chart reads the note by id, so the line just typed is flushed
  /// before it is read. The menu offered Chart from a read-only flag that
  /// can still be the list's stale one; the stored row is the word on whose
  /// note it is (M).
  Future<void> _openChart() => _openDoor((mayOpen) async {
    final metadata = await _currentNoteMetadata(mayOpen: mayOpen);
    if (!mounted || metadata == null || metadata.fromPartner) return;
    await OptimizedNoteEditorPage.chartDoor.open(
      context,
      noteId: metadata.id,
      title: metadata.title,
    );
  });

  Future<void> _editTitle() => _openDoor((mayOpen) async {
    if (!mayOpen()) return;
    final l10n = AppLocalizations.of(context)!;
    // Answers of the folder's title check, by lower-cased title; the dialog
    // asks again as each one lands, so a taken title is flagged before Save.
    final taken = <String, bool>{};
    final answers = ValueNotifier<int>(0);
    var open = true;
    String? warningFor(String text) {
      final trimmed = text.trim();
      if (trimmed.isEmpty) return null;
      final key = trimmed.toLowerCase();
      if (!taken.containsKey(key)) {
        taken[key] = false;
        GetIt.I<NoteStorageService>()
            .noteTitleExistsInFolder(
              folderId: _folderId,
              title: trimmed,
              excludeId: _saves.effectiveNoteId,
            )
            .then((exists) {
              if (!exists || !open) return;
              taken[key] = true;
              answers.value++;
            }, onError: (Object _) {});
      }
      return taken[key]! ? l10n.noteTitleAlreadyExists(trimmed) : null;
    }

    final newTitle = await AppDialogs.textInput(
      context,
      title: l10n.editTitle,
      hintText: l10n.enterNoteTitle,
      initialValue: _titleController.text,
      confirmText: l10n.save,
      selectAll: true,
      warningFor: warningFor,
      warningRefresh: answers,
    );
    open = false;
    answers.dispose();
    if (newTitle == null || !mounted) return;
    setState(() {
      _titleController.text = newTitle;
    });
  });

  void _scrollToEdge({required bool toTop}) {
    if (_showPreview) {
      if (toTop) {
        _previewController.scrollToTop();
      } else if (MacLayout.active) {
        _previewController.scrollToEnd();
      } else {
        _previewController.scrollToBottom();
      }
    } else {
      if (toTop) {
        _contentController.selection = CodeLineSelection.collapsed(
          index: 0,
          offset: 0,
        );
      } else {
        final lastIndex = _contentController.codeLines.length - 1;
        final lastLineLength =
            _contentController.codeLines[lastIndex].text.length;
        _contentController.selection = CodeLineSelection.collapsed(
          index: lastIndex,
          offset: lastLineLength,
        );
      }
      _editorScrollController.makeCenterIfInvisible(
        _contentController.selection.extent,
      );
    }
  }
}
