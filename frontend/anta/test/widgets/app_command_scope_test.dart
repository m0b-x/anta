import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_command_scope.dart';
import 'package:anta/widgets/app_sidebar.dart';

import 'support/shell_harness.dart';

/// Which of the pages and popups there are answers a command, in the columns
/// of the Mac's shell and on the routes over it (D34 of `docs/macos-seam.md`).
void main() {
  final commands = AppCommands.instance;
  final ran = <String>[];
  late ShellHarness shell;

  setUp(() {
    ran.clear();
    shell = ShellHarness(
      places: {
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.note: (_) => PagePlace.detail,
      },
    );
  });

  AppCommandBinding run(String name, {bool enabled = true}) =>
      AppCommandBinding(invoke: () => ran.add(name), isEnabled: () => enabled);

  Widget page(
    String name, {
    FocusNode? field,
    bool enabled = true,
    Widget? child,
  }) => AppCommandScope(
    commands: {AppCommandId.save: run(name, enabled: enabled)},
    child:
        child ??
        (field == null
            ? StubPage(name)
            : Scaffold(
                body: TextField(focusNode: field, key: ValueKey(name)),
              )),
  );

  String? answering([AppCommandId id = AppCommandId.save]) {
    ran.clear();
    commands.invoke(id);
    return ran.singleOrNull;
  }

  FocusNode node() {
    final node = FocusNode();
    addTearDown(node.dispose);
    return node;
  }

  BuildContext window() => AppNavigator.navigatorKey.currentContext!;

  Future<void> openSheet(WidgetTester tester, [Widget? child]) async {
    unawaited(
      showModalBottomSheet<void>(
        context: window(),
        builder: (_) => child ?? const Text('sheet'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    shell.navigator.pop();
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester,
    NavDestination place, [
    Widget? page,
  ]) async {
    unawaited(shell.open(place, page: page));
    await tester.pumpAndSettle();
  }

  /// All notes, a section with a list, and a page beside it.
  Future<void> openBoth(
    WidgetTester tester, {
    required Widget list,
    required Widget detail,
  }) async {
    await shell.pump(tester);
    await open(tester, allNotesPlace, list);
    await open(
      tester,
      NavDestination.note(noteId: 'n1', folderId: 'f1'),
      detail,
    );
    expect(shell.controller.stackOf(ShellColumn.list), hasLength(1));
    expect(shell.controller.stackOf(ShellColumn.detail), hasLength(1));
  }

  testWidgets('in a column: answered while its section is shown, and not '
      'under a page or a sheet', (tester) async {
    await shell.pump(tester);
    expect(answering(), isNull);
    await open(tester, calendarPlace, page('calendar'));
    expect(answering(), 'calendar');

    await openSheet(tester);
    expect(answering(), isNull);
    await back(tester);
    expect(answering(), 'calendar');

    await open(tester, overWindowPlace);
    expect(answering(), isNull);
    await back(tester);
    expect(answering(), 'calendar');

    await open(tester, allNotesPlace, page('notes'));
    expect(answering(), 'notes');
    await open(tester, recentPlace);
    expect(answering(), isNull);
  });

  testWidgets('on a route: the page on top answers, and hands back to the one '
      'below as it goes', (tester) async {
    await shell.pump(tester);
    await open(tester, overWindowPlace, page('settings'));
    expect(answering(), 'settings');
    await open(
      tester,
      const NavDestination(NavDestinationKind.permissions),
      page('permissions'),
    );
    expect(answering(), 'permissions');

    // From the pop on, not from the end of the page's exit.
    shell.navigator.pop();
    await tester.pump();
    expect(answering(), 'settings');
    await tester.pumpAndSettle();
    await back(tester);
    expect(answering(), isNull);
  });

  testWidgets('a page under a sheet under another page answers nothing until '
      'it is on top again', (tester) async {
    await shell.pump(tester);
    await open(tester, calendarPlace, page('calendar'));
    await openSheet(tester);
    await open(tester, overWindowPlace);
    expect(answering(), isNull);
    await back(tester);
    expect(answering(), isNull, reason: 'the sheet is still over it');
    await back(tester);
    expect(answering(), 'calendar');
  });

  testWidgets('a scope built with a page over it already answers nothing '
      'before that page has gone', (tester) async {
    await shell.pump(tester);
    late StateSetter rebuild;
    var ready = false;
    await open(
      tester,
      calendarPlace,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return ready ? page('calendar') : const StubPage('loading');
        },
      ),
    );
    await open(tester, overWindowPlace);
    rebuild(() => ready = true);
    await tester.pumpAndSettle();
    expect(answering(), isNull);
    await back(tester);
    expect(answering(), 'calendar');
  });

  testWidgets('a popup answers what it publishes while it is on top, and '
      'hides what the page beneath would', (tester) async {
    await shell.pump(tester);
    await open(
      tester,
      calendarPlace,
      AppCommandScope(
        commands: {
          AppCommandId.save: run('page'),
          AppCommandId.bold: run('page bold'),
        },
        child: const StubPage('calendar'),
      ),
    );
    await openSheet(tester, page('sheet', child: const Text('sheet')));
    expect(answering(), 'sheet');
    expect(answering(AppCommandId.bold), isNull);

    await openSheet(tester);
    expect(answering(), isNull, reason: 'a popup beneath is no more on top');
    await back(tester);
    expect(answering(), 'sheet');
    await back(tester);
    expect(answering(), 'page');
  });

  testWidgets('of two columns the one with the keys answers, and the list '
      'while neither has them', (tester) async {
    final (list, detail) = (node(), node());
    await openBoth(
      tester,
      list: page('list', field: list),
      detail: page('detail', field: detail),
    );
    expect(answering(), 'list');
    detail.requestFocus();
    await tester.pump();
    expect(answering(), 'detail');
    // The sidebar is no page. Its label comes before the row of that name.
    final row = find.descendant(
      of: find.byType(AppSidebar),
      matching: find.text('Calendar'),
    );
    Focus.of(tester.element(row.last)).requestFocus();
    await tester.pump();
    expect(detail.hasFocus, isFalse);
    expect(answering(), 'list');
  });

  testWidgets('a page beneath a popup is disabled and still says what is '
      'checked, the one that had the keys before the one beside it', (
    tester,
  ) async {
    final detail = node();
    AppCommandScope checking(String name, {required bool isChecked}) =>
        AppCommandScope(
          commands: {
            AppCommandId.showMonth: AppCommandBinding(
              invoke: () => ran.add(name),
              isChecked: () => isChecked,
            ),
            AppCommandId.closeWindow: run(name),
          },
          child: Scaffold(
            body: name == 'detail' ? TextField(focusNode: detail) : null,
          ),
        );
    await openBoth(
      tester,
      list: checking('list', isChecked: false),
      detail: checking('detail', isChecked: true),
    );
    addTearDown(
      commands.publishBase({
        AppCommandId.closeWindow: AppCommandBinding(
          invoke: () => ran.add('app'),
          worksInPopups: true,
        ),
      }),
    );
    detail.requestFocus();
    await tester.pump();
    AppCommandState state() =>
        commands.bindingOf(AppCommandId.showMonth)!.read();
    expect(state().isEnabled, isTrue);
    expect(state().isChecked, isTrue);

    await openSheet(tester);
    expect(state().isEnabled, isFalse);
    expect(state().isChecked, isTrue);
    expect(answering(AppCommandId.showMonth), isNull);
    expect(answering(AppCommandId.closeWindow), 'app');
    await back(tester);
    expect(state().isEnabled, isTrue);
    expect(answering(AppCommandId.showMonth), 'detail');
  });

  testWidgets('the keys stay with the detail\'s page while the list goes into '
      'a folder and back', (tester) async {
    final detail = node();
    await openBoth(
      tester,
      list: page('list'),
      detail: page('detail', field: detail),
    );
    detail.requestFocus();
    await tester.pump();
    shell.cover(page('folder'), from: ShellColumn.list);
    await tester.pumpAndSettle();
    expect(answering(), 'detail');
    shell.controller.leaveToFirst(ShellColumn.list);
    await tester.pumpAndSettle();
    expect(shell.controller.stackOf(ShellColumn.list), hasLength(1));
    expect(detail.hasFocus, isTrue);
    expect(answering(), 'detail');
  });

  testWidgets('disabled on the page with the keys, a command does not run on '
      'the one beside it', (tester) async {
    final detail = node();
    await openBoth(
      tester,
      list: page('list'),
      detail: page('detail', field: detail, enabled: false),
    );
    expect(answering(), 'list');
    detail.requestFocus();
    await tester.pump();
    expect(answering(), isNull);
  });

  testWidgets('a page answers before what no page publishes, whichever came '
      'last', (tester) async {
    await shell.pump(tester);
    await open(tester, calendarPlace, page('calendar'));
    final withdraw = commands.publish({AppCommandId.save: run('shell')});
    addTearDown(withdraw);
    expect(answering(), 'calendar');
    await open(tester, recentPlace);
    expect(answering(), 'shell');
  });

  testWidgets('a rebuild brings its new handlers', (tester) async {
    late StateSetter rebuild;
    var name = 'first';
    await shell.pump(tester);
    await open(
      tester,
      calendarPlace,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return page(name);
        },
      ),
    );
    expect(answering(), 'first');
    rebuild(() => name = 'second');
    await tester.pump();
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
