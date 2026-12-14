import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_dates.dart';

/// A date in a note is the owner's own hand: every spelling the app can write
/// must read back as the same day, and nothing that merely looks like one —
/// an address, a version, a rep scheme — may become a point on a chart.
void main() {
  setUpAll(initializeDateFormatting);

  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  NoteChartDateFormat? compiled(String? format) =>
      format == null ? null : NoteChartDateFormat.compile(format).format!;

  /// [line]'s dates under [format], or under "Any date" without one.
  List<NoteChartDate> datesIn(String line, {String? format}) =>
      NoteChartDates.findIn(
        NoteChartDates.fold(line),
        format: compiled(format),
      );

  /// The one date [line] holds; fails when it holds none or several.
  int? onlyDate(String line, {String? format}) {
    final found = datesIn(line, format: format);
    expect(found, hasLength(1), reason: line);
    return found.single.day;
  }

  /// The day every line of [note] carries, the state driven line by line as
  /// the reader drives it; every line is one the reader reads.
  List<int?> lineDays(String note, {String? format}) {
    final state = NoteChartDateState();
    final days = <int?>[];
    for (final line in note.split('\n')) {
      final folded = NoteChartDates.fold(line);
      days.add(
        state.lineDay(
          folded,
          NoteChartDates.findIn(folded, format: compiled(format)),
          reads: true,
        ),
      );
    }
    return days;
  }

  /// The app's own twelve formats (`shortcut_editor_page.dart`), and the
  /// three of them that write a weekday in front of the date.
  const formats = [
    'MMMM d, yyyy',
    'MMM d, yyyy',
    'd MMMM yyyy',
    'd MMM yyyy',
    'yyyy-MM-dd',
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'dd.MM.yyyy',
    'EEEE d MMMM yyyy',
    'EEEE, MMMM d, yyyy',
    'EEE, MMM d, yyyy',
    'd/M/yy',
  ];
  const weekdayFormats = [
    'EEEE d MMMM yyyy',
    'EEEE, MMMM d, yyyy',
    'EEE, MMM d, yyyy',
  ];
  const locales = ['en', 'de', 'ro'];

  group('a date in the text', () {
    test("the app's twelve formats read back in all three languages", () {
      // The 13th, so every format is unambiguous: `dd/MM/yyyy` and
      // `MM/dd/yyyy` are one text with two readings on a day under the 13th,
      // which is what L's one-order-per-chart rule is for.
      final subject = DateTime.utc(2026, 12, 13);
      for (final locale in locales) {
        for (final format in formats) {
          final written = DateFormat(format, locale).format(subject);
          if (format == 'd/M/yy') {
            // A two-digit year is a date only where it opens its line (§11,
            // BU): mid-line `13/12/26` is more often sets and reps.
            expect(
              datesIn('log $written weight 92.5kg'),
              isEmpty,
              reason: '$locale $format wrote "$written"',
            );
          } else {
            expect(
              onlyDate('log $written weight 92.5kg'),
              dayOf(2026, 12, 13),
              reason: '$locale $format wrote "$written"',
            );
          }
          // And on a line of its own it opens the block, so the values
          // written under it are dated: the case `EEE, MMM d, yyyy` lost in
          // German and Romanian, whose weekday carries a `.` and a `,`.
          expect(lineDays('$written\n92.5kg'), [
            dayOf(2026, 12, 13),
            dayOf(2026, 12, 13),
          ], reason: '$locale $format wrote "$written"');
        }
      }
    });

    test('a weekday in front of the date, all seven and all three', () {
      // 7 to 13 December 2026 is Monday to Sunday: the short names are
      // `Mon`…`Sun`, `Mo.`…`So.` and `lun.`…`dum.`, and only a loop over
      // every one of them reaches the German and Romanian spellings.
      for (var day = 7; day <= 13; day++) {
        final subject = DateTime.utc(2026, 12, day);
        for (final locale in locales) {
          for (final format in weekdayFormats) {
            final written = DateFormat(format, locale).format(subject);
            expect(lineDays('$written\n92.5kg'), [
              dayOf(2026, 12, day),
              dayOf(2026, 12, day),
            ], reason: '$locale $format wrote "$written"');
          }
        }
      }
    });

    test('the fold can change a line length, and the spans are its own', () {
      // `ß` folds to two characters, so the date starts one later on the
      // folded line than on the raw one.
      const line = 'Straße 13.12.2026 92.5kg';
      final folded = NoteChartDates.fold(line);
      expect(folded, 'strasse 13.12.2026 92.5kg');
      final found = datesIn(line).single;
      expect(found.day, dayOf(2026, 12, 13));
      expect(found.start, folded.indexOf('13.12.2026'));
      expect(line.indexOf('13.12.2026'), isNot(found.start));
    });

    test('the scan cut never leaves half a number behind', () {
      const limit = ChartMetrics.lineScanMaxChars;
      expect(
        datesIn('${'a' * limit} 13.12.2026'),
        isEmpty,
        reason: 'a date past the cut is not read',
      );
      expect(
        NoteChartDates.fold('${'a' * (limit - 2)}92.5kg'),
        'a' * (limit - 2),
        reason: 'a cut inside `92.5` would read as a value of 92',
      );
      expect(
        NoteChartDates.fold('${'a' * (limit - 4)}92.5bbbb'),
        '${'a' * (limit - 4)}92.5',
        reason: 'a number that ends before the cut is kept whole',
      );
      expect(NoteChartDates.fold('92.5kg'), '92.5kg');
    });

    test('a named month typed by hand', () {
      for (final line in [
        '13. Dezember 2026',
        '13 Dezember 2026',
        '13 Dez. 2026',
        '13 März 2026 and 13 Dezember 2026',
        'Dec 13, 2026',
        'decembrie 13 2026',
        '13 decembrie 2026',
      ]) {
        expect(datesIn(line).last.day, dayOf(2026, 12, 13), reason: line);
      }
      expect(onlyDate('13 März 2026'), dayOf(2026, 3, 13));
    });

    test('what is not a date', () {
      for (final line in [
        '192.168.1.10',
        'v1.2.2026',
        'squat 10-10-10',
        '31.02.2026',
        '29.02.2026',
        '13.12.1969',
        '13.12.2101',
        'x13.12.2026',
        '13.12.2026x',
        '13.12.20261',
        '5.13.12.2026',
        '13.12.2026.5',
        '13-12-26',
        'weight 13.12.26',
        '13 Dezember 26',
        '13.12',
        'bench 3x10',
      ]) {
        expect(datesIn(line), isEmpty, reason: line);
      }
    });

    test('the years at the edge of the range read', () {
      expect(onlyDate('13.12.1970'), dayOf(1970, 12, 13));
      expect(onlyDate('13.12.2100'), dayOf(2100, 12, 13));
      expect(onlyDate('29.02.2024'), dayOf(2024, 2, 29), reason: 'a leap day');
      expect(onlyDate('13/12/70'), dayOf(2070, 12, 13), reason: 'yy is 20yy');
    });

    test('a year-first date may be followed by a time', () {
      expect(onlyDate('2026-12-13T08:30 weighed 92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('2026/12/13'), dayOf(2026, 12, 13));
      expect(onlyDate('2026.12.13'), dayOf(2026, 12, 13));
    });

    test('"Any date" reads day first; month first is a format of its own, '
        'which reads only itself (§11, BR and BS)', () {
      expect(onlyDate('03/04/2026'), dayOf(2026, 4, 3));
      expect(onlyDate('03/04/2026', format: 'MM/dd/yyyy'), dayOf(2026, 3, 4));
      expect(onlyDate('03-04-2026'), dayOf(2026, 4, 3));
      expect(onlyDate('03.04.2026'), dayOf(2026, 4, 3));
      expect(onlyDate('03/04/26'), dayOf(2026, 4, 3));
      // What `monthFirst: true` read before §11 and the format no longer
      // does: a dashed, a dotted and a two-digit-year date are not written
      // `MM/dd/yyyy`.
      for (final line in ['03-04-2026', '03.04.2026', '03/04/26']) {
        expect(datesIn(line, format: 'MM/dd/yyyy'), isEmpty, reason: line);
      }
    });

    test('under "Any date" a reading that is no real day gives way to the '
        'other, and under a format nothing is swapped', () {
      expect(onlyDate('12/13/2026'), dayOf(2026, 12, 13));
      expect(datesIn('13/12/2026', format: 'MM/dd/yyyy'), isEmpty);
      expect(datesIn('12/13/2026', format: 'dd/MM/yyyy'), isEmpty);
    });

    test('a two-digit year opens a line, a heading or a list item (§11, '
        'BU)', () {
      expect(onlyDate('13.12.26 92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('- 13/12/26 92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('> - [x] 13.12.26 :92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('- Sun, 13.12.26 92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('## 13.12.26'), dayOf(2026, 12, 13));
      expect(onlyDate('### So. 13/12/26'), dayOf(2026, 12, 13));
      expect(lineDays('13.12.26\n92.5kg'), [
        dayOf(2026, 12, 13),
        dayOf(2026, 12, 13),
      ], reason: 'and it opens the block, as any opening date does');
    });

    test('mid-line a two-digit year is no date under "Any date", and is one '
        'under a format that writes it', () {
      expect(datesIn('weight 13.12.26 92.5kg'), isEmpty);
      expect(datesIn('- curls 3/12/20 kg 20'), isEmpty);
      expect(datesIn('## Week of 13.12.26'), isEmpty);
      expect(
        onlyDate('weight 13.12.26 92.5kg', format: 'dd.MM.yy'),
        dayOf(2026, 12, 13),
      );
      expect(
        onlyDate('- curls 3/12/20 kg 20', format: 'd/M/yy'),
        dayOf(2020, 12, 3),
        reason: 'the format is the person saying so',
      );
    });

    test('a date opens its line also behind a bold marker or a table pipe, '
        'and behind a quoted heading', () {
      expect(
        lineDays('''
## 12.12.2026
| 13.12.26 | 92.5 kg |
**13.12.26** 92.5 kg
__13.12.26__ 92.5 kg
*13.12.26* 92.5 kg'''),
        [
          dayOf(2026, 12, 12),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
        ],
      );
      expect(onlyDate('> ## 13.12.26'), dayOf(2026, 12, 13));
      expect(onlyDate('- **13.12.26** 92.5 kg'), dayOf(2026, 12, 13));
      expect(
        lineDays('''
- **13.12.2026**
  92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
        reason: 'a bold date opens its block',
      );
      expect(
        lineDays('''
| 13.12.2026 | squat |
| 92.5 kg |'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
      expect(datesIn('weight **13.12.26** 92.5kg'), isEmpty);
      expect(datesIn('| weight | 13.12.26 |'), isEmpty);
    });

    test('under "Any date" a dotted two-digit year takes two digits for the '
        'day and for the month', () {
      expect(onlyDate('13.12.26 92.5kg'), dayOf(2026, 12, 13));
      expect(onlyDate('03.04.26 92.5kg'), dayOf(2026, 4, 3));
      expect(datesIn('3.10.60 bench 60kg'), isEmpty);
      expect(datesIn('- 3.4.26 bench 60kg'), isEmpty);
      expect(datesIn('13.4.26 bench 60kg'), isEmpty);
      expect(
        onlyDate('3/4/26 92.5kg'),
        dayOf(2026, 4, 3),
        reason: "the slash form is the app's own d/M/yy",
      );
      expect(
        onlyDate('3.4.26 92.5kg', format: 'dd.MM.yy'),
        dayOf(2026, 4, 3),
        reason: 'the format reads as generously as before',
      );
      expect(
        lineDays('''
## 13.12.2026
- 3.10.60 bench 60kg
- 80kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
      expect(
        onlyDate('10.10.10 squat 100kg'),
        dayOf(2010, 10, 10),
        reason:
            'accepted: two digits each way is how a date is written, and a '
            'rep scheme written with dots that opens its line reads as one',
      );
    });

    test('sets under a dated heading keep the heading\'s day (§11, BU)', () {
      expect(
        lineDays('''
## 13.12.2026
curls 3/12/20 kg 20'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
    });

    test('under a format only its matches are dates, anywhere on the line '
        '(§11, BS)', () {
      final found = datesIn(
        '2026-12-13 weighed 13.12.2026 then 14.12.2026',
        format: 'dd.MM.yyyy',
      );
      expect(found.map((date) => date.day), [
        dayOf(2026, 12, 13),
        dayOf(2026, 12, 14),
      ]);
      expect(found.first.start, '2026-12-13 weighed '.length);
      expect(datesIn('13 December 2026', format: 'dd.MM.yyyy'), isEmpty);
      expect(datesIn('13.12.2026', format: 'yyyy-MM-dd'), isEmpty);
    });

    test('a format keeps the edges rule', () {
      for (final (line, format) in [
        ('v1.2.2026', 'd.M.yyyy'),
        ('192.168.1.10', 'd.M.yy'),
        ('x13.12.2026', 'dd.MM.yyyy'),
        ('13.12.2026x', 'dd.MM.yyyy'),
        ('13.12.2026.5', 'dd.MM.yyyy'),
        ('5.13.12.2026', 'dd.MM.yyyy'),
        ('13.12.20261', 'dd.MM.yyyy'),
        ('squat 10-10-10-10', 'dd-MM-yy'),
        ('13-12-2026', 'dd-MM-yy'),
      ]) {
        expect(datesIn(line, format: format), isEmpty, reason: '$format $line');
      }
      expect(
        onlyDate('squat 10-10-10', format: 'dd-MM-yy'),
        dayOf(2010, 10, 10),
        reason: 'a format the scheme fits reads it: the chart said so',
      );
      expect(
        onlyDate('2026-12-13T08:30 weighed 92.5kg', format: 'yyyy-MM-dd'),
        dayOf(2026, 12, 13),
        reason: 'a year-first format may be followed by a time',
      );
      expect(
        datesIn('13.12.2026T08:30', format: 'dd.MM.yyyy'),
        isEmpty,
        reason: 'a day-first one may not',
      );
    });

    test('a date inside a URL is judged by the edges rule alone', () {
      // A path segment's `/` is no separator-and-digit when a letter stands
      // before it, so the date reads; after a year segment it does not.
      expect(
        onlyDate(
          'see https://example.com/log/13.12.2026/ 92.5kg',
          format: 'dd.MM.yyyy',
        ),
        dayOf(2026, 12, 13),
      );
      expect(
        datesIn('https://example.com/2026/13.12.2026', format: 'dd.MM.yyyy'),
        isEmpty,
      );
      expect(
        datesIn('https://example.com/?d=13.12.2026', format: 'dd.MM.yyyy'),
        hasLength(1),
        reason: '`=` is no letter, digit or separator',
      );
    });

    test('every date on a line is found, left to right', () {
      final found = datesIn('13.12.2026 92.5kg (06.12.2026: 93.1kg)');
      expect(found.map((date) => date.day), [
        dayOf(2026, 12, 13),
        dayOf(2026, 12, 6),
      ]);
      expect(found.first.start, 0);
      expect(found.first.end, 10);
    });
  });

  group('which date a line has', () {
    test('a heading sets the slot of its level and clears the deeper ones', () {
      expect(
        lineDays('''
## 13.12.2026
### Squat
- [x] 92.5kg
## Notes
- 93kg'''),
        [
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
          null,
          null,
        ],
      );
    });

    test('a deeper heading with a date wins while it is in force', () {
      expect(
        lineDays('''
# 13.12.2026
## 14.12.2026
92.5kg
## Notes
93kg'''),
        [
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 14),
          dayOf(2026, 12, 14),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
        ],
      );
    });

    test('a block date ends at the next blank line (V)', () {
      expect(
        lineDays('''
- [x] 13.12.2026 :92.5kg
  - 93.0kg

Scale: accuracy 0.1kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13), null, null],
      );
    });

    test('a block date ends at the next dated line and the next heading', () {
      expect(
        lineDays('''
- 13.12.2026
  92.5kg
- 14.12.2026
  93.0kg
## Notes
93.5kg'''),
        [
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 13),
          dayOf(2026, 12, 14),
          dayOf(2026, 12, 14),
          null,
          null,
        ],
      );
    });

    test('a date elsewhere on a line changes nothing below it', () {
      expect(
        lineDays('''
weighed 92.5kg on 13.12.2026
93.1kg'''),
        [dayOf(2026, 12, 13), null],
      );
    });

    test('a bare dated line, with no marker at all, opens a block', () {
      expect(
        lineDays('''
13.12.2026
92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
      expect(
        lineDays('''
13. Dezember 2026
92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
        reason: '`13. ` is also an ordered-list marker',
      );
      expect(
        lineDays('''
- 13. Dezember 2026
92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
    });

    test('a block date opens behind quote and task markers', () {
      expect(
        lineDays('''
> - [x] 13.12.2026
> 92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
    });

    test('a weekday is stepped over only when a whole date follows', () {
      expect(
        lineDays('''
- Sunday 13 December 2026
92.5kg'''),
        [dayOf(2026, 12, 13), dayOf(2026, 12, 13)],
      );
      expect(
        lineDays('''
- Sunday, squats
92.5kg'''),
        [null, null],
      );
      expect(
        lineDays('''
- mar. 13, 2026
92.5kg'''),
        [dayOf(2026, 3, 13), dayOf(2026, 3, 13)],
        reason: 'the date is tried before the weekday',
      );
    });
  });
}
