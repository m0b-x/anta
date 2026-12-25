import 'package:anta/services/mac_window.dart';
import 'package:anta/widgets/mac_title_bar_area.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/mac_layout_variant.dart';

void main() {
  const mac = MacLayoutVariant();
  const channel = MethodChannel(MacWindow.channelName);

  /// How often the window was told of a press on the empty area.
  late int presses;
  late int taps;

  Future<void> pumpBar(WidgetTester tester) async {
    presses = 0;
    taps = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == MacWindow.titleBarPressedMethod) presses++;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: MacTitleBarArea(
              child: AppBar(
                title: const Text('Title'),
                actions: [
                  IconButton(
                    key: const Key('on'),
                    onPressed: () => taps++,
                    icon: const Icon(Icons.search),
                  ),
                  const IconButton(
                    key: Key('off'),
                    onPressed: null,
                    icon: Icon(Icons.add),
                  ),
                  const SizedBox(
                    width: 200,
                    child: TextField(key: Key('field')),
                  ),
                ],
              ),
            ),
          ),
          body: const SizedBox.expand(key: Key('body')),
        ),
      ),
    );
  }

  Future<void> click(
    WidgetTester tester,
    Offset at, {
    int buttons = kPrimaryButton,
    PointerDeviceKind kind = PointerDeviceKind.mouse,
  }) async {
    await tester.tapAt(at, kind: kind, buttons: buttons);
    await tester.pump();
  }

  /// Between the title and the actions, on the bar's own ground.
  const gap = Offset(700, 26);

  testWidgets('a press on the empty area and on the title is the window\'s', (
    tester,
  ) async {
    await pumpBar(tester);
    await click(tester, gap);
    expect(presses, 1);
    await click(tester, tester.getCenter(find.text('Title')));
    expect(presses, 2);
  }, variant: mac);

  testWidgets('a control keeps its press, a disabled one and a field too', (
    tester,
  ) async {
    await pumpBar(tester);
    await click(tester, tester.getCenter(find.byKey(const Key('on'))));
    // At once: nothing above the button held its tap back.
    expect(taps, 1);
    await click(tester, tester.getCenter(find.byKey(const Key('off'))));
    await click(tester, tester.getCenter(find.byKey(const Key('field'))));
    expect(presses, 0);
  }, variant: mac);

  testWidgets('a press that slips off a control does not move the window', (
    tester,
  ) async {
    await pumpBar(tester);
    await tester.dragFrom(
      tester.getCenter(find.byKey(const Key('on'))),
      const Offset(-300, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(presses, 0);
    expect(taps, 0);
  }, variant: mac);

  testWidgets('each press of a double click is reported, for the window to '
      'count', (tester) async {
    await pumpBar(tester);
    await click(tester, gap);
    await click(tester, gap);
    expect(presses, 2);
  }, variant: mac);

  testWidgets('only the mouse\'s first button, and only on the bar', (
    tester,
  ) async {
    await pumpBar(tester);
    await click(tester, gap, buttons: kSecondaryButton);
    await click(tester, gap, kind: PointerDeviceKind.touch);
    await click(tester, tester.getCenter(find.byKey(const Key('body'))));
    expect(presses, 0);
  }, variant: mac);

  testWidgets('off the Mac layout it is its child alone', (tester) async {
    await pumpBar(tester);
    await click(tester, gap);
    expect(presses, 0);
    final area = find.byType(MacTitleBarArea);
    expect(
      tester.renderObject(area),
      same(
        tester.renderObject(
          find.descendant(of: area, matching: find.byType(AppBar)),
        ),
      ),
    );
  });
}
