import 'dart:async';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const limit = AppConstants.unsavedWorkFlushLimit;

  /// Runs [registry]'s flush and says whether it has completed.
  bool Function() flushing(UnsavedWorkRegistry registry) {
    var done = false;
    unawaited(registry.flushAll().then((_) => done = true));
    return () => done;
  }

  test('with nothing registered it completes', () async {
    await UnsavedWorkRegistry().flushAll();
  });

  test('every flush is started in the order it registered, and all are '
      'waited for', () {
    fakeAsync((async) {
      final registry = UnsavedWorkRegistry();
      final started = <String>[];
      final first = Completer<void>();
      final second = Completer<void>();
      registry
        ..register(() {
          started.add('first');
          return first.future;
        })
        ..register(() {
          started.add('second');
          return second.future;
        });

      final done = flushing(registry);
      expect(started, ['first', 'second']);

      second.complete();
      async.flushMicrotasks();
      expect(done(), isFalse);

      first.complete();
      async.flushMicrotasks();
      expect(done(), isTrue);
    });
  });

  test('a flush that throws, before or after its first await, costs the '
      'others nothing', () async {
    final registry = UnsavedWorkRegistry();
    var flushed = false;
    registry
      ..register(() => throw StateError('at once'))
      ..register(() async {
        await Future<void>.value();
        throw StateError('later');
      })
      ..register(() async => flushed = true);

    await registry.flushAll();

    expect(flushed, isTrue);
  });

  test('a flush that never ends is left behind at the limit', () {
    fakeAsync((async) {
      final registry = UnsavedWorkRegistry();
      var flushed = false;
      registry
        ..register(() => Completer<void>().future)
        ..register(() async => flushed = true);

      final done = flushing(registry);
      async.flushMicrotasks();
      expect(flushed, isTrue);

      async.elapse(limit - const Duration(milliseconds: 1));
      expect(done(), isFalse);
      async.elapse(const Duration(milliseconds: 1));
      expect(done(), isTrue);
    });
  });

  test('an owner that left is not asked, and takes no equal flush with '
      'it', () async {
    final registry = UnsavedWorkRegistry();
    var asked = 0;
    Future<void> flush() async => asked++;
    final leave = registry.register(flush);
    registry.register(flush);

    leave();
    leave();
    await registry.flushAll();

    expect(asked, 1);
  });

  test('it holds something unwritten for as long as an owner says so, and no '
      'longer than that owner stays', () async {
    final registry = UnsavedWorkRegistry()..register(() async {});
    expect(registry.hasUnwritten, isFalse);

    var written = false;
    var flushes = 0;
    final leave = registry.registerHolder(
      () async => flushes++,
      isWritten: () => written,
    );
    expect(registry.hasUnwritten, isTrue);
    await registry.flushAll();
    expect(flushes, 1);
    expect(registry.hasUnwritten, isTrue, reason: 'its flush stored nothing');

    written = true;
    expect(registry.hasUnwritten, isFalse);
    written = false;
    leave();
    leave();
    expect(registry.hasUnwritten, isFalse);
    await registry.flushAll();
    expect(flushes, 1);
  });

  test('what is not finished is flushed by a quit alone, and is unwritten '
      'until then', () async {
    final registry = UnsavedWorkRegistry();
    final order = <String>[];
    final leave = registry.registerHolder(
      () async => order.add('unfinished'),
      isWritten: () => false,
      onlyAtQuit: true,
    );
    registry.register(() async => order.add('note'));

    await registry.flushAll();
    expect(order, ['note']);
    expect(registry.hasUnwritten, isTrue);

    await registry.flushAll(isQuit: true);
    expect(order, ['note', 'note', 'unfinished']);

    leave();
    leave();
    await registry.flushAll(isQuit: true);
    expect(order, ['note', 'note', 'unfinished', 'note']);
    expect(registry.hasUnwritten, isFalse);
  });

  test('an owner that throws when asked is taken to hold something, and costs '
      'the others nothing', () {
    final registry = UnsavedWorkRegistry();
    final leave = registry.registerHolder(
      () async {},
      isWritten: () => throw StateError('no answer'),
    );
    registry.registerHolder(() async {}, isWritten: () => true);
    expect(registry.hasUnwritten, isTrue);

    leave();
    expect(registry.hasUnwritten, isFalse);
  });

  test('an owner may leave from within its own flush', () async {
    final registry = UnsavedWorkRegistry();
    var flushed = false;
    late final void Function() leave;
    leave = registry.register(() async => leave());
    registry.register(() async => flushed = true);

    await registry.flushAll();

    expect(flushed, isTrue);
  });
}
