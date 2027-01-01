@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/report_body.dart';
import 'package:anta/widgets/report_group_stack.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/report_fixture.dart';
import '../widgets/support/shell_harness.dart';
import 'support/golden_matrix.dart';

/// The Report's cards in the Mac's window: two columns beside the sidebar, and
/// the one of the smallest window, each in light and dark, and the page whole
/// in a window as high as it is long. The period's band over them is still the
/// phone's, and the bar a plain one with the page's name.
const _cells = [
  ...macGoldenCells,
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    platform: TargetPlatform.macOS,
  ),
  GoldenCell(
    dark: false,
    locale: Locale('en'),
    textScale: 1.0,
    size: Size(1280, _wholePage),
    platform: TargetPlatform.macOS,
  ),
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(1280, _wholePage),
    platform: TargetPlatform.macOS,
  ),
];

/// High enough for the longer column: the folded group of Categories, By tag,
/// Ahead and the last group are in the picture.
const double _wholePage = 2400;

void main() {
  setUp(publishReportCategories);
  tearDown(() => CalendarCategories.updateCache(const []));

  for (final cell in _cells) {
    testWidgets('report on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final folds = ReportGroupFolds()
        ..setOpen(ReportCard.categories, ReportFixture.dailyCategory, false);
      final l10n = lookupAppLocalizations(cell.locale);
      final shell = ShellHarness();
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(goldenShellApp(cell, shell));
        unawaited(
          shell.open(
            const NavDestination(NavDestinationKind.calendarReport),
            page: ReportScreen(
              report: ReportFixture.report(),
              folds: folds,
              bar: UnifiedAppBar(
                backgroundColor: cell.theme.colorScheme.pageGround,
                title: Text(l10n.reportTitle),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

      expect(errors, isEmpty);
      if (cell.size.height == _wholePage) {
        final body = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(ReportBody),
            matching: find.byType(Scrollable),
          ),
        );
        expect(body.position.maxScrollExtent, 0, reason: 'the page is whole');
      }
      await expectGolden('report_mac', cell);
    });
  }
}
