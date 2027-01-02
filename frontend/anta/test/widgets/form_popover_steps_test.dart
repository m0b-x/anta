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
import 'package:anta/widgets/overlay_snackbar.dart';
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
    Widget first = const _Stub('one'),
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
    addTearDown(page.isHere.dispose);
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
          body: ListenableBuilder(
            listenable: Listenable.merge([page.rebuild, page.isHere]),
            builder: (context, _) => Stack(
              children: [
                if (page.isHere.value)
                  Positioned(
                    left: at.dx + page.rebuild.value,
                    top: at.dy + page.rebuild.value,
                    width: 100,
                    height: 20,
                    child: Focus(
                      canRequestFocus: false,
                      onKeyEvent: (_, event) {
                        page.heard.add(event);
                        return KeyEventResult.ignored;
                      },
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
                            if (context.mounted) page.reply?.call(context);
                          },
                          child: const Text('open'),
                        ),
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
      expect(
        tester.takeException(),
        isFlutterError.having(
          (error) => '$error',
          'its words',
          contains('before primaryAction returns'),
        ),
      );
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
      expect(tester.takeException(), isFlutterError);
      expectBack('[one]');
      expect(page.returned, 0);
    }, variant: mac);

    testWidgets('a step that its own opener closes with the answer is passed '
        'over by a click outside', (tester) async {
      final page = await open(
        tester,
        first: _Stub(
          'one',
          next: _Stub(
            'two',
            next: const _Stub('three'),
            then: (context) => Navigator.of(context).pop('jump'),
          ),
        ),
      );
      await tapOn(tester, 'next');
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose three');
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect((page.returned, page.result), (1, '[jump]'));
    }, variant: mac);

    testWidgets('a step that its opener has put a question over stays', (
      tester,
    ) async {
      final page = await open(
        tester,
        first: const _Stub('one', next: second, then: _askOver),
      );
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      await clickOutside(tester);
      expect(find.text('question'), findsOneWidget);
      expect(page.returned, 0);
      await press(tester, LogicalKeyboardKey.escape);
      expectBack('[[two]]');
    }, variant: mac);

    testWidgets('touched, it answers as one that may not go unasked, covered '
        'too', (tester) async {
      await open(tester, first: first);
      RoutePopDisposition of(String text) => ModalRoute.of(
        tester.element(find.textContaining(text, skipOffstage: false)),
      )!.popDisposition;
      expect(of('one:'), RoutePopDisposition.pop);
      await tapOn(tester, 'choose one');
      expect(of('one:'), RoutePopDisposition.doNotPop);
      await tapOn(tester, 'next');
      expect(of('one:'), RoutePopDisposition.doNotPop);
      expect(of('two:'), RoutePopDisposition.pop);
    }, variant: mac);

    testWidgets('of two in one sheet the inner counts while it is there', (
      tester,
    ) async {
      final hasInner = ValueNotifier(true);
      addTearDown(hasInner.dispose);
      final page = await open(tester, first: _TwoDrafts(hasInner: hasInner));
      await commandEnter(tester);
      expect(page.result, 'inner');
      await tapOn(tester, 'open');
      hasInner.value = false;
      await tester.pumpAndSettle();
      await clickOutside(tester);
      expect((page.returned, page.result), (2, 'outer'));
    }, variant: mac);

    testWidgets('⌘W, which hides the window, leaves it as it is', (
      tester,
    ) async {
      final page = await open(tester);
      await tapOn(tester, 'choose one');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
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

    testWidgets('is no key of a panel whose sheet does not ask for it', (
      tester,
    ) async {
      final page = await open(tester, kind: FormSheetKind.contentForm);
      expect(panel, findsOneWidget);
      await tapOn(tester, 'choose one');
      await commandEnter(tester);
      expect(panel, findsOneWidget);
      expect(page.returned, 0);
    }, variant: mac);

    testWidgets('held down it is no key of the page under it', (tester) async {
      final page = await open(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(page.result, '[]');
      expect(
        Focus.of(tester.element(find.text('open'))).hasPrimaryFocus,
        isTrue,
      );
      page.heard.clear();
      for (var repeat = 0; repeat < 3; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      }
      expect(page.heard, isEmpty);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(page.heard, isNotEmpty);
    }, variant: mac);

    testWidgets('its repeats are no press of the first step', (tester) async {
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

    testWidgets('the keys come back from the first to the control that was '
        'clicked', (tester) async {
      final page = await open(tester);
      await press(tester, LogicalKeyboardKey.escape);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await clickOutside(tester);
      expect(page.returned, 2);
      expect(
        Focus.of(tester.element(find.text('open'))).hasPrimaryFocus,
        isTrue,
      );
    }, variant: mac);

    testWidgets('the keys do not go to a page that listens round a control '
        'without any', (tester) async {
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Focus(
            focusNode: page,
            child: Scaffold(
              body: Column(
                children: [
                  TextButton(onPressed: () {}, child: const Text('button')),
                  const Text('label'),
                ],
              ),
            ),
          ),
        ),
      );
      final label = tester.element(find.text('label'));
      unawaited(
        showFormSheet<void>(
          label,
          kind: FormSheetKind.subSheet,
          anchor: label,
          builder: (_) => const SizedBox(height: 60),
        ),
      );
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.escape);
      expect(popover, findsNothing);
      expect(page.hasPrimaryFocus, isFalse);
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

    testWidgets('under reduced motion both are gone at once with a click '
        'outside', (tester) async {
      final page = await open(tester, first: first, isStill: true);
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      await tester.tapAt(outside);
      // The second's turn, the first's, and the frame without them.
      for (var turn = 0; turn < 3; turn++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(find.byType(_Stub, skipOffstage: false), findsNothing);
      expect((page.returned, page.result), (1, '[[two]]'));
    }, variant: mac);

    testWidgets('its anchor gone with a step open, both stay and go back where '
        'they were', (tester) async {
      final page = await open(tester, first: first);
      final one = tester.getRect(popover);
      await tapOn(tester, 'next');
      page.isHere.value = false;
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1200, 760);
      await tester.pumpAndSettle();
      expect(tester.getRect(popover).topLeft, one.topLeft);
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(popover), one);
      await press(tester, LogicalKeyboardKey.escape);
      expect(page.returned, 1);
    }, variant: mac);

    testWidgets('under a menu and under a tooltip Esc is theirs', (
      tester,
    ) async {
      await open(tester, first: first);
      await tapOn(tester, 'next');
      unawaited(
        showMenu<void>(
          context: tester.element(find.text('two: []')),
          position: const RelativeRect.fromLTRB(300, 300, 300, 300),
          items: const [PopupMenuItem(child: Text('entry'))],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('entry'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expect(find.text('entry'), findsNothing);
      expect(find.text('two: []'), findsOneWidget);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: outside);
      await mouse.moveTo(
        tester.getCenter(find.byIcon(Icons.arrow_back_rounded)),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final tooltip = find.text(AppLocalizationsEn().back);
      expect(tooltip, findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expect(tooltip, findsNothing);
      expect(find.text('two: []'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expectBack('[]');
    }, variant: mac);

    testWidgets('a message stands beside it where it reaches down to that, and '
        'in the middle again with the first', (tester) async {
      await open(
        tester,
        first: const _Stub('one', next: _Stub('two', rows: 30)),
      );
      await tapOn(tester, 'next');
      OverlaySnackbar.show(tester.element(find.text('two: []')), 'said');
      await tester.pumpAndSettle();
      Rect bar() => tester.getRect(
        find.descendant(
          of: find.byType(OverlaySnackbarBody),
          matching: find.byType(PhysicalModel),
        ),
      );
      expect(bar().left, greaterThanOrEqualTo(tester.getRect(popover).right));
      await press(tester, LogicalKeyboardKey.escape);
      expect(bar().center.dx, 640);
    }, variant: mac);

    testWidgets('in German at the zoom 2.0 nothing overflows, and ← has its '
        'name', (tester) async {
      await open(tester, first: first, locale: const Locale('de'), zoom: 2);
      await tapOn(tester, 'next');
      expect(find.byTooltip(AppLocalizationsDe().back), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: const MacLayoutVariant(surface: Size(700, 480)));
  });

  /// Has the window's calls answered, and gives their names.
  List<String> answerWindow(WidgetTester tester) {
    final calls = <String>[];
    const channel = MethodChannel(MacWindow.channelName);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    return calls;
  }

  Future<List<bool>> quit(WidgetTester tester) async {
    final answers = <bool>[];
    unawaited(QuitGuard.instance.mayQuit().then(answers.add));
    await tester.pumpAndSettle();
    return answers;
  }

  group('a quit over a page', () {
    testWidgets('keeps what two steps hold, one of them closed by its own '
        'opener, and goes on', (tester) async {
      final page = await open(
        tester,
        first: _Stub(
          'one',
          next: second,
          then: (context) => Navigator.of(context).pop('jump'),
        ),
      );
      await tapOn(tester, 'next');
      await tapOn(tester, 'choose two');
      expect(await quit(tester), [true]);
      expect((page.returned, page.result), (1, 'jump'));
    }, variant: mac);

    testWidgets('waits for what the opener asks in reply, with the window in '
        'front', (tester) async {
      final calls = answerWindow(tester);
      final page = await open(tester);
      page.reply = _askOver;
      await tapOn(tester, 'choose one');
      final answers = await quit(tester);
      expect(page.result, '[one]');
      expect(find.text('question'), findsOneWidget);
      expect(answers, isEmpty);
      expect(calls, [MacWindow.showMethod]);
      await press(tester, LogicalKeyboardKey.escape);
      expect(answers, [true]);
    }, variant: mac);

    testWidgets('does not wait for another small window that the opener '
        'shows in reply, which asks nothing', (tester) async {
      answerWindow(tester);
      final page = await open(tester);
      page.reply = (context) => unawaited(
        showFormSheet<void>(
          context,
          kind: FormSheetKind.subSheet,
          anchor: context,
          builder: (_) => const _Stub('again'),
        ),
      );
      await tapOn(tester, 'choose one');
      expect(await quit(tester), [true]);
      expect(page.result, '[one]');
      expect(find.text('again: []'), findsOneWidget);
    }, variant: mac);

    testWidgets('has nothing to wait for once the window has closed or its '
        'navigator gone', (tester) async {
      await open(tester, first: first);
      await tapOn(tester, 'next');
      expect(QuitGuard.instance.isEmpty, isFalse);
      await press(tester, LogicalKeyboardKey.escape);
      expect(QuitGuard.instance.isEmpty, isFalse);
      await press(tester, LogicalKeyboardKey.escape);
      expect(QuitGuard.instance.isEmpty, isTrue);

      // As it begins to close, and not only once it has faded out.
      await tapOn(tester, 'open');
      navigatorKey.currentState!.pop();
      expect(QuitGuard.instance.isEmpty, isTrue);
      await tester.pumpAndSettle();

      await tapOn(tester, 'open');
      await tapOn(tester, 'next');
      await tester.pumpWidget(const SizedBox());
      expect(QuitGuard.instance.isEmpty, isTrue);
      expect(FormPopoverRoute.isAnyOpen, isFalse);
    }, variant: mac);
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
      answerWindow(tester);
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

    testWidgets('the row gone, a wider window puts it beside the panel again', (
      tester,
    ) async {
      final form = await openForm(tester);
      await tapOn(tester, 'pick');
      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      form.hasRow.value = false;
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(tester.getRect(popover).left, 888);
    }, variant: mac);

    for (final gap in const [20, 100]) {
      testWidgets('a second ⌘↩ after $gap ms, as it fades, does not save the '
          'form', (tester) async {
        final form = await openForm(tester);
        await tapOn(tester, 'pick');
        await tapOn(tester, 'choose one');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(Duration(milliseconds: gap));
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
        await tester.pumpAndSettle();
        expect((form.value, form.saved), ('[one]', 0));
        // Gone, it holds nothing back.
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        expect(form.saved, 1);
      }, variant: mac);
    }

    /// A form of its own over a window that holds `[one]`, over the first form.
    Future<({_Form under, _Form over})> openFormOver(
      WidgetTester tester,
    ) async {
      final under = await openForm(tester);
      await tapOn(tester, 'pick');
      await tapOn(tester, 'choose one');
      final over = _Form();
      unawaited(
        showFormSheet<void>(
          tester.element(find.text('one: [one]')),
          kind: FormSheetKind.contentForm,
          builder: (_) => _FormStub(form: over, step: first, isHugging: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNWidgets(2));
      return (under: under, over: over);
    }

    testWidgets('a row of a form over an open window has one of its own beside '
        'it, and a click outside is that one\'s alone', (tester) async {
      final forms = await openFormOver(tester);
      final under = tester.getRect(popover);
      await tester.tap(find.text('pick').last);
      await tester.pumpAndSettle();
      expect(panel, findsNWidgets(2));
      expect(popover, findsNWidgets(2));
      expect(tester.getRect(popover.first), under);
      expect(tester.getRect(popover.last).left, 888);
      // Not a step of the one under it, which stays as it is.
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      await tester.tap(find.text('next').last);
      await tester.pumpAndSettle();
      await tapOn(tester, 'choose two');
      await clickOutside(tester);
      expect(panel, findsNWidgets(2));
      expect(popover, findsOneWidget);
      expect(find.text('one: [one]'), findsOneWidget);
      expect((forms.over.value, forms.under.value), ('[[two]]', null));
      expect(FormPopoverRoute.place.value, under);
    }, variant: mac);

    testWidgets('what the form under an open window asks for is a panel, for '
        'nobody clicked there', (tester) async {
      await openForm(tester);
      await tapOn(tester, 'pick');
      final row = tester.element(find.text('pick'));
      unawaited(
        showFormSheet<void>(
          row,
          kind: FormSheetKind.subSheet,
          anchor: row,
          builder: (_) => const SizedBox(height: 60),
        ),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNWidgets(2));
      expect(popover, findsOneWidget);
    }, variant: mac);

    testWidgets('a quit goes down through such a pair, the form between them '
        'included', (tester) async {
      final forms = await openFormOver(tester);
      forms.over.isLeft = true;
      await tester.tap(find.text('pick').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('choose one').last);
      await tester.pumpAndSettle();
      expect(await quit(tester), [false]);
      expect((forms.over.value, forms.over.asked), ('[one]', 1));
      expect((forms.under.value, forms.under.asked), ('[one]', 1));
      expect(popover, findsNothing);
    }, variant: mac);

    testWidgets('a quit closes a clean form that lies over a draft, and keeps '
        'that into the form under it', (tester) async {
      final forms = await openFormOver(tester);
      expect(await quit(tester), [false]);
      expect(panel, findsOneWidget);
      expect(popover, findsNothing);
      expect(forms.over.asked, 0);
      expect((forms.under.value, forms.under.asked), ('[one]', 1));
    }, variant: mac);

    testWidgets('a quit asks a touched form that lies over a draft first, and '
        'keeps the draft once that has gone', (tester) async {
      final forms = await openFormOver(tester);
      forms.over.value = 'touched';
      expect(await quit(tester), [false]);
      expect((forms.over.asked, forms.under.asked), (1, 0));
      expect(panel, findsNWidgets(2));
      expect(popover, findsOneWidget);

      forms.over.isLeft = true;
      expect(await quit(tester), [false]);
      expect((forms.over.asked, forms.under.asked), (2, 1));
      expect(forms.under.value, '[one]');
      expect(popover, findsNothing);
    }, variant: mac);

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
      expect(tester.takeException(), isFlutterError);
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

    testWidgets('below an anchor at the window\'s end it stands over that, '
        'whole', (tester) async {
      await open(
        tester,
        kind: FormSheetKind.filler,
        side: FormPopoverSide.below,
        at: const Offset(100, 750),
      );
      expect(tester.getRect(popover), const Rect.fromLTWH(100, 328, 320, 464));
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

  /// Whether the button that opens the sheet is there.
  final ValueNotifier<bool> isHere = ValueNotifier(true);

  /// The keys that came to the button.
  final List<KeyEvent> heard = [];

  /// What the opener does once it has its answer.
  void Function(BuildContext context)? reply;
}

void _askOver(BuildContext context) => unawaited(
  showDialog<void>(context: context, builder: (_) => const Text('question')),
);

/// A sheet with a draft and a part of it that has one of its own.
class _TwoDrafts extends StatelessWidget {
  const _TwoDrafts({required this.hasInner});

  final ValueNotifier<bool> hasInner;

  Widget _draft(BuildContext context, String answer, Widget child) =>
      FormPopoverDraft(
        primaryAction: () =>
            () => Navigator.of(context).pop(answer),
        isClean: () => false,
        child: child,
      );

  @override
  Widget build(BuildContext context) => _draft(
    context,
    'outer',
    ValueListenableBuilder(
      valueListenable: hasInner,
      builder: (context, hasInner, _) {
        const body = SizedBox(height: 120);
        return hasInner ? _draft(context, 'inner', body) : body;
      },
    ),
  );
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
    this.then,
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

  /// What it does once it has the answer of [next].
  final void Function(BuildContext context)? then;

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
    if (answer == null || !mounted) return;
    setState(() => _draft.add(answer));
    widget.then?.call(context);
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
  int saved = 0;

  /// Whether its question is answered by leaving it.
  bool isLeft = false;
  final ValueNotifier<int> rows = ValueNotifier(1);
  final ValueNotifier<bool> hasRow = ValueNotifier(true);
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
          ValueListenableBuilder(
            valueListenable: widget.form.hasRow,
            builder: (_, hasRow, row) => hasRow ? row! : const SizedBox(),
            child: Builder(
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
      onLeave: () async {
        widget.form.asked++;
        if (widget.form.isLeft) Navigator.of(context).pop();
      },
      primaryAction: () =>
          () => widget.form.saved++,
      isClean: () => widget.form.value == null,
      onDismiss: () => Navigator.of(context).pop(),
      body: [
        if (widget.isHugging) Flexible(child: body) else Expanded(child: body),
      ],
    );
  }
}
