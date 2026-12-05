import 'package:flutter/foundation.dart';

import '../models/vocabulary.dart';
import '../models/vocabulary_line.dart';
import '../services/folder_search_service.dart';
import '../services/vocabulary_service.dart';

/// One line of the draft: what it means and the text a save writes for it.
@immutable
class VocabularyDraftEntry {
  /// Local to this draft and kept across edits and moves, so a reorderable
  /// row keeps its element while its line changes under it.
  final int key;

  final VocabularyLine line;

  /// The text a save writes. A line that reads as its row's [stored] text
  /// keeps that text, however it is spelled; only a line nobody
  /// stored is written in the canonical form — the save diffs by this text,
  /// so rewriting an untouched line would move its row's version on every
  /// device.
  final String raw;

  /// The stored text whose row this entry holds — the one it opened with, or
  /// the free one a new line took — kept while the line is edited away from
  /// it, so the entry comes back to its own row and never to another's: a
  /// save that swapped two rows' texts would tombstone one and rewrite the
  /// other. Null for a line no row holds.
  final String? stored;

  const VocabularyDraftEntry._(this.key, this.line, this.raw, this.stored);

  bool get isHeading => line.isHeading;
}

/// A group of the List view: a heading with the terms under it, or the terms
/// above every heading ([heading] null).
@immutable
class VocabularyDraftSection {
  final VocabularyDraftEntry? heading;

  /// The section's position among the list's headings — the `n` of its
  /// semantics ids; null for the terms above every heading.
  final int? index;

  final int termCount;

  const VocabularyDraftSection._(this.heading, this.index, this.termCount);

  /// The heading's entry key; null for the terms above every heading.
  int? get key => heading?.key;

  bool get isOff => heading?.line.isOff ?? false;
}

/// One row of the List view's flat reorderable list.
sealed class VocabularyDraftRow {
  const VocabularyDraftRow(this.section);

  final VocabularyDraftSection section;

  /// Distinct between rows and stable across edits and moves: the
  /// reorderable list keys its rows by it.
  int get key;
}

final class VocabularyHeadingRow extends VocabularyDraftRow {
  const VocabularyHeadingRow._(super.section);

  VocabularyDraftEntry get entry => section.heading!;

  @override
  int get key => entry.key;
}

final class VocabularyTermRow extends VocabularyDraftRow {
  final VocabularyDraftEntry entry;

  /// The term's position among the list's lines — the `i` of its semantics
  /// ids.
  final int lineIndex;

  /// Whether the screen reader's move up or move down would leave the
  /// section: a term crosses into another section only by a drag or the term
  /// sheet's Section row (§10.0, ruling 4).
  final bool isFirstInSection;
  final bool isLastInSection;

  const VocabularyTermRow._(
    super.section,
    this.entry, {
    required this.lineIndex,
    required this.isFirstInSection,
    required this.isLastInSection,
  });

  @override
  int get key => entry.key;
}

final class VocabularyAddRow extends VocabularyDraftRow {
  const VocabularyAddRow._(super.section);

  /// Entry keys are positive, so an add row's key never meets one.
  @override
  int get key => -(section.key ?? 0) - 1;
}

/// What a line the composer committed did to the draft.
enum VocabularyAddOutcome {
  /// A term joined the end of the section.
  term,

  /// The line read as a heading and became a new section after the one being
  /// added to (§10.0, ruling 3).
  section,

  /// A term of that text exists in the list: nothing was added.
  termExists,

  /// A section of that label exists: nothing was added.
  sectionExists,

  /// A blank line, or a section the draft no longer holds: nothing was added.
  none,
}

