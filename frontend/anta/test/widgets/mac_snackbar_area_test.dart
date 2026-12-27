import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_spacing.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/utils/custom_snackbar.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../support/mac_layout_variant.dart';
import 'support/shell_harness.dart';

/// Where a message sits on the Mac (D20 of `docs/macos-seam.md`): in the
/// middle of what raised it, the content for a seated page and the window for
/// whatever lies over it, for as long as it shows.
void main() {
  const wide = Size(1280, 800);
  const message = 'Saved';
  late ShellHarness shell;

  setUp(() => shell = ShellHarness());

  final body = find.byType(OverlaySnackbarBody);
  final root = find.text('page root');

  Rect bar(WidgetTester tester) => tester.getRect(
    find.descendant(of: body, matching: find.byType(PhysicalModel)),
  );

  double contentStart() => shell.controller.contentStart.value;

  double contentCentre(Size window) =>
      contentStart() + (window.width - contentStart()) / 2;

  Future<void> raise(WidgetTester tester, Finder from) async {
    CustomSnackbar.show(tester.element(from), message);
    await tester.pump();
    expect(body, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  }

  final close = find.descendant(of: body, matching: find.byType(IconButton));

  Future<void> openPanel(WidgetTester tester) async {
    unawaited(
      showFormSheet<void>(
        tester.element(root),
        kind: FormSheetKind.subSheet,
        builder: (_) => const SizedBox(height: 300, child: Text('panel')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsIdentifier(SemanticsIds.panel), findsOneWidget);
  }

  Future<void> pushOver(WidgetTester tester) async {
    unawaited(
      shell.navigator.push<void>(
        MaterialPageRoute(builder: (_) => const StubPage('over')),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('beside the sidebar a message is in the middle of the content', () {
    testWidgets("a seated page's", (tester) async {
      await shell.pump(tester, surface: wide);
      expect(contentStart(), isPositive);
      await raise(tester, root);
      expect(bar(tester).center.dx, contentCentre(wide));
      expect(bar(tester).width, ShellMetrics.snackbarMaxWidth);
      expect(bar(tester).bottom, wide.height - AppSpacing.lg);
    });

    testWidgets("a page's own context and one in its body say it in one "
        'place, and so do hosts taken from them', (tester) async {
      await shell.pump(tester, surface: wide);
      final page = tester.element(find.byType(StubPage));
      final inside = tester.element(root);
      expect(
        identical(Scaffold.of(page), Scaffold.of(inside)),
        isFalse,
        reason: "the page's context lies above its own Scaffold",
      );
      for (final (name, raise) in [
        ('the page', () => CustomSnackbar.show(page, message)),
        ('its body', () => CustomSnackbar.show(inside, message)),
        (
          "the page's host",
          () => CustomSnackbar.hostOf(page).showError(message),
        ),
        (
          "its body's host",
          () => CustomSnackbar.hostOf(inside).showError(message),
        ),
      ]) {
        raise();
        await tester.pump();
        expect(body, findsOneWidget, reason: name);
        expect(bar(tester).center.dx, contentCentre(wide), reason: name);
        expect(bar(tester).bottom, wide.height - AppSpacing.lg, reason: name);
        OverlaySnackbar.hide();
        await tester.pump();
      }
    });

    testWidgets("a list column's, which is narrower than the bar", (
      tester,
    ) async {
      shell = ShellHarness(
        places: {
          NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
          NavDestinationKind.note: (_) => PagePlace.detail,
        },
      );
      await shell.pump(tester, surface: wide);
      unawaited(shell.open(allNotesPlace));
      unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
      await tester.pumpAndSettle();
      final list = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.shellList),
      );
      expect(list.width, ShellMetrics.listWidth);
      expect(find.text('page note'), findsOneWidget);

      await raise(tester, find.text('page allNotes'));
      expect(bar(tester).width, ShellMetrics.snackbarMaxWidth);
      expect(bar(tester).center.dx, contentCentre(wide));
      expect(bar(tester).center.dx, isNot(list.center.dx));
    });

    testWidgets("the sidebar's own", (tester) async {
      await shell.pump(tester, surface: wide);
      await raise(tester, find.byType(AppSidebar));
      expect(bar(tester).center.dx, contentCentre(wide));
    });

    testWidgets("a share notice's, whose context is the home route's", (
      tester,
    ) async {
      await shell.pump(tester, surface: wide);
      final home =
          AppNavigator.routeObserver.pageRoutes.single as ModalRoute<dynamic>;
      CustomSnackbar.show(home.subtreeContext!, message);
      await tester.pump();
      expect(bar(tester).center.dx, contentCentre(wide));
    });

    testWidgets("the navigator's, for a page that has left, and that of a host "
        'taken from it', (tester) async {
      await shell.pump(tester, surface: wide);
      final navigator = shell.navigator.context;
      for (final raise in [
        () => CustomSnackbar.show(navigator, message),
        () => CustomSnackbar.hostOf(navigator).showError(message),
      ]) {
        raise();
        await tester.pump();
        expect(body, findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(bar(tester).center.dx, contentCentre(wide));
        OverlaySnackbar.hide();
        await tester.pump();
      }
    });

    testWidgets("a seated page's while a panel is over it, and in front of the "
        'panel', (tester) async {
      await shell.pump(tester, surface: wide);
      await openPanel(tester);
      await raise(tester, root);
      expect(contentStart(), isPositive);
      expect(bar(tester).center.dx, contentCentre(wide));
      expect(bar(tester).bottom, wide.height - AppSpacing.lg);
      await tester.tap(close);
      await tester.pump();
      expect(body, findsNothing);
      expect(find.bySemanticsIdentifier(SemanticsIds.panel), findsOneWidget);
    });

    testWidgets('one a panel is opened over: it stays where it is, in front of '
        'the panel', (tester) async {
      await shell.pump(tester, surface: wide);
      await raise(tester, root);
      final alone = bar(tester);
      await openPanel(tester);
      expect(bar(tester), alone);
      await tester.tap(close);
      await tester.pump();
      expect(body, findsNothing);
      expect(find.bySemanticsIdentifier(SemanticsIds.panel), findsOneWidget);
    });

    testWidgets('until one of the window takes its place', (tester) async {
      await shell.pump(tester, surface: wide);
      await raise(tester, root);
      expect(bar(tester).center.dx, contentCentre(wide));
      await openPanel(tester);

      CustomSnackbar.show(
        tester.element(find.text('panel')),
        'Another',
        overSheet: true,
      );
      await tester.pump();
      expect(body, findsOneWidget);
      expect(find.text(message), findsNothing);
      expect(contentStart(), isPositive);
      expect(bar(tester).center.dx, wide.width / 2);
    });
  });

  testWidgets('it is one height with an action and without, its ✕ the '
      "toolbar's button", (tester) async {
    await shell.pump(tester, surface: wide);
    await raise(tester, root);
    expect(bar(tester).height, 48);
    expect(
      tester.getSize(close),
      const Size.square(ShellMetrics.toolbarButtonSize),
    );
    expect(
      tester.getSize(find.byIcon(Icons.close)),
      const Size.square(ShellMetrics.snackbarCloseGlyph),
    );

    CustomSnackbar.showWithAction(
      tester.element(root),
      message: message,
      actionLabel: 'Undo',
      onAction: () {},
    );
    await tester.pump();
    expect(bar(tester).height, 48);
  });

  testWidgets('without the sidebar it is in the middle of the window', (
    tester,
  ) async {
    await shell.pump(tester, surface: wide);
    shell.controller.isSidebarHidden.value = true;
    await tester.pump();
    await raise(tester, root);
    expect(bar(tester).center.dx, wide.width / 2);
  });

  testWidgets('before the shell is mounted it is in the middle of the window, '
      'whatever box its page is in', (tester) async {
    useMacLayout(tester, surface: wide);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Align(
          alignment: Alignment.centerRight,
          child: SizedBox(width: 700, child: StubPage('root')),
        ),
      ),
    );
    expect(AppNavigator.shell, isNull);
    await raise(tester, root);
    expect(bar(tester).center.dx, wide.width / 2);
    expect(bar(tester).width, ShellMetrics.snackbarMaxWidth);
  });

  testWidgets('it moves with the sidebar while it shows', (tester) async {
    await shell.pump(tester, surface: wide);
    await raise(tester, root);
    final beside = bar(tester);

    shell.controller.isSidebarHidden.value = true;
    await tester.pumpAndSettle();
    expect(bar(tester).center.dx, wide.width / 2);
    expect(bar(tester).bottom, beside.bottom);

    shell.controller.isSidebarHidden.value = false;
    await tester.pumpAndSettle();
    expect(contentStart(), isPositive);
    expect(bar(tester), beside);
  });

  testWidgets('it follows a window made narrower, and narrows with it', (
    tester,
  ) async {
    await shell.pump(tester, surface: wide);
    await raise(tester, root);

    for (final window in const [
      Size(ShellMetrics.foldWidth, 700),
      Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
      // Under what the window allows: only there is it narrower than the bar.
      Size(460, ShellMetrics.windowMinHeight),
    ]) {
      tester.view.physicalSize = window;
      await tester.pumpAndSettle();
      final rect = bar(tester);
      final room = window.width - contentStart() - 2 * AppSpacing.lg;
      expect(rect.center.dx, contentCentre(window), reason: '$window');
      expect(
        rect.width,
        room < ShellMetrics.snackbarMaxWidth
            ? room
            : ShellMetrics.snackbarMaxWidth,
        reason: '$window',
      );
      expect(rect.bottom, window.height - AppSpacing.lg, reason: '$window');
    }
    expect(bar(tester).width, lessThan(ShellMetrics.snackbarMaxWidth));
  });

  group('over the shell it is in the middle of the window, though the sidebar '
      'stands beneath', () {
    testWidgets("a page's", (tester) async {
      await shell.pump(tester, surface: wide);
      await pushOver(tester);
      await raise(tester, find.text('page over'));
      expect(contentStart(), isPositive);
      expect(bar(tester).center.dx, wide.width / 2);
    });

    testWidgets("a panel's, by its own context or by that of the page "
        'beneath it', (tester) async {
      await shell.pump(tester, surface: wide);
      await openPanel(tester);

      for (final from in [find.text('panel'), root]) {
        CustomSnackbar.show(tester.element(from), message, overSheet: true);
        await tester.pump();
        expect(contentStart(), isPositive);
        expect(bar(tester).center.dx, wide.width / 2);
        expect(
          bar(tester).bottom,
          wide.height - OverlaySnackbar.sheetBottomOffset,
        );
      }

      OverlaySnackbar.show(tester.element(find.text('panel')), message);
      await tester.pump();
      expect(bar(tester).center.dx, wide.width / 2);
    });

    testWidgets("the navigator's, for a page that has left", (tester) async {
      await shell.pump(tester, surface: wide);
      await pushOver(tester);
      CustomSnackbar.show(shell.navigator.context, message);
      await tester.pump();
      expect(contentStart(), isPositive);
      expect(bar(tester).center.dx, wide.width / 2);
    });
  });

  group('a popover', () {
    // Late: the finder may only be made while a test runs.
    late final popover = find.bySemanticsIdentifier(SemanticsIds.popover);
    const start = Offset(20, 300);
    const end = Offset(900, 300);

    /// Shows a page with a button at each of [at], which open a popover of
    /// [height], at the text [zoom] of the View menu. It is the Calendar's, for
    /// Root's stands in a column of its own beside an empty one.
    Future<void> pump(
      WidgetTester tester,
      List<Offset> at, {
      double height = 600,
      double zoom = 1,
    }) async {
      await shell.pump(
        tester,
        surface: wide,
        builder: (_, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: zoom,
          maxScaleFactor: zoom,
          child: child!,
        ),
      );
      unawaited(
        shell.open(calendarPlace, page: _AnchorPage(at: at, height: height)),
      );
      await tester.pumpAndSettle();
    }

    Future<Rect> open(WidgetTester tester, [int which = 0]) async {
      await tester.tap(find.text('open $which'));
      await tester.pumpAndSettle();
      return tester.getRect(popover);
    }

    /// Between which two edges a bar beside [place] is centred: the wider part
    /// of the pages it leaves.
    double centreBeside(Rect place) => place.left < wide.width / 2
        ? (place.right + 8 + wide.width - AppSpacing.lg) / 2
        : (contentStart() + AppSpacing.lg + place.left - 8) / 2;

    for (final (name, at) in [('the start', start), ('the end', end)]) {
      testWidgets('that reaches down to it, at $name of the pages, has it '
          'beside itself, and it stays there', (tester) async {
        await pump(tester, [at]);
        final place = await open(tester);
        CustomSnackbar.show(
          tester.element(find.text('beside')),
          message,
          overSheet: true,
        );
        await tester.pump();
        final beside = bar(tester);
        expect(beside.overlaps(place), isFalse);
        expect(beside.center.dx, centreBeside(place));
        expect(beside.width, ShellMetrics.snackbarMaxWidth);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(popover, findsNothing);
        expect(bar(tester), beside);
      });
    }

    testWidgets('that ends over it leaves it in the middle of the content', (
      tester,
    ) async {
      await pump(tester, [start], height: 200);
      final place = await open(tester);
      await raise(tester, root);
      expect(place.bottom, lessThan(bar(tester).top));
      expect(bar(tester).center.dx, contentCentre(wide));
    });

    for (final (zoom, isBeside) in [(1.0, false), (2.0, true)]) {
      testWidgets('that ends ${isBeside ? 'less' : 'more'} than three lines of '
          'text over it at the zoom $zoom has it '
          '${isBeside ? 'beside itself' : 'there too'}', (tester) async {
        await pump(tester, [start], height: 380, zoom: zoom);
        final place = await open(tester);
        final above = wide.height - AppSpacing.lg - place.bottom;
        expect(above, inInclusiveRange(ShellMetrics.snackbarRoom + 30, 130));
        await raise(tester, root);
        expect(
          bar(tester).center.dx,
          isBeside ? centreBeside(place) : contentCentre(wide),
        );
      });
    }

    testWidgets('has it follow the window, in the content once it has closed', (
      tester,
    ) async {
      await pump(tester, [end]);
      await open(tester);
      await raise(tester, root);
      const narrower = Size(1240, 800);
      tester.view.physicalSize = narrower;
      await tester.pumpAndSettle();
      final place = tester.getRect(popover);
      expect(bar(tester).center.dx, centreBeside(place));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(bar(tester).center.dx, centreBeside(place));
      for (final window in const [
        Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
        wide,
      ]) {
        tester.view.physicalSize = window;
        await tester.pumpAndSettle();
        expect(bar(tester).center.dx, contentCentre(window));
        expect(bar(tester).right, lessThan(window.width));
      }
    });

    testWidgets('that opens while it shows has it go beside itself, and so has '
        'the next', (tester) async {
      await pump(tester, [start, end]);
      await raise(tester, root);
      expect(bar(tester).center.dx, contentCentre(wide));
      final first = await open(tester);
      expect(bar(tester).center.dx, centreBeside(first));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(bar(tester).center.dx, centreBeside(first));
      final next = await open(tester, 1);
      expect(next.left, isNot(first.left));
      expect(bar(tester).center.dx, centreBeside(next));
      expect(bar(tester).overlaps(next), isFalse);
    });

    testWidgets('that has closed is nothing to the next one', (tester) async {
      await pump(tester, [start]);
      await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await raise(tester, root);
      expect(bar(tester).center.dx, contentCentre(wide));
    });

    testWidgets('has it follow the sidebar', (tester) async {
      await pump(tester, [end]);
      final place = await open(tester);
      await raise(tester, root);
      final beside = bar(tester).center.dx;
      expect(beside, centreBeside(place));
      shell.controller.isSidebarHidden.value = true;
      await tester.pumpAndSettle();
      expect(contentStart(), 0);
      expect(bar(tester).center.dx, lessThan(beside));
      expect(bar(tester).center.dx, centreBeside(tester.getRect(popover)));
    });
  });

  testWidgets("a host keeps its page's area after the page has left", (
    tester,
  ) async {
    await shell.pump(tester, surface: wide);
    unawaited(shell.open(calendarPlace));
    await tester.pumpAndSettle();
    final page = tester.element(find.text('page calendar'));
    final host = CustomSnackbar.hostOf(page);
    shell.controller.showRoot();
    await tester.pumpAndSettle();
    expect(page.mounted, isFalse);
    expect(shell.controller.section, isNull);

    // What is in front has no say in it either.
    await pushOver(tester);
    host.showError(message);
    await tester.pump();
    expect(bar(tester).center.dx, contentCentre(wide));
    expect(bar(tester).center.dx, isNot(wide.width / 2));
  });

  for (final resizes in [true, false]) {
    testWidgets('without the Mac layout a page that '
        '${resizes ? 'resizes has its Scaffold carry it' : 'does not resize '
                  'has it in the overlay, across the window'}', (tester) async {
      tester.view
        ..physicalSize = wide
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Set and still not asked.
      final controller = ShellController(root: const StubPage('root'))
        ..contentStartsAt(ShellMetrics.sidebarZoneWidth);
      AppNavigator.shell = controller;
      addTearDown(() {
        AppNavigator.shell = null;
        controller.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: resizes,
            body: const Text('page root'),
          ),
        ),
      );
      CustomSnackbar.show(tester.element(root), message);
      await tester.pump();
      expect(find.byType(SnackBar), resizes ? findsOneWidget : findsNothing);
      expect(body, resizes ? findsNothing : findsOneWidget);
      if (!resizes) {
        expect(bar(tester).left, AppSpacing.lg);
        expect(bar(tester).right, wide.width - AppSpacing.lg);
      }
    });
  }
}

/// A page with a small button at each of [at] that opens a popover of [height]
/// beside itself.
class _AnchorPage extends StatelessWidget {
  const _AnchorPage({required this.at, required this.height});

  final List<Offset> at;
  final double height;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        const Text('page root'),
        for (final (i, at) in at.indexed)
          Positioned(
            left: at.dx,
            top: at.dy,
            child: FormSheetAnchor(
              builder: (anchor, _) => GestureDetector(
                onTap: () => showFormSheet<void>(
                  anchor,
                  kind: FormSheetKind.subSheet,
                  anchor: anchor,
                  builder: (_) =>
                      SizedBox(height: height, child: const Text('beside')),
                ),
                child: Text('open $i', style: const TextStyle(fontSize: 6)),
              ),
            ),
          ),
      ],
    ),
  );
}
