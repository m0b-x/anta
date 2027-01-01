import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_de.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../support/mac_layout_variant.dart';

/// What a popover of the Mac does with what was chosen in it, and what one
/// opened from inside it does, through a stub of two steps: no sheet of the
/// app is a step of another yet.
void main() {
  const mac = MacLayoutVariant();
  final popover = find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.identifier == SemanticsIds.popover,
  );
  final panel = find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.identifier == SemanticsIds.panel,
  );
  final navigatorKey = GlobalKey<NavigatorState>();

  /// Where no card of these cases reaches.
  const outside = Offset(1200, 700);

  Future<void> tapOn(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// The page: a button that opens the stub beside itself, and one under the
  /// click [outside].
  Future<_Page> open(
    WidgetTester tester, {
    _Stub first = const _Stub('one'),
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isStill = false,
    FormSheetKind kind = FormSheetKind.subSheet,
    FormPopoverSide side = FormPopoverSide.beside,
    double? tallest,
    Offset at = const Offset(100, 200),
  }) async {
    final page = _Page();
    addTearDown(page.rebuild.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        navigatorKey: navigatorKey,
        navigatorObservers: [SecondClickArea.routes],
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => SecondClickArea(
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: isStill,
              textScaler: TextScaler.linear(zoom),
            ),
            child: child!,
          ),
        ),
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: page.rebuild,
            builder: (context, count, _) => Stack(
              children: [
                Positioned(
                  left: at.dx + count,
                  top: at.dy + count,
                  width: 100,
                  height: 20,
                  child: FormSheetAnchor(
                    builder: (anchor, _) => InkWell(
                      onTap: () async {
                        page.result = await showFormSheet<String>(
                          context,
                          kind: kind,
                          anchor: anchor,
                          side: side,
                          tallest: tallest,
                          builder: (_) => first,
                        );
                        page.returned++;
                      },
                      child: const Text('open'),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: Rect.fromCenter(center: outside, width: 80, height: 40),
                  child: InkWell(
                    onTap: () => page.pressed++,
                    child: const Text('under'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tapOn(tester, 'open');
    return page;
  }

  const second = _Stub('two');
  const first = _Stub('one', next: second);

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> commandEnter(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
  }

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(outside, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  /// That the first step is in front, with [draft].
  void expectBack(String draft) {
    expect(find.text('one: $draft'), findsOneWidget);
    expect(popover, findsOneWidget);
    expect(FormPopoverRoute.isAnyOpen, isTrue);
  }

  final confirms = <String, Future<void> Function(WidgetTester)>{
    'Done': (tester) => tapOn(tester, 'Done'),
    '⌘↩': commandEnter,
  };
  final drops = <String, Future<void> Function(WidgetTester)>{
    'Esc': (tester) => press(tester, LogicalKeyboardKey.escape),
    'the header\'s button': (tester) async {
      await tester.tap(find.bySemanticsIdentifier('stub-leave'));
      await tester.pumpAndSettle();
    },
  };

  group('a draft', () {
    confirms.forEach((name, confirm) {
      testWidgets('$name takes it', (tester) async {
        final page = await open(tester);
        await tapOn(tester, 'choose one');
        await confirm(tester);
        expect(popover, findsNothing);
        expect((page.returned, page.result), (1, '[one]'));
      }, variant: mac);

      testWidgets('$name takes an untouched one too', (tester) async {
        final page = await open(tester);
        await confirm(tester);
        expect((page.returned, page.result), (1, '[]'));
      }, variant: mac);

      testWidgets('$name on the second step takes it back to the first', (
        tester,
      ) async {
        final page = await open(tester, first: first);
        await tapOn(tester, 'choose one');
        await tapOn(tester, 'next');
        await tapOn(tester, 'choose two');
        await confirm(tester);
        expectBack('[one, [two]]');
        expect(page.returned, 0);
      }, variant: mac);
    });

    drops.forEach((name, drop) {
      testWidgets('$name drops it', (tester) async {
        final page = await open(tester);
        await tapOn(tester, 'choose one');
        await drop(tester);
        expect(popover, findsNothing);
        expect((page.returned, page.result), (1, null));
      }, variant: mac);

      testWidgets('$name on the second step drops its own and is back at the '
          'first, which has kept its', (tester) async {
        final page = await open(tester, first: first);
        await tapOn(tester, 'choose one');
        await tapOn(tester, 'next');
        await tapOn(tester, 'choose two');
        await drop(tester);
        expectBack('[one]');
        expect(page.returned, 0);
      }, variant: mac);
    });

    for (final (which, isHeld, result) in const [
      ('touched, is kept as Done would', false, '[one]'),
      ('touched with Done off, is dropped', true, null),
    ]) {
      testWidgets('a click outside: $which', (tester) async {
        final page = await open(tester);
        await tapOn(tester, 'choose one');
        if (isHeld) await tapOn(tester, 'hold one');
        await clickOutside(tester);
        expect(popover, findsNothing);
        expect((page.returned, page.result), (1, result));
        expect(page.pressed, 0);
      }, variant: mac);
    }

    testWidgets('a click outside: untouched, nothing is written', (
      tester,
    ) async {
      final page = await open(tester);
      await clickOutside(tester);
      expect((page.returned, page.result, page.pressed), (1, null, 0));
    }, variant: mac);

    for (final (which, one, two, isHeld, result) in const [
      (
        'both touched: the first carries the second',
        true,
        true,
        false,
        '[one, [two]]',
      ),
      ('the second alone', false, true, false, '[[two]]'),
      ('the first alone', true, false, false, '[one]'),
      ('the second with Done off', true, true, true, '[one]'),
      ('neither', false, false, false, null),
    ]) {
      testWidgets('a click outside the second step closes both, $which', (
        tester,
      ) async {
        final page = await open(tester, first: first);
        if (one) await tapOn(tester, 'choose one');
        await tapOn(tester, 'next');
        if (two) await tapOn(tester, 'choose two');
        if (isHeld) await tapOn(tester, 'hold two');
        await clickOutside(tester);
        expect(popover, findsNothing);
        expect(FormPopoverRoute.isAnyOpen, isFalse);
        expect((page.returned, page.result), (1, result));
        expect(page.pressed, 0);
      }, variant: mac);
    }

    testWidgets('of three steps a click outside keeps all', (tester) async {
      final page = await open(
        tester,
        first: const _Stub('one', next: _Stub('two', next: _Stub('three'))),
      );
      await tapOn(tester, 'next');
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose three');
      await clickOutside(tester);
      expect((page.returned, page.result), (1, '[[[three]]]'));
    }, variant: mac);

    testWidgets('a Done that does not close it stops a click outside, and the '
        'steps before it stay', (tester) async {
      final page = await open(
        tester,
        first: const _Stub('one', next: _Stub('two', isAsking: true)),
      );
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      await clickOutside(tester);
      expect(find.text('two: [two]'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expectBack('[]');
      expect(page.returned, 0);
      // And the next click is heard.
      await clickOutside(tester);
      expect((page.returned, page.result), (1, null));
    }, variant: mac);

    testWidgets('the first is not seen while a click outside goes through the '
        'steps, and is where its Done does not close it', (tester) async {
      final page = await open(
        tester,
        first: const _Stub('one', next: second, isAsking: true),
      );
      await tapOn(tester, 'choose one');
      await tapOn(tester, 'next');
      await tester.tapAt(outside, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(find.text('two: []', skipOffstage: false), findsNothing);
      expect(find.text('one: [one]'), findsNothing);
      await tester.pumpAndSettle();
      expectBack('[one]');
      expect(page.returned, 0);
    }, variant: mac);

    testWidgets('on the phone a tap outside drops it and ⌘↩ is no key', (
      tester,
    ) async {
      final page = await open(tester);
      await tapOn(tester, 'choose one');
      await commandEnter(tester);
      expect(page.returned, 0);
      await tester.tapAt(const Offset(400, 10));
      await tester.pumpAndSettle();
      expect((page.returned, page.result), (1, null));
    });
  });

  group('a sheet that writes at once', () {
    const live = _Stub('one', isLive: true);

    testWidgets('⌘↩ does nothing', (tester) async {
      final page = await open(tester, first: live);
      await commandEnter(tester);
      expect(popover, findsOneWidget);
      expect(page.returned, 0);
    }, variant: mac);

    for (final MapEntry(key: name, value: leave) in {
      ...drops,
      'a click outside': clickOutside,
    }.entries) {
      testWidgets('$name closes it', (tester) async {
        final page = await open(tester, first: live);
        await leave(tester);
        expect(popover, findsNothing);
        expect((page.returned, page.result, page.pressed), (1, null, 0));
      }, variant: mac);
    }

    testWidgets('as the second step it goes with a click outside, and the '
        'first is kept', (tester) async {
      final page = await open(
        tester,
        first: const _Stub('one', next: _Stub('two', isLive: true)),
      );
      await tapOn(tester, 'choose one');
      await tapOn(tester, 'next');
      await clickOutside(tester);
      expect((page.returned, page.result), (1, '[one]'));
    }, variant: mac);
  });

  group('⌘↩', () {
    testWidgets('does nothing where Done is off', (tester) async {
      final page = await open(tester);
      await tapOn(tester, 'choose one');
      await tapOn(tester, 'hold one');
      await commandEnter(tester);
      expect(popover, findsOneWidget);
      expect(page.returned, 0);
    }, variant: mac);

    testWidgets('held down it takes the second step alone', (tester) async {
      final page = await open(tester, first: first);
      await tapOn(tester, 'next');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      for (var repeat = 0; repeat < 3; repeat++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter),
          isTrue,
        );
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expectBack('[[]]');
      expect(page.returned, 0);
    }, variant: mac);
  });

  group('the second step', () {
    testWidgets('has the place of the first, at once and at its own height, '
        'and gives it back at once', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, first: first);
      final one = tester.getRect(popover);
      expect(one.topLeft, const Offset(208, 180));
      await tester.tap(find.text('next'));
      await tester.pump();
      await tester.pump();
      final two = tester.getRect(popover);
      expect(two.topLeft, one.topLeft);
      expect(two.height, lessThan(one.height));
      expect(panel, findsNothing);
      expect(
        tester
            .widget<FadeTransition>(
              find
                  .ancestor(of: popover, matching: find.byType(FadeTransition))
                  .first,
            )
            .opacity
            .value,
        1,
      );
      // Mounted, and neither drawn nor read out.
      expect(find.text('one: []'), findsNothing);
      expect(find.text('one: []', skipOffstage: false), findsOneWidget);
      expect(find.semantics.byLabel('one: []'), findsNothing);
      expect(FormPopoverRoute.place.value, two);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('two: []', skipOffstage: false), findsNothing);
      expect(tester.getRect(popover), one);
      expect(find.semantics.byLabel('one: []'), findsOne);
      expect(FormPopoverRoute.place.value, one);
      semantics.dispose();
    }, variant: mac);

    testWidgets('taller than the room, it moves up, and the first is where it '
        'was after it', (tester) async {
      await open(
        tester,
        first: const _Stub('one', next: _Stub('two', rows: 30)),
        at: const Offset(100, 500),
      );
      final one = tester.getRect(popover);
      await tapOn(tester, 'next');
      expect(tester.getRect(popover), const Rect.fromLTWH(208, 8, 320, 784));
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(popover), one);
    }, variant: mac);

    testWidgets('has ← for the ✕, on the same id', (tester) async {
      await open(tester, first: first);
      IconButton leave() => tester.widget(
        find.descendant(
          of: find.byType(FormSheetHeader),
          matching: find.byType(IconButton),
        ),
      );
      expect((leave().icon as Icon).icon, Icons.close_rounded);
      expect(leave().tooltip, AppLocalizationsEn().cancel);
      await tapOn(tester, 'next');
      expect((leave().icon as Icon).icon, Icons.arrow_back_rounded);
      expect(leave().tooltip, AppLocalizationsEn().back);
      expect(find.bySemanticsIdentifier('stub-leave'), findsOneWidget);
    }, variant: mac);

    testWidgets('leaves the first its scroll, and the keys come back to the '
        'row that was clicked', (tester) async {
      await open(tester, first: const _Stub('one', next: second, rows: 30));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -60),
      );
      await tester.pumpAndSettle();
      final row = tester.getRect(find.text('next'));
      await tester.tap(find.text('next'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();

      final two = find.ancestor(
        of: find.text('two: []'),
        matching: find.byType(_Stub),
      );
      for (var tab = 0; tab < 12; tab++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(
          find.descendant(
            of: two,
            matching: find.byElementPredicate(
              (element) =>
                  element == FocusManager.instance.primaryFocus!.context,
            ),
          ),
          findsOneWidget,
        );
      }

      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(find.text('next')), row);
      expect(
        Focus.of(tester.element(find.text('next'))).hasPrimaryFocus,
        isTrue,
      );
    }, variant: mac);

    testWidgets('what it opens without an anchor, and a dialog, lies over it', (
      tester,
    ) async {
      await open(tester, first: first);
      await tapOn(tester, 'next');
      final step = tester.element(find.text('two: []'));
      unawaited(
        showFormSheet<void>(
          step,
          kind: FormSheetKind.subSheet,
          builder: (_) => const _Stub('over'),
        ),
      );
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.text('two: []'), findsOneWidget);
      // And what that one opens at a control of its own is a panel as well:
      // one popover is on the screen at a time.
      final over = tester.element(find.text('over: []'));
      unawaited(
        showFormSheet<void>(
          over,
          kind: FormSheetKind.subSheet,
          anchor: over,
          builder: (_) => const _Stub('again'),
        ),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNWidgets(2));
      await press(tester, LogicalKeyboardKey.escape);
      await press(tester, LogicalKeyboardKey.escape);
      expect(panel, findsNothing);
      expect(find.text('two: []'), findsOneWidget);
    }, variant: mac);

    testWidgets('a window of another size takes both along', (tester) async {
      await open(tester, first: first, at: const Offset(900, 600));
      final one = tester.getRect(popover);
      expect(one.right, 892);
      await tapOn(tester, 'next');
      tester.view.physicalSize = const Size(1400, 700);
      await tester.pumpAndSettle();
      final two = tester.getRect(popover);
      expect(two.left, 1008);
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(popover).topLeft, two.topLeft);
      expect(FormPopoverRoute.place.value, tester.getRect(popover));
      expect(two.bottom, lessThanOrEqualTo(692));
    }, variant: mac);

    testWidgets('as it goes, a message is told the place of the first in the '
        'same turn', (tester) async {
      await open(tester, first: first);
      final one = tester.getRect(popover);
      await tapOn(tester, 'next');
      expect(FormPopoverRoute.place.value, isNot(one));
      navigatorKey.currentState!.pop();
      expect(FormPopoverRoute.place.value, one);
      await tester.pumpAndSettle();
    }, variant: mac);

    testWidgets('a page that is built again under them moves neither', (
      tester,
    ) async {
      final page = await open(tester, first: first);
      await tapOn(tester, 'choose one');
      final one = tester.getRect(popover);
      await tapOn(tester, 'next');
      final two = tester.getRect(popover);
      page.rebuild.value = 30;
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), two);
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(popover), one);
      expectBack('[one]');
    }, variant: mac);

    testWidgets('a pop of everything takes both, and the first is not seen '
        'again on the way', (tester) async {
      final page = await open(tester, first: first);
      await tapOn(tester, 'choose one');
      await tapOn(tester, 'next');
      navigatorKey.currentState!.popUntil((route) => route.isFirst);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('one: [one]'), findsNothing);
      await tester.pumpAndSettle();
      expect(FormPopoverRoute.isAnyOpen, isFalse);
      expect((page.returned, page.result), (1, null));
      // Another opens as the first did.
      await tapOn(tester, 'open');
      expect(popover, findsOneWidget);
    }, variant: mac);

    testWidgets('under reduced motion the two come and go the same', (
      tester,
    ) async {
      final page = await open(tester, first: first, isStill: true);
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      await tapOn(tester, 'Done');
      expectBack('[[two]]');
      await tapOn(tester, 'next');
      await clickOutside(tester);
      expect((page.returned, page.result), (1, '[[two]]'));
    }, variant: mac);

    testWidgets('in German at the zoom 2.0 both fit their width', (
      tester,
    ) async {
      await open(tester, first: first, locale: const Locale('de'), zoom: 2);
      expect(tester.getSize(popover).width, 320);
      await tapOn(tester, 'next');
      expect(tester.getSize(popover).width, 320);
      expect(find.byTooltip(AppLocalizationsDe().back), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: const MacLayoutVariant(surface: Size(700, 480)));
  });

  group('over a form', () {
    /// A panel with a row that opens [step] beside it and is touched by its
    /// answer.
    Future<_Form> openForm(
      WidgetTester tester, {
      _Stub step = first,
      bool isHugging = true,
    }) async {
      final form = _Form();
      const channel = MethodChannel(MacWindow.channelName);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await open(tester);
      await press(tester, LogicalKeyboardKey.escape);
      unawaited(
        showFormSheet<void>(
          tester.element(find.text('open')),
          kind: FormSheetKind.form,
          builder: (_) =>
              _FormStub(form: form, step: step, isHugging: isHugging),
        ),
      );
      await tester.pumpAndSettle();
      return form;
    }

    testWidgets('stands beside the panel, 20 over its row', (tester) async {
      await openForm(tester);
      expect(tester.getRect(panel).right, 880);
      final row = tester.getRect(find.byKey(_rowKey));
      expect(row.right, lessThan(880));
      await tapOn(tester, 'pick');
      final beside = tester.getRect(popover);
      expect((beside.left, beside.right), (888, 1208));
      expect(beside.top, row.top - 20);
      await tapOn(tester, 'next');
      expect(tester.getRect(popover).topLeft, beside.topLeft);
    }, variant: mac);

    testWidgets('in the smallest window it covers the end of the panel, and '
        'goes there and back with the window', (tester) async {
      await openForm(tester);
      await tapOn(tester, 'pick');
      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      expect(tester.getRect(popover).left, 372);
      expect(tester.getRect(popover).right, 692);
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(tester.getRect(popover).left, 888);
    }, variant: mac);

    testWidgets('a click outside goes into the form and leaves it open', (
      tester,
    ) async {
      final form = await openForm(tester);
      await tapOn(tester, 'pick');
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(panel, findsOneWidget);
      expect((form.value, form.asked), ('[[two]]', 0));
    }, variant: mac);

    Future<List<bool>> quit(WidgetTester tester) async {
      final answers = <bool>[];
      unawaited(QuitGuard.instance.mayQuit().then(answers.add));
      await tester.pumpAndSettle();
      return answers;
    }

    testWidgets('a quit keeps the draft into the form, which then asks', (
      tester,
    ) async {
      final form = await openForm(tester);
      await tapOn(tester, 'pick');
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      expect(await quit(tester), [false]);
      expect(popover, findsNothing);
      expect((form.value, form.asked), ('[[two]]', 1));
    }, variant: mac);

    testWidgets('a quit over untouched ones closes them and goes on', (
      tester,
    ) async {
      final form = await openForm(tester);
      await tapOn(tester, 'pick');
      await tapOn(tester, 'next');
      expect(await quit(tester), [true]);
      expect(popover, findsNothing);
      expect((form.value, form.asked), (null, 0));
    }, variant: mac);

    testWidgets('a quit is refused over a draft whose Done asks for more', (
      tester,
    ) async {
      await openForm(tester, step: const _Stub('one', isAsking: true));
      await tapOn(tester, 'pick');
      await tapOn(tester, 'choose one');
      expect(await quit(tester), [false]);
      expect(find.text('one: [one]'), findsOneWidget);
    }, variant: mac);

    for (final isTouched in [true, false]) {
      testWidgets(
        'a quit with a dialog over ${isTouched ? 'a draft is refused '
                  'and closes nothing' : 'an untouched one goes on'}',
        (tester) async {
          await openForm(tester);
          await tapOn(tester, 'pick');
          if (isTouched) await tapOn(tester, 'choose one');
          await tapOn(tester, 'next');
          unawaited(
            showDialog<void>(
              context: navigatorKey.currentContext!,
              builder: (_) => const Text('over'),
            ),
          );
          await tester.pumpAndSettle();
          expect(await quit(tester), [!isTouched]);
          expect(find.text('over'), findsOneWidget);
          expect(popover, findsOneWidget);
        },
        variant: mac,
      );
    }

    testWidgets('a form is as tall as its rows and grows downwards, up to the '
        'panel\'s height', (tester) async {
      final form = await openForm(tester);
      final low = tester.getRect(panel);
      expect(low.top, 56);
      expect(low.height, lessThan(200));
      form.rows.value = 5;
      await tester.pumpAndSettle();
      final grown = tester.getRect(panel);
      expect(grown.top, 56);
      expect(grown.height, low.height + 4 * 40);
      form.rows.value = 40;
      await tester.pumpAndSettle();
      expect(tester.getRect(panel), const Rect.fromLTWH(400, 56, 480, 720));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(_rowKey)).dy, lessThan(56));
    }, variant: mac);

    testWidgets('a form whose body is an Expanded fills the panel', (
      tester,
    ) async {
      await openForm(tester, isHugging: false);
      expect(tester.getRect(panel), const Rect.fromLTWH(400, 56, 480, 720));
    }, variant: mac);
  });

  group('its height', () {
    testWidgets('of a filler is 464, and less in a low window', (tester) async {
      await open(tester, kind: FormSheetKind.filler);
      expect(tester.getRect(popover), const Rect.fromLTWH(208, 180, 320, 464));
      tester.view.physicalSize = const Size(700, 400);
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), const Rect.fromLTWH(208, 8, 320, 384));
    }, variant: mac);

    testWidgets('of a filler below is what the room under its anchor leaves', (
      tester,
    ) async {
      await open(
        tester,
        kind: FormSheetKind.filler,
        side: FormPopoverSide.below,
        at: const Offset(100, 500),
      );
      expect(tester.getRect(popover), const Rect.fromLTRB(100, 528, 420, 792));
    }, variant: mac);

    testWidgets('it is placed for its tallest, and a switch in it leaves its '
        'top', (tester) async {
      await open(
        tester,
        first: const _Stub('one', grown: 8),
        at: const Offset(100, 600),
        tallest: 420,
      );
      final low = tester.getRect(popover);
      expect(low.top, 800 - 8 - 420);
      expect(low.height, lessThan(300));
      await tapOn(tester, 'grow');
      final grown = tester.getRect(popover);
      expect(grown.top, low.top);
      expect(grown.height, greaterThan(low.height));
      expect(grown.height, lessThanOrEqualTo(420));
    }, variant: mac);

    testWidgets('below, a full one leaves its anchor clear and scrolls', (
      tester,
    ) async {
      await open(
        tester,
        first: const _Stub('one', rows: 40),
        side: FormPopoverSide.below,
      );
      expect(tester.getRect(popover), const Rect.fromLTRB(100, 228, 420, 792));
    }, variant: mac);
  });
}