/// The list editor's one draft, which its List view and its Text view are
/// two views of (D16; record `docs/vocabulary-autocomplete-rework-roadmap.md`
/// §4.9).
///
/// It notifies its own listeners only when the lines change — what the List
/// view draws — and keeps the details and the derived answers in value
/// listenables of their own, so a keystroke in the name, the composer or the
/// Text view rebuilds what shows it and never the rows. An operation that
/// changes nothing notifies nobody.
///
/// **A line the list held is never dropped for what it means** (D30): the
/// draft opens on the stored lines through [VocabularyService.parseTerms]
/// with themselves as `stored`, which collapses only lines that are equal
/// once folded — a merge's twins, which the first save after a real edit
/// collapses as the old page's did. `Squat` beside `Squat ;; sq` stays two
/// entries, in both views; it is the typed line that a duplicate check
/// refuses, never a held one.
class VocabularyDraftController extends ChangeNotifier {
  VocabularyDraftController({
    String name = '',
    bool isEnabled = true,
    bool byNameOnly = false,
    List<String> lines = const [],
  }) : _storedLines = List.unmodifiable(lines),
       _openedName = name.trim(),
       _openedEnabled = isEnabled,
       _openedByNameOnly = byNameOnly,
       _name = ValueNotifier(name),
       _isEnabled = ValueNotifier(isEnabled),
       _byNameOnly = ValueNotifier(byNameOnly) {
    _openedLines = List.unmodifiable(_normalise(_storedLines.join('\n')));
    for (final raw in _openedLines) {
      _openedRaws
          .putIfAbsent(_lookupKey(VocabularyLine.parse(raw)), () => [])
          .add(raw);
    }
    _entries = List.unmodifiable([
      for (final raw in _openedLines)
        VocabularyDraftEntry._(_nextKey++, VocabularyLine.parse(raw), raw, raw),
    ]);
    _rebuild();
    _termCount = ValueNotifier(_countTerms(_entries.map((e) => e.line)));
    _isDirty = ValueNotifier(false);
  }

  /// A draft of [initial], or of a new list when it is null.
  factory VocabularyDraftController.of(Vocabulary? initial) =>
      VocabularyDraftController(
        name: initial?.name ?? '',
        isEnabled: initial?.isEnabled ?? true,
        byNameOnly: initial?.byNameOnly ?? false,
        lines: initial?.terms ?? const [],
      );

  final List<String> _storedLines;
  final String _openedName;
  final bool _openedEnabled;
  final bool _openedByNameOnly;
  late final List<String> _openedLines;

  /// The opened lines by what they mean ([_lookupKey]), so a new line that reads
  /// as one nobody holds takes its stored text, and its row, again instead of
  /// the canonical form.
  final Map<VocabularyLine, List<String>> _openedRaws = {};

  final ValueNotifier<String> _name;
  final ValueNotifier<bool> _isEnabled;
  final ValueNotifier<bool> _byNameOnly;
  late final ValueNotifier<int> _termCount;
  late final ValueNotifier<bool> _isDirty;

  int _nextKey = 1;
  List<VocabularyDraftEntry> _entries = const [];
  String _composerText = '';

  /// The Text view's lines while it is being typed into, read once per
  /// [editText]; null while the entries are the draft.
  List<String>? _textLines;

  // Derived from [_entries] by [_rebuild], once per change.
  List<VocabularyDraftSection> _sections = const [];
  List<VocabularyDraftRow> _rows = const [];
  final Map<int?, VocabularyDraftSection> _sectionByKey = {};
  final Map<int, int> _indexByKey = {};
  final Map<int, int?> _sectionKeyOf = {};
  final Map<String, List<int>> _termKeys = {};
  final Map<String, List<int>> _headingKeys = {};

  static final RegExp _lineBreak = RegExp(r'\r\n?|\n');

  // ── What the views read ──────────────────────────────────────────────

  ValueListenable<String> get name => _name;
  ValueListenable<bool> get isEnabled => _isEnabled;
  ValueListenable<bool> get byNameOnly => _byNameOnly;

  /// Terms only, headings out, de-duplicated as a save would keep them —
  /// while the Text view is typed into, of its text.
  ValueListenable<int> get termCount => _termCount;

