@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/event_digests.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/widgets/mac_alerts_list.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_alerts_harness.dart';
import 'support/golden_matrix.dart';

/// The Alerts page as the Mac has it: where alerts ring, the digests, and two
/// days of every kind of row, in one column beside the sidebar.
void main() {
  final alerts = SeatedAlerts.register();

  for (final cell in macGoldenCells) {
    testWidgets('alerts page on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      EventDigests.updateCache(const [
        SeatedAlerts.nextDays,
        SeatedAlerts.birthdays,
      ]);
      alerts
        ..entries = [
          SeatedAlerts.entry(SeatedAlerts.tea),
          SeatedAlerts.entry(
            SeatedAlerts.legDay,
            alert: SeatedAlerts.alert(
              SeatedAlerts.legDay,
              mode: AlertMode.notify,
              enabled: false,
            ),
          ),
          SeatedAlerts.entry(
            SeatedAlerts.swim,
            alert: SeatedAlerts.inherited(SeatedAlerts.swim),
          ),
          SeatedAlerts.entry(SeatedAlerts.shift),
        ]
        ..sendings = [
          SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(2, 21)),
          SeatedAlerts.sending(SeatedAlerts.birthdays, SeatedAlerts.at(3, 9)),
          SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(3, 21)),
        ];

      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          alerts.underBloc(goldenShellApp(cell, alerts.shell)),
        );
        await tester.pump();
        await alerts.open(tester);
        await tester.pump(const Duration(seconds: 1));
      });

      expect(errors, isEmpty);
      expect(find.byType(MacAlertsList), findsOneWidget);
      await expectGolden('alerts_page_mac', cell);
    });
  }
}
