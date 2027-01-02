@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/pages/onboarding_page.dart';

import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The first start on the Mac: one narrow column in the middle of the window
/// (`docs/macos-settings-spec.md` §7).
void main() {
  for (final cell in macGoldenCells) {
    testWidgets('onboarding page on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(
        () => tester.pumpWidget(
          goldenApp(cell, home: OnboardingPage(onComplete: () {})),
        ),
      );
      expect(errors, isEmpty);
      await expectGolden('onboarding_page_mac', cell);
    });
  }
}
