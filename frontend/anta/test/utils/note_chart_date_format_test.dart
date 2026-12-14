import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_dates.dart';

/// A chart's own date format (`docs/note-charts-roadmap.md` §11, BT): the
/// grammar says what is wrong with a format in one word, and a format reads
/// its own dates however a person types them — one digit or two, a name long
/// or short in three languages — and nothing else.
void main() {
  setUpAll(initializeDateFormatting);

  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  NoteChartDateProblem? problemOf(String format) =>
      NoteChartDateFormat.compile(format).problem;

  NoteChartDateFormat formatOf(String format) {
    final compiled = NoteChartDateFormat.compile(format);
    expect(compiled.problem, isNull, reason: format);
    return compiled.format!;
  }

  List<int> daysIn(String line, String format) => [
    for (final date in NoteChartDates.findIn(
      NoteChartDates.fold(line),
      format: formatOf(format),
    ))
      date.day,
  ];

  group('the grammar', () {
    test('the seven premade formats compile, in the sheet\'s order', () {
      expect(NoteChartDateFormat.premade, [
        'dd.MM.yyyy',
        'dd.MM.yy',
        'dd/MM/yyyy',
        'MM/dd/yyyy',
        'yyyy-MM-dd',
        'd MMMM yyyy',
        'MMMM d, yyyy',
      ]);
      for (final format in NoteChartDateFormat.premade) {
        expect(formatOf(format).source, format);
      }
    });

    test('every problem, by its name', () {
      final cases = {
        '': NoteChartDateProblem.empty,
        '   ': NoteChartDateProblem.empty,
        'dd.MM.yyyy${'-' * (ChartMetrics.dateFormatMaxLength - 9)}':
            NoteChartDateProblem.tooLong,
        'dd.MM.yyyy HH': NoteChartDateProblem.unknownLetter,
        'dd.mm.yyyy': NoteChartDateProblem.unknownLetter,
        'ddd.MM.yyyy': NoteChartDateProblem.unknownLetter,
        'dd.MMMMM.yyyy': NoteChartDateProblem.unknownLetter,
        'dd.MM.y': NoteChartDateProblem.unknownLetter,
        'dd.MM.yyy': NoteChartDateProblem.unknownLetter,
        'dd.MM.yyyy ä': NoteChartDateProblem.unknownLetter,
        'EEE dd.MM.yyyy': NoteChartDateProblem.unknownLetter,
        'MM.yyyy': NoteChartDateProblem.missingDay,
        'dd.yyyy': NoteChartDateProblem.missingMonth,
        'dd.MM': NoteChartDateProblem.missingYear,
        'dd.MM.yyyy dd': NoteChartDateProblem.repeated,
        'dd.MM MMM yyyy': NoteChartDateProblem.repeated,
        'yy dd.MM.yyyy': NoteChartDateProblem.repeated,
        'ddMMyyyy': NoteChartDateProblem.touching,
        'dd.MMyyyy': NoteChartDateProblem.touching,
        'dd1.MM.yyyy': NoteChartDateProblem.touching,
      };
      cases.forEach((format, problem) {
        expect(problemOf(format), problem, reason: '"$format"');
      });
    });

    test('the problems answer in their order', () {
      expect(
        problemOf('x' * (ChartMetrics.dateFormatMaxLength + 1)),
        NoteChartDateProblem.tooLong,
      );
      expect(problemOf('ddMM'), NoteChartDateProblem.missingYear);
      expect(problemOf('dd.MM.dd x'), NoteChartDateProblem.repeated);
      expect(problemOf('x dd.MM.dd'), NoteChartDateProblem.unknownLetter);
      expect(problemOf('yyyy'), NoteChartDateProblem.missingDay);
    });

    test('exactly the limit compiles, and the outer blanks are no part of '
        'it', () {
      final atLimit =
          'dd.MM.yyyy${'-' * (ChartMetrics.dateFormatMaxLength - 10)}';
      expect(atLimit.length, ChartMetrics.dateFormatMaxLength);
      expect(problemOf(atLimit), isNull);
      expect(formatOf('  dd.MM.yyyy  ').source, 'dd.MM.yyyy');
    });

    test('a name next to a number is no touching, and MMM reads as MMMM', () {
      expect(daysIn('13dec2026', 'ddMMMyyyy'), [dayOf(2026, 12, 13)]);
      expect(daysIn('13 December 2026', 'd MMM yyyy'), [dayOf(2026, 12, 13)]);
      expect(daysIn('13 Dez 2026', 'd MMMM yyyy'), [dayOf(2026, 12, 13)]);
    });
  });

  group('the premade formats', () {
    // One day of one digit and one of two, so a `d` and a `dd`, an `M` and
    // an `MM` meet both widths; March for `März`, folded to `marz`.
    final days = [DateTime.utc(2026, 3, 4), DateTime.utc(2026, 12, 13)];
    const locales = ['en', 'de', 'ro'];

    test('each reads its own example in all three languages', () {
      for (final locale in locales) {
        for (final format in NoteChartDateFormat.premade) {
          for (final subject in days) {
            final written = DateFormat(format, locale).format(subject);
            expect(daysIn('log $written weight 92.5kg', format), [
              dayOf(subject.year, subject.month, subject.day),
            ], reason: '$locale $format wrote "$written"');
          }
        }
      }
    });

    test('each refuses the other six formats\' examples where they '
        'differ', () {
      final subject = DateTime.utc(2026, 12, 13);
      for (final locale in locales) {
        for (final format in NoteChartDateFormat.premade) {
          final own = DateFormat(format, locale).format(subject);
          for (final other in NoteChartDateFormat.premade) {
            final written = DateFormat(other, locale).format(subject);
            if (written == own) continue;
            expect(
              daysIn('log $written weight 92.5kg', format),
              isEmpty,
              reason: '$locale $format read "$written"',
            );
          }
        }
      }
    });

    test('a day or a month of one digit or two, and a name long or short', () {
      for (final line in ['3.4.2026', '03.4.2026', '3.04.2026', '03.04.2026']) {
        expect(daysIn(line, 'dd.MM.yyyy'), [dayOf(2026, 4, 3)], reason: line);
      }
      expect(daysIn('4/3/2026', 'MM/dd/yyyy'), [dayOf(2026, 4, 3)]);
      expect(daysIn('2026-4-3', 'yyyy-MM-dd'), [dayOf(2026, 4, 3)]);
      for (final line in [
        '13 Dezember 2026',
        '13 decembrie 2026',
        '13 Dez. 2026',
        '13 dec. 2026',
        '13   December 2026',
      ]) {
        expect(daysIn(line, 'd MMMM yyyy'), [
          dayOf(2026, 12, 13),
        ], reason: line);
      }
      for (final line in [
        'Dec 13, 2026',
        'Dez. 13, 2026',
        'decembrie 13, 2026',
      ]) {
        expect(daysIn(line, 'MMMM d, yyyy'), [
          dayOf(2026, 12, 13),
        ], reason: line);
      }
      expect(daysIn('13. Dezember 2026', 'd. MMMM yyyy'), [
        dayOf(2026, 12, 13),
      ]);
    });

    test("a numeric day may carry a `.` before the format's blank, as "
        'German writes it', () {
      for (final line in ['13 Dezember 2026', '13. Dezember 2026']) {
        expect(daysIn(line, 'd MMMM yyyy'), [
          dayOf(2026, 12, 13),
        ], reason: line);
      }
      expect(
        daysIn('13.Dezember 2026', 'd MMMM yyyy'),
        isEmpty,
        reason: 'the `.` is read only before a blank',
      );
      expect(
        daysIn('13.. Dezember 2026', 'd. MMMM yyyy'),
        isEmpty,
        reason: 'a format that writes its own `.` takes no second one',
      );
      expect(
        formatOf('d MMMM yyyy').write(
          2026,
          12,
          13,
          monthName: (month, {required long}) => 'Dezember',
        ),
        '13 Dezember 2026',
        reason: 'the writer is unchanged',
      );
    });

    test('a two-digit year is 20yy, and the year range holds', () {
      expect(daysIn('13.12.99', 'dd.MM.yy'), [dayOf(2099, 12, 13)]);
      expect(daysIn('13.12.00', 'dd.MM.yy'), [dayOf(2000, 12, 13)]);
      expect(daysIn('13.12.1969', 'dd.MM.yyyy'), isEmpty);
      expect(daysIn('13.12.2101', 'dd.MM.yyyy'), isEmpty);
      expect(
        daysIn('29.02.2026', 'dd.MM.yyyy'),
        isEmpty,
        reason: 'no such day',
      );
      expect(daysIn('29.02.2024', 'dd.MM.yyyy'), [dayOf(2024, 2, 29)]);
    });
  });

  group('a custom format', () {
    test('dd-MM-yyyy reads its own and nothing else', () {
      expect(daysIn('13-12-2026 92.5kg', 'dd-MM-yyyy'), [dayOf(2026, 12, 13)]);
      expect(daysIn('3-4-2026', 'dd-MM-yyyy'), [dayOf(2026, 4, 3)]);
      expect(daysIn('13.12.2026', 'dd-MM-yyyy'), isEmpty);
      expect(daysIn('13/12/2026', 'dd-MM-yyyy'), isEmpty);
      expect(daysIn('2026-12-13', 'dd-MM-yyyy'), isEmpty);
    });

    test('a literal of several characters, and one that opens the format', () {
      expect(
        problemOf('d of M, yyyy'),
        NoteChartDateProblem.unknownLetter,
        reason: 'a word between the parts is letters the grammar refuses',
      );
      expect(daysIn('weighed [13.12.2026] 92.5', '[dd.MM.yyyy]'), [
        dayOf(2026, 12, 13),
      ]);
      expect(daysIn('weighed 13.12.2026 92.5', '[dd.MM.yyyy]'), isEmpty);
      expect(daysIn('13 :: 12 :: 2026', 'dd :: MM :: yyyy'), [
        dayOf(2026, 12, 13),
      ]);
    });

    test('write pads dd and MM, not d and M, and reads back what it wrote', () {
      String write(String format, int year, int month, int day) =>
          formatOf(format).write(
            year,
            month,
            day,
            monthName: (month, {required long}) =>
                (long ? DateFormat.MMMM('en') : DateFormat.MMM('en')).format(
                  DateTime(2026, month),
                ),
          );
      expect(write('dd.MM.yyyy', 2026, 3, 5), '05.03.2026');
      expect(write('d.M.yyyy', 2026, 3, 5), '5.3.2026');
      expect(write('dd.MM.yy', 2007, 3, 5), '05.03.07');
      expect(write('d  MMM   yyyy', 2026, 3, 5), '5 Mar 2026');
      expect(write('[dd/MM/yyyy]', 2026, 12, 13), '[13/12/2026]');
      for (final format in [
        'dd.MM.yy',
        'd.M.yyyy',
        'd  MMM   yyyy',
        '[dd/MM/yyyy]',
        'yyyy-MM-dd',
      ]) {
        expect(daysIn('${write(format, 2007, 3, 5)} 92.5', format), [
          dayOf(2007, 3, 5),
        ], reason: format);
      }
    });

    test('a short name\'s own dot gives way to a dot the format writes', () {
      String write(String format) => formatOf(format).write(
        2026,
        12,
        14,
        monthName: (month, {required long}) => long ? 'Dezember' : 'Dez.',
      );
      expect(write('dd MMM yyyy'), '14 Dez. 2026');
      expect(write('dd.MMM.yyyy'), '14.Dez.2026');
      for (final format in ['dd MMM yyyy', 'dd.MMM.yyyy', 'MMM-dd-yyyy']) {
        expect(daysIn('${write(format)} 92.5', format), [
          dayOf(2026, 12, 14),
        ], reason: write(format));
      }
    });

    test('matchAt answers the span on the folded line', () {
      final format = formatOf('dd.MM.yyyy');
      const line = 'log 13.12.2026 x';
      expect(format.matchAt(line, 4), (
        start: 4,
        end: 14,
        day: dayOf(2026, 12, 13),
      ));
      expect(format.matchAt(line, 5), isNull, reason: 'inside a number');
      expect(format.matchAt(line, 0), isNull);
    });
  });
}
