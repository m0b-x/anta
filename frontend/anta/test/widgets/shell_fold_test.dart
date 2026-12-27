import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/toolbar_ends.dart';

import '../services/pairing_support.dart';
import '../support/mac_layout_variant.dart';
import 'support/shell_harness.dart';

typedef _Go = Future<void> Function(WidgetTester tester, TestGesture mouse);

/// The Mac's sidebar as it folds: beside the content, away, and over it; what
/// it reserves on the toolbar line, who has the keys then, and the menu's
/// command.
void main() {
  const wide = Size(1280, 800);
  const narrow = Size(900, 700);
  const inline = ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline;
  final l10n = AppLocalizationsEn();
  late ShellHarness shell;
  late ValueNotifier<double> inset;

  setUp(() {
    shell = ShellHarness();
    inset = ValueNotifier<double>(79);
  });
  tearDown(() => inset.dispose());

  Finder id(String id) => find.bySemanticsIdentifier(id);
  // Late: a finder by id wants the semantics a running test has.
  late final show = id(SemanticsIds.shellSidebarShow);
  late final hide = id(SemanticsIds.sidebarHide);
  final sidebar = find.byType(AppSidebar);

  Future<void> pump(WidgetTester tester, Size surface) =>
      shell.pump(tester, surface: surface, leadingInset: inset);

  Future<void> resize(WidgetTester tester, Size surface) async {
    tester.view.physicalSize = surface;
    await tester.pump();
  }

  Future<void> bringOver(WidgetTester tester) async {
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(sidebar), Offset.zero);
  }

  double leadingEnd(WidgetTester tester, {String page = 'root'}) =>
      ToolbarEnds.of(tester.element(find.text('page $page'))).leading;

  /// The two columns Root has, which are all there is beside the sidebar.
  Rect content(WidgetTester tester) => tester
      .getRect(id(SemanticsIds.shellList))
      .expandToInclude(tester.getRect(id(SemanticsIds.shellDetail)));

  AppCommandBinding command() =>
      AppCommands.instance.bindingOf(AppCommandId.hideSidebar)!;

  testWidgets('beside the content where there is room, until it is hidden and '
      'after it is shown, at once and with the page as it was', (tester) async {
    await pump(tester, wide);
    final page = tester.element(find.text('page root'));
    expect(content(tester).left, inline);
    expect(leadingEnd(tester), 0);
    expect(shell.controller.contentStart.value, inline);
    expect(show, findsNothing);
    final button = tester.getRect(hide);
    expect(button.size, const Size.square(ShellMetrics.toolbarButtonSize));
    expect(button.center.dy, AppBarMetrics.toolbarHeight / 2);
    expect(
      button.right,
      ShellMetrics.sidebarInset +
          ShellMetrics.sidebarWidth -
          ShellMetrics.sidebarPadding.right,
    );

    await tester.tap(hide);
    await tester.pump();
    expect(sidebar, findsNothing);
    expect(content(tester), Offset.zero & wide);
    expect(leadingEnd(tester), 127);
    expect(shell.controller.contentStart.value, 0);
    expect(
      tester.getRect(show),
      const Rect.fromLTWH(
        91,
        12,
        ShellMetrics.toolbarButtonSize,
        ShellMetrics.toolbarButtonSize,
      ),
    );
    expect(
      tester.getSemantics(show).getSemanticsData().tooltip,
      l10n.menuShowSidebar,
    );

    await tester.tap(show);
    await tester.pump();
    expect(content(tester).left, inline);
    expect(leadingEnd(tester), 0);
    expect(
      tester.getSemantics(hide).getSemanticsData().tooltip,
      l10n.menuHideSidebar,
    );
    expect(tester.element(find.text('page root')), same(page));
  });

  testWidgets('only the leading column keeps clear, by whatever the window '
      'says of its buttons', (tester) async {
    shell = ShellHarness(
      places: {
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.note: (_) => PagePlace.detail,
      },
    );
    await pump(tester, narrow);
    unawaited(shell.open(allNotesPlace));
    unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
    await tester.pump();
    expect(leadingEnd(tester, page: 'allNotes'), 127);
    expect(leadingEnd(tester, page: 'note'), 0);

    // Full screen: the buttons are away.
    inset.value = 0;
    await tester.pump();
    expect(leadingEnd(tester, page: 'allNotes'), 48);
    expect(tester.getTopLeft(show).dx, ShellMetrics.sidebarShowStart);
  });

  testWidgets('away by itself in a narrow window, and back as it grows, '
      'unless the user hid it', (tester) async {
    await pump(tester, narrow);
    expect(sidebar, findsNothing);
    expect(content(tester), Offset.zero & narrow);

    await resize(tester, wide);
    expect(content(tester).left, inline);
    await tester.tap(hide);
    await tester.pump();
    await resize(tester, narrow);
    await resize(tester, wide);
    expect(sidebar, findsNothing);
    expect(show, findsOneWidget);
  });

  testWidgets('slides over a narrow window and moves nothing beneath it', (
    tester,
  ) async {
    await pump(tester, narrow);
    final beneath = tester.getRect(find.byType(StubPage));
    await tester.tap(show);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(sidebar).dx, isNegative);
    await tester.pump(ShellMetrics.sidebarSlide);
    expect(
      tester.getRect(sidebar),
      const Rect.fromLTWH(0, 0, ShellMetrics.sidebarZoneWidth, 700),
    );
    final card = tester.widget<Material>(
      find.descendant(of: sidebar, matching: find.byType(Material)).first,
    );
    expect(card.elevation, ShellMetrics.sidebarOverElevation);

    expect(tester.getRect(find.byType(StubPage)), beneath);
    expect(leadingEnd(tester), 127);
    expect(shell.controller.contentStart.value, 0);
  });

  group('over the content it closes', () {
    for (final (name, close) in [
      ('by its Hide button', (WidgetTester tester) => tester.tap(hide)),
      (
        'by Esc',
        (WidgetTester tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      ),
      (
        'by the menu command',
        (WidgetTester tester) async =>
            AppCommands.instance.invoke(AppCommandId.hideSidebar),
      ),
      (
        'by the row that is selected',
        (WidgetTester tester) => tester.tap(id(SemanticsIds.sidebarRoot)),
      ),
    ]) {
      testWidgets('$name, sliding out', (tester) async {
        await pump(tester, narrow);
        await bringOver(tester);
        await close(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(sidebar, findsOneWidget);
        await tester.pump(ShellMetrics.sidebarSlide);
        expect(sidebar, findsNothing);
        expect(shell.controller.isSidebarHidden.value, isFalse);
      });
    }

    testWidgets('by a click beside it, which reaches nothing beneath, nor '
        'does the second of a double click', (tester) async {
      var clicks = 0;
      shell = ShellHarness(
        root: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => clicks++,
            child: const SizedBox.expand(child: Text('page root')),
          ),
        ),
      );
      await pump(tester, narrow);
      await bringOver(tester);
      // Beside the sidebar, and on Root's list still.
      const beside = Offset(ShellMetrics.listWidth - 20, 400);
      await tester.tapAt(beside);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(beside);
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing);
      expect(clicks, 0);
      await tester.tapAt(beside);
      expect(clicks, 1);
    });

    testWidgets('by a row, which opens its page', (tester) async {
      await pump(tester, narrow);
      unawaited(shell.open(calendarPlace));
      await tester.pump();
      await bringOver(tester);
      await tester.tap(id(SemanticsIds.sidebarRoot));
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing);
      expect(shell.controller.section, isNull);
      expect(find.text('page root'), findsOneWidget);
    });

    testWidgets('but not by an Esc that the page takes, nor by one meant for '
        'a dialog', (tester) async {
      final field = FocusNode();
      addTearDown(field.dispose);
      var taken = 0;
      shell = ShellHarness(
        root: Scaffold(
          body: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () => taken++,
            },
            child: TextField(focusNode: field),
          ),
        ),
      );
      await pump(tester, narrow);
      field.requestFocus();
      await bringOver(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(taken, 1);
      expect(sidebar, findsOneWidget);

      unawaited(
        showDialog<void>(
          context: shell.navigator.context,
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
      expect(sidebar, findsOneWidget);
    });

    testWidgets('nor by one that ends what an input method composes', (
      tester,
    ) async {
      final field = TextEditingController();
      addTearDown(field.dispose);
      shell = ShellHarness(
        root: Scaffold(body: TextField(controller: field, autofocus: true)),
      );
      await pump(tester, narrow);
      await bringOver(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'にほ',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pump();
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
      await tester.pumpAndSettle();
      expect(sidebar, findsOneWidget);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '日本',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      await tester.pump();
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing);
    });

    testWidgets('as the window grows, to stand beside it, or to be away if '
        'the user had hidden it', (tester) async {
      await pump(tester, narrow);
      await bringOver(tester);
      await resize(tester, wide);
      expect(content(tester).left, inline);
      expect(sidebar, findsOneWidget);
      expect(find.byType(ModalBarrier).hitTestable(), findsNothing);
      await resize(tester, narrow);
      expect(sidebar, findsNothing, reason: 'it was not left over the content');

      shell.controller.isSidebarHidden.value = true;
      await tester.pump();
      await bringOver(tester);
      await resize(tester, wide);
      expect(sidebar, findsNothing);
      expect(content(tester).left, 0);
    });
  });

  testWidgets('one sidebar lasts through hiding, showing, every width and an '
      'opening over the content, with its scroll and its one sync bloc', (
    tester,
  ) async {
    var blocs = 0;
    final auth = FakeAuthService();
    GetIt.I.registerFactory<SyncBloc>(() {
      blocs++;
      return SyncBloc(authService: auth);
    });
    addTearDown(() async {
      await auth.dispose();
      await GetIt.I.reset();
    });
    const wideLow = Size(1280, 480);
    const narrowLow = Size(900, 480);
    final kept = find.byType(AppSidebar, skipOffstage: false);
    ScrollPosition scroll() => tester
        .state<ScrollableState>(
          find.descendant(
            of: kept,
            matching: find.byType(Scrollable, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .position;

    await pump(tester, wideLow);
    final element = tester.element(kept);
    // The list's foot, where the selected row stands: a sidebar that comes back
    // has nothing to bring into sight.
    final offset = scroll().maxScrollExtent;
    expect(offset, greaterThan(0));
    scroll().jumpTo(offset);
    await tester.pump();
    void expectKept(String when) {
      expect(tester.element(kept), same(element), reason: when);
      expect(scroll().pixels, offset, reason: when);
      expect(blocs, 1, reason: when);
    }

    /// Mounted and nothing more: not on screen, in no click's way, without
    /// the keys, a word to a screen reader or a running ticker.
    void expectAway(String when) {
      expectKept(when);
      expect(sidebar, findsNothing, reason: when);
      expect(kept.hitTestable(), findsNothing, reason: when);
      expect(id(SemanticsIds.sidebarList), findsNothing, reason: when);
      expect(TickerMode.valuesOf(element).enabled, isFalse, reason: when);
      expect(
        Focus.of(
          tester.element(
            find
                .descendant(
                  of: kept,
                  matching: find.byType(Icon, skipOffstage: false),
                  skipOffstage: false,
                )
                .last,
          ),
        ).canRequestFocus,
        isFalse,
        reason: when,
      );
    }

    await tester.tap(hide);
    await tester.pumpAndSettle();
    expectAway('hidden');
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    expect(TickerMode.valuesOf(element).enabled, isTrue);
    expectKept('shown');
    await resize(tester, narrowLow);
    await tester.pumpAndSettle();
    expectAway('narrow');
    await bringOver(tester);
    expectKept('over the content');
    await resize(tester, wideLow);
    await tester.pumpAndSettle();
    expect(content(tester).left, inline);
    expectKept('wide from over the content');
    await resize(tester, narrowLow);
    await bringOver(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expectAway('dismissed');
  });

  group("Hide Sidebar's tooltip goes with the sidebar", () {
    final tooltip = find.text(l10n.menuHideSidebar);

    Future<TestGesture> pointer(WidgetTester tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(600, 400));
      addTearDown(mouse.removePointer);
      return mouse;
    }

    for (final (name, seen, go) in <(String, bool, _Go)>[
      ('by the command', true, (_, _) async => command().invoke()),
      ('by it before it is seen', false, (_, _) async => command().invoke()),
      (
        'by a click shorter than its fade',
        true,
        (tester, mouse) async {
          await mouse.down(tester.getCenter(hide));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.up();
          await tester.pump(const Duration(milliseconds: 20));
        },
      ),
      ('by the window', true, (tester, _) => resize(tester, narrow)),
    ]) {
      testWidgets('$name, and opens again when it is back', (tester) async {
        await pump(tester, wide);
        final mouse = await pointer(tester);
        await mouse.moveTo(tester.getCenter(hide));
        await tester.pump(ShellMetrics.tooltipWait);
        if (seen) {
          await tester.pumpAndSettle();
          expect(tooltip, findsOneWidget);
        }

        await go(tester, mouse);
        await tester.pumpAndSettle();
        expect(sidebar, findsNothing);
        expect(tooltip, findsNothing);
        expect(
          Tooltip.dismissAllToolTips(),
          isFalse,
          reason: 'an open one takes every Escape',
        );
        expect(
          TickerMode.valuesOf(
            tester.element(find.byType(AppSidebar, skipOffstage: false)),
          ).enabled,
          isFalse,
        );

        await mouse.moveTo(const Offset(600, 400));
        shell.controller.isSidebarHidden.value = false;
        await resize(tester, wide);
        await tester.pumpAndSettle();
        await mouse.moveTo(tester.getCenter(hide));
        await tester.pump(ShellMetrics.tooltipWait);
        await tester.pumpAndSettle();
        expect(tooltip, findsOneWidget);
      });
    }

    testWidgets('from over the content', (tester) async {
      await pump(tester, narrow);
      await bringOver(tester);
      final mouse = await pointer(tester);
      await mouse.moveTo(tester.getCenter(hide));
      await tester.pump(ShellMetrics.tooltipWait);
      await tester.pumpAndSettle();
      expect(tooltip, findsOneWidget);

      command().invoke();
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing);
      expect(tooltip, findsNothing);
      expect(Tooltip.dismissAllToolTips(), isFalse);
    });
  });

  testWidgets('over the content alone its card has a line around it, in both '
      'themes', (tester) async {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      await tester.pumpWidget(const SizedBox.shrink());
      shell = ShellHarness();
      useMacLayout(tester, surface: wide);
      await tester.pumpWidget(shell.app(theme: theme, leadingInset: inset));
      await tester.pumpAndSettle();
      final line = find.byWidgetPredicate(
        (widget) => switch (widget) {
          DecoratedBox(
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(:final side),
            ),
          ) =>
            side ==
                BorderSide(
                  color: theme.colorScheme.outlineVariant,
                  width: ShellMetrics.sidebarOverEdge,
                ),
          _ => false,
        },
      );
      expect(line, findsNothing);

      await resize(tester, narrow);
      await bringOver(tester);
      expect(
        tester.getRect(line),
        tester.getRect(
          find.descendant(of: sidebar, matching: find.byType(Material)).first,
        ),
      );
      await tester.tap(hide);
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing, reason: 'the line takes no click');
    }
  });

  testWidgets('what an earlier launch kept is there in the first frame, and '
      'only a choice made with room for the sidebar is kept', (tester) async {
    SharedPreferences.setMockInitialValues({
      SettingsKeys.macSidebarHidden: true,
    });
    Future<bool?> kept() async => (await SharedPreferences.getInstance())
        .getBool(SettingsKeys.macSidebarHidden);
    final hidden = SidebarHidden();
    addTearDown(hidden.dispose);
    await hidden.restore();
    shell = ShellHarness(isSidebarHidden: hidden);

    await pump(tester, wide);
    expect(sidebar, findsNothing);
    expect(content(tester).left, 0);
    expect(show, findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);

    await resize(tester, narrow);
    await bringOver(tester);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(await kept(), isTrue);
    await resize(tester, wide);
    expect(sidebar, findsNothing);
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(await kept(), isFalse);

    await resize(tester, narrow);
    await bringOver(tester);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(await kept(), isFalse);
  });

  group('the keys', () {
    String? focused() => FocusManager.instance.primaryFocus?.debugLabel;

    Future<void> focusRow(WidgetTester tester) async {
      Focus.of(
        tester.element(
          find.descendant(
            of: id(SemanticsIds.sidebarRoot),
            matching: find.text(l10n.rootFolder),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<AppSidebar>(),
        isNotNull,
      );
    }

    testWidgets("of a sidebar that goes are the leading page's", (
      tester,
    ) async {
      await pump(tester, wide);
      await focusRow(tester);
      await tester.tap(hide);
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the list column');

      await tester.tap(show);
      await tester.pumpAndSettle();
      await focusRow(tester);
      await resize(tester, narrow);
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the list column', reason: 'by the window');

      await bringOver(tester);
      expect(focused(), 'Page in the list column', reason: 'not taken');
      await focusRow(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(focused(), 'Page in the list column', reason: 'by Esc');
    });

    testWidgets('are left where they are when it had none', (tester) async {
      final row = FocusNode(debugLabel: 'row');
      addTearDown(row.dispose);
      // No text field: one lets go of them itself at a click outside it.
      shell = ShellHarness(
        root: Focus(focusNode: row, child: const StubPage('root')),
      );
      await pump(tester, wide);
      row.requestFocus();
      await tester.pump();
      for (final button in [hide, show]) {
        await tester.tap(button, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(focused(), 'row');
      }
    });
  });

  group('the menu command', () {
    testWidgets('does as the buttons do, and is checked while the sidebar is '
        'away', (tester) async {
      await pump(tester, wide);
      expect(command().isChecked(), isFalse);
      command().invoke();
      await tester.pump();
      expect(sidebar, findsNothing);
      expect(command().isChecked(), isTrue);
      command().invoke();
      await tester.pump();
      expect(sidebar, findsOneWidget);

      await resize(tester, narrow);
      expect(command().isChecked(), isTrue);
      command().invoke();
      await tester.pumpAndSettle();
      expect(sidebar, findsOneWidget);
      expect(command().isChecked(), isFalse);
    });

    testWidgets('says each change, and is off while something is over the '
        'shell', (tester) async {
      var told = 0;
      void tell() => told++;
      AppCommands.instance.addListener(tell);
      addTearDown(() => AppCommands.instance.removeListener(tell));

      Future<void> tells(String what, FutureOr<void> Function() change) async {
        told = 0;
        await change();
        await tester.pumpAndSettle();
        expect(told, isPositive, reason: what);
      }

      await pump(tester, wide);
      await tells('hidden', () => tester.tap(hide));
      await tells('shown', () => tester.tap(show));
      await tells('narrow', () => resize(tester, narrow));
      await tells('over', () => tester.tap(show));
      await tells('closed', () => tester.tap(hide));
      expect(command().isEnabled(), isTrue);
      await tells(
        'a dialog',
        () => unawaited(
          showDialog<void>(
            context: shell.navigator.context,
            builder: (_) => const AlertDialog(content: Text('dialog')),
          ),
        ),
      );
      expect(command().isEnabled(), isFalse);
      await tells('no dialog', () => shell.navigator.pop());
      expect(command().isEnabled(), isTrue);
    });

    testWidgets('goes with the shell', (tester) async {
      await pump(tester, wide);
      await tester.pumpWidget(const SizedBox());
      expect(AppCommands.instance.bindingOf(AppCommandId.hideSidebar), isNull);
    });
  });

  testWidgets('a message raised through the ScaffoldMessenger itself stands '
      'once, in the middle of the content', (tester) async {
    shell = ShellHarness(
      places: {
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.note: (_) => PagePlace.detail,
      },
    );
    await pump(tester, wide);
    unawaited(shell.open(allNotesPlace));
    unawaited(shell.open(NavDestination.note(noteId: 'n1', folderId: 'f1')));
    await tester.pump();

    ScaffoldMessenger.of(
      tester.element(find.text('page allNotes')),
    ).showSnackBar(
      const SnackBar(
        content: Text('said'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('said'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('said'), matching: find.byType(StubPage)),
      findsNothing,
    );
    final surface = find
        .ancestor(of: find.text('said'), matching: find.byType(Material))
        .first;
    expect(tester.getCenter(surface).dx, (inline + wide.width) / 2);
    expect(
      tester.getRect(surface).bottom,
      greaterThan(wide.height - ShellMetrics.panelTop),
    );

    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(find.text('said'), findsOneWidget);
    expect(tester.getCenter(surface).dx, wide.width / 2);
  });

  testWidgets('a shell handed another controller follows its choice', (
    tester,
  ) async {
    await pump(tester, wide);
    final other = ShellController(root: const StubPage('other'));
    addTearDown(other.dispose);
    other.isSidebarHidden.value = true;
    await shell.remount(tester, AppShell(controller: other));
    await tester.pump();
    expect(sidebar, findsNothing);
    other.isSidebarHidden.value = false;
    await tester.pump();
    expect(sidebar, findsOneWidget);
    expect(other.contentStart.value, inline);
  });
}
