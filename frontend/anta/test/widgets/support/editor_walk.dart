import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/widgets/note_overflow_menu.dart';

import 'seated_editor_harness.dart';
import 'shell_harness.dart';

/// One step of a walk: what is done, a number that picks among what it can be
/// done to, and how long the app is given afterwards.
typedef Step = ({String what, int pick, int then});

/// How often each step comes in a mix.
typedef Mix = Map<String, int>;

const Mix everyday = {
  'type': 24,
  'save': 3,
  'empty': 1,
  'replace': 1,
  'undo': 3,
  'redo': 2,
  'rename': 1,
  'open': 8,
  'new': 2,
  'link': 2,
  'back': 3,
  'folder': 2,
  'section': 2,
  'taken away': 1,
  'reopen': 2,
  'dialog': 1,
  'over': 1,
  'pop': 3,
  'list delete': 1,
  'list rename': 1,
  'list move': 1,
  'push': 1,
  'begin': 6,
  'begin title': 2,
  'commit': 8,
  'commit cached': 4,
  'roll back': 1,
  'announce': 7,
  'merge': 5,
  'take back': 2,
  'hold updates': 2,
  'free updates': 3,
  'hold answers': 1,
  'free answers': 2,
  'hold creates': 1,
  'free creates': 2,
  'hold titles': 1,
  'free titles': 2,
  'hold loads': 1,
  'free loads': 2,
  'hold reads': 1,
  'free reads': 2,
  'fail updates': 1,
  'mend updates': 2,
  'fail creates': 1,
  'mend creates': 2,
  'fail reads': 1,
  'mend reads': 2,
  'close db': 1,
  'open db': 3,
  'away': 1,
  'home': 3,
  'hide': 2,
  'show': 3,
  'quit': 1,
  'killed': 1,
  'wait 1': 3,
  'wait 3': 3,
  'wait 6': 6,
  'wait 16': 1,
  'wait 31': 1,
};

/// A mix that writes on both sides of one note most of the time.
const Mix conflicts = {
  'conflict': 14,
  'type': 26,
  'save': 4,
  'wait 6': 14,
  'wait 1': 4,
  'begin': 10,
  'begin title': 4,
  'commit': 10,
  'commit cached': 5,
  'announce': 10,
  'roll back': 2,
  'merge': 8,
  'take back': 3,
  'push': 1,
  'undo': 4,
  'redo': 2,
  'rename': 1,
  'open': 5,
  'new': 1,
  'link': 2,
  'back': 3,
  'folder': 2,
  'section': 2,
  'taken away': 1,
  'reopen': 3,
  'dialog': 1,
  'over': 1,
  'pop': 3,
  'list delete': 1,
  'list rename': 1,
  'list move': 1,
  'hold updates': 3,
  'free updates': 5,
  'hold answers': 3,
  'free answers': 4,
  'hold creates': 2,
  'free creates': 3,
  'hold titles': 1,
  'free titles': 2,
  'hold loads': 1,
  'free loads': 2,
  'hold reads': 1,
  'free reads': 2,
  'fail updates': 1,
  'mend updates': 3,
  'fail creates': 1,
  'mend creates': 3,
  'fail reads': 1,
  'mend reads': 3,
  'close db': 1,
  'open db': 3,
  'away': 1,
  'home': 3,
  'hide': 1,
  'show': 3,
  'quit': 1,
  'killed': 1,
  'wait 31': 1,
};

/// A mix of pages that come over the note and go, while the other device writes
/// in it.
const Mix covers = {
  'type': 24,
  'save': 2,
  'undo': 1,
  'rename': 2,
  'open': 8,
  'link': 6,
  'over': 10,
  'dialog': 2,
  'pop': 16,
  'back': 3,
  'folder': 1,
  'section': 3,
  'begin': 9,
  'begin title': 3,
  'commit': 9,
  'commit cached': 5,
  'announce': 9,
  'merge': 3,
  'take back': 3,
  'push': 1,
  'hold updates': 3,
  'free updates': 4,
  'hold answers': 2,
  'free answers': 3,
  'hold titles': 1,
  'free titles': 2,
  'hold reads': 5,
  'free reads': 6,
  'fail updates': 1,
  'mend updates': 2,
  'hide': 2,
  'show': 3,
  'quit': 1,
  'killed': 2,
  'wait 1': 4,
  'wait 6': 8,
};

const int _stepCount = 60;

List<Step> stepsOf(int seed, Mix mix) {
  final random = Random(seed);
  // Each walk has a mix of its own, and leaves some of it out: one without a
  // failing disk goes further than one that has it all.
  // What ends another step is left in, or the walk would stand still after it.
  int mixed(String what, int weight) => switch (what) {
    'type' || 'open' || 'commit' || 'announce' => weight,
    'show' || 'pop' || 'back' || 'section' || 'open db' || 'home' => weight,
    _ when what.startsWith('free ') || what.startsWith('mend ') => weight,
    _ => weight * const [0, 0, 1, 1, 3][random.nextInt(5)],
  };
  final all = [
    for (final MapEntry(key: what, value: weight) in mix.entries)
      for (var i = mixed(what, weight); i > 0; i--) what,
  ];
  // A text is at stake from the start, and for a while before the end.
  String next(int i) => switch (all[random.nextInt(all.length)]) {
    'quit' || 'killed' when i < _stepCount ~/ 3 => 'type',
    final what => what,
  };
  return [
    (what: 'open', pick: random.nextInt(1000), then: 5),
    (what: 'type', pick: 0, then: random.nextInt(6)),
    for (var i = 0; i < _stepCount; i++)
      (
        what: next(i),
        pick: random.nextInt(1000),
        then: const [0, 0, 1, 2, 2, 3, 3, 4, 4, 5][random.nextInt(10)],
      ),
  ];
}

typedef Merge = ({
  String id,
  String? body,
  String? title,
  bool claimed,
  String? copy,
});

