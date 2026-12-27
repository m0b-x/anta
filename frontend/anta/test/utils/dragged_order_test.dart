import 'package:anta/utils/dragged_order.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DraggedOrder order;
  late List<Object> unwritten;
  late int lapses;
  String arrange(String rows) =>
      order.arrange(rows.split(''), (row) => row).join();
  void drag(String from, String to) {
    final drag = Object();
    unwritten.add(drag);
    order.dragged(to.split(''), before: from.split(''), drag: drag);
  }

  /// The first of the drags that were not.
  void written() => order.written(unwritten.removeAt(0));

  setUp(() {
    unwritten = [];
    lapses = 0;
    order = DraggedOrder(onLapse: () => lapses++);
    addTearDown(order.drop);
  });

  test('with no drag the rows stand as they are read', () {
    expect(arrange('cab'), 'cab');
  });

  test('a drag stands until it is written and its own order is read', () {
    drag('abc', 'bac');
    expect(arrange('abc'), 'bac');
    written();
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
    written();
    expect(arrange('cba'), 'cba');
    expect(order.isPending, isFalse);
  });

  test('one that was read before the drag was written is late after it', () {
    drag('abc', 'bac');
    expect(arrange('cba'), 'bac');
    written();
    expect(arrange('cba'), 'bac');
    expect(arrange('bac'), 'bac');
    expect(order.isPending, isFalse);
  });

  test('a second drag waits for its own write, and the first one\'s order does '
      'not end it', () {
    drag('abc', 'bac');
    drag('bac', 'bca');
    written();
    expect(arrange('bac'), 'bca');
    expect(arrange('cab'), 'bca', reason: 'read before the second is written');
    written();
    expect(arrange('bac'), 'bca');
    expect(arrange('bca'), 'bca');
    expect(order.isPending, isFalse);
  });

  test('a second drag that puts the first back never shows the first', () {
    drag('abc', 'bac');
    drag('bac', 'abc');
    expect(arrange('abc'), 'abc');
    written();
    expect(arrange('bac'), 'abc');
    written();
    expect(arrange('bac'), 'abc');
    expect(arrange('abc'), 'abc');
    expect(order.isPending, isFalse);
  });

  test('further rows join at its end and do not end it', () {
    drag('ab', 'ba');
    written();
    expect(arrange('abcd'), 'bacd');
    expect(order.isPending, isTrue);
    expect(arrange('bacd'), 'bacd');
    expect(order.isPending, isFalse);
  });

  test('a row that comes in among the others is where it is read, once its '
      'order is', () {
    drag('ab', 'ba');
    written();
    expect(arrange('bxa'), 'bxa');
    expect(order.isPending, isFalse);
  });

  test('a row that leaves is not waited for', () {
    drag('abc', 'bac');
    written();
    expect(arrange('ab'), 'ba');
    expect(arrange('ba'), 'ba');
    expect(order.isPending, isFalse);
  });

  test('dropped, it is over, and what it knew is forgotten', () {
    drag('ab', 'ba');
    order.drop();
    expect(arrange('ab'), 'ab');
    unwritten.clear();
    drag('ba', 'ab');
    written();
    expect(order.isPending, isTrue);
    expect(arrange('ab'), 'ab');
    expect(order.isPending, isFalse);
  });

  test('the write of a drag from before it was dropped is not the next '
      'one\'s', () {
    drag('abc', 'bac');
    order.drop();
    drag('bac', 'bca');
    written();
    expect(arrange('cab'), 'bca', reason: 'read before the second is written');
    written();
    expect(arrange('cab'), 'bca');
    expect(arrange('acb'), 'acb');
    expect(order.isPending, isFalse);
  });

  group('an order from before', () {
    const nearly = Duration(milliseconds: 2999);
    const moment = Duration(milliseconds: 1);

    test('is what is stored now where it stands once no read is late', () {
      fakeAsync((time) {
        drag('abc', 'bac');
        time.elapse(nearly * 2);
        expect(arrange('abc'), 'bac', reason: 'not written yet');
        written();
        time.elapse(nearly);
        expect(arrange('abc'), 'bac');
        expect(lapses, 0);
        time.elapse(moment);
        expect(lapses, 1);
        expect(arrange('abc'), 'abc');
        expect(order.isPending, isFalse);
      });
    });

    test('has its time from the last of the drags', () {
      fakeAsync((time) {
        drag('abc', 'bac');
        written();
        time.elapse(nearly);
        drag('bac', 'bca');
        time.elapse(nearly);
        expect(arrange('bac'), 'bca');
        written();
        time.elapse(nearly);
        expect(arrange('bac'), 'bca');
        expect(lapses, 0);
        time.elapse(moment);
        expect(lapses, 1);
        expect(arrange('bac'), 'bac');
      });
    });

    for (final (name, end) in <(String, void Function())>[
      ('the drag\'s own was read', () => arrange('bac')),
      ('the drag was dropped', () => order.drop()),
    ]) {
      test('is not looked at again once $name', () {
        fakeAsync((time) {
          drag('abc', 'bac');
          written();
          end();
          expect(time.pendingTimers, isEmpty);
          expect(lapses, 0);
        });
      });
    }
  });
}
