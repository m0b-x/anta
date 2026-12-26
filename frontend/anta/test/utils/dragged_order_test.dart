import 'package:anta/utils/dragged_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DraggedOrder order;
  List<String> arrange(String rows) =>
      order.arrange(rows.split(''), (row) => row);

  setUp(() => order = DraggedOrder());

  test('with no drag the rows stand as they are read', () {
    expect(arrange('cab'), ['c', 'a', 'b']);
  });

  test('a drag stands until its own order is read', () {
    order.dragged(['b', 'a', 'c']);
    expect(arrange('abc'), ['b', 'a', 'c']);
    expect(order.isPending, isTrue);
    expect(arrange('bac'), ['b', 'a', 'c']);
    expect(order.isPending, isFalse);
    expect(arrange('abc'), ['a', 'b', 'c']);
  });

  test('further rows join at its end and do not end it', () {
    order.dragged(['b', 'a']);
    expect(arrange('abcd'), ['b', 'a', 'c', 'd']);
    expect(order.isPending, isTrue);
    expect(arrange('bacd'), ['b', 'a', 'c', 'd']);
    expect(order.isPending, isFalse);
  });

  test('a row that comes in among the others is where it is read, once its '
      'order is', () {
    order.dragged(['b', 'a']);
    expect(arrange('bxa'), ['b', 'x', 'a']);
    expect(order.isPending, isFalse);
  });

  test('a row that leaves is not waited for', () {
    order.dragged(['b', 'a', 'c']);
    expect(arrange('ab'), ['b', 'a']);
    expect(arrange('ba'), ['b', 'a']);
    expect(order.isPending, isFalse);
  });

  test('dropped, it is over', () {
    order.dragged(['b', 'a']);
    order.drop();
    expect(arrange('ab'), ['a', 'b']);
  });
}
