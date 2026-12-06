import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/settings_keys.dart';
import '../constants/tag_catalog.dart';
import '../constants/vocabularies.dart';
import '../models/vocabulary_usage.dart';
import '../utils/ghost_text.dart';
import '../utils/markdown_editor_span_builder.dart';
import '../utils/tag_extractor.dart';
import '../utils/tag_trigger.dart';
import '../utils/vocabulary_matcher.dart';
import '../utils/vocabulary_trigger.dart';

/// An open suggestion session: what to replace, and what to offer.
///
/// `[start, end)` is a range on [lineIndex] — the trigger plus what has been
/// typed after it, or the whole `{{ … }}` run of an engaged ghost.
///
/// [scopeNames] carries the lists and sections a scoped session is confined
/// to, resolved to their names and labels for the bar's label. Empty means
/// unscoped — every enabled list not offered only by name is in play. These
/// are the user's own names, so they never pass through `AppLocalizations`.
class VocabularySuggestionSession {
  final int lineIndex;
  final int start;
  final int end;
  final List<VocabularyCandidate> suggestions;
  final List<String> scopeNames;

  /// Whether only indent precedes [start] on the line. A heading term
  /// accepted there still becomes a heading, so the pill may flatten it;
  /// anywhere else the hashes stay prose and the pill must show them.
  final bool atLineStart;

  /// A `#tag` session: its range is the whole tag, and accepting adds a
  /// space only at the line's end.
  final bool isTag;

  /// An ordinary word completed without the trigger: its range is the word,
  /// it is never scoped, and a dismissal of it lets go once the word is
  /// erased.
  final bool isWord;

  /// What was matched, as the matcher read it ([VocabularyMatcher.foldQuery]);
  /// empty for the head of a list.
  final String query;

  const VocabularySuggestionSession({
    required this.lineIndex,
    required this.start,
    required this.end,
    required this.suggestions,
    this.scopeNames = const [],
    this.atLineStart = false,
    this.isTag = false,
    this.isWord = false,
    this.query = '',
  });

  bool sameAnchor(VocabularySuggestionSession? other) =>
      other != null && other.lineIndex == lineIndex && other.start == start;

  /// Whether [other] shows exactly this: the same range and query, the same
  /// candidates in the same order, the same scope and flags. The controller
  /// keeps the open session then, so a keystroke or a caret move that
  /// changes nothing on the bar rebuilds nothing.
  bool sameAs(VocabularySuggestionSession? other) {
    if (other == null ||
        other.lineIndex != lineIndex ||
        other.start != start ||
        other.end != end ||
        other.query != query ||
        other.atLineStart != atLineStart ||
        other.isTag != isTag ||
        other.isWord != isWord ||
        other.suggestions.length != suggestions.length ||
        !listEquals(other.scopeNames, scopeNames)) {
      return false;
    }
    for (var i = 0; i < suggestions.length; i++) {
      if (!identical(other.suggestions[i], suggestions[i])) return false;
    }
    return true;
  }
}

/// A replacement the host page should apply to the editor.
class VocabularyInsertion {
  final int lineIndex;
  final int start;
  final int end;
  final String text;

  const VocabularyInsertion({
    required this.lineIndex,
    required this.start,
    required this.end,
    required this.text,
  });
}

