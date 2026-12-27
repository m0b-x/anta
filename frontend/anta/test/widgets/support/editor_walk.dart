import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/models/note_metadata.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sync/open_note_registry.dart';

import 'seated_editor_harness.dart';
import 'shell_harness.dart';

/// One step of a walk: what is done, a number that picks among what it can be
/// done to, and how long the app is given afterwards.
typedef Step = ({String what, int pick, int then});

/// How often each step comes in a mix.
typedef Mix = Map<String, int>;

const Mix everyday = {
  'type': 24,
  'empty': 1,
  'replace': 1,
  'rename': 1,
  'open': 8,
  'new': 2,
  'link': 2,
  'back': 3,
  'section': 2,
  'taken away': 1,
  'dialog': 1,
  'over': 1,
  'pop': 3,
  'list delete': 1,
  'list rename': 1,
  'list move': 1,
  'push': 1,
  'begin': 6,
  'commit': 8,
  'roll back': 1,
  'announce': 7,
  'merge': 5,
  'hold updates': 2,
  'free updates': 3,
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
  'hide': 2,
  'show': 3,
  'quit': 1,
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
  'wait 6': 14,
  'wait 1': 4,
  'begin': 10,
  'commit': 10,
  'announce': 10,
  'roll back': 2,
  'merge': 8,
  'push': 1,
  'rename': 1,
  'open': 5,
  'new': 1,
  'link': 2,
  'back': 3,
  'section': 2,
  'taken away': 1,
  'dialog': 1,
  'over': 1,
  'pop': 3,
  'list delete': 1,
  'list rename': 1,
  'list move': 1,
  'hold updates': 3,
  'free updates': 5,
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
  'hide': 1,
  'show': 3,
  'quit': 1,
  'wait 31': 1,
};

const int _stepCount = 60;

