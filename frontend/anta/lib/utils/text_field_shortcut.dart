import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:re_editor/re_editor.dart';

import '../controllers/shortcut_applier.dart';
import '../models/custom_markdown_shortcut.dart';

/// What a markdown bar's shortcut writes while a plain text field, not the
/// note's editor, has the focus: the shortcut editor's Before and After, and
/// the Generator's texts.
///
/// The note's own path is `ShortcutApplier`, over re_editor's controller; it
/// counts, repeats and toggles. Here a shortcut is only its text, but for a
/// heading, which is the note's own edit.
class TextFieldShortcut {
  TextFieldShortcut._();

  /// [value] after [shortcut], with the caret where typing goes on: inside a
  /// wrap put around nothing, behind anything else.
  ///
  /// A date is [now]'s, moved by the shortcut's own offset, unless a
  /// selection stands where it would go. A heading rewrites the caret's line
  /// and leaves the selection on its text ([ShortcutApplier.applyRewrite]). A
  /// field without a caret gets [value] itself back.
  static TextEditingValue apply(
    TextEditingValue value,
    CustomMarkdownShortcut shortcut, {
    required DateTime now,
  }) {
    final TextEditingValue(:text, selection: TextSelection(:start, :end)) =
        value;
    if (start < 0 || end < 0) return value;
    if (shortcut.insertType == 'header') return _withHeading(value, shortcut);

    final String newText;
    final int newCursor;

    if (shortcut.insertType == 'date') {
      final middle = start != end
          ? text.substring(start, end)
          : DateFormat(
              shortcut.dateFormat ?? ShortcutApplier.fallbackDateFormat,
            ).format(_dateOf(shortcut, now));
      final wrapped = '${shortcut.beforeText}$middle${shortcut.afterText}';
      newText = text.replaceRange(start, end, wrapped);
      newCursor = start + wrapped.length;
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

  /// By calendar fields, as the note's Date button counts: a day is not
  /// always 24 hours long.
  static DateTime _dateOf(CustomMarkdownShortcut shortcut, DateTime now) {
    final offset = shortcut.dateOffset;
    if (offset == null) return now;
    return DateTime(
      now.year + offset.years,
      now.month + offset.months,
      now.day + offset.days,
    );
  }

  /// Runs the note's heading edit on a copy of the field's text, so a level
  /// picked here writes, moves or removes the heading it would there: what
  /// counts as a heading is read in one place.
  static TextEditingValue _withHeading(
    TextEditingValue value,
    CustomMarkdownShortcut shortcut,
  ) {
    CodeLinePosition positionOf(int offset) {
      final before = value.text.substring(0, offset).textLines;
      return CodeLinePosition(
        index: before.length - 1,
        offset: before.last.length,
      );
    }

    final base = positionOf(value.selection.baseOffset);
    final extent = positionOf(value.selection.extentOffset);
    final editor = CodeLineEditingController.fromText(value.text);
    try {
      editor.selection = CodeLineSelection(
        baseIndex: base.index,
        baseOffset: base.offset,
        extentIndex: extent.index,
        extentOffset: extent.offset,
      );
      ShortcutApplier.applyRewrite(editor, shortcut);
      final text = editor.text;
      final lines = text.textLines;
      int offsetOf(int index, int column) =>
          lines.take(index).fold(0, (sum, line) => sum + line.length + 1) +
          column;
      final CodeLineSelection(
        :baseIndex,
        :baseOffset,
        :extentIndex,
        :extentOffset,
      ) = editor.selection;
      return TextEditingValue(
        text: text,
        selection: TextSelection(
          baseOffset: offsetOf(baseIndex, baseOffset),
          extentOffset: offsetOf(extentIndex, extentOffset),
        ),
      );
    } finally {
      editor.dispose();
    }
  }
}
