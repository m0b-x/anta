import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/config/default_markdown_shortcuts.dart';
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
    DateOffset? dateOffset,
  }) => CustomMarkdownShortcut(
    id: 'x',
    label: 'x',
    iconCodePoint: 0,
    iconFontFamily: 'MaterialIcons',
    beforeText: before,
    afterText: after,
    insertType: insertType,
    dateFormat: dateFormat,
    dateOffset: dateOffset,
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

  test('a date keeps the shortcut\'s offset, by the calendar', () {
    for (final (offset, expected) in const [
      (DateOffset(days: 1), '2026-12-26|'),
      (DateOffset(days: 7), '2027-01-01|'),
      (DateOffset(days: -25), '2026-11-30|'),
      (DateOffset(months: 2, years: -1), '2026-02-25|'),
    ]) {
      final date = shortcut(insertType: 'date', dateOffset: offset);
      expect(applied('|', date), expected);
      expect(applied('|Monday|', date), 'Monday|');
    }
  });

  CustomMarkdownShortcut level(int level) =>
      shortcut(before: '${'#' * level} ', insertType: 'header');

  test('a heading level picked is the level written, and the caret keeps its '
      'place in the text', () {
    for (var picked = 1; picked <= 6; picked++) {
      final hashes = '#' * picked;
      expect(
        applied('one\ntw|o\nthree', level(picked)),
        'one\n$hashes tw|o\nthree',
      );
      expect(applied('|', level(picked)), '$hashes |');
      expect(
        applied('one\n|two', level(picked)),
        'one\n$hashes |two',
        reason: 'at the start of a line',
      );
    }
  });

  test('a level picked on a heading replaces its level, and the one it has '
      'takes the heading off', () {
    for (var from = 1; from <= 6; from++) {
      for (var to = 1; to <= 6; to++) {
        expect(
          applied('a\n${'#' * from} tw|o\nb', level(to)),
          from == to ? 'a\ntw|o\nb' : 'a\n${'#' * to} tw|o\nb',
          reason: '$from to $to',
        );
      }
    }
  });

  test('a heading shortcut that names no level, and the bar\'s own button, '
      'gain a hash with every tap and lose all six with the seventh', () {
    for (final heading in [
      shortcut(insertType: 'header'),
      DefaultMarkdownShortcuts.shortcuts.singleWhere(
        (s) => s.id == 'default_header',
      ),
    ]) {
      var value = at('one\ntw|o\nthree');
      for (var level = 1; level <= 6; level++) {
        value = TextFieldShortcut.apply(value, heading, now: now);
        expect(shown(value), 'one\n${'#' * level} tw|o\nthree');
      }
      value = TextFieldShortcut.apply(value, heading, now: now);
      expect(shown(value), 'one\ntw|o\nthree');
    }
  });

  test('a heading keeps the selection on its words, whichever way it was '
      'made', () {
    const value = TextEditingValue(
      text: 'a\none two',
      selection: TextSelection(baseOffset: 9, extentOffset: 6),
    );
    final heading = TextFieldShortcut.apply(value, level(2), now: now);
    expect(heading.text, 'a\n## one two');
    expect(
      heading.selection,
      const TextSelection(baseOffset: 12, extentOffset: 9),
    );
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