const Key _rowKey = ValueKey<String>('row');

class _Page {
  String? result;
  int returned = 0;

  /// How often what lies under the click outside was pressed.
  int pressed = 0;
  final ValueNotifier<int> rebuild = ValueNotifier(0);
}

/// A sheet with a draft, the list of what was chosen in it, and a row that
/// opens [next] as its step and takes the answer into the draft after its
/// await, as the app's openers do.
class _Stub extends StatefulWidget {
  const _Stub(
    this.name, {
    this.next,
    this.rows = 0,
    this.grown = 0,
    this.isLive = false,
    this.isAsking = false,
  });

  final String name;
  final _Stub? next;
  final int rows;

  /// The rows more that its switch brings.
  final int grown;

  /// Without a Done and a draft.
  final bool isLive;

  /// Whether Done asks for more and does not close it.
  final bool isAsking;

  @override
  State<_Stub> createState() => _StubState();
}

class _StubState extends State<_Stub> {
  final List<String> _draft = [];
  bool _isHeld = false;
  bool _isGrown = false;

  VoidCallback? get _done => _isHeld
      ? null
      : () {
          if (!widget.isAsking) Navigator.of(context).pop('$_draft');
        };

  Widget _row(String label, void Function(BuildContext context) onTap) =>
      Builder(
        builder: (context) => InkWell(
          onTap: () => onTap(context),
          child: SizedBox(height: 40, child: Text(label)),
        ),
      );