  /// Whether the name, a switch, the lines once normalised or the composer's
  /// pending text differ from what the draft opened on; back to false when a
  /// change is undone by hand.
  ValueListenable<bool> get isDirty => _isDirty;

  /// The lines the draft opened on, as stored — the `snapshot` an update
  /// passes, so a term a pull merged under the open editor survives the save.
  List<String> get storedLines => _storedLines;

  List<VocabularyDraftEntry> get entries => _entries;

  /// The groups the List view shows, in order: the terms above every heading
  /// first, while there are some or the list has no heading at all, then one
  /// per heading.
  List<VocabularyDraftSection> get sections => _sections;

  /// Every heading's section, in order — the term sheet's Section choices.
  Iterable<VocabularyDraftSection> get headedSections =>
      _sections.where((section) => section.heading != null);

  /// The List view's flat rows: per group its heading (none above every
  /// heading), its terms, then its add row.
  List<VocabularyDraftRow> get rows => _rows;

  VocabularyDraftEntry? entryFor(int key) {
    final index = _indexByKey[key];
    return index == null ? null : _entries[index];
  }

  /// The section [key] names (null: the terms above every heading), or null
  /// when the draft holds no such heading.
  VocabularyDraftSection? sectionFor(int? key) => _sectionByKey[key];

  /// The section the term [key] stands in.
  VocabularyDraftSection? sectionOfTerm(int key) =>
      _indexByKey.containsKey(key) ? _sectionByKey[_sectionKeyOf[key]] : null;

  /// Whether a term of [text] stands in the list, compared folded and in any
  /// section (D33), leaving out the entry [exceptKey].
  bool hasTerm(String text, {int? exceptKey}) =>
      _holds(_termKeys, text, exceptKey);

  /// Whether a heading of [label] stands in the list, compared folded,
  /// leaving out the entry [exceptKey].
  bool hasHeading(String label, {int? exceptKey}) =>
      _holds(_headingKeys, label, exceptKey);

  /// The term line typed fields compose — a line break in either turned into
  /// a space, so no field can store two lines as one — or null when it is no
  /// term: a blank text (checked before composing, since an empty text with
  /// keywords reads as a heading), or one that reads as a heading.
  static VocabularyLine? composeTerm(
    String text, [
    List<String> keywords = const [],
  ]) {
    final oneLine = _oneLine(text);
    if (oneLine.trim().isEmpty) return null;
    final line = VocabularyLine.term(
      oneLine,
      keywords: [for (final keyword in keywords) _oneLine(keyword)],
    );
    return line.isHeading || line.text.isEmpty ? null : line;
  }

  // ── The details ──────────────────────────────────────────────────────

  void setName(String value) {
    if (_name.value == value) return;
    _name.value = value;
    _refresh();
  }

  void setEnabled(bool value) {
    if (_isEnabled.value == value) return;
    _isEnabled.value = value;
    _refresh();
  }

  void setByNameOnly(bool value) {
    if (_byNameOnly.value == value) return;
    _byNameOnly.value = value;
    _refresh();
  }

  /// The composer's field as typed: it counts toward dirty until the page
  /// commits it through [addLine] or clears it.
  void setComposerText(String value) {
    if (_composerText == value) return;
    _composerText = value;
    _refresh();
  }

  // ── The List view's verbs ────────────────────────────────────────────

