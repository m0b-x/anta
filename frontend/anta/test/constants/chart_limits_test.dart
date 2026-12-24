import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/chart_limits.dart';

/// What bounds a chart's data is `ChartLimits` and a surface's dp and look
/// is `ChartMetrics` (`docs/note-charts-roadmap.md` §16 DW): no layer under
/// the widgets reaches for the second.
void main() {
  test('no layer under the widgets imports chart_metrics.dart', () {
    final import = RegExp(
      r'''^import\s+['"][^'"]*chart_metrics\.dart['"]''',
      multiLine: true,
    );
    final importers = [
      for (final layer in const [
        'models',
        'services',
        'utils',
        'bloc',
        'controllers',
        'database',
        'repositories',
      ])
        for (final file in Directory('lib/$layer').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              import.hasMatch(file.readAsStringSync()))
            file.path.replaceAll(r'\', '/'),
    ]..sort();

    expect(importers, isEmpty);
  });

  test('a chart holds six reference lines, a name of 32 characters each '
      '(§17 EG)', () {
    expect(ChartLimits.maxLines, 6);
    expect(ChartLimits.lineNameMaxLength, 32);
  });

  test('a trend means over 2 to 365 days, 7 where none is stored '
      '(§18 EZ)', () {
    expect(ChartLimits.averageDaysDefault, 7);
    expect(ChartLimits.averageDaysMin, 2);
    expect(ChartLimits.averageDaysMax, 365);
  });
}