/// Watches the caret and decides when the editor should be offering terms.
///
/// Two ways in, one session out:
///  * a **trigger character** typed after whitespace (`@ben`), and
///  * an **engaged ghost** (`{{exercise}}`) — the wrapper selects the whole run
///    on tap, which this reads straight off the selection, so nothing needs to
///    couple to the wrapper's tap state.
///
/// Both can scope themselves to particular lists or sections: a ghost whose
/// inner text names a vocabulary or a heading (`{{exercise}}`, `{{legs}}`),
/// and a trigger run carrying a scope segment (`@exercise:ben`,
/// `@exercises,meals:oat`, `@exercises/legs:sq`). Once the user types over
/// a ghost run the braces are gone, so the start offset is remembered as an
/// anchor — along with its scope — and the session keeps filtering from there.
///
/// Nothing here ever blocks typing: an empty result set closes the bar and the
/// characters stay exactly as written. A scope segment that names no list is
/// not an error either — it becomes an unscoped query over the run exactly as
/// written, colon and all, while an omitted one (`@:ben`) is an unscoped query
/// for what follows it.
///
/// [candidateSource] is the seam the planned slash-menu plugs into — a
/// different provider with the same session, bar and insertion path.
///
/// A third way in is a **tag** being typed (`#le`, [TagTrigger]): its
/// session offers only tags — [tagSource], the tags the notes carry, then
/// the tags of this note the catalog does not know yet — and replaces the
/// whole tag under the caret. It needs no vocabulary, and the vocabulary
/// trigger is tried first, so the two never both hold.
///
/// The last way in, behind its own switch, is an **ordinary word** being
/// typed (`squ` → "Squat"), tried only when nothing above holds.
class VocabularySuggestionController
    extends ValueNotifier<VocabularySuggestionSession?> {
  VocabularySuggestionController({
    required CodeLineEditingController controller,
    required this.onInsert,
    List<VocabularyCandidate> Function()? candidateSource,
    List<VocabularyCandidate> Function()? tagSource,
    VocabularyUsage? Function()? usageSource,
    bool Function()? isProgrammaticEdit,
    this.onPick,
    this.offersTags = true,
  }) : _controller = controller,
       _candidateSource = candidateSource ?? _defaultCandidates,
       _tagSource = tagSource ?? _defaultTags,
       _usageSource =
           usageSource ?? (candidateSource == null ? _defaultUsage : null),
       _isProgrammaticEdit = isProgrammaticEdit,
       super(null) {
    _seen = _controller.value;
    _controller.addListener(_onEditorChanged);
  }

  final CodeLineEditingController _controller;
  final void Function(VocabularyInsertion insertion) onInsert;
  final List<VocabularyCandidate> Function() _candidateSource;
  final List<VocabularyCandidate> Function() _tagSource;

  /// What was learned of the picks, laid out for [_candidateSource]'s
  /// candidates; asked once per vocabulary match, never for a tag (D18).
  /// The facade's view by default only while the candidates are the
  /// facade's too: a view laid over other candidates would rank them by
  /// the wrong terms. Without one nothing learned orders the pills.
  final VocabularyUsage? Function()? _usageSource;

  /// Told of every term accepted in a vocabulary session — the trigger, a
  /// placeholder, an anchor — with the session's folded query, so the
  /// editor learns what those letters mean. Never told of a tag. A
  /// controller built without one teaches nothing: the settings page's
  /// try-it field must not change the order it demonstrates.
  final void Function(String foldedQuery, VocabularyCandidate candidate)?
  onPick;

  /// False, a `#…` opens no tag session: the settings page's try-it field
  /// demonstrates the word lists only, and its own text would otherwise be
  /// offered back to it as this note's tags.
  final bool offersTags;

  /// Whether the host is writing into the editor from code right now — a
  /// toolbar shortcut, a counter value, a template. Such a write is no
  /// keystroke, so text it leaves ending in a tag at the caret opens
  /// nothing while the finger is still on the toolbar.
  final bool Function()? _isProgrammaticEdit;

  /// The editor's value as this controller last saw it: typing is judged
  /// against it, never against the fork's `preValue`, so a notification
  /// that carries no new value cannot pass for a keystroke.
  late CodeLineEditingValue _seen;

  /// True while [accept] hands its replacement to [onInsert]: the
  /// completion's own write is the tap, not typing.
  bool _accepting = false;

  /// Whether the composition in progress has changed the text. A keyboard
  /// marks the word under a tapped caret without changing it, and its
  /// commit must not pass for typing.
  bool _compositionEdited = false;

  /// The open tag session — its line, its `#`, and the tag as it read when
  /// the session opened, which is text being typed rather than a tag the
  /// note carries, so it is never offered back once edited.
  int _tagLine = -1;
  int _tagOffset = -1;
  String _tagOpenedAs = '';

  /// Whether the tag at [_tagLine] and [_tagOffset] has been typed in since
  /// the caret came to it. The bar takes the toolbar's place, undo and redo
  /// with it, so the caret put into a tag, an undo or a redo opens nothing:
  /// a tap meant for the toolbar would land on a pill and rewrite the tag.
  bool _tagTyped = false;

  /// This note's tags as last read, and the lines they were read from. The
  /// editor replaces its `CodeLines` on every edit and keeps them on a caret
  /// move, so their identity is the free "the text changed" signal: a new
  /// session reads again only after an edit, and a session never re-reads
  /// per keystroke — a note can be megabytes.
  List<VocabularyCandidate> _noteTags = const [];
  CodeLines? _noteTagsFrom;

  /// [_tagSource]'s list and the [_noteTags] the merge below was built
  /// from, so a catalog published mid-session is picked up without reading
  /// the note again.
  List<VocabularyCandidate>? _tagCatalog;
  List<VocabularyCandidate>? _tagCatalogNoteTags;
  List<VocabularyCandidate> _tagCandidates = const [];

  /// The tag a completion just wrote — its line, its `#` and its text. A
  /// completion that leaves the caret at a tag's end would otherwise open
  /// the bar again on that very tag, with other pills where the tapped one
  /// was; it stays shut until the tag's text changes or the caret leaves.
  int _acceptedLine = -1;
  int _acceptedOffset = -1;
  String _acceptedTag = '';

  /// The word the caret ends — its line and its first letter — and whether
  /// it has been typed in since the caret came to it, by the tag's rule: a
  /// caret put at a word's end, an undo or a redo opens nothing.
  int _wordLine = -1;
  int _wordStart = -1;
  bool _wordTyped = false;

  /// The term a completion just wrote — its line, where it starts and its
  /// text — by the tag's rule: a Backspace over the space it gained is
  /// typing, and the word it leaves at the caret starts that very term, so
  /// the word session stays shut while the term still stands there whole.
  int _acceptedTermLine = -1;
  int _acceptedTermStart = -1;
  String _acceptedTerm = '';

  /// The fewest letters a word needs before it is completed: under three,
  /// nearly every word of a sentence starts some term.
  static const int _wordMinLength = 3;

  /// Punctuation that closes onto the word before it: a term accepted
  /// before one gains no space (`did Squat, then`, not `Squat ,`), as no
  /// one types one there.
  static const String _closesOntoWord = ',.;:!?)]}"\'…';

  /// How many times the note's tags were read; the per-session promise is
  /// what tests pin.
  @visibleForTesting
  int get noteTagScans => _noteTagScans;
  int _noteTagScans = 0;

  bool _enabled = false;
  String _trigger = VocabularyTrigger.defaultTrigger;
  VocabularyMatchOptions _options = const VocabularyMatchOptions();
  bool _spaceAfterInsert = SettingsKeys.defaultVocabularySpaceAfterInsert;
  bool _whileTyping = SettingsKeys.defaultVocabularySuggestWhileTyping;
  bool Function(int lineIndex)? _isFenceLine;

  int _anchorLine = -1;
  int _anchorOffset = -1;
  VocabularyScope? _anchorScope;

  /// What the anchored placeholder said, kept only when it resolved to a
  /// scope, and the facade's publish that scope was resolved against: a
  /// placeholder that named nothing stays a plain query, whatever list of
  /// its name appears later.
  String? _anchorName;
  int _anchorPublish = 0;

  int _dismissedLine = -1;
  int _dismissedStart = -1;

  /// A dismissed tag comes back once the caret leaves it. A vocabulary
  /// dismissal still lasts until a session opens elsewhere.
  bool _dismissedTag = false;

  /// A dismissed word holds as a vocabulary dismissal does, and lets go
  /// besides once the word is erased: what is typed from its first letter
  /// again is another word.
  bool _dismissedWord = false;

  /// The first [_wordMinLength] units of the dismissed word. The dismissal
  /// is for that word — more letters, or one erased and typed again — and
  /// another word written at its start, over a selection, is offered.
  String _dismissedWordHead = '';

  static List<VocabularyCandidate> _defaultCandidates() =>
      Vocabularies.candidates;

  static List<VocabularyCandidate> _defaultTags() => TagCatalog.candidates;

  static VocabularyUsage? _defaultUsage() => Vocabularies.usage;

  /// Applies the user's settings. Cheap to call on every settings return —
  /// re-detects only when something actually changed.
  ///
  /// [options] govern the vocabulary sessions whole; a tag session takes
  /// their matching mode and keeps its own count of pills.
  /// [spaceAfterInsert] off, an accepted term never gains a trailing space.
  /// [whileTyping] on, an ordinary word is completed without the trigger;
  /// switched off, a word's open session closes.
  void configure({
    required bool enabled,
    required String trigger,
    bool Function(int lineIndex)? isFenceLine,
    VocabularyMatchOptions options = const VocabularyMatchOptions(),
    bool spaceAfterInsert = SettingsKeys.defaultVocabularySpaceAfterInsert,
    bool whileTyping = SettingsKeys.defaultVocabularySuggestWhileTyping,
  }) {
    final resolved = trigger.isEmpty
        ? VocabularyTrigger.defaultTrigger
        : trigger;
    _isFenceLine = isFenceLine;
    _spaceAfterInsert = spaceAfterInsert;
    if (_enabled == enabled &&
        _trigger == resolved &&
        _options == options &&
        _whileTyping == whileTyping) {
      return;
    }
    _enabled = enabled;
    _trigger = resolved;
    _options = options;
    _whileTyping = whileTyping;
    if (!_enabled) {
      _close();
      return;
    }
    _refresh();
  }

  /// Detects again over what is learned now. A session is detected on an
  /// edit, a caret move or a changed option, and the learned order can
  /// change with none of them: the settings page forgets it under the open
  /// bar of its try-it field.
  void refresh() => _refresh();

  /// Replaces the session's range with [candidate], through the host page so
  /// the editor's own change bookkeeping stays correct.
  ///
  /// A trailing space is added only when the next character is not already one,
  /// so accepting at the end of a line keeps typing flowing while filling
  /// `{{exercise}} 3x8` leaves the spacing that was already there — and for a
  /// term only while the space option is on, and never before punctuation
  /// that closes onto it ([_closesOntoWord]). A tag keeps its own rule.
  void accept(VocabularyCandidate candidate) {
    final session = value;
    if (session == null) return;

    final lines = _controller.codeLines;
    if (session.lineIndex < 0 || session.lineIndex >= lines.length) {
      _close();
      return;
    }
    final text = lines[session.lineIndex].text;
    if (session.end > text.length) {
      _close();
      return;
    }

    // A tag ends at the first character that is not part of it, so
    // anything after it — `.`, `,`, `)` — already closes it.
    final needsSpace = session.isTag
        ? session.end >= text.length
        : _spaceAfterInsert &&
              (session.end >= text.length ||
                  !_isSpace(text.codeUnitAt(session.end)) &&
                      !_closesOntoWord.contains(text[session.end]));

    _clearAnchor();
    _leaveTag();
    _leaveWord();
    _clearDismissal();
    if (session.isTag) {
      _acceptedLine = session.lineIndex;
      _acceptedOffset = session.start;
      _acceptedTag = candidate.term;
    } else {
      _acceptedTermLine = session.lineIndex;
      _acceptedTermStart = session.start;
      _acceptedTerm = candidate.term;
    }
    value = null;

    // A host that applies the insertion later than this call is read as
    // any other write: only the synchronous one is known to be the tap's.
    _accepting = true;
    try {
      onInsert(
        VocabularyInsertion(
          lineIndex: session.lineIndex,
          start: session.start,
          end: session.end,
          text: needsSpace ? '${candidate.term} ' : candidate.term,
        ),
      );
    } finally {
      _accepting = false;
    }
    if (!session.isTag) onPick?.call(session.query, candidate);
  }

  /// Closes the bar and keeps it closed for this query. Moving the caret
  /// out of a dismissed tag, or starting a new query, brings it back.
  void dismiss() {
    final session = value;
    if (session != null) {
      _dismissedLine = session.lineIndex;
      _dismissedStart = session.start;
      _dismissedTag = session.isTag;
      _dismissedWord = session.isWord;
      _dismissedWordHead = session.isWord
          ? _headOf(session.lineIndex, session.start)
          : '';
    }
    _clearAnchor();
    value = null;
  }

  @override
  void dispose() {
    _controller.removeListener(_onEditorChanged);
    super.dispose();
  }

  // ── Detection ────────────────────────────────────────────────────────

  /// Hands detection the value before this change only when the change can
  /// be typing: a new value, written neither by [accept] nor by the host
  /// from code. The composition is followed here, ahead of the guard that
  /// keeps a composing editor from offering anything.
  void _onEditorChanged() {
    final before = _seen;
    final now = _controller.value;
    _seen = now;
    if (identical(before, now)) {
      _refresh();
      return;
    }
    if (_isComposing(now.composing)) {
      if (!_isComposing(before.composing)) _compositionEdited = false;
      if (!identical(before.codeLines, now.codeLines)) {
        _compositionEdited = true;
      }
    }
    final typing = !_accepting && !(_isProgrammaticEdit?.call() ?? false);
    _refresh(previous: typing ? before : null);
    if (!_isComposing(now.composing)) _compositionEdited = false;
  }

  void _refresh({CodeLineEditingValue? previous}) {
    if (!_enabled) {
      if (value != null) value = null;
      return;
    }

    final session = _detect(previous);

    if (session != null && _isDismissed(session)) {
      if (value != null) value = null;
      return;
    }
    if (session != null && !session.sameAnchor(value)) {
      _clearDismissal();
    }

    if (session == null) {
      if (value != null) value = null;
      return;
    }
    if (session.sameAs(value)) return;
    _clearAcceptedTerm();
    value = session;
  }

  /// Whether [session] is the one dismissed: the same place and the same
  /// kind — a trigger run dismissed there keeps no word typed later shut,
  /// nor the reverse — and, for a word, still that word.
  bool _isDismissed(VocabularySuggestionSession session) {
    if (session.lineIndex != _dismissedLine ||
        session.start != _dismissedStart ||
        session.isTag != _dismissedTag ||
        session.isWord != _dismissedWord) {
      return false;
    }
    return !session.isWord ||
        _controller.codeLines[session.lineIndex].text.startsWith(
          _dismissedWordHead,
          session.start,
        );
  }

  /// The first [_wordMinLength] units from [start] on [lineIndex]; empty
  /// where the line is shorter.
  String _headOf(int lineIndex, int start) {
    final lines = _controller.codeLines;
    if (lineIndex < 0 || lineIndex >= lines.length) return '';
    final text = lines[lineIndex].text;
    final end = start + _wordMinLength;
    return end > text.length ? '' : text.substring(start, end);
  }

  VocabularySuggestionSession? _detect(CodeLineEditingValue? previous) {
    // No vocabulary shuts the vocabulary paths only: a tag needs none.
    final candidates = _candidateSource();
    final vocabulary = candidates.isNotEmpty;
    if (!vocabulary) _clearAnchor();
    if (_controller.isComposing) {
      _leaveMovedLatches();
      return null;
    }

    final selection = _controller.selection;
    final lineIndex = selection.baseIndex;
    if (selection.extentIndex != lineIndex) {
      _clearAnchor();
      _leaveTag();
      _leaveWord();
      return null;
    }

    final lines = _controller.codeLines;
    if (lineIndex < 0 || lineIndex >= lines.length) {
      _clearAnchor();
      _leaveTag();
      _leaveWord();
      return null;
    }

    final text = lines[lineIndex].text;
    // Only a tag can open here, and without a `#` none can: the keystroke
    // costs no fence lookup.
    if (!vocabulary && !text.contains('#')) {
      _leaveTag();
      _leaveWord();
      return null;
    }
    if (text.length > MarkdownEditorSpanBuilder.maxStyledLineLength) {
      _clearAnchor();
      _leaveTag();
      _leaveWord();
      return null;
    }
    if (_isFenceLine?.call(lineIndex) ?? false) {
      _clearAnchor();
      _leaveTag();
      _leaveWord();
      return null;
    }

    if (vocabulary) {
      final ghost = _ghostSession(candidates, text, lineIndex, selection);
      if (ghost != null) {
        _leaveWord();
        return ghost;
      }
    }

    if (!selection.isCollapsed) {
      _leaveTag();
    } else {
      final match = vocabulary
          ? VocabularyTrigger.matchAt(
              text,
              selection.baseOffset,
              trigger: _trigger,
            )
          : null;
      if (match != null) {
        _clearAnchor();

        final scope = match.scopeTokens.isEmpty
            ? null
            : Vocabularies.scopeForTokens(match.scopeTokens);
        final scoped = scope != null && !scope.isEmpty;

        final query = scope != null && scope.isEmpty
            ? text.substring(match.triggerOffset + 1, match.queryEnd)
            : match.query;
        final suggestions = VocabularyMatcher.match(
          candidates,
          query,
          scope: scoped ? scope : null,
          options: _options,
          usage: _usageSource?.call(),
        );
        if (suggestions.isNotEmpty) {
          _leaveTag();
          _leaveWord();
          return VocabularySuggestionSession(
            lineIndex: lineIndex,
            start: match.triggerOffset,
            end: match.queryEnd,
            suggestions: suggestions,
            scopeNames: scoped ? _scopeNames(scope) : const [],
            atLineStart: _blankBefore(text, match.triggerOffset),
            query: VocabularyMatcher.foldQuery(query),
          );
        }
        // A trigger run that offers nothing (`@ben #le`, the run having
        // crossed one space) leaves the tag it ends in to the tag session.
      }

      final tag = _tagSession(
        text,
        lineIndex,
        selection.baseOffset,
        previous: previous,
      );
      if (tag != null || match != null) {
        _leaveWord();
        return tag;
      }
    }

    if (!vocabulary) {
      _leaveWord();
      return null;
    }
    final anchored = _anchorSession(candidates, text, lineIndex, selection);
    // A live anchor holds the caret inside its run, and that run is the
    // placeholder's slot: a term from outside its list does not belong
    // there, even when the list offers nothing for it.
    if (anchored != null || _anchorOffset >= 0 && _anchorLine == lineIndex) {
      _leaveWord();
      return anchored;
    }
    return _wordSession(
      candidates,
      text,
      lineIndex,
      selection,
      previous: previous,
    );
  }

  /// The tag the caret is in, offering only tags: the catalog's, in its
  /// order, then this note's own the catalog has not caught up with — the
  /// search index lags while a note is open. The tag under the caret, spelled
  /// letter for letter as it stands, is never offered: that pill would change
  /// nothing, while another spelling of it brings the tag into line.
  ///
  /// It opens only once the tag has been typed in ([_tagTyped]) and stays
  /// open while the caret stays in that tag. A vocabulary anchor survives a
  /// tag that opens nothing, so backspacing out of it brings its terms back.
  VocabularySuggestionSession? _tagSession(
    String text,
    int lineIndex,
    int caret, {
    required CodeLineEditingValue? previous,
  }) {
    final match = offersTags ? TagTrigger.matchAt(text, caret) : null;
    if (match == null) {
      _leaveTag();
      return null;
    }

    if (_tagLine != lineIndex || _tagOffset != match.hashOffset) {
      _clearTag();
      if (_dismissedTag) _clearDismissal();
      _tagLine = lineIndex;
      _tagOffset = match.hashOffset;
    }
    // Text an undo or a redo puts back is not typed, and the step it
    // reverts may be a completion: the bar waits for the next keystroke,
    // the "just accepted" mark kept for it.
    if (_controller.isRestoringHistory) {
      _tagTyped = false;
      return null;
    }

    final written = text.substring(match.hashOffset, match.tagEnd);
    if (_acceptedOffset >= 0) {
      if (_acceptedLine == lineIndex &&
          _acceptedOffset == match.hashOffset &&
          _acceptedTag == written) {
        return null;
      }
      _clearAccepted();
    }

    if (!_tagTyped) {
      if (previous == null ||
          !_typedInto(
            previous,
            lineIndex,
            caret,
            match.hashOffset,
            match.tagEnd,
          )) {
        return null;
      }
      _tagTyped = true;
      _tagOpenedAs = written;
      _tagCatalog = null;
      final lines = _controller.codeLines;
      if (!identical(lines, _noteTagsFrom)) {
        _noteTagsFrom = lines;
        _noteTags = _readNoteTags(lines);
      }
    }
    final catalog = _tagSource();
    if (!identical(catalog, _tagCatalog) ||
        !identical(_noteTags, _tagCatalogNoteTags)) {
      _tagCatalog = catalog;
      _tagCatalogNoteTags = _noteTags;
      _tagCandidates = _withNoteTags(catalog, _noteTags, _tagOpenedAs);
    }

    final suggestions = VocabularyMatcher.match(
      _tagCandidates,
      match.query,
      options: VocabularyMatchOptions(matching: _options.matching),
      exceptTerm: written,
    );
    if (suggestions.isEmpty) return null;

    _clearAnchor();
    return VocabularySuggestionSession(
      lineIndex: lineIndex,
      start: match.hashOffset,
      end: match.tagEnd,
      suggestions: suggestions,
      atLineStart: _blankBefore(text, match.hashOffset),
      isTag: true,
      query: VocabularyMatcher.foldQuery(match.query),
    );
  }

  /// Whether the change from [before] is typing in `[start, end)` — a tag,
  /// or a word: on [lineIndex], the line count kept, the text changed and
  /// the change ending at [caret] — a character typed, a Backspace, a
  /// Delete, a paste — or a composition that changed the text, committed
  /// there with the caret where it was. A merge from another device is all
  /// a caret-preserving change elsewhere can be, and it ends away from the
  /// caret.
  ///
  /// One pass over the line, only while the caret is in a tag or a word no
  /// session has opened on yet; the note is never read for it.
  bool _typedInto(
    CodeLineEditingValue before,
    int lineIndex,
    int caret,
    int start,
    int end,
  ) {
    final was = before.selection;
    if (was.baseIndex != lineIndex || was.extentIndex != lineIndex) {
      return false;
    }
    final lines = _controller.codeLines;
    final previous = before.codeLines;
    if (previous.length != lines.length) return false;

    final composing = before.composing;
    if (_compositionEdited &&
        _isComposing(composing) &&
        was == _controller.selection &&
        composing.start < end &&
        composing.end > start) {
      return true;
    }
    if (identical(previous, lines)) return false;

    final old = previous[lineIndex].text;
    final now = lines[lineIndex].text;
    final shorter = old.length < now.length ? old.length : now.length;
    var prefix = 0;
    while (prefix < shorter &&
        old.codeUnitAt(prefix) == now.codeUnitAt(prefix)) {
      prefix++;
    }
    if (prefix == shorter && old.length == now.length) return false;
    var suffix = 0;
    while (suffix < shorter &&
        old.codeUnitAt(old.length - 1 - suffix) ==
            now.codeUnitAt(now.length - 1 - suffix)) {
      suffix++;
    }
    // Repeated letters let the changed run slide (an `l` typed at `#l|ll`
    // reads as one added at the end): the change ends at the caret if any
    // of its placements does.
    final overlap = shorter - prefix;
    final latestEnd = now.length - (suffix < overlap ? suffix : overlap);
    final earliestEnd = now.length - suffix;
    return earliestEnd <= caret && caret <= latestEnd;
  }

  /// This note's tags as candidates, each spelling once in the order first
  /// seen, fence lines skipped.
  List<VocabularyCandidate> _readNoteTags(CodeLines lines) {
    _noteTagScans++;
    final seen = <String>{};
    final tags = <VocabularyCandidate>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].text;
      if (!line.contains('#') || (_isFenceLine?.call(i) ?? false)) continue;
      for (final tag in extractTags(line, cache: false)) {
        if (!seen.add(tag)) continue;
        tags.add(
          VocabularyCandidate.of(
            term: '#$tag',
            vocabularyId: TagCatalog.sourceId,
            vocabularyName: '',
            vocabularySortOrder: 0,
            itemSortOrder: tags.length,
          ),
        );
      }
    }
    return tags;
  }

  /// [catalog] then the [own] tags it lacks, each folded form once, so the
  /// matcher's in-tier order ranks a tag only this note carries after every
  /// tag the notes share. [openedAs] — the tag the session opened on, as
  /// written then — is left out: it is the text being typed, so `#le` cut
  /// back to `#l` does not offer the `#le` that no longer exists.
  static List<VocabularyCandidate> _withNoteTags(
    List<VocabularyCandidate> catalog,
    List<VocabularyCandidate> own,
    String openedAs,
  ) {
    if (own.isEmpty) return catalog;
    final known = {for (final candidate in catalog) candidate.foldedTerm};
    return [
      ...catalog,
      for (final candidate in own)
        if (candidate.term != openedAs && known.add(candidate.foldedTerm))
          candidate,
    ];
  }

  /// A ghost run the caret is in, either selected whole (just tapped) or with
  /// the caret parked inside it (tapped a second time, editing in place).
  VocabularySuggestionSession? _ghostSession(
    List<VocabularyCandidate> candidates,
    String text,
    int lineIndex,
    CodeLineSelection selection,
  ) {
    if (!GhostText.mightContain(text)) return null;

    final base = selection.baseOffset;
    final extent = selection.extentOffset;
    final low = base < extent ? base : extent;
    final high = base < extent ? extent : base;

    GhostMatch? ghost;
    if (low == high) {
      ghost = GhostText.ghostAtOffset(text, low);
    } else {
      final run = GhostText.matchAt(text, low);
      if (run != null && run.end == high) ghost = run;
    }
    if (ghost == null) return null;

    // A placeholder longer than a trigger's run is prose, not a query: it is
    // matched on every keystroke and caret move inside it, so it resolves
    // to nothing before it is folded or looked up by name.
    final inner = text.substring(ghost.innerStart, ghost.innerEnd).trim();
    if (inner.length > VocabularyTrigger.maxQueryLength) {
      _clearAnchor();
      return null;
    }
    final scope = Vocabularies.scopeForPlaceholder(inner);
    final query = scope == null ? inner : '';

    _anchorLine = lineIndex;
    _anchorOffset = ghost.start;
    _anchorScope = scope;
    _anchorName = scope == null ? null : inner;
    _anchorPublish = Vocabularies.publishes;

    final suggestions = VocabularyMatcher.match(
      candidates,
      query,
      scope: scope,
      options: _options,
      usage: _usageSource?.call(),
    );
    if (suggestions.isEmpty) return null;

    return VocabularySuggestionSession(
      lineIndex: lineIndex,
      start: ghost.start,
      end: ghost.end,
      suggestions: suggestions,
      scopeNames: scope == null ? const [] : _scopeNames(scope),
      atLineStart: _blankBefore(text, ghost.start),
      query: VocabularyMatcher.foldQuery(query),
    );
  }

  /// Keeps a ghost's session alive once the user has typed over the run: the
  /// braces are gone, but the offset the ghost started at still marks where the
  /// term begins.
  VocabularySuggestionSession? _anchorSession(
    List<VocabularyCandidate> candidates,
    String text,
    int lineIndex,
    CodeLineSelection selection,
  ) {
    if (_anchorOffset < 0 || _anchorLine != lineIndex) return null;
    if (!selection.isCollapsed) {
      _clearAnchor();
      return null;
    }

    final caret = selection.baseOffset;
    if (_anchorOffset > text.length ||
        caret < _anchorOffset ||
        caret > text.length ||
        caret - _anchorOffset > VocabularyTrigger.maxQueryLength) {
      _clearAnchor();
      return null;
    }

    final run = text.substring(_anchorOffset, caret);
    var spaces = 0;
    for (var i = 0; i < run.length; i++) {
      if (_isSpace(run.codeUnitAt(i)) && ++spaces > 1) {
        _clearAnchor();
        return null;
      }
    }

    // A section's key holds for one publish: after another — a sync pull, a
    // list saved elsewhere — the placeholder's words are resolved again, so
    // the keys still name its sections. One that names nothing now matches
    // nothing; it never widens to every list.
    final name = _anchorName;
    if (name != null && _anchorPublish != Vocabularies.publishes) {
      _anchorScope =
          Vocabularies.scopeForPlaceholder(name) ?? const VocabularyScope();
      _anchorPublish = Vocabularies.publishes;
    }
    final scope = _anchorScope;
    final suggestions = VocabularyMatcher.match(
      candidates,
      run,
      scope: scope,
      options: _options,
      usage: _usageSource?.call(),
    );
    if (suggestions.isEmpty) return null;

    return VocabularySuggestionSession(
      lineIndex: lineIndex,
      start: _anchorOffset,
      end: caret,
      suggestions: suggestions,
      scopeNames: scope == null ? const [] : _scopeNames(scope),
      atLineStart: _blankBefore(text, _anchorOffset),
      query: VocabularyMatcher.foldQuery(run),
    );
  }

  /// The ordinary word the caret ends, completed without the trigger — the
  /// last resort, and only while the switch is on. A word is the matcher's
  /// ([VocabularyMatcher.isWordUnit]), led by the line's start, a space or a
  /// tab, and of at least [_wordMinLength] letters; a caret with a letter
  /// after it is inside a word, and a placeholder's text is the
  /// placeholder's.
  ///
  /// It offers only terms and keywords the word starts, and the pick
  /// remembered for exactly those letters (D15): every word of a sentence is
  /// a slip or a scatter of something, and each set of pills takes the
  /// toolbar's place. The term spelled exactly as typed is not offered —
  /// there is nothing to complete. It opens only once the word has been
  /// typed in ([_typedInto]), and follows it while the caret stays at its
  /// end.
  VocabularySuggestionSession? _wordSession(
    List<VocabularyCandidate> candidates,
    String text,
    int lineIndex,
    CodeLineSelection selection, {
    required CodeLineEditingValue? previous,
  }) {
    final caret = selection.baseOffset;
    if (_whileTyping && _acceptedTermStart >= 0) {
      if (_holdsAcceptedTerm(text, lineIndex)) {
        if (selection.isCollapsed &&
            caret == _acceptedTermStart + _acceptedTerm.length) {
          _leaveWord();
          return null;
        }
      } else {
        _clearAcceptedTerm();
      }
    }
    if (!_whileTyping ||
        !selection.isCollapsed ||
        caret > text.length ||
        caret < text.length &&
            VocabularyMatcher.isWordUnit(text.codeUnitAt(caret))) {
      _leaveWord();
      return null;
    }

    var start = caret;
    while (start > 0 &&
        VocabularyMatcher.isWordUnit(text.codeUnitAt(start - 1))) {
      // Past a trigger's longest run this is no word a list would hold.
      if (caret - start == VocabularyTrigger.maxQueryLength) {
        _leaveWord();
        return null;
      }
      start--;
    }
    if (start == caret) {
      if (_dismissedWord &&
          _dismissedLine == lineIndex &&
          _dismissedStart == caret) {
        _clearDismissal();
      }
      _leaveWord();
      return null;
    }
    if ((start > 0 && !_isSpace(text.codeUnitAt(start - 1))) ||
        (GhostText.mightContain(text) &&
            GhostText.ghostAtOffset(text, start) != null)) {
      _leaveWord();
      return null;
    }

    if (_wordLine != lineIndex || _wordStart != start) {
      _wordLine = lineIndex;
      _wordStart = start;
      _wordTyped = false;
    }
    // As for a tag: text an undo or a redo puts back is not typed.
    if (_controller.isRestoringHistory) {
      _wordTyped = false;
      return null;
    }
    if (!_wordTyped) {
      if (previous == null ||
          !_typedInto(previous, lineIndex, caret, start, caret)) {
        return null;
      }
      _wordTyped = true;
    }
    if (caret - start < _wordMinLength) return null;

    final word = text.substring(start, caret);
    final suggestions = VocabularyMatcher.match(
      candidates,
      word,
      options: _options,
      exceptTerm: word,
      usage: _usageSource?.call(),
      prefixesOnly: true,
    );
    if (suggestions.isEmpty) return null;

    return VocabularySuggestionSession(
      lineIndex: lineIndex,
      start: start,
      end: caret,
      suggestions: suggestions,
      atLineStart: _blankBefore(text, start),
      isWord: true,
      query: VocabularyMatcher.foldQuery(word),
    );
  }

  /// The display names behind a resolved scope, for the bar's label: each
  /// list's name, then each section's label. What the facade no longer knows
  /// is dropped rather than rendered blank — a list can be deleted while a
  /// session is open. Each name once by its bare folded form — the one the
  /// facade resolves by (D32) — the first spelling kept: a scope whose
  /// members all share one name — a list "Legs" and its section "Legs", a
  /// list "🏋 Legs" and a section "Legs", or a section "Legs" in two lists
  /// — is labelled by it. A name that is all decoration is told apart by
  /// its folded form.
  List<String> _scopeNames(VocabularyScope scope) {
    final names = <String>[];
    final seen = <String>{};
    void add(String? name, String? bare) {
      if (name == null) return;
      final key = bare == null || bare.isEmpty
          ? VocabularyMatcher.foldQuery(name)
          : bare;
      if (seen.add(key)) names.add(name);
    }

    for (final id in scope.listIds) {
      add(Vocabularies.byId(id)?.name, Vocabularies.bareNameOf(id));
    }
    for (final key in scope.sectionKeys) {
      final section = Vocabularies.sectionByKey(key);
      add(section?.label, section?.bareLabel);
    }
    return names;
  }

  void _close() {
    _clearAnchor();
    _leaveTag();
    _leaveWord();
    _clearAcceptedTerm();
    _clearDismissal();
    _noteTags = const [];
    _noteTagsFrom = null;
    if (value != null) value = null;
  }

  void _clearAnchor() {
    _anchorLine = -1;
    _anchorOffset = -1;
    _anchorScope = null;
    _anchorName = null;
  }

  /// The caret is in no tag: the session ends, a dismissed tag is no longer
  /// dismissed, and a completed tag may open the bar again once typed in.
  void _leaveTag() {
    _clearTag();
    _clearAccepted();
    if (_dismissedTag) _clearDismissal();
  }

  /// Ends the tag session; the note's tags stay read for the next one.
  void _clearTag() {
    if (_tagOffset < 0) return;
    _tagLine = -1;
    _tagOffset = -1;
    _tagOpenedAs = '';
    _tagTyped = false;
    _tagCatalog = null;
    _tagCatalogNoteTags = null;
    _tagCandidates = const [];
  }

  /// The caret ends no word: the next one opens only once typed in.
  void _leaveWord() {
    _wordLine = -1;
    _wordStart = -1;
    _wordTyped = false;
  }

  /// Whether the term a completion wrote still stands whole where it was
  /// written on [lineIndex]: a letter added to it or erased from it makes
  /// the word an ordinary one again.
  bool _holdsAcceptedTerm(String text, int lineIndex) {
    final end = _acceptedTermStart + _acceptedTerm.length;
    return lineIndex == _acceptedTermLine &&
        end <= text.length &&
        text.startsWith(_acceptedTerm, _acceptedTermStart) &&
        (end == text.length ||
            !VocabularyMatcher.isWordUnit(text.codeUnitAt(end)));
  }

  /// A caret the keyboard moved while composing, which detection waits
  /// out, must still leave the word or the tag it was latched to: else the
  /// latch outlives it, and the caret put back opens the bar with nothing
  /// typed.
  void _leaveMovedLatches() {
    if (_wordStart < 0 && _tagOffset < 0) return;
    final selection = _controller.selection;
    final lineIndex = selection.baseIndex;
    final lines = _controller.codeLines;
    final line =
        selection.isCollapsed && lineIndex >= 0 && lineIndex < lines.length
        ? lines[lineIndex].text
        : null;
    final text =
        line != null &&
            line.length <= MarkdownEditorSpanBuilder.maxStyledLineLength
        ? line
        : null;
    final caret = selection.baseOffset;
    if (_wordStart >= 0 &&
        (text == null ||
            lineIndex != _wordLine ||
            !_endsWordAt(text, _wordStart, caret))) {
      _leaveWord();
    }
    if (_tagOffset >= 0 &&
        (text == null ||
            lineIndex != _tagLine ||
            TagTrigger.matchAt(text, caret)?.hashOffset != _tagOffset)) {
      _clearTag();
    }
  }

  /// Whether [caret] ends the word that starts at [start] in [text].
  static bool _endsWordAt(String text, int start, int caret) {
    if (caret <= start ||
        caret > text.length ||
        caret - start > VocabularyTrigger.maxQueryLength ||
        caret < text.length &&
            VocabularyMatcher.isWordUnit(text.codeUnitAt(caret))) {
      return false;
    }
    for (var i = start; i < caret; i++) {
      if (!VocabularyMatcher.isWordUnit(text.codeUnitAt(i))) return false;
    }
    return true;
  }

  void _clearAccepted() {
    _acceptedLine = -1;
    _acceptedOffset = -1;
    _acceptedTag = '';
  }

  void _clearAcceptedTerm() {
    _acceptedTermLine = -1;
    _acceptedTermStart = -1;
    _acceptedTerm = '';
  }

  void _clearDismissal() {
    _dismissedLine = -1;
    _dismissedStart = -1;
    _dismissedTag = false;
    _dismissedWord = false;
    _dismissedWordHead = '';
  }

  static bool _isSpace(int unit) => unit == 0x20 || unit == 0x09;

  static bool _isComposing(TextRange composing) =>
      composing.end > composing.start;

  static bool _blankBefore(String text, int offset) {
    for (var i = 0; i < offset; i++) {
      if (!_isSpace(text.codeUnitAt(i))) return false;
    }
    return true;
  }
}