/// A person at the Mac and another device of theirs, both writing, and a
/// machine that is slow or fails: every word either of them typed is numbered,
/// and has to be in a note that is there once all has settled. Before that as
/// well, whenever the app says that nothing is unwritten.
class Walk {
  Walk(this.app, this.tester, {this.isPhone = false, this.home});

  final SeatedEditorHarness app;
  final WidgetTester tester;

  /// The phone's app: every page a route, no column, no quit. It may be ended
  /// while it is in the background.
  final bool isPhone;

  /// The database of the walk's notes, where it goes to another one on its way.
  final String? home;

  bool _isAway = false;

  /// The pages there were as the walk left its own database, and the ones that
  /// came before it was back, which belong to the other one.
  final Set<StatefulElement> _ours = {};
  final Set<StatefulElement> _foreign = {};

  bool _isOurs(StatefulElement page) =>
      _isAway ? _ours.contains(page) : !_foreign.contains(page);

  NavigatorState get _navigator => AppNavigator.navigatorKey.currentState!;

  NoteShelf get shelf => app.shelf;

  int _words = 0;

  /// Every word written, with the note it was written in: null for a new one.
  final Map<String, String?> written = {};

  /// The words somebody did away with, knowing it.
  final Set<String> givenUp = {};

  /// Those the person took out of a text, which an undo or a redo brings back.
  final Set<String> takenOut = {};

  /// What the other device has of each note, and had before its last change.
  final Map<String, String> synced = {};
  final Map<String, String> _former = {};
  int _copies = 0;

  /// How often it brought each text: one it takes back is brought again.
  final Map<String, int> _brought = {};

  bool _hasFailedReads = false;
  bool _hasHeldCreates = false;

  /// The note of each page that is open, and how many have gone from each note
  /// with something still to come: a write that is held, a merge to be told of.
  /// One that keeps a deleted note's text beside the engine's copy counts too.
  final Map<Element, String?> _pages = {};
  final Map<String, int> _left = {};

  List<Merge>? _transaction;
  Completer<void>? _announcing;

  bool isHidden = false;

  /// Whether the app has ended.
  bool isOver = false;
  List<String>? lostAtExit;
  bool _isQuitting = false;

  /// What was lost the first time the app said that nothing is unwritten.
  List<String> lostAtRest = const [];

  /// Why a quit asked the person though all was stored.
  final List<String> needless = [];

  /// The pages that did nothing on being asked, with all well.
  final List<String> dead = [];

  final List<String> trace = [];

  /// How often each step found something to be done to.
  final Map<String, int> did = {};

  /// The steps that found nothing to be done to.
  final List<String> undone = [];

  /// The steps so far that were more than a wait.
  int _acts = 0;
  final QuitGuard _quitGuard = QuitGuard();

  static final RegExp _word = RegExp(r'[tr]\d+;');

  static Set<String> wordsIn(String? text) => {
    for (final match in _word.allMatches(text ?? '')) match[0]!,
  };

  String _newWord(String kind, String? note) {
    final word = '$kind${++_words};';
    written[word] = note;
    return word;
  }

  Map<String, String> get _stored => switch (home) {
    final database? => shelf.liveIn(database),
    null => shelf.live,
  };

  List<String> get lost {
    final kept = {for (final body in _stored.values) ...wordsIn(body)};
    final done = {...kept, ...givenUp, ...takenOut};
    return [
      for (final word in written.keys)
        if (!done.contains(word)) word,
    ];
  }

  /// The notes deleted in the list so far, some of which a merge has brought
  /// back.
  final Set<String> _deletedInList = {};

  /// The note in front, where what it shows is not what is stored of it.
  ///
  /// A page on the phone does not say that it shows the new note by now in which
  /// it kept its text of a deleted one.
  List<String> get unlikeShown {
    final editor = shown;
    final id = editor == null ? null : noteOf(editor);
    if (id == null || !_stored.containsKey(id)) return const [];
    if (isPhone &&
        _deletedInList.contains(id) &&
        shelf.created.any((kept) => _stored[kept] == editor!.text)) {
      return const [];
    }
    return [
      if (editor!.text != _stored[id])
        '$id shows "${editor.text}" and has "${_stored[id]}"',
    ];
  }

  /// The texts that stand in more of the notes made on the way than there was
  /// cause for. Where reads have failed there may be: a text that cannot be
  /// looked for is filed once more at worst. So is one that a page could not
  /// file in time, where a later merge had it filed by then, and one that comes
  /// into a note a page has gone from early: what that page left to do is done
  /// behind it, and by the next page of the note once more. The engine files a
  /// text at each merge that goes over it, which counts once. A note's own text
  /// is one of them, unless it came back to one it was before.
  List<String> get twice {
    if (_hasFailedReads) return const [];
    final made = <String, int>{};
    for (final body in [
      for (final id in shelf.created) _stored[id],
      if (!_hasHeldCreates) ...{
        for (var i = 1; i <= _copies; i++) _stored['copy-$i'],
      },
      if (!const ['undo', 'redo', 'take back'].any(did.containsKey))
        for (final MapEntry(key: id, value: body) in _stored.entries)
          if (id.length == 1) body,
    ]) {
      if (body == null || wordsIn(body).isEmpty) continue;
      made.update(body, (times) => times + 1, ifAbsent: () => 1);
    }
    int cause(String body) =>
        max(1, _brought[body] ?? 0) *
        wordsIn(body).fold(1, (most, word) {
          return max(most, 1 + (_left[written[word]] ?? 0));
        });
    return [
      for (final MapEntry(key: body, value: times) in made.entries)
        if (times > cause(body)) '$times have "$body"',
    ];
  }

  void _lookForGone() {
    final open = {
      for (final editor in app.editors)
        if (editor.isMounted && !_isOnItsWayOut(editor))
          editor.page: noteOf(editor),
    };
    if (!_isWell) {
      for (final MapEntry(key: page, value: id) in _pages.entries) {
        if (id != null && !open.containsKey(page)) _countLeft(id);
      }
    }
    _pages
      ..clear()
      ..addAll(open);
  }

  void _countLeft(String id) =>
      _left.update(id, (pages) => pages + 1, ifAbsent: () => 1);

