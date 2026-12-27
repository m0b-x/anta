import 'dart:math' as math;

import 'package:flutter/widgets.dart' show CharacterRange, TextRange, immutable;

import '../constants/search_constants.dart';
import '../services/folder_search_service.dart';

/// A text with the places in it that a row marks, first to last.
@immutable
class MarkedText {
  const MarkedText(this.text, [this.marks = const []]);

  final String text;
  final List<TextRange> marks;

  static const String _cut = '…';

  /// From [lead] characters before [at] on, or what is there would be past the
  /// end of the one line it is shown on; whole where it has no more before it.
  MarkedText cutBefore(int at, {int lead = SearchConstants.searchHitLead}) {
    if (at <= lead) return this;
    // Not in the middle of a character, nor with the space before a word.
    var from =
        text.length - CharacterRange.at(text, at - lead).stringAfterLength;
    while (from < at && text[from] == ' ') {
      from++;
    }
    final moved = _cut.length - from;
    return MarkedText('$_cut${text.substring(from)}', [
      for (final mark in marks)
        if (mark.end > from)
          TextRange(
            start: math.max(mark.start, from) + moved,
            end: mark.end + moved,
          ),
    ]);
  }
}

/// Where what a query looks for stands in the title and in the text of a note
/// it found, for the note's row to say why it is there.
///
/// By the rules the note was found by ([QuickQuery]), each word for itself:
/// the [SearchMatch]es of the service are of the query as it was typed, which
/// words that stand apart have none of.
class SearchMarks {
  /// [isFull] for what the full search found, which takes a tag as a whole.
  SearchMarks(String query, {required bool isFull})
    : _query = QuickQuery.parse(query),
      _wholeTags = isFull;

  final QuickQuery _query;
  final bool _wholeTags;

  static final RegExp _lineBreak = RegExp(r'[\r\n\t]');

  List<QueryPlace> _placesIn(String text) =>
      _query.placesIn(text, wholeTags: _wholeTags);

  Set<String> _termsIn(String text) => {
    for (final place in _placesIn(text)) place.term,
  };

  /// [text] with all in it that is looked for: whole characters, and one mark
  /// for words that have nothing but spaces between them.
  MarkedText mark(String text) {
    final marks = <TextRange>[];
    for (final place in _placesIn(text)) {
      final characters = CharacterRange.at(text, place.start, place.end);
      final start = characters.stringBeforeLength;
      final end = text.length - characters.stringAfterLength;
      final last = marks.lastOrNull;
      if (last != null &&
          (start <= last.end ||
              text.substring(last.end, start).trim().isEmpty)) {
        marks.last = TextRange(start: last.start, end: math.max(last.end, end));
      } else {
        marks.add(TextRange(start: start, end: end));
      }
    }
    return MarkedText(text, marks);
  }

  /// Whether the row of [hit] can show all that was looked for by what the
  /// answer has of its note. The rest is somewhere in the text.
  bool isTold(SearchResult hit) =>
      _placeOf(hit.matches) != null ||
      {
            ..._termsIn(hit.metadata.title),
            ..._termsIn(hit.metadata.preview),
          }.length ==
          _query.words.length + _query.tags.length;

  /// What the row of [hit] shows of its text: the piece that says most of why
  /// it is there, or how the text begins where the title alone says it.
  MarkedText excerptOf(SearchResult hit) {
    final note = hit.metadata;
    final place =
        _placeOf(hit.matches) ?? placeIn(note.preview, title: note.title);
    if (place == null) {
      return MarkedText(
        note.preview
            .split('\n')
            .map((line) => line.trim())
            .firstWhere((line) => line.isNotEmpty, orElse: () => ''),
      );
    }
    // One for one, for the offsets to stay true.
    final text = place.text.replaceAll(_lineBreak, ' ');
    // The first half of a character cut in two has a whole span drawn as the
    // sign for none.
    final endsInHalf = (text.codeUnitAt(text.length - 1) & 0xFC00) == 0xD800;
    return mark(
      endsInHalf ? text.substring(0, text.length - 1) : text,
    ).cutBefore(place.startIndex);
  }

  /// The first of the service's [matches] in a text that is marked: it meets
  /// two letters in the middle of a word as well, which finds nothing.
  SearchMatch? _placeOf(List<SearchMatch> matches) {
    for (final match in matches) {
      if (match.type != SearchMatchType.content) continue;
      final isMarked = _placesIn(match.text).any(
        (place) => place.start < match.endIndex && place.end > match.startIndex,
      );
      if (isMarked) return match;
    }
    return null;
  }

  /// The place in [text] that has the most of what [title] has not, then the
  /// most of all that is looked for, then its words the nearest to one another;
  /// the first of them. Null where nothing of it is there.
  SearchMatch? placeIn(String text, {required String title}) {
    final places = _placesIn(text);
    if (places.isEmpty) return null;
    final told = _termsIn(title);
    _Stretch? best;
    for (final (index, first) in places.indexed) {
      final terms = <String>{};
      var end = first.end;
      for (final place in places.skip(index)) {
        if (place.start - first.start > SearchConstants.searchHitReach) break;
        if (terms.add(place.term)) end = math.max(end, place.end);
      }
      final stretch = (
        untold: terms.difference(told).length,
        all: terms.length,
        start: first.start,
        end: end,
      );
      if (best == null || _saysMore(stretch, best)) best = stretch;
    }
    final from = math.max(0, best!.start - 2 * SearchConstants.searchHitLead);
    final to = math.min(text.length, best.end + SearchConstants.searchHitReach);
    return SearchMatch(
      text: text.substring(from, to),
      startIndex: best.start - from,
      endIndex: best.end - from,
      type: SearchMatchType.content,
    );
  }

  static bool _saysMore(_Stretch one, _Stretch other) {
    if (one.untold != other.untold) return one.untold > other.untold;
    if (one.all != other.all) return one.all > other.all;
    return one.all > 1 && one.end - one.start < other.end - other.start;
  }
}

typedef _Stretch = ({int untold, int all, int start, int end});
