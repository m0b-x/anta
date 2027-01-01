import 'package:anta/utils/held_order.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rows are written as their id and a version, `b2`: the held order goes by the
/// letter, and what is drawn is the row last read.
void main() {
  late HeldOrder<String> order;
  setUp(() => order = HeldOrder((row) => row[0]));

  List<String> read(
    String rows, {
    bool isHeld = true,
    Object? by,
    String? Function(String row)? beyond,
  }) => order.arrange(
    rows.split(' '),
    read: by ?? Object(),
    isHeld: isHeld,
    beyond: beyond,
  );

  test('nothing held is drawn as it was read', () {
    read('a b c', isHeld: false);
    expect(read('c a b', isHeld: false), ['c', 'a', 'b']);
  });

  test('the first rows are drawn as they were read, held or not', () {
    expect(read('b a'), ['b', 'a']);
  });

  test('a row keeps its place and shows what was last read of it', () {
    read('a1 b1 c1', isHeld: false);
    expect(read('c2 a1 b1'), ['a1', 'b1', 'c2']);
  });

  test('a row that was not read again goes', () {
    read('a b c');
    expect(read('c a'), ['a', 'c']);
  });

  test('a new row comes in where the read has it', () {
    for (final (rows, drawn) in [
      ('n a b c', 'n a b c'),
      ('a n b c', 'a n b c'),
      ('a b c n', 'a b c n'),
      // Under c, which was saved and is held at the end, and still the first
      // of the others.
      ('c n a b', 'n a b c'),
      ('c a n b', 'a n b c'),
      ('n m a b c', 'n m a b c'),
    ]) {
      order.release();
      read('a b c', isHeld: false);
      expect(read(rows), drawn.split(' '), reason: rows);
    }
  });

  test('the next page is appended', () {
    read('a b c', isHeld: false);
    read('c a b');
    expect(read('c a b d e'), ['a', 'b', 'c', 'd', 'e']);
  });

  test('released, the rows on hand and the next read are drawn as read', () {
    final by = Object();
    read('a b c', isHeld: false);
    read('c a b', by: by);
    order.release();
    expect(read('c a b', by: by), ['c', 'a', 'b']);
    expect(read('b c a'), ['b', 'c', 'a']);
    expect(read('a b c'), ['b', 'c', 'a']);
  });

  test('a write calls the next read off, but for the note\'s that left', () {
    for (final (heard, isReleased) in [('a', false), ('b', true)]) {
      final by = Object();
      order.release(isAnswered: true);
      read('a b c', isHeld: false, by: by);
      order.release(written: 'b');
      read('a b c', by: by);
      order.heard(heard);
      expect(
        read('b a c'),
        isReleased ? ['b', 'a', 'c'] : ['a', 'b', 'c'],
        reason: heard,
      );
    }
  });

  test('nothing calls off a read that is sure to be heard of', () {
    final by = Object();
    read('a b c', isHeld: false, by: by);
    order.release(isAnswered: true);
    read('a b c', by: by);
    order.heard('a');
    expect(read('c b a'), ['c', 'b', 'a']);
  });

  test('a row that was drawn twice, by a page that came as the rows moved, is '
      'drawn once from then on', () {
    read('a b b', isHeld: false);
    expect(read('a b c'), ['a', 'b', 'c']);

    order.release();
    read('a b1 b1 c', isHeld: false);
    expect(read('a c', beyond: (_) => 'b2'), ['a', 'b2', 'c']);
  });

  group('a row the read left out', () {
    test('stays after the one above it where it is asked to', () {
      read('a b1 c');
      expect(read('a c', beyond: (row) => 'b2'), ['a', 'b2', 'c']);
      expect(read('c', beyond: (row) => row[0] == 'b' ? 'b3' : null), [
        'b3',
        'c',
      ]);
    });

    test('takes its place again when it is read', () {
      read('a b1 c');
      read('a c', beyond: (_) => 'b2');
      expect(read('a c d b3'), ['a', 'b3', 'c', 'd']);
    });
  });
}
