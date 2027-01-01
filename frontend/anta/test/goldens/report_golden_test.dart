@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/report_body.dart';
import 'package:anta/widgets/report_group_stack.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/report_fixture.dart';
import 'support/golden_matrix.dart';

/// The phone's Report whole: a phone as high as the page is long, so one
/// picture holds every card, in the order and at the sizes the phone has them,
/// down to the last group. One group of Categories is folded.
///
/// The Mac lays the same cards out in two columns, and these pictures are what
/// says the phone did not move with it.
const _cells = [
  GoldenCell(
    dark: false,
    locale: Locale('en'),
    textScale: 1.0,
    size: Size(360, 4400),
  ),
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.3,
    size: Size(360, 5400),
  ),
];

void main() {
  setUp(publishReportCategories);
  tearDown(() => CalendarCategories.updateCache(const []));

  for (final cell in _cells) {
    testWidgets('report, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final folds = ReportGroupFolds()
        ..setOpen(ReportCard.categories, ReportFixture.dailyCategory, false);
      final report = ReportFixture.report();
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenApp(
            cell,
            home: ReportScreen(report: report, folds: folds),
          ),
        );
        await tester.pump();
      });

      expect(errors, isEmpty);
      expect(ReportBody.pageInsights(report, ReportCards.defaults), isNotEmpty);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(position.maxScrollExtent, 0, reason: 'the whole page is drawn');
      await expectGolden('report', cell);
    });
  }
}
