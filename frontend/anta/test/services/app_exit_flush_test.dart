import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:anta/constants/app_constants.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the unsaved work is written first, then the rest, then the app '
      'goes', () {
    fakeAsync((async) {
      final order = <String>[];
      final note = Completer<void>();
      final counters = Completer<void>();
      final registry = UnsavedWorkRegistry()
        ..register(() {
          order.add('note');
          return note.future;
        });

      AppExitResponse? answer;
      unawaited(
        flushBeforeAppExit(
          unsavedWork: registry,
          afterwards: [
            () {
              order.add('counters');
              return counters.future;
            },
            () async => order.add('location'),
          ],
        ).then((response) => answer = response),
      );
      async.flushMicrotasks();
      expect(order, ['note']);

      note.complete();
      async.flushMicrotasks();
      expect(order, ['note', 'counters', 'location']);
      expect(answer, isNull);

      counters.complete();
      async.flushMicrotasks();
      expect(answer, AppExitResponse.exit);
    });
  });

  test('flushes that fail do not keep the app', () async {
    final registry = UnsavedWorkRegistry()
      ..register(() async => throw StateError('note'));
    var location = false;

    final answer = await flushBeforeAppExit(
      unsavedWork: registry,
      afterwards: [
        () async => throw StateError('counters'),
        () async => location = true,
      ],
    );

    expect(answer, AppExitResponse.exit);
    expect(location, isTrue);
  });

  test('an editor that stalls still leaves the rest its turn, and the app '
      'goes at the overall limit whatever stalls', () {
    fakeAsync((async) {
      final registry = UnsavedWorkRegistry()
        ..register(() => Completer<void>().future);
      var counters = false;

      AppExitResponse? answer;
      unawaited(
        flushBeforeAppExit(
          unsavedWork: registry,
          afterwards: [
            () {
              counters = true;
              return Completer<void>().future;
            },
          ],
        ).then((response) => answer = response),
      );

      async.elapse(AppConstants.unsavedWorkFlushLimit);
      expect(counters, isTrue);
      expect(answer, isNull);

      async.elapse(
        AppConstants.appExitFlushLimit - AppConstants.unsavedWorkFlushLimit,
      );
      expect(answer, AppExitResponse.exit);
    });
  });

  test('the flush waits for the question without a limit, and a no keeps the '
      'app and writes nothing', () {
    fakeAsync((async) {
      for (final yes in [true, false]) {
        final question = Completer<bool>();
        var flushed = false;
        AppExitResponse? answer;
        unawaited(
          answerExitRequest(
            mayQuit: () => question.future,
            flush: () async {
              flushed = true;
              return AppExitResponse.exit;
            },
          ).then((response) => answer = response),
        );
        async.elapse(const Duration(hours: 1));
        expect((flushed, answer), (false, null));

        question.complete(yes);
        async.flushMicrotasks();
        expect(flushed, yes);
        expect(answer, yes ? AppExitResponse.exit : AppExitResponse.cancel);
      }
    });
  });

  test('on the Mac, and there alone, a hidden window writes the unsaved '
      'work', () {
    final method = RegExp(
      r'void didChangeAppLifecycleState\([\s\S]*?^  }',
      multiLine: true,
    ).stringMatch(File('lib/main.dart').readAsStringSync());

    expect(
      method,
      matches(
        RegExp(
          r'if \(MacLayout\.active && state == AppLifecycleState\.hidden\) \{'
          r'\s*unawaited\(_writeUnsaved\(\)\);',
        ),
      ),
    );
    expect('_writeUnsaved()'.allMatches(method!), hasLength(1));
  });

  // No test pumps the app root, so its wiring is pinned as text, as in
  // `counter_service_instance_test.dart`.
  test('the app root answers an exit request with the flush, over the live '
      'counters and the remembered location', () {
    final method = RegExp(
      r'Future<AppExitResponse> didRequestAppExit\(\)[\s\S]*?^  \);',
      multiLine: true,
    ).stringMatch(File('lib/main.dart').readAsStringSync());

    expect(method, contains('mayQuit: QuitGuard.instance.mayQuit'));
    expect(method, contains('flushBeforeAppExit('));
    expect(method, contains('getIt<UnsavedWorkRegistry>()'));
    expect(method, contains('CounterService.instanceOrNull?.flush()'));
    expect(method, contains('getIt<NavigationHistoryService>().flush'));
  });
}