  static bool _isOnItsWayOut(Editor editor) =>
      switch (PageSeat.of(editor.page)) {
        RouteSeat(:final route) => !route.isActive,
        _ => false,
      };

  /// The window is hidden and comes back, twice: in between the person writes
  /// on, for the text on the screen may be older than the note's.
  Future<void> flush() async {
    for (final isLast in const [false, true]) {
      await _hide();
      await SeatedEditorHarness.settle(tester);
      _show();
      await SeatedEditorHarness.outlastAutoSave(tester);
      if (!isLast) await _type();
    }
    trace.add('--- flushed\n    ${_look()}');
  }

  /// All is well by now: the note in front opens its title, which it does not
  /// while it is on its way out, and on the phone it goes when it is asked to,
  /// as do those behind it. Answers the first that does not.
  Future<List<String>> leaveEach() async {
    for (var pages = 0; app.editors.isNotEmpty; pages++) {
      final editor = shown;
      if (editor != null) {
        if (!await editor.openTitle(tester)) {
          return ['${noteOf(editor)} opens nothing'];
        }
        await _popInFront();
      }
      if (!isPhone || !_navigator.canPop()) break;
      final hasGone = await _popInFront();
      if (editor != null && editor.isMounted) {
        return ['${noteOf(editor)} stays'];
      }
      if (!hasGone) return ['a page that shows no note stays'];
      if (pages > 50) return ['the pages stay'];
    }
    return const [];
  }

  /// How long a page may take to go. It stores its place and its text first, in
  /// real time, and a machine that is busy with other suites takes many times
  /// what it does alone. Under the auto-save's debounce, which would else write
  /// for a Back that does not.
  static const Duration _longestWayOut = Duration(seconds: 4);

  /// Presses Back, and answers whether what was in front has gone by it.
  Future<bool> _popInFront() async {
    late Route<dynamic> front;
    _navigator.popUntil((route) {
      front = route;
      return true;
    });
    unawaited(_navigator.maybePop());
    await SeatedEditorHarness.settle(tester);
    final waited = Stopwatch()..start();
    while (front.isActive && waited.elapsed < _longestWayOut) {
      await SeatedEditorHarness.settle(tester, rounds: 1);
    }
    // The frame its slide starts from, the slide, and the one without it.
    await SeatedEditorHarness.settle(tester, rounds: 1);
    await tester.pump(const Duration(milliseconds: 500));
    await SeatedEditorHarness.settle(tester, rounds: 1);
    return !front.isActive;
  }

  /// The words that stand in another of the first notes than their own.
  List<String> get misplaced => [
    for (final MapEntry(key: id, value: body) in _stored.entries)
      if (id.length == 1)
        for (final word in wordsIn(body))
          if (written[word] != null && written[word] != id) '$word in $id',
  ];

  // --- What is on the screen -------------------------------------------

  bool get _isCovered => find.byType(Dialog).evaluate().isNotEmpty;

  static String? noteOf(Editor editor) {
    final seat = PageSeat.of(editor.page);
    if (seat is ColumnSeat) return seat.entry.destination?.noteId;
    return (editor.page.widget as OptimizedNoteEditorPage).noteId;
  }

  /// The editor the person sees and can type in.
  Editor? get shown {
    if (isHidden || _isCovered) return null;
    for (final editor in app.editors.reversed) {
      if (!editor.isMounted || !editor.isReady) continue;
      if (!(PageSeat.of(editor.page)?.isShown ?? false)) continue;
      return _isOurs(editor.page) ? editor : null;
    }
    return null;
  }

  /// Whether the page in front only waits for its note to be read.
  bool get _isComing =>
      !isHidden &&
      !_isCovered &&
      !_isAway &&
      !shelf.isClosed &&
      !shelf.failsReads &&
      shelf.loadGate == null &&
      shelf.heldReads == null &&
      shelf.transaction == null &&
      app.editors.any(
        (editor) =>
            editor.isMounted &&
            !editor.isReady &&
            (PageSeat.of(editor.page)?.isShown ?? false),
      );

  /// The page a note is picked from.
  BuildContext? get _asking {
    if (isHidden || _isCovered || _isAway) return null;
    return find.byType(StubPage).evaluate().lastOrNull;
  }

  List<String> get _liveIds => shelf.live.keys.toList()..sort();

  /// Whether the machine does as it is told, with no merge under way.
  bool get _isWell => _isWorking && _announcing == null;

  /// The same, though one may be stored that is still to be told of.
  bool get _isWorking =>
      !_isAway &&
      !shelf.isClosed &&
      _transaction == null &&
      !shelf.failsUpdates &&
      !shelf.failsCreates &&
      !shelf.failsReads &&
      shelf.updateGate == null &&
      shelf.answerGate == null &&
      shelf.createGate == null &&
      shelf.titleGate == null &&
      shelf.loadGate == null &&
      shelf.heldReads == null;

  // --- The other device ------------------------------------------------

  /// The note last typed in, which most of what the other device does is to.
  String? _latest;

  /// The notes merged into since reads were held. No second merge of one comes
  /// ahead of a read that was asked for at the first.
  final Set<String> _unread = {};

  /// [goesBack] where it takes its last change back, [isRename] where it gives
  /// the note a title and leaves the text as it has it.
  Future<bool> _begin(
    int pick, {
    bool goesBack = false,
    bool isRename = false,
  }) async {
    if (_transaction != null || _announcing != null) return false;
    if (_isAway || shelf.isClosed) return false;
    final ids = synced.keys.toList()..sort();
    if (ids.isEmpty) return false;
    final id = pick % 4 != 0 && synced.containsKey(_latest)
        ? _latest!
        : ids[pick % ids.length];
    if (shelf.loadGate == null && shelf.heldReads == null) _unread.clear();
    if (goesBack && !_former.containsKey(id)) return false;
    // A page of changes has a note once, and at times more notes than one.
    final changed = [
      ...{id, if (pick ~/ 7 % 4 == 0) ids[pick ~/ 3 % ids.length]},
    ].where(_unread.add).toList();
    if (changed.isEmpty) return false;
    shelf.transaction = Completer<void>();
    // What was sent before it lands before it reads.
    await _breathe(1);
    _transaction = [
      for (final (i, id) in changed.indexed)
        _mergeInto(
          id,
          pick + 10 * i,
          former: goesBack ? _former[id] : null,
          isRename: isRename,
        ),
    ];
    return true;
  }

