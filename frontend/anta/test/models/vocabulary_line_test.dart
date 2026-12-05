import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/vocabulary_line.dart';

/// The line grammar (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.2):
/// what one stored line of a list means. Every surface reads a line through
/// [VocabularyLine.parse], so each row of the record's table is pinned here.
void main() {
  group('the record\'s table', () {
    test('a plain line is a term', () {
      final line = VocabularyLine.parse('Bench Press');

      expect(line.isHeading, isFalse);
      expect(line.text, 'Bench Press');
      expect(line.keywords, isEmpty);
      expect(line.flags, isEmpty);
      expect(line.isOff, isFalse);
    });

    test('a tail on a term is its keywords', () {
      final line = VocabularyLine.parse('Bench Press ;; bp, flat bench');

      expect(line.isHeading, isFalse);
      expect(line.text, 'Bench Press');
      expect(line.keywords, ['bp', 'flat bench']);
      expect(line.flags, isEmpty);
    });

    test('a line the marker starts is a heading', () {
      final line = VocabularyLine.parse(';; Chest');

      expect(line.isHeading, isTrue);
      expect(line.text, 'Chest');
      expect(line.keywords, isEmpty);
      expect(line.isOff, isFalse);
    });

    test('a heading flagged off switches its section off', () {
      final line = VocabularyLine.parse(';; Cardio ;; off');

      expect(line.isHeading, isTrue);
      expect(line.text, 'Cardio');
      expect(line.flags, ['off']);
      expect(line.isOff, isTrue);
    });
  });

  group('the edges', () {
    test('an empty tail is no keyword', () {
      final line = VocabularyLine.parse('Bench Press ;;');

      expect(line.text, 'Bench Press');
      expect(line.keywords, isEmpty);
    });

    test('the marker alone is a heading without a label', () {
      final line = VocabularyLine.parse(';;');

      expect(line.isHeading, isTrue);
      expect(line.text, '');
      expect(line.flags, isEmpty);
      expect(line.isOff, isFalse);
    });

    test('leading and trailing spaces are not part of anything', () {
      final term = VocabularyLine.parse('   Squat  ;;  sq ,  back squat  ');
      expect(term.text, 'Squat');
      expect(term.keywords, ['sq', 'back squat']);

      final heading = VocabularyLine.parse('\t  ;;   Legs   ');
      expect(heading.isHeading, isTrue);
      expect(heading.text, 'Legs');
    });

    test('a second marker inside a tail separates like a comma', () {
      final term = VocabularyLine.parse('Bench Press ;; bp ;; flat bench');
      expect(term.text, 'Bench Press');
      expect(term.keywords, ['bp', 'flat bench']);

      final heading = VocabularyLine.parse(';; Cardio ;; later ;; off');
      expect(heading.flags, ['later', 'off']);
      expect(heading.isOff, isTrue);
    });

    test('empty and folded-duplicate pieces are dropped', () {
      final line = VocabularyLine.parse('Împins ;; ip, , IP, împ, imp');

      expect(line.keywords, ['ip', 'împ']);
    });

    test('a flag the grammar does not know is kept and ignored', () {
      final line = VocabularyLine.parse(';; Chest ;; pinned, blue');

      expect(line.flags, ['pinned', 'blue']);
      expect(line.isOff, isFalse);
    });

    test('off is read in any letter case', () {
      expect(VocabularyLine.parse(';; Cardio ;; OFF').isOff, isTrue);
      expect(VocabularyLine.parse(';; Cardio ;; Off, pinned').isOff, isTrue);
      expect(VocabularyLine.parse(';; Cardio ;; offline').isOff, isFalse);
    });

    test('off on a term is a keyword, not a flag', () {
      final line = VocabularyLine.parse('Rest ;; off');

      expect(line.isHeading, isFalse);
      expect(line.keywords, ['off']);
      expect(line.isOff, isFalse);
    });

    test('a single semicolon stays in the text', () {
      final line = VocabularyLine.parse('Squat; paused ;; sp');

      expect(line.text, 'Squat; paused');
      expect(line.keywords, ['sp']);
    });

    test('isHeadingText reads only the start of the line', () {
      expect(VocabularyLine.isHeadingText('  ;; Chest'), isTrue);
      expect(VocabularyLine.isHeadingText('Squat ;; heavy'), isFalse);
      expect(VocabularyLine.isHeadingText(''), isFalse);
    });
  });

  group('the canonical writer', () {
    test('writes each kind of line', () {
      expect(const VocabularyLine.term('Bench Press').format(), 'Bench Press');
      expect(
        const VocabularyLine.term(
          'Bench Press',
          keywords: ['bp', 'flat bench'],
        ).format(),
        'Bench Press ;; bp, flat bench',
      );
      expect(VocabularyLine.heading('Chest').format(), ';; Chest');
      expect(
        VocabularyLine.heading('Cardio', flags: const ['off']).format(),
        ';; Cardio ;; off',
      );
      expect(
        VocabularyLine.heading('Cardio', flags: const ['off']).isOff,
        isTrue,
      );
    });

    test('keeps unknown flags in their order', () {
      expect(
        VocabularyLine.parse(';;Chest;;pinned,OFF ,blue').format(),
        ';; Chest ;; pinned, OFF, blue',
      );
    });

    test('a parsed line written and read again means the same', () {
      const lines = [
        'Bench Press',
        'Bench Press ;; bp, flat bench',
        '  Squat;;sq,,SQ ',
        ';; Chest',
        ';;Cardio;;off',
        ';; Cardio ;; later ;; OFF',
        ';;',
        ';; ;; off',
        'Bench Press ;;',
      ];
      for (final raw in lines) {
        final once = VocabularyLine.parse(raw);
        final written = once.format();
        final twice = VocabularyLine.parse(written);

        expect(twice.isHeading, once.isHeading, reason: raw);
        expect(twice.text, once.text, reason: raw);
        expect(twice.keywords, once.keywords, reason: raw);
        expect(twice.flags, once.flags, reason: raw);
        expect(twice.isOff, once.isOff, reason: raw);
        expect(twice.format(), written, reason: raw);
      }
    });
  });
}
