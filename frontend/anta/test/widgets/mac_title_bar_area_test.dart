import 'dart:io';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/widgets/app_bootstrap.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/mac_title_bar_area.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/mac_layout_variant.dart';

void main() {
  const mac = MacLayoutVariant();
  const channel = MethodChannel(MacWindow.channelName);

  /// How often the window was handed a press.
  late int presses;
  late int taps;

  void listen(WidgetTester tester) {
    presses = 0;
    taps = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == MacWindow.titleBarPressedMethod) presses++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  /// A page with a toolbar, under the area as the app has it.
  Future<TextEditingController> pumpPage(WidgetTester tester) async {
    listen(tester);
    final text = TextEditingController(text: 'some words to select');
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MacTitleBarArea(child: child!),
        home: Scaffold(
          appBar: AppBar(
            toolbarHeight: AppBarMetrics.toolbarHeight,
            centerTitle: false,
            title: const Tooltip(message: 'All of it', child: Text('Title')),
            actions: [
              IconButton(
                key: const Key('button'),
                tooltip: 'Search',
                onPressed: () => taps++,
                icon: const Icon(Icons.search),
              ),
              SizedBox(
                width: 200,
                child: Slider(value: 0, onChanged: (_) => taps++),
              ),
              SizedBox(width: 200, child: TextField(controller: text)),
            ],
          ),
          body: const SizedBox.expand(key: Key('body')),
        ),
      ),
    );
    return text;
  }

  Future<TestGesture> press(
    WidgetTester tester,
    Offset at, {
    int buttons = kPrimaryButton,
    PointerDeviceKind kind = PointerDeviceKind.mouse,
  }) async {
    final gesture = await tester.startGesture(at, kind: kind, buttons: buttons);
    await tester.pump();
    return gesture;
  }

  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Between the title and the actions, on the bar's own ground.
  const gap = Offset(600, 26);

  final button = find.byKey(const Key('button'));

  group('empty ground', () {
    testWidgets('is the window\'s at the press, once', (tester) async {
      await pumpPage(tester);
      final gesture = await press(tester, gap);
      expect(presses, 1);
      await gesture.moveBy(const Offset(30, 0));
      await release(tester, gesture);
      expect(presses, 1);
    }, variant: mac);

    testWidgets('hands over each press of a double click, for the window to '
        'count', (tester) async {
      await pumpPage(tester);
      await release(tester, await press(tester, gap));
      await release(tester, await press(tester, gap));
      expect(presses, 2);
    }, variant: mac);

    testWidgets('is a title with a tooltip too', (tester) async {
      await pumpPage(tester);
      final gesture = await press(tester, tester.getCenter(find.text('Title')));
      expect(presses, 1);
      await release(tester, gesture);
    }, variant: mac);

    testWidgets('ends with a toolbar\'s height', (tester) async {
      await pumpPage(tester);
      await release(tester, await press(tester, const Offset(600, 51)));
      expect(presses, 1);
      await release(tester, await press(tester, const Offset(600, 53)));
      expect(presses, 1);
    }, variant: mac);

    testWidgets('takes only the mouse\'s first button', (tester) async {
      await pumpPage(tester);
      await release(
        tester,
        await press(tester, gap, buttons: kSecondaryButton),
      );
      await release(
        tester,
        await press(tester, gap, kind: PointerDeviceKind.touch),
      );
      expect(presses, 0);
    }, variant: mac);
  });

  group('a control', () {
    testWidgets('keeps its click', (tester) async {
      await pumpPage(tester);
      final gesture = await press(tester, tester.getCenter(button));
      await gesture.up();
      // Before any time passes: nothing above the button held its tap back.
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(presses, 0);
    }, variant: mac);

    testWidgets('gives up a press that slips off it, and does not fire', (
      tester,
    ) async {
      await pumpPage(tester);
      final gesture = await press(tester, tester.getCenter(button));
      expect(presses, 0);
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      expect(presses, 1);
      await release(tester, gesture);
      expect(presses, 1);
      expect(taps, 0);
    }, variant: mac);

    testWidgets('that drags keeps its drag', (tester) async {
      await pumpPage(tester);
      final gesture = await press(
        tester,
        tester.getCenter(find.byType(Slider)),
      );
      await gesture.moveBy(const Offset(30, 0));
      await release(tester, gesture);
      expect(taps, isPositive);
      expect(presses, 0);
    }, variant: mac);

    testWidgets('that holds text selects it', (tester) async {
      final text = await pumpPage(tester);
      final gesture = await press(
        tester,
        tester.getTopLeft(find.byType(EditableText)) + const Offset(2, 8),
      );
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await release(tester, gesture);
      expect(text.selection.isCollapsed, isFalse);
      expect(presses, 0);
    }, variant: mac);
  });

  group('under a barrier', () {
    final dialog = find.byKey(const Key('dialog'));

    Future<void> openDialog(WidgetTester tester) async {
      await pumpPage(tester);
      showDialog<void>(
        context: tester.element(find.byKey(const Key('body'))),
        builder: (_) => const Dialog(
          child: SizedBox(key: Key('dialog'), width: 200, height: 200),
        ),
      ).ignore();
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
    }

    Future<void> openPanel(WidgetTester tester) async {
      await pumpPage(tester);
      showFormSheet<void>(
        tester.element(find.byKey(const Key('body'))),
        kind: FormSheetKind.form,
        builder: (_) => const SizedBox(key: Key('dialog'), height: 200),
      ).ignore();
      await tester.pumpAndSettle();
      expect(find.bySemanticsIdentifier(SemanticsIds.panel), findsOneWidget);
    }

    for (final (name, open) in [
      ('a dialog\'s', openDialog),
      ('a panel\'s', openPanel),
    ]) {
      testWidgets('$name, a click dismisses it', (tester) async {
        await open(tester);
        await release(tester, await press(tester, gap.translate(-500, 0)));
        expect(dialog, findsNothing);
        expect(presses, 0);
      }, variant: mac);

      testWidgets('$name, a drag moves the window and dismisses nothing', (
        tester,
      ) async {
        await open(tester);
        final gesture = await press(tester, gap.translate(-500, 0));
        expect(presses, 0);
        await gesture.moveBy(const Offset(30, 0));
        await release(tester, gesture);
        expect(presses, 1);
        expect(dialog, findsOneWidget);
      }, variant: mac);
    }
  });

  testWidgets('the screens before the app can be moved by their top', (
    tester,
  ) async {
    listen(tester);
    await tester.pumpWidget(
      AppBootstrap.failed(StateError('full'), onRetry: () {}),
    );
    final gesture = await press(tester, gap);
    expect(presses, 1);
    await release(tester, gesture);
  }, variant: mac);

  // No test pumps the app root, so its place there is pinned as text.
  test('the app root wraps all it draws, inside the keyboard guard and the '
      'menu bar, which draws nothing', () {
    final code = File(
      'lib/main.dart',
    ).readAsStringSync().replaceAll(RegExp(r'\s+'), '');
    expect(
      code,
      contains(
        'KeyboardInsetGuard('
        'onSettled:constWindowInsetsResync().request,'
        'child:AppMenuBar(child:MacTitleBarArea(',
      ),
    );
  });

  testWidgets('off the Mac layout it is its child alone', (tester) async {
    await pumpPage(tester);
    await release(tester, await press(tester, gap));
    expect(presses, 0);
    final area = tester.element(find.byType(MacTitleBarArea));
    final children = <Element>[];
    area.visitChildren(children.add);
    expect(
      children.single.widget,
      same((area.widget as MacTitleBarArea).child),
    );
  });
}
