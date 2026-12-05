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
      expect(VocabularyLine.term('Bench Press').format(), 'Bench Press');
      expect(
        VocabularyLine.term(
          'Bench Press',
          keywords: const ['bp', 'flat bench'],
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

  group('a heading\'s opening run', () {
    // Every `;` directly after the opening marker belongs to it: an extended
    // marker is still the heading its words name.
    const table = <(String, String, List<String>, bool, String)>[
      (';;;; Chest ;;;;', 'Chest', [], false, ';; Chest'),
      (';;; Chest', 'Chest', [], false, ';; Chest'),
      (';;;;OFF;;;;', 'OFF', [], false, ';; OFF'),
      (';;;;;;', '', [], false, ';;'),
      (';;;; off', 'off', [], false, ';; off'),
      (';;;; Chest ;; off', 'Chest', ['off'], true, ';; Chest ;; off'),
      // A space ends the run: the writer's form of a switched-off heading
      // with no label.
      (';; ;; off', '', ['off'], true, ';; ;; off'),
    ];

    for (final (raw, text, flags, isOff, written) in table) {
      test(raw, () {
        final line = VocabularyLine.parse(raw);

        expect(line.isHeading, isTrue);
        expect(line.text, text);
        expect(line.flags, flags);
        expect(line.isOff, isOff);
        expect(line.format(), written);
        expect(VocabularyLine.parse(line.format()), line);
      });
    }

    test('a term line is unaffected', () {
      final line = VocabularyLine.parse('Bench ;;;; bp');

      expect(line.isHeading, isFalse);
      expect(line.text, 'Bench');
      expect(line.keywords, ['bp']);
      expect(line.format(), 'Bench ;; bp');
    });
  });

  group('flags are compared as flags', () {
    test('a flag folding like off does not hide the real one', () {
      final line = VocabularyLine.parse(';; Cardio ;; öff, off');

      expect(line.flags, ['öff', 'off']);
      expect(line.isOff, isTrue);
    });

    test('flags differing only in letter case are one', () {
      final line = VocabularyLine.parse(';; Cardio ;; Off, OFF, off, pinned');

      expect(line.flags, ['Off', 'pinned']);
      expect(line.isOff, isTrue);
    });

    test('keywords are still compared folded', () {
      expect(VocabularyLine.parse('Rest ;; öff, off').keywords, ['öff']);
    });
  });

  group('a line composed from fields reads as it will be stored', () {
    test('a text the marker starts is a heading', () {
      final line = VocabularyLine.term(';; Legs');

      expect(line.isHeading, isTrue);
      expect(line.text, 'Legs');
    });

    test('a marker inside the text starts the keywords there', () {
      final line = VocabularyLine.term('a;;b');

      expect(line.isHeading, isFalse);
      expect(line.text, 'a');
      expect(line.keywords, ['b']);
    });

    test('a comma or a marker inside a keyword separates', () {
      expect(
        VocabularyLine.term('x', keywords: const ['a, b', 'c ;; d']).keywords,
        ['a', 'b', 'c', 'd'],
      );
    });

    test('a flag carrying off switches the heading off', () {
      final line = VocabularyLine.heading('Legs', flags: const ['x, off']);

      expect(line.flags, ['x', 'off']);
      expect(line.isOff, isTrue);
      expect(line.format(), ';; Legs ;; x, off');
    });

    test('the text and the pieces come back trimmed, empties dropped', () {
      final line = VocabularyLine.term(
        '  Squat  ',
        keywords: const [' sq ', ''],
      );

      expect(line.text, 'Squat');
      expect(line.keywords, ['sq']);
      expect(line.format(), 'Squat ;; sq');
    });

    test('an empty text is held as one, so the caller can check it', () {
      final empty = VocabularyLine.term('   ');
      expect(empty.isHeading, isFalse);
      expect(empty.text, isEmpty);

      // Keywords under no text are stored as `;; k`: a heading.
      final headed = VocabularyLine.term('', keywords: const ['k']);
      expect(headed.isHeading, isTrue);
      expect(headed.text, 'k');
    });

    test('a label holding the marker is cut there', () {
      final line = VocabularyLine.heading('Legs ;; off');

      expect(line.text, 'Legs');
      expect(line.isOff, isTrue);
    });
  });

  group('switched', () {
    test('switching off appends the flag last, other flags kept', () {
      final line = VocabularyLine.heading(
        'Cardio',
        flags: const ['pinned', 'blue'],
      ).switched(off: true);

      expect(line.flags, ['pinned', 'blue', 'off']);
      expect(line.isOff, isTrue);
      expect(line.format(), ';; Cardio ;; pinned, blue, off');
    });

    test('switching on removes off in any letter case, the order kept', () {
      final line = VocabularyLine.parse(
        ';; Cardio ;; pinned, OFF, blue',
      ).switched(off: false);

      expect(line.flags, ['pinned', 'blue']);
      expect(line.isOff, isFalse);
      expect(line.text, 'Cardio');
    });

    test('a heading with no label switches too', () {
      final line = VocabularyLine.parse(';;').switched(off: true);

      expect(line.isHeading, isTrue);
      expect(line.format(), ';; ;; off');
      expect(line.switched(off: false).format(), ';;');
    });

    test('a line already in that state, or a term, comes back as it is', () {
      final off = VocabularyLine.parse(';; Cardio ;; OFF, pinned');
      final term = VocabularyLine.parse('Rest ;; off');

      expect(identical(off.switched(off: true), off), isTrue);
      expect(identical(term.switched(off: true), term), isTrue);
    });
  });

  group('every line is a reading', () {
    // Hand-picked awkward lines: for each, what parse reads and what either
    // factory composes from it reads back the same once written.
    const awkward = [
      ';;Legs',
      'Bench;;bp',
      'Squat ;;',
      'Squat ;; ,, ;; ,',
      ';; ;;',
      ';;;;',
      ';;;; off',
      'x ;; a;;b',
      ';; Legs ;; off, OFF',
      '\tBench\tPress ;;\tbp, \tflat\r',
      ';;--- Chest ---',
      ';;;; Chest ;;;;',
      ';;; Chest',
      ';;;;OFF;;;;',
      ';;;;;;',
      ';; ;; off',
      'Bench ;;;; bp',
      'a;;;b',
      'a; ;; b',
      ';; ;Chest',
      ';; Chest; ;; off',
      ';;;x;;;y;;;',
      'x ;; ;b',
      '; Chest',
      ';',
      ',',
      'a,b ;; c',
      'Squat; paused ;; sp',
      '​;; Legs',
      ';; Cardio ;; öff, off',
      'Împins ;; ip, IP, împ',
      'x ;; a, , b ;; c',
      ';; Legs ;; x, off ;; pinned',
      ';;',
      '',
      '   ',
      ' Squat ;; sq',
    ];

    test('parse(line.format()) is the line', () {
      for (final raw in awkward) {
        final lines = [
          VocabularyLine.parse(raw),
          VocabularyLine.term(raw),
          VocabularyLine.heading(raw),
          VocabularyLine.term('x', keywords: [raw]),
          VocabularyLine.heading('x', flags: [raw]),
        ];
        for (final line in lines) {
          expect(VocabularyLine.parse(line.format()), line, reason: raw);
        }
      }
    });
  });

  group('equality', () {
    test('two readings of one meaning are equal', () {
      expect(
        VocabularyLine.parse('  Squat;;sq '),
        VocabularyLine.parse('Squat ;; sq'),
      );
      expect(VocabularyLine.parse(';;;Legs'), VocabularyLine.parse(';; Legs'));
      expect(
        VocabularyLine.term('Squat', keywords: const ['sq']),
        VocabularyLine.parse('Squat ;; sq'),
      );
    });

    test('kind, text, keywords and flags each tell lines apart', () {
      final squat = VocabularyLine.parse('Squat');

      expect(squat, isNot(VocabularyLine.parse(';; Squat')));
      expect(squat, isNot(VocabularyLine.parse('squat')));
      expect(squat, isNot(VocabularyLine.parse('Squat ;; sq')));
      expect(
        VocabularyLine.parse(';; Cardio ;; off'),
        isNot(VocabularyLine.parse(';; Cardio ;; OFF')),
      );
      expect(
        VocabularyLine.parse(';; Cardio ;; off'),
        isNot(VocabularyLine.parse(';; Cardio')),
      );
    });
  });
}