  /// Commits a typed line at the end of the section [sectionKey] (null: the
  /// terms above every heading). The line is read by the grammar, so
  /// `x ;; kw` is a term with a keyword, and a line that reads as a heading
  /// adds that section right after this one, as it would in the Text view —
  /// unless it has no label: a nameless section made by a slip of the Enter
  /// key is not what anyone means, and no scope could name it.
  ({VocabularyAddOutcome outcome, int? key}) addLine(
    int? sectionKey,
    String typed,
  ) {
    final oneLine = _oneLine(typed);
    if (oneLine.trim().isEmpty || !_sectionByKey.containsKey(sectionKey)) {
      return (outcome: VocabularyAddOutcome.none, key: null);
    }
    final line = VocabularyLine.parse(oneLine);
    if (line.isHeading && line.text.isEmpty) {
      return (outcome: VocabularyAddOutcome.none, key: null);
    }
    if (line.isHeading ? hasHeading(line.text) : hasTerm(line.text)) {
      return (
        outcome: line.isHeading
            ? VocabularyAddOutcome.sectionExists
            : VocabularyAddOutcome.termExists,
        key: null,
      );
    }
    final entry = _newEntry(line);
    final next = [..._entries]
      ..insert(_sectionEnd(_entries, sectionKey), entry);
    _commit(next);
    return (
      outcome: line.isHeading
          ? VocabularyAddOutcome.section
          : VocabularyAddOutcome.term,
      key: entry.key,
    );
  }

  /// Gives the term [key] a new text and keywords and, when [sectionKey]
  /// names another section, moves it to that section's end. Refused (false)
  /// when the fields compose no term ([composeTerm]) or the text is another
  /// entry's term; false too when nothing changes.
  bool editTerm(
    int key, {
    required String text,
    List<String> keywords = const [],
    required int? sectionKey,
  }) {
    final index = _indexByKey[key];
    final line = composeTerm(text, keywords);
    if (index == null ||
        line == null ||
        _entries[index].isHeading ||
        !_sectionByKey.containsKey(sectionKey)) {
      return false;
    }
    final entry = _entries[index];
    if (line != entry.line && hasTerm(line.text, exceptKey: key)) return false;

    final edited = line == entry.line
        ? entry
        : _withLine(key, line, entry.stored);
    final next = [..._entries];
    if (sectionKey == _sectionKeyOf[key]) {
      next[index] = edited;
    } else {
      next.removeAt(index);
      next.insert(_sectionEnd(next, sectionKey), edited);
    }
    return _commit(next);
  }

  bool deleteTerm(int key) {
    final index = _indexByKey[key];
    if (index == null || _entries[index].isHeading) return false;
    return _commit([..._entries]..removeAt(index));
  }

  /// Moves a term row by the List view's drop rule, from the flat row
  /// [oldIndex] to the gap [newIndex] as `onReorderItem` reports them —
  /// counted among the rows with the moved one taken out. The row above the
  /// gap decides: a heading puts the term at its section's start, a term
  /// right after that term, an add row at the end of that row's section,
  /// nothing (the very top) above every heading — so the moved row lands
  /// where it was dropped and is never reflowed elsewhere.
  bool moveTerm(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _rows.length) return false;
    final moved = _rows[oldIndex];
    if (moved is! VocabularyTermRow) return false;
    final others = [..._rows]..removeAt(oldIndex);
    final gap = newIndex.clamp(0, others.length);
    final above = gap == 0 ? null : others[gap - 1];

