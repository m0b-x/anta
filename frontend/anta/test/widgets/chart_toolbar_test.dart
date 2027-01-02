import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/chart_toolbar.dart';
import 'package:anta/widgets/charts/chart_words.dart';

import '../goldens/support/golden_fonts.dart';

/// What of a chart's toolbar gives way, and in which order
/// (`docs/macos-counters-charts-spec.md` §2): by sums of widths alone.
void main() {
  final count = ChartRange.presets.length;
  const gap = ShellMetrics.toolbarPartGap;
  const full = ChartMetrics.rangeSegmentWidth * 5;

  setUpAll(loadGoldenFonts);

  /// What the widest range of [language] needs at [zoom] with its padding, as
  /// Roboto draws the words the app has now.
  double leastIn(String language, double zoom) {
    final l10n = lookupAppLocalizations(Locale(language));
    final theme = AppTheme.light();
    final texts = ThemeData.localize(theme, theme.typography.englishLike);
    var widest = 0.0;
    for (final range in ChartRange.presets) {
      final painter = TextPainter(
        text: TextSpan(
          text: chartRangeShort(l10n, range),
          style: texts.textTheme.labelLarge!.copyWith(
            fontSize: ShellMetrics.toolbarSwitchLabelSize,
            fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(zoom),
      )..layout();
      widest = math.max(widest, painter.width.ceilToDouble());
      painter.dispose();
    }
    return widest + ShellMetrics.toolbarSwitchPadding.horizontal;
  }

  ChartToolbarFit fit({
    required double width,
    double title = 50,
    double segmentLeast = 46,
    double? centre,
  }) => fitChartToolbar(
    width: width,
    centre: centre ?? width / 2,
    titleWidth: title,
    segmentLeast: segmentLeast,
  );
  double endOf(ChartToolbarFit fit) =>
      fit.switchStart + fit.segmentWidth * count;

  for (final language in ['en', 'de', 'ro']) {
    group('in $language', () {
      // Plain, and where the bar stops following the zoom.
      for (final zoom in [1.0, ShellMetrics.toolbarMaxTextScale]) {
        test('the parts give way in their order at $zoom', () {
          final segmentLeast = leastIn(language, zoom);
          final narrow = math.max(
            segmentLeast,
            ChartMetrics.rangeSegmentMinWidth,
          );
          // Everything has room: whole, and in the middle.
          final wide = fit(width: 640, segmentLeast: segmentLeast);
          expect(wide.titleWidth, 50);
          expect(wide.segmentWidth, ChartMetrics.rangeSegmentWidth);
          expect(wide.switchStart, 320 - full / 2);

          // First the middle.
          final beside = fit(
            width: 50 + gap + full,
            segmentLeast: segmentLeast,
          );
          expect(beside.titleWidth, 50);
          expect(beside.segmentWidth, ChartMetrics.rangeSegmentWidth);
          expect(beside.switchStart, 50 + gap);

          // Then the segments, down to the widest range.
          final narrowed = fit(
            width: 50 + gap + narrow * count,
            segmentLeast: segmentLeast,
          );
          expect(narrowed.titleWidth, 50);
          expect(narrowed.segmentWidth, narrow);

          // Then a long title is cut, as long as enough of it is left.
          final cut = fit(
            width: ChartMetrics.titleMinWidth + gap + narrow * count,
            title: 300,
            segmentLeast: segmentLeast,
          );
          expect(cut.titleWidth, ChartMetrics.titleMinWidth);
          expect(cut.segmentWidth, narrow);

          // Else it goes, where one that is whole stays.
          final short = fit(
            width: ChartMetrics.titleMinWidth - 1 + gap + narrow * count,
            title: 300,
            segmentLeast: segmentLeast,
          );
          expect(short.titleWidth, 0);
          expect(short.segmentWidth, narrow);
          expect(
            fit(
              width: 30 + gap + narrow * count,
              title: 30,
              segmentLeast: segmentLeast,
            ).titleWidth,
            30,
          );
        });

        test('nothing leaves its room or lies over another at $zoom', () {
          final segmentLeast = leastIn(language, zoom);
          for (var width = 120.0; width <= 1000; width += 1) {
            for (final title in [20.0, 50.0, 90.0, 400.0]) {
              for (final centre in [width / 2, width / 2 - 40, width * 0.7]) {
                final at = fit(
                  width: width,
                  title: title,
                  centre: centre,
                  segmentLeast: segmentLeast,
                );
                expect(endOf(at), lessThanOrEqualTo(width + 0.001));
                expect(
                  at.switchStart,
                  greaterThanOrEqualTo(
                    at.titleWidth == 0 ? 0 : at.titleWidth + gap,
                  ),
                );
                expect(at.titleWidth, lessThanOrEqualTo(title));
              }
            }
          }
        });
      }
    });
  }

  test('a room too narrow for the ranges has them share it', () {
    final at = fit(width: 150);
    expect(at.titleWidth, 0);
    expect(at.segmentWidth, 30);
    expect(at.switchStart, 0);
  });

  testWidgets('a press on the range that is on asks for it again, and a period '
      'of the person\'s own selects none', (tester) async {
    final asked = <ChartRange>[];
    Future<void> pump(ChartRange range) => tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChartToolbar(
            title: 'Weight',
            range: range,
            onRange: asked.add,
            actionCount: 2,
          ),
        ),
      ),
    );
    Set<ChartRange> selected() => tester
        .widget<SegmentedButton<ChartRange>>(
          find.byType(SegmentedButton<ChartRange>),
        )
        .selected;

    await pump(ChartRange.y1);
    expect(selected(), {ChartRange.y1});
    await tester.tap(find.text('1Y'));
    await tester.tap(find.text('3M'));
    expect(asked, [ChartRange.y1, ChartRange.m3]);

    await pump(ChartRange.custom);
    expect(selected(), isEmpty);
    await tester.tap(find.text('All'));
    expect(asked.last, ChartRange.all);
  });
}