  Merge _mergeInto(
    String id,
    int pick, {
    String? former,
    bool isRename = false,
  }) {
    final local = shelf.live[id];
    final isPending = local != null && local != synced[id];
    final text = isRename ? synced[id] : former;
    final isDelete = text == null && pick ~/ 10 % 8 == 0;
    final body = isDelete ? null : text ?? '${synced[id]} r${++_words};';
    var claimed = false;
    String? copy;
    if (isPending && local != (body ?? '')) {
      claimed = OpenNoteRegistry.claimsConflictFiling(id);
      if (!claimed) copy = local;
      final what = claimed ? 'claimed' : 'copied by the engine';
      did[what] = (did[what] ?? 0) + 1;
    }
    return (
      id: id,
      body: body,
      title: isRename || pick ~/ 100 % 5 == 0 ? 'Renamed far $pick' : null,
      claimed: claimed,
      copy: copy,
    );
  }

  void _endTransaction() {
    _transaction = null;
    final running = shelf.transaction;
    shelf.transaction = null;
    running?.complete();
  }

  /// [isCached] where the notes are read as they were until it is told of.
  bool _commit([int pick = 1, bool isCached = false]) {
    final merges = _transaction;
    if (merges == null) return false;
    final announcements = [
      for (final merge in merges) _store(merge, isCached: isCached),
    ];
    _endTransaction();
    final announced = _announcing = Completer<void>();
    _untold = {for (final merge in merges) ...wordsIn(merge.body)};
    // The rows are read back first: an instant as a rule, and at times longer
    // than a quit waits.
    final limit = Duration(seconds: pick % 5 == 0 ? 5 : 2);
    unawaited(
      OpenNoteRegistry.whileAnnouncing(() async {
        await Future.any([announced.future, Future<void>.delayed(limit)]);
        _announcing = null;
        _untold = const {};
        for (final announce in announcements) {
          announce();
        }
      }, notes: {for (final merge in merges) merge.id}),
    );
    return true;
  }

  /// The words of the merges that are stored and still to be told of.
  Set<String> _untold = const {};

  /// Stores [merge], and answers what announces it.
  void Function() _store(Merge merge, {required bool isCached}) {
    final id = merge.id;
    final body = merge.body;
    final giveUpUndone = _giveUp(id, before: synced[id]!, after: body);
    if (merge.copy case final copy?) {
      shelf.put('copy-${++_copies}', copy, title: 'Copy $_copies of $id');
    }
    if (body == null) {
      synced.remove(id);
      shelf.buryUnannounced(id, isCached: isCached);
      // A page that has a title alone to write claims no text, and keeps it
      // under that title: one more than the engine's copy.
      var isKeptTwice = merge.copy != null && _unsavedOf(id).isNotEmpty;
      return () {
        isKeptTwice |= merge.copy != null && _unsavedOf(id).isNotEmpty;
        if (isKeptTwice) _countLeft(id);
        giveUpUndone();
        shelf.isClosed
            ? shelf.announceUnread(id, null)
            : shelf.announceBuried(id);
      };
    }
    // One of the title alone brings its text again where this device's own was
    // written over it, and to a page that could not file it yet.
    if (body != synced[id] || body != _stored[id] || _hasHeldCreates) {
      _brought.update(body, (times) => times + 1, ifAbsent: () => 1);
    }
    final merged = shelf.commitMerge(
      id,
      body,
      title: merge.title,
      isCached: isCached,
    );
    if (body != synced[id]) {
      _former[id] = synced[id]!;
      synced[id] = body;
    }
    for (final word in wordsIn(body)) {
      written.putIfAbsent(word, () => id);
    }
    return () {
      giveUpUndone();
      shelf.isClosed
          ? shelf.announceUnread(id, body)
          : shelf.announceMerged(merged, body);
    };
  }

  /// What the other device does away with in [id] is given up, but for what a
  /// text of here holds that it has not seen: that is kept whole, by the note
  /// or beside it.
  ///
  /// Answers what gives up the rest as the change is announced: where an undo
  /// has taken such a text back by then, the note takes the change.
  void Function() _giveUp(
    String id, {
    required String before,
    required String? after,
  }) {
    final gone = wordsIn(before).difference(wordsIn(after));
    final unseen = _unsavedOf(id);
    final kept = {
      for (final text in [
        shelf.live[id],
        for (final editor in unseen) editor.text,
      ])
        if (text != before && text != after) ...wordsIn(text),
    };
    givenUp.addAll(gone.difference(kept));
    return () {
      if (unseen.any((editor) => editor.isMounted && editor.text == before)) {
        givenUp.addAll(gone);
      }
    };
  }

  /// The pages of [id] that have something still to write.
  List<Editor> _unsavedOf(String? id) => [
    for (final editor in app.editors)
      if (editor.isMounted &&
          editor.isReady &&
          _isOurs(editor.page) &&
          noteOf(editor) == id &&
          editor.saveStatus != SaveStatus.saved)
        editor,
  ];

  bool _rollBack() {
    final merges = _transaction;
    if (merges == null) return false;
    _endTransaction();
    for (final merge in merges) {
      if (merge.claimed) OpenNoteRegistry.release(merge.id);
    }
    return true;
  }

  bool _announce() {
    final announcing = _announcing;
    if (announcing == null || announcing.isCompleted) return false;
    announcing.complete();
    return true;
  }

  // --- The person ------------------------------------------------------

  Future<bool> _type() async {
    for (var i = 0; i < 100 && _isComing; i++) {
      await SeatedEditorHarness.settle(tester, rounds: 1);
    }
    final editor = shown;
    if (editor == null) return false;
    final word = _newWord('t', _latest = noteOf(editor));
    await editor.type(tester, ' $word');
    return true;
  }