    final next = [..._entries]..removeAt(_indexByKey[moved.entry.key]!);
    final at = switch (above) {
      null => 0,
      VocabularyHeadingRow(:final entry) || VocabularyTermRow(:final entry) =>
        next.indexWhere((e) => e.key == entry.key) + 1,
      VocabularyAddRow(:final section) => _sectionEnd(next, section.key),
    };
    next.insert(at, moved.entry);
    return _commit(next);
  }

  /// The screen reader's move up: one place, never out of the section.
  bool moveTermUp(int key) {
    final index = _indexByKey[key];
    if (index == null || index == 0 || _entries[index].isHeading) return false;
    if (_entries[index - 1].isHeading) return false;
    return _commit(_swapped(index - 1));
  }

  /// The screen reader's move down: one place, never out of the section.
  bool moveTermDown(int key) {
    final index = _indexByKey[key];
    if (index == null || _entries[index].isHeading) return false;
    if (index + 1 >= _entries.length || _entries[index + 1].isHeading) {
      return false;
    }
    return _commit(_swapped(index));
  }

  /// Appends the section `;; label` at the list's end and returns its key;
  /// null when the label is blank or names a section that exists.
  int? addSection(String label) {
    final line = VocabularyLine.heading(_oneLine(label));
    if (line.text.isEmpty || hasHeading(line.text)) return null;
    final entry = _newEntry(line);
    _commit([..._entries, entry]);
    return entry.key;
  }

  /// Gives the heading [key] a new label, its flags kept (an `off` stays
  /// off). Refused (false) for a blank label or one another heading has;
  /// false too when nothing changes.
  bool renameSection(int key, String label) {
    final index = _indexByKey[key];
    if (index == null || !_entries[index].isHeading) return false;
    final entry = _entries[index];
    final line = VocabularyLine.heading(
      _oneLine(label),
      flags: entry.line.flags,
    );
    if (line.text.isEmpty || line == entry.line) return false;
    if (hasHeading(line.text, exceptKey: key)) return false;
    return _replace(index, line);
  }

  /// Switches the section [key] off or on, its other flags kept; false when
  /// it already is, so the stored text stays.
  bool setSectionOff(int key, {required bool off}) {
    final index = _indexByKey[key];
    if (index == null || !_entries[index].isHeading) return false;
    final line = _entries[index].line.switched(off: off);
    if (line == _entries[index].line) return false;
    return _replace(index, line);
  }

  /// Moves the section [key], its terms with it, above the section before
  /// it; the terms above every heading stay first.
  bool moveSectionUp(int key) {
    final index = _indexByKey[key];
    if (index == null || index == 0 || !_entries[index].isHeading) {
      return false;
    }
    final previous = _entries.lastIndexWhere((e) => e.isHeading, index - 1);
    if (previous < 0) return false;
    return _commit(_sectionsSwapped(previous, index));
  }

  /// Moves the section [key], its terms with it, below the section after it.
  bool moveSectionDown(int key) {
    final index = _indexByKey[key];
    if (index == null || !_entries[index].isHeading) return false;
    final following = _entries.indexWhere((e) => e.isHeading, index + 1);
    if (following < 0) return false;
    return _commit(_sectionsSwapped(index, following));
  }

  /// Deletes the heading [key] alone: its terms join the section above it,
  /// or the terms above every heading.
  bool deleteHeading(int key) {
    final index = _indexByKey[key];
    if (index == null || !_entries[index].isHeading) return false;
    return _commit([..._entries]..removeAt(index));
  }

  /// Deletes the heading [key] and every term of its section.
  bool deleteSection(int key) {
    final index = _indexByKey[key];
    if (index == null || !_entries[index].isHeading) return false;
    return _commit(
      [..._entries]..removeRange(index, _sectionEnd(_entries, key)),
    );
  }

  // ── The Text view's crossings ────────────────────────────────────────

  /// The draft as the Text view's text: the lines as a save writes them, a
  /// blank line before each heading but the first (D21).
  String toText() => VocabularyService.formatTerms(_raws(_entries));

  /// The Text view's field changed: the count and dirty follow its text,
  /// read once here; the entries follow only at [applyText].
  void editText(String text) {
    _textLines = _normalise(text);
    _refresh();
  }

  /// Takes the Text view's text back into the draft, normalised exactly as a
  /// save normalises it (D16): blank lines and duplicates dropped, a typed
  /// line that repeats a held one dropped wherever it stands. A line whose
  /// text an entry already has keeps that entry and its key.
  bool applyText(String text) {
    _textLines = null;
    final held = {for (final entry in _entries) entry.raw: entry};
    final opened = _openedLines.toSet();
    final next = [
      for (final raw in _normalise(text))
        held[raw] ??
            VocabularyDraftEntry._(
              _nextKey++,
              VocabularyLine.parse(raw),
              raw,
              opened.contains(raw) ? raw : null,
            ),
    ];
    final changed = _commit(next);
    if (!changed) _refresh();
    return changed;
  }

  /// The lines the service saves: each entry's [VocabularyDraftEntry.raw],
  /// or the Text view's text normalised while it is being typed into.
  List<String> linesForSave() =>
      List.unmodifiable(_textLines ?? _raws(_entries));

  @override
  void dispose() {
    _name.dispose();
    _isEnabled.dispose();
    _byNameOnly.dispose();
    _termCount.dispose();
    _isDirty.dispose();
    super.dispose();
  }

  // ── Internals ────────────────────────────────────────────────────────

  static String _oneLine(String text) => text.replaceAll(_lineBreak, ' ');

  static List<String> _raws(List<VocabularyDraftEntry> entries) => [
    for (final entry in entries) entry.raw,
  ];

  static int _countTerms(Iterable<VocabularyLine> lines) =>
      lines.where((line) => !line.isHeading).length;

  List<String> _normalise(String text) =>
      VocabularyService.parseTerms(text, stored: _storedLines);

  static bool _holds(Map<String, List<int>> keys, String text, int? except) =>
      keys[normalizeForSearch(text.trim())]?.any((key) => key != except) ??
      false;

  VocabularyDraftEntry _newEntry(VocabularyLine line) =>
      _withLine(_nextKey++, line, null);

  /// The entry [key] reading as [line]. One that holds a stored text ([own])
  /// takes it back whenever the line reads as it again, and is written in the
  /// canonical form otherwise; only one that holds none takes the stored text
  /// of an opened line nobody holds — how a re-added line gets its row back.
  VocabularyDraftEntry _withLine(int key, VocabularyLine line, String? own) {
    if (own != null) {
      final stored = VocabularyLine.parse(own);
      return _lookupKey(stored) == _lookupKey(line)
          ? VocabularyDraftEntry._(key, stored, own, own)
          : VocabularyDraftEntry._(key, line, line.format(), own);
    }
    final candidates = _openedRaws[_lookupKey(line)];
    if (candidates != null) {
      final taken = {
        for (final entry in _entries)
          if (entry.key != key) entry.raw,
      };
      for (final raw in candidates) {
        if (!taken.contains(raw)) {
          return VocabularyDraftEntry._(key, line, raw, raw);
        }
      }
    }
    return VocabularyDraftEntry._(key, line, line.format(), null);
  }

  /// What a line is found by among the opened ones: itself, but a heading's
  /// flags in lower case, the way [VocabularyLine.parse] reads them —
  /// [VocabularyLine.switched] appends `off` in lower case, so `;; Cardio ;;
  /// OFF` switched on and off again must find its stored text. The line's own
  /// equality compares flags as typed, and the term parser and the save's
  /// diff rely on it, so the case is folded here and nowhere else.
  static VocabularyLine _lookupKey(VocabularyLine line) {
    if (!line.isHeading ||
        line.flags.every((flag) => flag == flag.toLowerCase())) {
      return line;
    }
    return VocabularyLine.heading(
      line.text,
      flags: [for (final flag in line.flags) flag.toLowerCase()],
    );
  }

  bool _replace(int index, VocabularyLine line) {
    final entry = _entries[index];
    final next = [..._entries];
    next[index] = _withLine(entry.key, line, entry.stored);
    return _commit(next);
  }

  List<VocabularyDraftEntry> _swapped(int index) {
    final next = [..._entries];
    final first = next[index];
    next[index] = next[index + 1];
    next[index + 1] = first;
    return next;
  }

  /// The heading at [upper] and the one at [lower] trade places, each with
  /// its terms.
  List<VocabularyDraftEntry> _sectionsSwapped(int upper, int lower) {
    final lowerEnd = _sectionEnd(_entries, _entries[lower].key);
    return [
      ..._entries.sublist(0, upper),
      ..._entries.sublist(lower, lowerEnd),
      ..._entries.sublist(upper, lower),
      ..._entries.sublist(lowerEnd),
    ];
  }

  /// Where a line appended to the section [sectionKey] goes in [entries]:
  /// before the next heading, or at the end.
  static int _sectionEnd(List<VocabularyDraftEntry> entries, int? sectionKey) {
    final start = sectionKey == null
        ? 0
        : entries.indexWhere((e) => e.key == sectionKey) + 1;
    final end = entries.indexWhere((e) => e.isHeading, start);
    return end < 0 ? entries.length : end;
  }

  /// Takes [next] as the entries when it differs from them, by key or by
  /// text, and tells the listeners; otherwise nothing.
  bool _commit(List<VocabularyDraftEntry> next) {
    if (next.length == _entries.length) {
      var same = true;
      for (var i = 0; i < next.length && same; i++) {
        same =
            identical(next[i], _entries[i]) ||
            (next[i].key == _entries[i].key && next[i].raw == _entries[i].raw);
      }
      if (same) return false;
    }
    _entries = List.unmodifiable(next);
    _rebuild();
    _refresh();
    notifyListeners();
    return true;
  }

  void _rebuild() {
    _indexByKey.clear();
    _sectionKeyOf.clear();
    _termKeys.clear();
    _headingKeys.clear();
    _sectionByKey.clear();

    final groups = <({int? heading, List<int> terms})>[
      (heading: null, terms: <int>[]),
    ];
    for (var i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      _indexByKey[entry.key] = i;
      final folded = normalizeForSearch(entry.line.text);
      if (entry.isHeading) {
        groups.add((heading: i, terms: <int>[]));
        _headingKeys.putIfAbsent(folded, () => []).add(entry.key);
      } else {
        groups.last.terms.add(i);
        _sectionKeyOf[entry.key] = groups.last.heading == null
            ? null
            : _entries[groups.last.heading!].key;
        _termKeys.putIfAbsent(folded, () => []).add(entry.key);
      }
    }

    final showUnheaded = groups.first.terms.isNotEmpty || groups.length == 1;
    final sections = <VocabularyDraftSection>[];
    final rows = <VocabularyDraftRow>[];
    var headingIndex = 0;
    for (final group in groups) {
      final heading = group.heading == null ? null : _entries[group.heading!];
      final section = VocabularyDraftSection._(
        heading,
        heading == null ? null : headingIndex++,
        group.terms.length,
      );
      _sectionByKey[section.key] = section;
      if (heading == null && !showUnheaded) continue;
      sections.add(section);
      if (heading != null) rows.add(VocabularyHeadingRow._(section));
      for (var j = 0; j < group.terms.length; j++) {
        final index = group.terms[j];
        rows.add(
          VocabularyTermRow._(
            section,
            _entries[index],
            lineIndex: index,
            isFirstInSection: j == 0,
            isLastInSection: j == group.terms.length - 1,
          ),
        );
      }
      rows.add(VocabularyAddRow._(section));
    }
    _sections = List.unmodifiable(sections);
    _rows = List.unmodifiable(rows);
  }

  /// Brings [termCount] and [isDirty] up to date; each tells its listeners
  /// only when its value moved.
  void _refresh() {
    final textLines = _textLines;
    final lines = textLines ?? _raws(_entries);
    _termCount.value = textLines == null
        ? _countTerms(_entries.map((entry) => entry.line))
        : textLines.where((raw) => !VocabularyLine.isHeadingText(raw)).length;
    _isDirty.value =
        _name.value.trim() != _openedName ||
        _isEnabled.value != _openedEnabled ||
        _byNameOnly.value != _openedByNameOnly ||
        _composerText.trim().isNotEmpty ||
        !listEquals(lines, _openedLines);
  }
}
