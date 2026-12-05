import 'package:equatable/equatable.dart';

import 'vocabulary_item.dart';

/// A named list of terms the editor offers as autocomplete.
///
/// Carries its [items] because every surface that shows a vocabulary shows its
/// terms too — the management list needs the count, the editor sheet needs the
/// text, and the suggestion facade flattens them all into one candidate list.
class Vocabulary extends Equatable {
  final String id;
  final String name;
  final bool isEnabled;
  final int sortOrder;

  /// Offered only inside a placeholder or a scope that names this list, never
  /// for a plain query — a list of numbers or people would otherwise crowd
  /// the pills of every query.
  final bool byNameOnly;
  final List<VocabularyItem> items;

  const Vocabulary({
    required this.id,
    required this.name,
    required this.isEnabled,
    required this.sortOrder,
    this.byNameOnly = false,
    this.items = const [],
  });

  /// Every line, section headers included — this is what round-trips through
  /// the editor, so dropping headers here would delete them on the next save.
  List<String> get terms => [for (final item in items) item.term];

  /// The lines that can actually be suggested: no heading, and no line of a
  /// switched-off section — it runs from its heading to the next one.
  Iterable<VocabularyItem> get suggestibleItems sync* {
    var off = false;
    for (final item in items) {
      if (item.isComment) {
        off = item.isOff;
      } else if (!off) {
        yield item;
      }
    }
  }

  /// What every surface means by "how many terms" — headers are structure, not
  /// content, so a list of ten exercises under three headings is still ten. A
  /// switched-off section's terms still count: they are in the list, only not
  /// offered.
  int get termCount => items.where((item) => !item.isComment).length;

  Vocabulary copyWith({
    String? id,
    String? name,
    bool? isEnabled,
    int? sortOrder,
    bool? byNameOnly,
    List<VocabularyItem>? items,
  }) {
    return Vocabulary(
      id: id ?? this.id,
      name: name ?? this.name,
      isEnabled: isEnabled ?? this.isEnabled,
      sortOrder: sortOrder ?? this.sortOrder,
      byNameOnly: byNameOnly ?? this.byNameOnly,
      items: items ?? this.items,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    isEnabled,
    sortOrder,
    byNameOnly,
    items,
  ];
}
