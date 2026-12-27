import 'package:anta/utils/dragged_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DraggedOrder order;
  String arrange(String rows) =>
      order.arrange(rows.split(''), (row) => row).join();
  void drag(String from, String to) =>
      order.dragged(to.split(''), before: from.split(''));

  setUp(() => order = DraggedOrder());

  test('with no drag the rows stand as they are read', () {
    expect(arrange('cab'), 'cab');
  });

  test('a drag stands until it is written and its own order is read', () {
    drag('abc', 'bac');
    expect(arrange('abc'), 'bac');
    order.written();
    expect(arrange('abc'), 'bac', reason: 'a read from before the write');
    expect(order.isPending, isTrue);
    expect(arrange('bac'), 'bac');
    expect(order.isPending, isFalse);
    expect(arrange('abc'), 'abc');
  });

  test('its own order read before the write is told of ends nothing yet', () {
    drag('abc', 'bac');
    expect(arrange('bac'), 'bac');
    expect(order.isPending, isTrue);
    expect(arrange('abc'), 'bac');
  });

  test('an order nobody has seen, once the drag is written, is what is stored '
      'now', () {
    drag('abc', 'bac');
    order.written();
    expect(arrange('cba'), 'cba');
    expect(order.isPending, isFalse);
  });

  test('one that was read before the drag was written is late after it', () {
    drag('abc', 'bac');
    expect(arrange('cba'), 'bac');
    order.written();
    expect(arrange('cba'), 'bac');
    expect(arrange('bac'), 'bac');
    expect(order.isPending, isFalse);
  });

  test('a second drag waits for its own write, and the first one\'s order does '
      'not end it', () {
    drag('abc', 'bac');
    drag('bac', 'bca');
    order.written();
    expect(arrange('bac'), 'bca');
    expect(arrange('cab'), 'bca', reason: 'read before the second is written');
    order.written();
    expect(arrange('bac'), 'bca');
    expect(arrange('bca'), 'bca');
    expect(order.isPending, isFalse);
  });

  test('a second drag that puts the first back never shows the first', () {
    drag('abc', 'bac');
    drag('bac', 'abc');
    expect(arrange('abc'), 'abc');
    order.written();
    expect(arrange('bac'), 'abc');
    order.written();
    expect(arrange('bac'), 'abc');
    expect(arrange('abc'), 'abc');
    expect(order.isPending, isFalse);
  });

  test('further rows join at its end and do not end it', () {
    drag('ab', 'ba');
    order.written();
    expect(arrange('abcd'), 'bacd');
    expect(order.isPending, isTrue);
    expect(arrange('bacd'), 'bacd');
    expect(order.isPending, isFalse);
  });

  test('a row that comes in among the others is where it is read, once its '
      'order is', () {
    drag('ab', 'ba');
    order.written();
    expect(arrange('bxa'), 'bxa');
    expect(order.isPending, isFalse);
  });

  test('a row that leaves is not waited for', () {
    drag('abc', 'bac');
    order.written();
    expect(arrange('ab'), 'ba');
    expect(arrange('ba'), 'ba');
    expect(order.isPending, isFalse);
  });

  test('dropped, it is over, and what it knew is forgotten', () {
    drag('ab', 'ba');
    order.drop();
    expect(arrange('ab'), 'ab');
    drag('ba', 'ab');
    order.written();
    expect(order.isPending, isTrue);
    expect(arrange('ab'), 'ab');
    expect(order.isPending, isFalse);
  });
}