  /// The menu bar's Save, which the phone does without.
  bool _save() {
    final save = AppCommands.instance.bindingOf(AppCommandId.save);
    if (shown == null || !(save?.read().isEnabled ?? false)) return false;
    AppCommands.instance.invoke(AppCommandId.save);
    return true;
  }

  Future<bool> _replace(String Function(String? note) text) async {
    final editor = shown;
    if (editor == null || editor.text.isEmpty) return false;
    takenOut.addAll(wordsIn(editor.text));
    await editor.replaceAll(tester, text(noteOf(editor)));
    return true;
  }

  /// The text goes to one it was before, which may be the one that is stored
  /// or the one a write that is out has replaced. A word that stands in both
  /// may be one taken out in an earlier page of the note, and stays that.
  Future<bool> _goBack({required bool on}) async {
    final editor = shown;
    if (editor == null || !(on ? editor.canRedo : editor.canUndo)) return false;
    final before = wordsIn(editor.text);
    on ? await editor.redo(tester) : await editor.undo(tester);
    final after = wordsIn(editor.text);
    takenOut
      ..addAll(before.difference(after))
      ..removeAll(after.difference(before));
    return true;
  }

  Future<bool> _rename(int pick) async {
    final editor = shown;
    if (editor == null) return false;
    for (var i = 0; !await editor.openTitle(tester); i++) {
      if (!_isStillWith(editor)) return false;
      if (i == 4) {
        dead.add('${noteOf(editor)} opened no title');
        return false;
      }
      await SeatedEditorHarness.settle(tester);
    }
    await Editor.enterTitle(tester, pick.isEven ? 'Named $pick' : 'Taken');
    return true;
  }

  /// Whether [editor] is in front with all well. A page that then answers
  /// nothing is on its way out, and has gone in a moment.
  bool _isStillWith(Editor editor) =>
      _isWell && identical(shown?.page, editor.page);

  bool _open(int pick, {bool isNew = false}) {
    // One that cannot be read shows an error, and nobody types in it.
    if (shelf.failsReads && pick % 3 != 0) return false;
    if (isNew) return _openNote(null);
    final ids = _liveIds;
    return ids.isNotEmpty && _openNote(ids[pick % ids.length]);
  }

  bool _openNote(String? id) {
    final asking = _asking;
    if (asking == null || shelf.isClosed) return false;
    if (id != null && !_mayOpen(id)) return false;
    unawaited(
      AppNavigator.toNoteEditor(
        asking,
        folderId: editorFolder,
        noteId: id,
        metadata: id == null ? null : shelf.storedMetadata(id),
      ),
    );
    return true;
  }

  bool _link(int pick) {
    final editor = shown;
    final ids = _liveIds;
    if (editor == null || ids.isEmpty) return false;
    final title = shelf.titleOf(ids[pick % ids.length]) ?? '';
    if (_isAway || title.isEmpty) return false;
    // A link goes by the title, which two copies of one note may share.
    bool isMeant(String id) => shelf.titleOf(id) == title;
    if (!ids.where(isMeant).every(_mayOpen)) return false;
    editor.tapWikiLink(title);
    return true;
  }

  /// The note's *Open folder*, whose folder is gone: that leads to the root,
  /// which is always there. On the phone it is a way out, and takes every page
  /// between along. At times nothing comes in between, and the note has to go,
  /// unless it stands beside that folder's list already.
  Future<bool> _folder(int pick) async {
    final editor = shown;
    if (editor == null || _isAway) return false;
    app.folders.nearest = '';
    final isBeside =
        PageSeat.of(editor.page) is ColumnSeat &&
        app.shell.controller.section == null;
    // Uncovered in this very moment, and not drawn yet.
    final menu = find.descendant(
      of: find.byElementPredicate(
        (element) => identical(element, editor.page),
        skipOffstage: false,
      ),
      matching: find.byType(NoteOverflowMenu, skipOffstage: false),
      skipOffstage: false,
    );
    tester.widget<NoteOverflowMenu>(menu).onOpenFolder();
    if (pick.isEven || isBeside) return true;
    for (var i = 0; _isStillWith(editor); i++) {
      if (i == 20) {
        dead.add('${noteOf(editor)} did not go to its folder');
        break;
      }
      await tester.pump(const Duration(milliseconds: 100));
      await SeatedEditorHarness.settle(tester, rounds: 1);
    }
    return true;
  }

  /// Not where the page would take for its own what was read for one before it,
  /// ahead of a change: the phone's share a bloc. The database answers in the
  /// order it is asked, so that one has its text by then.
  bool _mayOpen(String id) =>
      !_wouldHideText(id) && !(isPhone && shelf.hasOldRead(id));

  /// Whether [id] would be opened over an editor of it that may have more to
  /// write. The second shows what is stored: that it knows nothing of what the
  /// first has yet to write is a known limit.
  bool _wouldHideText(String id) =>
      (isPhone || !_isHomeInFront) &&
      OpenNoteRegistry.isOpen(id) &&
      (!_isWorking || app.unsavedWork.hasUnwritten);

  /// Whether the page under [editor] may show the same note. It reads that again
  /// on the way back alone, and none is taken away from over it.
  bool _isOverItsTwin(Editor editor) =>
      (isPhone || !_isHomeInFront) &&
      app.editors.where((other) => other.isMounted).length > 1;

  bool _takeAway() {
    final editor = shown;
    if (editor == null || _isOverItsTwin(editor)) return false;
    PageSeat.of(editor.page)!.leave();
    return true;
  }

  /// The page goes, a write of it still out most of the time, and its note is
  /// opened again at once and typed in.
  Future<bool> _reopen(int pick) async {
    final editor = shown;
    final id = editor == null ? null : noteOf(editor);
    if (_asking == null || !_liveIds.contains(id)) return false;
    if (shelf.isClosed || _isOverItsTwin(editor!)) return false;
    if (pick % 3 != 0) {
      shelf.updateGate ??= Completer<void>();
      await _type();
      await _wait(6100);
      if (!identical(shown?.page, editor.page)) return true;
    }
    PageSeat.of(editor.page)!.leave();
    await _breathe(3);
    if (!_openNote(id)) return true;
    await _breathe(5);
    await _type();
    return true;
  }

