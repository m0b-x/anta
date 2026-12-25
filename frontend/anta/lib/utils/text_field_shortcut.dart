import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../models/custom_markdown_shortcut.dart';

/// What a markdown bar's shortcut writes while a plain text field, not the
/// note's editor, has the focus: the shortcut editor's Before and After, and
/// the Generator's texts.
///
/// The note's own path is `ShortcutApplier`, over re_editor's controller; it
/// counts, toggles and rewrites lines. Here a shortcut is only its text.
class TextFieldShortcut {
  TextFieldShortcut._();

  static final RegExp _heading = RegExp(r'^(#{1,6})\s');

  /// [value] after [shortcut], with the caret where typing goes on: inside a
  /// wrap put around nothing, behind anything else.
  ///
  /// A date is [now]'s, unless a selection stands where it would go. A
  /// heading adds a hash to the caret's line and takes them all off after the
  /// sixth. A field without a caret gets [value] itself back.
  static TextEditingValue apply(
    TextEditingValue value,
    CustomMarkdownShortcut shortcut, {
    required DateTime now,
  }) {
    final TextEditingValue(:text, selection: TextSelection(:start, :end)) =
        value;
    if (start < 0 || end < 0) return value;

    final String newText;
    final int newCursor;

    if (shortcut.insertType == 'date') {
      final middle = start != end
          ? text.substring(start, end)
          : DateFormat(shortcut.dateFormat ?? 'yyyy-MM-dd').format(now);
      final wrapped = '${shortcut.beforeText}$middle${shortcut.afterText}';
      newText = text.replaceRange(start, end, wrapped);
      newCursor = start + wrapped.length;
    } else if (shortcut.insertType == 'header') {
      // At the text's start there is nothing before the caret to search.
      final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
      var lineEnd = text.indexOf('\n', lineStart);
      if (lineEnd == -1) lineEnd = text.length;
      final line = text.substring(lineStart, lineEnd);

      final String newLine;
      if (_heading.firstMatch(line) case final match?) {
        final hashes = match.group(1)!;
        final rest = line.substring(match.end);
        newLine = hashes.length >= 6 ? rest : '$hashes# $rest';
      } else {
        newLine = '# $line';
      }

      newText = text.replaceRange(lineStart, lineEnd, newLine);
      newCursor = lineStart + newLine.length;
    } else {
      final before = shortcut.beforeText;
      final after = shortcut.afterText;
      final wrapped = '$before${text.substring(start, end)}$after';
      newText = text.replaceRange(start, end, wrapped);
      newCursor = start != end ? start + wrapped.length : start + before.length;
    }

    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }
}
