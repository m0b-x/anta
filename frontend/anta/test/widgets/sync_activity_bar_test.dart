import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/widgets/sync_activity_bar.dart';

/// The bar the Sync & sharing page runs while it waits on the cloud: one
/// fixed box whether it shows or not, no indicator while hidden, and a
/// least visible time kept by a timer so a short pull never flashes.
void main() {
  const hold = AppBarMetrics.activityBarMinVisible;
  const fade = AppBarMetrics.activityBarFade;
  const tick = Duration(milliseconds: 100);

  Finder indicator() => find.byType(LinearProgressIndicator);

  /// Through the fade after a frame hid the bar: the fade's ticker starts
  /// counting on the frame after that one, and its controller is done only
  /// once past its duration, never on it.
  Future<void> fadeOut(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(fade * 2);
  }

  Future<void> pumpBar(
    WidgetTester tester, {
    required bool active,
    double? value,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [SyncActivityBar(active: active, value: value)],
        ),
      ),
    ),
  );

  testWidgets('hidden, it holds no indicator and keeps its height', (
    tester,
  ) async {
    await pumpBar(tester, active: false);

    expect(indicator(), findsNothing);
    expect(
      tester.getSize(find.byType(SyncActivityBar)).height,
      AppBarMetrics.activityBarHeight,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('active, it runs an indeterminate indicator of its own height', (
    tester,
  ) async {
    await pumpBar(tester, active: true);

    expect(indicator(), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(indicator()).value, isNull);
    expect(
      tester.getSize(find.byType(SyncActivityBar)).height,
      AppBarMetrics.activityBarHeight,
    );
    expect(
      tester.getSize(indicator()).width,
      tester.getSize(find.byType(SyncActivityBar)).width,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a value is passed to the indicator', (tester) async {
    await pumpBar(tester, active: true, value: 0.25);
    expect(tester.widget<LinearProgressIndicator>(indicator()).value, 0.25);

    await pumpBar(tester, active: true, value: 0.5);
    expect(tester.widget<LinearProgressIndicator>(indicator()).value, 0.5);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ended before the hold, it stays until the hold ends, then '
      'fades out', (tester) async {
    await pumpBar(tester, active: true);
    await tester.pump(tick);
    await pumpBar(tester, active: false);

    await tester.pump(hold - tick - const Duration(milliseconds: 10));
    expect(indicator(), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 10));
    await fadeOut(tester);
    expect(indicator(), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('ended after the hold, it fades out at once', (tester) async {
    await pumpBar(tester, active: true);
    await tester.pump(hold + tick);
    expect(indicator(), findsOneWidget);

    await pumpBar(tester, active: false);
    await fadeOut(tester);
    expect(indicator(), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('active again during the hold, it stays past the hold', (
    tester,
  ) async {
    await pumpBar(tester, active: true);
    await tester.pump(tick);
    await pumpBar(tester, active: false);
    await tester.pump(tick);
    await pumpBar(tester, active: true);

    await tester.pump(hold + fade);
    expect(indicator(), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('active again during the fade, it comes back and holds again', (
    tester,
  ) async {
    await pumpBar(tester, active: true);
    await tester.pump(hold + tick);
    await pumpBar(tester, active: false);
    await tester.pump();
    await tester.pump(fade ~/ 2);
    await pumpBar(tester, active: true);

    await tester.pump(fade);
    expect(indicator(), findsOneWidget);

    await pumpBar(tester, active: false);
    await tester.pump(hold - fade - tick);
    expect(indicator(), findsOneWidget);
    await tester.pump(tick + fade);
    await fadeOut(tester);
    expect(indicator(), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('disposed mid-hold, it leaves no timer pending', (tester) async {
    await pumpBar(tester, active: true);
    await tester.pump(tick);

    // The test binding fails a case that ends with a timer still pending.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
