import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/utils/text_field_shortcut.dart';

/// What a bar's shortcut writes into a plain text field. In the texts below
/// `|` is the caret, or two of them the ends of a selection.
void main() {
  CustomMarkdownShortcut shortcut({
    String before = '',
    String after = '',
    String insertType = 'wrap',
    String? dateFormat,
  }) => CustomMarkdownShortcut(
    id: 'x',
    label: 'x',
    iconCodePoint: 0,
    iconFontFamily: 'MaterialIcons',
    beforeText: before,
    afterText: after,
    insertType: insertType,
    dateFormat: dateFormat,
  );

  TextEditingValue at(String marked) {
    final parts = marked.split('|');
    return TextEditingValue(
      text: parts.join(),
      selection: TextSelection(
        baseOffset: parts.first.length,
        extentOffset:
            parts.first.length + (parts.length == 3 ? parts[1].length : 0),
      ),
    );
  }

  String shown(TextEditingValue value) {
    expect(value.selection.isCollapsed, isTrue);
    final caret = value.selection.baseOffset;
    return value.text.replaceRange(caret, caret, '|');
  }

  final now = DateTime(2026, 12, 25);
  String applied(String marked, CustomMarkdownShortcut shortcut) =>
      shown(TextFieldShortcut.apply(at(marked), shortcut, now: now));

  final bold = shortcut(before: '**', after: '**');

  test('a wrap takes the caret inside, or stands around the selection with '
      'the caret behind it', () {
    expect(applied('a | b', bold), 'a **|** b');
    expect(applied('a |bc| d', bold), 'a **bc**| d');
    expect(applied('|', bold), '**|**');
    expect(applied('one\n|two|', bold), 'one\n**two**|');
  });

  test('a selection made backwards is wrapped the same', () {
    final value = TextFieldShortcut.apply(
      const TextEditingValue(
        text: 'a bc',
        selection: TextSelection(baseOffset: 4, extentOffset: 2),
      ),
      bold,
      now: now,
    );
    expect(shown(value), 'a **bc**|');
  });

  test('a marker goes in at the caret, not at the start of the line', () {
    final task = shortcut(before: '- [ ] ', insertType: 'linePrefix');
    expect(applied('set|', task), 'set- [ ] |');
  });

  test('a date is the day given, in the shortcut\'s own format, and gives way '
      'to a selection', () {
    final date = shortcut(before: '(', after: ')', insertType: 'date');
    expect(applied('on |', date), 'on (2026-12-25)|');
    expect(applied('on |Monday|', date), 'on (Monday)|');
    expect(
      applied('|', shortcut(insertType: 'date', dateFormat: 'd MMM')),
      '25 Dec|',
    );
  });

  test('a heading gains a hash with every tap and loses all six with the '
      'seventh', () {
    final heading = shortcut(before: '# ', insertType: 'header');
    var value = at('one\ntw|o\nthree');
    for (var level = 1; level <= 6; level++) {
      value = TextFieldShortcut.apply(value, heading, now: now);
      expect(shown(value), 'one\n${'#' * level} two|\nthree');
    }
    value = TextFieldShortcut.apply(value, heading, now: now);
    expect(shown(value), 'one\ntwo|\nthree');
  });

  test('a heading on the first line, wherever the caret is on it', () {
    final heading = shortcut(before: '# ', insertType: 'header');
    expect(applied('|', heading), '# |');
    expect(applied('|one\ntwo', heading), '# one|\ntwo');
    expect(applied('one\n|two', heading), 'one\n# two|');
  });

  test('a field without a caret is left as it is', () {
    const value = TextEditingValue(text: 'a');
    for (final type in ['wrap', 'date', 'header']) {
      expect(
        TextFieldShortcut.apply(
          value,
          shortcut(before: 'x', insertType: type),
          now: now,
        ),
        same(value),
      );
    }
  });
}
