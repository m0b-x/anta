import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/controllers/list_keys.dart';
import 'package:anta/widgets/flat_row.dart';

/// + and − of a list whose rows count something, which no notes list has: the
/// Counters page is the first (`docs/macos-counters-charts.md`, K4).
void main() {
  late RingedRows rings;
  late ScrollController scroll;
  late ListKeys keys;
  late List<(String, int)> counted;
  late List<LogicalKeyboardKey> passedOn;

  const command = LogicalKeyboardKey.metaLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  /// Twenty rows of 50 in a window of 600, with the keys on the first.
  Future<void> pump(WidgetTester tester, {bool counts = true}) async {
    rings = RingedRows();
    scroll = ScrollController();
    counted = [];
    passedOn = [];
    keys = ListKeys(
      rings: rings,
      scroll: scroll,
      openId: () => null,
      onLoadMore: () {},
      onOpen: (_) {},
      onMenu: (_, _) {},
      onDelete: (_) {},
      onCount: counts ? (id, by) => counted.add((id, by)) : null,
    );
    addTearDown(() {
      keys.dispose();
      scroll.dispose();
      rings.dispose();
    });
    final ids = [for (var i = 0; i < 20; i++) 'c$i'];
    keys.update(ids, hasMore: false);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) passedOn.add(event.logicalKey);
            return KeyEventResult.ignored;
          },
          child: Focus(
            focusNode: keys.node,
            child: CustomScrollView(
              controller: scroll,
              slivers: [
                SliverList.list(
                  children: [
                    for (final id in ids)
                      SizedBox(
                        height: 50,
                        child: FlatRowNode(
                          flat: FlatRow(id: id, rings: rings),
                          identifier: id,
                          isSelected: false,
                          child: Text(id),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    keys.cameTo('c0');
    await tester.pump();
  }

  /// + is a letter of the key beside −, which the simulation does not know.
  PhysicalKeyboardKey? physical(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.add ? PhysicalKeyboardKey.equal : null;

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
  }) async {
    if (held != null) await tester.sendKeyDownEvent(held);
    await tester.sendKeyEvent(key, physicalKey: physical(key));
    if (held != null) await tester.sendKeyUpEvent(held);
    await tester.pump();
  }

  testWidgets('count the row with the keys, by either key for each, with '
      'Shift as without, and once more for a repeat', (tester) async {
    await pump(tester);
    for (final key in const [
      LogicalKeyboardKey.add,
      LogicalKeyboardKey.equal,
      LogicalKeyboardKey.numpadAdd,
    ]) {
      await press(tester, key);
      await press(tester, key, held: shift);
    }
    expect(counted, List.filled(6, ('c0', 1)));
    counted.clear();

    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.minus);
    await press(tester, LogicalKeyboardKey.numpadSubtract, held: shift);
    expect(counted, List.filled(2, ('c1', -1)));
    counted.clear();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.equal);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.equal);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.equal);
    expect(counted, List.filled(2, ('c1', 1)));
  });

  testWidgets('with ⌘ are not the list\'s, the window\'s zoom among them', (
    tester,
  ) async {
    await pump(tester);
    passedOn.clear();
    await press(tester, LogicalKeyboardKey.equal, held: command);
    await press(tester, LogicalKeyboardKey.minus, held: command);
    expect(counted, isEmpty);
    expect(
      passedOn,
      containsAllInOrder([LogicalKeyboardKey.equal, LogicalKeyboardKey.minus]),
    );
  });

  testWidgets(
    'bring a row out of view into it, and count with the next press',
    (tester) async {
      await pump(tester);
      scroll.jumpTo(400);
      await tester.pump();
      await press(tester, LogicalKeyboardKey.add);
      await tester.pumpAndSettle();
      expect(counted, isEmpty);
      expect(scroll.offset, 0);
      await press(tester, LogicalKeyboardKey.add);
      expect(counted, [('c0', 1)]);
    },
  );

  testWidgets('are left to whoever is above a list that counts nothing', (
    tester,
  ) async {
    await pump(tester, counts: false);
    await press(tester, LogicalKeyboardKey.add);
    await press(tester, LogicalKeyboardKey.minus);
    expect(passedOn, [LogicalKeyboardKey.add, LogicalKeyboardKey.minus]);
  });
}
