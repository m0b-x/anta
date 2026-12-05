import 'package:equatable/equatable.dart';

import 'vocabulary_line.dart';

/// One line of a [Vocabulary] — either a term the editor inserts when the
/// suggestion is accepted, or a `;;` **section header** that organises the
/// list and names a scope.
///
/// [term] is the stored line, verbatim and never rewritten by reading it;
/// [line] is what it means — its text, its keywords, a heading's flags.
///
/// Headers are ordinary rows rather than a separate table or column: they carry
/// position and identity exactly like terms, so the diff-based save reorders
/// and tombstones them with no special case, and a list round-trips through the
/// editor unchanged. Only the *suggestion* path filters them out — the grammar
/// ([VocabularyLine]) sits beside this model because both the facade
/// (`lib/constants/vocabularies.dart`) and the service need it, and the model
/// is the one file both already import.
class VocabularyItem extends Equatable {
  /// Marks a line as a section header. Two characters, because a single `;`
  /// is plausible inside a real term and a header must never swallow one.
  static const String commentMarker = VocabularyLine.marker;

  static bool isCommentText(String text) => VocabularyLine.isHeadingText(text);

  /// Each item's parsed [line], kept beside it rather than in a field: the
  /// constructor is `const` (lists are built in const literals), which rules
  /// out a `late final`. Read when a list is published, never per keystroke.
  static final Expando<VocabularyLine> _lines = Expando('VocabularyItem.line');

  final String id;
  final String vocabularyId;
  final String term;
  final int sortOrder;

  const VocabularyItem({
    required this.id,
    required this.vocabularyId,
    required this.term,
    required this.sortOrder,
  });

  /// What the stored line means, parsed once per item.
  VocabularyLine get line => _lines[this] ??= VocabularyLine.parse(term);

  /// Whether this line organises the list rather than being suggestible.
  bool get isComment => line.isHeading;

  /// A term's text or a heading's label: the line without its tail.
  String get text => line.text;

  /// A term's search keywords; empty on a heading.
  List<String> get keywords => line.keywords;

  /// Whether this heading's section is switched off.
  bool get isOff => line.isOff;

  /// The header's label — marker and flags stripped — for surfaces that show
  /// the section rather than the raw line.
  String get commentLabel => line.text;

  VocabularyItem copyWith({
    String? id,
    String? vocabularyId,
    String? term,
    int? sortOrder,
  }) {
    return VocabularyItem(
      id: id ?? this.id,
      vocabularyId: vocabularyId ?? this.vocabularyId,
      term: term ?? this.term,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  List<Object?> get props => [id, vocabularyId, term, sortOrder];
}