  Future<void> _openNext(BuildContext anchor) async {
    final answer = await showFormSheet<String>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      builder: (_) => widget.next!,
    );
    if (answer != null && mounted) setState(() => _draft.add(answer));
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name;
    final l10n = AppLocalizations.of(context)!;
    final sheet = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: 'stub-leave',
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.cancel,
          trailing: widget.isLive
              ? const SizedBox.shrink()
              : TextButton(onPressed: _done, child: const Text('Done')),
        ),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Text('$name: $_draft'),
                _row('choose $name', (_) => setState(() => _draft.add(name))),
                _row('hold $name', (_) => setState(() => _isHeld = true)),
                if (widget.next != null) _row('next', _openNext),
                if (widget.grown > 0)
                  _row('grow', (_) => setState(() => _isGrown = true)),
                for (
                  var row = 0;
                  row < widget.rows + (_isGrown ? widget.grown : 0);
                  row++
                )
                  const SizedBox(height: 25),
              ],
            ),
          ),
        ),
      ],
    );
    if (widget.isLive) return sheet;
    return FormPopoverDraft(
      primaryAction: () => _done,
      isClean: () => _draft.isEmpty,
      child: sheet,
    );
  }
}

class _Form {
  String? value;
  int asked = 0;
  final ValueNotifier<int> rows = ValueNotifier(1);
}

