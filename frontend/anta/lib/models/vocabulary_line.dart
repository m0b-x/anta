import 'package:equatable/equatable.dart';

import '../services/folder_search_service.dart';

/// What one stored line of a vocabulary means — the one reading of the line
/// grammar (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.2).
///
/// | Line | Means |
/// | --- | --- |
/// | `Bench Press` | a term |
/// | `Bench Press ;; bp, flat bench` | the term "Bench Press", found by `bp` and `flat bench` too |
/// | `;; Chest` | a heading: the lines under it, to the next heading, are its section |
/// | `;; Cardio ;; off` | a heading whose section is offered nowhere |
///
/// Everything lives in the stored line, never in a column (D13), so a list
/// still round-trips as plain text. That is why every surface reads the line
/// through [parse] and writes one through [format]: a second reading would
/// let two views of one list disagree about what it holds. For the same
/// reason no line is held that reads differently from how it is written:
/// for any line from [parse] or either factory, `parse(line.format())`
/// equals it.
class VocabularyLine extends Equatable {
  /// Starts a heading, and splits a tail off a line. Two characters, because
  /// a single `;` is plausible inside a real term.
  static const String marker = ';;';

  /// The one flag a heading knows: its section is offered nowhere (D12).
  static const String offFlag = 'off';

  /// Whether this line organises the list rather than naming a term.
  final bool isHeading;

  /// A term's text — what is shown, inserted, counted and de-duplicated — or
  /// a heading's label. Never carries the tail.
  final String text;

  /// A term's search keywords as typed, trimmed; empty on a heading. They
  /// reach the term and are never shown or inserted (D2).
  final List<String> keywords;

  /// A heading's flags as typed, trimmed and in their order; empty on a term.
  /// A flag the grammar does not know is kept, so a later version's flag
  /// survives a save made by this one, and is otherwise ignored.
  final List<String> flags;

  /// Whether a heading's section is switched off: its lines stay in the list
  /// and are offered nowhere, not even by name.
  final bool isOff;

  const VocabularyLine._({
    required this.isHeading,
    required this.text,
    required this.keywords,
    required this.flags,
    required this.isOff,
  });

  /// The term line typed fields compose, read back as it will be stored —
  /// the fields are typed one by one, so the line can mean something else:
  /// a text the marker starts is a heading, a marker inside the text starts
  /// the keywords there, a comma or a marker inside a keyword separates.
  /// Callers check [isHeading] and an empty [text].
  factory VocabularyLine.term(
    String text, {
    List<String> keywords = const [],
  }) => parse(
    VocabularyLine._(
      isHeading: false,
      text: text,
      keywords: keywords,
      flags: const [],
      isOff: false,
    ).format(),
  );

  /// The heading line a label and flags compose, read back as it will be
  /// stored, as [VocabularyLine.term] is: a flag `x, off` is two flags, and
  /// the heading is switched off.
  factory VocabularyLine.heading(
    String label, {
    List<String> flags = const [],
  }) => parse(
    VocabularyLine._(
      isHeading: true,
      text: label,
      keywords: const [],
      flags: flags,
      isOff: false,
    ).format(),
  );

  /// This heading switched on or off, every other flag kept in its order: an
  /// [offFlag] in any letter case is removed, or one appended last. A line
  /// already in that state comes back as it is, so its stored text is not
  /// rewritten; a term has no switch and comes back as it is too.
  VocabularyLine switched({required bool off}) {
    if (!isHeading || isOff == off) return this;
    return VocabularyLine.heading(
      text,
      flags: [...flags.where((flag) => !_isOffFlag(flag)), if (off) offFlag],
    );
  }

  /// Whether [raw] is a heading: the marker starts the trimmed line. Cheap,
  /// for callers that need only the kind.
  static bool isHeadingText(String raw) => raw.trimLeft().startsWith(marker);

  /// Reads one stored line.
  ///
  /// - On a heading, every `;` that directly follows the opening marker
  ///   belongs to it: people extend the marker (`;;;; Chest ;;;;`, `;;; Chest`)
  ///   and mean the heading "Chest", not a label `; Chest` or a flag "Chest".
  /// - The split is the first [marker] after that opening run: left of it,
  ///   trimmed, is the [text]; right of it the tail. A term's text therefore
  ///   never holds the marker, as its start never could.
  /// - A tail is split at commas, and at any later [marker] — a term's text
  ///   cannot hold one, and neither can a keyword — each piece trimmed,
  ///   empties dropped, and duplicates dropped after the first: keywords
  ///   compared folded (`bp, BP` is one keyword), flags by lower case, the
  ///   comparison [isOff] reads them by — folded, `öff` would hide a real
  ///   `off` behind it.
  /// - On a heading the pieces are flags; `off` in any letter case is the one
  ///   known.
  static VocabularyLine parse(String raw) {
    final line = raw.trim();
    final isHeading = line.startsWith(marker);
    var from = isHeading ? marker.length : 0;
    if (isHeading) {
      while (from < line.length && line.codeUnitAt(from) == _semicolon) {
        from++;
      }
    }
    final split = line.indexOf(marker, from);
    final text =
        (split < 0 ? line.substring(from) : line.substring(from, split)).trim();
    if (split < 0) {
      return VocabularyLine._(
        isHeading: isHeading,
        text: text,
        keywords: const [],
        flags: const [],
        isOff: false,
      );
    }

    final pieces = _tail(
      line.substring(split + marker.length),
      flags: isHeading,
    );
    return VocabularyLine._(
      isHeading: isHeading,
      text: text,
      keywords: isHeading ? const [] : pieces,
      flags: isHeading ? pieces : const [],
      isOff: isHeading && pieces.any(_isOffFlag),
    );
  }

  /// The canonical form of this line: `text ;; k1, k2` for a term with
  /// keywords, `;; Label` or `;; Label ;; off` for a heading, flags in their
  /// order. Only an edited line is written this way: a line nobody touched
  /// keeps the text it was stored with, so a save diffs nothing.
  String format() {
    final tail = isHeading ? flags : keywords;
    final head = !isHeading
        ? text
        : text.isEmpty
        ? marker
        : '$marker $text';
    return tail.isEmpty ? head : '$head $marker ${tail.join(', ')}';
  }

  @override
  List<Object?> get props => [isHeading, text, keywords, flags];

  static const int _semicolon = 0x3B;

  static bool _isOffFlag(String flag) => flag.toLowerCase() == offFlag;

  static List<String> _tail(String tail, {required bool flags}) {
    final seen = <String>{};
    final pieces = <String>[];
    for (final part in tail.split(marker)) {
      for (final piece in part.split(',')) {
        final trimmed = piece.trim();
        if (trimmed.isEmpty) continue;
        final key = flags ? trimmed.toLowerCase() : normalizeForSearch(trimmed);
        if (!seen.add(key)) continue;
        pieces.add(trimmed);
      }
    }
    return pieces.isEmpty ? const [] : List.unmodifiable(pieces);
  }
}