List<Step> stepsOf(int seed, Mix mix) {
  final random = Random(seed);
  // Each walk has a mix of its own, and leaves some of it out: one without a
  // failing disk goes further than one that has it all.
  // What ends another step is left in, or the walk would stand still after it.
  int mixed(String what, int weight) => switch (what) {
    'type' || 'open' || 'commit' || 'announce' => weight,
    'show' || 'pop' || 'back' || 'section' || 'open db' => weight,
    _ when what.startsWith('free ') || what.startsWith('mend ') => weight,
    _ => weight * const [0, 0, 1, 1, 3][random.nextInt(5)],
  };
  final all = [
    for (final MapEntry(key: what, value: weight) in mix.entries)
      for (var i = mixed(what, weight); i > 0; i--) what,
  ];
  // A text is at stake from the start, and for a while before a quit.
  String next(int i) => switch (all[random.nextInt(all.length)]) {
    'quit' when i < _stepCount ~/ 3 => 'type',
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
/// and has to be in a note that is there once all has settled.
class Walk {
  Walk(this.app, this.tester, {this.isPhone = false});

  final SeatedEditorHarness app;
  final WidgetTester tester;

  /// The phone's app: every page a route, no column, no quit.
  final bool isPhone;

  NavigatorState get _navigator => AppNavigator.navigatorKey.currentState!;

  NoteShelf get shelf => app.shelf;

  int _words = 0;

  /// Every word written, with the note it was written in: null for a new one.
  final Map<String, String?> written = {};

  /// The words somebody did away with, knowing it.
  final Set<String> givenUp = {};

  /// What the other device has of each note.
  final Map<String, String> synced = {};
  int _copies = 0;

  Merge? _transaction;
  Completer<void>? _announcing;

  bool isHidden = false;

  /// Whether the app has ended.
  bool isOver = false;
  List<String>? lostAtExit;
  bool _isQuitting = false;

  final List<String> trace = [];

  /// How often each step found something to be done to.
  final Map<String, int> did = {};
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

  List<String> get lost {
    final kept = {for (final body in shelf.live.values) ...wordsIn(body)};
    return [
      for (final word in written.keys)
        if (!kept.contains(word) && !givenUp.contains(word)) word,
    ];
  }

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

  /// The words that stand in another of the first notes than their own.
  List<String> get misplaced => [
    for (final MapEntry(key: id, value: body) in shelf.live.entries)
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
      if (PageSeat.of(editor.page)?.isShown ?? false) return editor;
    }
    return null;
  }

  /// The page a note is picked from.
  BuildContext? get _asking {
    if (isHidden || _isCovered) return null;
    return find.byType(StubPage).evaluate().lastOrNull;
  }

  List<String> get _liveIds => shelf.live.keys.toList()..sort();

  // --- The other device ------------------------------------------------

  /// The note last typed in, which most of what the other device does is to.
  String? _latest;

  /// The notes merged into since reads were held. No second merge of one comes
  /// ahead of a read that was asked for at the first.
  final Set<String> _unread = {};

  Future<bool> _begin(int pick) async {
    if (_transaction != null || _announcing != null || shelf.isClosed) {
      return false;
    }
    final ids = synced.keys.toList()..sort();
    if (ids.isEmpty) return false;
    final id = pick % 4 != 0 && synced.containsKey(_latest)
        ? _latest!
        : ids[pick % ids.length];
    if (shelf.loadGate == null && shelf.heldReads == null) _unread.clear();
    if (!_unread.add(id)) return false;
    shelf.transaction = Completer<void>();
    // What was sent before it lands before it reads.
    await _breathe(1);
    final local = shelf.live[id];
    final isPending = local != null && local != synced[id];
    final isDelete = pick ~/ 10 % 8 == 0;
    final body = isDelete ? null : '${synced[id]} r${++_words};';
    var claimed = false;
    String? copy;
    if (isPending && local != (body ?? '')) {
      claimed = OpenNoteRegistry.claimsConflictFiling(id);
      if (!claimed) copy = local;
      final what = claimed ? 'claimed' : 'copied by the engine';
      did[what] = (did[what] ?? 0) + 1;
    }
    _transaction = (
      id: id,
      body: body,
      title: pick ~/ 100 % 5 == 0 ? 'Renamed far $pick' : null,
      claimed: claimed,
      copy: copy,
    );
    return true;
  }

  void _endTransaction() {
    _transaction = null;
    final running = shelf.transaction;
    shelf.transaction = null;
    running?.complete();
  }

  bool _commit() {
    final merge = _transaction;
    if (merge == null) return false;
    final id = merge.id;
    if (merge.copy case final copy?) {
      shelf.put('copy-${++_copies}', copy, title: 'Copy $_copies of $id');
    }
    NoteMetadata? merged;
    if (merge.body case final body?) {
      merged = shelf.commitMerge(id, body, title: merge.title);
      synced[id] = body;
      for (final word in wordsIn(body)) {
        written.putIfAbsent(word, () => id);
      }
    } else {
      givenUp.addAll(wordsIn(synced[id]));
      synced.remove(id);
      shelf.buryUnannounced(id);
    }
    _endTransaction();
    final announced = _announcing = Completer<void>();
    unawaited(
      OpenNoteRegistry.whileAnnouncing(() async {
        // The rows are read back first, which takes no seconds.
        await Future.any([
          announced.future,
          Future<void>.delayed(const Duration(seconds: 2)),
        ]);
        _announcing = null;
        if (shelf.isClosed) {
          shelf.announceUnread(id, merge.body);
        } else if (merged == null) {
          shelf.announceBuried(id);
        } else {
          shelf.announceMerged(merged, merge.body!);
        }
      }),
    );
    return true;
  }

  bool _rollBack() {
    final merge = _transaction;
    if (merge == null) return false;
    _endTransaction();
    if (merge.claimed) OpenNoteRegistry.release(merge.id);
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
    final editor = shown;
    if (editor == null) return false;
    final word = _newWord('t', _latest = noteOf(editor));
    await editor.type(tester, ' $word');
    return true;
  }

  Future<bool> _replace(String Function(String? note) text) async {
    final editor = shown;
    if (editor == null || editor.text.isEmpty) return false;
    givenUp.addAll(wordsIn(editor.text));
    await editor.replaceAll(tester, text(noteOf(editor)));
    return true;
  }

  Future<bool> _rename(int pick) async {
    final editor = shown;
    if (editor == null) return false;
    await editor.rename(tester, pick.isEven ? 'Named $pick' : 'Taken');
    return true;
  }

  Future<bool> _open(int pick, {bool isNew = false}) async {
    final asking = _asking;
    final ids = _liveIds;
    if (asking == null || (ids.isEmpty && !isNew)) return false;
    // One that cannot be read shows an error, and hears of nothing.
    if (shelf.isClosed || shelf.failsReads) return false;
    final id = isNew ? null : ids[pick % ids.length];
    // A second editor of a note over the window is a known limit.
    if (id != null &&
        (isPhone || !_isHomeInFront) &&
        OpenNoteRegistry.isOpen(id)) {
      return false;
    }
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
    final id = ids[pick % ids.length];
    final title = shelf.titleOf(id) ?? '';
    if (title.isEmpty || isPhone && OpenNoteRegistry.isOpen(id)) return false;
    editor.tapWikiLink(title);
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
      app.shell.open(settingsPlace, page: const StubPage('over it all')),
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

  bool _listDelete(int pick) {
    final ids = _liveIds;
    if (_asking == null || ids.isEmpty || shelf.isClosed) return false;
    // A write waits for the transaction and for the writes ahead of it, which
    // this has no gate for.
    if (_transaction != null || shelf.updateGate != null) return false;
    final id = ids[pick % ids.length];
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
    return true;
  }

  bool _inList(int pick, void Function(String id) change) {
    final ids = _liveIds;
    if (_asking == null || ids.isEmpty || shelf.isClosed) return false;
    if (_transaction != null || shelf.updateGate != null) return false;
    change(ids[pick % ids.length]);
    return true;
  }

  bool _quit() {
    if (isPhone || _isQuitting) return false;
    _isQuitting = true;
    unawaited(
      answerExitRequest(
        mayQuit: _quitGuard.mayQuit,
        flush: () => flushBeforeAppExit(
          unsavedWork: app.unsavedWork,
          afterwards: const [],
          guard: _quitGuard,
          quitAnyway: () async => false,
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
      case 'empty':
        return _replace((_) => '');
      case 'replace':
        return _replace((note) => 'anew ${_newWord('t', note)}');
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
      case 'section':
        return _section(pick);
      case 'taken away':
        final editor = shown;
        if (editor == null) return false;
        PageSeat.of(editor.page)!.leave();
        return true;
      case 'dialog':
        return _dialog();
      case 'over':
        return _over();
      case 'pop':
        return _pop();
      case 'list delete':
        return _listDelete(pick);
      case 'list rename':
        return _inList(pick, (id) => shelf.renameInList(id, 'Listed $pick'));
      case 'list move':
        return _inList(
          pick,
          (id) => shelf.moveInList(id, pick.isEven ? 'folder-2' : editorFolder),
        );
      case 'push':
        if (_transaction != null || shelf.isClosed) return false;
        synced
          ..removeWhere((id, _) => shelf.isDeleted(id))
          ..addAll(shelf.live);
        return true;
      case 'begin':
        return _begin(pick);
      case 'commit':
        return _commit();
      case 'roll back':
        return _rollBack();
      case 'announce':
        return _announce();
      case 'merge':
        return await _begin(pick) && _commit() && _announce();
      case 'hold updates':
        return _hold(
          () => shelf.updateGate,
          () => shelf.updateGate = Completer<void>(),
        );
      case 'free updates':
        return _free(shelf.updateGate, () => shelf.updateGate = null);
      case 'hold creates':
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
        return shelf.failsCreates = true;
      case 'mend creates':
        shelf.failsCreates = false;
        return true;
      case 'fail reads':
        return shelf.failsReads = true;
      case 'mend reads':
        shelf.failsReads = false;
        return true;
      case 'close db':
        if (shelf.isClosed || _transaction != null || _announcing != null) {
          return false;
        }
        app.closeDatabase();
        return true;
      case 'open db':
        if (!shelf.isClosed) return false;
        app.reopenDatabase();
        return true;
      case 'hide':
        return _hide();
      case 'show':
        return _show();
      case 'quit':
        return _quit();
      case final what when what.startsWith('wait '):
        return _wait(int.parse(what.substring(5)) * 1000 + 100);
    }
    throw StateError('no such step: ${step.what}');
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
    return '${editors.join(' | ')}   rows ${shelf.live}';
  }

  Future<void> run(List<Step> steps) async {
    for (final (i, step) in steps.indexed) {
      if (isOver) return;
      final before = _words;
      final done = await _do(step);
      if (done) {
        did[step.what] = (did[step.what] ?? 0) + 1;
        trace.add(
          '${i.toString().padLeft(3)} ${step.what} ${step.pick} then '
          '${step.then}${_words > before ? ' [$_words]' : ''}   ${_look()}',
        );
      }
      await _breathe(step.then);
    }
  }

  /// All is well again and stays so for as long as anything could still be
  /// written.
  Future<void> mend() async {
    if (isOver) return;
    trace.add('--- mended');
    if (_transaction != null) _commit();
    shelf
      ..failsUpdates = false
      ..failsCreates = false
      ..failsReads = false;
    if (shelf.isClosed) app.reopenDatabase();
    for (final gate in {
      shelf.updateGate,
      shelf.createGate,
      shelf.titleGate,
      shelf.loadGate,
      shelf.heldReads,
    }) {
      if (gate != null && !gate.isCompleted) gate.complete();
    }
    shelf.updateGate = shelf.createGate = shelf.titleGate = null;
    shelf.loadGate = shelf.heldReads = null;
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

/// A test for each of [cases]: the steps are walked, all is mended, and every
/// word has to be in its note.
///
/// A red walk says what it did, and ends with its steps: a shorter list of them
/// that is still red is a case of its own. These few seeds only keep watch. A
/// change of what the editor writes, and when, is worth some hundred new ones,
/// from a file that calls this with them and is not kept.
void editorWalks(Map<String, List<Step>> cases, {bool isPhone = false}) {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() async {
    await app.begin(notes: {'a': 'alpha', 'b': 'beta', 'c': 'gamma'});
    app.shelf.takenTitles.add('Taken');
  });

  for (final MapEntry(key: name, value: steps) in cases.entries) {
    testWidgets(name, (tester) async {
      final printed = debugPrint;
      final walk = Walk(app, tester, isPhone: isPhone);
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
        check('misplaced', walk.misplaced);
      } catch (e, st) {
        wrong.add('threw: $e\n$st');
      } finally {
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
