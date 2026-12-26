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
  static bool claimsConflictFiling(String noteId) {
    for (final editor in _editors) {
      if (editor.claims(noteId)) return true;
    }
    return false;
  }

  static final StreamController<String> _released =
      StreamController<String>.broadcast(sync: true);

  /// The notes whose claim ends unannounced, for the editor that made it and
  /// for whoever that handed it to.
  static Stream<String> get released => _released.stream;

  /// Ends the claim on [noteId]: the merge that asked was rolled back, or left
  /// the note as it was.
  static void release(String noteId) => _released.add(noteId);
}

typedef _OpenEditor = ({
  bool Function(String noteId) claims,
  bool Function(String noteId) shows,
});
