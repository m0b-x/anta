import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/app_command_scope.dart';

import 'support/shell_harness.dart';

/// When a page's commands are answered: while it is shown, in a column of the
/// Mac's shell and on a route over it alike.
void main() {
  final commands = AppCommands.instance;
  final ran = <String>[];
  late ShellHarness shell;

  setUp(() {
    ran.clear();
    shell = ShellHarness();
  });

  Widget page(String name) => AppCommandScope(
    commands: {
      AppCommandId.save: AppCommandBinding(invoke: () => ran.add(name)),
    },
    child: StubPage(name),
  );

  String? answering() {
    ran.clear();
    commands.invoke(AppCommandId.save);
    return ran.singleOrNull;
  }

  Future<void> openSheet(WidgetTester tester) async {
    unawaited(
      showModalBottomSheet<void>(
        context: AppNavigator.navigatorKey.currentContext!,
        builder: (_) => const Text('sheet'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    shell.navigator.pop();
    await tester.pumpAndSettle();
  }

  testWidgets('in a column: answered while its section is shown, under a '
      'sheet too, and not under a page', (tester) async {
    await shell.pump(tester);
    expect(answering(), isNull);
    unawaited(shell.open(calendarPlace, page: page('calendar')));
    await tester.pumpAndSettle();
    expect(answering(), 'calendar');

    await openSheet(tester);
    expect(answering(), 'calendar');
    await back(tester);

    unawaited(shell.open(settingsPlace));
    await tester.pumpAndSettle();
    expect(answering(), isNull);
    await back(tester);
    expect(answering(), 'calendar');

    unawaited(shell.open(allNotesPlace, page: page('notes')));
    await tester.pumpAndSettle();
    expect(answering(), 'notes');
    unawaited(shell.open(recentPlace));
    await tester.pumpAndSettle();
    expect(answering(), isNull);
  });

  testWidgets('on a route: the page on top answers, and hands back to the one '
      'below as it goes', (tester) async {
    await shell.pump(tester);
    unawaited(shell.open(settingsPlace, page: page('settings')));
    await tester.pumpAndSettle();
    expect(answering(), 'settings');

    await openSheet(tester);
    expect(answering(), 'settings');
    await back(tester);

    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.permissions),
        page: page('permissions'),
      ),
    );
    await tester.pumpAndSettle();
    expect(answering(), 'permissions');

    // From the pop on, not from the end of the page's exit.
    shell.navigator.pop();
    await tester.pump();
    expect(answering(), 'settings');
    await tester.pumpAndSettle();
    await back(tester);
    expect(answering(), isNull);
  });

  testWidgets('a rebuild brings its new handlers and keeps the page behind '
      'one that answered later', (tester) async {
    late StateSetter rebuild;
    var name = 'first';
    await shell.pump(tester);
    unawaited(
      shell.open(
        calendarPlace,
        page: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return page(name);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final withdraw = commands.publish({
      AppCommandId.save: AppCommandBinding(invoke: () => ran.add('later')),
    });

    rebuild(() => name = 'second');
    await tester.pump();
    expect(answering(), 'later');
    withdraw();
    expect(answering(), 'second');
  });

  testWidgets('off the Mac layout it answers nothing and adds nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [AppNavigator.routeObserver],
        home: page('phone'),
      ),
    );
    expect(answering(), isNull);
    expect(
      tester.element(find.byType(AppCommandScope)).renderObject,
      same(tester.element(find.byType(StubPage)).renderObject),
    );
  });
}