  bool _section(int pick) {
    if (isPhone || isHidden || _isCovered || !_isHomeInFront) return false;
    unawaited(
      pick % 3 == 0
          ? app.shell.open(calendarPlace)
          : app.shell.open(allNotesPlace, page: const StubPage('list')),
    );
    return true;
  }

  bool get _isHomeInFront => app.shell.controller.isInFront;

  bool _dialog() {
    if (isHidden || _isCovered) return false;
    unawaited(
      showDialog<void>(
        context: _navigator.context,
        builder: (_) => const AlertDialog(content: Text('dialog')),
      ),
    );
    return true;
  }

  bool _over() {
    if (isHidden || _isCovered) return false;
    if (isPhone) {
      unawaited(
        _navigator.push(
          MaterialPageRoute<void>(builder: (_) => const StubPage('over it')),
        ),
      );
      return true;
    }
    if (!_isHomeInFront) return false;
    unawaited(
      app.shell.open(overWindowPlace, page: const StubPage('over it all')),
    );
    return true;
  }

  Future<bool> _pop() async {
    if (isHidden || !_navigator.canPop()) return false;
    // A route is asked only once it has been drawn.
    await tester.pump();
    if (!_navigator.canPop()) return false;
    unawaited(_navigator.maybePop());
    return true;
  }

  /// [change] of a note in the list, which comes behind what was written before
  /// it.
  bool _inList(int pick, void Function(String id) change) {
    final ids = _liveIds;
    if (_asking == null || ids.isEmpty || shelf.isClosed) return false;
    final id = ids[pick % ids.length];
    unawaited(
      shelf.inTurn(() {
        if (!shelf.isDeleted(id)) change(id);
      }),
    );
    return true;
  }

  void _deleteInList(String id) {
    _deletedInList.add(id);
    givenUp.addAll(wordsIn(shelf.live[id]));
    // What was merged into it goes with it, where no copy holds that yet.
    givenUp.addAll([
      for (final MapEntry(key: word, value: note) in written.entries)
        if (note == id) word,
    ]);
    for (final editor in app.editors) {
      if (editor.isReady && noteOf(editor) == id) {
        givenUp.addAll(wordsIn(editor.text));
      }
    }
    unawaited(shelf.deleteNote(id));
  }

  /// The phone pauses the app and ends it in a moment, which nobody hears of.
  /// What a merge brought that nobody has been told of yet may be under the
  /// page's text then, which is written ahead of that: a known limit.
  Future<bool> _kill() async {
    if (!isPhone || isHidden || !_isWorking) return false;
    await _hide();
    await SeatedEditorHarness.settle(tester);
    isOver = true;
    lostAtExit = [
      for (final word in lost)
        if (!_untold.contains(word)) word,
    ];
    return true;
  }

  /// Whether two pages of one note have a text to write each, the one above on
  /// its way out after a write that failed. What has every page write before
  /// that one is gone leaves the note with the later text: a known limit.
  bool get _hasTwoToWrite => app.editors.map(noteOf).nonNulls.any((id) {
    final unsaved = _unsavedOf(id);
    return unsaved.length > 1 && unsaved.any(_isOnItsWayOut);
  });

  bool _quit() {
    if (isPhone || _isQuitting) return false;
    _isQuitting = true;
    final acts = _isWell ? _acts : null;
    unawaited(
      answerExitRequest(
        mayQuit: _quitGuard.mayQuit,
        flush: () => flushBeforeAppExit(
          unsavedWork: app.unsavedWork,
          afterwards: const [],
          guard: _quitGuard,
          quitAnyway: () async {
            if (acts == _acts && _isWell && lost.isEmpty) {
              needless.add('after ${trace.length} lines of the trace');
            }
            return false;
          },
        ),
      ).then((answer) {
        _isQuitting = false;
        trace.add('    the quit is answered: ${answer.name}');
        did['quit ${answer.name}'] = (did['quit ${answer.name}'] ?? 0) + 1;
        if (answer == AppExitResponse.exit && !isOver) {
          isOver = true;
          lostAtExit = lost;
        }
      }),
    );
    return true;
  }

