import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/click_areas.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../support/mac_layout_variant.dart';
import 'support/shell_harness.dart';

/// Where a click has opened a panel or a dialog, or closed one, or brought a
/// page into its column, the rest of its run presses nothing: not in what
/// came, and not in what stands there now.
void main() {
  /// In the middle of the window, where a panel and a dialog stand, and beside
  /// them.
  const middle = Offset(640, 400);
  const beside = Offset(40, 400);
  const between = Duration(milliseconds: 100);
  const variant = MacLayoutVariant();

  late final panels = find.bySemanticsIdentifier(SemanticsIds.panel);
  late final popovers = find.bySemanticsIdentifier(SemanticsIds.popover);
  late final dialogs = find.byType(Dialog);

  /// What was pressed, in order.
  final pressed = <String>[];
  setUp(pressed.clear);

  /// A button named [name] as large as it may be, which does [then].
  Widget button(String name, {double? height, VoidCallback? then}) => InkWell(
    onTap: () {
      pressed.add(name);
      then?.call();
    },
    child: SizedBox(width: double.infinity, height: height),
  );

  /// The app as `main.dart` mounts it, as far as clicks go, over a page that
  /// is one button.
  Future<void> mount(
    WidgetTester tester,
    void Function(BuildContext context) onPressed,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [SecondClickArea.routes],
        builder: (_, child) => SecondClickArea(child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              autofocus: true,
              onPressed: () {
                pressed.add('page');
                onPressed(context);
              },
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void openPanel(BuildContext context, Widget content) => unawaited(
    showFormSheet<void>(
      context,
      kind: FormSheetKind.subSheet,
      builder: (_) => content,
    ),
  );

  void openDialog(BuildContext context, {VoidCallback? then}) => unawaited(
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: button(
          'dialog',
          height: 200,
          then: () => Navigator.of(context).pop(),
        ),
      ),
    ),
  );

  /// One click with the test's own time, and the frame after it.
  Future<void> click(
    WidgetTester tester,
    Offset at, {
    PointerDeviceKind kind = PointerDeviceKind.mouse,
  }) async {
    final time = Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    final gesture = await tester.createGesture(kind: kind);
    await gesture.down(at, timeStamp: time);
    await gesture.up(timeStamp: time);
    if (kind == PointerDeviceKind.mouse) await gesture.removePointer();
    await tester.pump();
  }

  /// A click, and [again] more in a hand's pace.
  Future<void> clicks(WidgetTester tester, Offset at, {int again = 1}) async {
    await click(tester, at);
    for (var i = 0; i < again; i++) {
      await tester.pump(between);
      await click(tester, at);
    }
  }

  /// Past any pair, with whatever moves come to rest.
  Future<void> rest(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(SecondClick.timeout + between);
  }

  group('a panel that a click opens', () {
    for (final (name, height) in [
      ('a row of it', 600.0),
      ('the ground beside it', 120.0),
    ]) {
      testWidgets('neither the second of the run nor the third presses $name', (
        tester,
      ) async {
        await mount(
          tester,
          (context) => openPanel(context, button('row', height: height)),
        );
        await clicks(tester, middle, again: 2);
        await tester.pumpAndSettle();
        expect(panels, findsOneWidget);
        expect(pressed, ['page']);
      }, variant: variant);
    }

    testWidgets('a click that comes after them acts', (tester) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 600)),
      );
      await clicks(tester, middle);
      await rest(tester);
      await click(tester, middle);
      expect(pressed, ['page', 'row']);
    }, variant: variant);

    testWidgets('one elsewhere acts at once: on a row, on the ground', (
      tester,
    ) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 600)),
      );
      await click(tester, middle);
      await tester.pump(between);
      await click(tester, middle + const Offset(40, 0));
      expect(pressed, ['page', 'row']);
      await tester.pump(between);
      await click(tester, beside);
      await tester.pumpAndSettle();
      expect(panels, findsNothing);
      expect(pressed, ['page', 'row']);
    }, variant: variant);

    testWidgets('a pair in one that stands presses twice', (tester) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 600)),
      );
      await click(tester, middle);
      await rest(tester);
      await clicks(tester, middle);
      expect(pressed, ['page', 'row', 'row']);
    }, variant: variant);

    testWidgets('a click a tenth of a second after a key opened it acts', (
      tester,
    ) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 600)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(between);
      expect(panels, findsOneWidget);
      await click(tester, middle);
      expect(pressed, ['page', 'row']);
    }, variant: variant);

    testWidgets('the second leaves the keys with the field that has them', (
      tester,
    ) async {
      await mount(
        tester,
        (context) => openPanel(
          context,
          const Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [TextField(autofocus: true), SizedBox(height: 500)],
            ),
          ),
        ),
      );
      await click(tester, middle);
      await tester.pump(between);
      final focused = FocusManager.instance.primaryFocus;
      expect(
        focused?.context?.findAncestorWidgetOfExactType<TextField>(),
        isNotNull,
      );
      await click(tester, middle);
      expect(FocusManager.instance.primaryFocus, focused);
    }, variant: variant);

    testWidgets('two taps of a finger are no pair', (tester) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 600)),
      );
      await click(tester, middle, kind: PointerDeviceKind.touch);
      await tester.pump(between);
      await click(tester, middle, kind: PointerDeviceKind.touch);
      expect(pressed, ['page', 'row']);
    }, variant: variant);
  });

  group('a popover that a click opens', () {
    // The page's one button is as large as the window, so a popover stands
    // over a part of it: at the start, the middle one of its rows under this.
    const over = Offset(180, 100);

    Future<void> mountPopover(WidgetTester tester) => mount(
      tester,
      (context) => unawaited(
        showFormSheet<void>(
          context,
          kind: FormSheetKind.subSheet,
          anchor: context,
          builder: (_) => button('row', height: 300),
        ),
      ),
    );

    for (final (name, at) in [
      ('a row of it', over),
      ('the ground beside it', beside),
    ]) {
      testWidgets('neither the second of the run nor the third presses $name', (
        tester,
      ) async {
        await mountPopover(tester);
        await clicks(tester, at, again: 2);
        await tester.pumpAndSettle();
        expect(popovers, findsOneWidget);
        expect(tester.getRect(popovers).contains(over), isTrue);
        expect(pressed, ['page']);

        await tester.pump(SecondClick.timeout);
        await click(tester, over);
        expect(pressed, ['page', 'row']);
      }, variant: variant);
    }

    testWidgets('and one beside it closes: the second of that run presses '
        'nothing under it', (tester) async {
      await mountPopover(tester);
      await click(tester, beside);
      await rest(tester);
      await clicks(tester, beside, again: 2);
      await tester.pumpAndSettle();
      expect(popovers, findsNothing);
      expect(pressed, ['page']);

      await tester.pump(SecondClick.timeout);
      await click(tester, beside);
      expect(pressed, ['page', 'page']);
    }, variant: variant);
  });

  testWidgets('a dialog that a click opens: the second presses neither its '
      'button nor the ground beside it', (tester) async {
    await mount(tester, openDialog);
    for (final at in [middle, beside]) {
      pressed.clear();
      await clicks(tester, at);
      await rest(tester);
      expect(dialogs, findsOneWidget);
      expect(pressed, ['page']);
      await click(tester, middle);
      await rest(tester);
      expect(dialogs, findsNothing);
    }
  }, variant: variant);

  group('the second presses nothing of what the first has uncovered:', () {
    testWidgets('the page under a panel left by its ground', (tester) async {
      await mount(
        tester,
        (context) => openPanel(context, button('row', height: 120)),
      );
      await click(tester, beside);
      await rest(tester);
      await clicks(tester, beside, again: 2);
      await tester.pumpAndSettle();
      expect(panels, findsNothing);
      expect(pressed, ['page']);

      await tester.pump(SecondClick.timeout);
      await click(tester, beside);
      expect(pressed, ['page', 'page']);
    }, variant: variant);

    testWidgets('the panel under a panel, which stays open', (tester) async {
      await mount(
        tester,
        (context) => openPanel(
          context,
          button(
            'row',
            height: 600,
            then: () => openPanel(context, button('upper', height: 600)),
          ),
        ),
      );
      await click(tester, beside);
      await rest(tester);
      await click(tester, middle);
      await rest(tester);
      expect(panels, findsNWidgets(2));
      await clicks(tester, beside);
      await tester.pumpAndSettle();
      expect(panels, findsOneWidget);
      expect(pressed, ['page', 'row']);
    }, variant: variant);

    testWidgets('the page under a dialog that the first has answered', (
      tester,
    ) async {
      await mount(tester, openDialog);
      await click(tester, middle);
      await rest(tester);
      await clicks(tester, middle);
      await tester.pumpAndSettle();
      expect(dialogs, findsNothing);
      expect(pressed, ['page', 'dialog']);
    }, variant: variant);

    testWidgets('the page under a panel that took itself away', (tester) async {
      await mount(
        tester,
        (context) => openPanel(
          context,
          Builder(
            builder: (context) => button(
              'row',
              height: 600,
              then: () =>
                  Navigator.of(context).removeRoute(ModalRoute.of(context)!),
            ),
          ),
        ),
      );
      await click(tester, middle);
      await rest(tester);
      await clicks(tester, middle);
      expect(panels, findsNothing);
      expect(pressed, ['page', 'row']);
    }, variant: variant);
  });

  group('a page that comes into a column', () {
    // In the list column, and in the detail beside it.
    const inList = Offset(400, 400);
    const inDetail = Offset(900, 400);

    /// A page that is one button, which does [then].
    Widget page(String name, [VoidCallback? then]) => Scaffold(
      body: button(name, height: double.infinity, then: then),
    );

    late ShellHarness shell;
    setUp(
      () => shell = ShellHarness(
        root: page('root'),
        places: {
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
        },
      ),
    );

    /// All notes in the list, a button that does [then].
    Future<void> openList(WidgetTester tester, VoidCallback then) async {
      await shell.pump(tester);
      unawaited(shell.open(allNotesPlace, page: page('list', then)));
      await tester.pump();
    }

    testWidgets('over the one that was clicked: the rest of the run presses '
        'nothing in it', (tester) async {
      await openList(
        tester,
        () => shell.cover(page('over'), from: ShellColumn.list),
      );
      await clicks(tester, inList, again: 2);
      expect(pressed, ['list']);
      await rest(tester);
      await click(tester, inList);
      expect(pressed, ['list', 'over']);
    });

    testWidgets('beside it: what was clicked is still there, and is pressed '
        'again', (tester) async {
      await openList(
        tester,
        () => unawaited(
          shell.open(
            NavDestination.note(noteId: 'n', folderId: 'f'),
            page: page('note'),
          ),
        ),
      );
      await clicks(tester, inList);
      expect(pressed, ['list', 'list']);
      await click(tester, inDetail);
      expect(pressed, ['list', 'list', 'note']);
    });

    testWidgets('by a key: a click a moment later acts', (tester) async {
      await openList(tester, () {});
      await click(tester, inList);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      shell.cover(page('over'), from: ShellColumn.list);
      await tester.pump();
      await click(tester, inList);
      expect(pressed.last, 'over');
    });

    testWidgets('beneath the one that was clicked, on the new road of a folder '
        'that was moved: that one is pressed again', (tester) async {
      final [parent, folder] = [
        for (final id in ['parent', 'folder'])
          NavDestination.folder(folderId: id, title: id),
      ];
      await shell.pump(tester);
      late final ColumnSeat seat;
      unawaited(
        shell.open(
          folder,
          page: page(
            'folder',
            () => shell.controller.takeRoad(seat, [
              (page: page('parent'), destination: parent),
            ]),
          ),
        ),
      );
      await tester.pump();
      seat = ColumnSeat(
        shell.controller,
        ShellColumn.list,
        shell.controller.stackOf(ShellColumn.list).single,
      );
      await clicks(tester, inList);
      expect(shell.controller.stackOf(ShellColumn.list), hasLength(2));
      expect(pressed, ['folder', 'folder']);
    });

    testWidgets('and one that goes does not count: two quick clicks on the '
        'way back are two steps', (tester) async {
      Widget over(String name) => page(
        name,
        () => unawaited(shell.controller.leaveTop(ShellColumn.list)),
      );
      await openList(tester, () {});
      shell.cover(over('second'), from: ShellColumn.list);
      shell.cover(over('third'), from: ShellColumn.list);
      await tester.pump();
      await clicks(tester, inList);
      expect(pressed, ['third', 'second']);
      expect(shell.controller.stackOf(ShellColumn.list), hasLength(1));
    });

    testWidgets('in a narrow window, by a row of the sidebar over it: the rest '
        'of the run presses nothing of what the sidebar uncovers', (
      tester,
    ) async {
      Offset at(String id) => tester.getCenter(find.bySemanticsIdentifier(id));
      // As high as it is for Root's row to be in sight without a scroll.
      await shell.pump(tester, surface: const Size(700, 800));
      unawaited(shell.open(calendarPlace, page: page('calendar')));
      await tester.pump();
      await click(tester, at(SemanticsIds.shellSidebarShow));
      await rest(tester);
      final row = at(SemanticsIds.sidebarRoot);
      await clicks(tester, row, again: 5);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.sidebarRoot),
        findsNothing,
      );
      expect(shell.controller.section, isNull, reason: 'Root is there');
      expect(pressed, isEmpty);
      await rest(tester);
      await click(tester, row);
      expect(pressed, ['root']);
    });
  });

  testWidgets('a second click where the first has opened a menu elsewhere '
      'closes it, as the system does', (tester) async {
    await mount(
      tester,
      (context) => unawaited(
        showFormMenu<int>(
          context,
          at: const Offset(900, 100),
          isChoice: false,
          selected: null,
          menuWidth: 200,
          items: const [FormMenuItem(value: 1, label: 'one')],
        ),
      ),
    );
    await click(tester, middle);
    await tester.pump(between);
    expect(find.text('one'), findsOneWidget);
    await click(tester, middle);
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(pressed, ['page']);
  }, variant: variant);

  testWidgets('a pair on a page that opens nothing presses twice', (
    tester,
  ) async {
    await mount(tester, (_) {});
    await clicks(tester, middle);
    expect(pressed, ['page', 'page']);
  }, variant: variant);

  testWidgets('off the Mac layout there is no area and nobody listens', (
    tester,
  ) async {
    await mount(tester, openDialog);
    expect(find.byType(FollowingClickArea), findsNothing);
    final run = SecondClick.instance.run;
    final page = tester.getCenter(find.byType(TextButton));
    await clicks(tester, page);
    await tester.pumpAndSettle();
    expect(pressed, ['page', 'dialog']);
    expect(dialogs, findsNothing);
    expect(SecondClick.instance.run, run);
  });
}
