import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/shell_controller.dart';

/// The controller alone, over a bare navigator: what it places, what it
/// leaves to the root, and what a caller that awaits a page hears.
void main() {
  const calendar = NavDestination(NavDestinationKind.calendar);
  const alerts = NavDestination(NavDestinationKind.alerts);
  const page = SizedBox(key: ValueKey('page'));
  const root = SizedBox(key: ValueKey('root'));

  late ShellController shell;

  /// Stands for the mounted widget's state.
  const mounted = 'mounted';

  setUp(() => shell = ShellController(root: root));
  tearDown(() => shell.dispose());

  Route<void> blank() => PageRouteBuilder<void>(
    pageBuilder: (context, animation, secondaryAnimation) =>
        const SizedBox.shrink(),
  );

  /// Attaches [shell] to a home route, and answers its navigator.
  Future<NavigatorState> mount(WidgetTester tester) async {
    final home = blank() as ModalRoute<void>;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(onGenerateRoute: (_) => home),
      ),
    );
    shell.attach(mounted, home);
    return tester.state<NavigatorState>(find.byType(Navigator));
  }

  Widget shown() => shell.stackOf(ShellColumn.detail).single.page;

  test('the ten places of the sidebar are sections, and nothing else is '
      'placed yet', () {
    expect(shellPlaces.keys, {
      NavDestinationKind.calendar,
      NavDestinationKind.calendarOverview,
      NavDestinationKind.calendarReport,
      NavDestinationKind.calendarChecks,
      NavDestinationKind.calendarCategories,
      NavDestinationKind.alerts,
      NavDestinationKind.allNotes,
      NavDestinationKind.recentNotes,
      NavDestinationKind.counterManagement,
      NavDestinationKind.charts,
    });
    for (final rule in shellPlaces.values) {
      for (final from in [null, ...ShellColumn.values]) {
        expect(rule(from), PagePlace.section);
      }
    }
  });

  testWidgets('starts at Root, with nothing to record', (tester) async {
    await mount(tester);

    expect(shell.section, isNull);
    expect(shell.path, isEmpty);
    expect(shell.revision, 0);
    expect(shown(), same(root));
    expect(shell.stackOf(ShellColumn.list), isEmpty);
  });

  testWidgets('a section replaces what the content shows and is the path', (
    tester,
  ) async {
    await mount(tester);
    var heard = 0;
    shell.addListener(() => heard++);

    expect(shell.place<void>(null, page, calendar, null), isNotNull);

    expect(shell.section, calendar);
    expect(shell.path, [calendar]);
    expect(shown(), same(page));
    expect((shell.revision, heard), (1, 1));

    shell.showRoot();

    expect(shell.section, isNull);
    expect(shell.path, isEmpty);
    expect(shown(), same(root));
    expect((shell.revision, heard), (2, 2));

    shell.showRoot();
    expect(heard, 2, reason: 'Root was already shown');
    expect(shell.revision, 3, reason: 'and was picked all the same');
  });

  testWidgets('a page with no rule, an unstamped one, and one a rule sends to '
      'the root are left to the root', (tester) async {
    shell.dispose();
    shell = ShellController(
      root: root,
      places: {
        NavDestinationKind.alerts: (_) => PagePlace.root,
        UnstampedPage.search: (_) => PagePlace.section,
      },
    );
    await mount(tester);

    expect(shell.place<void>(null, page, calendar, null), isNull);
    expect(shell.place<void>(null, page, alerts, null), isNull);
    expect(shell.place<void>(null, page, null, null), isNull);
    expect(
      shell.place<void>(null, page, null, UnstampedPage.search),
      isNull,
      reason: 'a section is found by its destination, and this has none',
    );
    expect(shell.revision, 0);
  });

  testWidgets('places nothing before it is mounted, after it is gone, or with '
      'a route over it (D4)', (tester) async {
    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);

    final navigator = await mount(tester);
    expect(shell.isInFront, isTrue);

    navigator.push(blank());
    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);

    navigator.pop();
    expect(shell.place<void>(null, page, calendar, null), isNotNull);

    shell.detach(mounted);
    expect(shell.place<void>(null, page, alerts, null), isNull);
    expect(shell.section, calendar);
  });

  testWidgets('places nothing under a popup, which is no page route (D4)', (
    tester,
  ) async {
    final navigator = await mount(tester);
    navigator.push(
      RawDialogRoute<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const SizedBox.shrink(),
      ),
    );

    expect(shell.isInFront, isFalse);
    expect(shell.place<void>(null, page, calendar, null), isNull);
    expect((shell.section, shell.revision), (null, 0));

    navigator.pop();
    expect(shell.place<void>(null, page, calendar, null), isNotNull);
    await tester.pumpAndSettle();
  });

  testWidgets('a shell that is gone does not detach the one mounted since', (
    tester,
  ) async {
    await mount(tester);
    final home = ModalRoute.of(tester.element(find.byType(SizedBox)))!;
    shell.attach('remounted', home);

    shell.detach(mounted);
    expect(shell.isInFront, isTrue);
    expect(shell.isHome(home), isTrue);

    shell.detach('remounted');
    expect(shell.isAttached, isFalse);
    expect(shell.isHome(home), isFalse);
  });

  testWidgets('a listener may place while it is told of a place', (
    tester,
  ) async {
    await mount(tester);
    final left = <String>[];
    var redirected = false;
    shell.addListener(() {
      if (redirected) return;
      redirected = true;
      shell
          .place<void>(null, root, alerts, null)!
          .then((_) => left.add('alerts'));
    });

    shell
        .place<void>(null, page, calendar, null)!
        .then((_) => left.add('calendar'));
    await tester.pump();

    expect(shell.section, alerts);
    expect(shell.stackOf(ShellColumn.detail), hasLength(1));
    expect(left, ['calendar']);

    shell.showRoot();
    await tester.pump();
    expect(left, ['calendar', 'alerts'], reason: 'each is told once');
  });

  testWidgets('the future completes with null once the page is replaced, and '
      'not before', (tester) async {
    await mount(tester);
    Object? answer = 'waiting';
    shell.place<String>(null, page, calendar, null)!.then((v) => answer = v);
    await tester.pump();
    expect(answer, 'waiting');

    shell.place<void>(null, root, alerts, null);
    await tester.pump();

    expect(answer, isNull);
  });

  testWidgets('the section already shown stays, and one of the same kind with '
      'other arguments replaces it', (tester) async {
    await mount(tester);
    final counters = NavDestination.counterManagement();
    final ofNote = NavDestination.counterManagement(noteId: 'n1');
    shell.place<void>(null, page, counters, null);

    var answered = false;
    shell.place<void>(null, root, counters, null)!.then((_) => answered = true);
    await tester.pump();

    expect(answered, isTrue, reason: 'nobody waits for a page not opened');
    expect(shown(), same(page));
    expect(shell.revision, 2, reason: 'picked twice, shown once');

    shell.place<void>(null, root, ofNote, null);

    expect(shell.section, ofNote);
    expect(shown(), same(root));
  });

  testWidgets("a section's only page is not left by going back", (
    tester,
  ) async {
    await mount(tester);
    shell.place<void>(null, page, calendar, null);

    expect(await shell.leaveTop(ShellColumn.detail), isFalse);
    expect(shell.section, calendar);
    expect(shell.revision, 1);
  });

  testWidgets('a rule hears the column that asked', (tester) async {
    final asked = <ShellColumn?>[];
    shell.dispose();
    shell = ShellController(
      root: root,
      places: {
        NavDestinationKind.alerts: (from) {
          asked.add(from);
          return PagePlace.root;
        },
      },
    );
    late BuildContext seated;
    late BuildContext outside;
    final home =
        PageRouteBuilder<void>(
              pageBuilder: (context, animation, secondaryAnimation) {
                outside = context;
                return ShellSeat(
                  seat: ColumnSeat(shell, ShellColumn.list, ColumnEntry(root)),
                  child: Builder(
                    builder: (context) {
                      seated = context;
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            )
            as ModalRoute<void>;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(onGenerateRoute: (_) => home),
      ),
    );
    shell.attach(mounted, home);

    shell.place<void>(seated, page, alerts, null);
    shell.place<void>(outside, page, alerts, null);
    shell.place<void>(null, page, alerts, null);

    expect(asked, [ShellColumn.list, null, null]);
  });
}
