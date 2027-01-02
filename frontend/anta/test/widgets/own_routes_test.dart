import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/widgets/own_routes.dart';

/// Which route is an opener's own, and goes with it.
void main() {
  final key = GlobalKey<NavigatorState>();

  /// Two pages, the upper one the opener's, which is answered.
  Future<BuildContext> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const Text('beneath')),
    );
    unawaited(
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('above')),
      ),
    );
    await tester.pumpAndSettle();
    return tester.element(find.text('above'));
  }

  testWidgets('one that was pushed over it is taken away, and its opener has '
      'no answer', (tester) async {
    final context = await open(tester);
    final own = OwnRoutes();
    String? answer = 'none yet';
    unawaited(
      own
          .hold(
            context,
            () => showDialog<String>(
              context: context,
              builder: (_) => const Text('a question'),
            ),
          )
          .then((given) => answer = given),
    );
    await tester.pumpAndSettle();
    expect(find.text('a question'), findsOneWidget);
    own.close();
    await tester.pumpAndSettle();
    expect(find.text('a question'), findsNothing);
    expect(find.text('above'), findsOneWidget);
    expect(answer, isNull);
  });

  testWidgets('a page that lay under what the opener took away is not', (
    tester,
  ) async {
    final context = await open(tester);
    final own = OwnRoutes();
    await own.hold(context, () async => key.currentState!.pop());
    own.close();
    await tester.pumpAndSettle();
    expect(find.text('beneath'), findsOneWidget);
  });
}
