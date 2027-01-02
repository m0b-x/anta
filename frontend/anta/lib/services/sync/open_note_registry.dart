import 'dart:async';

/// Which notes stand in an open editor, and which conflict copies such an
/// editor takes over from a pulled page.
///
/// One decision needs it: a pulled page files no conflict copy for a note an
/// open editor will file one for itself, because that page keeps its live
/// body, writes it back on its next save and files the *arriving* body as
/// the copy — so the engine's copy of the stored loser would be a second
/// one, holding an intermediate autosave the live text supersedes (record
/// §3.9, D3, R99). A registry rather than a lookup through the tree: the
/// hook runs inside the page's transaction, with no `BuildContext` and
/// nothing above it to ask.
///
/// The editor is asked, never a stored id: a new note is created on its
/// first save, so the id it answers for changes under it.
///
/// A claim, not a question. The merge asks inside its transaction and acts
/// on the answer there, while the editor only hears of the change once the
/// page committed; an answer re-derived then can differ — an autosave
/// landing in between reads the page clean — and both sides would stand
/// back, leaving the overwritten local body nowhere (A7 review R129). An
/// editor that answers true has taken the filing on and files it.
///
/// Every claim ends: with the announcement of the change it was made to, or
/// with a [release] where that never comes. One left standing would have the
/// note's next ordinary change taken for a conflict.
abstract final class OpenNoteRegistry {
  static final List<_OpenEditor> _editors = [];

  /// Call from the editor page's `initState`.
  static void register({
    required bool Function(String noteId) claimsConflictFiling,
    required bool Function(String noteId) shows,
  }) {
    _editors.add((claims: claimsConflictFiling, shows: shows));
  }

  /// Call from `dispose`, with the same functions.
  static void unregister({
    required bool Function(String noteId) claimsConflictFiling,
    required bool Function(String noteId) shows,
  }) {
    _editors.remove((claims: claimsConflictFiling, shows: shows));
  }

  /// Whether an editor has [noteId] open, covered or not. Whoever writes the
  /// note's text from outside asks first: the editor would not hear of it, and
  /// its next save would write over it.
  static bool isOpen(String noteId) =>
      _editors.any((editor) => editor.shows(noteId));

  /// Whether an open editor claims the conflict copy of [noteId]. False on a
  /// device that never opened a note — and on every other surface — so a
  /// pull behaves as it did before this seam existed.
  ///
  /// Nor where several have the note open, and none of them is asked: what the
  /// merge goes over may be the text of one that reads clean, of which the one
  /// that would claim knows nothing. The engine files that, at the price of a
  /// copy nobody needs where it was the other's.
  static bool claimsConflictFiling(String noteId) {
    final showing = _editors.where((editor) => editor.shows(noteId)).toList();
    return showing.length == 1 && showing.single.claims(noteId);
  }

  static final StreamController<String> _released =
      StreamController<String>.broadcast(sync: true);

  /// The notes whose claim ends unannounced, for the editor that made it and
  /// for whoever that handed it to.
  static Stream<String> get released => _released.stream;

  /// Ends the claim on [noteId]: the merge that asked was rolled back, kept the
  /// note's own text, or no longer finds the note where it announces it. Never
  /// for one that wrote and could not read its rows back: that is announced
  /// from what it wrote (`NoteRepository.announceMerged`).
  static void release(String noteId) => _released.add(noteId);

  static final StreamController<Set<String>?> _committed =
      StreamController<Set<String>?>.broadcast(sync: true);

  /// The notes a page of changes has just been stored in, null where they are
  /// not known. An open editor hears of it ahead of any text of its own that
  /// waited for the page: what has landed by then is under the merge, and what
  /// lands later is over it.
  static Stream<Set<String>?> get committed => _committed.stream;

  static ({Set<String>? notes, Future<void> done})? _announcing;

  /// Done once the page of notes that is committed is announced too and every
  /// listener has heard all of it, null where none is under way that has a
  /// change of [noteId]: a text stored meanwhile may be over that one, and the
  /// editor that wrote it has yet to hear.
  static Future<void>? announcing(String noteId) {
    final page = _announcing;
    if (page == null || !(page.notes?.contains(noteId) ?? true)) return null;
    return page.done;
  }

  /// Says that a page has just committed ([committed]) and runs [announce], its
  /// announcement, as what [announcing] waits for. [notes] are the ones it has a
  /// change of, null where that is not known.
  static Future<void> whileAnnouncing(
    Future<void> Function() announce, {
    Set<String>? notes,
  }) {
    final done = Completer<void>();
    final announcing = _announcing = (notes: notes, done: done.future);
    _committed.add(notes);
    return announce().whenComplete(() {
      // Announced is not heard yet: a broadcast hands each listener one change
      // to a microtask, and the last of a large page is still to come when this
      // runs. A turn of the event loop begins only after all of them.
      Timer.run(() {
        if (_announcing == announcing) _announcing = null;
        done.complete();
      });
    });
  }
}

typedef _OpenEditor = ({
  bool Function(String noteId) claims,
  bool Function(String noteId) shows,
});
