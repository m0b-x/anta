@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/widgets/calendar_check_year_strip.dart';

import '../widgets/support/check_detail_fixture.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// A check's page on the phone, on one high enough for this week, So far, the
/// year's strip and the first of its weeks.
///
/// The Mac's strip answers the pointer and its body stands in two columns, and
/// these pictures are what says the phone did not move with them.
const _cells = [
  GoldenCell(
    dark: false,
    locale: Locale('en'),
    textScale: 1.0,
    size: Size(360, _atOne),
  ),
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(360, _atOne),
  ),
  GoldenCell(
    dark: false,
    locale: Locale('en'),
    textScale: 2.0,
    size: Size(360, _atTwo),
  ),
  GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 2.0,
    size: Size(360, _atTwo),
  ),
];

const double _atOne = 1000;
const double _atTwo = 1900;

void main() {
  setUp(publishCheckCategories);
  tearDown(() => CalendarCategories.updateCache(const []));

  for (final cell in _cells) {
    testWidgets('a check, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: CheckDetailScreen(state: CheckDetailFixture.shown()),
          ),
        );
        await tester.pump();
      });

      expect(errors, isEmpty);
      expect(find.byType(CalendarCheckYearStripRow), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(
          SemanticsIds.checkDetailPeriod(DateTime.utc(2026, 11, 23)),
        ),
        findsOneWidget,
        reason: 'the strip and the first weeks are in the picture',
      );
      await expectGolden('check_detail', cell);
    });
  }
}
