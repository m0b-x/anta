part of '../optimized_note_editor_page.dart';

/// Makes the text a merge brought a note of its own beside the merged one,
/// under [title] and in [folderId] where the change does not say. Outside the
/// page, whose claim may outlive it.
KeptNote Function(NoteChange change, String text) _conflictCopier(
  AppLocalizations strings, {
  required String title,
  required String folderId,
}) => (change, text) {
  final merged = change.note;
  final mergedTitle = merged?.title ?? title;
  final at = DateTime.now();
  return (
    folderId: merged?.folderId ?? folderId,
    title: (copy) => conflictCopyTitle(strings, mergedTitle, at, copy: copy),
    content: text,
    label: ItemLabel.fromStorage(merged?.label ?? 0),
  );
};

/// The open-editor rule for a change a sync pull brings (record §3.9):
/// holding writes while it is handled, filing what must be kept and
/// retrying what did not land, adopting a remote edit, and leaving — or
/// keeping the text — when the note was deleted elsewhere.
mixin _NoteEditorRemote on _NoteEditorSharing {
  /// The engine's claim ([OpenNoteRegistry]): a pulled page files no conflict
  /// copy for a note whose body this page holds unsaved, because
  /// [_adoptRemoteUpdate] files the arriving body itself and the next save
  /// puts the live text back on the row (record §3.9, R99).
  ///
  /// Latched, not re-derived at the event: the merge asks inside its
  /// transaction and stands back on the answer, while this page hears of the
  /// change only once that page committed. A save landing in between would
  /// make [_adoptRemoteUpdate] read the body clean and file nothing, and the
  /// local body the merge overwrote would be kept nowhere (A7 review R129).
  bool _claimsConflictFiling(String noteId) {
    // A read-only page holds no text of its own — [_bodyIsUnsaved] says so
    // too; this is the belt for a claim the partner's folder would refuse.
    if (_readOnly) return false;
    if (noteId != (_saves.effectiveNoteId ?? widget.noteId)) return false;
    if (!_bodyIsUnsaved || !_isInItsDatabase()) return false;
    // The text it goes over may be of a page above, or of one that has gone,
    // and this one knows nothing of it: the engine files that.
    if (_isUnsettled || _isAnotherLanding(noteId)) return false;
    _takeClaim();
    return true;
  }

  bool _isAnotherLanding(String noteId) =>
      GetIt.I.isRegistered<LateNoteWriter>() &&
      GetIt.I<LateNoteWriter>().isLanding(noteId);

  /// Whether this page has [noteId] open ([OpenNoteRegistry.isOpen]).
  bool _shows(String noteId) =>
      noteId == (_saves.effectiveNoteId ?? widget.noteId);

  /// The claim [_claimsConflictFiling] made, null while there is none. It ends
  /// with the announcement of the change it was made to, or released where
  /// that never comes ([OpenNoteRegistry.release]), and completes then: a quit
  /// waits for that. A leave does not, and hands the claim on
  /// ([LateNoteWriter.awaitMerge]).
  Completer<void>? _claim;

  /// How many of the page's writes had landed as [_claim] was made. One that is
  /// counted after that has as a rule waited for the merge, and is over it. One
  /// that was only slow to say so is under it, and the row tells: it holds the
  /// merged text then.
  int _claimLandings = 0;

  void _takeClaim() {
    if (_claim != null) return;
    _claim = Completer<void>();
    _claimLandings = _saves.bodyLandings;
  }

  void _endClaim() {
    _claim?.complete();
    _claim = null;
  }

  /// Not over another database, where a merge is let go because its note is not
  /// found: the row says what came of it, once that can be read
  /// ([_settleByRow]).
  void _onClaimReleased(String noteId) {
    if (_shows(noteId) && _isInItsDatabase()) _endClaim();
  }

  /// A merge into the page's note is stored, of which it is told later.
  void _onMergeStored(Set<String>? notes) {
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    if (noteId != null && (notes?.contains(noteId) ?? true)) {
      _lastMerge = _AtMerge(_saves);
      if (_claim != null) _loseStoredText();
    }
  }

  /// The merge that was claimed is in the note, over the page's own text, which
  /// the engine has left to the claim: it is written once more, whatever comes
  /// of the merge. A page that reads clean would let go of the only copy, and
  /// so would one that is answered now that its text was stored before.
  void _loseStoredText() => _saves.loseStoredContent();

  /// The text the first load puts on the page: [loaded], or, where the note was
  /// deleted before that was here, the one merged into it meanwhile. That is the
  /// later one, and no row holds it any more.
  @override
  String _firstTextOver(String loaded) {
    final noteId = widget.noteId!;
    final merged = !_shows(noteId)
        ? _keptAs!.content
        : _deletedElsewhere == noteId || _holdsDeletedNotesText
        ? _updatedWhileLoading?.change.remoteContent
        : null;
    return merged == null || merged.isEmpty ? loaded : merged;
  }

  /// The first load has failed: the text a merge was told to have brought is the
  /// note's, and shown in its place. A text that a page gone before has landed
  /// over it is not known, so nothing is written before the row has been looked
  /// at. A page that was told of none stays blank, unless it has moved on to a
  /// note of its own.
  void _showTextTold() {
    final told = _updatedWhileLoading?.change.remoteContent;
    if (_shows(widget.noteId!) && !_holdsDeletedNotesText) {
      if (told == null) return;
      _isUnsettled = true;
    }
    _awaitingContentLoad = false;
    unawaited(_adoptFirstLoad(told ?? ''));
  }

  /// The first load has landed, with a text that may be from before a merge: a
  /// claim is taken back from the page that left it, an update that arrived
  /// meanwhile is dealt with now, and where another database was open the row
  /// says what nobody announced.
  ///
  /// On a page that has moved on to the note that keeps the text, that one has
  /// yet to get it.
  @override
  void _catchUpWithMerges() {
    if (!_shows(widget.noteId!)) {
      final stored = _keptAs!.content;
      if (!isSameText(stored, _contentController.text)) {
        _saves.adoptStoredContent(stored);
      }
    }
    _takeClaimBack();
    final missed = _updatedWhileLoading;
    _updatedWhileLoading = null;
    if (missed != null) _queueArrival(missed);
    if (_isUnsettled) unawaited(_settle());
  }

  /// A page that left this note with a claim still open has it back once the
  /// note is on screen again with the text the claim is about.
  void _takeClaimBack() {
    final noteId = _saves.effectiveNoteId;
    if (_readOnly || noteId == null) return;
    if (!GetIt.I.isRegistered<LateNoteWriter>()) return;
    if (GetIt.I<LateNoteWriter>().takeBack(noteId, _contentController.text)) {
      _takeClaim();
      if (_untoldMerge != null) _loseStoredText();
    }
  }

  /// The updates and the claimed deletes announced and not yet dealt with,
  /// oldest first. A page disposed meanwhile hands them over: their handlers
  /// stop with it. Such a delete is dealt with once the text is a note of its
  /// own, however often that has to be tried.
  final List<_Arrival> _arriving = [];

  /// The note another device's delete was announced for last: why its text
  /// has to be kept elsewhere ([_keptNotice]).
  @override
  String? _deletedElsewhere;

  /// The language a copy is named in, for [dispose], which can look nothing up.
  AppLocalizations? _strings;

  /// The remote changes still being handled, chained so each reads the row
  /// after the one before it. Every write the save coordinator makes waits
  /// for the chain ([_writesMayProceed]): that is what lets a handler read
  /// the merged row after an await without a debounced auto-save having
  /// overwritten it first (record §3.9, M4).
  Future<void> _remoteWork = Future<void>.value();

  /// The links of [_remoteWork] not yet finished: [_writesMayProceed]
  /// answers synchronously at zero, and otherwise waits until it is zero
  /// again — a change arriving during that wait is waited for too.
  int _remoteBusy = 0;

  /// What remote changes left to file and could not (M3), oldest first: an
  /// arriving text's conflict copy, or the text of a note deleted elsewhere
  /// as a new note. Each is retried, in order, at the head of the next
  /// remote change and before the next write; writes stay held until all
  /// are filed (S4b-1 review L7).
  final List<_Filing> _unfiled = [];

  /// The retry of [_unfiled] in flight, shared so a write and a change event
  /// arriving together file once.
  Future<void>? _filing;

  /// A remote delete that reached this page while another route covered it, or
  /// on a way out that it may not go to the end: acted on once the page is
  /// current again (H2).
  NoteChange? _deletedWhileCovered;

  /// The new note that last took the text of a deleted one, with the text it
  /// was created with. Set as it is stored, ahead of the retarget, which a page
  /// gone meanwhile never makes.
  ({NoteMetadata note, String content})? _keptAs;

  /// The open-editor rule (record §3.9) for a change a sync pull merged
  /// into this page's note. Filtered here, off the typing path: only a
  /// remote `updated` or `deleted` of this note reaches the handlers.
  ///
  /// None while another database is open: a note of that one may have the same
  /// id, and what became of this one is read off its row on the way back
  /// ([_settleByRow]).
  void _onStorageChange(NoteChange change) {
    if (!change.remote || !_isInItsDatabase()) return;
    if (change.noteId != (_saves.effectiveNoteId ?? widget.noteId)) return;
    final claimed = _claim != null;
    final arrival = _Arrival(
      change,
      claimed: claimed,
      since: _untoldMerge == null ? _AtMerge(_saves) : _lastMerge,
    );
    switch (change.type) {
      case NoteChangeType.updated:
        // Before the first load lands the handler has no text to defend or
        // replace, and the load may carry the body from before the merge:
        // kept, and replayed once the load is in ([_adoptFirstLoad]).
        _deletedElsewhere = null;
        if (!_contentLoaded) {
          _updatedWhileLoading = arrival.over(_updatedWhileLoading);
        }
        _queueArrival(arrival);
        _endClaim();
      case NoteChangeType.deleted:
        _deletedElsewhere = change.noteId;
        if (claimed) _arriving.add(arrival);
        _queueRemote(() => _onRemoteDelete(change, claimed: claimed));
        _endClaim();
      case NoteChangeType.created:
      case NoteChangeType.moved:
      case NoteChangeType.labelled:
        break;
    }
  }

  void _queueArrival(_Arrival arrival) {
    _arriving.add(arrival);
    _queueRemote(() async {
      // One that ran before the database left may have made a filing of it.
      if (!_arriving.contains(arrival)) return;
      final departures = _departures;
      try {
        await _adoptRemoteUpdate(arrival);
      } finally {
        if (departures == _departures) _arriving.remove(arrival);
      }
    });
  }

  /// Holds writes from this moment — synchronously, inside the change event
  /// — until [handle] has run; nothing it throws escapes to the zone.
  ///
  /// It runs in the page's own database: over another one it waits for that to
  /// be back, and one the other opened under is run again.
  void _queueRemote(Future<void> Function() handle) {
    _remoteBusy++;
    _remoteWork = _remoteWork.then((_) async {
      final departures = _departures;
      try {
        if (_isInItsDatabase()) {
          if (mounted) await _retryUnfiled();
          if (mounted) await handle();
        }
      } catch (error, stack) {
        debugPrint('[NoteEditor] synced change not handled: $error\n$stack');
      } finally {
        _remoteBusy--;
      }
      if (!mounted) return;
      if (!_isInItsDatabase()) {
        _untilBack.add(handle);
      } else if (departures != _departures) {
        _queueRemote(handle);
      }
    });
  }

  /// How often another database has opened under the page: whether one did
  /// during an await, whose answer may be of that one then.
  int _departures = 0;

  /// What [_queueRemote] could not run over another database, oldest first.
  final List<Future<void> Function()> _untilBack = [];

  /// Whether the note may hold a text the page was never told of: from the
  /// moment another database opens, or a page above has gone, which may have
  /// written it, until the row has been read ([_catchUpWithPageAbove],
  /// [_settleByRow]), however often that has to be tried. No write goes out
  /// before: it could go over such a text, and nobody would be told of that
  /// after it.
  bool _isUnsettled = false;

  /// Whether that is for another database, under which nobody heard what was
  /// announced of this one's note: that it is gone, or the merge of a claim.
  bool _hasMissedChanges = false;

  /// The way back from a page above. The note is read again, and where that
  /// answered nothing (it failed, or was overtaken by what is typed here) the
  /// row is looked at for what was stored above. Never throws.
  Future<void> _catchUpWithPageAbove() async {
    _returns++;
    _isUnsettled = true;
    bool? adopted;
    try {
      adopted = await _reloadContentIfChanged();
    } catch (e) {
      debugPrint('[NoteEditor] note not read on the way back: $e');
    }
    if (!mounted) return;
    if (adopted == null || _hasMissedChanges) return _settle();
    _isUnsettled = false;
  }

  /// Has the row looked at now, once more where that has failed before, and
  /// waits for the answer. [_isUnsettled] says whether there was one.
  Future<void> _settle() {
    _queueRemote(_settleByRow);
    return _remoteWork;
  }

  void _onDatabaseReplaced() {
    if (!_isInItsDatabase()) {
      _departures++;
      _isUnsettled = _hasMissedChanges = true;
      debugPrint('[NoteEditor] its database is not open, nothing is written');
      _saves.loseStore();
      return;
    }
    // Queued ahead of the page's own writes, which wait for them.
    final waiting = List.of(_untilBack);
    _untilBack.clear();
    waiting.forEach(_queueRemote);
    _queueRemote(_settleByRow);
    _saves.regainStore();
  }

  /// Back in the page's database: a merge that was under way as it was left
  /// was announced to nobody, so the row says what became of the note, and of
  /// the claim made for that merge. A text there that is neither the one the
  /// page knew nor its own arrived with it.
  ///
  /// Back from a page above, the text is that page's, or that of a merge stored
  /// by now and not told of yet, which is no news once it is. A claim goes on:
  /// its merge is still to be announced.
  Future<void> _settleByRow() async {
    if (!_isUnsettled) return;
    final noteId = _saves.effectiveNoteId;
    if (noteId == null || _readOnly) {
      // Nothing of the page's could go over a row.
      _isUnsettled = _hasMissedChanges = false;
      return;
    }
    // Not before the first load has landed, which may have been read before the
    // merge, and asks again ([_catchUpWithMerges]).
    if (!_contentLoaded) return;
    final departures = _departures;
    final returns = _returns;
    final missed = _hasMissedChanges;
    final storage = GetIt.I<NoteStorageService>();
    final note = await storage.getNoteMetadata(noteId);
    final body = note == null
        ? null
        : (await storage.loadNoteWithContent(noteId))?.content ?? '';
    if (!mounted || departures != _departures) return;
    if (returns != _returns) return _settleByRow();
    if (body == null && _shows(noteId) && (missed || _isGoneUntold)) {
      // A read that fails in it leaves the row to be looked at again.
      await _settleDeleted(noteId);
      if (departures == _departures) _isUnsettled = _hasMissedChanges = false;
      return;
    }
    _isUnsettled = _hasMissedChanges = false;
    // Moved on meanwhile to the note that keeps its text.
    if (body == null || !_shows(noteId)) return;
    final title = note!.title;
    if (!_saves.isSavedTitle(_titleController.text)) {
      // The one typed here is the later word.
      _saves.rowMergedAs(title);
    } else if (title != _titleController.text) {
      _saves.adoptRowTitle(title);
      _showStoredTitle(title);
    }
    final claimed = missed && _claim != null;
    if (claimed) _endClaim();
    if (isSameText(body, _contentController.text) ||
        _isBaseline(body) ||
        _arriving.any((a) => a.change.remoteContent == body) ||
        _unfiled.any((f) => f.arrival?.change.remoteContent == body)) {
      return;
    }
    final isUntold = _untoldMerge != null;
    if (isUntold) _lastMerge.found(body);
    _queueArrival(
      _Arrival(
        NoteChange(
          type: NoteChangeType.updated,
          noteId: noteId,
          folderId: note.folderId,
          remote: true,
          remoteContent: body,
        ),
        claimed: claimed,
        since: _AtMerge(_saves),
        isFromHere: !missed && !isUntold,
      ),
    );
  }

  /// Whether a note that is gone was deleted on this device, of which a page on
  /// a route hears nothing, with a text here that is stored nowhere: its row
  /// refuses that from now on.
  bool get _isGoneUntold => _claim == null && _hasUnsavedText;

  /// Shows [title], which the note was given by another hand than the page's and
  /// has already: not the listener's to hear, which would save it as an edit.
  void _showStoredTitle(String title) {
    _titleController.removeListener(_onTextChanged);
    setState(() => _titleController.text = title);
    _titleController.addListener(_onTextChanged);
  }

  /// [_settleByRow] for a note that is gone. A text the merge left to the page
  /// is listed as after a delete that is announced, and until it is a note of
  /// its own: for the next look at the row, and for the [LateNoteWriter] where
  /// the page goes before.
  Future<void> _settleDeleted(String noteId) {
    final change = NoteChange(
      type: NoteChangeType.deleted,
      noteId: noteId,
      folderId: _folderId,
    );
    if (_claim != null) {
      _arriving.add(_Arrival(change, claimed: true, since: _AtMerge(_saves)));
      _endClaim();
    }
    _goneAtLoad = true;
    return _onRemoteDelete(
      change,
      claimed: _arriving.any((a) => a.change.type == NoteChangeType.deleted),
    );
  }

  /// The save coordinator's gate: true at once while no remote change is
  /// pending and nothing is unfiled; otherwise once no remote change is
  /// pending at all — not merely the ones pending when the write asked, or a
  /// merge arriving during the wait lets the write overwrite the row it just
  /// wrote before its handler reads it (S4b-1 review H2) — and every filing
  /// has had its retry.
  ///
  /// An exit or pause flush ([leaving]) still passes a failed conflict copy —
  /// holding would lose the user's text, the one on screen and about to be
  /// gone, while the other device's stays on [_unfiled] and goes to the
  /// [LateNoteWriter] with the page — never a failed keep-as-new filing: the
  /// write would land on the tombstone, which refuses it silently, and the
  /// text would be gone (M3).
  FutureOr<bool> _writesMayProceed({required bool leaving}) {
    // Off in another database, where the coordinator refuses the write.
    if (!_isInItsDatabase()) return true;
    // A title typed before the first load goes over nobody's text.
    if (_isUnsettled && _contentLoaded) {
      return _settleThenProceed(leaving: leaving);
    }
    if (_askedToLeave.isCompleted) return true;
    if (_remoteBusy == 0 && _unfiled.isEmpty) return true;
    return Future.any([
      _awaitRemoteWork(leaving: leaving),
      _askedToLeave.future.then((_) => true),
    ]);
  }

  /// [_writesMayProceed] until the row has been read on the way back. That is
  /// waited for by a page asked to leave as well: another device's text it has
  /// heard nothing of it cannot hand on. Held where the row cannot be read.
  Future<bool> _settleThenProceed({required bool leaving}) async {
    await _settle();
    return !_isUnsettled && await _writesMayProceed(leaving: leaving);
  }

  Future<bool> _awaitRemoteWork({required bool leaving}) async {
    do {
      while (_remoteBusy > 0) {
        await _remoteWork;
      }
      await _retryUnfiled();
    } while (_remoteBusy > 0);
    return _unfiled.isEmpty || (leaving && !_holdsDeletedNotesText);
  }

  /// Whether the text of a note deleted elsewhere is still waiting to be
  /// filed as a new note.
  bool get _holdsDeletedNotesText => _unfiled.any((f) => f.keepsText);

  Future<void> _retryUnfiled() {
    if (_unfiled.isEmpty) return Future<void>.value();
    return _filing ??= _retryEachUnfiled().whenComplete(() => _filing = null);
  }

  Future<void> _retryEachUnfiled() async {
    for (final filing in List.of(_unfiled)) {
      if (!mounted) return;
      // A filing that completed during the iteration is off the list, and its
      // `attempt` is null again: running it a second time would file a second
      // copy, or retarget a second time over a title typed since (L4).
      if (!_unfiled.contains(filing)) continue;
      await _attempt(filing);
      // Oldest first, and no further than the first failure: a later filing
      // landing before an earlier one moves the baseline backwards through
      // `adoptStoredContent` (L5).
      if (_unfiled.contains(filing)) return;
    }
  }

  /// Files [run] now; when it fails, keeps it in [_unfiled] — writes held —
  /// rather than letting the error reach the zone and the next auto-save
  /// write over the text it was keeping (M3). [arrival] is what a conflict
  /// copy is made of; without one the filing keeps the page's own text, as
  /// after a delete elsewhere.
  Future<void> _fileOrHold(Future<void> Function() run, {_Arrival? arrival}) {
    final filing = _Filing(run, arrival: arrival);
    // Listed before it runs: a write asking meanwhile is held by it.
    _unfiled.add(filing);
    return _attempt(filing);
  }

  /// Whether another device's text is still this page's to deal with: one it
  /// has not filed, one announced and not handled, one a merge has yet to
  /// announce, be it only that a write of the page's may be over it.
  bool get _owesOtherText =>
      _claim != null ||
      _arriving.isNotEmpty ||
      _unfiled.any((filing) => !filing.keepsText) ||
      _announcing != null;

  /// [_untoldMerge], null as well for a page that has stored no text, which can
  /// be over nobody's.
  Future<void>? get _announcing =>
      _saves.bodyLandings > 0 ? _untoldMerge : null;

  /// [OpenNoteRegistry.announcing] of the page's note.
  Future<void>? get _untoldMerge => switch (_saves.effectiveNoteId) {
    final noteId? => OpenNoteRegistry.announcing(noteId),
    null => null,
  };

  /// The updates this page has not dealt with, for whoever does once it is
  /// gone, each with the filing that may still have ended it. None of a page
  /// that never had the note's text, or never writes one.
  List<(_Arrival, _Filing?)> _undealtWith() => !_contentLoaded || _readOnly
      ? const []
      : [
          for (final filing in _unfiled)
            if (filing.arrival case final arrival?) (arrival, filing),
          for (final arrival in _arriving)
            if (_shows(arrival.change.noteId)) (arrival, null),
        ];

  /// Whether the text of [arrival] is this page's to file, whatever the page
  /// reads now: the merge was told so, or the page wrote its own over it.
  bool _isOwed(_Arrival arrival) =>
      arrival.claimed || _saves.bodyLandings > arrival.since.landings;

  /// The text [arrival] brings, null where it is no news to the page. An
  /// unreadable one gives nothing to compare or to keep, and one the page's own
  /// is based on changed something else, or was read before it was told of.
  String? _newsOf(_Arrival arrival) {
    final arriving = arrival.change.remoteContent;
    if (arriving == null || _isBaseline(arriving)) return null;
    return arrival.since.isBasedOn(arriving) ? null : arriving;
  }

  /// [_newsOf] as a note of its own; null when there is nothing to keep, as of
  /// a text equal to the live one. That is what the user typed too: a copy
  /// would be a duplicate.
  KeptNote? _conflictCopyOf(_Arrival arrival) {
    final change = arrival.change;
    final arriving = _newsOf(arrival);
    if (arriving == null ||
        !_shows(change.noteId) ||
        isSameText(arriving, _contentController.text)) {
      return null;
    }
    return _conflictCopier(
      _strings!,
      title: _titleController.text,
      folderId: _folderId,
    )(change, arriving);
  }

  /// Whether [content] is the text the page last loaded, saved or took over,
  /// which an imported note may hold under other line endings.
  bool _isBaseline(String content) => _baselineNow(content);

  /// [_isBaseline] as it answers now, whatever a write still out lands.
  bool Function(String content) get _baselineNow {
    final isSaved = _saves.savedContentNow;
    return (content) =>
        isSaved(content) || isSaved(withEditorLineEndings(content));
  }

  /// Runs [filing] once — a retry asked while an attempt is still running
  /// joins that attempt, so one filing never creates its note twice.
  Future<void> _attempt(_Filing filing) =>
      filing.attempt ??= _run(filing).whenComplete(() => filing.attempt = null);

  Future<void> _run(_Filing filing) async {
    // Still listed: it is run once the page's database is back.
    if (!_isInItsDatabase()) return;
    try {
      await filing.run();
      _unfiled.remove(filing);
    } catch (error, stack) {
      debugPrint('[NoteEditor] filing the synced text failed: $error\n$stack');
      // Cut short by another database it has not failed: it is run once the
      // page's own is back.
      if (_isInItsDatabase()) _raiseFilingFailure(filing);
    }
  }

  /// Says that [filing] did not land, once: now when the page is on top, else
  /// when it is again ([_showFilingNoticeOwed]) — a failure under a dialog is
  /// still news once the dialog is gone (L8).
  ///
  /// The exit and the menu rows call it too, as a backstop for a retry that
  /// joined an attempt which had already failed this filing and so said
  /// nothing (A6 review R110/R111/R127).
  void _raiseFilingFailure(_Filing filing) {
    if (filing.failed) return;
    filing.failed = true;
    if (mounted && _isFrontmost) {
      _showFilingFailed(filing);
    } else {
      filing.noticeOwed = true;
    }
  }

  void _showFilingFailed(_Filing filing) {
    final l10n = AppLocalizations.of(context)!;
    CustomSnackbar.showError(
      _messageContext,
      filing.keepsText
          ? l10n.syncNoteKeptAsNewFailed
          : l10n.syncNoteConflictCopyFailed,
      withToolbarOffset: _barIsDocked,
    );
  }

  /// Shows the failure a filing hit while the page was covered, once the
  /// page is current again — the deleted note's text first, the more urgent
  /// of the two — and only while it is still unfiled.
  void _showFilingNoticeOwed() {
    final owed = _unfiled.where((f) => f.noticeOwed).toList();
    if (owed.isEmpty || !_isFrontmost) return;
    for (final filing in owed) {
      filing.noticeOwed = false;
    }
    final shown = owed.firstWhere((f) => f.keepsText, orElse: () => owed.first);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _unfiled.contains(shown)) _showFilingFailed(shown);
    });
  }

  /// A clean page reloads the merged text in place, the caret kept where it
  /// still fits. A dirty one keeps what the user typed — its next auto-save
  /// wins and pushes — and files the arriving text as a conflict copy, so
  /// the other device's text is not lost either; but only when the merge
  /// changed the body. The arriving body is judged against the text the
  /// page last loaded or saved, never the live text, which differs by
  /// definition while the page is dirty: a remote move, rename, label or
  /// re-save files nothing (H1). The arriving body is the one the merge
  /// announced ([NoteChange.remoteContent]), never a re-read: a save already
  /// in flight at the event may have overwritten the row since. A page whose
  /// only pending edit is its title has no body to defend: the body reloads
  /// in place and the title stays pending (S4b-1 review M6), and the engine
  /// files the losing body it overwrote. The engine stands back only for a
  /// page that claimed the filing while the merge ran
  /// ([_claimsConflictFiling]); such a page files here whatever it reads
  /// now, since a save landing in the window would otherwise leave the
  /// overwritten body nowhere (A7 review R129).
  ///
  /// That reload is last-writer-wins on the title, by design: the merge's own
  /// title is not applied, because the pending local one is written next and
  /// with a newer HLC, so it would win the very next merge anyway. The undo
  /// history restarts at the merged body, as every reload does
  /// ([_adoptLoadedContent]) — splicing the body in instead would mean a
  /// second whole-document edit path on the typing path (R9).
  Future<void> _adoptRemoteUpdate(_Arrival arrival) async {
    final change = arrival.change;
    // The page has moved on to the note that keeps its text.
    if (!_shows(change.noteId)) return;
    if (change.note?.folderId case final folderId?) _takeFolder(folderId);
    // There is no text to compare with before the first load has landed, and a
    // title given by then reads as the page's only edit. Shown now, the load
    // could put an older text in its place, and it would be no news after that.
    // It comes again with the load ([_catchUpWithMerges]), and takes the place
    // of one that has failed.
    if (!_contentLoaded) {
      if (_hasLoadFailed) _showTextTold();
      return;
    }
    // Whether the page's own text is not to be written over the arriving one
    // any more: one was already, by a write that was under way as the merge was
    // stored and left the page clean, or what the row holds is not known.
    var overwritten = false;
    // A claimed copy is filed even when the save it was racing landed in the
    // meantime and left the page reading clean (R129).
    if (!arrival.claimed && !_hasUnsavedText) {
      final adoptions = _adoptions;
      bool? reloaded;
      try {
        reloaded = await _reloadContentIfChanged();
      } catch (e, st) {
        // Closed under the page, as for a rename, and not another one: what the
        // row holds is not known, so the arriving text is kept beside it.
        if (_readOnly || !_isInItsDatabase()) rethrow;
        debugPrint('[NoteEditor] merged note not read: $e\n$st');
        overwritten = true;
      }
      if (!mounted) return;
      // One that brought a title alone and has its text filed below says the
      // latter.
      if (reloaded == true &&
          (_adoptions != adoptions || _conflictCopyOf(arrival) == null)) {
        // The partner's change simply shows: there is no edit of mine on
        // the page for it to have overtaken.
        if (_isShown && !_readOnly && !arrival.isFromHere) {
          CustomSnackbar.show(
            _messageContext,
            AppLocalizations.of(context)!.syncNoteUpdatedElsewhere,
            withToolbarOffset: _barIsDocked,
          );
        }
      }
      if (reloaded != null) {
        // What the page has merely read in its place was written by another page
        // of the note, open still or gone, which files what it went over.
        if (_readOnly || !_isOwed(arrival)) return;
        overwritten = true;
      } else if (!overwritten && !_isOwed(arrival) && !_hasUnsavedText) {
        // Nothing was read, and nothing typed or landed during the read.
        return;
      }
    }
    // Not where a text undone since is still being written: that one may land
    // over the arriving one, which nobody would have then.
    bool hasTitleAlone() =>
        !overwritten &&
        !arrival.claimed &&
        !_saves.isWritingBody &&
        !_saves.mustWrite(_contentController.text);
    // The same for a page that read nothing above: with a title still to be
    // written, or uncovered during the read. A text that lands during this one
    // makes the arrival owed.
    if (hasTitleAlone() && _conflictCopyOf(arrival) != null) {
      final isThere = await _isShownInRow(change.noteId);
      if (!mounted || !_isInItsDatabase()) return;
      if (isThere == true && !_isOwed(arrival)) return;
      // Not known, the other device's is filed, a duplicate at worst, and
      // never put in the place of a text stored nowhere else.
      overwritten = _isOwed(arrival) || (isThere ?? true);
    }
    final copy = _conflictCopyOf(arrival);
    if (copy == null) return;
    final arriving = copy.content;
    if (hasTitleAlone()) {
      _adoptLoadedContent(arriving, keepCaret: true, titlePending: true);
      if (_isShown && !arrival.isFromHere) {
        CustomSnackbar.show(
          _messageContext,
          AppLocalizations.of(context)!.syncNoteUpdatedElsewhere,
          withToolbarOffset: _barIsDocked,
        );
      }
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    // The filing's from here on, and not to be handed over twice.
    _arriving.remove(arrival);
    await _fileOrHold(arrival: arrival, () async {
      await createNoteWithFreeTitle(
        GetIt.I<NoteStorageService>(),
        folderId: copy.folderId,
        title: copy.title,
        content: copy.content,
        label: copy.label,
      );
      // A page gone meanwhile leaves the merged row as it is.
      if (!mounted) return;
      // Not where the page's own text is over the arriving one already. One
      // that landed after the merge but went out before it may be under it, so
      // the text is written once more then.
      if (_shows(change.noteId) &&
          !overwritten &&
          !_saves.hasWrittenBodySince(arrival.since.writes)) {
        _saves.adoptStoredContent(arriving);
      }
      if (_isShown) {
        CustomSnackbar.show(
          _messageContext,
          arrival.isFromHere
              ? l10n.noteTextKeptAsNew
              : l10n.syncNoteConflictCopyFiled,
          withToolbarOffset: _barIsDocked,
        );
      }
    });
  }

  /// Whether the note holds the text on the screen; null where it cannot be
  /// read.
  Future<bool?> _isShownInRow(String noteId) async {
    try {
      final lazy = await GetIt.I<NoteStorageService>().loadNoteWithContent(
        noteId,
      );
      if (!mounted || lazy == null) return false;
      return isSameText(lazy.content ?? '', _contentController.text);
    } catch (e, st) {
      if (!_isInItsDatabase()) rethrow;
      debugPrint('[NoteEditor] merged note not read: $e\n$st');
      return null;
    }
  }

  /// A clean page closes; a dirty one keeps its text as a new note — a save
  /// into the deleted one is refused by design, so the text cannot ride the
  /// next auto-save. Even while the page is already leaving: its last write,
  /// held behind this handler, would otherwise land on the tombstone (M3).
  ///
  /// Asked again whose delete it is: a refused save may have moved the page to
  /// a new note while this one waited its turn, and that note is alive.
  ///
  /// A [claimed] delete keeps the text whatever the page reads now: the merge
  /// left it to the page, and a save that landed before the merge is under it.
  Future<void> _onRemoteDelete(
    NoteChange change, {
    required bool claimed,
  }) async {
    if (!_shows(change.noteId)) return;
    if (claimed || _hasUnsavedText) {
      await _keepTextAsNewNote(change);
    } else {
      _leaveRemotelyDeleted(change);
    }
  }

  /// Where the text of the note that [change] deleted goes, and under which
  /// label: that note's, in its folder while that is live, else the nearest
  /// live ancestor, else the root.
  Future<({String folderId, ItemLabel label})> _placeAfter(
    NoteChange change,
  ) async {
    // The tombstone, read past the cache the merge announcement dropped.
    final lazy = await GetIt.I<NoteStorageService>().loadNoteWithContent(
      change.noteId,
    );
    final deleted = lazy?.metadata;
    return (
      folderId: await GetIt.I<FolderStorageService>().nearestLiveFolderId(
        deleted?.folderId ?? change.folderId ?? _folderId,
      ),
      label: deleted?.label ?? ItemLabel.none,
    );
  }

  /// Files the editor's title and text as a new note ([_placeAfter]) and points
  /// the page's saves, reading position and counters at it, so editing simply
  /// continues there.
  ///
  /// Once for a note, whoever says first that it is gone: its delete, or the
  /// save it refused ([_fileRefusedText]).
  ///
  /// A page whose text has not loaded yet, with a title given by then, files the
  /// title at once, over the text a merge has brought meanwhile or over none:
  /// the delete took the note's own from the row, and the load that is out is
  /// what has it still. That one goes into the new note once it lands
  /// ([_firstTextOver], [_catchUpWithMerges]).
  Future<void> _keepTextAsNewNote(NoteChange change) async {
    if (!_shows(change.noteId) || _holdsDeletedNotesText) return;
    if (_saves.isOff) return;
    final l10n = AppLocalizations.of(context)!;
    // Kept across retries: a step after the create that throws must not
    // make the retry create a second note (S4b-1 review L11).
    NoteMetadata? created;
    late String content;
    ({String folderId, ItemLabel label})? place;
    await _fileOrHold(() async {
      if (created == null) {
        // Here and not ahead of the filing: where the note cannot be read, the
        // text is listed all the same, and tried again. Left out, it would be
        // on the page alone, behind saves that the row refuses.
        if (place == null) {
          final departures = _departures;
          final found = await _placeAfter(change);
          // It may be another database's by now.
          if (departures != _departures) {
            throw StateError('another database was open meanwhile');
          }
          place = found;
        }
        // A page gone meanwhile has handed its text on, and a delete of this
        // device's own user, heard of meanwhile, wants it gone.
        if (!mounted || !_shows(change.noteId) || _saves.isOff) return;
        final title = _titleController.text;
        content = _contentLoaded ? _contentController.text : _firstTextOver('');
        final note = created = await createNoteWithFreeTitle(
          GetIt.I<NoteStorageService>(),
          folderId: place!.folderId,
          title: (copy) => numberedNoteTitle(title, copy),
          content: content,
          label: place!.label,
        );
        _keptAs = (note: note, content: content);
      }
      final kept = created!;
      if (!mounted) return;
      _deletedWhileCovered = null;
      _goneAtLoad = false;
      // Before the retarget: the title listener marks the old id dirty, and
      // the retarget re-baselines on what the create wrote.
      if (_titleController.text != kept.title) {
        _titleController.text = kept.title;
      }
      // An empty page that waits for its text has none to write over the one it
      // is filed with.
      _saves.retarget(
        kept.id,
        title: kept.title,
        content: _contentLoaded ? content : _contentController.text,
      );
      // The new note is my own, whatever the load would have said of this one.
      _ownerKnown = true;
      if (!_contentLoaded) {
        unawaited(_refreshSharedSign());
        if (_hasLoadFailed) _showTextTold();
      }
      // Made for the note the page has left.
      _endClaim();
      _arriving.removeWhere((a) => a.change.type == NoteChangeType.deleted);
      _position.noteId = kept.id;
      _nameNoteToCounters();
      _showInSeat(kept.id, folderId: kept.folderId);
      setState(() {
        _folderId = kept.folderId;
        _folderName = null;
      });
      unawaited(_loadFolderName());
      if (_isShown) {
        CustomSnackbar.show(
          _messageContext,
          _keptNotice(l10n, change.noteId),
          withToolbarOffset: _barIsDocked,
        );
      }
    });
  }

  /// What is said of a text that became a new note because [noteId] did not
  /// take it: that another device deleted that one, only where it did.
  String _keptNotice(AppLocalizations l10n, String? noteId) =>
      noteId != null && noteId == _deletedElsewhere
      ? l10n.syncNoteKeptAsNew
      : l10n.noteTextKeptAsNew;

  /// The row of [noteId] refused the text as a tombstone, and no synced delete
  /// has come to say why, as when the note was deleted on this device beside
  /// the open editor: the text is kept as after one that did.
  ///
  /// Not from an exit, which goes on as it always has: its text is kept behind
  /// the page ([_NoteEditorNoteActions._handOverUnwritten]). While the app is
  /// hidden no frame takes that away, and a phone may end the app before one
  /// does.
  void _fileRefusedText(String noteId) {
    if (_isExiting && WidgetsBinding.instance.framesEnabled) return;
    _queueRemote(
      () => _keepTextAsNewNote(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: noteId,
          folderId: _folderId,
        ),
      ),
    );
  }

  /// A clean page has nothing left to show and closes, the message raised
  /// before the pop so it stays up over the page beneath — but only from the
  /// top of its navigator. Every pop here takes whatever route is on top —
  /// `AppNavigator.pop` is `Navigator.pop`, so the call used changes nothing
  /// — and under a dialog or another page that would close *that* one and
  /// strand this page with its saves off (H2). The [_isFrontmost] guard is
  /// the whole fix: the delete waits until the page is current again
  /// ([didChangeDependencies], [didPopNext]), and nothing is switched off
  /// before the pop really targets this page. A seated page goes alone and
  /// could go from under another; it waits all the same, or the message
  /// would be said over a page it says nothing of. So does one on its way out,
  /// which may stay after all ([_NoteEditorNoteActions._stay]).
  void _leaveRemotelyDeleted(NoteChange change) {
    if (!mounted) return;
    if (_isExiting || !_isFrontmost) {
      _deletedWhileCovered = change;
      return;
    }
    _deletedWhileCovered = null;
    _isExiting = true;
    _saves.disableSaves();
    final l10n = AppLocalizations.of(context)!;
    // The partner's note leaves when it is un-shared, deleted or the pair
    // ends; each reaches here as a removal, and all read as one thing. One
    // bar per leave (ShareLeaveVoice): this page in front speaks, the pages
    // under it that leave with it are silent — in the share's words when
    // the note is hers, or when this page never learned whose it was and
    // the share ended under it; in its own words when it is mine.
    final hers = _readOnly;
    final ownerKnown = _ownerKnown;
    final shareLine = ShareCopy.sentence(
      l10n.shareGoneNote(_partnerNameIn(l10n)),
    );
    final ownLine = _goneAtLoad
        ? l10n.noteNotFound
        : l10n.syncNoteDeletedElsewhere;
    final page = context;
    final navigator = Navigator.of(context);
    final seat = _isSeated ? PageSeat.of(context) : null;
    unawaited(
      ShareLeaveVoice.leave(this, ownerUnknown: !ownerKnown, (forShare) {
        // Said after the pop when the pages around had to be asked.
        final host = page.mounted ? page : navigator.context;
        if (!host.mounted) return;
        CustomSnackbar.show(
          host,
          hers || (!ownerKnown && forShare) ? shareLine : ownLine,
        );
      }),
    );
    // In a column the route on top is the home, which refuses a pop.
    if (seat != null) {
      seat.leave();
    } else {
      navigator.pop();
    }
  }

  /// The note's own load answered that it is gone, or the look at its row on
  /// the way back from another database, and no change has said by whom
  /// ([_leaveRemotelyDeleted] says "Note not found" for a note of mine then,
  /// not "deleted elsewhere").
  bool _goneAtLoad = false;

  /// Whether this page closes on the run being announced now, asked by
  /// [ShareLeaveVoice] when a page under it leaves: its note is gone and
  /// nothing typed keeps the page open ([_onRemoteDelete]).
  Future<bool> _leavesWithThisRun() async {
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    if (!mounted || noteId == null || _hasUnsavedText) return false;
    final note = await GetIt.I<NoteStorageService>().getNoteMetadata(noteId);
    return note == null;
  }

  /// Runs a delete [_leaveRemotelyDeleted] deferred, after the frame that
  /// made this page current again — never from inside the navigator's own
  /// update. The page is asked again whether it is clean: the route that
  /// covered it may have edited it as it closed — a heading menu, the
  /// rename dialog — and closing would lose that edit; its text is kept as
  /// a new note instead (S4b-1 review M5).
  void _leaveIfDeletedWhileCovered() {
    if (_deletedWhileCovered == null || !_isFrontmost) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final change = _deletedWhileCovered;
      if (!mounted || change == null) return;
      if (_hasUnsavedText) {
        _deletedWhileCovered = null;
        _queueRemote(() => _keepTextAsNewNote(change));
      } else {
        _leaveRemotelyDeleted(change);
      }
    });
  }
}
