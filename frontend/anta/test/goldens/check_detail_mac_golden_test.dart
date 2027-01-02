@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/card_columns.dart';

import '../widgets/support/check_detail_fixture.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/shell_harness.dart';
import 'support/golden_matrix.dart';

/// A check beside its list in the Mac's window, in light and dark: two columns
/// in the window as it opens, one in the smallest. The list is a stand-in.
const _cells = [
  ...macGoldenCells,
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    platform: TargetPlatform.macOS,
  ),
];

void main() {
  setUp(publishCheckCategories);
  tearDown(() => CalendarCategories.updateCache(const []));

  for (final cell in _cells) {
    testWidgets('a check on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final shell = ShellHarness();
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(goldenShellApp(cell, shell));
        unawaited(
          shell.open(
            const NavDestination(NavDestinationKind.calendarChecks),
            page: const SizedBox.shrink(),
          ),
        );
        await tester.pumpAndSettle();
        unawaited(
          AppNavigator.rootPush<void>(
            CheckDetailScreen(state: CheckDetailFixture.shown()),
            kind: UnstampedPage.check,
          ),
        );
        await tester.pumpAndSettle();
      });

      expect(errors, isEmpty);
      final columns = tester.widget<SliverCardColumns>(
        find.byType(SliverCardColumns),
      );
      expect(columns.end == null, cell.size.width < 1280);
      await expectGolden('check_detail_mac', cell);
    });
  }
}
