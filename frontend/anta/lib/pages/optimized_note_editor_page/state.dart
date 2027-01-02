part of '../optimized_note_editor_page.dart';

/// The vocabulary settings the suggestion controller is configured with.
typedef _VocabularySettings = ({
  bool enabled,
  String trigger,
  VocabularyMatchOptions options,
  bool spaceAfterInsert,
  bool whileTyping,
});

_VocabularySettings _vocabularySettingsOf(EditorSettings settings) => (
  enabled: settings.vocabularySuggestionsEnabled,
  trigger: settings.vocabularyTriggerChar,
  options: settings.vocabularyMatchOptions,
  spaceAfterInsert: settings.vocabularySpaceAfterInsert,
  whileTyping: settings.vocabularySuggestWhileTyping,
);

/// The page whose note the counters were told of last, on the Mac; null once
/// that one is covered or gone ([_NoteEditorState._nameNoteToCounters]).
_NoteEditorState? _countersFollow;

/// What the editor page holds between builds, and the small things read
/// straight off it. The page's State is this class with the mixins of the
/// sibling files applied in the order [_OptimizedNoteEditorPageState] lists
/// them, and each of them sees only the ones before it — a member that an
/// earlier one needs from a later one is declared at the end of this class
/// and defined where it belongs.
abstract class _NoteEditorState extends State<OptimizedNoteEditorPage>
    with WidgetsBindingObserver, RouteAware {
  /// The bar's menu button and its ⋮ Settings item open the drawer through
  /// this key: the item's tap runs once the menu route is gone, from a
  /// context under no Scaffold of this page, so `Scaffold.of` cannot reach
  /// it.
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Mounted by the Mac's body alone, in an overlay over the note's own
  /// column.
  final GlobalKey _messagesKey = GlobalKey();

  /// What the page's messages are raised from. On the Mac they stand at the
  /// foot of the note, over its text, and move with its column; the window's
  /// overlay would centre them over the list as well. That one has them all
  /// the same while anything lies over the note, which would hide them, and
  /// while the page may be on its way out, which would take them along unread.
  BuildContext get _messageContext {
    final own = _messagesKey.currentContext;
    if (own == null || !_isFrontmost) return context;
    return _isExiting || _askedToLeave.isCompleted ? context : own;
  }

  /// Whether a message has the markdown bar of the phone's bottom edge to
  /// clear.
  bool get _barIsDocked => !MacLayout.active;

  /// Reaches the mounted find bar so the app-bar toggle can leave through
  /// the bar's own close, rather than a second path that skips its exit
  /// animation.
  final GlobalKey<NoteSearchBarState> _searchBarKey =
      GlobalKey<NoteSearchBarState>();
  late TextEditingController _titleController;
  late CodeLineEditingController _contentController;
  late FocusNode _contentFocusNode;

  /// The preview's own place for the keys, on the Mac alone: Page Up and Page
  /// Down come to it where the text had them as the preview covered it. No
  /// stop of ⇥, for nothing would show it there.
  final FocusNode _previewFocusNode = FocusNode(skipTraversal: true);
  late CodeScrollController _editorScrollController;
  late TextHistoryObserver _historyObserver;
  late ReEditorSearchController _searchController;
  late final VocabularySuggestionController _vocabularySuggestions;

  /// The vocabulary settings [_refreshVocabularies] last applied, or null
  /// before the first load. The settings bundle notifies on every font-size
  /// tap too, and re-running the refresh there would await the vocabulary
  /// service once per tap — on the typing path's own listener.
  _VocabularySettings? _appliedVocabularySettings;

  final GlobalKey _editorWrapperKey = GlobalKey();
  final GlobalKey _lineNumbersKey = GlobalKey();
  final GlobalKey _scrollIndicatorKey = GlobalKey();

  /// Every setting this page reads, as one listenable bundle, plus the
  /// font-size taps. Also half of the editor-mount gate: the skeleton
  /// stays up until it has loaded, so the `CodeEditor`'s [ValueKey] is
  /// already final the first time it is built (B4).
  final EditorSettingsController _editorSettings = EditorSettingsController();

  /// The note's persisted reading position, and the join that decides
  /// when it may be applied (B2).
  late final NoteEditorPositionController _position;

  /// Auto-save, the early create for brand-new notes, and the
  /// duplicate-title rules.
  late final NoteSaveCoordinator _saves;

  /// The paste reflow, the Enter list continuation, and the re-entrancy
  /// guard every programmatic edit runs under.
  late final EditorEditTracker _edits;

  /// Line and character counts for the stats bar.
  late final NoteEditorStatsTracker _stats;

  /// The span builder plus the two resolved render settings (money
  /// display, colour palette) both surfaces have to agree on.
  final EditorRenderController _render = EditorRenderController();

  /// Whether the in-note find session is open, mirrored from
  /// [_searchController] in [_onSearchChanged]. The span builder and the
  /// wrapper both read it as the second reveal input: find selects its
  /// match while the search field holds focus, and a match inside
  /// concealed syntax must still show.
  final ValueNotifier<bool> _findActive = ValueNotifier<bool>(false);

  /// Cached reference so we can dispatch [SetNoteContext] during [dispose].
  late final CounterBloc _counterBloc;

  /// Per-note counters' shortcut presses made while a new note has no id
  /// yet, net of decrements: filed on the note once its create lands, and
  /// gone with the page when it never does — see
  /// [CounterBloc.shortcutValue].
  final Map<String, int> _unfiledCounterPresses = {};

  /// Completes once the counter service holds the presses the create filed;
  /// null until there were any. A quit waits for it: the counters are flushed
  /// right after the page.
  Future<void>? _pressesFiled;

  /// The storage service's change events, for the merges a sync pull brings
  /// into this note, and in a column for what the list beside it does to it
  /// ([_NoteEditorBeside._onNoteChange]).
  late final StreamSubscription<NoteChange> _storageChanges;

  /// The claims a merge ends without announcing anything ([_onClaimReleased]).
  late final StreamSubscription<String> _claimReleases;

  /// The merges as they are stored, ahead of their announcement
  /// ([_onMergeStored]).
  late final StreamSubscription<Set<String>?> _mergesStored;

  /// The census dropped — a share act, a merge, the shared reader — for the
  /// sign on a note of mine ([_refreshSharedSign]).
  late final StreamSubscription<void> _shareFactsChanges;

  /// Takes the page's flush back out of the [UnsavedWorkRegistry].
  late final VoidCallback _unregisterUnsavedWork;

  /// Takes the page's guard back from its seat ([PageSeat.guard]).
  VoidCallback? _releaseGuard;

  /// The database this page's text belongs to.
  final int _database = DatabaseLifecycle.identity.value;

  /// Whether the app stands on that one: asked before anything the page reads
  /// of its note, writes or files. A page left standing over another one stores
  /// nothing until its own is back, for a note there may well have the same id.
  /// Closed for a moment and opened again, under a new name too, it is still
  /// the same.
  bool _isInItsDatabase() => _database == DatabaseLifecycle.identity.value;

  /// Answers a write [_isInItsDatabase] let nowhere: its asker waits for it.
  void _refuseWrite(OptimizedNoteEvent event) {
    final completer = switch (event) {
      CreateOptimizedNote(:final completer) => completer,
      UpdateOptimizedNote(:final completer) => completer,
      _ => null,
    };
    completer?.completeError(StateError('its database is not open'));
  }

  /// Whether the page is in a column of the Mac's shell. Settled once: a page
  /// never changes between a column and a route.
  late final bool _isSeated = ShellSeat.of(context) != null;

  /// Owns the markdown preview render pipeline (parse, chunk cache,
  /// scroll progress, search highlights). Created in [initState] and
  /// disposed in [dispose]. Provided to descendants via
  /// [BlocProvider.value] in [build]. Preview font size and lines-per-chunk
  /// live in this bloc's state — read via getters below.
  late final MarkdownPreviewBloc _previewBloc;

  /// The toolbar's resolved profile and shortcuts, or null until the bar
  /// bloc first answers.
  MarkdownBarLoaded? _bar;

  bool _isPreviewMode = false;
  bool _isTogglingPreview = false;
  Timer? _livePreviewDebounce;

  /// Whether the note's text has reached the editor — one part of
  /// [_isLoading].
  bool _contentLoaded = false;

  /// Whether the initial [_reloadSettings] has resolved the money config
  /// and the colour palette on top of the settings bundle. Part of
  /// [_isLoading]: both are render inputs, and applying either after the
  /// editor's first frame restyles every money row or coloured run in
  /// front of the reader.
  bool _renderConfigLoaded = false;

  /// Whether the toolbar bloc has answered this page's [LoadMarkdownBar]
  /// — with a profile or with an error. Part of [_isLoading]: the bar is
  /// built from the answer, and a bar that lands after the mount reflows
  /// under the editor.
  bool _barSettled = false;

  /// Whether [_focusNewNoteOnce] has already asked for focus.
  bool _newNoteFocusRequested = false;

  /// Whether [_applyTargetHeadingOnce] has run — the gate's callers run
  /// again on every settings reload, and a second jump would drag the
  /// caret back after the reader moved it.
  bool _targetHeadingApplied = false;

  /// The heading of a link that found the page in its column already
  /// ([_NoteEditorMount._onAskedAgain]), from when its text is the one to look
  /// in until the editor can show it.
  String? _headingAsked;

  /// Counts those links, each of which calls off the one before it.
  int _headingAsks = 0;

  /// The last re-read of the note on the way back to the page, over or not.
  Future<void>? _reread;

  /// Latched by the first Back the page handles, and released only when the
  /// pop it led to did not take the page (a drawer's local-history entry
  /// consumed it).
  ///
  /// The handler awaits the exit save, and a second Back arriving inside
  /// that await used to run the whole exit again — the second pop taking
  /// the folder page underneath with it. A Back with the drawer open never
  /// reaches the save at all: `PopScope(canPop: false)` outranks the
  /// route's local history in `popDisposition`, so the handler closes the
  /// drawer itself, otherwise the latch would stay set on a page that is
  /// still there (found on the emulator, 2026-09-07).
  bool _isExiting = false;

  /// Whether a run of [_openDoor] has opened something and is not over.
  bool _isDoorOpen = false;

  /// Counts those runs, each of which calls off the one before it.
  int _doorRuns = 0;

  /// Runs [open], which leads from the note to a sheet, a dialog or a page.
  ///
  /// Nearly every one of them reads something first, the note's row or a
  /// setting or the counters, and until its sheet is there nothing keeps a
  /// second press out: each would open one of its own over the first. So the
  /// last press goes ahead and calls off what still reads, and does not wait
  /// for it: that may wait for a write of the note's which never ends.
  ///
  /// [open] asks `mayOpen` once it has read what it needs, right before it
  /// opens or says anything, and of a mounted page alone: false where it was
  /// called off, where the page is on its way out, or where another has come
  /// over the note, whose reader pressed nothing here. From then on every door
  /// is shut until the run is over. What only writes into the note does not
  /// come through here.
  Future<T?> _openDoor<T>(
    Future<T?> Function(ValueGetter<bool> mayOpen) open,
  ) async {
    if (_isDoorOpen) return null;
    final run = ++_doorRuns;
    bool mayOpen() {
      if (run != _doorRuns || _isExiting || !_isFrontmost) return false;
      return _isDoorOpen = true;
    }

    try {
      return await open(mayOpen);
    } finally {
      if (run == _doorRuns) _isDoorOpen = false;
    }
  }

  /// Completed while the Mac's shell has the page asked whether it can go
  /// ([_NoteEditorNoteActions._writeToLeave]): its writes pass every hold but
  /// [_NoteEditorRemote._isUnsettled] then, one that is waiting in it too. What
  /// a hold protects is another device's text, and that goes to the
  /// [LateNoteWriter] with the page.
  Completer<void> _askedToLeave = Completer<void>();

  /// Whether the [LoadNoteContent] *this page* dispatched is still
  /// unanswered.
  ///
  /// One app-wide [OptimizedNoteBloc] serves every editor on a route, and two
  /// editors can be open over the same note at once — a `[[wiki link]]` from
  /// B back to A, or the same note reached twice through search. The id guard
  /// in the content listener cannot tell those two pages apart; this flag
  /// can, because only the page that asked has it raised (C1). In a column of
  /// the Mac's shell the bloc is the page's own, and no other's answer comes.
  bool _awaitingContentLoad = false;

  /// Whether that answer was that the text could not be read. It is awaited
  /// still: another page's load of the same note fills this one too.
  bool _hasLoadFailed = false;

  /// The folder the note lives in *now*: `widget.folderId` until the note is
  /// moved, from the page's own menu or, in a column, in the list beside it,
  /// which is why it is not read straight off the widget.
  late String _folderId = widget.folderId;

  /// That folder's name, for the menu's first row. Null until the read
  /// answers, and at root — where a note cannot live, so the fallback is
  /// only ever defensive.
  String? _folderName;

  /// A note the partner shares (share surfaces §6.13): no keyboard, no bar,
  /// no save of any kind — the database refuses a write of it. Decided from
  /// the metadata the page is opened with, every door hands it flagged, so
  /// the first frame is already the right one; the load sets it once more
  /// should the row on screen have been stale. Never cleared: a page that
  /// read the note as the partner's has turned its saves off for good.
  late bool _readOnly = widget.metadata?.fromPartner ?? false;

  /// The note is mine and lies in a folder I share: the bar's sign (§6.7).
  late bool _inSharedFolder = widget.metadata?.inSharedFolder ?? false;

  /// The partner's name and face, read once for a page that says either.
  /// Seeded from what the share service already holds, so the bar's sign
  /// names her from the first frame instead of "your partner" until the
  /// read answers.
  String? _partnerName =
      OptimizedNoteEditorPage.knownShare()?.audience?.displayName;
  AppUser? _partner =
      OptimizedNoteEditorPage.knownShare()?.audience?.members.firstOrNull;

  /// Whether the partner's name has been read; a read-only page's body
  /// waits for it, since its line is fixed for the visit.
  late bool _shareFactsLoaded = !_readOnly;

  /// Whether a pair holds and my shared rows wear their sign, as last read.
  /// Seeded from what the services already hold for this database, so a
  /// note of mine opens with its sign already right; for one never paired
  /// the pairing cache answers false and nothing is read at all.
  bool _paired = PairingService.pairedInMemory != false;
  bool _markMine = ShareService.publishedLook?.markMine ?? true;

  /// The read-only line has said once this visit why a box did not tick.
  bool _toldReadOnly = false;

  double _previousKeyboardHeight = 0;

  /// Last keyboard-visibility decision taken by [build], mirrored so
  /// callbacks outside the build phase can read [_showPreview].
  bool _lastKeyboardVisible = false;

  /// The preview's scroll controller, owned by [_previewBloc]. The
  /// bloc-view binds its own view key to it on mount, so the page holds
  /// no key of its own.
  PreviewScrollController get _previewController =>
      _previewBloc.scrollController;

  /// Whether the loading skeleton is still up.
  ///
  /// Every input the first frame is built from. The note's text is the
  /// obvious one; the settings bundle is the subtle one (B4), because the
  /// editor's [ValueKey] is derived from `liveMarkdownRendering` —
  /// mounting before that landed would remount the `CodeEditor` the moment
  /// it arrived, mid initialization. The stored position is applied before
  /// the editor's first layout, so that frame is already scrolled to it.
  /// The money config, the colour palette and the toolbar profile are the
  /// rest: each used to land a frame or two after the mount and restyle or
  /// reflow what was already on screen. With all of them gated, the body
  /// appears exactly once, fully formed — the loading state is a blank
  /// body, never half-built chrome that then shifts.
  bool get _isLoading =>
      !_contentLoaded ||
      !_editorSettings.loaded ||
      !_position.loaded ||
      !_renderConfigLoaded ||
      !_barSettled ||
      !_shareFactsLoaded;

  /// Convenience accessor for the current preview font size, sourced
  /// from [_previewBloc.state.fontSize]. Used by the toolbar build.
  double get _previewFontSize => _previewBloc.state.fontSize;

  /// Convenience accessor for the current preview chunk size,
  /// sourced from [_previewBloc.state.linesPerChunk]. Used by the
  /// editor's chunk debug visualization so editor and preview always
  /// agree on chunk boundaries.
  int get _previewLinesPerChunk => _previewBloc.state.linesPerChunk;

  /// Whether the (deprecated) preview surface is reachable at all: either
  /// the user opted back in, or live markdown rendering is off and the raw
  /// editor still needs a way to see rendered output.
  bool get _canPreview => _editorSettings.canPreview;

  /// The stored auto-reveal flag, gated on reachability: a `true` left
  /// over from before the preview was deprecated must not resurrect a
  /// surface the user can no longer reach. Never on the Mac, which shows no
  /// keyboard: the note could not be edited at all.
  bool get _previewWhenKeyboardHidden =>
      !MacLayout.active &&
      _canPreview &&
      _editorSettings.value.previewWhenKeyboardHidden;

  /// Whether the preview surface is what the user is looking at *right now*
  /// — the manual toggle, or the keyboard-hidden auto-reveal.
  bool get _showPreview =>
      _canPreview &&
      (_isPreviewMode || (_previewWhenKeyboardHidden && !_lastKeyboardVisible));

  /// The toolbar's shortcuts for the active profile, empty until the bar
  /// bloc answers.
  List<CustomMarkdownShortcut> get _shortcuts =>
      _bar?.currentShortcuts ?? const [];

  /// The bar profile currently active for this note.
  String get _activeBarProfileId =>
      _bar?.activeProfileId ?? MarkdownBarProfile.defaultProfileId;

  /// Whether this page knows whose its note is: the opener said it is hers,
  /// it is a new note, or its load was adopted ([_adoptShareFlags]). An
  /// editor opened over cold caches does not until then, and a leave
  /// before it is said in the share's words when the share ended under it.
  late bool _ownerKnown = _readOnly || widget.noteId == null;

  /// Whether nothing at all is over this page: for what opens something, writes
  /// late or closes the page, and for what can wait until the page is alone
  /// again. Both tap handlers take it after their awaits, because the tap
  /// interceptor fires on every re-tap by design: without it two quick taps on
  /// one `[[wiki link]]` (or one `#tag`) each finish their round trip and push
  /// their own page (B2).
  ///
  /// Asked of the seat in a column, whose pages all lie on the home route: its
  /// answer is true for a page under another one.
  bool get _isFrontmost => _isSeated
      ? PageSeat.of(context)?.isFrontmost ?? false
      : ModalRoute.of(context)?.isCurrent ?? false;

  /// Whether the page may say what is said once or never. In a column that is
  /// while no page is over it, for a sheet or a dialog there hides neither the
  /// note nor the message ([_messageContext]); a route stays silent under those
  /// too.
  bool get _isShown => _isSeated
      ? PageSeat.of(context)?.isShown ?? false
      : ModalRoute.of(context)?.isCurrent ?? false;

  /// Points the app's one counter bloc at this page's note, which is what the
  /// per-note counters of the bar count on.
  ///
  /// On the Mac a note takes another's place in one frame, the new page built
  /// before the old one is disposed, and one covered in its column stays
  /// mounted: there only the page shown names its note, and it is remembered
  /// which one did ([_leaveCounters]).
  void _nameNoteToCounters() {
    if (MacLayout.active) {
      if (!(PageSeat.of(context)?.isShown ?? true)) return;
      _countersFollow = this;
    }
    final noteId = _saves.effectiveNoteId ?? widget.noteId;
    _counterBloc.add(SetNoteContext(noteId: noteId));
    ShortcutHandlerFactory.counterHandler.setActiveNoteId(noteId);
  }

  /// Leaves the counters with no note, unless another page has named its own
  /// since.
  void _leaveCounters() {
    if (MacLayout.active && !identical(_countersFollow, this)) return;
    _countersFollow = null;
    _counterBloc.add(const SetNoteContext());
    ShortcutHandlerFactory.counterHandler.setActiveNoteId(null);
  }

  /// The page shows the note [noteId] from now on, which it did not open with:
  /// a column finds it under that one again, a relaunch too.
  void _showInSeat(String noteId, {required String folderId}) {
    if (PageSeat.of(context) case final ColumnSeat seat) {
      seat.nowShows(NavDestination.note(noteId: noteId, folderId: folderId));
    }
  }

  // What a first load has to make good, which the remote-change mixin defines
  // further down.
  void _catchUpWithMerges();
  String _firstTextOver(String loaded);

  // And what a re-read has to know of.
  String? get _deletedElsewhere;
}