  Future<bool> _hide() async {
    if (isHidden) return false;
    isHidden = true;
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    if (isPhone) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    } else {
      unawaited(app.unsavedWork.flushAll());
    }
    return true;
  }

  bool _show() {
    if (!isHidden) return false;
    isHidden = false;
    if (isPhone) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    }
    app.windowComesBack(tester);
    return true;
  }

  // --- The machine -----------------------------------------------------

  bool _hold(Completer<void>? Function() get, void Function() set) {
    if (get() != null) return false;
    set();
    return true;
  }

  bool _free(Completer<void>? gate, void Function() clear) {
    if (gate == null) return false;
    clear();
    gate.complete();
    return true;
  }

  Future<bool> _wait(int milliseconds) async {
    await tester.pump(Duration(milliseconds: milliseconds));
    await SeatedEditorHarness.settle(tester, rounds: 3);
    return true;
  }

  Future<bool> _do(Step step) async {
    final pick = step.pick;
    switch (step.what) {
      case 'type':
        return _type();
      case 'conflict':
        // Written and stored, written on, and then the other device's comes.
        if (!await _type()) return false;
        await _wait(6100);
        await _type();
        return _begin(pick | 1);
      case 'save':
        return _save();
      case 'empty':
        return _replace((_) => '');
      case 'replace':
        return _replace((note) => 'anew ${_newWord('t', note)}');
      case 'undo':
        return _goBack(on: false);
      case 'redo':
        return _goBack(on: true);
      case 'rename':
        return _rename(pick);
      case 'open':
        return _open(pick);
      case 'new':
        return _open(pick, isNew: true);
      case 'link':
        return _link(pick);
      case 'back':
        if (isPhone || isHidden || _isCovered) return false;
        unawaited(AppNavigator.goBack());
        return true;
      case 'folder':
        return _folder(pick);
      case 'section':
        return _section(pick);
      case 'taken away':
        return _takeAway();
      case 'reopen':
        return _reopen(pick);
      case 'dialog':
        return _dialog();
      case 'over':
        return _over();
      case 'pop':
        return _pop();
      case 'list delete':
        return _inList(pick, _deleteInList);
      case 'list rename':
        return _inList(pick, (id) => shelf.renameInList(id, 'Listed $pick'));
      case 'list move':
        return _inList(
          pick,
          (id) => shelf.moveInList(id, pick.isEven ? 'folder-2' : editorFolder),
        );
      case 'push':
        // It comes in the run that merges, once what was merged is announced.
        if (_transaction != null || _announcing != null) return false;
        if (_isAway || shelf.isClosed) return false;
        synced
          ..removeWhere((id, _) => shelf.isDeleted(id))
          ..addAll(shelf.live);
        return true;
      case 'begin':
        return _begin(pick);
      case 'begin title':
        return _begin(pick, isRename: true);
      case 'commit':
        return _commit(pick);
      case 'commit cached':
        return _commit(pick, true);
      case 'roll back':
        return _rollBack();
      case 'announce':
        return _announce();
      case 'merge':
        return await _begin(pick) && _commit() && _announce();
      case 'take back':
        if (!await _begin(pick, goesBack: true)) return false;
        return pick.isOdd || _commit() && _announce();
      case 'hold updates':
        return _hold(
          () => shelf.updateGate,
          () => shelf.updateGate = Completer<void>(),
        );
      case 'free updates':
        return _free(shelf.updateGate, () => shelf.updateGate = null);
      case 'hold answers':
        return _hold(
          () => shelf.answerGate,
          () => shelf.answerGate = Completer<void>(),
        );
      case 'free answers':
        return _free(shelf.answerGate, () => shelf.answerGate = null);
      case 'hold creates':
        _hasHeldCreates = true;
        return _hold(
          () => shelf.createGate,
          () => shelf.createGate = Completer<void>(),
        );
      case 'free creates':
        return _free(shelf.createGate, () => shelf.createGate = null);
      case 'hold titles':
        return _hold(
          () => shelf.titleGate,
          () => shelf.titleGate = Completer<void>(),
        );
      case 'free titles':
        return _free(shelf.titleGate, () => shelf.titleGate = null);
      case 'hold loads':
        return _hold(
          () => shelf.loadGate,
          () => shelf.loadGate = Completer<void>(),
        );
      case 'free loads':
        return _free(shelf.loadGate, () => shelf.loadGate = null);
      case 'hold reads':
        return _hold(
          () => shelf.heldReads,
          () => shelf.heldReads = Completer<void>(),
        );
      case 'free reads':
        final gate = shelf.heldReads;
        if (gate == null) return false;
        shelf.heldReads = null;
        gate.complete();
        return true;
      case 'fail updates':
        return shelf.failsUpdates = true;
      case 'mend updates':
        shelf.failsUpdates = false;
        return true;
      case 'fail creates':
        return _hasHeldCreates = shelf.failsCreates = true;
      case 'mend creates':
        shelf.failsCreates = false;
        return true;
      case 'fail reads':
        return _hasFailedReads = shelf.failsReads = true;
      case 'mend reads':
        shelf.failsReads = false;
        return true;
      case 'close db':
        if (_isAway || shelf.isClosed) return false;
        if (_transaction != null || _announcing != null) return false;
        app.closeDatabase();
        return _hasFailedReads = true;
      case 'open db':
        if (!shelf.isClosed) return false;
        app.reopenDatabase();
        return true;
      case 'away':
        if (home == null || _isAway || shelf.isClosed) return false;
        if (_transaction != null || _announcing != null) return false;
        // What was asked for is there before.
        await tester.pump();
        _ours.addAll([for (final editor in app.editors) editor.page]);
        _isAway = _hasFailedReads = true;
        await app.switchTo(tester, 'elsewhere');
        return true;
      case 'home':
        return _goHome();
      case 'hide' || 'quit' || 'killed' when _hasTwoToWrite:
        return false;
      case 'hide':
        return _hide();
      case 'show':
        return _show();
      case 'quit':
        return _quit();
      case 'killed':
        return _kill();
      case final what when what.startsWith('wait '):
        return _wait(int.parse(what.substring(5)) * 1000 + 100);
    }
    throw StateError('no such step: ${step.what}');
  }

  Future<bool> _goHome() async {
    if (!_isAway) return false;
    _foreign.addAll([
      for (final editor in app.editors)
        if (!_ours.contains(editor.page)) editor.page,
    ]);
    _isAway = false;
    await app.switchTo(tester, home!);
    return true;
  }

  Future<void> _breathe(int then) async {
    switch (then) {
      case 0:
        return;
      case 1:
        for (var i = 0; i < 5; i++) {
          await null;
        }
      case 2:
        await tester.pump();
      case 3:
        await SeatedEditorHarness.settle(tester, rounds: 1);
      case 4:
        await SeatedEditorHarness.settle(tester, rounds: 4);
      default:
        await SeatedEditorHarness.settle(tester, rounds: 12);
    }
  }

  String _look() {
    final editors = [
      for (final editor in app.editors)
        if (editor.isMounted)
          '${noteOf(editor) ?? 'new'}'
              '${editor.isReady ? '"${editor.text}"' : ' loading'}'
              '${identical(editor.page, shown?.page) ? '*' : ''}',
    ];
    return '${editors.join(' | ')}   rows $_stored';
  }

  Future<void> run(List<Step> steps) async {
    for (final (i, step) in steps.indexed) {
      if (isOver) return;
      final before = _words;
      if (!step.what.startsWith('wait ')) _acts++;
      final done = await _do(step);
      if (done) {
        did[step.what] = (did[step.what] ?? 0) + 1;
        trace.add(
          '${i.toString().padLeft(3)} ${step.what} ${step.pick} then '
          '${step.then}${_words > before ? ' [$_words]' : ''}   ${_look()}',
        );
      } else {
        undone.add('$i ${step.what}');
      }
      await _breathe(step.then);
      _lookForGone();
      _lookAtRest();
    }
  }

  void _lookAtRest() {
    if (lostAtRest.isNotEmpty || isOver) return;
    if (_transaction != null || _announcing != null) return;
    if (app.unsavedWork.hasUnwritten) return;
    lostAtRest = lost;
    if (lostAtRest.isNotEmpty) trace.add('    lost, and nothing unwritten');
  }

  /// All is well again and stays so for as long as anything could still be
  /// written.
  Future<void> mend() async {
    if (isOver) return;
    trace.add('--- mended');
    await _goHome();
    if (_transaction != null) _commit();
    shelf
      ..failsUpdates = false
      ..failsCreates = false
      ..failsReads = false;
    if (shelf.isClosed) app.reopenDatabase();
    for (final gate in {
      shelf.updateGate,
      shelf.answerGate,
      shelf.createGate,
      shelf.titleGate,
      shelf.loadGate,
      shelf.heldReads,
    }) {
      if (gate != null && !gate.isCompleted) gate.complete();
    }
    shelf.updateGate = shelf.createGate = shelf.titleGate = null;
    shelf.answerGate = shelf.loadGate = shelf.heldReads = null;
    _announce();
    _show();
    await SeatedEditorHarness.settle(tester);
    for (var i = 0; i < 4 && _isCovered; i++) {
      unawaited(_navigator.maybePop());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    await SeatedEditorHarness.outlastAutoSave(tester);
    await SeatedEditorHarness.outlastAutoSave(tester);
    trace.add('    ${_look()}');
  }
}

