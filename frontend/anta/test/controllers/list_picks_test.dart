import 'dart:async';

import 'package:anta/controllers/list_picks.dart';
import 'package:anta/controllers/row_picker.dart';
import 'package:anta/controllers/selection_controller.dart';
import 'package:anta/models/movable_item.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rows a to f, which can leave; a partner's is in capitals.
void main() {
  late SelectionController selection;
  late ListPicks picks;
  late String rows;
  String? open;
  late bool isShown;
  late Completer<List<MovableItemRef>> read;
  late int failures;

  MovableItemRef ref(String id) => MovableItemRef(
    kind: MovableItemKind.note,
    id: id,
    name: id,
    currentParentId: 'folder',
  );
  PickableRow row(String id) =>
      (id: id, ref: id == id.toUpperCase() ? null : ref(id));
  String picked() =>
      (selection.items.map((ref) => ref.id).toList()..sort()).join();
  Future<void> turn() => pumpEventQueue();

  RowPress click(String id) => picks.press(id);
  RowPress command(String id) => picks.press(id, hasCommand: true);
  RowPress shift(String id) => picks.press(id, hasShift: true);

  setUp(() {
    rows = 'abcdef';
    open = null;
    isShown = true;
    failures = 0;
    read = Completer();
    selection = SelectionController();
    picks = ListPicks(
      selection: selection,
      rows: () => [for (final id in rows.split('')) row(id)],
      openId: () => open,
      readAll: () => read.future,
      onReadFailed: () => failures++,
      isShown: () => isShown,
    );
    addTearDown(selection.dispose);
    addTearDown(picks.dispose);
  });

  test('a plain press opens the row and ends the selection', () {
    expect(command('b'), RowPress.picks);
    expect(shift('d'), RowPress.picks);
    expect(picked(), 'bcd');
    expect(click('c'), RowPress.opens);
    expect(selection.isActive, isFalse);
    shift('e');
    expect(picked(), 'cde', reason: 'the next stretch begins there');
  });

  test('in the mode a plain press picks and lets go, and opens nothing', () {
    picks.add(ref('b'));
    expect(selection.isMode, isTrue);
    expect(click('d'), RowPress.picks);
    expect(picked(), 'bd');
    click('b');
    click('d');
    expect(picked(), '');
    expect(selection.isActive, isTrue);
  });

  test('a press on a row that is gone means nothing, nor one on a partner\'s '
      'that would pick', () {
    rows = 'aBcd';
    expect(command('x'), RowPress.nothing);
    expect(command('B'), RowPress.nothing);
    expect(shift('B'), RowPress.nothing);
    expect(selection.isActive, isFalse);
    expect(click('B'), RowPress.opens);
    selection.activate();
    expect(click('B'), RowPress.nothing);
  });

  test('a row its menu adds is one the next stretch keeps and begins at', () {
    command('b');
    shift('d');
    picks.add(ref('f'));
    expect(picked(), 'bcdf');
    expect(selection.isMode, isFalse, reason: 'a plain click ends it still');
    shift('e');
    expect(picked(), 'bcdef');
    picks.add(ref('a'));
    shift('b');
    expect(picked(), 'abcdef');
  });

  test('an arrow ends a selection and goes on from its row, and with Shift it '
      'extends', () {
    command('a');
    shift('c');
    picks.stepTo('d');
    expect(selection.isActive, isFalse);
    picks.stretchTo('e');
    expect(picked(), 'de');
  });

  test('an arrow in the mode leaves what is picked', () {
    picks.add(ref('b'));
    picks.stepTo('c');
    expect(picked(), 'b');
    picks.stretchTo('d');
    expect(picked(), 'bcd');
  });

  test(
    'after its end the next stretch begins where the last one went',
    () async {
      command('a');
      shift('c');
      expect(picks.end(), isTrue);
      await turn();
      picks.stretchTo('d');
      expect(picked(), 'cd');
    },
  );

  test('a stretch whose first row leaves begins at its next one', () async {
    click('b');
    shift('d');
    rows = 'acdef';
    picks.left('b');
    await turn();
    expect(picked(), 'cd');
    picks.follow('d');
    shift('f');
    expect(picked(), 'cdef');
  });

  test(
    'a stretch keeps its beginning as the row with the keys leaves',
    () async {
      click('b');
      shift('d');
      rows = 'abcef';
      picks.left('d');
      await turn();
      picks.follow('e');
      shift('c');
      expect(picked(), 'bc');
    },
  );

  test(
    'a row alone that leaves hands its place to the one with the keys',
    () async {
      click('b');
      rows = 'acdef';
      picks.left('b');
      await turn();
      picks.follow('c');
      shift('e');
      expect(picked(), 'cde');
    },
  );

  test('the rows of one turn leave together', () async {
    for (final id in 'abcd'.split('')) {
      command(id);
    }
    await turn();
    final told = <int>[];
    selection.changes.listen((items) => told.add(items.length));
    for (final id in 'abc'.split('')) {
      picks.left(id);
    }
    expect(picked(), 'abcd');
    await turn();
    expect(told, [1]);
    expect(picked(), 'd');
  });

  group('a row that left and is drawn still', () {
    setUp(() async {
      picks.left('c');
      await turn();
    });

    test('is picked by nothing', () {
      expect(command('c'), RowPress.nothing);
      expect(shift('c'), RowPress.nothing);
      picks.add(ref('c'));
      expect(selection.isActive, isFalse);
      command('b');
      shift('d');
      expect(picked(), 'bd');
      picks.end();
      picks.cameTo('b');
      picks.stretchTo('d');
      expect(picked(), 'bd');
      picks.end();
      picks.add(ref('a'));
      expect(click('c'), RowPress.nothing);
      expect(picked(), 'a');
    });

    test('is not picked with the open note\'s', () {
      open = 'c';
      command('a');
      expect(picked(), 'a');
    });

    test('is one like the others once it is back', () {
      picks.cameBack('c');
      expect(command('c'), RowPress.picks);
      expect(picked(), 'c');
    });

    test('is remembered until the list is read without it', () {
      picks.update(rows.split(''));
      expect(picks.hasLeft('c'), isTrue);
      expect(command('c'), RowPress.nothing);
      rows = 'abdef';
      picks.update(rows.split(''));
      expect(picks.hasLeft('c'), isFalse);
      rows = 'abcdef';
      picks.update(rows.split(''));
      expect(command('c'), RowPress.picks);
    });
  });

  group('all of the rows', () {
    List<MovableItemRef> all() => [
      for (final id in 'abcdefgh'.split('')) ref(id),
    ];

    test('are picked once they are read', () async {
      final asked = picks.pickAll();
      expect(selection.isActive, isFalse);
      read.complete(all());
      await asked;
      expect(picked(), 'abcdefgh');
    });

    for (final (name, act) in <(String, void Function())>[
      ('a plain press', () => click('a')),
      ('an arrow', () => picks.stepTo('a')),
      ('the end of a selection', () => picks.end()),
      ('a list that is covered', () => isShown = false),
    ]) {
      test('are not picked over $name', () async {
        final asked = picks.pickAll();
        act();
        read.complete(all());
        await asked;
        await turn();
        expect(selection.isActive, isFalse);
      });
    }

    for (final (name, act) in <(String, void Function())>[
      ('another pick', () => command('b')),
      ('a stretch by the keys', () => picks.stretchTo('b')),
      ('Select in the menu of a row', () => picks.add(ref('b'))),
    ]) {
      test('are not picked over $name', () async {
        final asked = picks.pickAll();
        act();
        await turn();
        read.complete(all());
        await asked;
        expect(picked(), 'b');
      });
    }

    test('are picked though one of those that were leaves meanwhile, and '
        'without it', () async {
      command('b');
      command('d');
      await turn();
      final asked = picks.pickAll();
      picks.left('d');
      await turn();
      expect(picked(), 'b');
      rows = 'abcef';
      picks.update(rows.split(''));
      read.complete(all());
      await asked;
      expect(picked(), 'abcefgh');
    });

    test(
      'leave what was picked where they cannot be read, and say so',
      () async {
        command('b');
        await turn();
        final asked = picks.pickAll();
        read.completeError(StateError('no answer'));
        await asked;
        expect(picked(), 'b');
        expect(failures, 1);
      },
    );

    test('say nothing of a read that was called off', () async {
      final asked = picks.pickAll();
      expect(picks.end(), isTrue, reason: 'there was a read to end');
      read.completeError(StateError('no answer'));
      await asked;
      expect(failures, 0);
      expect(picks.end(), isFalse);
    });
  });
}
