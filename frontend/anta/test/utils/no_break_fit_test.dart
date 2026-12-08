import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/no_break_fit.dart';

/// `unbindToFit` (decision EA of the checks record): what a bound run gives
/// back when it cannot fit its line, and what it never touches. Widths are
/// ten per character, so a run's width is its length times ten.
void main() {
  const nb = ' ';
  double tenEach(String run) => run.length * 10.0;

  String fit(String text, double maxWidth) =>
      unbindToFit(text, maxWidth: maxWidth, widthOf: tenEach);

  test('a word bound to its figure is given back first; the figure keeps '
      'its unit', () {
    // "mindestens 150 Min." is 190 wide; "150 Min." alone is 80.
    expect(
      fit('Gym$nb· mindestens${nb}150${nb}Min.', 100),
      'Gym$nb· mindestens 150${nb}Min.',
    );
    // A "." before the figure binds as weakly as a letter.
    expect(fit('ca.${nb}2,5${nb}Std.', 80), 'ca. 2,5${nb}Std.');
  });

  test('a piece still too wide gives back every bind it holds', () {
    // "1 verpasst" is still 100 wide once the word's bind is given back.
    expect(fit('höchstens${nb}1${nb}verpasst', 80), 'höchstens 1 verpasst');
    // No word→figure bind at all: the run's own binds go at once.
    expect(fit('5${nb}săptămâni', 80), '5 săptămâni');
  });

  test('only the runs that do not fit change', () {
    expect(
      fit('4${nb}din${nb}5 and 4${nb}săptămâni$nb·', 80),
      '4${nb}din${nb}5 and 4 săptămâni ·',
    );
  });

  test('a run that fits comes back bound, and a text whose runs all fit '
      'as the same instance', () {
    final text = 'Gym$nb· mindestens${nb}5${nb}Mal';
    expect(identical(fit(text, 200), text), isTrue);
    // Exactly as wide as the line still fits.
    final flush = '5${nb}Mal';
    expect(identical(fit(flush, 50), flush), isTrue);
  });

  test('a text without a no-break space comes back as the same instance, '
      'unmeasured', () {
    var measured = 0;
    final text = List.filled(4, 'unbreakable').join(' ');
    final fitted = unbindToFit(
      text,
      maxWidth: 1,
      widthOf: (run) {
        measured++;
        return tenEach(run);
      },
    );
    expect(identical(fitted, text), isTrue);
    expect(measured, 0);
  });

  test('ordinary spaces and line breaks end a run', () {
    expect(fit('a${nb}1\n2${nb}b c${nb}3', 30), 'a${nb}1\n2${nb}b c${nb}3');
    expect(fit('ab${nb}12\nxy${nb}z', 30), 'ab 12\nxy z');
  });

  test('no character but a no-break space ever changes', () {
    const texts = [
      'Gym$nb· mindestens${nb}150${nb}Min.',
      'höchstens${nb}1${nb}verpasst',
      'Respectat${nb}4${nb}din${nb}5${nb}săptămâni',
      '4${nb}din${nb}5 săptămâni$nb· 80$nb%',
      'a\n${nb}b  c$nb$nb${nb}d\r\n',
      '${nb}1$nb',
    ];
    for (final text in texts) {
      for (final width in const [0.0, 10.0, 30.0, 60.0, 100.0, 1000.0]) {
        final fitted = fit(text, width);
        expect(fitted.length, text.length, reason: '$text at $width');
        expect(
          fitted.replaceAll(nb, ' '),
          text.replaceAll(nb, ' '),
          reason: '$text at $width',
        );
      }
    }
  });
}