/// The walks kept as steps, those of [layout] in `kept_walks.json`. Each lost a
/// text once, or kept it twice, and is cut down to what that took, so all of its
/// steps have something to be done to.
Map<String, List<Step>> keptWalks(String layout) {
  final file = File('test/widgets/support/kept_walks.json');
  final all = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return {
    for (final MapEntry(key: name, value: steps)
        in (all[layout]! as Map<String, Object?>).entries)
      name: stepsFrom(steps! as List<Object?>),
  };
}

List<Step> stepsFrom(List<Object?> json) => [
  for (final step in json.cast<List<Object?>>())
    (what: step[0]! as String, pick: step[1]! as int, then: step[2]! as int),
];

/// A test for each of the walks: the steps are walked, all is mended, and every
/// word has to be in its note.
///
/// A red one says what it did, and ends with its steps: the shortest list of
/// them that is still red is one to keep. The few of [seeds] only keep watch. A
/// change of what the editor writes, and when, is worth some hundred new ones,
/// from a file that calls this with them and is not kept.
void editorWalks({
  Map<String, List<Step>> kept = const {},
  Map<String, List<Step>> seeds = const {},
  bool isPhone = false,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() async {
    await app.begin(notes: {'a': 'alpha', 'b': 'beta', 'c': 'gamma'});
    app.shelf.takenTitles.add('Taken');
  });

  for (final MapEntry(key: name, value: steps) in {...kept, ...seeds}.entries) {
    testWidgets(name, (tester) async {
      final printed = debugPrint;
      final home = steps.any((step) => step.what == 'away') ? 'mine' : null;
      final walk = Walk(app, tester, isPhone: isPhone, home: home);
      debugPrint = (message, {wrapWidth}) {
        final line = '$message'.trim().split('\n').first;
        if (line.isNotEmpty && !line.contains('══')) {
          walk.trace.add('    > $line');
        }
      };
      final wrong = <String>[];
      void check(String what, List<String> found) {
        if (found.isNotEmpty) wrong.add('$what: ${found.join(' ')}');
      }

      try {
        if (home != null) await app.switchTo(tester, home);
        for (final id in app.shelf.live.keys) {
          final word = 'r${++walk._words};';
          walk.written[word] = id;
          app.shelf.put(
            id,
            '${app.shelf.bodyOf(id)} $word',
            title: 'Title of $id',
          );
        }
        walk.synced.addAll(app.shelf.live);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('com.alexzamfir.anta/mac_window'),
          (_) async => null,
        );
        isPhone
            ? await app.pumpPhone(tester)
            : await app.pump(tester, surface: const Size(1280, 800));
        await walk.run(steps);
        await walk.mend();
        if (!walk.isOver) {
          // What nothing has written by now waits in memory for the next
          // keystroke, pause or leave, as it is meant to where a create failed.
          final waiting = walk.lost;
          await walk.flush();
          check('lost', walk.lost);
          waiting.removeWhere(walk.lost.contains);
          if (waiting.isNotEmpty) walk.trace.add('waited: $waiting');
        }
        check('lost at the exit', walk.lostAtExit ?? const []);
        check('lost with nothing unwritten', walk.lostAtRest);
        check('a quit asked for nothing', walk.needless);
        check('misplaced', walk.misplaced);
        check('twice', walk.twice);
        if (!walk.isOver) {
          check('not as shown', walk.unlikeShown);
          check('stuck', await walk.leaveEach());
        }
        check('stuck on the way', walk.dead);
        if (kept.containsKey(name)) check('found nothing to do', walk.undone);
      } catch (e, st) {
        wrong.add('threw: $e\n$st');
      } finally {
        walk._show();
        await SeatedEditorHarness.unmount(tester);
        await tester.pump(const Duration(seconds: 20));
        await SeatedEditorHarness.settle(tester);
        if (!walk.isOver) check('lost behind the pages', walk.lost);
        debugPrint = printed;
      }
      if (tester.takeException() case final thrown?) wrong.add('$thrown');
      if (wrong.isEmpty) return;
      fail(
        [
          ...wrong,
          ...walk.trace,
          jsonEncode([
            for (final step in steps) [step.what, step.pick, step.then],
          ]),
        ].join('\n'),
      );
    });
  }
}
