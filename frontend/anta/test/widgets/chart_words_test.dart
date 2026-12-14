import 'package:flutter_test/flutter_test.dart';

import 'package:anta/widgets/charts/chart_words.dart';

/// A chart's numbers as every chart surface writes them (record §4.9): at
/// most two decimals, no trailing zeros, a true minus, the locale's
/// separators — and nothing a double cannot hold drawn as a number.
void main() {
  final en = ChartNumbers('en');
  final de = ChartNumbers('de');

  test('two decimals at most, and no trailing zero', () {
    expect(en.value(92.50), '92.5');
    expect(en.value(92), '92');
    expect(en.value(92.456), '92.46');
  });

  test('a half hundredth rounds away from zero', () {
    expect(en.value(0.005), '0.01');
  });

  test('a value that rounds to nothing reads 0, never −0', () {
    expect(en.value(-0.0), '0');
    expect(en.value(-0.001), '0');
    expect(en.signed(-0.0), '0');
  });

  test('a large value below the bound keeps its decimals', () {
    expect(en.value(1e14 + 0.25), '100,000,000,000,000.25');
    expect(en.value(999999999999999), '999,999,999,999,999');
  });

  test('a value past 2^63 is not clamped', () {
    expect(en.value(1e17), '100,000,000,000,000,000');
    expect(en.signed(-1e17), '−100,000,000,000,000,000');
  });

  test('a negative takes a true minus, a change always a sign', () {
    expect(en.value(-3.5), '−3.5');
    expect(en.signed(-3.5), '−3.5');
    expect(en.signed(1.2), '+1.2');
  });

  test('German groups and separates as German does', () {
    expect(de.value(1234567.5), '1.234.567,5');
    expect(de.value(-0.25), '−0,25');
  });

  test('what is not a number reads —, with no sign', () {
    for (final odd in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(en.value(odd), '—');
      expect(en.signed(odd), '—');
    }
  });
}
