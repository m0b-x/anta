import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/utils/second_click.dart';

import '../support/mac_layout_variant.dart';

/// Which click belongs to the one before it.
void main() {
  final clicks = SecondClick.instance;
  const at = Offset(100, 100);

  /// Presses at [at], [after] what came before, and lets go once it was [held]
  /// so long; answers whether it was the second of a pair.
  Future<bool> click(
    WidgetTester tester, {
    Offset at = at,
    Offset drag = Offset.zero,
    Duration after = const Duration(milliseconds: 100),
    Duration held = Duration.zero,
    PointerDeviceKind kind = PointerDeviceKind.mouse,
    int buttons = kPrimaryButton,
  }) async {
    await tester.pump(after);
    final time = Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    final pointer = TestPointer(9, kind, null, buttons);
    final down = pointer.down(at, timeStamp: time);
    final follows = clicks.follows(down);
    await tester.sendEventToBinding(down);
    if (drag != Offset.zero) {
      await tester.sendEventToBinding(pointer.move(at + drag, timeStamp: time));
    }
    await tester.pump(held);
    await tester.sendEventToBinding(pointer.up(timeStamp: time + held));
    return follows;
  }

  Future<void> listen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    clicks.listen();
    addTearDown(clicks.stopListening);
  }

  testWidgets('a pair is quick and in one place, and a third goes on', (
    tester,
  ) async {
    await listen(tester);
    expect(await click(tester), isFalse);
    final run = clicks.run;
    expect(clicks.count, 1);
    expect(await click(tester, at: at + const Offset(3, 3)), isTrue);
    expect((clicks.run, clicks.count), (run, 2));
    expect(await click(tester), isTrue);
    expect((clicks.run, clicks.count), (run, 3));
    expect(await click(tester, after: const Duration(seconds: 1)), isFalse);
    expect((clicks.run, clicks.count), (run + 1, 1));
  }, variant: const MacLayoutVariant());

  testWidgets('the bounds themselves are in', (tester) async {
    await listen(tester);
    await click(tester);
    expect(
      await click(
        tester,
        at: at + const Offset(SecondClick.slop, 0),
        after: SecondClick.timeout,
      ),
      isTrue,
    );
    expect(
      await click(tester, at: at + const Offset(SecondClick.slop + 6, 0)),
      isFalse,
    );
    expect(
      await click(
        tester,
        at: at + const Offset(SecondClick.slop + 6, 0),
        after: SecondClick.timeout + const Duration(milliseconds: 1),
      ),
      isFalse,
    );
  }, variant: const MacLayoutVariant());

  testWidgets('they are counted from press to press: one held for longer is '
      'the first of no pair', (tester) async {
    await listen(tester);
    const half = Duration(milliseconds: 250);
    await click(tester, held: half);
    expect(await click(tester, after: half), isTrue);
    await click(tester, after: SecondClick.timeout * 2, held: half);
    expect(
      await click(tester, after: half + const Duration(milliseconds: 1)),
      isFalse,
    );
    await click(tester, after: SecondClick.timeout * 2, held: half * 3);
    expect(await click(tester, after: Duration.zero), isFalse);
  }, variant: const MacLayoutVariant());

  testWidgets('a spent run stays so to its end, and the next is not', (
    tester,
  ) async {
    await listen(tester);
    await click(tester);
    expect(clicks.isSpent, isFalse);
    clicks.spend();
    for (var i = 0; i < 2; i++) {
      expect(clicks.isSpent, isTrue);
      expect(await click(tester), isTrue);
    }
    expect(clicks.isSpent, isTrue);
    await click(tester, after: SecondClick.timeout * 2);
    expect(clicks.isSpent, isFalse);
    // What a key opened was opened by no click.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    clicks.spend();
    await click(tester);
    expect(clicks.isSpent, isFalse);
  }, variant: const MacLayoutVariant());

  testWidgets('a drag, a finger, the other button and a key part two clicks', (
    tester,
  ) async {
    await listen(tester);
    await click(tester, drag: const Offset(40, 0));
    expect(await click(tester), isFalse);
    expect(await click(tester, kind: PointerDeviceKind.touch), isFalse);
    expect(await click(tester), isFalse);
    expect(await click(tester, buttons: kSecondaryButton), isFalse);
    expect(await click(tester), isFalse);
    final run = clicks.run;
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect((clicks.run, clicks.count), (run + 1, 0));
    expect(await click(tester), isFalse);
  }, variant: const MacLayoutVariant());

  testWidgets('there is none off the Mac, nor once nobody listens', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    clicks.listen();
    MacLayout.debugActive = false;
    await click(tester);
    expect(await click(tester), isFalse);
    MacLayout.debugActive = true;
    expect(await click(tester), isTrue);
    clicks.stopListening();
    expect(await click(tester), isFalse);
  }, variant: const MacLayoutVariant());
}
