import 'package:anta/controllers/row_picker.dart';
import 'package:anta/controllers/selection_controller.dart';
import 'package:anta/models/movable_item.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rows a to f; the partner's among them, which nothing picks, in capitals.
void main() {
  late SelectionController selection;
  late RowPicker picker;

  MovableItemRef ref(String id) => MovableItemRef(
    kind: MovableItemKind.note,
    id: id,
    name: id,
    currentParentId: 'folder',
  );
  PickableRow row(String id) =>
      (id: id, ref: id == id.toUpperCase() ? null : ref(id));
  List<PickableRow> rows(String ids) => [
    for (final id in ids.split('')) row(id),
  ];
  String picked() =>
      (selection.items.map((ref) => ref.id).toList()..sort()).join();
  void stretch(String id, {String among = 'abcdef', String? open}) => picker
      .stretchTo(id, rows: rows(among), open: open == null ? null : ref(open));

  setUp(() {
    selection = SelectionController();
    picker = RowPicker(selection);
    addTearDown(selection.dispose);
  });

  test('one row more, and one row less, until none is left', () {
    picker.toggle(row('b'));
    picker.toggle(row('d'));
    expect(picked(), 'bd');
    picker.toggle(row('b'));
    expect(picked(), 'd');
    expect(selection.isMode, isFalse);
    picker.toggle(row('d'));
    expect(selection.isActive, isFalse);
  });

  test('the open row comes with the one that begins a selection, once', () {
    picker.toggle(row('b'), open: ref('e'));
    expect(picked(), 'be');
    picker.toggle(row('e'));
    picker.toggle(row('c'), open: ref('e'));
    expect(picked(), 'bc');
  });

  test('a stretch goes from the row clicked last, both ways, and is shortened '
      'by a nearer one', () {
    picker.cameTo('c');
    stretch('f');
    expect(picked(), 'cdef');
    stretch('d');
    expect(picked(), 'cd');
    stretch('a');
    expect(picked(), 'abc');
  });

  test('a stretch keeps what was picked beside it, and one after another row '
      'was picked begins there', () {
    picker.toggle(row('a'));
    picker.toggle(row('c'));
    stretch('d');
    expect(picked(), 'acd');
    stretch('c');
    expect(picked(), 'ac');
    picker.toggle(row('f'));
    stretch('e');
    expect(picked(), 'acef');
  });

  test('a stretch with nothing clicked begins at the open row, or is the row '
      'alone', () {
    stretch('d', open: 'b');
    expect(picked(), 'bcd');
    selection.clear();
    picker.ended();
    picker = RowPicker(selection);
    stretch('d');
    expect(picked(), 'd');
  });

  test('a stretch that begins a selection keeps the open row beside it', () {
    picker.cameTo('c');
    stretch('d', open: 'a');
    expect(picked(), 'acd');
  });

  test('nothing picks a partner\'s row, and a stretch passes it by', () {
    picker.toggle(row('B'), open: ref('a'));
    expect(selection.isActive, isFalse);
    picker.cameTo('a');
    stretch('d', among: 'aBcd');
    expect(picked(), 'acd');
  });

  test('a row that left is not picked again by the stretch it was beside', () {
    picker.toggle(row('a'));
    picker.toggle(row('c'));
    stretch('d');
    picker.left({'a'});
    expect(picked(), 'cd');
    stretch('e', among: 'bcdef');
    expect(picked(), 'cde');
  });

  test('a stretch begins at its next row as its first one leaves, and where '
      'the keys went once all of it has', () {
    picker.cameTo('b');
    stretch('d');
    picker
      ..left({'b'})
      ..follow('c', rows: rows('acdef'));
    stretch('e', among: 'acdef');
    expect(picked(), 'cde');
    picker
      ..left({'c', 'd', 'e'})
      ..follow('f', rows: rows('af'));
    expect(picked(), '');
    stretch('a', among: 'af');
    expect(picked(), 'af');
  });

  test('a stretch upwards begins at its next row as well', () {
    picker.cameTo('e');
    stretch('c');
    picker
      ..left({'e'})
      ..follow('f', rows: rows('abcdf'));
    stretch('b', among: 'abcdf');
    expect(picked(), 'bcd');
  });

  test('once the selection is over, the next stretch begins where the last '
      'one went', () {
    picker.cameTo('b');
    stretch('d');
    selection.clear();
    picker.ended();
    stretch('e');
    expect(picked(), 'de');
  });

  test('the mode ends with the last row that leaves, and not with the last '
      'one that is let go', () {
    selection.activate();
    picker.toggle(row('a'));
    picker.toggle(row('a'));
    expect(selection.isActive, isTrue);
    picker.toggle(row('a'));
    picker.left({'a'});
    expect(selection.isActive, isFalse);
  });

  test('all of them, after which the next stretch begins where the last one '
      'went', () {
    picker.cameTo('b');
    stretch('d');
    picker.pickAll([for (final id in 'abcdef'.split('')) ref(id)]);
    expect(picked(), 'abcdef');
    selection.clear();
    picker.ended();
    stretch('e');
    expect(picked(), 'de');
  });
}