/// A guarded form of one row that opens [step].
class _FormStub extends StatefulWidget {
  const _FormStub({
    required this.form,
    required this.step,
    required this.isHugging,
  });

  final _Form form;
  final _Stub step;
  final bool isHugging;

  @override
  State<_FormStub> createState() => _FormStubState();
}

class _FormStubState extends State<_FormStub> {
  Future<void> _pick(BuildContext anchor) async {
    final answer = await showFormSheet<String>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      builder: (_) => widget.step,
    );
    if (answer != null) setState(() => widget.form.value = answer);
  }

  @override
  Widget build(BuildContext context) {
    final body = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Builder(
            key: _rowKey,
            builder: (anchor) => InkWell(
              onTap: () => _pick(anchor),
              child: const SizedBox(
                height: 40,
                width: double.infinity,
                child: Text('pick'),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: widget.form.rows,
            builder: (_, rows, _) => SizedBox(height: 40.0 * rows),
          ),
        ],
      ),
    );
    return FormSheetFrame(
      chrome: const FormSheetHandle(),
      onLeave: () async => widget.form.asked++,
      isClean: () => widget.form.value == null,
      onDismiss: () => Navigator.of(context).pop(),
      body: [
        if (widget.isHugging) Flexible(child: body) else Expanded(child: body),
      ],
    );
  }
}
